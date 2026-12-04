#!/usr/bin/env python3
"""Prototype F256BMV3 (.vid) writer for the WildBits K2 player.
Input: a folder of 320x176 8-bit palettized frames (one palette per frame, like the
Movie Maker's ImageMagick output), an MP3 file, the frame rate.
Used to tune the encoder before it is ported to QB64 (K2-WRITER.BM)."""
import struct, sys, os, glob
import numpy as np
from PIL import Image

W, H = 320, 176
SIZE = W * H
RAW_SECT = SIZE // 512 + 5          # 115

def pal_rgb(p):                      # list of 768 -> (256,3) int
    return np.array(p[:768] + [0] * (768 - len(p[:768])), np.int32).reshape(256, 3)

def nearest_map(src, dst):           # for each src colour, nearest dst index
    d = ((src[:, None, :] - dst[None, :, :]) ** 2).sum(2)
    return d.argmin(1), d.min(1)

def rle_span(px, out):
    """PackBits-like: 0x80+n run of n+1 (n+1 >= 2), c literal of c+1 (c 0..127)."""
    i, n = 0, len(px); lit = []
    def flush():
        while lit:
            k = min(128, len(lit)); out.append(k - 1); out.extend(lit[:k]); del lit[:k]
    while i < n:
        v = px[i]; j = i + 1
        while j < n and px[j] == v and j - i < 128: j += 1
        r = j - i
        if r >= 3 or (r == 2 and not lit):
            flush(); out.append(0x80 + r - 1); out.append(v); i = j
        else:
            lit.extend(px[i:j]); i = j
            if len(lit) >= 128: flush()
    flush()

def encode_key(img):
    out = bytearray(); rle_span(img.tolist(), out); return out

def encode_delta(img, same, minskip=4):
    """same: bool array (pixel unchanged). Skips of >= minskip become 00 lo hi tokens;
    in a delta frame a literal of 1 (c=0) is not allowed (00 means skip), so single
    literals are written as a run of 1 (0x80 v)."""
    out = bytearray(); i = 0; n = SIZE
    imgl = img.tolist(); samel = same.tolist()
    while i < n:
        if samel[i]:
            j = i
            while j < n and samel[j]: j += 1
            if j - i >= minskip or j == n:
                k = j - i
                while k > 0:
                    s = min(k, 65535); out += bytes((0, s & 255, s >> 8)); k -= s
                i = j; continue
        # data span: up to the next long skip
        j = i
        while j < n:
            if samel[j]:
                k = j
                while k < n and samel[k] and k - j < minskip: k += 1
                if k - j >= minskip or k == n: break
                j = k
            else:
                j += 1
        span = imgl[i:j]; tmp = bytearray(); rle_span(span, tmp)
        # fix single-byte literals (c=0) -> run of 1
        fixed = bytearray(); p = 0
        while p < len(tmp):
            c = tmp[p]
            if c & 0x80: fixed += tmp[p:p+2]; p += 2
            elif c == 0: fixed += bytes((0x80, tmp[p+1])); p += 2
            else: fixed += tmp[p:p+c+2]; p += c + 2
        out += fixed; i = j
    return out

def write_vid(frames_dir, mp3, fps, outname, scene_t=10.0, delta_t=0, maxkey_s=10):
    assert 60 % fps == 0, 'fps must divide 60'
    files = sorted(glob.glob(os.path.join(frames_dir, '*.png')) + glob.glob(os.path.join(frames_dir, '*.bmp')))
    N = len(files)
    audio = open(mp3, 'rb').read() if mp3 else b''
    A = len(audio)
    assert A // N + 1 <= 1530, 'MP3 bitrate too high for this frame rate'
    f = open(outname, 'wb'); f.write(bytes(512))
    curpal = None; ref = None; back = np.zeros(SIZE, np.uint8); decoded = 0; since_key = 0; tot_sect = 0
    stats = {0: 0, 1: 0, 2: 0, 3: 0}
    for n, fn in enumerate(files):
        im = Image.open(fn)
        assert im.mode == 'P' and im.size == (W, H), fn
        idx = np.frombuffer(im.tobytes(), np.uint8)
        npal = pal_rgb(im.getpalette())
        key = curpal is None or since_key >= maxkey_s * fps
        if not key:
            m, d = nearest_map(npal, curpal)
            hist = np.bincount(idx, minlength=256)
            err = np.sqrt((d * hist).sum() / SIZE)
            if err > scene_t: key = True
            else: idx = m[idx].astype(np.uint8)
        if key:
            curpal = npal; since_key = 0
            data = encode_key(idx); typ = 1
            if len(data) >= SIZE: data = idx.tobytes(); typ = 0
            if ref is not None: back = ref
            ref = idx.copy()
        else:
            since_key += 1
            if (idx == ref).all():
                typ = 3; data = b''
            else:
                # change frames go into the player's hidden bitmap: the picture two decodes ago
                if delta_t > 0:
                    dist = ((curpal[idx] - curpal[back]) ** 2).sum(1)
                    same = dist <= delta_t * delta_t
                else:
                    same = idx == back
                img = np.where(same, back, idx).astype(np.uint8)
                kd = encode_key(img)
                dd = encode_delta(img, same) if decoded >= 2 else None
                if dd is not None and len(dd) < len(kd): data, typ = dd, 2
                else: data, typ = kd, 1
                if len(data) >= SIZE: data = img.tobytes(); typ = 0
                back = ref; ref = img
        if typ != 3: decoded += 1
        a0 = n * A // N; a1 = (n + 1) * A // N
        ab = audio[a0:a1]
        sect = RAW_SECT if typ == 0 else (5 + (len(data) + 511) // 512)
        rec = bytearray(sect * 512)
        rec[0:6] = struct.pack('<HBBH', len(ab), typ, sect, len(data) if typ else SIZE)
        rec[6:6 + len(ab)] = ab
        palb = bytearray(1024)
        for i in range(256):
            palb[i*4:i*4+3] = bytes((curpal[i][2], curpal[i][1], curpal[i][0]))
        rec[1536:2560] = palb
        rec[2560:2560 + len(data)] = data
        f.write(rec); tot_sect += sect; stats[typ] += 1
    hdr = bytearray(512)
    hdr[0:8] = b'F256BMV3'
    hdr[8] = fps; hdr[9] = W // 2; hdr[10] = H; hdr[11] = 0x20
    hdr[12:16] = struct.pack('<I', N); hdr[16] = RAW_SECT
    kbps = round(A * 8 / (N / fps) / 1000) if A else 0
    hdr[17:19] = struct.pack('<H', kbps); hdr[19:21] = struct.pack('<H', 48000)
    hdr[23:27] = struct.pack('<I', A); hdr[27] = 60 // fps
    hdr[28:32] = struct.pack('<I', tot_sect)
    f.seek(0); f.write(hdr); f.close()
    return stats, tot_sect

if __name__ == '__main__':
    print(write_vid(sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4],
                    float(sys.argv[5]) if len(sys.argv) > 5 else 10.0,
                    float(sys.argv[6]) if len(sys.argv) > 6 else 0))

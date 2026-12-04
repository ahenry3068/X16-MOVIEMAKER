#!/usr/bin/env python3
# Experimental decoder for F256BMV2/V3 .vid (320x176 8bpp), written from the player disassembly.
import struct, sys
from PIL import Image

def rle(src, prev, delta, size):
    out = bytearray(prev) if delta else bytearray(size)
    x = y = 0
    while x < len(src) and y < size:
        c = src[x]; x += 1
        if c == 0 and delta:
            w = src[x] | src[x+1] << 8; x += 2
            y += w
        elif c & 0x80:
            n = (c & 0x7f) + 1; v = src[x]; x += 1
            out[y:y+n] = bytes([v]) * n; y += n
        else:
            n = c + 1
            out[y:y+n] = src[x:x+n]; x += n; y += n
    return out, x, y

def main(fn, nframes, mode):
    f = open(fn, 'rb'); hdr = f.read(512)
    fps, w2, h, bpp = hdr[8], hdr[9], hdr[10], hdr[11]
    W, H = w2 * 2, h; size = W * H
    bufs = [bytearray(size), bytearray(size)]
    last = bytearray(size); par = 0
    off = 512
    for n in range(nframes):
        f.seek(off); r = f.read(5 * 512)
        a, t, s, l = struct.unpack('<HBBH', r[:6])
        pal = r[3*512:5*512]
        data = f.read(s*512 - 5*512)[:l]
        if t == 3:
            img = last
        else:
            ref = last if mode == 'prev' else bufs[par]
            if t == 0: img = bytearray(data)
            else:
                img, used, filled = rle(data, ref, t == 2, size)
                if used != l or filled != size: print('frame', n, 'type', t, 'used', used, 'of', l, 'filled', filled)
            bufs[par] = img; par ^= 1; last = img
        if n % 5 == 0 or t == 2:
            im = Image.frombytes('P', (W, H), bytes(img))
            p = []
            for i in range(256): p += [pal[i*4+2], pal[i*4+1], pal[i*4]]
            im.putpalette(p); im.convert('RGB').save('out/%s_%04d_t%d.png' % (mode, n, t))
        off += s * 512

if __name__ == '__main__':
    import os; os.makedirs('out', exist_ok=True)
    main(sys.argv[1], int(sys.argv[2]), sys.argv[3])

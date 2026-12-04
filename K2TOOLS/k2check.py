#!/usr/bin/env python3
"""Check a .vid the way the K2 player does (two bitmaps: change frames apply to the picture
from two decoded frames ago, as seen on real hardware) (header at $23EA, records at $2D80),
decode it, and optionally compare against source frames (RGB PSNR)."""
import struct, sys, os, glob
import numpy as np
from PIL import Image
from viddec import rle

def check(fn, srcdir=None):
    f = open(fn, 'rb'); h = f.read(512); sz = os.path.getsize(fn)
    assert h[:8] == b'F256BMV3', 'signature'
    fps, w2, hh, b11 = h[8], h[9], h[10], h[11]
    assert b11 == 0x20 and w2 == 0xA0 and hh in (0xB0, 0x58), 'geometry'
    raw = 0xDC00 if hh == 0xB0 else 0x6E00; rsect = 0x73 if hh == 0xB0 else 0x3C
    assert h[16] == rsect, 'raw sectors'
    assert fps and 60 % fps == 0, 'fps'
    tpf = h[27] or 60 // fps
    assert tpf * fps == 60 if h[27] else True
    N = struct.unpack('<I', h[12:16])[0]; A = struct.unpack('<I', h[23:27])[0]
    S = struct.unpack('<I', h[28:32])[0]
    assert S * 512 + 512 == sz, 'total sectors %d vs file' % S
    off = 512; ref = bytearray(raw); bufs = [bytearray(raw), bytearray(raw)]; par = 0; decoded = 0; asum = 0; types = {}
    srcs = sorted(glob.glob(os.path.join(srcdir, '*.png'))) if srcdir else None
    mse = 0; zero = 0
    for n in range(N):
        f.seek(off); r = f.read(2560)
        a, t, s, l = struct.unpack('<HBBH', r[:6])
        assert a < 0x5FB, 'audio %d' % a
        if t == 0: assert s == rsect and l == raw, 'raw rec'
        elif t in (1, 2):
            assert 0 < l <= raw and s == (l + 511) // 512 + 5, 'rle rec %d' % n
            if t == 2: assert decoded >= 2, 'delta too early'
        elif t == 3: assert s == 5 and l == 0 and decoded >= 1, 'hold'
        else: raise AssertionError('type')
        data = f.read(s * 512 - 2560)[:l]
        if t != 3:
            # the player draws into its hidden bitmap (two pictures ago) and then flips
            if t == 0: img = bytearray(data)
            else:
                img, used, filled = rle(data, bufs[par], t == 2, raw)
                assert used == l and filled == raw, 'rle size frame %d used %d/%d filled %d' % (n, used, l, filled)
            bufs[par] = img; par ^= 1; ref = img
            zero += bytes(img).count(0)
            decoded += 1
        asum += a; types[t] = types.get(t, 0) + 1
        if srcs:
            pal = np.frombuffer(r[1536:2560], np.uint8).reshape(256, 4)[:, [2, 1, 0]].astype(int)
            got = pal[np.frombuffer(bytes(ref), np.uint8)]
            want = np.asarray(Image.open(srcs[n]).convert('RGB')).reshape(-1, 3).astype(int)
            mse += ((got - want) ** 2).mean()
        off += s * 512
    assert asum == A, 'audio sum'
    out = dict(frames=N, types=types, MB=round(sz / 1e6, 2), avg_sectors=round(S / N, 1))
    if zero: out['transparent_index0_pixels'] = zero
    if srcs: out['psnr'] = round(10 * np.log10(255 ** 2 / (mse / N)), 2)
    return out

if __name__ == '__main__':
    print(check(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None))

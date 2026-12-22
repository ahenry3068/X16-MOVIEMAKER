#!/usr/bin/env python3
"""nextvid.py - make ZX Spectrum Next .VID files for the .playvid dot command.

.playvid (by aralbrec, in the NextZXOS distribution, /dot/PLAYVID) plays
uncompressed video straight off the SD card.  A .VID file has no header: it is
frames back to back, each a whole number of 512-byte sectors:

  audio  (unsigned 8 bit, 0x80 = silence; stereo is left then right)
  padding up to the end of the audio area
  palette (512 bytes, only in the palette formats): 256 entries of two bytes,
          as written to NextReg 0x44: RRRGGGBB, then the low blue bit in bit 0
  pixels  (one byte per pixel, a palette index)

  fmt  picture   order    fps   audio per frame         audio area  palette  sectors
  0    320x240   columns  50/3  933 stereo  (15550 Hz)  2048        yes      155
  1    320x240   columns  50/3  933 stereo  (15550 Hz)  2048        no       154
  2    256x240   columns  50/3  1866 stereo (31100 Hz)  4096        yes      129
  3    256x240   columns  50/3  1866 stereo (31100 Hz)  4096        no       128
  4    256x192   rows     25    933 mono    (23325 Hz)  1024        yes       99
  5    256x192   rows     25    933 mono    (23325 Hz)  1024        no        98

"columns": column by column from the left, each column top to bottom.
Without a palette the pixel byte is the colour itself (Layer 2's default
palette, RRRGGGBB).

.playvid picks the format from the file size, trying 0 to 5 in turn; give it
the format to be sure:  .playvid -4 movie.vid
FAT32 files stop at 4 GB: longer movies are split into movie.vid, movie2.vid,
... which play as one:  .playvid -4 movie.vid movie2.vid

Usage:
  nextvid.py input.mp4 output.vid [-f 4] [--start S] [--duration S]
             [--dither fs|none] [--volume DB]
  nextvid.py --decode movie.vid -f 4 --frame N out.png   (reference decoder)
"""

import argparse
import os
import subprocess
import sys

import numpy as np
from PIL import Image

SECTOR = 512
FAT32_MAX = 4 * 1024 ** 3 - 1

FORMATS = {
    #     w    h    columns fps_num fps_den samples ch  audio_area palette
    0: (320, 240, True, 50, 3, 933, 2, 2048, True),
    1: (320, 240, True, 50, 3, 933, 2, 2048, False),
    2: (256, 240, True, 50, 3, 1866, 2, 4096, True),
    3: (256, 240, True, 50, 3, 1866, 2, 4096, False),
    4: (256, 192, False, 25, 1, 933, 1, 1024, True),
    5: (256, 192, False, 25, 1, 933, 1, 1024, False),
}


def frame_bytes(fmt):
    w, h, _, _, _, _, _, area, pal = FORMATS[fmt]
    return area + (512 if pal else 0) + w * h


# -- colour ------------------------------------------------------------------

def c3to8(v):
    """3-bit channel to 8 bit, as the Next's video output scales it."""
    return (v * 255 + 3) // 7


def default_palette():
    """Layer 2's default palette: index RRRGGGBB, blue's 9th bit = B1 or B0."""
    pal = []
    for i in range(256):
        r, g, b2 = i >> 5, (i >> 2) & 7, i & 3
        b3 = (b2 << 1) | (1 if b2 else 0)
        pal.append((c3to8(r), c3to8(g), c3to8(b3)))
    return pal


def pal_image(rgb_list):
    p = Image.new("P", (1, 1))
    flat = []
    for c in rgb_list:
        flat.extend(c)
    flat.extend([0] * (768 - len(flat)))
    p.putpalette(flat)
    return p


DEFAULT_PAL_IMG = pal_image(default_palette())


def quantize_frame(rgb, has_palette, dither):
    """RGB frame -> (indices HxW uint8, 512-byte palette or None)."""
    img = Image.fromarray(rgb, "RGB")
    dmode = Image.Dither.FLOYDSTEINBERG if dither == "fs" else Image.Dither.NONE
    if not has_palette:
        q = img.quantize(palette=DEFAULT_PAL_IMG, dither=dmode)
        return np.asarray(q, dtype=np.uint8), None
    # 256 colours for this frame, then each snapped to the Next's 9-bit colours
    first = img.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    raw = first.getpalette()[:768]
    seen, pal9 = set(), []
    for i in range(0, len(raw), 3):
        r, g, b = (round(raw[i + k] * 7 / 255) for k in range(3))
        if (r, g, b) not in seen:
            seen.add((r, g, b))
            pal9.append((r, g, b))
    pal9 = pal9[:256]
    rgb8 = [(c3to8(r), c3to8(g), c3to8(b)) for r, g, b in pal9]
    q = img.quantize(palette=pal_image(rgb8 + [rgb8[0]] * (256 - len(rgb8))), dither=dmode)
    regs = bytearray()
    for r, g, b in pal9 + [pal9[0]] * (256 - len(pal9)):
        regs.append((r << 5) | (g << 2) | (b >> 1))
        regs.append(b & 1)
    return np.asarray(q, dtype=np.uint8), bytes(regs)


# -- ffmpeg ------------------------------------------------------------------

def fit_filter(w, h):
    """Scale to fit w x h keeping the shape (square pixels), black bars."""
    return (f"scale={w}:{h}:force_original_aspect_ratio=decrease:flags=lanczos,"
            f"setsar=1,pad={w}:{h}:(ow-iw)/2:(oh-ih)/2:black")


def trim_args(a):
    t = []
    if a.start:
        t += ["-ss", str(a.start)]
    if a.duration:
        t += ["-t", str(a.duration)]
    return t


def probe_frames(a, fmt):
    """Frame count at the target rate (from the duration)."""
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                          "-of", "csv=p=0", a.input], capture_output=True, text=True).stdout
    try:
        dur = float(out.strip())
    except ValueError:
        return None
    if a.start:
        dur -= a.start
    if a.duration:
        dur = min(dur, a.duration)
    _, _, _, fn, fd, *_ = FORMATS[fmt]
    return max(0, int(dur * fn / fd))


def make_audio(a, fmt, frames):
    _, _, _, fn, fd, spf, ch, _, _ = FORMATS[fmt]
    rate = spf * fn // fd if fn % fd == 0 else round(spf * fn / fd)
    need = frames * spf * ch
    cmd = ["ffmpeg", "-v", "error", *trim_args(a), "-i", a.input, "-vn",
           "-ac", str(ch), "-ar", str(rate)]
    if a.volume:
        cmd += ["-af", f"volume={a.volume}dB"]
    cmd += ["-f", "u8", "-"]
    p = subprocess.run(cmd, capture_output=True)
    pcm = p.stdout if p.returncode == 0 else b""
    if len(pcm) < need:
        pcm += b"\x80" * (need - len(pcm))
    return pcm[:need], rate


def video_frames(a, fmt):
    w, h, _, fn, fd, *_ = FORMATS[fmt]
    cmd = ["ffmpeg", "-v", "error", *trim_args(a), "-i", a.input, "-an",
           "-vf", f"fps={fn}/{fd}," + fit_filter(w, h),
           "-f", "rawvideo", "-pix_fmt", "rgb24", "-"]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE)
    size = w * h * 3
    while True:
        buf = p.stdout.read(size)
        if len(buf) < size:
            break
        yield np.frombuffer(buf, dtype=np.uint8).reshape(h, w, 3)
    p.wait()


# -- writer ------------------------------------------------------------------

class SplitWriter:
    """movie.vid, movie2.vid, ...: each under 4 GB, cut on frame boundaries."""

    def __init__(self, path, fsize):
        self.base, self.ext = os.path.splitext(path)
        self.fsize = fsize
        self.per_file = FAT32_MAX // fsize
        self.n = 0
        self.names = []
        self.f = None

    def write(self, data):
        if self.n % self.per_file == 0:
            if self.f:
                self.f.close()
            k = len(self.names) + 1
            name = self.base + (str(k) if k > 1 else "") + self.ext
            self.names.append(name)
            self.f = open(name, "wb")
        self.f.write(data)
        self.n += 1

    def close(self):
        if self.f:
            self.f.close()


def encode(a):
    fmt = a.format
    w, h, columns, fn, fd, spf, ch, area, has_pal = FORMATS[fmt]
    fsize = frame_bytes(fmt)
    est = probe_frames(a, fmt)
    if est:
        mb = est * fsize / 1024 ** 2
        print(f"format {fmt}: {w}x{h} at {fn / fd:.2f} fps, about {est} frames, {mb:.0f} MB"
              + ("  (more than 4 GB: it will be split into several files)" if est * fsize > FAT32_MAX else ""))
    pcm, rate = make_audio(a, fmt, est or 0)
    out = SplitWriter(a.output, fsize)
    aspf = spf * ch
    n = 0
    for rgb in video_frames(a, fmt):
        idx, regs = quantize_frame(rgb, has_pal, a.dither)
        snd = pcm[n * aspf:(n + 1) * aspf]
        snd += b"\x80" * (aspf - len(snd))
        rec = bytearray(snd)
        rec += b"\x00" * (area - len(rec))
        if has_pal:
            rec += regs
        rec += (idx.T if columns else idx).tobytes()
        assert len(rec) == fsize
        out.write(bytes(rec))
        n += 1
        if n % 25 == 0 or n == est:
            sys.stdout.write(f"\rframe {n}" + (f" of {est}" if est else ""))
            sys.stdout.flush()
    out.close()
    print(f"\n{n} frames, {n * fsize / 1024 ** 2:.1f} MB, sound {rate} Hz "
          f"{'stereo' if ch == 2 else 'mono'}")
    print("play on the Next:  .playvid -%d %s" % (fmt, " ".join(os.path.basename(x) for x in out.names)))


def decode(a):
    """Reference decoder: picture of frame N, as .playvid would show it."""
    fmt = a.format
    w, h, columns, *_ , has_pal = FORMATS[fmt]
    _, _, _, _, _, spf, ch, area, _ = FORMATS[fmt]
    fsize = frame_bytes(fmt)
    with open(a.input, "rb") as f:
        f.seek(a.frame * fsize)
        rec = f.read(fsize)
    if len(rec) < fsize:
        sys.exit("no such frame")
    if has_pal:
        regs = rec[area:area + 512]
        pal = []
        for i in range(256):
            hi, lo = regs[2 * i], regs[2 * i + 1]
            pal.append((c3to8(hi >> 5), c3to8((hi >> 2) & 7), c3to8(((hi & 3) << 1) | (lo & 1))))
        pix = rec[area + 512:]
    else:
        pal = default_palette()
        pix = rec[area:]
    idx = np.frombuffer(pix, dtype=np.uint8)
    idx = idx.reshape(w, h).T if columns else idx.reshape(h, w)
    lut = np.array(pal, dtype=np.uint8)
    Image.fromarray(lut[idx], "RGB").save(a.output)
    snd = rec[:spf * ch]
    print(f"frame {a.frame}: sound min {min(snd)} max {max(snd)} -> {a.output}")


def main():
    ap = argparse.ArgumentParser(description="ZX Spectrum Next .VID maker for .playvid")
    ap.add_argument("input")
    ap.add_argument("output")
    ap.add_argument("-f", "--format", type=int, default=4, choices=range(6),
                    help="0-5, see the table at the top (default 4: 256x192 25 fps, palettes)")
    ap.add_argument("--start", type=float, default=0, help="seconds into the video")
    ap.add_argument("--duration", type=float, default=0, help="seconds to convert")
    ap.add_argument("--dither", choices=["fs", "none"], default="fs")
    ap.add_argument("--volume", type=float, default=0, help="sound gain in dB")
    ap.add_argument("--decode", action="store_true", help="write frame --frame of a .vid as a PNG")
    ap.add_argument("--frame", type=int, default=0)
    a = ap.parse_args()
    decode(a) if a.decode else encode(a)


if __name__ == "__main__":
    main()

# Movie Maker: Tandy 1000 TVD output

The VGA / MS-DOS output type has a fifth choice in its drop down: **Tandy 1000 TVD 160x200 (16 colors)**.
It writes a TVD1 movie for TPLAY / TPLAY4 on the Tandy 1000. Written by `TVD-WRITER.BM`, ported from
`tvdconv.py` / `tvdconv2.py` (TANDYPROJECT). With the same frames and sound it writes the same bytes as
tvdconv.py (checked byte for byte).

## Using it
1. Tick **VGA / MS-DOS video**, choose that output type, and pick **Tandy 1000 TVD** in its drop down.
2. **Frame**: 160 x 150 (16:9, the default) up to 160 x 200 (4:3, full screen). The source is fitted at
   its own shape and padded with black, like tvdconv.py. TPLAY4 has the 150 line band built in: the other
   heights need a TPLAY that reads the band's top line and size from the header (TVD-MOVIEMAKER-PLAN, B).
3. **Frame rate**: default 10. Tick *Frame rate* to type another; it must be a whole number.
4. **Tandy sound rate**: only rates that divide by the frame rate are listed (8000 Hz at 10 fps,
   7200 Hz at 12 fps are the defaults, as tvdconv.py). The sound is always inside the records.
5. **Player**: `TPLAY.EXE` (embedded) and `<name>.BAT` (`TPLAY <name>.TVD`) are written next to the movie.
   TPLAY's source is in [MSDOS-SPV-PLAYER](https://github.com/ahenry3068/MSDOS-SPV-PLAYER) (`TANDY/TPLAY.PAS`).
6. **Dither**: the default, **Internal Tandy (Bayer 4x4)**, is tvdconv.py's own dither, done inside
   Movie Maker without ImageMagick: a fixed 4x4 Bayer pattern (it stays still from frame to frame), then
   the nearest of the 16 Tandy colours. It gives the same pictures as tvdconv.py. Any other choice in the
   list goes through ImageMagick and `-remap` to the 16 colours, as tvdconv2.py.

The movie goes to `X16VIDPROJECTS/TANDY/<project>/NAME.TVD` (an 8.3 name).

## What it does
- Frames: ffmpeg fits the source into the band's shape, ImageMagick dithers to 16 colours and
  `-remap`s to the 16 Tandy / CGA colours; each frame's BMP palette is matched back to Tandy colour
  numbers (30/59/11 nearest, as FindNearest_MAPPED_COLOR_INDX).
- Sound: ffmpeg makes unsigned 8 bit mono at the chosen rate, cut or padded to exactly the video's
  length; each sample becomes the SN76496 byte $90 + attenuation (1 channel, TVD1).
- File: 512 byte header, 4 pre-roll audio blocks, then a record a frame: audio block, the half for the
  even screen lines, the half for the odd screen lines (each padded to 512 byte sectors).

Not done yet: TVD2 (3 channel sound), putting TPLAY4.EXE next to the movie, test play in Movie Maker
(needs PlayMoviesIF with TVD-HANDLES).

# ZX Spectrum Next video (.VID for .playvid)

Movie Maker writes `.VID` files for **.playvid**, the video player dot command by
Allen Albright (aralbrec) that is part of the NextZXOS distribution. There is no
player to copy: every Next with a current System/Next card already has it.

Pick **ZX Spectrum Next** in the Output type drop-down, then the format under
Resolution.

| Format | Picture | Frame rate | Sound | Colours | Bytes a frame |
|---|---|---|---|---|---|
| 0 | 320 x 240 | 16.7 fps (50/3) | 15,550 Hz stereo | palette a frame | 79,360 |
| 1 | 320 x 240 | 16.7 fps | 15,550 Hz stereo | fixed | 78,848 |
| 2 | 256 x 240 | 16.7 fps | 31,100 Hz stereo | palette a frame | 66,048 |
| 3 | 256 x 240 | 16.7 fps | 31,100 Hz stereo | fixed | 65,536 |
| 4 (default) | 256 x 192 | 25 fps | 23,325 Hz mono | palette a frame | 50,688 |
| 5 | 256 x 192 | 25 fps | 23,325 Hz mono | fixed | 50,176 |

The palette formats give every frame its own 256 colours, chosen from the Next's
512 (RGB 3-3-3). The fixed formats use Layer 2's standard 256 colours (RRRGGGBB,
only four levels of blue) and save one sector a frame; they look clearly worse,
so the palette formats are the better choice. The picture is fitted at its own
shape with black bars. The data is uncompressed:
about 1.3 MB a second, 76 to 79 MB a minute.

## Playing

Copy the `.VID` to the Next's SD card and, at the NextZXOS command line:

    .playvid -4 MOVIE.VID

(the number is the format; Movie Maker shows the exact command when it finishes).
Any key pauses, BREAK or Q quits. `.playvid` on its own shows its other options,
for example `-50` to switch to 50 Hz (the formats are made for 50 Hz; at 60 Hz the
16.7 fps formats play at 15 fps).

FAT32 files stop at 4 GB (about 54 to 56 minutes). A longer movie is written as
`MOVIE.VID`, `MOVIE2.VID`, ... which `.playvid` plays as one:

    .playvid -4 MOVIE.VID MOVIE2.VID

## In the JNEXT emulator

JNEXT (https://github.com/jorgegv/jnext) boots the real NextZXOS from its SD card
image. With JNEXT closed, put the video on the card:

    jnext --sdcard-file-add MOVIE.VID

(Flatpak: `flatpak run io.github.zxjogv.jnext --sdcard-file-add MOVIE.VID`), then
start JNEXT, choose **Command Line** and type the `.playvid` command above.

## The format

No header: frames back to back, each a whole number of 512 byte sectors.

1. Sound: unsigned 8 bit (128 = silence); stereo is left then right.
2. Zeros to the end of the sound area (1,024 for formats 4 and 5, 2,048 for 0 and 1, 4,096 for 2 and 3).
3. Palette (formats 0, 2 and 4), 512 bytes, as written to NextReg $44: per colour
   `RRRGGGBB`, then the low blue bit in bit 0.
4. Picture, one byte a pixel (a palette index; in the fixed formats the colour
   itself, `RRRGGGBB`): formats 4 and 5 line by line; the others column by column
   from the left, each column top to bottom.

`.playvid` recognises the format from the file size, so the command names it.
Source of the format: the player's `README.TXT` and
`video_*.asm` in the NextZXOS distribution (`src/c/DotCommands/playvid`).

`tools/nextvid.py` makes the same files without Movie Maker (Python 3 with numpy
and Pillow, and ffmpeg), all six formats; `--decode` turns a frame back into a
picture for checking. `python3 tools/nextvid.py -h` lists its options.

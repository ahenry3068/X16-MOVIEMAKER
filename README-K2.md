# Movie Maker: WildBits K2 output

Movie Maker's **WildBits K2** output writes an `F256BMV1` `.vid` movie and, if you want it, a `.pgz` copy of the K2 player that opens that movie.

The K2 player and the `convert.py` encoder this output follows are by **SprySloth**: [wildbits-mmu-video-player](https://github.com/cmassat/wildbits-mmu-video-player).

## Use

1. Pick **WildBits K2** in the Output type platform drop down.
2. Choose the output type **WildBits K2 video**.
3. In the Resolution box:
   - **Preset:** *Hi-res* 320 x 176 at 12 fps, or *Lo-res* 320 x 132 at 15 fps. The lo-res picture is shown 320 x 176 on the K2 (three stored rows as four).
   - **Write the player (.pgz):** a copy of the K2 player with the movie's name in it (up to 52 characters, spaces allowed inside). Untick it to play with SprySloth's `video.pgz`, which lists every `.vid` file.
4. Audio list: the MP3 bit rates whose bytes fit a frame's 1534-byte slice. The highest is the default.
5. Output goes to `x16vidprojects/K2/<source name>/`. Copy the `.vid` (and the `.pgz`) to the SD card **root**, preferably onto a freshly formatted card so the file is in one piece.
6. The player needs the **25 MHz SD core**.

## What it does

- ffmpeg fits the source to the K2 picture's shape, 1.818 : 1 (cropped to fill if within 3% of it, else black bars), and scales it to the stored size, 320 x 176 or 320 x 132, with area averaging. (On screen VICKY doubles the 320 x 176 picture, so it covers 640 x 352 monitor pixels.)
- ImageMagick makes 255 colours per frame with no dither. Index 0 is transparent on the K2, so the colours go in entries 1–255.
- ffmpeg makes a constant-bit-rate 48 kHz stereo MP3 that lasts exactly as long as the video. `K2-WRITER.BM` slices it by the frame timeline (frame *i* gets bytes `len*i/n` to `len*(i+1)/n`), as `convert.py` does.
- A movie past FAT32's 4 GB (about 101 minutes hi-res, 106 lo-res) is split the same way as an SPV: the Split check box and part size, with parts named `NAME-PART-01.vid`, `NAME-PART-02.vid` and so on. Each part is a whole `.vid` with its own player `.pgz`, and the MP3 is sliced along the whole movie's timeline, so the parts follow on exactly. SprySloth's player has no part chaining: each part is its own file in its menu.
- Every frame is a fixed block of sectors: 3 sectors of MP3, 2 of palette, then the pixels. There are no RLE, change or repeat frames any more.

## Files

- `K2-WRITER.BM`: the writer.
- `K2PLAY-TEMPLATE.PGZ`: SprySloth's player built to play `movie.vid` (embedded; Movie Maker writes the real name into it).
- `K2-FORMAT.md`: the file layout.
- `LICENSE-K2PLAYER.txt`: the player's MIT licence (Copyright (c) 2026 Bill Massat), from SprySloth's repo.

## Building the template

The player source with the name slot is in `TRYK2/K2PLAYER-MMU` (SprySloth's repo plus `K2NAME64.patch`). In its `build` folder, `sh build-k2.sh template` writes `out/K2PLAY-TEMPLATE.PGZ`; copy it next to `MovieMakerIF.bas` (and `PLAYMOVIES-VID.bas`) and rebuild.

The one local change: the play-one-file name is a 64 byte, zero terminated slot after the tag `K2NAME64` and a length word, so Movie Maker writes the name there instead of patching fixed offsets. The player's directory records keep 52 characters of a long name, which is why Movie Maker stops at 52.

## Status

- Hi-res and lo-res conversions pass SprySloth's `check_vid.py` (every block OK, audio reassembles).
- The written `.pgz` has the right name in its slot.
- Not yet tested on a real K2.
- The template must be built from SprySloth's source of 2026-12-07 or later: his `sd.win_setup` fix makes a player launched from the SD card read the video.

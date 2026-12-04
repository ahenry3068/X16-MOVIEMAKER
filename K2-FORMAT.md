# F256BMV3 `.vid` format (WildBits K2 / F256 video player) — reverse engineered

This is worked out from the player `bbbfast15.pgz` (65816 code, disassembled) and its sample movies
`bbbfast10.vid`, `bbbfast12.vid` and `bbbfast15.vid`. Every sample frame decodes with this description,
and each RLE stream uses up exactly its stated length. This is **not** the author's documentation. Where
the player's code does not show what a field means, the field is marked *unknown*.

## The player (PGZ)

- PGZ type `Z` (24-bit addresses). Segment at `$002000` is 21,869 bytes of code and data; segment at `$008000` is 1,658 bytes of variables. Start address is `$2000`.
- At the start the CPU switches to 65816 native mode (`sei; clc; xce; rep #$30`), with the stack at `$1FFF`.
- It reads the SD card directly: one CMD18 multi-block read when the file is in one piece, otherwise one command per sector. Audio goes to the **VS1053b** codec.
- **The movie name is hard-coded.** The 13 bytes at `$39F3` (file offset 6650) are compared, ignoring case, with the root-folder entries whose name is 13 characters long. The length 13 is the operand of `CMP #$0D` at `$2094` and of `CPY #$000D` at `$20B0`. The name appears again in the "NOT ON THE CARD: PUT … IN THE ROOT FOLDER" message at `$39D2`. The three sample PGZs differ only in these two places. (That was the first template.) The template Movie Maker now embeds is built from the sd-25mhz-core source (the `K2PLAYER` folder) with the name in a 64 byte zero terminated slot after the tag `K2NAME64` and a length word; Movie Maker writes the movie's name there (52 characters at most, the player's long name limit, fat.DIR_NAME_MAX).
- Header check at `$23EA` (accepts F256TXV4/V5, BMV1/2/3); per-frame record check at `$2D80`; RLE / change decoder at `$715B` (320 wide) and `$7323` (160 wide).

## Header: 512 bytes, the unused bytes are 0

| Offset | Size | Meaning |
|---|---|---|
| 0 | 8 | `F256BMV3` (BMV2: the same without type 2/3 frames) |
| 8 | 1 | frames per second. Must divide 60 (60 / fps = ticks per frame) |
| 9 | 1 | width / 2: `$A0` (320) |
| 10 | 1 | height: `$B0` (176) or `$58` (88) |
| 11 | 1 | `$20` (checked) |
| 12 | 4 | number of frames |
| 16 | 1 | sectors in a raw frame record: `$73` (115) for 176 lines, `$3C` for 88 (checked) |
| 17 | 2 | MP3 kbps (information only, the player never reads it) |
| 19 | 2 | MP3 sample rate (information only) |
| 21 | 2 | 0 |
| 23 | 4 | total MP3 bytes in the file (the player's audio bytes per tick = this / total ticks) |
| 27 | 1 | ticks per frame (if 0, 60 / fps is worked out) |
| 28 | 4 | data sectors after the header (= (file size − 512) / 512) |

## Frame record: a whole number of 512-byte sectors, one record per frame

| Where | Meaning |
|---|---|
| sector 0, bytes 0–1 | MP3 bytes in this record (less than 1531) |
| byte 2 | type: 0 raw, 1 RLE key frame, 2 RLE change frame (BMV3), 3 repeat (BMV3) |
| byte 3 | sectors in this record: raw = header byte 16; types 1 and 2 = ceil(len / 512) + 5; type 3 = 5 |
| bytes 4–5 | picture bytes (raw: 56,320 = `$DC00`; type 3: 0) |
| byte 6 on, through sector 2 | MP3 data (a plain byte stream split across records, not aligned to MP3 frames) |
| sectors 3–4 | palette, 256 × (Blue, Green, Red, 0) |
| sector 5 on | picture |

### RLE (types 1 and 2)

- `$80 + n`: the next byte, repeated n + 1 times (1 to 128).
- `$00`–`$7F` (c): copy the next c + 1 bytes.
- Type 2 only: `$00, lo, hi` skips that many pixels, which keep their colour from the previous frame. Because of this, a 1-byte literal has to be written as `$80, v`.

### Rules seen in the code and in the samples

- **The player has two bitmaps** (`$04:0000` and `$06:0000`, table at `$284B`). It draws each picture into the hidden one and then flips (`$8022` at `$2B26`). A type 2 frame therefore changes the picture from **two decoded frames ago**. A type 3 repeat does not flip. This was confirmed on a real K2: change frames coded against the previous frame showed streaks.
- Type 2 is only accepted after two pictures have been decoded since playback started.
- Type 3 needs one picture first.
- **Bitmap index 0 is transparent.** Palette entry 0 is black and never used; pictures use indices 1 to 255.
- The palette only changes on type 0 and type 1 frames. A change frame must use the palette its buffer's picture was drawn with, so the first frame each buffer gets in a new scene is a full frame.
- These rules now match SprySloth's `convert.py` (`bm3_scene`). That file also does rate control: it estimates the player's read and decode time and turns frames into holds when the player would fall more than 3 ticks behind. The timing model lives in `rle128.py`.
- The samples use a 128 kbps (15 fps) or 112 kbps (10 fps) MPEG-1 Layer III constant-bit-rate stream at 48 kHz joint stereo, with no ID3 tag. The bytes are spread evenly across the records: 1,066 or 1,067 bytes a frame at 15 fps.

## Tools (K2TOOLS)

- `dis816.py`: a small 65816 disassembler that tracks the M and X flags.
- `viddec.py`: decodes frames to PNG.
- `k2check.py`: checks a `.vid` the way the player does, decodes all of it, and gives PSNR against the source frames.
- `k2enc.py`: the Python prototype of the writer.

## Player timing (from SprySloth's player developer guide and rle128.py, Dec 2026)

- One 60 Hz tick is 209,874 CPU cycles.
- SD sector read on the 12.5 MHz SD core (17-cycle SPI bytes): 0.075 ticks at 320 x 176, 0.078 at 320 x 88.
- On the 25 MHz test core with the no-wait driver (`SD_WAIT = 0`, branch sd-25mhz-core), measured 2026-11-30: 0.045 at 320 x 176 and 0.064 at 320 x 88.
- Audio, palette and the interrupt add 0.61 ticks a frame (12.5 MHz) or 0.46 (25 MHz).
- A player built with `SD_WAIT = 0` checks the byte time at SD init (stage 9) and refuses to run on a 12.5 MHz core. Build with `-D sd.SD_WAIT=1` for the older core.
- Decode costs (decode_to, in cycles):
  - literal packet 110, plus 7.8 a byte
  - repeat packet 212, plus 11.5 a byte (5.8 a byte for runs of 16 or more)
  - skip packet 160

  320 x 88 (decode_row2) has its own nominal counts.
- Read-ahead (BMV3): while a flip is pending, the player reads the next frame's audio, palette and packed pixels. Raw pixels and decoding wait for the flip.
- K2-WRITER.BM's K2_PackedTicks / K2_Ready are line-for-line ports of rle128.packed_ticks and convert.py's bm3_ready. On a 600-frame test they give the same averages as the Python.

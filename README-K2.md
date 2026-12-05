# Movie Maker: WildBits K2 output

Movie Maker's **WildBits K2, 320x176, MP3** output. It
writes an `F256BMV3` `.vid` movie and a `.pgz` copy of the K2 video player that opens that movie.

The K2 video player and the `convert.py` encoder this output follows are by **SprySloth** (MIT license): [wildbits-video-player, sd-25mhz-core branch](https://github.com/cmassat/wildbits-video-player/tree/sd-25mhz-core).

## Use

1. Tick **WildBits K2 video** in the Unlocks bar (or start with `-K2`; `-ALL` includes it).
2. Choose the output type **WildBits K2 video**.
3. In the Resolution box:
   - **Size:** 320 x 176 (full detail), or 320 x 88 (the player doubles the rows; half the data).
   - **Frame rate:** 6, 7.5, 10, 12, 15 or 20 (whole 60 Hz ticks). Default 12. Camera footage at 320 x 176 may need 6 or 7.5.
   - **Tolerance:** 0 (exact), 8 (default, as SprySloth uses), 16, 24 or 32. Higher means smaller and faster frames, with more smearing.
   - **SD core:** 25 MHz (SprySloth's test core, the default) or 12.5 MHz (the current release). This chooses the timings used for pacing.
   - **Keep pace with the player** (on by default): the converter runs SprySloth's model of the player clock (convert.py `--read-ahead`, with the costs from rle128.py fitted on hardware). It chooses raw, RLE or change frames by when the player will be **ready**, not by size. Any frame that would be shown more than 3 ticks late becomes a repeat frame, so the picture never falls behind the sound.
   - **Write the player (.pgz):** a copy of the K2 player template with the movie's name in it (up to 52 characters, spaces allowed inside). The template is built from the K2 player source (`K2PLAYER`, SprySloth's sd-25mhz-core player with the name slot) (`sh build-k2.sh template`, and `SD12=1` for the 12.5 MHz core); the SD core drop down picks which one is written. Untick it to play with SprySloth's `video.pgz`, which lists every `.vid` file (names up to 52 characters).
4. Audio list: the MP3 bit rates whose bytes fit a frame's 1530-byte space. The highest is the default (128 kbps at 12 fps or more).
5. Output goes to `x16vidprojects/K2/<source name>/`. Copy the `.vid` (and the `.pgz`) to the SD card **root**, preferably onto a freshly formatted card so the file is in one piece.

## What it does

- ffmpeg fits the source to the player's 640 x 352 box (cropped to fill if within 3% of its shape, else black bars), then scales it to the stored size with area averaging.
- ImageMagick makes 255 colours with **no dither**. Index 0 is transparent on the K2, so the colours go in entries 1–255.
- After the frames are counted, ffmpeg makes a constant-bit-rate MP3 that lasts **exactly** as long as the video: frames × ticks / 60. The audio is moved to t = 0 and padded or cut. It is 48 kHz stereo with no ID3v1/v2 tag and no Xing frame. The player feeds the MP3 at a fixed byte rate, so its length must match.
- Repeats shorter than 10 pixels are written as literals, because they are cheaper for the 65816 to decode.
- `K2-WRITER.BM`:
  - While the scene stays the same, each frame is moved onto the palette already on screen (RMS colour error of 6 or less), so change frames can be used.
  - A scene change, or 200 frames, starts a key frame with a new palette. Each of the player's two buffers gets a full frame first.
  - Change frames skip pixels within an RGB distance of 8 of what the player's back buffer shows, and skip stretches of 8 or more pixels. These match SprySloth's `--tol 8` and `BM3_MIN_SKIP`.
  - A frame within that distance of the picture on screen becomes a repeat.
  - After each conversion the summary shows the model's estimate: average and worst load ticks, repeats added for pacing, and frames shown late (but within 3 ticks).
  - It then picks the smallest of RLE key, RLE change, repeat or raw.

## Files (added when the K2 output was made)

- **New:** `K2-WRITER.BM`, `K2PLAY-TEMPLATE.PGZ` and `K2PLAY-TEMPLATE-12.PGZ` (the player built to play `movie.vid`, 25 and 12.5 MHz SD cores, embedded), `K2-FORMAT.md`, `K2TOOLS/`.
- **Changed:**
  - `MM_GLOBALS.BI`: K2 constants and variables.
  - `MOVIEMAKER_EMBEDS.BI`: the player template.
  - `MovieMakerIF.bas`, `MovieMakerDesk.bas`, `MakeX16Movie.bas`: include `K2-WRITER.BM`.
  - `MM_FRONT.BM`, `MM_CALC.BM`, `MM_UI.BM`, `MM_RUN.BM`, `MM_ENGINE.BM`: the K2 choice, MP3 bit rates, `K2` folder, frame scaling, MP3 extraction, and the writer hooks.

## Status

- **Checked here:**
  - The QB64 writer's output passes a checker that follows the player's own header and record tests.
  - Every RLE stream decodes to exactly 56,320 pixels and uses up exactly its stated length.
  - The patched PGZ differs from the original only in the name bytes.
  - `MovieMakerIF.bas` compiles with QB64-PE 4.7.
- **Not yet tested:** on a real K2, and a full conversion through the form.
- **The player is SprySloth's work, MIT licensed.** The templates are built from the author's [sd-25mhz-core source](https://github.com/cmassat/wildbits-video-player/tree/sd-25mhz-core) with one local change: the play-one-file name is a 64 byte, zero terminated slot after the tag `K2NAME64` and a length word, so Movie Maker writes the name there instead of patching fixed offsets. The player's directory records keep 52 characters of a long name, which is why Movie Maker stops at 52.

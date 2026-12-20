# Movie Maker: MiSTer (MiSTeRocket) output

Movie Maker's **MiSTer** output writes an `R88MOVIE` data disk (`.DAT`) for
**[MiSTeRocket](https://github.com/SlithyMatt/misterocket)**, SlithyMatt's MiSTer core built around
the invented ROCKET88 8-bit computer. It also copies the movie player, `R88PLAY.R88`, next to the movie.

The player, its source, a stand-alone converter (`r88movie.py`) and the format are in
**[ROCKET88-MOVIEPLAYER](https://github.com/ahenry3068/ROCKET88-MOVIEPLAYER)** (GPL-3).

## Use

1. Pick **MiSTer (MiSTeRocket core by SlithyMatt)** in the Output type platform drop down.
2. In the Resolution box:
   - **Frame rate:** 10, 12, 12.5, 15 (the default), 20 or 24 fps. 24 fps at the full 320 x 240 plays on a real MiSTer.
   - **Copy the player (R88PLAY.R88) with the movie:** the player is the same for every movie, so one copy on the SD card is enough.
3. The sound is fixed: 8-bit mono at 24414 Hz.
4. The output goes to `x16vidprojects/MISTER-R88/<source name>/`.

## Watching it on a MiSTer

1. Install the MiSTeRocket core from its [releases](https://github.com/SlithyMatt/misterocket/releases): the `.rbf` goes in `_Console`.
2. Copy `R88PLAY.R88` and the movie's `.DAT` to `games/MiSTeRocket/` on the SD card.
3. In the core's OSD, choose **Load Program** → `R88PLAY.R88`, then **Mount Data** → the movie.

The player starts the movie as soon as it's mounted. At the end, **A** or **Start** plays it again.

On a PC, [PLAYMOVIES-VID](https://github.com/ahenry3068/SPV-VIDEOPLAYER) plays `.DAT` movies too, and
so does the MiSTeRocket emulator: `mremu --disk MOVIE.DAT --disk-ro R88PLAY.R88`.

## What it does

- **The picture:** ffmpeg fits the source into 320 x 240 at its own shape. 320 x 240 on a 4:3 screen has square pixels, as in MS-DOS Mode X.
  - A wide picture is letterboxed: 16:9 is 320 x 180, centred on line 30.
  - A narrow picture is pillarboxed (centred across the 320).
- **Colour:** ImageMagick makes 255 colours a frame (no dither unless one is picked in the list). The full 24-bit palette goes into each frame, entries 1–255. Entry 0 is black: the bars.
- **Sound:** ffmpeg makes signed 8-bit mono at 24414 Hz (the core's PCM pitch `$0800`), exactly as long as the video. `R88-WRITER.BM` shares it out along the frames, three frames ahead of the picture.
- **Layout:** every frame is a fixed record (palette, sound, picture) of 512-byte blocks, so the player can stream it from the data disk. About 60 KB a frame for 16:9 and 78 KB for 4:3.
  - A 4:3 movie at 15 fps is about 1.2 MB a second: 4 GB holds about 55 minutes.
- **No splitting:** a movie is never split. The MiSTer's SD card is exFAT, so there's no 4 GB limit.

## Files

- `R88-WRITER.BM`: the writer.
- `R88PLAY.R88`: the player (embedded; written next to the movie). Built from `r88play.asm` in ROCKET88-MOVIEPLAYER with the MiSTeRocket SDK.
- `LICENSE-R88PLAYER.txt`: the player's licence (GPL-3).

## Links

- The MiSTeRocket core: <https://github.com/SlithyMatt/misterocket>
- Its SDK: <https://github.com/SlithyMatt/misterocket/tree/main/sdk>
- The ROCKET88 CPU and assembler: <https://github.com/SlithyMatt/rocket88>
- The movie player and the R88MOVIE format: <https://github.com/ahenry3068/ROCKET88-MOVIEPLAYER>

# X16 Movie Maker

**Make videos for the Commander X16 (and MS-DOS, Amiga, WildBits K2, MEGA65, MiSTer, ZX Spectrum Next, Tandy 1000 and Classic Macintosh) from ordinary video files or DVDs.**
Version 2.5 · MIT-0 licensed · by Anthony W. Henry

The X16 Movie Maker (`MakeX16Movie`) converts MP4, AVI, MOV, MKV, WebM and other common
video files (or chapters straight from a DVD) into **SPV** videos that play on the Commander X16,
plus MS-DOS (VGA, Mode X, 16 color and VESA), Amiga and desktop-only variants. It also makes
**WildBits K2** `.vid` videos (F256BMV1, for SprySloth's K2 video player), **MiSTer** `.DAT` movies (for SlithyMatt's MiSTeRocket core), **ZX Spectrum Next** `.VID` videos (for the `.playvid` dot command in NextZXOS) and **Tandy 1000** `.TVD` videos. It is written in [QB64-PE](https://github.com/QB64-Phoenix-Edition/QB64pe),
with a graphical window built with InForm-PE.

Its companion, the desktop **X16 Movie Player** (`PLAYMOVIES-VID`), which plays SPV videos
and ordinary video files, is in its own repository:
[SPV-VIDEOPLAYER](https://github.com/ahenry3068/SPV-VIDEOPLAYER).

Movie Maker comes in two builds that share one code base: the full **IF edition**
(`MakeX16Movie`) and a smaller **Desktop edition** (`MovieMakerDesk`) that makes only
desktop and palettized videos.

The SPV format itself, and the X16 side library that plays it (**VIDKIT**), are
documented in <https://github.com/ahenry3068/VIDKIT>. This README only summarizes the format.

## The SPV format in brief

An SPV file starts with a header (ID `SPRV`, video type, bits per pixel, frame rate,
sizes, frame count, screen hint and other fields), followed by the frames. Each
frame holds the picture (sprite or bitmap data), usually a palette, and an audio chunk
sized so that audio and video stay in step. The video type number says what the
file is: X16 sprite or bitmap video (standard or sector aligned "high bandwidth"),
desktop video, MS-DOS video, Amiga video. A screen hint (4:3, 16:9, tall, or an exact
aspect ratio) tells a player how to shape the picture. The full definition, with
all video types, the header layout and the audio rate formulas, is in the VIDKIT repository.

## X16 Movie Maker

One main window with every option on it. Pick a source video (or a folder of
existing frames), choose an output type and press **CONVERT**. A preview and progress bar
run while it works, and when it finishes you can **Play** the result.

The window can be resized, from 440 pixels high up to the height of the desktop, and keeps its
shape. While it is being dragged the form is stretched to fit; once the size settles, every
control and font is laid out again at the new size, so the text stays sharp.

### Output types

| Output type | For |
|---|---|
| X16 Sprite video (standard) | Commander X16, played with VIDKIT / the X16 movie player |
| X16 Bitmap video (standard) | Commander X16 |
| X16 High bandwidth sprite / bitmap (sector aligned) | Commander X16, SD card only (not HostFS). Higher frame sizes and data rates |
| Desktop video | Desktop-only extras (NO_LIMITS): larger frames, 24 bit palette, JPEG (MJPG), WebP or PNG frames. Does not play on the X16 |
| VGA / MS-DOS video | MS-DOS, VGA Mode 13h and Mode X (and 16 color). Played with the [PLAYSPV](https://github.com/ahenry3068/MSDOS-SPV-PLAYER) DOS player. Also **VESA 640 x 480 / 800 x 600** (256 colours, played with `PLAYVSPV.EXE`, written next to the video; needs a VBE 2.0 BIOS and XMS) and **Tandy 1000 TVD** (160 x 150 to 160 x 200, 16 colours, for TPLAY; see `README-TANDY.md`) |
| Commodore Amiga video | Amiga |
| WildBits K2 video | F256K2 / Jr2: an `F256BMV1` `.vid` (320 x 176 at 12 fps or 320 x 132 at 15 fps, 255 colours a frame, MP3) and a `.pgz` copy of SprySloth's K2 video player that plays it. See `README-K2.md` and `K2-FORMAT.md` |
| MiSTer video | MiSTer, [MiSTeRocket core](https://github.com/SlithyMatt/misterocket): an `R88MOVIE` `.DAT` data disk (320 x 240 or letterboxed, 255 colours a frame from a 24-bit palette, 8-bit PCM sound, up to 24 fps) and the [ROCKET88 movie player](https://github.com/ahenry3068/ROCKET88-MOVIEPLAYER) `R88PLAY.R88`. See `README-R88.md` |
| ZX Spectrum Next video | ZX Spectrum Next: a `.VID` for the `.playvid` dot command by Allen Albright (aralbrec), which is part of NextZXOS (no player to copy). All six formats: 320 x 240 or 256 x 240 at 16.7 fps with stereo sound, or 256 x 192 at 25 fps with mono; 256 colours a frame from the Next's 512, or Layer 2's fixed colours; 8-bit PCM sound. Past 4 GB it goes on in `NAME2.VID`, ... See `README-ZXN.md` |
| MEGA65 video | MEGA65: a **Juggle65** `.JGL` (320 x 200, 256 colours, Lossless or Cinema codec, PCM / ADPCM sound) with its `.PRG` player and optionally a `.D81`. Encoded by Tiwaz's `juggle65` tool, which Movie Maker runs. See `README-MEGA65.md` |
| MacOS Classic (QuickTime MOV) | Classic Macintosh (68020 or later, System 6.0.7 and up, QuickTime 1.0 or newer): a QuickTime `.MOV` for MoviePlayer, made in one FFmpeg pass (no preview). Cinepak, Apple Video (rpza, FFmpeg 4.4+), Graphics (smc, 256 colours in the Mac system palette, FFmpeg 5.0+) or Animation (rle); 160 x 120 to 640 x 480; 8-bit, 16-bit or IMA 4:1 sound. Written as a plain `.MOV`, a MacBinary `.BIN` (type `MooV`, creator `TVOD`) or both; names up to 31 characters. Manual crop works too |

The **Output type** frame starts with a platform drop down: Commander X16 (the default),
MS-DOS, Commodore Amiga, WildBits K2, MEGA65, MiSTer, ZX Spectrum Next, MacOS Classic and Desktop. Only the formats of the picked platform are
shown, so a normal X16 conversion stays simple. The Desktop-only extras (larger frames, more than
15 fps, JPEG / WebP / PNG frames) apply only to the Desktop platform; X16 types always stay within the
X16 limits.

### Output folders

Everything goes under `x16vidprojects` in your home folder (Documents on Windows), one folder per platform:
`COMMANDER-X16` (with `SPRITEVIDS`, `BITMAP` and `SECTORALIGNED` inside), `AMIGA`, `VGA`, `TANDY`, `K2`,
`MEGA65`, `MISTER-R88`, `ZXNEXT-VID`, `MACOS-CLASSIC`, `DESK-VIDS` and `DVD`.

Older versions kept the X16 folders directly in `x16vidprojects`. The first time this version runs it offers
to move them into `COMMANDER-X16`. If you say no, you can keep the old arrangement, or use the new one with
new empty folders. The choice is kept in `x16vidprojects/FOLDER_LAYOUT.TXT` (delete it to be asked again).

### From DVD

**From DVD...** (in the Source frame) opens the DVD page. Movie Maker finds mounted DVDs
by itself (Linux `/media`, `/run/media`, `/mnt`; macOS `/Volumes`; Windows drive letters), or
**Browse for a DVD...** picks a disc, a mounted ISO image or a copied `VIDEO_TS` folder.

It reads the disc's own tables (`VIDEO_TS.IFO`, `VTS_nn_0.IFO`) and lists the titles (the
longest is marked as the main feature) and their chapters with their lengths. Click a chapter
to pick it or leave it out, or use **Select all** / **Select none**, and choose the audio track.
**Extract to MP4 and use as source** runs ffmpeg on the conversion page (Cancel works) and
writes an H.264 / AAC MP4 with square pixels, deinterlaced when needed, to
`X16VIDPROJECTS/DVD`. That MP4 becomes the source video, and every option works as usual.
An MP4 that was extracted before can be used again without extracting.
When a conversion from it finishes, Movie Maker asks whether to delete that temporary MP4
(No is the default, which keeps it for another conversion).

Only discs without copy protection can be read (home made discs, DVD-R / DVD+R recordings,
copies of such discs). CSS encrypted discs are detected and refused with a message. Read
errors, missing or short VOB files and ffmpeg errors end back on the DVD page with an
explanation, and half made files are removed. Multi-angle titles use the first angle.

### What you can control

- **Picture:** resolution (preset sizes or custom), 1, 2, 4 or 8 bits per pixel,
  number of colors, dithering, a static palette for the whole video or per-frame
  palettes, palette shifting, a 24 bit palette (desktop), 1 bit foreground and background colors.
- **Aspect ratio:** crop options, **Keep original aspect** (stores the exact aspect so players
  show the picture undistorted), and **Mark as TALL video** for 9:16 sources.
- **Manual crop:** choose "Manual crop" in the Crop box and CONVERT opens a page where you draw
  the crop on a frame of the video (any frame time), with a preview of the target screen at the
  output's own pixel count (optionally in its colours), fixed shapes (fill the target screen,
  16:9, 4:3, 1.85:1, 2.39:1 or free) and **Find black bars**. Every crop is done by ffmpeg while
  the frames are extracted, with no extra pass over the video.
- **Audio:** sample rate, 8 or 16 bit, mono or stereo, audio embedded in the video file or
  kept separate, and a pause so you can edit the extracted audio before it is used.
- **Frame rate:** with the audio frame size worked out for you.
- **Conversion engine:** ImageMagick (default), a faster optional encoder (BADMAI's
  `cximg2bin`), fast frame loading, a slow FFmpeg color smoothing pass, and YOLO color
  optimization. Extra ImageMagick or encoder parameters and an external image pre-filter are available for experts.
- **Big videos:** split the output into parts (a part size can be set, for FAT32 SD cards),
  with an optional preview of each part when it completes. Part files are named `-PART-xx`
  and are played in order by the parts player.
- **Compression (desktop videos):** MJPG (JPEG) or WebP frames, each with its own quality setting, or lossless PNG frames:
  24 bit, or 8 bit with a 256 colour palette made by FFmpeg for each frame (chosen in the Color box, Bits per pixel).
- **Convenience:** test play when finished, snapshot of the preview, delete temporary files
  when done, command line options (`-NODEPS`, or a video file or folder).
- Controls that do not apply to the current choice are grayed out or hidden, and a status line
  shows what the current settings add up to, or what is wrong.

The Maker also writes the X16 player programs (`PLAYMOVIES`-style `.PRG` templates, and the
parts player `PLAYPARTS.PRG`) next to videos that need them.

### Requirements

- [QB64-PE](https://github.com/QB64-Phoenix-Edition/QB64pe) 4.8 (the latest release) to build. 4.7 is the oldest that will work.
- [FFmpeg](https://ffmpeg.org/) and `ffprobe` on the PATH.
- [ImageMagick](https://imagemagick.org/) (`magick`) on the PATH.
- Optional: `cximg2bin` (the Badmai encoder; the Windows build `cximg2bin.exe` is included,
  with the author's permission) beside the program, and the `MMFASTFRAME`
  helper (built from `MMFASTFRAME.bas`) for fast frame loading.
- The MS-DOS players `PLAYSPV.EXE` and `PLAYVSPV.EXE` (VESA), the X16 player templates and the
  WildBits K2 player template (`K2PLAY-TEMPLATE.PGZ`) and the MiSTer movie player (`R88PLAY.R88`) are included for embedding.

### Build

1. Open `MakeX16Movie.bas` (IF edition) or `MovieMakerDesk.bas` (Desktop edition) in the QB64-PE IDE and compile.
2. Build the helpers `MMFASTFRAME.bas`, `ASKPLAY.bas` and `WRITE_AMPLAYER.bas` (`.exe` on
   Windows) and put them, `cximg2bin` and the player (`PLAYMOVIES-VID`, from
   [SPV-VIDEOPLAYER](https://github.com/ahenry3068/SPV-VIDEOPLAYER)) beside the Maker.
3. Use the `InForm/` folder from this repository: it holds a small patch to `InForm.ui` and
   should not be replaced by a stock InForm.

Or from the command line: `qb64pe -x MakeX16Movie.bas`.

## Related repositories

- **[VIDKIT](https://github.com/ahenry3068/VIDKIT):** the X16 library that plays SPV videos, and the full SPV format documentation.
- **[SPV-VIDEOPLAYER](https://github.com/ahenry3068/SPV-VIDEOPLAYER):** the desktop X16 Movie Player for SPV, TVD, WildBits K2 and MiSTer videos (and ordinary videos through VLC).
- **[ROCKET88-MOVIEPLAYER](https://github.com/ahenry3068/ROCKET88-MOVIEPLAYER):** the MiSTer movie player (`R88PLAY.R88`) the Maker copies next to MiSTer movies, its source, and the R88MOVIE format.
- **[MSDOS-SPV-PLAYER](https://github.com/ahenry3068/MSDOS-SPV-PLAYER):** the DOS players the Maker writes next to its videos: PLAYSPV (VGA / Mode X), PLAYVSPV (VESA) and TPLAY (Tandy 1000 TVD).

## Credits

- **MEGA65 video (Juggle65):** by **Tiwaz**, MIT licensed. The `.JGL` format, the `juggle65` encoder that Movie Maker runs for MEGA65 output, and the MEGA65 players are his [Juggle65](https://github.com/TiwazM/Juggle65). See `README-MEGA65.md` and `LICENSE-JUGGLE65.txt`.
- **WildBits K2 video player:** by **SprySloth**. The `.pgz` player that Movie Maker writes next to K2 videos is built from his [wildbits-mmu-video-player](https://github.com/cmassat/wildbits-mmu-video-player) source, and the K2 output follows his `convert.py` encoder. See `README-K2.md` and `LICENSE-K2PLAYER.txt`.

- **ZX Spectrum Next video:** the `.VID` format and its player, the `.playvid` dot command, are by **Allen Albright (aralbrec)**, part of the NextZXOS distribution ([source](https://gitlab.com/thesmog358/tbblue), `src/c/DotCommands/playvid`). Movie Maker only writes the files. See `README-ZXN.md`.
- **MiSTeRocket:** the MiSTer core, its emulator and SDK are by **SlithyMatt**: [misterocket](https://github.com/SlithyMatt/misterocket) (GPL-3), with the [ROCKET88](https://github.com/SlithyMatt/rocket88) CPU. The movie player is built with his SDK. See `README-R88.md`.

## Status

Developed and compile-checked on Linux with QB64-PE. Windows builds use the same code but
have not been tested yet.

## License

MIT-0 (MIT No Attribution) for the code in this repository. Third-party components keep their
own licenses. See `LICENSE.md`.

# MEGA65 video (Juggle65)

Movie Maker makes MEGA65 videos in **Juggle65** format (`.JGL`), the format of Tiwaz's
[Juggle65](https://github.com/TiwazM/Juggle65) (MIT licence). The pictures are 320 x 200 with
256 colours and one palette per scene, and the sound is PCM or ADPCM. The stream plays from
the SD card of a stock MEGA65.

Movie Maker does not encode MEGA65 video itself. It runs Tiwaz's `juggle65` command line
encoder on the source video, shows its progress and a live preview, and lists what was written.
The format, the encoder and the MEGA65 players are all his.

## Setting up

1. Put `juggle65` (Linux, macOS) or `juggle65.exe` (Windows) in the Movie Maker folder.
   Movie Maker also looks in a `juggle65` or `Juggle65` folder there, so you can unpack a
   Juggle65 release in place.
2. `juggle65` uses the FFmpeg that Movie Maker already needs, from the PATH.
3. The `juggle65` must have the **front end feed** options (see below). Movie Maker says so if
   the one it finds does not.

Keep `LICENSE-JUGGLE65.txt` with the binary.

## In Movie Maker

Pick **MEGA65** in the Output type drop down. Its own choices then fill the four boxes on the
right:

| Box | Choices |
|---|---|
| Resolution | **Preset**: Classic (16.67 fps PAL / 15 NTSC), Balanced (25 / 30, Juggle65's default), Fast SPI core (50 / 60 fps at 1.5 MB/s, for a core with fast SD access). **Display**: PAL or NTSC. **Picture**: Fit (letterbox), Fill (crop) or Stretch |
| Color | **Codec**: Lossless (exact frames) or Cinema (lossy codebook coding, much smaller), with the Cinema **coarseness** (100 by default, 40 to 300 is the useful range) |
| Timing & audio | **Sound** on or off, **sample rate**, **16 bit**, **8 bit** or **5 bit ADPCM**, **stereo** |
| Conversion engine | Where `juggle65` was found. **Write the player (.PRG)** and **Also write a disk image (.D81)** |

Names: the player opens plain ASCII names of up to 62 characters, ending in `.JGL`. The
movies go to `x16vidprojects/MEGA65/<project>/`.

These Movie Maker features do not apply to MEGA65 video and are greyed out: frames folders as
the source (juggle65 reads the video itself), crop, splitting and pausing to edit the audio. DVD
sources work: the DVD is ripped to an MP4 first, as usual. **Test play** opens the `.JGL` in
PLAYMOVIES-VID, which plays Juggle65 video (Lossless and Cinema, PCM and ADPCM sound; SID tunes
are not played).

## On the MEGA65

Copy the `.JGL`, and the `.D81` if you wrote one, to the SD card. Then type
`MOUNT "NAME.D81"`, `DLOAD "NAME"`, `RUN`. Inside the D81 the name is cut to 16 characters,
and the finished screen shows the exact `DLOAD` name.

You can also use Tiwaz's `JUGGLE65.D81` menu disk, which is in the Juggle65 downloads and can
be made with `juggle65 menu -o JUGGLE65.D81`. It lists and plays every `.JGL` in its folder and
the folders below it.

## The front end feed (juggle65 patch)

`JUGGLE65-PATCH/juggle65-frontend-feed.patch` adds two options to `juggle65 encode` and changes
only `rust/cli/src/main.rs`; the encoder library is untouched:

* `--progress-file FILE`: progress as `key=value` lines (`phase`, `done`, `total`, `frame`),
  ending with `progress=end` and `result=ok|error|cancelled` (and `message=` on an error). The
  file is rewritten as the encode goes, in the same spirit as FFmpeg's `-progress`. Creating
  `FILE.stop` cancels the encode cleanly.
* `--preview-file FILE`: the encoder's newest preview frame, 320 x 200 RGB (192000 bytes,
  row-major). This is the picture the Juggle65 app shows while it encodes.

Both files are written to `FILE.tmp` and then renamed, so Movie Maker never reads half a file.

To build it:

```
git clone https://github.com/TiwazM/Juggle65
cd Juggle65
git apply /path/to/juggle65-frontend-feed.patch
cd rust
cargo build --release -p juggle65
```

The binary is `rust/target/release/juggle65` (`juggle65.exe` on Windows). If Tiwaz takes the
options into Juggle65 itself, any later Juggle65 release will work as it is.

## Credits

Juggle65, the `.JGL` format, the `juggle65` encoder and the MEGA65 players: **Tiwaz**, MIT
licence, https://github.com/TiwazM/Juggle65. The MIT text is in `LICENSE-JUGGLE65.txt`.

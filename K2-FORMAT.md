# F256BMV1 `.vid` format (WildBits K2, SprySloth's MMU video player)

From SprySloth's `convert.py` and `check_vid.py` in [wildbits-mmu-video-player](https://github.com/cmassat/wildbits-mmu-video-player). All numbers are little endian. A sector is 512 bytes.

## Header (sector 0)

| Offset | Size | Contents |
|---|---|---|
| 0 | 8 | `F256BMV1` |
| 8 | 1 | frames per second (12 or 15) |
| 9 | 1 | width / 2 (160) |
| 10 | 1 | stored rows (176 hi-res, 132 lo-res) |
| 11 | 1 | top screen row (32) |
| 12 | 4 | frame count |
| 16 | 1 | sectors per frame (115 hi-res, 88 lo-res) |
| 17 | 2 | MP3 kbps |
| 19 | 4 | sample rate (48000) |
| 23 | 4 | total MP3 bytes |
| 27 | 1 | 60 Hz ticks per frame (5 or 4) |

The rest of the sector is zero.

## Frame blocks (from sector 1)

Each frame is `sectors per frame` sectors:

| Sectors | Contents |
|---|---|
| 0–2 | MP3 slice: a 2-byte length, then up to 1534 bytes |
| 3–4 | palette: 256 entries of B, G, R, 0. Entry 0 is transparent and unused |
| 5 on | pixels, 320 bytes a row, `rows` rows, zero padded to a whole sector |

The MP3 is constant bit rate, 48 kHz stereo, and sliced by the timeline: frame *i* holds bytes `len*i/n` to `len*(i+1)/n` of the whole MP3. Joining the slices gives the original file back.

## Display

Stored frames are 320 x 176 (hi-res) or 320 x 132 (lo-res). The K2 shows 320 x 176 at rows 32–207 of a 320 x 240 bitmap; VICKY doubles it, so it covers 640 x 352 monitor pixels (aspect 1.818 : 1). In lo-res, display row *d* shows stored row `d*132/176`.

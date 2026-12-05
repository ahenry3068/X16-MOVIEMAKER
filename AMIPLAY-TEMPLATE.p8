; AMIPLAY-TEMPLATE - the Amiga SPV player that the Movie Maker writes out next to
; each Amiga video, named after the movie (MOVIE.SPV -> MOVIE), the same way it
; writes VIDPLAY-TEMPLATE.PRG for X16 videos.
; Copyright (c) 2026 Anthony W. Henry
; MIT No Attribution (MIT-0)
;
; It is AMIPLAY with one addition: a built in video file name.
;   - spvname below holds the marker "@@AMIPLAY:SPVNAME@@" padded with "#" to
;     107 characters + 0 (108 bytes).  The writer (WRITE_AMPLAYER, later the
;     Movie Maker itself) finds the marker in the compiled program and writes
;     the video's file name over it, 0 terminated.  No fixed offset: rebuilding
;     this template never breaks the writer.
;   - started with no file name, the program plays that built in video, opened
;     from the program's own folder (GetProgramDir), so "Work:Movies/MAUL"
;     works from any current folder; the .MRK bookmark goes there too.
;   - a file name on the command line still plays that file instead (AMIPLAY).
;   - options work as in AMIPLAY:  MAUL -INFO,  MAUL -LOOP ...
;   - the unpatched template (marker still there) behaves exactly as AMIPLAY.
;   Shell program only (no Workbench icon / start).
;
; Build:  prog8c -target amiga500 AMIPLAY-TEMPLATE.p8   -> AMIPLAY-TEMPLATE
;         (copy the program to the Movie Maker folder for WRITE_AMPLAYER)
;
; ---------------------------------------------------------------------------
; AMIPLAY history:
;
; STAGE 1: open an SPV file and parse its 32 byte header.
; STAGE 2: play the video full screen with Paula audio.  ESC stops.
; STAGE 3: the options, keys, info screen and bookmarks of PLAYSPV (MS-DOS),
;          black borders, coloured text.
;
; Build:  prog8c -target amiga500 AMIPLAY.p8
; Needs:  Kickstart 2.0+ (number printing, console raw mode), a Shell window,
;         8 bit mono audio
;
; Usage:  AMIPLAY <file> [options]        (".SPV" may be left off)
;   -P / -PAUSE        pause on the last frame
;   -INFO / -STATS     show the video information first
;   -LOOP              restart automatically at the end
;   -NOBOOKMARK        ignore bookmarks this run
;   -TIMING            time spent per frame (reading, spare) at the end
;
; Keys while playing (the Shell window must be the active window):
;   ESC quit   SPACE pause   Up/Down volume   Shift+Up/Down audio rate +/- 100 Hz
;   (+ and - also change the rate)   R original rate   F5 loop at the end
;   The Amiga keyboard has no PgUp/PgDn: Shift+Up/Down is the Amiga page key.
;
; Bookmarks: quitting mid video writes the frame number to <name>.MRK (4 byte
; little endian, the same file PLAYSPV writes); the next run resumes there.
; Reaching the end removes it.
;
; How it plays (the OS keeps running, so DOS can stream the file):
;   - the display is taken with LoadView(NULL) and our own copper list
;     (bit plane pointers + colours, patched every frame); sprites are off.
;     Borders are black: ECS/AGA Denise border blank, else copper waits
;     (top and bottom black, left and right stay colour 0 on OCS)
;   - three frame buffers in CHIP RAM: the file is read straight into the one
;     shown two frames ago, so the copper never shows a half read frame
;     (the planes follow each other in the file exactly as in the buffer)
;   - three audio buffers in CHIP RAM; Paula plays one, the next is armed in
;     the reload registers.  The AUD0 interrupt request bit (polled, the OS
;     handler is masked) says the armed block has started: that is the clock.
;     Audio frame k-1 starts -> show video frame k, arm audio frame k
;   - a frame read too late is counted, and the next frame's picture is then
;     skipped (seeked over, its audio still read) so the player catches up
;
; The SPV header is 32 bytes, little endian, packed.  Several of its words and
; its long start on ODD offsets (FrameWidth at 9, NumFrames at 13 ...), and the
; 68000 raises an address error on a word or long access at an odd address.
; So the 32 bytes are read into a byte buffer, copied one byte along into a
; 34 byte structure (pad byte first, so every word and long lands on an even
; offset), and each word and long is then byte swapped to big endian.
;
;   SPV file offset      SpvHeader offset
;   0  ID "SPRV" (4)     1
;   4  VTYPE             5      199 = Amiga planar
;   5  BPP               6      bit planes 1 - 4
;   6  FPS               7
;   7  SpriteWidth       8      (unused here)
;   8  SpriteHeight      9      (unused here)
;   9  FrameWidth  w     10
;   11 FrameHeight w     12
;   13 NumFrames   l     14
;   17 HINT              18     "P" = PAL clock, else NTSC
;   18 VeraRATE          19     (X16 only)
;   19 AudFrmSize  w     20     audio bytes per frame
;   21 XAUD_FLAG         22     "X" = F_FPS / XAUD_BYTE are valid
;   22 XAUD_BYTE         23     bit 5 = 16 bit, bit 4 = stereo
;   23 F_FPS       w     24     exact frame rate * 100
;   25 EXTRA 0-1   w     26     Amiga: Paula period (AUDxPER)
;   27 EXTRA 2-5         28
;   31 PALTAG            32
;                        33     pad
;
; After the header: the lead audio frames, then for every frame k = 1..N the bit
; planes (Width/8 * Height bytes each, plane 0 first), the palette (2^BPP Amiga
; $0RGB words) and one audio frame (none after the last frame).  Audio is
; signed 8 bit.  Audio frame k-1 plays while frame k is shown.
;   audio frame size > 2048:  A0, then  V1 P1 A1,  V2 P2 A2 ...   (lead 0)
;   audio frame size <= 2048: A0 A1, then V1 P1 A2, V2 P2 A3 ...  (lead 1: the
;     X16 fills its 4K audio FIFO with two frames; the Movie Maker always
;     writes it so for these sizes)
;   frame k's planes:  32 + (1+lead)*A + (k-1)*R     (R = planes + palette + audio)
;   audio frame j:     32 + j*A for j <= lead, else 32 + (1+lead)*A + (j-lead-1)*R + planes + palette

%import textio
%import dos
%import exec
%import graphics
%import custom
%import copper

main {
    const ubyte SPV_HDRSIZE = 32
    const ubyte AMIGA_VTYPE = 199
    const long PAL_CLOCK = 3546895
    const long NTSC_CLOCK = 3579545

    ; text pens (Workbench colours 0-7; a 4 colour Workbench has pens 0-3)
    const ubyte PEN_TEXT = 1
    const ubyte PEN_LABEL = 2
    const ubyte PEN_VALUE = 3
    const ubyte PEN_KEY = 3
    const ubyte PEN_MARK = 2

    ; keys
    const ubyte K_NONE = 0
    const ubyte K_ESC = 1
    const ubyte K_SPACE = 2
    const ubyte K_UP = 3
    const ubyte K_DOWN = 4
    const ubyte K_RATEUP = 5
    const ubyte K_RATEDOWN = 6
    const ubyte K_RATERESET = 7
    const ubyte K_F5 = 8
    const ubyte K_OTHER = 9

    struct SpvHeader {          ; 34 bytes, every word and long on an even offset
        ubyte Pad0              ; 0
        ubyte[4] ID             ; 1
        ubyte VType             ; 5
        ubyte BPP               ; 6
        ubyte FPS               ; 7
        ubyte SprW              ; 8
        ubyte SprH              ; 9
        uword Width             ; 10
        uword Height            ; 12
        long NumFrames          ; 14
        ubyte Hint              ; 18
        ubyte VeraRate          ; 19
        uword AudFrmSize        ; 20
        ubyte XAudFlag          ; 22
        ubyte XAudByte          ; 23
        uword F_FPS             ; 24
        uword Period            ; 26
        ubyte[4] Extra          ; 28
        ubyte PalTag            ; 32
        ubyte Pad1              ; 33
    }

    SpvHeader hdr
    ubyte[SPV_HDRSIZE] raw
    str filename = "?" * 112
    str markname = "?" * 116
    str tok = "?" * 112

    ; the built in video name (see the top): DO NOT CHANGE the marker or the length
    str @shared spvname = "@@AMIPLAY:SPVNAME@@########################################################################################"
    bool builtin                        ; playing the built in video (from the program's folder)

    ; options
    bool opt_pause
    bool opt_info
    bool opt_loop
    bool opt_nobookmark
    bool opt_timing

    sub start() {
        if not parse_args() {
            usage()
            sys.exit(5)
        }
        ; the built in video lives next to the program: work in that folder
        pointer oldcd = 0
        if builtin
            oldcd = dos.CurrentDir(dos.GetProgramDir())
        defer {
            if builtin
                void dos.CurrentDir(oldcd)
        }

        pointer fh = open_video()
        if fh == 0 {
            txt.color(PEN_LABEL)
            txt.print(" Invalid filename: ")
            txt.color(PEN_TEXT)
            txt.print(filename)
            txt.nl()
            sys.exit(10)
        }
        defer void dos.Close(fh)

        if dos.Read(fh, &raw, SPV_HDRSIZE as long) != (SPV_HDRSIZE as long) or not parse_header() {
            txt.color(PEN_TEXT)
            txt.print(" ")
            txt.print(filename)
            txt.print(" is not a valid Amiga SPV video.\n")
            sys.exit(10)
        }
        if not audio_ok()
            sys.exit(10)

        inp = dos.Input()
        if dos.IsInteractive(inp) == 0 {
            txt.print("start AMIPLAY from a Shell window\n")
            sys.exit(10)
        }

        make_markname()
        long resume = 0
        if not opt_nobookmark
            resume = read_bookmark()

        void dos.SetMode(inp, 1)                ; console raw mode: keys arrive one by one
        defer void dos.SetMode(inp, 0)

        if opt_info {
            if not info_screen()
                return
            txt.cls()
        }
        txt.nl()
        if resume > 0 {
            mark_info("Resuming from bookmark at frame", resume)
            txt.nl()
            txt.nl()
        }
        if not opt_info {
            legend()
            sys.wait(190)                       ; 3.8 seconds, as PLAYSPV
        } else if resume > 0 {
            sys.wait(75)
        }
        flush_keys()

        if not alloc_buffers() {
            txt.print("not enough CHIP memory\n")
            sys.exit(20)
        }
        defer free_buffers()
        if not build_copper()
            sys.exit(20)

        ; ---- play (the display is ours from here until give_display)
        long first = resume + 1
        take_display()
        repeat {
            play(fh, first)
            first = 1
            if quit or read_error or not opt_loop
                break
        }
        if opt_pause and not quit and cur_frame >= hdr.NumFrames
            void wait_key()
        give_display()

        ; ---- bookmark: ESC saves it, reaching the end removes it
        bool marked = false
        if not opt_nobookmark {
            if quit and cur_frame > 0 and cur_frame < hdr.NumFrames
                marked = write_bookmark(cur_frame)
            else
                void dos.DeleteFile(markname)
        }

        txt.color(PEN_TEXT)
        if read_error
            txt.print("\n read error\n")
        if opt_timing
            timing_report()
        if marked {
            txt.nl()
            mark_info("Bookmark saved at frame", cur_frame)
            txt.color(PEN_TEXT)
            txt.print("  ")
            txt.print(markname)
            txt.nl()
        }
        txt.color(PEN_TEXT)
        txt.nl()
    }

    ; ================================================================== command line

    sub parse_args() -> bool {
        ; options anywhere, the first other word is the file name ("..." allowed)
        opt_pause = false
        opt_info = false
        opt_loop = false
        opt_nobookmark = false
        opt_timing = false
        filename[0] = 0
        ^^ubyte a = sys.arguments
        if a == 0
            return false
        ubyte i = 0
        repeat {
            while a[i] == ' ' or a[i] == '\t'
                i++
            if a[i] == 0 or a[i] == '\n'
                break
            ubyte n = 0
            if a[i] == '"' {
                i++
                while a[i] != 0 and a[i] != '"' and a[i] != '\n' and n < 107 {
                    tok[n] = a[i]
                    n++
                    i++
                }
                if a[i] == '"'
                    i++
            } else {
                while a[i] != 0 and a[i] != ' ' and a[i] != '\t' and a[i] != '\n' and n < 107 {
                    tok[n] = a[i]
                    n++
                    i++
                }
            }
            tok[n] = 0
            if tok[0] == '-' {
                upper(tok)
                if tok == "-P" or tok == "-PAUSE"
                    opt_pause = true
                else if tok == "-INFO" or tok == "-STATS"
                    opt_info = true
                else if tok == "-LOOP"
                    opt_loop = true
                else if tok == "-NOBOOKMARK" or tok == "-NOBOOKMARKS"
                    opt_nobookmark = true
                else if tok == "-TIMING"
                    opt_timing = true
                else {
                    txt.print(" unknown option ")
                    txt.print(tok)
                    txt.nl()
                    return false
                }
            } else if filename[0] == 0 {
                ubyte j = 0
                while tok[j] != 0 {
                    filename[j] = tok[j]
                    j++
                }
                filename[j] = 0
            }
        }
        builtin = false
        ; read through a pointer: the compiler must not treat the marker as constant
        pointer sp = &spvname
        if filename[0] == 0 and sp[0] != '@' and sp[0] != 0 {
            ; no name given: the built in one (patched by the writer)
            ubyte k = 0
            while sp[k] != 0 and k < 107 {
                filename[k] = sp[k]
                k++
            }
            filename[k] = 0
            builtin = true
        }
        return filename[0] != 0
    }

    sub upper(str s) {
        ubyte i = 0
        while s[i] != 0 {
            if s[i] >= 'a' and s[i] <= 'z'
                s[i] -= 32
            i++
        }
    }

    sub usage() {
        txt.nl()
        txt.color(PEN_TEXT)
        txt.print(" Usage:")
        txt.color(PEN_LABEL)
        txt.print(" AMIPLAY-TEMPLATE <filename> [options]\n")
        txt.color(PEN_TEXT)
        txt.print("  (Plays an Amiga SPV video file.)\n\n")
        txt.color(PEN_LABEL)
        txt.bold()
        txt.print(" VALID OPTIONS\n")
        txt.normal()
        txt.color(PEN_TEXT)
        txt.print(" -------------\n")
        opt_line("          -P", " (pause on last frame)")
        opt_line("       -INFO", " (print video info)")
        opt_line(" -NOBOOKMARK", " (ignore bookmarks this run)")
        opt_line("       -LOOP", " (restart automatically at the end)")
        opt_line("     -TIMING", " (show time spent per frame at the end)")
        txt.color(PEN_TEXT)
    }

    sub opt_line(str o, str what) {
        txt.color(PEN_KEY)
        txt.print(o)
        txt.color(PEN_TEXT)
        txt.print(what)
        txt.nl()
    }

    sub open_video() -> pointer {
        ; a name without an extension: first with ".SPV" added (the player next to the
        ; video has the video's name without the extension), else as given
        pointer fh
        ubyte n = 0
        bool hasdot = false
        while filename[n] != 0 {
            if filename[n] == '.'
                hasdot = true
            if filename[n] == '/' or filename[n] == ':'
                hasdot = false
            n++
        }
        if not hasdot and n <= 104 {
            filename[n] = '.'
            filename[n+1] = 'S'
            filename[n+2] = 'P'
            filename[n+3] = 'V'
            filename[n+4] = 0
            fh = dos.Open(filename, dos.MODE_OLDFILE)
            if fh != 0
                return fh
            filename[n] = 0
        }
        return dos.Open(filename, dos.MODE_OLDFILE)
    }

    ; ================================================================== header

    sub parse_header() -> bool {
        pointer hb = &hdr

        if ((hb as long) & 1) != 0 {
            txt.print("internal: header structure on an odd address\n")
            return false
        }

        ; copy the 32 file bytes one byte along: file byte i -> structure byte i+1
        hb[0] = 0
        ubyte i
        for i in 0 to SPV_HDRSIZE-1
            hb[i+1] = raw[i]
        hb[33] = 0

        ; little endian (file) -> big endian (68000)
        swap16(hb + 10)                     ; Width
        swap16(hb + 12)                     ; Height
        swap32(hb + 14)                     ; NumFrames
        swap16(hb + 20)                     ; AudFrmSize
        swap16(hb + 24)                     ; F_FPS
        swap16(hb + 26)                     ; Period

        ; checks
        if hdr.ID[0] != iso:'S' or hdr.ID[1] != iso:'P' or hdr.ID[2] != iso:'R' or hdr.ID[3] != iso:'V' {
            txt.print("not an SPV video (no SPRV tag)\n")
            return false
        }
        if hdr.VType != AMIGA_VTYPE {
            txt.print("not an Amiga SPV video, VTYPE ")
            txt.print_ub(hdr.VType)
            txt.nl()
            return false
        }
        if hdr.BPP < 1 or hdr.BPP > 4 {
            txt.print("unsupported bit planes: ")
            txt.print_ub(hdr.BPP)
            txt.nl()
            return false
        }
        if hdr.Width == 0 or hdr.Height == 0 or (hdr.Width & 15) != 0 {
            txt.print("bad frame size (width must be a multiple of 16)\n")
            return false
        }
        if hdr.NumFrames <= 0 {
            txt.print("no frames in the header\n")
            return false
        }
        return true
    }

    sub swap16(pointer p) {
        ubyte t = p[0]
        p[0] = p[1]
        p[1] = t
    }

    sub swap32(pointer p) {
        ubyte t = p[0]
        p[0] = p[3]
        p[3] = t
        t = p[1]
        p[1] = p[2]
        p[2] = t
    }

    ; ================================================================== audio setup

    long hdrclock                       ; the clock the period was made for
    long myclock                        ; this machine's Paula clock
    uword period                        ; Paula period now (keys change it)
    uword orig_period
    uword aud_words                     ; Paula length of one audio frame
    ubyte volume

    sub audio_ok() -> bool {
        if hdr.XAudFlag == iso:'X' and (hdr.XAudByte & %00110000) != 0 {
            txt.print("only 8 bit mono audio is played so far\n")
            return false
        }
        ; Paula plays words: an odd audio frame size loses its last byte (one sample a
        ; frame); each buffer still holds the whole frame, at an even address
        if hdr.AudFrmSize < 2 {
            txt.print("bad audio frame size\n")
            return false
        }
        aud_words = hdr.AudFrmSize >> 1

        ; the period was made for the clock in HINT; convert it to this machine's clock
        hdrclock = NTSC_CLOCK
        if hdr.Hint == iso:'P' or hdr.Hint == iso:'p'
            hdrclock = PAL_CLOCK
        myclock = NTSC_CLOCK
        if machine_pal()
            myclock = PAL_CLOCK
        long per = hdr.Period as long
        if per < 124 {
            ; no period stored: rate = audio bytes a frame * frames a second
            long rate = (hdr.AudFrmSize as long) * (hdr.FPS as long)
            if rate == 0
                return false
            per = hdrclock / rate
        }
        per = (per * myclock) / hdrclock
        if per < 124
            per = 124
        period = per as uword
        orig_period = period
        volume = 64
        return true
    }

    sub machine_pal() -> bool {
        pointer execbase = peekl(4) as pointer
        return peek(execbase + $212) == 50     ; ExecBase.VBlankFrequency
    }

    sub sample_rate() -> long {
        return myclock / (period as long)
    }

    sub set_rate(long rate) {
        if rate < 2000
            rate = 2000
        long per = myclock / rate
        if per < 124
            per = 124
        if per > 65535
            per = 65535
        period = per as uword
        custom.AUD0PER = period
        custom.AUD1PER = period
    }

    sub set_volume(ubyte v) {
        if v > 64
            v = 64
        volume = v
        custom.AUD0VOL = volume
        custom.AUD1VOL = volume
    }

    ; ================================================================== info screen

    sub fps100() -> long {
        ; frames a second * 100
        if hdr.XAudFlag == iso:'X' and hdr.F_FPS != 0
            return hdr.F_FPS as long
        return (hdr.FPS as long) * 100
    }

    sub print2(long v) {
        if v < 10
            txt.chrout('0')
        txt.print_l(v)
    }

    sub print_time(long frame) {
        ; h:mm:ss of a frame number
        long f = fps100()
        long t = 0
        if f > 0
            t = (frame * 100) / f
        long h = t / 3600
        t -= h * 3600
        long m = t / 60
        long s = t - m * 60
        txt.color(PEN_TEXT)
        txt.print_l(h)
        txt.color(PEN_MARK)
        txt.chrout(':')
        txt.color(PEN_TEXT)
        print2(m)
        txt.color(PEN_MARK)
        txt.chrout(':')
        txt.color(PEN_TEXT)
        print2(s)
    }

    sub mark_info(str msg, long frame) {
        ; "<msg>: <frame> (h:mm:ss)"
        txt.color(PEN_LABEL)
        txt.print(" ")
        txt.print(msg)
        txt.color(PEN_MARK)
        txt.chrout(':')
        txt.color(PEN_VALUE)
        txt.chrout(' ')
        txt.print_l(frame)
        txt.color(PEN_TEXT)
        txt.print(" (")
        print_time(frame)
        txt.color(PEN_TEXT)
        txt.chrout(')')
    }

    sub label(str l) {
        txt.color(PEN_LABEL)
        txt.print(l)
        txt.color(PEN_VALUE)
    }

    sub key_line(str k, str action) {
        txt.color(PEN_KEY)
        txt.print(k)
        txt.color(PEN_TEXT)
        txt.print(" - ")
        txt.print(action)
        txt.nl()
    }

    sub legend() {
        key_line("        SPC", "Pause")
        key_line("         F5", "Loop")
        key_line("        ESC", "Exit")
        key_line("   Shift+Up", "Audio rate up")
        key_line(" Shift+Down", "Audio rate down")
        key_line("          R", "Original rate")
        txt.nl()
        key_line("    Up/Down", "Volume")
    }

    sub info_screen() -> bool {
        ; false = ESC (exit to the Shell)
        txt.cls()
        txt.nl()
        label("   SPV Video File: ")
        txt.print(filename)
        txt.nl()
        txt.nl()
        label("            VTYPE: ")
        txt.print_ub(hdr.VType)
        txt.nl()
        label("       FRAME TYPE: ")
        txt.print("Amiga planar, ")
        txt.print_ub(hdr.BPP)
        txt.print(" bit planes (")
        txt.print_uw((1 as uword) << hdr.BPP)
        txt.print(" colours)\n\n")

        label("     TOTAL Frames: ")
        txt.print_l(hdr.NumFrames)
        txt.nl()
        label("       Frame Rate: ")
        long f = fps100()
        txt.print_l(f / 100)
        txt.chrout('.')
        print2(f % 100)
        txt.color(PEN_TEXT)
        txt.print(" fps\n")
        label("        Play Time: ")
        print_time(hdr.NumFrames)
        txt.nl()
        txt.nl()

        label("      FRAME Width: ")
        txt.print_uw(hdr.Width)
        txt.nl()
        label("     FRAME Height: ")
        txt.print_uw(hdr.Height)
        txt.nl()
        txt.nl()

        label(" Audio Chunk size: ")
        txt.print_uw(hdr.AudFrmSize)
        txt.color(PEN_TEXT)
        txt.print(" bytes\n")
        label("  PCM Sample rate: ")
        txt.print_l(sample_rate())
        txt.color(PEN_TEXT)
        txt.print(" Hz  (Paula period ")
        txt.print_uw(period)
        txt.print(", made for ")
        if hdrclock == PAL_CLOCK
            txt.print("PAL")
        else
            txt.print("NTSC")
        txt.print(", this Amiga is ")
        if myclock == PAL_CLOCK
            txt.print("PAL")
        else
            txt.print("NTSC")
        txt.print(")\n\n")

        txt.color(PEN_LABEL)
        txt.bold()
        txt.print(" Keys During Playback\n")
        txt.normal()
        txt.color(PEN_TEXT)
        txt.print(" --------------------\n")
        legend()
        txt.nl()
        txt.color(PEN_TEXT)
        txt.print(" [")
        txt.color(PEN_KEY)
        txt.print("ESC")
        txt.color(PEN_TEXT)
        txt.print("] - Exit to the Shell.\n\n")
        txt.print(" Press any other key to play the video.\n")
        return wait_key() != K_ESC
    }

    ; ================================================================== keys

    pointer inp                         ; the Shell window (console, raw mode)

    sub get_byte() -> ubyte {
        ubyte c = 0
        void dos.Read(inp, &c, 1)
        return c
    }

    sub read_key() -> ubyte {
        ; one key from the console (a byte is waiting); CSI sequences decoded
        ubyte c = get_byte()
        when c {
            27 -> return K_ESC
            ' ' -> return K_SPACE
            'r', 'R' -> return K_RATERESET
            '+' -> return K_RATEUP
            '-' -> return K_RATEDOWN
            $9b -> {
                ; CSI <parameters> <final byte $40-$7e>
                ubyte first = 0
                ubyte n = 0
                repeat {
                    c = get_byte()
                    if n == 0
                        first = c
                    n++
                    if (c >= $40 and c <= $7e) or n > 8
                        break
                }
                if n == 1 {
                    when c {
                        'A' -> return K_UP
                        'B' -> return K_DOWN
                        'T' -> return K_RATEUP          ; Shift+Up
                        'S' -> return K_RATEDOWN        ; Shift+Down
                    }
                }
                if c == '~' and first == '4' and n == 2
                    return K_F5
                return K_OTHER
            }
        }
        return K_OTHER
    }

    sub poll_key() -> ubyte {
        if (exec.SetSignal(0, dos.SIGBREAKF_CTRL_C) & dos.SIGBREAKF_CTRL_C) != 0
            return K_ESC
        if dos.WaitForChar(inp, 0) == 0
            return K_NONE
        return read_key()
    }

    sub wait_key() -> ubyte {
        repeat {
            if (exec.SetSignal(0, dos.SIGBREAKF_CTRL_C) & dos.SIGBREAKF_CTRL_C) != 0
                return K_ESC
            if dos.WaitForChar(inp, 100000) != 0
                return read_key()
        }
    }

    sub flush_keys() {
        while dos.WaitForChar(inp, 0) != 0
            void get_byte()
    }

    ; ================================================================== bookmarks (.MRK)

    ubyte[4] markbuf

    sub make_markname() {
        ; the video name with its extension changed to .MRK
        ubyte i = 0
        ubyte dot = 255
        while filename[i] != 0 {
            markname[i] = filename[i]
            if filename[i] == '.'
                dot = i
            if filename[i] == '/' or filename[i] == ':'
                dot = 255
            i++
        }
        if dot != 255
            i = dot
        markname[i] = '.'
        markname[i+1] = 'M'
        markname[i+2] = 'R'
        markname[i+3] = 'K'
        markname[i+4] = 0
    }

    sub read_bookmark() -> long {
        ; the frames already seen (the number PLAYSPV stores), 0 = none
        pointer f = dos.Open(markname, dos.MODE_OLDFILE)
        if f == 0
            return 0
        long n = dos.Read(f, &markbuf, 4)
        void dos.Close(f)
        if n != 4
            return 0
        long v = (markbuf[0] as long) | ((markbuf[1] as long) << 8) | ((markbuf[2] as long) << 16) | ((markbuf[3] as long) << 24)
        if v < 0 or v >= hdr.NumFrames
            return 0
        return v
    }

    sub write_bookmark(long v) -> bool {
        markbuf[0] = (v & $ff) as ubyte
        markbuf[1] = ((v >> 8) & $ff) as ubyte
        markbuf[2] = ((v >> 16) & $ff) as ubyte
        markbuf[3] = ((v >> 24) & $ff) as ubyte
        pointer f = dos.Open(markname, dos.MODE_NEWFILE)
        if f == 0
            return false
        long n = dos.Write(f, &markbuf, 4)
        void dos.Close(f)
        return n == 4
    }

    ; ================================================================== buffers and display

    long plane_bytes                    ; Width/8 * Height
    long video_bytes                    ; plane_bytes * BPP (one frame buffer)
    long rec_bytes                      ; one record: planes + palette + audio
    ubyte lead                          ; 1 = two audio frames after the header (audio frame <= 2048)
    uword ncolours                      ; 2^BPP
    pointer vidmem                      ; 3 frame buffers (CHIP)
    pointer audmem                      ; 4 audio buffers + 4 silent bytes (CHIP)
    long[3] vid
    long[4] aud
    pointer silence
    pointer armed                       ; the audio block in Paula's reload registers
    uword planeslots                    ; copper value slot of BPL1PTH
    uword col0slot                      ; copper value slot of colour 0 inside the picture
    uword colslots                      ; copper value slot of COLOR00 (colours 1.. follow)
    uword[16] pal                       ; palette of the frame being read
    pointer oldview
    uword olddma
    uword oldint

    sub alloc_buffers() -> bool {
        plane_bytes = ((hdr.Width >> 3) as long) * (hdr.Height as long)
        video_bytes = plane_bytes * (hdr.BPP as long)
        ncolours = (1 as uword) << hdr.BPP
        rec_bytes = video_bytes + (ncolours as long) + (ncolours as long) + (hdr.AudFrmSize as long)
        lead = 0
        if hdr.AudFrmSize <= 2048
            lead = 1
        vidmem = exec.AllocMem(video_bytes + video_bytes + video_bytes, exec.MEMF_CHIP | exec.MEMF_CLEAR)
        if vidmem == 0
            return false
        long ab = ((hdr.AudFrmSize + 1) & $fffe) as long    ; even: Paula needs word addresses
        audmem = exec.AllocMem(ab + ab + ab + ab + 4, exec.MEMF_CHIP | exec.MEMF_CLEAR)
        if audmem == 0 {
            exec.FreeMem(vidmem, video_bytes + video_bytes + video_bytes)
            vidmem = 0
            return false
        }
        vid[0] = vidmem as long
        vid[1] = (vidmem + video_bytes) as long
        vid[2] = (vidmem + video_bytes + video_bytes) as long
        aud[0] = audmem as long
        aud[1] = (audmem + ab) as long
        aud[2] = (audmem + ab + ab) as long
        aud[3] = (audmem + ab + ab + ab) as long
        silence = audmem + ab + ab + ab + ab
        return true
    }

    sub free_buffers() {
        if vidmem != 0
            exec.FreeMem(vidmem, video_bytes + video_bytes + video_bytes)
        if audmem != 0 {
            long ab = ((hdr.AudFrmSize + 1) & $fffe) as long
            exec.FreeMem(audmem, ab + ab + ab + ab + 4)
        }
        vidmem = 0
        audmem = 0
    }

    sub border_blank_ok() -> bool {
        ; ECS Denise ($FC) or AGA Lisa ($x8) can blank the border; OCS Denise cannot.
        ; (An ECS Agnus with an OCS Denise is common, so test Denise itself.)
        ubyte id = lsb(custom.DENISEID)
        repeat 31 {
            if lsb(custom.DENISEID) != id
                return false
        }
        return id == $fc or (id & $0f) == $08
    }

    sub build_copper() -> bool {
        word voff = 0
        word lines = 200
        if machine_pal()
            lines = 256
        if (hdr.Height as word) < lines
            voff = (lines - (hdr.Height as word)) / 2
        ^^custom.DisplayRegs regs = custom.compute_display(hdr.Width as word, hdr.Height as word, hdr.Width as word, hdr.BPP, custom.DISPLAY_DEFAULT, voff)
        if regs == 0 {
            txt.print("this frame size cannot be displayed\n")
            return false
        }
        bool ocs = custom.detect_chipset() == custom.CHIPSET::OCS
        bool blank = border_blank_ok()

        copper.init(&copperdata.list, len(copperdata.list))
        planeslots = copper.attach_planes(hdr.BPP)
        if not ocs {
            void copper.move($01fc, regs.fmode)
            void copper.move($01e4, regs.diwhigh)
        }
        if blank {
            void copper.move($0100, regs.bplcon0 | 1)     ; ECSENA
            void copper.move($0106, $0020)                ; BPLCON3: BRDRBLNK, border black
        } else {
            void copper.move($0100, regs.bplcon0)
        }
        void copper.move($0102, 0)
        void copper.move($0104, 0)
        void copper.move($008e, regs.diwstrt)
        void copper.move($0090, regs.diwstop)
        void copper.move($0092, regs.ddfstrt)
        void copper.move($0094, regs.ddfstop)
        void copper.move($0108, regs.bpl1mod)
        void copper.move($010a, regs.bpl2mod)
        colslots = copper.move($0180, 0)
        uword c
        for c in 1 to ncolours-1
            void copper.move($0180 + c + c, 0)
        void copper.move($0096, $8300)      ; DMACON: SET | DMAEN | BPLEN
        col0slot = colslots
        if not blank {
            ; OCS: colour 0 black above and below the picture, the frame's colour 0 inside
            uword vstart = (regs.diwstrt >> 8) & $ff
            uword vstop = vstart + hdr.Height
            copper.wait(vstart as ubyte, 7)
            col0slot = copper.move($0180, 0)
            if vstop > 255 {
                copper.wait($ff, $6f)       ; past line 255 ($FFDF)
                copper.wait((vstop - 256) as ubyte, 7)
            } else {
                copper.wait(vstop as ubyte, 7)
            }
            void copper.move($0180, 0)
        }
        copper.end()
        if copper.overflows != 0 {
            txt.print("internal: copper list too small\n")
            return false
        }
        return true
    }

    sub take_display() {
        oldview = peekl(sys.GfxBase + $22) as pointer    ; GfxBase.ActiView
        olddma = custom.DMACONR
        oldint = custom.INTENAR & (custom.INTF_AUD0 | custom.INTF_AUD1)
        ^^graphics.View noview = 0
        graphics.LoadView(noview)
        graphics.WaitTOF()
        graphics.WaitTOF()
        custom.DMACON = custom.DMAF_SPRITE                      ; sprites off
        custom.COP1LC = &copperdata.list
        custom.COPJMP1 = 0
        custom.INTENA = custom.INTF_AUD0 | custom.INTF_AUD1    ; we poll the request bit ourselves
    }

    sub give_display() {
        stop_audio()
        if oldint != 0
            custom.INTENA = custom.INTF_SETCLR | oldint
        if custom.detect_chipset() == custom.CHIPSET::AGA
            custom.FMODE = 0
        custom.COP1LC = peekl(sys.GfxBase + $26) as pointer     ; GfxBase.copinit
        custom.COPJMP1 = 0
        if (olddma & custom.DMAF_SPRITE) != 0
            custom.DMACON = custom.DMAF_SETCLR | custom.DMAF_SPRITE
        graphics.LoadView(oldview as ^^graphics.View)
        graphics.WaitTOF()
        graphics.WaitTOF()
    }

    sub show(ubyte vbuf) {
        ; point the copper list at frame buffer vbuf and load the palette from pal[]
        pointer base = vid[vbuf] as pointer
        ubyte p
        for p in 0 to hdr.BPP-1 {
            uword slot = planeslots + (p as uword) * 4
            copper.set(slot, msw(base))
            copper.set(slot+2, lsw(base))
            base += plane_bytes
        }
        copper.set(col0slot, pal[0])
        uword c
        for c in 1 to ncolours-1
            copper.set(colslots + c + c, pal[c])
    }

    ; ================================================================== audio

    sub arm(pointer buf, uword words) {
        ; Paula channels 0 (left) and 1 (right) take this block when the current one ends
        armed = buf
        custom.AUD0PT = buf
        custom.AUD0LEN = words
        custom.AUD1PT = buf
        custom.AUD1LEN = words
    }

    sub start_audio(pointer buf) {
        ; start buf now and wait until Paula has taken it
        custom.DMACON = custom.DMAF_AUD0 | custom.DMAF_AUD1
        custom.AUD0PER = period
        custom.AUD1PER = period
        custom.AUD0VOL = volume
        custom.AUD1VOL = volume
        arm(buf, aud_words)
        custom.INTREQ = custom.INTF_AUD0 | custom.INTF_AUD1
        custom.DMACON = custom.DMAF_SETCLR | custom.DMAF_AUD0 | custom.DMAF_AUD1
        wait_block()
    }

    sub stop_audio() {
        custom.DMACON = custom.DMAF_AUD0 | custom.DMAF_AUD1
        custom.AUD0VOL = 0
        custom.AUD1VOL = 0
        custom.INTREQ = custom.INTF_AUD0 | custom.INTF_AUD1
    }

    sub wait_block() {
        ; wait for Paula to start the armed block, then clear the request
        repeat {
            if (custom.INTREQR & custom.INTF_AUD0) != 0
                break
        }
        custom.INTREQ = custom.INTF_AUD0
    }

    ; ================================================================== reading

    sub read_full(pointer fh, pointer buf, long size) -> bool {
        long done = 0
        while done < size {
            long n = dos.Read(fh, buf + done, size - done)
            if n <= 0
                return false
            done += n
        }
        return true
    }

    sub read_frame(pointer fh, long k, bool picture) -> bool {
        ; video frame k into frame buffer k % 3 and its palette into pal[] (or seek
        ; over both when picture is false), then the audio frame that follows it,
        ; k + lead (none after the last frame), into audio buffer (k + lead) % 4
        ubyte b = (k % 3) as ubyte
        if picture {
            if not read_full(fh, vid[b] as pointer, video_bytes)
                return false
            if not read_full(fh, &pal, (ncolours + ncolours) as long)
                return false
        } else {
            if dos.Seek(fh, video_bytes + (ncolours as long) + (ncolours as long), dos.OFFSET_CURRENT) < 0
                return false
        }
        if k < hdr.NumFrames {
            if not read_full(fh, aud[((k + lead) % 4) as ubyte] as pointer, hdr.AudFrmSize as long)
                return false
        }
        return true
    }

    ; ================================================================== play

    long cur_frame                      ; the frame on screen (1 based)
    bool quit
    bool read_error
    ; -TIMING (CIA-B TOD counts scan lines, 64 us each)
    long st_frames
    long st_late
    long st_skipped
    long st_read
    long st_spare
    long st_minspare = $7fffffff

    sub tod() -> long {
        return custom.tod_read(custom.CIA::B) & $ffffff
    }

    sub since(long t) -> long {
        return (tod() - t) & $ffffff
    }

    sub play(pointer fh, long s) {
        ; play from frame s (1 based) to the end, ESC or a read error
        long n = hdr.NumFrames
        quit = false
        read_error = false

        ; audio frame s-1 (and s with lead), then frame s
        if not read_audio(fh, s - 1) {
            read_error = true
            return
        }
        if lead != 0 and not read_audio(fh, s) {
            read_error = true
            return
        }
        long vpos = (SPV_HDRSIZE as long) + ((1 + lead) as long) * (hdr.AudFrmSize as long) + (s - 1) * rec_bytes
        if dos.Seek(fh, vpos, dos.OFFSET_BEGINNING) < 0 or not read_frame(fh, s, true) {
            read_error = true
            return
        }
        ubyte b = (s % 3) as ubyte
        show(b)
        start_audio(aud[((s - 1) % 4) as ubyte] as pointer)    ; audio frame s-1 has started: frame s is up
        cur_frame = s
        st_frames++
        if s < n
            arm(aud[(s % 4) as ubyte] as pointer, aud_words)
        else
            arm(silence, 2)

        bool skip_next = false
        long k = s + 1
        while k <= n {
            long t0 = tod()
            bool picture = not skip_next
            if not read_frame(fh, k, picture) {
                read_error = true
                break
            }
            long t1 = tod()
            if opt_timing
                st_read += (t1 - t0) & $ffffff

            ; keys
            ubyte key = poll_key()
            when key {
                K_ESC -> {
                    quit = true
                    break
                }
                K_SPACE -> {
                    if not pause()
                        break
                    t1 = tod()
                }
                K_UP -> set_volume(volume + 4)
                K_DOWN -> {
                    if volume >= 4
                        set_volume(volume - 4)
                    else
                        set_volume(0)
                }
                K_RATEUP -> set_rate(sample_rate() + 100)
                K_RATEDOWN -> set_rate(sample_rate() - 100)
                K_RATERESET -> {
                    period = orig_period
                    custom.AUD0PER = period
                    custom.AUD1PER = period
                }
                K_F5 -> opt_loop = true
            }

            skip_next = false
            if (custom.INTREQR & custom.INTF_AUD0) != 0 {
                ; audio frame k-1 started before frame k was in: late, skip the next picture
                st_late++
                skip_next = true
            }
            wait_block()                        ; audio frame k-1 has started
            if opt_timing {
                long sp = since(t1)
                st_spare += sp
                if not skip_next and sp < st_minspare
                    st_minspare = sp
            }
            b = (k % 3) as ubyte
            if picture {
                show(b)
                cur_frame = k
                st_frames++
            } else {
                st_skipped++
            }
            if k < n
                arm(aud[(k % 4) as ubyte] as pointer, aud_words)
            else
                arm(silence, 2)
            k++
        }
        if not quit and not read_error {
            wait_block()                        ; the last audio frame has played out
            cur_frame = n
        }
        stop_audio()
    }

    sub read_audio(pointer fh, long j) -> bool {
        ; audio frame j into audio buffer j % 4 (seeks to it)
        long a = hdr.AudFrmSize as long
        long pos
        if j <= (lead as long)
            pos = (SPV_HDRSIZE as long) + j * a
        else
            pos = (SPV_HDRSIZE as long) + ((1 + lead) as long) * a + (j - (lead as long) - 1) * rec_bytes + rec_bytes - a
        if dos.Seek(fh, pos, dos.OFFSET_BEGINNING) < 0
            return false
        return read_full(fh, aud[(j % 4) as ubyte] as pointer, a)
    }

    sub pause() -> bool {
        ; SPACE again resumes (false = ESC).  Paula is stopped; on resume the armed
        ; block (the next frame's sound) starts at once and the picture follows it.
        stop_audio()
        repeat {
            ubyte key = wait_key()
            if key == K_ESC {
                quit = true
                return false
            }
            if key == K_SPACE
                break
        }
        pointer next = armed
        custom.AUD0PER = period
        custom.AUD1PER = period
        custom.AUD0VOL = volume
        custom.AUD1VOL = volume
        custom.AUD0PT = next
        custom.AUD1PT = next
        custom.INTREQ = custom.INTF_AUD0 | custom.INTF_AUD1
        custom.DMACON = custom.DMAF_SETCLR | custom.DMAF_AUD0 | custom.DMAF_AUD1
        ; Paula raises the request as it takes the block: the frame loop's
        ; wait_block() sees it and shows the next frame
        return true
    }

    ; ================================================================== -TIMING

    sub print_ms(long lines) {
        ; scan lines (64 us) as milliseconds with one decimal
        long t = (lines * 64) / 100           ; tenths of a millisecond
        txt.print_l(t / 10)
        txt.chrout('.')
        txt.print_l(t % 10)
        txt.print(" ms")
    }

    sub timing_report() {
        txt.nl()
        txt.color(PEN_LABEL)
        txt.bold()
        txt.print(" TIMING\n")
        txt.normal()
        txt.color(PEN_TEXT)
        long frames = st_frames + st_skipped
        if frames == 0
            frames = 1
        label("     frames shown: ")
        txt.print_l(st_frames)
        txt.nl()
        label("          skipped: ")
        txt.print_l(st_skipped)
        txt.nl()
        label("             late: ")
        txt.print_l(st_late)
        txt.nl()
        label("   read per frame: ")
        print_ms(st_read / frames)
        txt.nl()
        label("  spare per frame: ")
        print_ms(st_spare / frames)
        txt.color(PEN_TEXT)
        txt.print("  (time waiting for the sound)\n")
        if st_minspare != $7fffffff {
            label("      least spare: ")
            print_ms(st_minspare)
            txt.nl()
        }
        label("  one frame lasts: ")
        long f = fps100()
        if f > 0
            print_ms(1562500 / f)
        txt.nl()
        txt.color(PEN_TEXT)
    }
}

copperdata {
    %option amiga_chipram
    ; 4 planes (16 words) + up to 13 registers (26) + 16 colours (32) + DMACON (2)
    ; + OCS border waits and moves (10) + end (2) = 88
    uword[120] list
}

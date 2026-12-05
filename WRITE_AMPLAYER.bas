$Console:Only
$ExeIcon:'./FILMREEL.ICO'
$Embed:'./AMIPLAY-TEMPLATE','amiplaytemplate'
'---------------------------------------------------------------------------------
' WRITE_AMPLAYER  -  helper program of the X16 Movie Maker (this release only;
'                    the next Movie Maker release writes the player itself)
'
' The Movie Maker looks for this program in its own folder and runs it, hidden, at
' the end of an Amiga (VTYPE 199) conversion:
'
'        WRITE_AMPLAYER "path/to/MOVIE.SPV"
'
' It writes the Amiga player next to the video, named after it without the
' extension (path/to/MOVIE), from the embedded AMIPLAY-TEMPLATE (the compiled
' AMIPLAY-TEMPLATE.p8, Prog8 amiga500 target).  The video's file name (MOVIE.SPV,
' no path) is written into the player over the marker "@@AMIPLAY:SPVNAME@@",
' 0 terminated; the marker's buffer is 108 bytes.  On the Amiga, typing MOVIE in a
' Shell then plays MOVIE.SPV from the player's own folder.
'
' Build: compile AMIPLAY-TEMPLATE.p8 first and copy the program (AMIPLAY-TEMPLATE,
' no extension) into this folder; it is embedded at compile time.
'
' Exit codes: 0 written, 1 bad command line, 2 marker not found (wrong template),
'             3 name too long for the player (107), 4 write failed
' Console program only: no window of its own.
'---------------------------------------------------------------------------------
Option _Explicit

Const MARKER = "@@AMIPLAY:SPVNAME@@"
Const NAMEMAX = 107

Dim SPVName$, OutName$, BaseName$, Q$, T$
Dim I As Long, P As Long, S As Long

Q$ = Chr$(34)

If _CommandCount < 1 Then System 1

' the whole command line is the file name (it may have been passed with spaces and no quotes)
SPVName$ = Command$(1)
For I = 2 To _CommandCount
    SPVName$ = SPVName$ + " " + Command$(I)
Next
SPVName$ = _Trim$(SPVName$)
If Left$(SPVName$, 1) = Q$ Then SPVName$ = Mid$(SPVName$, 2)
If Right$(SPVName$, 1) = Q$ Then SPVName$ = Left$(SPVName$, Len(SPVName$) - 1)
If Len(SPVName$) = 0 Then System 1

' S = last path separator, P = the extension's dot
S = _InStrRev(SPVName$, "/")
If _InStrRev(SPVName$, "\") > S Then S = _InStrRev(SPVName$, "\")
P = _InStrRev(SPVName$, ".")
BaseName$ = Mid$(SPVName$, S + 1) ' MOVIE.SPV
If Len(BaseName$) = 0 Or Len(BaseName$) > NAMEMAX Then System 3
If P > S + 1 Then OutName$ = Left$(SPVName$, P - 1) Else OutName$ = SPVName$ + ".PLAYER"

' the template, with the name written over the marker (one marker only)
T$ = _Embedded$("amiplaytemplate")
P = InStr(T$, MARKER)
If P = 0 Then System 2
If InStr(P + 1, T$, MARKER) <> 0 Then System 2
Mid$(T$, P, Len(BaseName$) + 1) = BaseName$ + Chr$(0)

On Error GoTo WriteFailed
_WriteFile OutName$, T$
System 0

WriteFailed:
System 4

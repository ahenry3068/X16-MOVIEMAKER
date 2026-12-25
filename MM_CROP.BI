' MM_CROP.BI -- Manual crop page: control ids and state.
' Included by MakeX16Movie.bas, MovieMakerIF.bas and MovieMakerDesk.bas, which set $Let MANUALCROP = TRUE
' (a program that does not set it builds without the feature: the $If MANUALCROP blocks are left out).

' ---- the page's controls (made at run time by MC_MakeControls, page 3)
Dim Shared MCTitleLB As Long, MCSrcLB As Long
Dim Shared MCSrcFR As Long, MCSrcPB As Long, MCTimeLB As Long, MCTimeTB As Long, MCTimeTxtLB As Long
Dim Shared MCBk60Btn As Long, MCBk10Btn As Long, MCFw10Btn As Long, MCFw60Btn As Long, MCScaleLB As Long, MCHelpLB As Long
Dim Shared MCTgtFR As Long, MCTgtNameLB As Long, MCTgtSpecLB As Long, MCTgtPB As Long, MCColorsCB As Long
Dim Shared MCCropFR As Long, MCShapeLB As Long, MCShapeDD As Long
Dim Shared MCXLB As Long, MCXTB As Long, MCYLB As Long, MCYTB As Long
Dim Shared MCWLB As Long, MCWTB As Long, MCHLB As Long, MCHTB As Long, MCUnitLB As Long
Dim Shared MCBarsBtn As Long, MCCenterBtn As Long, MCWholeBtn As Long
Dim Shared MCInfoBoxLB As Long, MCInfoLB As Long, MCInfo2LB As Long
Dim Shared MCBackBtn As Long, MCOutLB As Long, MCGoBtn As Long
Const MC_NIDS = 39
Dim Shared MC_IDS(1 To MC_NIDS) As Long

Const MC_PAGE = 3 ' MM_MODE of the crop page (0 setup, 1 conversion, 2 DVD)

' ---- the source and the crop (in the source's own pixels)
Dim Shared MC_FILE$ '            the video the crop belongs to (kept for the session)
Dim Shared MC_SW As Long, MC_SH As Long
Dim Shared MC_X As Long, MC_Y As Long, MC_W As Long, MC_H As Long
Dim Shared MC_DUR As Double, MC_T As Double ' length and the time of the frame shown (seconds)
Dim Shared MC_IMG As Long '       the frame (software image)
Dim Shared MC_ON As Integer '     TRUE while a conversion runs with the manual crop
Dim Shared MC_SHAPE As Integer '  the Shape choice (1 = fill the target screen)

' ---- the Crop drop down on the setup page
Dim Shared MC_LISTMAN As Integer, MC_LISTKEY As Integer

' ---- the target screen (MC_Geom)
Dim Shared MC_PA As Double '      shape of the target's picture area
Dim Shared MC_SA As Double '      shape of the target's screen
Dim Shared MC_TW As Long, MC_TH As Long ' the target picture in pixels
Dim Shared MC_BITS As Integer, MC_NCOLS As Integer, MC_GRAY As Integer, MC_TRUECOL As Integer
Dim Shared MC_DESK As Integer
Dim Shared MC_TNAME$

' ---- drawing and the mouse
Dim Shared MC_DIRTY As Integer, MC_TPEND As Integer
Dim Shared MC_DRAG As Integer '   0 none, 1 move, 2 size from the anchor
Dim Shared MC_AX As Double, MC_AY As Double, MC_OX As Double, MC_OY As Double
Dim Shared MC_DX As Long, MC_DY As Long, MC_S As Double ' where the frame is drawn in the source box
Dim Shared MC_LW As Long, MC_LH As Long, MC_LTW As Long, MC_LTH As Long
Dim Shared MC_COLIMG As Long, MC_COLKEY$
Dim Shared MC_FRAME As Integer, MC_FILLA As Double
Dim Shared MC_KEEP As Integer, MC_ERR$

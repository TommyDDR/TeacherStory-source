#include-once
#include <GDIPlus.au3>

; ============================================================================
; Dessins d'enfants de la classe (issue #1177)
; ----------------------------------------------------------------------------
; Manager.hx l. 2017 : un clic sur les dessins (hors action en cours) joue
; bip01 a 0.5 et charge un dessin (loadDrawing). L'original le tirait du
; serveur ; le jeu le tire dans assets/images/drawings, sans tomber deux fois
; de suite sur le meme. Le dessin (loadDrawing, l. 1799) :
;   - windShort a 0.6 a son arrivee ;
;   - reduit pour tenir dans 460 x 360 pixels du buffer, soit ici la meme part
;     de la vue de jeu ;
;   - incline de 0.02 a 0.1 rad d'un cote ou de l'autre, avec une ombre noire
;     douce (GlowFilter 0x0, 0.4, 8, 8) ;
;   - centre horizontalement, il tombe du haut jusqu'au centre en 600 ms
;     (TEaseOut).
; Un clic n'importe ou le ferme (onClick : windShort a 0.5). Modal pendant
; qu'il est affiche (lockActions). Le dessin est cuit a l'ouverture (incline,
; ombre) et libere a la fermeture.
; ============================================================================

Global Const $KIDS_DRAWING_DIR = "assets/images/drawings"
Global Const $KIDS_DRAWING_FALL_MS = 600
; 460 x 360 sur la scene de 680 x 420 de l'original.
Global Const $KIDS_DRAWING_MAX_W_RATIO = 460 / 680
Global Const $KIDS_DRAWING_MAX_H_RATIO = 360 / 420
Global Const $KIDS_DRAWING_TILT_MIN = 0.02
Global Const $KIDS_DRAWING_TILT_MAX = 0.1
Global Const $KIDS_DRAWING_SHADOW_PX = 8
Global Const $KIDS_DRAWING_SHADOW_ALPHA = 0.4
Global Const $KIDS_DRAWING_OPEN_VOLUME = 0.6
Global Const $KIDS_DRAWING_CLOSE_VOLUME = 0.5

Global $g_hKidsDrawingBmp = 0
Global $g_iKidsDrawingW = 0
Global $g_iKidsDrawingH = 0
Global $g_hKidsDrawingTimer = 0
Global $g_sKidsDrawingLast = ""

Func KidsDrawing_IsOpen()
    Return ($g_hKidsDrawingBmp <> 0)
EndFunc

; Clic sur les dessins de la classe.
Func KidsDrawing_HandleClick()
    If KidsDrawing_IsOpen() Then Return True
    ; lockActions : pas pendant une action ou une cinematique.
    If TeacherCutscene_IsActive() Then Return False
    Sound_PlaySfxEx("assets/sounds/sfx/96__SFX_bip01.wav", 0.5)
    Local $sFile = KidsDrawing_PickFile()
    If $sFile = "" Then
        Sound_PlaySfx("assets/sounds/sfx/82__SFX_error01.wav")
        Return True
    EndIf
    If Not KidsDrawing_Open($sFile) Then Sound_PlaySfx("assets/sounds/sfx/82__SFX_error01.wav")
    Return True
EndFunc

; Un dessin au hasard du dossier, different du precedent s'il y en a plusieurs.
Func KidsDrawing_PickFile()
    Local $sDir = Game_ProjectPath($KIDS_DRAWING_DIR)
    Local $aFiles[0]
    Local $hSearch = FileFindFirstFile($sDir & "\*.png")
    If $hSearch = -1 Then Return ""
    While 1
        Local $sName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        ReDim $aFiles[UBound($aFiles) + 1]
        $aFiles[UBound($aFiles) - 1] = $sName
    WEnd
    FileClose($hSearch)
    Local $iCount = UBound($aFiles)
    If $iCount = 0 Then Return ""
    Local $sPick = $aFiles[Random(0, $iCount - 1, 1)]
    If $iCount > 1 Then
        While $sPick = $g_sKidsDrawingLast
            $sPick = $aFiles[Random(0, $iCount - 1, 1)]
        WEnd
    EndIf
    $g_sKidsDrawingLast = $sPick
    Return $sDir & "\" & $sPick
EndFunc

Func KidsDrawing_Open($sPath)
    KidsDrawing_Close(False)
    Local $hSrc = _GDIPlus_ImageLoadFromFile($sPath)
    If @error Or $hSrc = 0 Then Return False
    Local $iSrcW = _GDIPlus_ImageGetWidth($hSrc)
    Local $iSrcH = _GDIPlus_ImageGetHeight($hSrc)
    If $iSrcW < 1 Or $iSrcH < 1 Then
        _GDIPlus_ImageDispose($hSrc)
        Return False
    EndIf

    ; Reduction a la taille maximale, jamais d'agrandissement.
    Local $fScale = 1
    Local $fMaxW = $GAME_VIEW_WIDTH * $KIDS_DRAWING_MAX_W_RATIO
    Local $fMaxH = $GAME_VIEW_HEIGHT * $KIDS_DRAWING_MAX_H_RATIO
    If $iSrcW * $fScale > $fMaxW Then $fScale = $fMaxW / $iSrcW
    If $iSrcH * $fScale > $fMaxH Then $fScale = $fMaxH / $iSrcH
    Local $fW = $iSrcW * $fScale
    Local $fH = $iSrcH * $fScale

    ; Inclinaison : la boite du dessin tourne, la marge recoit aussi l'ombre.
    Local $fAngle = Random($KIDS_DRAWING_TILT_MIN, $KIDS_DRAWING_TILT_MAX)
    If Random(0, 1, 1) = 1 Then $fAngle = -$fAngle
    Local $fCos = Abs(Cos($fAngle)), $fSin = Abs(Sin($fAngle))
    Local $iPad = 2 * $KIDS_DRAWING_SHADOW_PX
    Local $iW = Ceiling($fW * $fCos + $fH * $fSin) + 2 * $iPad
    Local $iH = Ceiling($fW * $fSin + $fH * $fCos) + 2 * $iPad

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iW, $iH)
    If $hBmp = 0 Then
        _GDIPlus_ImageDispose($hSrc)
        Return False
    EndIf
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hBmp)
    _GDIPlus_GraphicsClear($hG, 0)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 2)
    _GDIPlus_GraphicsSetInterpolationMode($hG, 7) ; HighQualityBicubic (stage.quality = HIGH)
    _GDIPlus_GraphicsTranslateTransform($hG, $iW / 2, $iH / 2)
    _GDIPlus_GraphicsRotateTransform($hG, $fAngle * 180 / 3.14159265358979)
    ; Ombre douce : quelques rectangles noirs de plus en plus grands et clairs.
    For $i = $KIDS_DRAWING_SHADOW_PX To 1 Step -2
        Local $iA = Int(255 * $KIDS_DRAWING_SHADOW_ALPHA * (1 - $i / ($KIDS_DRAWING_SHADOW_PX + 1)) / 3)
        Local $hShadow = _GDIPlus_BrushCreateSolid(BitShift($iA, -24))
        _GDIPlus_GraphicsFillRect($hG, -$fW / 2 - $i, -$fH / 2 - $i, $fW + 2 * $i, $fH + 2 * $i, $hShadow)
        _GDIPlus_BrushDispose($hShadow)
    Next
    _GDIPlus_GraphicsDrawImageRect($hG, $hSrc, -$fW / 2, -$fH / 2, $fW, $fH)
    _GDIPlus_GraphicsDispose($hG)
    _GDIPlus_ImageDispose($hSrc)

    $g_hKidsDrawingBmp = $hBmp
    $g_iKidsDrawingW = $iW
    $g_iKidsDrawingH = $iH
    $g_hKidsDrawingTimer = TimerInit()
    Render_RegisterDisposer("KidsDrawing_Dispose")
    Sound_PlaySfxEx("assets/sounds/sfx/45__SFX_windShort.wav", $KIDS_DRAWING_OPEN_VOLUME)
    Return True
EndFunc

; Un clic le ferme : windShort a 0.5 ($bSound).
Func KidsDrawing_Close($bSound = True)
    If $g_hKidsDrawingBmp = 0 Then Return
    If $bSound Then Sound_PlaySfxEx("assets/sounds/sfx/45__SFX_windShort.wav", $KIDS_DRAWING_CLOSE_VOLUME)
    KidsDrawing_Dispose()
EndFunc

Func KidsDrawing_Dispose()
    If $g_hKidsDrawingBmp <> 0 Then _GDIPlus_BitmapDispose($g_hKidsDrawingBmp)
    $g_hKidsDrawingBmp = 0
    $g_hKidsDrawingTimer = 0
EndFunc

; Par-dessus la zone de jeu et le HUD, sans subir le tremblement d'ecran.
Func KidsDrawing_Render($hGfx)
    If $hGfx = 0 Or $g_hKidsDrawingBmp = 0 Then Return
    Local $fT = TimerDiff($g_hKidsDrawingTimer) / $KIDS_DRAWING_FALL_MS
    If $fT > 1 Then $fT = 1
    Local $fEase = SkillScoreUnits_EaseOut($fT)
    Local $iViewW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iViewH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iX = Int(($iViewW - $g_iKidsDrawingW) / 2)
    Local $iTargetY = Int(($iViewH - $g_iKidsDrawingH) / 2)
    Local $iY = Int(-$g_iKidsDrawingH + ($iTargetY + $g_iKidsDrawingH) * $fEase)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hKidsDrawingBmp, $iX, $iY, $g_iKidsDrawingW, $g_iKidsDrawingH)
EndFunc

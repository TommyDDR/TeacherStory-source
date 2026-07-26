#include-once
#include <GDIPlus.au3>

; ============================================================================
; Composit de l'assistant selectionne (issue #358)
; ----------------------------------------------------------------------------
; Lors d'un clic sur un assistant (StaffRoom_SelectAssistantSlot) en scene
; staff ou home, on affiche un petit composit figee a l'ecran (comme le HUD)
; representant l'assistant choisi : fond blanc + 2 bandes de couleur + les 32
; premieres lignes de pixels de la 1ere cellule du sprite, en miroir horizontal.
;
; - Position absolue 304, 94 (espace logique de la game view, agrandi ensuite
;   par GAME_DEFAULT_SCALE au present).
; - Arrive de la gauche (hors ecran) vers sa position en 500 ms, avec un
;   ralenti concentre tout pres de la fin.
; - Reste affiche tant qu'un assistant est selectionne et qu'on est en rest
;   room (persistant : reaffiche sans animation au rechargement / retour scene).
; - Dessine avant le fondu overlay de changement de scene pour etre couvert.
; ============================================================================

; --- Geometrie du composit (px natifs, relatifs au coin haut-gauche) ---------
Global Const $ASSIST_COMPOSIT_X = 608
Global Const $ASSIST_COMPOSIT_Y = 188
Global Const $ASSIST_COMPOSIT_W = 30
Global Const $ASSIST_COMPOSIT_H = 34

; Bande couleur1 : 28x10 en (1,1) ; bande couleur2 : 28x19 en (1,10).
Global Const $ASSIST_BAND1_X = 1, $ASSIST_BAND1_Y = 1, $ASSIST_BAND1_W = 28, $ASSIST_BAND1_H = 10
Global Const $ASSIST_BAND2_X = 1, $ASSIST_BAND2_Y = 10, $ASSIST_BAND2_W = 28, $ASSIST_BAND2_H = 19

; Sprite : 1ere cellule 26x37, on garde les 32 premieres lignes, centre en X,
; decale de -3 sur Y, en miroir horizontal.
Global Const $ASSIST_SPRITE_W = 26
Global Const $ASSIST_SPRITE_ROWS = 32
Global Const $ASSIST_SPRITE_OFFSET_Y = -3
Global Const $ASSIST_FLIP_X = 4 ; RotateNoneFlipX

; --- Animation de slide-in ---------------------------------------------------
Global Const $ASSIST_SLIDE_DURATION_MS = 500
; Point (0..1) ou commence le ralenti : avant, vitesse constante ; apres,
; freinage quadratique lisse (C1) jusqu'a l'arret. Plus la valeur est haute,
; plus le ralenti est concentre tout pres de la fin.
Global Const $ASSIST_SLIDE_BRAKE = 0.7

; --- Texte d'invocation (a la selection) -------------------------------------
; "Invocation : [NOM] !" centre, police 3, blanc, sans bordure (espace game
; view). 3 phases : montee ease-in jusqu'a Y=280, pause, puis +100px a droite
; en fondu sortant.
Global Const $ASSIST_INVOC_RISE_MS = 500
Global Const $ASSIST_INVOC_HOLD_MS = 500
Global Const $ASSIST_INVOC_EXIT_MS = 500
Global Const $ASSIST_INVOC_TARGET_Y = 220
Global Const $ASSIST_INVOC_EXIT_DX = 100
Global Const $ASSIST_INVOC_FONT = 3

; --- Etat runtime ------------------------------------------------------------
Global $g_hAssistantCompositBmp = 0       ; bitmap 30x34 du composit courant
Global $g_iAssistantCompositBmpRoster = -1 ; assistant actuellement compose
Global $g_aAssistantSpriteSheets[8]        ; feuilles de sprite (lazy)
Global $g_hAssistantCompositSlideTimer = 0 ; TimerInit() du slide, 0 = pas d'anim
Global $g_sAssistantInvocationText = ""    ; texte d'invocation courant
Global $g_hAssistantInvocationTimer = 0    ; TimerInit() de l'anim, 0 = inactif
; Supprime temporairement l'affichage du composit meme si un assistant est
; selectionne (issue #705) : pendant l'appel telephonique d'invocation, la carte
; ne doit pas apparaitre avant la mise en scene (fin des dialogues). Leve par
; AssistantComposit_Show au moment du slide.
Global $g_bAssistantCompositSuppressed = False

Func AssistantComposit_GetSpriteName($iRoster)
    Local $aNames[8] = ["dwayne", "eddy", "muzot", "nuke", "peggy", "sherlock", "tippex", "tizoc"]
    If $iRoster < 0 Or $iRoster >= UBound($aNames) Then
        Return ""
    EndIf
    Return $aNames[$iRoster]
EndFunc

; Renvoie les deux couleurs (RGB) du composit selon l'assistant.
Func AssistantComposit_GetColors($iRoster, ByRef $iColor1, ByRef $iColor2)
    Switch $iRoster
        Case $COURSE_ASSISTANT_PEGGY, $COURSE_ASSISTANT_EDDY
            $iColor1 = 0x745672
            $iColor2 = 0x664463
        Case $COURSE_ASSISTANT_SHERLOCK
            $iColor1 = 0x72716B
            $iColor2 = 0x63615B
        Case $COURSE_ASSISTANT_DWAYNE, $COURSE_ASSISTANT_TIPPEX
            $iColor1 = 0x58624D
            $iColor2 = 0x47523A
        Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_NUKE
            $iColor1 = 0xBB7457
            $iColor2 = 0xB66746
        Case $COURSE_ASSISTANT_TIZOC
            $iColor1 = 0x50708E
            $iColor2 = 0x406084
        Case Else
            $iColor1 = 0xFFFFFF
            $iColor2 = 0xFFFFFF
    EndSwitch
EndFunc

; Charge (lazy) et renvoie la feuille de sprite de l'assistant, ou 0.
Func AssistantComposit_GetSheet($iRoster)
    If $iRoster < 0 Or $iRoster >= UBound($g_aAssistantSpriteSheets) Then
        Return 0
    EndIf
    If $g_aAssistantSpriteSheets[$iRoster] <> 0 Then
        Return $g_aAssistantSpriteSheets[$iRoster]
    EndIf

    Local $sName = AssistantComposit_GetSpriteName($iRoster)
    If $sName = "" Then
        Return 0
    EndIf

    $g_aAssistantSpriteSheets[$iRoster] = Render_LoadImage("assets/images/assistants/" & $sName & "/" & $sName & ".png")
    Return $g_aAssistantSpriteSheets[$iRoster]
EndFunc

; (Re)construit le bitmap du composit pour l'assistant donne.
Func AssistantComposit_Build($iRoster)
    If $g_hAssistantCompositBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hAssistantCompositBmp)
        $g_hAssistantCompositBmp = 0
    EndIf
    $g_iAssistantCompositBmpRoster = -1

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($ASSIST_COMPOSIT_W, $ASSIST_COMPOSIT_H, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        Return
    EndIf

    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5) ; NearestNeighbor (pixel art)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

    Local $iColor1 = 0xFFFFFF, $iColor2 = 0xFFFFFF
    AssistantComposit_GetColors($iRoster, $iColor1, $iColor2)

    ; Fond blanc plein, puis les deux bandes de couleur (opaques).
    Local $hBrushWhite = _GDIPlus_BrushCreateSolid(0xFFFFFFFF)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $ASSIST_COMPOSIT_W, $ASSIST_COMPOSIT_H, $hBrushWhite)
    _GDIPlus_BrushDispose($hBrushWhite)

    Local $hBrush1 = _GDIPlus_BrushCreateSolid(BitOR(0xFF000000, $iColor1))
    _GDIPlus_GraphicsFillRect($hGraphics, $ASSIST_BAND1_X, $ASSIST_BAND1_Y, $ASSIST_BAND1_W, $ASSIST_BAND1_H, $hBrush1)
    _GDIPlus_BrushDispose($hBrush1)

    Local $hBrush2 = _GDIPlus_BrushCreateSolid(BitOR(0xFF000000, $iColor2))
    _GDIPlus_GraphicsFillRect($hGraphics, $ASSIST_BAND2_X, $ASSIST_BAND2_Y, $ASSIST_BAND2_W, $ASSIST_BAND2_H, $hBrush2)
    _GDIPlus_BrushDispose($hBrush2)

    ; Sprite : 1ere cellule (32 premieres lignes), miroir horizontal, centre.
    Local $hSheet = AssistantComposit_GetSheet($iRoster)
    If $hSheet <> 0 Then
        Local $hCell = _GDIPlus_BitmapCloneArea($hSheet, 0, 0, $ASSIST_SPRITE_W, $ASSIST_SPRITE_ROWS, $GDIP_PXF32PARGB)
        If $hCell <> 0 Then
            _GDIPlus_ImageRotateFlip($hCell, $ASSIST_FLIP_X)
            Local $iSpriteX = Int(($ASSIST_COMPOSIT_W - $ASSIST_SPRITE_W) / 2)
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hCell, $iSpriteX, $ASSIST_SPRITE_OFFSET_Y, $ASSIST_SPRITE_W, $ASSIST_SPRITE_ROWS)
            _GDIPlus_BitmapDispose($hCell)
        EndIf
    EndIf

    _GDIPlus_GraphicsDispose($hGraphics)
    $g_hAssistantCompositBmp = $hBitmap
    $g_iAssistantCompositBmpRoster = $iRoster
EndFunc

; Appele a la selection d'un assistant : (re)construit le composit et lance
; l'animation de slide-in.
Func AssistantComposit_Show($iRoster)
    If $iRoster < 0 Then
        Return
    EndIf
    If $g_hAssistantCompositBmp = 0 Or $g_iAssistantCompositBmpRoster <> $iRoster Then
        AssistantComposit_Build($iRoster)
    EndIf
    $g_bAssistantCompositSuppressed = False
    $g_hAssistantCompositSlideTimer = TimerInit()
EndFunc

; Cache le composit tant qu'il n'a pas ete (re)affiche par AssistantComposit_Show
; (issue #705) : utilise pendant l'appel telephonique d'invocation pour que la
; carte n'apparaisse qu'apres les dialogues.
Func AssistantComposit_Hide()
    $g_bAssistantCompositSuppressed = True
EndFunc

; Lance le texte flottant "Invocation : [NOM] !" a la selection d'un assistant.
Func AssistantComposit_ShowInvocation($iRoster)
    Local $sName = Assistants_GetName($iRoster)
    If $sName = "" Then
        $sName = StaffRoom_GetAssistantNameByRosterIndex($iRoster)
    EndIf
    If $sName = "" Then
        Return
    EndIf
    Local $mParams[]
    $mParams["name"] = $sName
    $g_sAssistantInvocationText = L10n_Get("HelperCalled", $mParams)
    $g_hAssistantInvocationTimer = TimerInit()
EndFunc

; Courbe de slide : vitesse constante jusqu'a $ASSIST_SLIDE_BRAKE, puis freinage
; quadratique lisse (raccord C1) jusqu'a l'arret en t = 1.
Func AssistantComposit_SlideEase($fT)
    If $fT <= 0 Then Return 0.0
    If $fT >= 1 Then Return 1.0

    Local $fBrake = $ASSIST_SLIDE_BRAKE
    Local $fTail = 1.0 - $fBrake
    Local $fA = 1.0 / ($fTail * ($fTail + 2.0 * $fBrake))
    Local $fV0 = 2.0 * $fA * $fTail
    If $fT <= $fBrake Then
        Return $fV0 * $fT
    EndIf
    Return 1.0 - $fA * (1.0 - $fT) * (1.0 - $fT)
EndFunc

; Dessine le composit (si un assistant est selectionne en rest room). A appeler
; apres le HUD et AVANT le fondu overlay de changement de scene.
Func AssistantComposit_Draw($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_bAssistantCompositSuppressed Then Return
    If Not Scene_IsRestRoom() Then Return

    Local $iRoster = Int($g_iStaffRoomSelectedAssistant)
    If $iRoster < 0 Then Return

    If $g_hAssistantCompositBmp = 0 Or $g_iAssistantCompositBmpRoster <> $iRoster Then
        AssistantComposit_Build($iRoster)
    EndIf
    If $g_hAssistantCompositBmp = 0 Then Return

    ; Taille agrandie par WORLD_RENDER_SCALE ; position figee a l'ecran exprimee
    ; en pixels du present (x ENGINE_DISPLAY_SCALE), comme le HUD.
    Local $fDisplayScale = $g_tEngine[$ENGINE_DISPLAY_SCALE]
    Local $iW = $ASSIST_COMPOSIT_W * $WORLD_RENDER_SCALE
    Local $iH = $ASSIST_COMPOSIT_H * $WORLD_RENDER_SCALE
    Local $iTargetX = $ASSIST_COMPOSIT_X * $fDisplayScale
    Local $iTargetY = $ASSIST_COMPOSIT_Y * $fDisplayScale
    Local $iStartX = -$iW ; totalement masque a gauche

    Local $fProgress = 1.0
    If $g_hAssistantCompositSlideTimer <> 0 Then
        $fProgress = TimerDiff($g_hAssistantCompositSlideTimer) / $ASSIST_SLIDE_DURATION_MS
        If $fProgress >= 1.0 Then
            $fProgress = 1.0
            $g_hAssistantCompositSlideTimer = 0 ; fige : plus de calcul d'anim
        EndIf
    EndIf

    Local $iDrawX = $iStartX + AssistantComposit_SlideEase($fProgress) * ($iTargetX - $iStartX)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hAssistantCompositBmp, Int($iDrawX), Int($iTargetY), $iW, $iH)
EndFunc

; Dessine le texte d'invocation (espace game view). A appeler dans le meme
; pipeline que AssistantComposit_Draw.
Func AssistantComposit_DrawInvocation($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_hAssistantInvocationTimer = 0 Or $g_sAssistantInvocationText = "" Then Return

    Local $iElapsed = TimerDiff($g_hAssistantInvocationTimer)
    Local $iTotal = $ASSIST_INVOC_RISE_MS + $ASSIST_INVOC_HOLD_MS + $ASSIST_INVOC_EXIT_MS
    If $iElapsed >= $iTotal Then
        $g_hAssistantInvocationTimer = 0
        $g_sAssistantInvocationText = ""
        Return
    EndIf
    If Not Scene_IsRestRoom() Then Return

    ; Mesure du texte pour le centrage horizontal dans la game view.
    Local $iTextWidth = Render_NormalizeFontSize($ASSIST_INVOC_FONT)
    Local $iTextHeight = $iTextWidth
    Local $aMeasure = Render_MeasureSmallText($hGraphics, $g_sAssistantInvocationText, $ASSIST_INVOC_FONT)
    If IsArray($aMeasure) Then
        $iTextWidth = $aMeasure[0]
        $iTextHeight = $aMeasure[1]
    EndIf
    Local $iCenterX = Int(($GAME_VIEW_WIDTH - $iTextWidth) / 2)
    Local $iStartY = $GAME_VIEW_HEIGHT + $iTextHeight ; hors ecran, en bas

    Local $iX = $iCenterX
    Local $fY = $ASSIST_INVOC_TARGET_Y
    Local $fAlpha = 1.0

    If $iElapsed < $ASSIST_INVOC_RISE_MS Then
        ; Phase 1 : montee ease-out (deceleration) jusqu'a Y=280.
        Local $fT = $iElapsed / $ASSIST_INVOC_RISE_MS
        Local $fEase = 1.0 - (1.0 - $fT) * (1.0 - $fT)
        $fY = $iStartY + $fEase * ($ASSIST_INVOC_TARGET_Y - $iStartY)
    ElseIf $iElapsed < $ASSIST_INVOC_RISE_MS + $ASSIST_INVOC_HOLD_MS Then
        ; Phase 2 : arret a Y=280.
    Else
        ; Phase 3 : +100px vers la droite en fondu sortant.
        Local $fT = ($iElapsed - $ASSIST_INVOC_RISE_MS - $ASSIST_INVOC_HOLD_MS) / $ASSIST_INVOC_EXIT_MS
        $iX = $iCenterX + Int($fT * $ASSIST_INVOC_EXIT_DX)
        $fAlpha = 1.0 - $fT
    EndIf

    Local $iAlpha255 = Int(255 * $fAlpha)
    If $iAlpha255 < 0 Then $iAlpha255 = 0
    If $iAlpha255 > 255 Then $iAlpha255 = 255
    Local $iColor = BitOR(BitShift($iAlpha255, -24), 0xFFFFFF) ; blanc + alpha
    ; Boite de layout dimensionnee au texte (+ marge) pour ne pas le tronquer
    ; (le defaut 320x40 coupe les noms longs).
    Render_DrawSmallTextOnGraphics($hGraphics, $g_sAssistantInvocationText, $iX, Int($fY), $ASSIST_INVOC_FONT, $iColor, $iTextWidth + 16, $iTextHeight + 8)
EndFunc

; Libere les ressources GDI+ (a appeler au shutdown).
Func AssistantComposit_Dispose()
    If $g_hAssistantCompositBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hAssistantCompositBmp)
        $g_hAssistantCompositBmp = 0
    EndIf
    $g_iAssistantCompositBmpRoster = -1
    For $i = 0 To UBound($g_aAssistantSpriteSheets) - 1
        If $g_aAssistantSpriteSheets[$i] <> 0 Then
            _GDIPlus_ImageDispose($g_aAssistantSpriteSheets[$i])
            $g_aAssistantSpriteSheets[$i] = 0
        EndIf
    Next
EndFunc

#include-once
#include "Gamepad.au3"
#include "PadTargets.au3"

; ============================================================================
; Manette : selection, pointeur virtuel et commandes (issue #1421)
; ----------------------------------------------------------------------------
; Le jeu se joue a la souris : chaque ecran teste survol et clics au point de la
; souris. La manette y est branchee par un POINTEUR VIRTUEL, sans dupliquer ces
; tests :
;   - PadFocus_HandleFrame (Input_Handle, chaque image, avant les clics) lit la
;     manette, dresse les cibles de l'ecran (PadTargets_Build), deplace la
;     selection a la croix ou au stick gauche et pose le pointeur sur le point de
;     clic de la cible selectionnee ;
;   - Input_HandleMouse lit PadFocus_GetCursorInfo au lieu de GUIGetCursorInfo :
;     en mode manette, la position est celle du pointeur, Croix tient le bouton
;     gauche et Triangle le bouton droit. Survols, infobulles, glows et clics
;     suivent donc la selection comme ils suivent la souris ;
;   - Render_Present encadre la cible selectionnee (PadFocus_BeginPresentOverlay
;     / PadFocus_EndPresentOverlay), hors du buffer garde d'une image a l'autre.
;
; Mode manette : il s'allume a la premiere entree de la manette et s'eteint des
; que la souris bouge ou clique. Le curseur systeme est cache tant qu'il dure.
;
; Commandes globales (hors selection) :
;   Rond      : comme Retour arriere (ScreenNav_HandleBack), puis abandon de
;               l'action en attente de cible ;
;   L1 / R1   : page precedente / suivante du bandeau (Jouer, Chez soi,
;               Classement, Forums) ;
;   L2 / R2   : onglet precedent / suivant, ou timeline du hub ;
;   Stick droit : molette (Input_DispatchWheel), et defilement horizontal de la
;               fenetre (ViewScroll, issue #1451) ;
;   Carre     : raccourci de l'ecran (« Plus de choix » en classe, bouton du
;               chrono hors classe) ;
;   Start     : page « Jouer » ; Select : signalement de bug (comme F12).
; ============================================================================

; Vitesse du pointeur libre (ecran sans cible), en pixels UI par seconde a fond
; de stick, et pas d'un appui sur la croix.
Global Const $PAD_FREE_POINTER_SPEED = 520
Global Const $PAD_FREE_POINTER_STEP = 8
; Mouvement de souris (pixels client) qui rend la main a la souris.
Global Const $PAD_MOUSE_TAKEOVER_PX = 3
; Cadre de selection : marge autour de la cible et epaisseurs.
Global Const $PAD_FRAME_MARGIN = 2
Global Const $PAD_FRAME_THICKNESS = 2
; Pages du bandeau, dans l'ordre des icones.
Global Const $PAD_TOPBAR_PAGE_COUNT = 4

Global $g_bPadMode = False
; Cible selectionnee : cle (stable d'une image a l'autre) et indice dans les
; cibles de l'image (-1 = aucune).
Global $g_sPadFocusKey = ""
Global $g_iPadFocusIndex = -1
; Ecran des cibles a l'image precedente.
Global $g_sPadFocusScreen = ""
; Pointeur virtuel, coordonnees UI.
Global $g_fPadPointerX = -1
Global $g_fPadPointerY = -1
; Boutons de souris simules pour Input_HandleMouse.
Global $g_bPadLeftDown = False
Global $g_bPadRightDown = False
; Clic gauche simule une image (raccourci Carre).
Global $g_bPadClickPulse = False
; Croix / Triangle de l'appui qui a allume le mode manette : ignores jusqu'au
; relachement, pour ne pas cliquer a l'aveugle.
Global $g_bPadSwallowButtons = False
; Souris reelle : derniere lecture (GUIGetCursorInfo) et position de reference.
Global $g_aPadRealCursor = 0
Global $g_iPadRealMouseX = -99999
Global $g_iPadRealMouseY = -99999
; Repetition de la direction maintenue et cadence du defilement.
Global $g_fPadRepeatHeldMs = -1
Global $g_iPadRepeatDir = $PAD_DIR_NONE
Global $g_fPadScrollWaitMs = -1
Global $g_fPadScrollXWaitMs = -1
Global $g_hPadClock = 0

; Ressources GDI du cadre (pinceaux, calque de sauvegarde des pixels recouverts).
Global $g_hPadBrushFocus = 0
Global $g_hPadBrushShadow = 0
Global $g_hPadSaveDC = 0
Global $g_hPadSaveBitmap = 0
Global $g_hPadSaveOldBitmap = 0
Global $g_iPadSaveW = 0
Global $g_iPadSaveH = 0
; Zone sauvegardee par PadFocus_BeginPresentOverlay (x, y, largeur, hauteur).
Global $g_aPadOverlayRect[4] = [0, 0, 0, 0]

Func PadFocus_IsActive()
    Return $g_bPadMode
EndFunc

; --- Image --------------------------------------------------------------------

; Une fois par image, fenetre active, avant toute autre saisie. Renvoie True si
; l'image est consommee (fenetre modale du signalement de bug).
Func PadFocus_HandleFrame()
    Local $fDeltaMs = 0
    If $g_hPadClock <> 0 Then $fDeltaMs = TimerDiff($g_hPadClock)
    $g_hPadClock = TimerInit()
    If $fDeltaMs > 100 Then $fDeltaMs = 100
    $g_bPadClickPulse = False

    ; Souris reelle : un mouvement ou un clic lui rend la main.
    $g_aPadRealCursor = GUIGetCursorInfo($g_tEngine[$ENGINE_GUI])
    If IsArray($g_aPadRealCursor) Then
        If $g_bPadMode And ($g_aPadRealCursor[2] <> 0 Or $g_aPadRealCursor[3] <> 0 Or _
                Abs($g_aPadRealCursor[0] - $g_iPadRealMouseX) > $PAD_MOUSE_TAKEOVER_PX Or _
                Abs($g_aPadRealCursor[1] - $g_iPadRealMouseY) > $PAD_MOUSE_TAKEOVER_PX) Then
            PadFocus_ExitPadMode()
        EndIf
        $g_iPadRealMouseX = $g_aPadRealCursor[0]
        $g_iPadRealMouseY = $g_aPadRealCursor[1]
    EndIf

    If Not Gamepad_Poll() Then
        If $g_bPadMode Then PadFocus_ExitPadMode()
        Return False
    EndIf
    If Not $g_bPadMode Then
        If Not Gamepad_HasActivity() Then Return False
        PadFocus_EnterPadMode()
    EndIf
    If $g_bPadSwallowButtons And Not Gamepad_IsDown(BitOR($PAD_BTN_CONFIRM, $PAD_BTN_DETAIL)) Then
        $g_bPadSwallowButtons = False
    EndIf

    ; Select : signalement de bug, fenetre modale qui consomme l'image (F12).
    If Gamepad_IsPressed($PAD_BTN_SELECT) Then
        BugReportUi_Open()
        Return True
    EndIf

    PadTargets_Build()
    PadFocus_ResolveFocus()
    If PadFocus_HandleCommands() Then
        ; Une commande a pu changer d'ecran : cibles de l'ecran affiche.
        PadTargets_Build()
        PadFocus_ResolveFocus()
    EndIf
    PadFocus_HandleNavigation($fDeltaMs)
    PadFocus_HandleScrollStick($fDeltaMs)
    PadFocus_UpdatePointer()

    Local $bButtonsLive = Not $g_bPadSwallowButtons
    $g_bPadLeftDown = ($g_bPadClickPulse Or ($bButtonsLive And Gamepad_IsDown($PAD_BTN_CONFIRM)))
    $g_bPadRightDown = ($bButtonsLive And Gamepad_IsDown($PAD_BTN_DETAIL))
    Return False
EndFunc

Func PadFocus_EnterPadMode()
    $g_bPadMode = True
    $g_bPadSwallowButtons = True
    $g_fPadRepeatHeldMs = -1
    $g_iPadRepeatDir = $PAD_DIR_NONE
    $g_fPadScrollWaitMs = -1
    $g_fPadScrollXWaitMs = -1
    $g_sViewScrollShownTarget = ""
    ; Le pointeur part de la souris : la cible par defaut est la plus proche. Il
    ; est dans le repere du buffer, la souris dans celui de la fenetre.
    If IsArray($g_aPadRealCursor) Then
        $g_fPadPointerX = $g_aPadRealCursor[0] / $g_tEngine[$ENGINE_DISPLAY_SCALE] + ViewScroll_GetX()
        $g_fPadPointerY = $g_aPadRealCursor[1] / $g_tEngine[$ENGINE_DISPLAY_SCALE] + ViewScroll_GetY()
    EndIf
    $g_sPadFocusKey = ""
    $g_sPadFocusScreen = ""
    ; Survols a recalculer sous le pointeur.
    $g_bHoverForceDirty = True
EndFunc

Func PadFocus_ExitPadMode()
    $g_bPadMode = False
    $g_bPadLeftDown = False
    $g_bPadRightDown = False
    $g_bPadClickPulse = False
    $g_iPadFocusIndex = -1
    $g_bHoverForceDirty = True
EndFunc

; Souris reelle dans le repere de la fenetre (barres de defilement), 0 en mode
; manette.
Func PadFocus_GetWindowMouse()
    If $g_bPadMode Then Return 0
    Return $g_aPadRealCursor
EndFunc

; Etat souris lu par Input_HandleMouse, au format de GUIGetCursorInfo : position,
; bouton gauche, bouton droit. Position dans le repere du buffer logique : celle de
; la souris, dans la fenetre, plus le defilement (issue #1451).
Func PadFocus_GetCursorInfo()
    If Not $g_bPadMode Then
        Local $aReal = (IsArray($g_aPadRealCursor) ? $g_aPadRealCursor : GUIGetCursorInfo($g_tEngine[$ENGINE_GUI]))
        If Not IsArray($aReal) Then Return $aReal
        $aReal[0] += ViewScroll_GetX() * $g_tEngine[$ENGINE_DISPLAY_SCALE]
        $aReal[1] += ViewScroll_GetY() * $g_tEngine[$ENGINE_DISPLAY_SCALE]
        Return $aReal
    EndIf
    Local $fScale = $g_tEngine[$ENGINE_DISPLAY_SCALE]
    ; Milieu du pixel UI : Int(x / echelle) y retombe exactement.
    Local $aCursor[5] = [Int(($g_fPadPointerX + 0.5) * $fScale), Int(($g_fPadPointerY + 0.5) * $fScale), _
            ($g_bPadLeftDown ? 1 : 0), ($g_bPadRightDown ? 1 : 0), 0]
    Return $aCursor
EndFunc

; --- Selection ----------------------------------------------------------------

; Retrouve la cible selectionnee dans les cibles de l'image : par sa cle, sinon
; la cible par defaut quand l'ecran a change, sinon la plus proche du pointeur
; (cible disparue ou sortie de l'ecran). Sans cible, la cle est gardee pour le
; retour (fenetre modale refermee).
Func PadFocus_ResolveFocus()
    $g_iPadFocusIndex = -1
    If PadTargets_GetCount() = 0 Then Return
    If $g_sPadTargetsScreen <> $g_sPadFocusScreen Then
        $g_sPadFocusScreen = $g_sPadTargetsScreen
        PadFocus_SetFocus(PadTargets_GetDefault($g_fPadPointerX, $g_fPadPointerY))
        Return
    EndIf
    Local $iIndex = PadTargets_Find($g_sPadFocusKey)
    If $iIndex < 0 Then $iIndex = GamepadRules_FindNearest($g_aPadTargets, $g_fPadPointerX, $g_fPadPointerY, $g_iPadTargetCount)
    PadFocus_SetFocus($iIndex)
EndFunc

Func PadFocus_SetFocus($iIndex)
    $g_iPadFocusIndex = $iIndex
    If $iIndex < 0 Then Return
    $g_sPadFocusKey = $g_aPadTargets[$iIndex][$PAD_TGT_KEY]
EndFunc

; Croix et stick gauche : cible voisine, ou pointeur libre sans cible. En bout de
; page vers le haut ou le bas, un cran de molette fait defiler l'ecran.
Func PadFocus_HandleNavigation($fDeltaMs)
    Local $iMask = BitAND($g_iGamepadButtons, $PAD_BTN_DPAD_MASK)
    If $iMask = 0 Then $iMask = GamepadRules_StickToDpadMask($g_fGamepadLeftX, $g_fGamepadLeftY)
    Local $iDir = GamepadRules_DpadMaskToDir($iMask)
    If $iDir <> $g_iPadRepeatDir Then
        $g_iPadRepeatDir = $iDir
        $g_fPadRepeatHeldMs = -1
    EndIf
    Local $bStep = GamepadRules_RepeatTick($g_fPadRepeatHeldMs, ($iDir <> $PAD_DIR_NONE), $fDeltaMs)

    If PadTargets_GetCount() = 0 Then
        PadFocus_MoveFreePointer($iDir, $bStep, $fDeltaMs)
        Return
    EndIf
    If Not $bStep Then Return
    If $g_iPadFocusIndex < 0 Then
        PadFocus_SetFocus(PadTargets_GetDefault($g_fPadPointerX, $g_fPadPointerY))
        Return
    EndIf
    Local $iNext = GamepadRules_FindNeighbor($g_aPadTargets, $g_iPadFocusIndex, $iDir, $g_iPadTargetCount)
    If $iNext >= 0 Then
        PadFocus_SetFocus($iNext)
        Return
    EndIf
    ; Plus rien dans cette direction : la page defile (la selection suit au
    ; prochain rendu, quand les cibles ont bouge).
    If $iDir = $PAD_DIR_UP Then
        Input_DispatchWheel(120)
    ElseIf $iDir = $PAD_DIR_DOWN Then
        Input_DispatchWheel(-120)
    EndIf
EndFunc

; Pointeur libre : stick gauche en analogique, croix par pas.
Func PadFocus_MoveFreePointer($iDir, $bStep, $fDeltaMs)
    Local $fDx = $g_fGamepadLeftX * $PAD_FREE_POINTER_SPEED * $fDeltaMs / 1000
    Local $fDy = $g_fGamepadLeftY * $PAD_FREE_POINTER_SPEED * $fDeltaMs / 1000
    If BitAND($g_iGamepadButtons, $PAD_BTN_DPAD_MASK) <> 0 And $bStep Then
        Switch $iDir
            Case $PAD_DIR_UP
                $fDy -= $PAD_FREE_POINTER_STEP
            Case $PAD_DIR_DOWN
                $fDy += $PAD_FREE_POINTER_STEP
            Case $PAD_DIR_LEFT
                $fDx -= $PAD_FREE_POINTER_STEP
            Case $PAD_DIR_RIGHT
                $fDx += $PAD_FREE_POINTER_STEP
        EndSwitch
    EndIf
    $g_fPadPointerX = PadFocus_Clamp($g_fPadPointerX + $fDx, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH] - 1)
    $g_fPadPointerY = PadFocus_Clamp($g_fPadPointerY + $fDy, 0, $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - 1)
    ; La fenetre suit le pointeur libre quand il bouge (issue #1451).
    If $fDx <> 0 Or $fDy <> 0 Then ViewScroll_EnsureVisible(Int($g_fPadPointerX), Int($g_fPadPointerY), 1, 1)
EndFunc

; Stick droit : crans de molette, et defilement horizontal de la fenetre.
Func PadFocus_HandleScrollStick($fDeltaMs)
    Local $iNotch = GamepadRules_ScrollTick($g_fPadScrollWaitMs, $g_fGamepadRightY, $fDeltaMs)
    If $iNotch <> 0 Then Input_DispatchWheel(120 * $iNotch)
    ; +1 = vers la gauche, comme +1 = vers le haut.
    Local $iNotchX = GamepadRules_ScrollTick($g_fPadScrollXWaitMs, $g_fGamepadRightX, $fDeltaMs)
    If $iNotchX <> 0 Then ViewScroll_HandleWheelX(120 * $iNotchX)
EndFunc

; Pointeur pose sur le point de clic de la cible selectionnee, ramenee dans la
; fenetre quand elle change (issue #1451).
Func PadFocus_UpdatePointer()
    If $g_iPadFocusIndex < 0 Then
        $g_sViewScrollShownTarget = ""
        Return
    EndIf
    ViewScroll_FollowTarget($g_sPadFocusScreen & "|" & $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_KEY], _
            $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_X], $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_Y], _
            $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_W], $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_H])
    $g_fPadPointerX = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_CLICK_X]
    $g_fPadPointerY = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_CLICK_Y]
EndFunc

Func PadFocus_Clamp($f, $fMin, $fMax)
    If $f < $fMin Then Return $fMin
    If $f > $fMax Then Return $fMax
    Return $f
EndFunc

; --- Commandes ----------------------------------------------------------------

; Renvoie True si une commande est partie.
Func PadFocus_HandleCommands()
    Local Const $iCommands = BitOR($PAD_BTN_CANCEL, $PAD_BTN_PAGE_PREV, $PAD_BTN_PAGE_NEXT, $PAD_BTN_SUB_PREV, _
            $PAD_BTN_SUB_NEXT, $PAD_BTN_START, $PAD_BTN_SECONDARY)
    If Not Gamepad_IsAnyPressed($iCommands) Then Return False
    If Gamepad_IsPressed($PAD_BTN_CANCEL) Then PadFocus_Cancel()
    If Gamepad_IsPressed($PAD_BTN_PAGE_PREV) Then PadFocus_StepTopBarPage(-1)
    If Gamepad_IsPressed($PAD_BTN_PAGE_NEXT) Then PadFocus_StepTopBarPage(1)
    If Gamepad_IsPressed($PAD_BTN_SUB_PREV) Then PadFocus_StepSubPage(-1)
    If Gamepad_IsPressed($PAD_BTN_SUB_NEXT) Then PadFocus_StepSubPage(1)
    If Gamepad_IsPressed($PAD_BTN_START) Then PadFocus_OpenTopBarPage($OUT_UI_TOPBAR_JOUER)
    If Gamepad_IsPressed($PAD_BTN_SECONDARY) Then PadFocus_ClickSecondary()
    Return True
EndFunc

; Rond : ferme la fenetre ou revient en arriere comme Retour arriere ; sinon
; abandonne l'action en attente de cible (clic droit hors eleve de l'original).
Func PadFocus_Cancel()
    If ScreenNav_HandleBack() Then Return
    If Tutorial_IsVisible() Or RaiseHand_IsChoiceOpen() Then Return
    If ScreenNav_GetCurrent() = $SCREEN_NAV_GAME And (Scene_IsSchool() Or Scene_IsRestRoom()) Then Hud_CancelPendingAction()
EndFunc

; Le bandeau du haut n'est cliquable que sous aucune fenetre modale (meme
; chaine qu'Input_HandleMouse avant RenderOutGameUi_HandleTopBarClick).
Func PadFocus_IsTopBarBlocked()
    Return (Tutorial_IsVisible() Or ValeurTableau_IsOpen() Or KidsDrawing_IsOpen() Or ErrorOverlay_IsOpen() Or _
            MessageOverlay_IsOpen() Or PetUnlockOverlay_IsOpen() Or DebugAttackPicker_IsOpen() Or BuyPopup_IsOpen() Or _
            HelpTutoPopup_IsOpen() Or ControlsHelp_IsOpen() Or RaiseHand_IsChoiceOpen())
EndFunc

; Page du bandeau affichee (0 = Jouer).
Func PadFocus_GetTopBarPage()
    Switch ScreenNav_GetCurrent()
        Case $SCREEN_NAV_CHEZ_SOI, $SCREEN_NAV_GRANDES_VACANCES
            Return $OUT_UI_TOPBAR_CHEZ_SOI
        Case $SCREEN_NAV_RANKING
            Return $OUT_UI_TOPBAR_CLASSEMENT
        Case $SCREEN_NAV_FORUM
            Return $OUT_UI_TOPBAR_FORUMS
    EndSwitch
    Return $OUT_UI_TOPBAR_JOUER
EndFunc

Func PadFocus_StepTopBarPage($iDelta)
    PadFocus_OpenTopBarPage(GamepadRules_CyclePage(PadFocus_GetTopBarPage(), $PAD_TOPBAR_PAGE_COUNT, $iDelta))
EndFunc

; Ouvre une page du bandeau comme un clic sur son icone (la fete de toutes les
; competences s'arrete d'abord, comme au clic).
Func PadFocus_OpenTopBarPage($iPage)
    If PadFocus_IsTopBarBlocked() Then Return
    If Celebration_IsActive() Then Celebration_Stop()
    RenderOutGameUi_OpenTopBarPage($iPage)
EndFunc

; L2 / R2 : onglet de l'ecran, ou timeline du hub.
Func PadFocus_StepSubPage($iDelta)
    If PadFocus_IsTopBarBlocked() Or Celebration_IsActive() Then Return
    If ChezSoi_IsActive() Then
        ChezSoi_SetTab(GamepadRules_CyclePage($g_iChezSoiTab, UBound($g_aChezSoiTabRects), $iDelta))
    ElseIf RankingScreen_IsActive() Then
        RankingScreen_SetTab(GamepadRules_CyclePage($g_iRankingTab, $RANKING_TAB_COUNT, $iDelta))
    ElseIf ForumScreen_IsActive() Then
        ForumScreen_SetTab(GamepadRules_CyclePage($g_iForumTab, $FORUM_TAB_COUNT, $iDelta))
    ElseIf ScreenNav_GetCurrent() = $SCREEN_NAV_GAME And Not Mission_ShouldChooseOffer() And _
            Not SkillChoice_IsActive() And Not MissionEnd_IsActive() Then
        RenderOutGameUi_StepTimeline($iDelta)
    EndIf
EndFunc

; Carre : selectionne le raccourci de l'ecran et le clique.
Func PadFocus_ClickSecondary()
    Local $iIndex = PadTargets_Find($g_sPadTargetsSecondary)
    If $iIndex < 0 Then Return
    PadFocus_SetFocus($iIndex)
    $g_bPadClickPulse = True
EndFunc

; --- Cadre de selection -------------------------------------------------------

; Avant le BitBlt de Render_Present : met de cote les pixels du buffer que le
; cadre va recouvrir, puis dessine le cadre (ou la croix du pointeur libre)
; dans le buffer. Renvoie True si PadFocus_EndPresentOverlay doit les rendre :
; le buffer est garde d'une image a l'autre (UI hors jeu figee), un cadre
; laisse dedans trainerait a l'ecran.
Func PadFocus_BeginPresentOverlay()
    If Not $g_bPadMode Then Return False
    Local $hMemDC = $g_tEngine[$ENGINE_PRESENT_MEM_DC]
    If $hMemDC = 0 Then Return False

    Local $iX, $iY, $iW, $iH
    Local $bFrame = ($g_iPadFocusIndex >= 0 And $g_iPadFocusIndex < $g_iPadTargetCount)
    If $bFrame Then
        Local $iPad = $PAD_FRAME_MARGIN + $PAD_FRAME_THICKNESS + 1
        $iX = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_X] - $iPad
        $iY = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_Y] - $iPad
        $iW = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_W] + (2 * $iPad)
        $iH = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_H] + (2 * $iPad)
    Else
        ; Croix du pointeur libre, 11 x 11 centree.
        $iX = Int($g_fPadPointerX) - 5
        $iY = Int($g_fPadPointerY) - 5
        $iW = 11
        $iH = 11
    EndIf
    ; Rognee au buffer.
    Local $iR = $iX + $iW, $iB = $iY + $iH
    If $iX < 0 Then $iX = 0
    If $iY < 0 Then $iY = 0
    If $iR > $g_tEngine[$ENGINE_LOGICAL_WIDTH] Then $iR = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    If $iB > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then $iB = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    If $iR <= $iX Or $iB <= $iY Then Return False
    If Not PadFocus_EnsureOverlayResources($iR - $iX, $iB - $iY) Then Return False

    ; Les dessins GDI+ de l'image doivent etre dans le buffer avant la copie.
    DllCall($__g_hGDIPDll, "int", "GdipFlush", "handle", $g_tEngine[$ENGINE_LOGICAL_GFX], "int", 1)
    Layer_FlushGraphicsGdi()
    $g_aPadOverlayRect[0] = $iX
    $g_aPadOverlayRect[1] = $iY
    $g_aPadOverlayRect[2] = $iR - $iX
    $g_aPadOverlayRect[3] = $iB - $iY
    _WinAPI_BitBlt($g_hPadSaveDC, 0, 0, $g_aPadOverlayRect[2], $g_aPadOverlayRect[3], $hMemDC, $iX, $iY, $SRCCOPY)

    If $bFrame Then
        Local $iFx = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_X] - $PAD_FRAME_MARGIN - $PAD_FRAME_THICKNESS
        Local $iFy = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_Y] - $PAD_FRAME_MARGIN - $PAD_FRAME_THICKNESS
        Local $iFw = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_W] + (2 * ($PAD_FRAME_MARGIN + $PAD_FRAME_THICKNESS))
        Local $iFh = $g_aPadTargets[$g_iPadFocusIndex][$PAD_TGT_H] + (2 * ($PAD_FRAME_MARGIN + $PAD_FRAME_THICKNESS))
        ; Liseré sombre d'un pixel autour du cadre clair : lisible sur tout fond.
        PadFocus_DrawFrame($hMemDC, $iFx - 1, $iFy - 1, $iFw + 2, $iFh + 2, $PAD_FRAME_THICKNESS + 2, $g_hPadBrushShadow)
        PadFocus_DrawFrame($hMemDC, $iFx, $iFy, $iFw, $iFh, $PAD_FRAME_THICKNESS, $g_hPadBrushFocus)
    Else
        Local $iCx = Int($g_fPadPointerX), $iCy = Int($g_fPadPointerY)
        PadFocus_FillRect($hMemDC, $iCx - 5, $iCy - 1, 11, 3, $g_hPadBrushShadow)
        PadFocus_FillRect($hMemDC, $iCx - 1, $iCy - 5, 3, 11, $g_hPadBrushShadow)
        PadFocus_FillRect($hMemDC, $iCx - 4, $iCy, 9, 1, $g_hPadBrushFocus)
        PadFocus_FillRect($hMemDC, $iCx, $iCy - 4, 1, 9, $g_hPadBrushFocus)
    EndIf
    Layer_FlushGraphicsGdi()
    Return True
EndFunc

; Apres le BitBlt de Render_Present : rend au buffer les pixels du cadre.
Func PadFocus_EndPresentOverlay()
    _WinAPI_BitBlt($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_aPadOverlayRect[0], $g_aPadOverlayRect[1], _
            $g_aPadOverlayRect[2], $g_aPadOverlayRect[3], $g_hPadSaveDC, 0, 0, $SRCCOPY)
    Layer_FlushGraphicsGdi()
EndFunc

; Cadre creux de $iThick pixels.
Func PadFocus_DrawFrame($hDC, $iX, $iY, $iW, $iH, $iThick, $hBrush)
    PadFocus_FillRect($hDC, $iX, $iY, $iW, $iThick, $hBrush)
    PadFocus_FillRect($hDC, $iX, $iY + $iH - $iThick, $iW, $iThick, $hBrush)
    PadFocus_FillRect($hDC, $iX, $iY + $iThick, $iThick, $iH - (2 * $iThick), $hBrush)
    PadFocus_FillRect($hDC, $iX + $iW - $iThick, $iY + $iThick, $iThick, $iH - (2 * $iThick), $hBrush)
EndFunc

Func PadFocus_FillRect($hDC, $iX, $iY, $iW, $iH, $hBrush)
    If $iW <= 0 Or $iH <= 0 Then Return
    Static $tRect = DllStructCreate("long left;long top;long right;long bottom")
    DllStructSetData($tRect, "left", $iX)
    DllStructSetData($tRect, "top", $iY)
    DllStructSetData($tRect, "right", $iX + $iW)
    DllStructSetData($tRect, "bottom", $iY + $iH)
    DllCall("user32.dll", "int", "FillRect", "handle", $hDC, "struct*", $tRect, "handle", $hBrush)
EndFunc

; Pinceaux et calque de sauvegarde (au moins $iW x $iH), crees a la demande.
Func PadFocus_EnsureOverlayResources($iW, $iH)
    If $g_hPadBrushFocus = 0 Then
        $g_hPadBrushFocus = _WinAPI_CreateSolidBrush(PadFocus_ArgbToColorRef($COLOR_PAD_FOCUS))
        $g_hPadBrushShadow = _WinAPI_CreateSolidBrush(PadFocus_ArgbToColorRef($COLOR_PAD_FOCUS_SHADOW))
        Render_RegisterDisposer("PadFocus_DisposeOverlayResources")
    EndIf
    If $g_hPadSaveDC = 0 Then
        $g_hPadSaveDC = _WinAPI_CreateCompatibleDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
        If $g_hPadSaveDC = 0 Then Return False
    EndIf
    If $iW > $g_iPadSaveW Or $iH > $g_iPadSaveH Then
        If $g_hPadSaveBitmap <> 0 Then
            _WinAPI_SelectObject($g_hPadSaveDC, $g_hPadSaveOldBitmap)
            _WinAPI_DeleteObject($g_hPadSaveBitmap)
        EndIf
        Local $iNewW = ($iW > $g_iPadSaveW ? $iW : $g_iPadSaveW)
        Local $iNewH = ($iH > $g_iPadSaveH ? $iH : $g_iPadSaveH)
        $g_hPadSaveBitmap = _WinAPI_CreateDIB($iNewW, $iNewH)
        If $g_hPadSaveBitmap = 0 Then
            $g_iPadSaveW = 0
            $g_iPadSaveH = 0
            Return False
        EndIf
        $g_hPadSaveOldBitmap = _WinAPI_SelectObject($g_hPadSaveDC, $g_hPadSaveBitmap)
        $g_iPadSaveW = $iNewW
        $g_iPadSaveH = $iNewH
    EndIf
    Return True
EndFunc

Func PadFocus_DisposeOverlayResources()
    If $g_hPadSaveDC <> 0 And $g_hPadSaveOldBitmap <> 0 Then _WinAPI_SelectObject($g_hPadSaveDC, $g_hPadSaveOldBitmap)
    If $g_hPadSaveBitmap <> 0 Then _WinAPI_DeleteObject($g_hPadSaveBitmap)
    If $g_hPadSaveDC <> 0 Then _WinAPI_DeleteDC($g_hPadSaveDC)
    If $g_hPadBrushFocus <> 0 Then _WinAPI_DeleteObject($g_hPadBrushFocus)
    If $g_hPadBrushShadow <> 0 Then _WinAPI_DeleteObject($g_hPadBrushShadow)
    $g_hPadSaveDC = 0
    $g_hPadSaveBitmap = 0
    $g_hPadSaveOldBitmap = 0
    $g_iPadSaveW = 0
    $g_iPadSaveH = 0
    $g_hPadBrushFocus = 0
    $g_hPadBrushShadow = 0
EndFunc

; 0xAARRGGBB -> COLORREF GDI (0x00BBGGRR).
Func PadFocus_ArgbToColorRef($iArgb)
    Return BitOR(BitShift(BitAND($iArgb, 0xFF), -16), BitAND($iArgb, 0xFF00), BitAND(BitShift($iArgb, 16), 0xFF))
EndFunc

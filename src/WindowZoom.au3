#include-once

; ============================================================================
; Fenetre redimensionnable et zoom de la zone de jeu (issue #1338)
; ----------------------------------------------------------------------------
; La fenetre s'affiche pixel pour pixel et se redimensionne librement, jamais
; en dessous de sa taille minimale au zoom courant : la taille de base, ou la vue
; de jeu encadree agrandie si elle est plus grande (issue #1451). Un contenu plus
; grand que la fenetre defile (ViewScroll). Le zoom (x1, x2, x3) se
; choisit au bouton « Zoom » a gauche des boutons du bas, parmi ceux que l'ecran
; permet. Il ne grossit que la zone de jeu du hub (timeline + cadre de la vue),
; par un facteur entier : RenderOutGameUi_ApplyLayout. Sur les ecrans plein
; ecran, il grossit le contenu de la feuille hors colonne de gauche (ZoomedPage,
; issue #1340). Changer de zoom donne a la fenetre la taille complete du hub a ce
; zoom, ou toute la zone de travail si l'ecran ne la loge pas.
; La place en plus agrandit
; la zone logique : le contenu reste centre horizontalement et colle en haut, le
; fond remplit le reste, les pages defilantes montrent plus de lignes.
;
; Les messages de fenetre ne font que lever un drapeau : la taille logique et le
; buffer sont refaits en debut de frame (WindowZoom_ApplyPendingLayout), jamais
; au milieu d'un rendu.
;
; Le zoom, la position et la taille de la fenetre (et son etat agrandi) sont
; retenus d'une partie a l'autre dans les reglages applicatifs.
; Regles pures : WindowLayoutRules.au3.
; ============================================================================

Global Const $WINDOW_SETTING_ZOOM = "window_zoom"
; Rectangle de la fenetre a l'etat normal, « gauche,haut,droite,bas », en
; coordonnees de GetWindowPlacement.
Global Const $WINDOW_SETTING_RECT = "window_rect"
Global Const $WINDOW_SETTING_MAXIMIZED = "window_maximized"

; WINDOWPLACEMENT, et les valeurs de showCmd / flags utilisees ici.
Global Const $WINDOW_TAG_PLACEMENT = "uint length;uint flags;uint showCmd;long ptMinPosition[2];long ptMaxPosition[2];long rcNormalPosition[4]"
Global Const $WINDOW_SW_HIDE = 0
Global Const $WINDOW_SW_SHOWMINIMIZED = 2
Global Const $WINDOW_SW_SHOWMAXIMIZED = 3
Global Const $WINDOW_WPF_RESTORETOMAXIMIZED = 2
Global Const $WINDOW_MONITOR_DEFAULTTONULL = 0
Global Const $WINDOW_MONITOR_DEFAULTTONEAREST = 2
; Etats de WinGetState.
Global Const $WINDOW_STATE_MINIMIZED = 16
Global Const $WINDOW_STATE_MAXIMIZED = 32

; Zoom courant, et plus grand zoom que l'ecran de la fenetre permet.
Global $g_iWindowZoom = 1
Global $g_iWindowZoomMax = 1
; Cadre de la fenetre (bordures + barre de titre), mesure a la creation.
Global $g_iWindowFrameW = 0
Global $g_iWindowFrameH = 0
; Taille ou position changee depuis la derniere frame.
Global $g_bWindowLayoutPending = False
; Fenetre a agrandir a l'affichage (etat retenu).
Global $g_bWindowStartMaximized = False
; Hit-rect (x, y, w, h) du bouton « Zoom », pose a son dessin.
Global $g_aWindowZoomHit[4] = [0, 0, 0, 0]

; Zoom choisi par le joueur.
Func WindowZoom_GetZoom()
    Return $g_iWindowZoom
EndFunc

; Fenetre tout juste creee, encore cachee : mesure du cadre, placement et zoom
; retenus, puis taille logique. Le buffer logique n'existe pas encore.
Func WindowZoom_Init()
    WindowZoom_MeasureFrame()
    Local $bRestored = WindowZoom_RestorePlacement()
    $g_bWindowStartMaximized = (Int(Save_GetSetting($WINDOW_SETTING_MAXIMIZED, 0)) = 1)
    WindowZoom_RefreshMaxZoom()
    $g_iWindowZoom = WindowLayoutRules_ClampZoom(Int(Save_GetSetting($WINDOW_SETTING_ZOOM, $GAME_DEFAULT_SCALE)), $g_iWindowZoomMax)
    If $bRestored Then
        WindowZoom_EnsureClientFitsZoom()
    Else
        WindowZoom_ResizeToPreferred(True)
    EndIf
    WindowZoom_ApplyLayout()
EndFunc

; Affiche la fenetre, agrandie si elle l'etait a la fermeture.
Func WindowZoom_Show()
    GUISetState(@SW_SHOW, $g_tEngine[$ENGINE_GUI])
    If $g_bWindowStartMaximized Then GUISetState(@SW_MAXIMIZE, $g_tEngine[$ENGINE_GUI])
EndFunc

Func WindowZoom_RegisterMessages()
    GUIRegisterMsg($WM_GETMINMAXINFO, WindowZoom_WMGetMinMaxInfo)
    GUIRegisterMsg($WM_SIZE, WindowZoom_WMSizeOrMove)
    GUIRegisterMsg($WM_MOVE, WindowZoom_WMSizeOrMove)
EndFunc

; Zone cliente minimale au zoom $iZoom (issue #1451) : la taille de base, ou la
; vue de jeu encadree agrandie si elle est plus grande. Le reste defile.
Func WindowZoom_MinClientWidth($iZoom)
    Return WindowLayoutRules_MinClientSize($GAME_BASE_WIDTH, $OUT_UI_FRAME_W, $iZoom)
EndFunc

Func WindowZoom_MinClientHeight($iZoom)
    Return WindowLayoutRules_MinClientSize($GAME_BASE_LOGICAL_HEIGHT, $OUT_UI_FRAME_H, $iZoom)
EndFunc

; Taille minimale de la fenetre au zoom courant, cadre compris. Avant la mesure
; du cadre (pendant GUICreate), comportement par defaut.
Func WindowZoom_WMGetMinMaxInfo($hWnd, $iMsg, $wParam, $lParam)
    If $hWnd <> $g_tEngine[$ENGINE_GUI] Or $g_iWindowFrameW <= 0 Then Return $GUI_RUNDEFMSG
    Local $tInfo = DllStructCreate("long Reserved[2];long MaxSize[2];long MaxPosition[2];long MinTrack[2];long MaxTrack[2]", $lParam)
    DllStructSetData($tInfo, "MinTrack", WindowZoom_MinClientWidth($g_iWindowZoom) + $g_iWindowFrameW, 1)
    DllStructSetData($tInfo, "MinTrack", WindowZoom_MinClientHeight($g_iWindowZoom) + $g_iWindowFrameH, 2)
    Return 0
EndFunc

; Gestionnaire de message : il peut tomber au milieu du rendu, il ne fait donc
; que lever le drapeau. Le deplacement compte aussi : l'ecran, donc le zoom
; maximal, peut changer.
Func WindowZoom_WMSizeOrMove($hWnd, $iMsg, $wParam, $lParam)
    If $hWnd = $g_tEngine[$ENGINE_GUI] Then $g_bWindowLayoutPending = True
    Return $GUI_RUNDEFMSG
EndFunc

; En debut de frame, avant la saisie : applique un changement de taille ou de
; position recu depuis la frame precedente.
Func WindowZoom_ApplyPendingLayout()
    If Not $g_bWindowLayoutPending Then Return
    $g_bWindowLayoutPending = False
    WindowZoom_ApplyLayout()
EndFunc

; Relit la zone cliente et le zoom que l'ecran permet, puis refait la taille
; logique ; le zoom lui-meme est lu par la mise en page de l'UI
; (RenderOutGameUi_UpdateLayout).
Func WindowZoom_ApplyLayout()
    Local $hGui = $g_tEngine[$ENGINE_GUI]
    If $hGui = 0 Then Return
    ; Fenetre reduite : zone cliente nulle, on garde la mise en page.
    If BitAND(WinGetState($hGui), $WINDOW_STATE_MINIMIZED) Then Return
    Local $aClient = WinGetClientSize($hGui)
    If Not IsArray($aClient) Then Return
    If $aClient[0] < 1 Or $aClient[1] < 1 Then Return

    ; Fenetre passee sur un ecran trop petit pour le zoom courant : il redescend.
    WindowZoom_RefreshMaxZoom()
    If $g_iWindowZoom > $g_iWindowZoomMax Then $g_iWindowZoom = $g_iWindowZoomMax

    $g_tEngine[$ENGINE_WINDOW_WIDTH] = $aClient[0]
    $g_tEngine[$ENGINE_WINDOW_HEIGHT] = $aClient[1]
    WindowZoom_SyncLogicalSize()
EndFunc

; Taille logique de l'ecran affiche (issue #1451), et defilement qui va avec. Le
; buffer logique n'est refait que si elle change. Appelee au changement de fenetre
; et en debut d'image : un ecran qui s'ouvre ou se ferme n'a pas le meme contenu.
Func WindowZoom_SyncLogicalSize()
    If $g_tEngine[$ENGINE_GUI] = 0 Then Return
    Local $iPageKind = RenderOutGameUi_GetPageKind()
    Local $bSelfScroll = (ViewScroll_GetSelfPage() <> $VIEW_SCROLL_PAGE_NONE)
    Local $iWidth = RenderOutGameUi_GetLogicalWidth($iPageKind, $g_iWindowZoom, $g_tEngine[$ENGINE_WINDOW_WIDTH])
    Local $iHeight = RenderOutGameUi_GetLogicalHeight($iPageKind, $bSelfScroll, $g_iWindowZoom, $g_tEngine[$ENGINE_WINDOW_HEIGHT])
    If $iWidth <> $g_tEngine[$ENGINE_LOGICAL_WIDTH] Or $iHeight <> $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then
        Render_ResizeLogicalTarget($iWidth, $iHeight)
    EndIf
    ViewScroll_Sync($iPageKind, $bSelfScroll)
EndFunc

; Cadre = taille exterieure - zone cliente.
Func WindowZoom_MeasureFrame()
    Local $hGui = $g_tEngine[$ENGINE_GUI]
    Local $aPos = WinGetPos($hGui)
    Local $aClient = WinGetClientSize($hGui)
    If Not IsArray($aPos) Or Not IsArray($aClient) Then Return
    $g_iWindowFrameW = $aPos[2] - $aClient[0]
    $g_iWindowFrameH = $aPos[3] - $aClient[1]
EndFunc

; Zone de travail (sans la barre des taches) de l'ecran le plus proche de la
; fenetre : [gauche, haut, droite, bas]. Repli : le bureau principal.
Func WindowZoom_GetWorkArea()
    Local $aWork[4] = [0, 0, @DesktopWidth, @DesktopHeight]
    Local $aMonitor = DllCall("user32.dll", "handle", "MonitorFromWindow", "hwnd", $g_tEngine[$ENGINE_GUI], _
            "dword", $WINDOW_MONITOR_DEFAULTTONEAREST)
    If @error Or Not IsArray($aMonitor) Or $aMonitor[0] = 0 Then Return $aWork
    Local $tInfo = DllStructCreate("dword cbSize;long rcMonitor[4];long rcWork[4];dword dwFlags")
    DllStructSetData($tInfo, "cbSize", DllStructGetSize($tInfo))
    Local $aRet = DllCall("user32.dll", "bool", "GetMonitorInfoW", "handle", $aMonitor[0], "struct*", $tInfo)
    If @error Or Not IsArray($aRet) Or Not $aRet[0] Then Return $aWork
    For $i = 0 To 3
        $aWork[$i] = DllStructGetData($tInfo, "rcWork", $i + 1)
    Next
    Return $aWork
EndFunc

; Plus grand zoom dont la vue de jeu encadree tient dans l'ecran (issue #1451).
Func WindowZoom_RefreshMaxZoom()
    Local $aWork = WindowZoom_GetWorkArea()
    $g_iWindowZoomMax = WindowLayoutRules_MaxZoom($aWork[2] - $aWork[0], $aWork[3] - $aWork[1], _
            $g_iWindowFrameW, $g_iWindowFrameH, $OUT_UI_FRAME_W, $OUT_UI_FRAME_H)
EndFunc

; Agrandit la fenetre (a l'etat normal) si elle est plus petite que sa taille
; minimale au zoom courant, en la gardant dans la zone de travail.
Func WindowZoom_EnsureClientFitsZoom()
    Local $hGui = $g_tEngine[$ENGINE_GUI]
    If BitAND(WinGetState($hGui), $WINDOW_STATE_MAXIMIZED) Then Return
    Local $aPos = WinGetPos($hGui)
    If Not IsArray($aPos) Then Return
    Local $iW = $aPos[2]
    Local $iH = $aPos[3]
    Local $iMinW = WindowZoom_MinClientWidth($g_iWindowZoom) + $g_iWindowFrameW
    Local $iMinH = WindowZoom_MinClientHeight($g_iWindowZoom) + $g_iWindowFrameH
    If $iW < $iMinW Then $iW = $iMinW
    If $iH < $iMinH Then $iH = $iMinH
    If $iW = $aPos[2] And $iH = $aPos[3] Then Return
    WindowZoom_MoveInWorkArea($aPos[0], $aPos[1], $iW, $iH, WindowZoom_GetWorkArea())
EndFunc

; Changement de zoom (issue #1340) : la fenetre a l'etat normal prend la taille
; complete du hub au nouveau zoom, qu'il monte ou descende, ou toute la zone de
; travail sur l'axe ou l'ecran ne la loge pas (issue #1451). Le coin haut-gauche
; reste en place, la fenetre restant dans la zone de travail ; $bCenter la centre
; sur l'ecran (pas de position retenue). Agrandie : inchangee.
Func WindowZoom_ResizeToPreferred($bCenter = False)
    Local $hGui = $g_tEngine[$ENGINE_GUI]
    If BitAND(WinGetState($hGui), $WINDOW_STATE_MAXIMIZED) Then Return
    Local $aPos = WinGetPos($hGui)
    If Not IsArray($aPos) Then Return
    Local $aWork = WindowZoom_GetWorkArea()
    Local $iW = $g_iWindowFrameW + WindowLayoutRules_PreferredClientSize( _
            WindowLayoutRules_FullSize($GAME_BASE_WIDTH, $OUT_UI_ZOOM_ZONE_W, $g_iWindowZoom), _
            WindowZoom_MinClientWidth($g_iWindowZoom), $aWork[2] - $aWork[0] - $g_iWindowFrameW)
    Local $iH = $g_iWindowFrameH + WindowLayoutRules_PreferredClientSize( _
            WindowLayoutRules_FullSize($GAME_BASE_LOGICAL_HEIGHT, $OUT_UI_ZOOM_ZONE_H, $g_iWindowZoom), _
            WindowZoom_MinClientHeight($g_iWindowZoom), $aWork[3] - $aWork[1] - $g_iWindowFrameH)
    If $iW = $aPos[2] And $iH = $aPos[3] Then Return

    Local $iX = $aPos[0]
    Local $iY = $aPos[1]
    If $bCenter Then
        $iX = $aWork[0] + Int(($aWork[2] - $aWork[0] - $iW) / 2)
        $iY = $aWork[1] + Int(($aWork[3] - $aWork[1] - $iH) / 2)
    EndIf
    WindowZoom_MoveInWorkArea($iX, $iY, $iW, $iH, $aWork)
EndFunc

; Pose la fenetre en ($iX, $iY), taille $iW x $iH, ramenee dans la zone de
; travail $aWork [gauche, haut, droite, bas].
Func WindowZoom_MoveInWorkArea($iX, $iY, $iW, $iH, $aWork)
    $iX = WindowLayoutRules_ClampWindowPos($iX, $iW, $aWork[0], $aWork[2])
    $iY = WindowLayoutRules_ClampWindowPos($iY, $iH, $aWork[1], $aWork[3])
    WinMove($g_tEngine[$ENGINE_GUI], "", $iX, $iY, $iW, $iH)
EndFunc

; Remet la fenetre (encore cachee) au rectangle retenu, s'il touche encore un
; ecran. Retourne True si le placement a ete applique.
Func WindowZoom_RestorePlacement()
    Local $aRect = StringSplit(Save_GetSetting($WINDOW_SETTING_RECT, ""), ",", 2)
    If UBound($aRect) <> 4 Then Return False
    Local $tRect = DllStructCreate("long Left;long Top;long Right;long Bottom")
    For $i = 0 To 3
        If Not StringIsInt($aRect[$i]) Then Return False
        DllStructSetData($tRect, $i + 1, Int($aRect[$i]))
    Next
    If DllStructGetData($tRect, "Right") <= DllStructGetData($tRect, "Left") Then Return False
    If DllStructGetData($tRect, "Bottom") <= DllStructGetData($tRect, "Top") Then Return False
    Local $aMonitor = DllCall("user32.dll", "handle", "MonitorFromRect", "struct*", $tRect, "dword", $WINDOW_MONITOR_DEFAULTTONULL)
    If @error Or Not IsArray($aMonitor) Or $aMonitor[0] = 0 Then Return False

    Local $tPlacement = DllStructCreate($WINDOW_TAG_PLACEMENT)
    DllStructSetData($tPlacement, "length", DllStructGetSize($tPlacement))
    DllStructSetData($tPlacement, "showCmd", $WINDOW_SW_HIDE)
    For $i = 1 To 4
        DllStructSetData($tPlacement, "rcNormalPosition", DllStructGetData($tRect, $i), $i)
    Next
    Local $aRet = DllCall("user32.dll", "bool", "SetWindowPlacement", "hwnd", $g_tEngine[$ENGINE_GUI], "struct*", $tPlacement)
    Return (Not @error And IsArray($aRet) And $aRet[0])
EndFunc

; A la fermeture : zoom, rectangle a l'etat normal et etat agrandi.
Func WindowZoom_SaveSettings()
    Local $hGui = $g_tEngine[$ENGINE_GUI]
    If $hGui = 0 Then Return
    Save_SetSetting($WINDOW_SETTING_ZOOM, $g_iWindowZoom)
    Local $tPlacement = DllStructCreate($WINDOW_TAG_PLACEMENT)
    DllStructSetData($tPlacement, "length", DllStructGetSize($tPlacement))
    Local $aRet = DllCall("user32.dll", "bool", "GetWindowPlacement", "hwnd", $hGui, "struct*", $tPlacement)
    If @error Or Not IsArray($aRet) Or Not $aRet[0] Then Return
    Save_SetSetting($WINDOW_SETTING_RECT, DllStructGetData($tPlacement, "rcNormalPosition", 1) & "," & _
            DllStructGetData($tPlacement, "rcNormalPosition", 2) & "," & _
            DllStructGetData($tPlacement, "rcNormalPosition", 3) & "," & _
            DllStructGetData($tPlacement, "rcNormalPosition", 4))
    ; Fermee reduite : on retient l'etat qu'elle retrouverait en sortant de la
    ; barre des taches.
    Local $iShowCmd = DllStructGetData($tPlacement, "showCmd")
    Local $bMaximized = ($iShowCmd = $WINDOW_SW_SHOWMAXIMIZED) Or _
            ($iShowCmd = $WINDOW_SW_SHOWMINIMIZED And BitAND(DllStructGetData($tPlacement, "flags"), $WINDOW_WPF_RESTORETOMAXIMIZED) <> 0)
    Save_SetSetting($WINDOW_SETTING_MAXIMIZED, ($bMaximized ? 1 : 0))
EndFunc

; ---------------------------------------------------------------------------
; Bouton « Zoom » (rangee des boutons du bas, a gauche de « Signaler un bug »)
; ---------------------------------------------------------------------------

; Le zoom est possible si l'ecran loge la vue de jeu encadree au moins en x2.
Func WindowZoom_IsAvailable()
    Return $g_iWindowZoomMax >= 2
EndFunc

Func WindowZoom_IsButtonHovered($iMouseX, $iMouseY)
    Return RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aWindowZoomHit)
EndFunc

; Etat du bouton qui change son dessin, pour la cle des boutons du bas.
Func WindowZoom_BuildButtonKey()
    Return $g_iWindowZoom & "," & (WindowZoom_IsAvailable() ? 1 : 0)
EndFunc

; Dessine le bouton aligne sur son bord DROIT, meme gabarit que « Signaler un
; bug ». Grise (et sans survol) quand l'ecran est trop petit pour zoomer.
; Remplit son hit-rect, retourne son bord gauche.
Func WindowZoom_DrawButton($hGraphics, $iRightX, $iY, $iH)
    Local $iPadX = $OUT_UI_BUTTON_THIN_PAD
    Local $iTextSize = 9
    Local $sLabel = L10n_Get("OutUi_Zoom", __L10n_P("zoom", $g_iWindowZoom))
    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, False)
    Local $iBtnW = $iPadX + $iTextW + $iPadX
    Local $iX = $iRightX - $iBtnW

    Local $bEnabled = WindowZoom_IsAvailable()
    Local $iBgColor = ($bEnabled ? 0 : $COLOR_BUTTON_DISABLED)
    Local $iTextColor = ($bEnabled ? $COLOR_WHITE : $COLOR_BUTTON_DISABLED_TEXT)
    RenderOutGameUi_DrawButtonBg($hGraphics, $iX, $iY, $iBtnW, $iH, _
            $bEnabled And RenderOutGameUi_IsRectHoveredNow($iX, $iY, $iBtnW, $iH), $iBgColor)
    RenderOutGameUi_DrawText($hGraphics, $sLabel, $iX + $iPadX, $iY + Int(($iH - 14) / 2), _
            $iTextSize, $iTextColor, False, $iTextW + 6, 14)

    $g_aWindowZoomHit[0] = $iX
    $g_aWindowZoomHit[1] = $iY
    $g_aWindowZoomHit[2] = $iBtnW
    $g_aWindowZoomHit[3] = $iH
    Return $iX
EndFunc

; Infobulle du bouton grise, au survol. Dessinee a chaque frame apres la vue de
; jeu, qu'elle recouvre en partie ; le survol entre dans la cle des boutons du
; bas, sa fin redessine donc l'UI et efface l'infobulle.
Func WindowZoom_DrawTip($hGraphics)
    If $hGraphics = 0 Or WindowZoom_IsAvailable() Then Return
    If Not WindowZoom_IsButtonHovered($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then Return
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $g_aWindowZoomHit[0] + Int($g_aWindowZoomHit[2] / 2), _
            $g_aWindowZoomHit[1], L10n_Get("OutUi_ZoomScreenTooSmall"))
EndFunc

; Clic sur le bouton : zoom suivant parmi ceux que l'ecran permet. Grise, le
; clic est consomme sans effet. Retourne True si le clic est consomme.
Func WindowZoom_HandleClick($iMouseX, $iMouseY)
    If Not WindowZoom_IsButtonHovered($iMouseX, $iMouseY) Then Return False
    If Not WindowZoom_IsAvailable() Then Return True
    WindowZoom_SetZoom(WindowLayoutRules_NextZoom($g_iWindowZoom, $g_iWindowZoomMax))
    Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
    Return True
EndFunc

; Nouveau zoom : retenu, fenetre mise a la taille de ce zoom (issue #1340), mise
; en page refaite tout de suite, vue de jeu recentree.
Func WindowZoom_SetZoom($iZoom)
    $g_iWindowZoom = WindowLayoutRules_ClampZoom($iZoom, $g_iWindowZoomMax)
    Save_SetSetting($WINDOW_SETTING_ZOOM, $g_iWindowZoom)
    WindowZoom_ResizeToPreferred()
    WindowZoom_ApplyLayout()
    $g_bWindowLayoutPending = False
    RenderOutGameUi_RequestRedraw()
EndFunc

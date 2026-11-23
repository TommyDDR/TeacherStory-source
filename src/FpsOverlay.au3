#include-once

; ============================================================================
; Compteur d'images par seconde a l'ecran : touche D
; ----------------------------------------------------------------------------
; En dev comme en release, la touche D affiche ou masque la cadence mesuree
; ($ENGINE_LAST_FPS, comptee chaque seconde par Game_Update) en haut a droite
; de la fenetre : police big, fond sombre semi-transparent et bordure fine.
; Masque au lancement, non persiste.
;
; La pastille est cuite dans un bitmap, refait seulement quand la valeur ou la
; langue changent (une fois par seconde au plus). Elle est posee dans le buffer
; logique juste pour la copie a l'ecran, puis les pixels recouverts lui sont
; rendus (meme principe que le cadre de la manette, PadFocus.au3) : l'UI hors
; jeu, conservee d'une frame a l'autre, ne la verrait sinon s'accumuler sur
; elle-meme, son fond semi-transparent devenant opaque.
; ============================================================================

Global Const $FPS_OVERLAY_KEY = 0x44             ; touche D
Global Const $FPS_OVERLAY_TEXT_SIZE = 12         ; police big, taille brute
Global Const $FPS_OVERLAY_PAD_X = 6              ; marge interieure horizontale
Global Const $FPS_OVERLAY_PAD_Y = 3              ; marge interieure verticale
Global Const $FPS_OVERLAY_MARGIN = 6             ; ecart avec les bords de la fenetre
Global Const $FPS_OVERLAY_RADIUS = 3
Global Const $FPS_OVERLAY_BG = 0x99000000        ; fond noir semi-transparent

Global $g_bFpsOverlayVisible = False
Global $g_hFpsOverlayBitmap = 0
Global $g_sFpsOverlayKey = ""
Global $g_iFpsOverlayW = 0
Global $g_iFpsOverlayH = 0
; Sauvegarde des pixels du buffer recouverts le temps de la copie a l'ecran.
Global $g_hFpsOverlaySaveDC = 0
Global $g_hFpsOverlaySaveBitmap = 0
Global $g_hFpsOverlaySaveOldBitmap = 0
Global $g_iFpsOverlaySaveW = 0
Global $g_iFpsOverlaySaveH = 0
Global $g_aFpsOverlayRect[4] = [0, 0, 0, 0]

Func FpsOverlay_IsVisible()
    Return $g_bFpsOverlayVisible
EndFunc

; Touche D, en dev comme en release, sur tous les ecrans. Appelee par
; Input_Handle apres les outils de dev (le selecteur d'attaque capte les lettres
; et sort avant).
Func FpsOverlay_HandleKeyboard()
    Static Local $bKeyDown = False
    Local $bKeyNow = Input_IsKeyDown($FPS_OVERLAY_KEY)
    Local $bPressed = ($bKeyNow And Not $bKeyDown)
    $bKeyDown = $bKeyNow
    If $bPressed Then FpsOverlay_Toggle()
EndFunc

Func FpsOverlay_Toggle()
    $g_bFpsOverlayVisible = Not $g_bFpsOverlayVisible
EndFunc

; Pastille cuite pour la cadence courante, 0 si rien a dessiner.
Func FpsOverlay_GetBitmap()
    Local $iFps = Int($g_tEngine[$ENGINE_LAST_FPS])
    Local $sKey = L10n_Locale() & "|" & $iFps
    If $g_hFpsOverlayBitmap <> 0 And $g_sFpsOverlayKey = $sKey Then Return $g_hFpsOverlayBitmap
    FpsOverlay_DisposeBitmap()

    Local $hFont = Render_GetBigFontRaw($FPS_OVERLAY_TEXT_SIZE)
    If $hFont = 0 Then Return 0
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $sText = L10n_Get("FpsOverlay_Value", __L10n_P("fps", $iFps))

    ; Mesure sur le contexte du buffer logique : meme police, meme format.
    Local $iTextW = 0, $iTextH = 0
    Render_MeasureBigTextWithFont($g_tEngine[$ENGINE_LOGICAL_GFX], $hFont, $hFmt, $sText, $iTextW, $iTextH)
    Local $iW = $iTextW + 2 * $FPS_OVERLAY_PAD_X
    Local $iH = $iTextH + 2 * $FPS_OVERLAY_PAD_Y

    Local $hG = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iW, $iH, $hG)
    If $hBitmap = 0 Then Return 0
    Render_RegisterDisposer("FpsOverlay_DisposeCache")
    _GDIPlus_GraphicsClear($hG, 0x00000000)
    Render_FillRoundedRect($hG, 0, 0, $iW, $iH, $FPS_OVERLAY_RADIUS, Render_GetSolidBrush($FPS_OVERLAY_BG))
    Local $hPath = Render_CreateRoundedRectPath(0, 0, $iW - 1, $iH - 1, $FPS_OVERLAY_RADIUS)
    If $hPath <> 0 Then
        Local $hPen = _GDIPlus_PenCreate($COLOR_POPUP_BORDER, 1)
        _GDIPlus_GraphicsDrawPath($hG, $hPath, $hPen)
        _GDIPlus_PenDispose($hPen)
        _GDIPlus_PathDispose($hPath)
    EndIf
    Local $tLayout = _GDIPlus_RectFCreate($FPS_OVERLAY_PAD_X, $FPS_OVERLAY_PAD_Y, $iTextW + 4, $iTextH + 4)
    _GDIPlus_GraphicsDrawStringEx($hG, $sText, $hFont, $tLayout, $hFmt, Render_GetSolidBrush($COLOR_WHITE))
    _GDIPlus_GraphicsDispose($hG)

    $g_hFpsOverlayBitmap = $hBitmap
    $g_sFpsOverlayKey = $sKey
    $g_iFpsOverlayW = $iW
    $g_iFpsOverlayH = $iH
    Return $hBitmap
EndFunc

; Avant le BitBlt de Render_Present : sauve les pixels du buffer sous la
; pastille puis la pose. True si FpsOverlay_EndPresentOverlay doit suivre.
Func FpsOverlay_BeginPresentOverlay()
    If Not $g_bFpsOverlayVisible Then Return False
    Local $hMemDC = $g_tEngine[$ENGINE_PRESENT_MEM_DC]
    If $hMemDC = 0 Or $g_tEngine[$ENGINE_LOGICAL_GFX] = 0 Then Return False
    Local $hBitmap = FpsOverlay_GetBitmap()
    If $hBitmap = 0 Then Return False

    ; Coin haut droit de la partie visible du buffer (issue #1451).
    Local $iRight = ViewScroll_GetX() + $g_tEngine[$ENGINE_WINDOW_WIDTH]
    If $iRight <= 0 Or $iRight > $g_tEngine[$ENGINE_LOGICAL_WIDTH] Then $iRight = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iX = $iRight - $FPS_OVERLAY_MARGIN - $g_iFpsOverlayW
    Local $iY = ViewScroll_GetY() + $FPS_OVERLAY_MARGIN
    If $iX < 0 Then $iX = 0
    Local $iW = $g_iFpsOverlayW, $iH = $g_iFpsOverlayH
    If $iX + $iW > $g_tEngine[$ENGINE_LOGICAL_WIDTH] Then $iW = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iX
    If $iY + $iH > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $iY
    If $iW <= 0 Or $iH <= 0 Then Return False
    If Not FpsOverlay_EnsureSaveResources($iW, $iH) Then Return False

    ; Les dessins GDI+ de l'image doivent etre dans le buffer avant la sauvegarde.
    DllCall($__g_hGDIPDll, "int", "GdipFlush", "handle", $g_tEngine[$ENGINE_LOGICAL_GFX], "int", 1)
    Layer_FlushGraphicsGdi()
    $g_aFpsOverlayRect[0] = $iX
    $g_aFpsOverlayRect[1] = $iY
    $g_aFpsOverlayRect[2] = $iW
    $g_aFpsOverlayRect[3] = $iH
    _WinAPI_BitBlt($g_hFpsOverlaySaveDC, 0, 0, $iW, $iH, $hMemDC, $iX, $iY, $SRCCOPY)

    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hBitmap, $iX, $iY, $g_iFpsOverlayW, $g_iFpsOverlayH)
    DllCall($__g_hGDIPDll, "int", "GdipFlush", "handle", $g_tEngine[$ENGINE_LOGICAL_GFX], "int", 1)
    Return True
EndFunc

; Apres le BitBlt de Render_Present : rend au buffer les pixels de la pastille.
Func FpsOverlay_EndPresentOverlay()
    _WinAPI_BitBlt($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_aFpsOverlayRect[0], $g_aFpsOverlayRect[1], _
            $g_aFpsOverlayRect[2], $g_aFpsOverlayRect[3], $g_hFpsOverlaySaveDC, 0, 0, $SRCCOPY)
    Layer_FlushGraphicsGdi()
EndFunc

Func FpsOverlay_EnsureSaveResources($iW, $iH)
    If $g_hFpsOverlaySaveDC = 0 Then
        $g_hFpsOverlaySaveDC = _WinAPI_CreateCompatibleDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
        If $g_hFpsOverlaySaveDC = 0 Then Return False
        Render_RegisterDisposer("FpsOverlay_DisposeCache")
    EndIf
    If $iW > $g_iFpsOverlaySaveW Or $iH > $g_iFpsOverlaySaveH Then
        If $g_hFpsOverlaySaveBitmap <> 0 Then
            _WinAPI_SelectObject($g_hFpsOverlaySaveDC, $g_hFpsOverlaySaveOldBitmap)
            _WinAPI_DeleteObject($g_hFpsOverlaySaveBitmap)
        EndIf
        Local $iNewW = ($iW > $g_iFpsOverlaySaveW ? $iW : $g_iFpsOverlaySaveW)
        Local $iNewH = ($iH > $g_iFpsOverlaySaveH ? $iH : $g_iFpsOverlaySaveH)
        $g_hFpsOverlaySaveBitmap = _WinAPI_CreateDIB($iNewW, $iNewH)
        If $g_hFpsOverlaySaveBitmap = 0 Then
            $g_iFpsOverlaySaveW = 0
            $g_iFpsOverlaySaveH = 0
            Return False
        EndIf
        $g_hFpsOverlaySaveOldBitmap = _WinAPI_SelectObject($g_hFpsOverlaySaveDC, $g_hFpsOverlaySaveBitmap)
        $g_iFpsOverlaySaveW = $iNewW
        $g_iFpsOverlaySaveH = $iNewH
    EndIf
    Return True
EndFunc

Func FpsOverlay_DisposeBitmap()
    If $g_hFpsOverlayBitmap <> 0 Then _GDIPlus_BitmapDispose($g_hFpsOverlayBitmap)
    $g_hFpsOverlayBitmap = 0
    $g_sFpsOverlayKey = ""
EndFunc

Func FpsOverlay_DisposeCache()
    FpsOverlay_DisposeBitmap()
    If $g_hFpsOverlaySaveDC <> 0 And $g_hFpsOverlaySaveOldBitmap <> 0 Then _
            _WinAPI_SelectObject($g_hFpsOverlaySaveDC, $g_hFpsOverlaySaveOldBitmap)
    If $g_hFpsOverlaySaveBitmap <> 0 Then _WinAPI_DeleteObject($g_hFpsOverlaySaveBitmap)
    If $g_hFpsOverlaySaveDC <> 0 Then _WinAPI_DeleteDC($g_hFpsOverlaySaveDC)
    $g_hFpsOverlaySaveDC = 0
    $g_hFpsOverlaySaveBitmap = 0
    $g_hFpsOverlaySaveOldBitmap = 0
    $g_iFpsOverlaySaveW = 0
    $g_iFpsOverlaySaveH = 0
EndFunc

#include-once

; Helpers partages entre les editeurs in-game (CutsceneEditor F7, NodeEditor F8).
; Centralise : constantes de panneau, primitives de rendu, gestion du curseur,
; saisie texte / numerique avec layout clavier (AZERTY/QWERTY), badge mode.
;
; Conventions : un seul editeur actif a la fois, donc l'etat de saisie ici est
; un singleton. Chaque editeur appelle Begin/Handle/GetValue puis lit le statut.

;--- Couleurs UI -----------------------------------------------------------

Global Const $EDITOR_BG_COLOR        = 0xC0101010
Global Const $EDITOR_TEXT_COLOR      = $COLOR_WHITE
Global Const $EDITOR_TEXT_DIM_COLOR  = 0xFFAAAAAA
; Bleu clair de mise en avant d'une ligne de liste (selecteur d'attaque debug).
Global Const $EDITOR_TEXT_ACCENT_COLOR = 0xFF7FC8FF
; Fond de la ligne selectionnee au clavier dans une liste, distinct du fond de
; survol ($EDITOR_HIGHLIGHT_COLOR) pour que les deux se lisent ensemble.
Global Const $EDITOR_LIST_SELECTED_COLOR = 0x80258695
Global Const $EDITOR_HIGHLIGHT_COLOR = 0x80FFD700
Global Const $EDITOR_BADGE_COLOR     = 0xFFFFD700
Global Const $EDITOR_POINT_COLOR     = 0xFFFFD700
Global Const $EDITOR_POINT_LINK_COLOR = 0xFFFF7F27

;--- Layout panneaux -------------------------------------------------------

Global Const $EDITOR_PANEL_LEFT_W   = 178
Global Const $EDITOR_PANEL_BOTTOM_H = 70
Global Const $EDITOR_PANEL_RIGHT_W  = 168
Global Const $EDITOR_PANEL_PAD      = 6
Global Const $EDITOR_LIST_LINE_H    = 13
Global Const $EDITOR_HELP_LINE_H    = 10

Global Const $EDITOR_MAX_TEXT_LEN = 64

;--- Statuts saisie --------------------------------------------------------

Global Enum _
        $EDITOR_INPUT_IN_PROGRESS = 0, _
        $EDITOR_INPUT_COMMITTED, _
        $EDITOR_INPUT_CANCELLED

;--- Etat singleton saisie -------------------------------------------------

Global $g_sEditorTextBuffer = ""
Global $g_sEditorNumberBuffer = ""
Global $g_iEditorNumberSign = 1
Global $g_bEditorNumberIsHex = False

; Edge detection partagee.
Global $g_bEditorKeyEnterDown = False
Global $g_bEditorKeyBackspaceDown = False
Global $g_bEditorKeyMinusDown = False

;--- Primitives de rendu ---------------------------------------------------

Func EditorCommon_FillRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hBrush = _GDIPlus_BrushCreateSolid($iColor)
    If $hBrush = 0 Then Return
    _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY, $iW, $iH, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func EditorCommon_DrawText($hGraphics, $sText, $iX, $iY, $iColor = $EDITOR_TEXT_COLOR)
    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sText, $iX, $iY, 1, $iColor, $COLOR_BLACK)
EndFunc

; Badge "[F7 EDITOR <mode>]" centre haut, fond + texte.
Func EditorCommon_DrawBadge($hGraphics, $sLabel)
    Local $iX = Int($g_tEngine[$ENGINE_LOGICAL_WIDTH] / 2) - 60
    Local $iY = 2
    EditorCommon_FillRect($hGraphics, $iX - 2, $iY - 1, 130, 20, $EDITOR_BG_COLOR)
    EditorCommon_DrawText($hGraphics, $sLabel, $iX, $iY, $EDITOR_BADGE_COLOR)
EndFunc

; Met a jour ENGINE_MOUSE_X/Y depuis le curseur natif (logique partagee
; avec Input_Handle, mais qu'on duplique pendant que les editeurs court-
; circuitent l'input). Renvoie True si le curseur est dans le game view.
Func EditorCommon_UpdateMousePosition()
    Local $aCursor = GUIGetCursorInfo($g_tEngine[$ENGINE_GUI])
    If Not IsArray($aCursor) Then Return False
    Local $iUiMouseX = Int($aCursor[0] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
    Local $iUiMouseY = Int($aCursor[1] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
    Local $iGameMouseX = $iUiMouseX
    Local $iGameMouseY = $iUiMouseY
    Local $bInGame = RenderOutGameUi_ScreenToGamePoint($iUiMouseX, $iUiMouseY, $iGameMouseX, $iGameMouseY)
    $g_bMouseInGameView = $bInGame
    $g_tEngine[$ENGINE_MOUSE_X] = ($bInGame ? $iGameMouseX : $iUiMouseX)
    $g_tEngine[$ENGINE_MOUSE_Y] = ($bInGame ? $iGameMouseY : $iUiMouseY)
    Return $bInGame
EndFunc

; Crosshair a la position souris (ENGINE_MOUSE_X/Y, en coords logiques in-game).
Func EditorCommon_DrawCrosshair($hGraphics)
    Local $iMx = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMy = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $hPen = _GDIPlus_PenCreate($EDITOR_BADGE_COLOR, 1)
    If $hPen = 0 Then Return
    _GDIPlus_GraphicsDrawLine($hGraphics, $iMx - 6, $iMy, $iMx + 6, $iMy, $hPen)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iMx, $iMy - 6, $iMx, $iMy + 6, $hPen)
    _GDIPlus_PenDispose($hPen)
EndFunc

;--- Curseur souris : warp vers un point monde ----------------------------

; Teleporte le curseur souris a la position ecran correspondant au point monde.
; Conversion : world -> game-view logical -> client logical -> client physique
; -> ecran physique via _WinAPI_ClientToScreen, puis _WinAPI_SetCursorPos.
; Utile pour entrer en mode PLACE_POINT sans devoir traverser l'ecran a la main.
Func EditorCommon_WarpCursorToWorldPoint($iWorldX, $iWorldY)
    Local $iGameLogicalX = Render_WorldToScreenX($iWorldX)
    Local $iGameLogicalY = Render_WorldToScreenY($iWorldY)

    Local $iClientLogicalX = $iGameLogicalX + $g_tEngine[$ENGINE_GAME_VIEW_X]
    Local $iClientLogicalY = $iGameLogicalY + $g_tEngine[$ENGINE_GAME_VIEW_Y]

    Local $fScale = $g_tEngine[$ENGINE_DISPLAY_SCALE]
    Local $iClientPhysicalX = Int($iClientLogicalX * $fScale)
    Local $iClientPhysicalY = Int($iClientLogicalY * $fScale)

    Local $tPoint = DllStructCreate("int X;int Y")
    DllStructSetData($tPoint, "X", $iClientPhysicalX)
    DllStructSetData($tPoint, "Y", $iClientPhysicalY)

    Local $aRet = DllCall("user32.dll", "bool", "ClientToScreen", _
            "hwnd", $g_tEngine[$ENGINE_GUI], _
            "struct*", $tPoint)
    If @error Or Not IsArray($aRet) Or $aRet[0] = 0 Then Return

    Local $iScreenX = DllStructGetData($tPoint, "X")
    Local $iScreenY = DllStructGetData($tPoint, "Y")
    DllCall("user32.dll", "bool", "SetCursorPos", "int", $iScreenX, "int", $iScreenY)

    ; Met a jour la position cache de l'engine pour que les cliques immediats
    ; soient deja a la bonne position.
    $g_tEngine[$ENGINE_MOUSE_X] = $iGameLogicalX
    $g_tEngine[$ENGINE_MOUSE_Y] = $iGameLogicalY
EndFunc

;--- Saisie texte ----------------------------------------------------------

Func EditorCommon_BeginTextEdit($sInitialValue)
    $g_sEditorTextBuffer = String($sInitialValue)
EndFunc

Func EditorCommon_GetTextBuffer()
    Return $g_sEditorTextBuffer
EndFunc

; Boucle principale : retourne IN_PROGRESS / COMMITTED / CANCELLED.
; $bEscEdge : edge ² (annulation) calcule par l'editeur appelant.
Func EditorCommon_HandleTextInput($bEscEdge)
    If $bEscEdge Then
        $g_sEditorTextBuffer = ""
        Return $EDITOR_INPUT_CANCELLED
    EndIf

    Local $bEnter = Input_IsKeyDown(0x0D)
    If $bEnter And Not $g_bEditorKeyEnterDown Then
        $g_bEditorKeyEnterDown = $bEnter
        Return $EDITOR_INPUT_COMMITTED
    EndIf
    $g_bEditorKeyEnterDown = $bEnter

    Local $bBs = Input_IsKeyDown(0x08)
    If $bBs And Not $g_bEditorKeyBackspaceDown Then
        If StringLen($g_sEditorTextBuffer) > 0 Then
            $g_sEditorTextBuffer = StringLeft($g_sEditorTextBuffer, StringLen($g_sEditorTextBuffer) - 1)
        EndIf
    EndIf
    $g_bEditorKeyBackspaceDown = $bBs

    EditorCommon_AppendPressedTextChar()
    Return $EDITOR_INPUT_IN_PROGRESS
EndFunc

Func EditorCommon_AppendPressedTextChar()
    Static $aDown[256]
    If StringLen($g_sEditorTextBuffer) >= $EDITOR_MAX_TEXT_LEN Then Return

    For $iVk = 0x30 To 0x39
        EditorCommon_TryAppendCharForVk($iVk, $aDown)
    Next
    For $iVk = 0x41 To 0x5A
        EditorCommon_TryAppendCharForVk($iVk, $aDown)
    Next
    For $iVk = 0x60 To 0x69
        EditorCommon_TryAppendCharForVk($iVk, $aDown)
    Next
    EditorCommon_TryAppendCharForVk(0x20, $aDown)
    For $iVk = 0xBA To 0xC0
        EditorCommon_TryAppendCharForVk($iVk, $aDown)
    Next
    For $iVk = 0xDB To 0xDE
        EditorCommon_TryAppendCharForVk($iVk, $aDown)
    Next
    ; 0xDF (touche ²) reservee a l'annulation.
    EditorCommon_TryAppendCharForVk(0xE2, $aDown)
EndFunc

Func EditorCommon_TryAppendCharForVk($iVk, ByRef $aDown)
    Local $bDown = Input_IsKeyDown($iVk)
    If $bDown And Not $aDown[$iVk] Then
        If StringLen($g_sEditorTextBuffer) < $EDITOR_MAX_TEXT_LEN Then
            Local $sCh = EditorCommon_GetUnicodeForVk($iVk)
            If $sCh <> "" Then
                $g_sEditorTextBuffer &= $sCh
            EndIf
        EndIf
    EndIf
    $aDown[$iVk] = $bDown
EndFunc

; Convertit un VK en caractere imprimable selon le layout clavier courant.
Func EditorCommon_GetUnicodeForVk($iVk)
    Local $tKeyState = DllStructCreate("byte[256]")
    DllCall("user32.dll", "bool", "GetKeyboardState", "struct*", $tKeyState)
    If @error Then Return ""

    Local $tBuf = DllStructCreate("wchar[4]")
    Local $aRet = DllCall("user32.dll", "int", "ToUnicode", _
            "uint", $iVk, _
            "uint", 0, _
            "struct*", $tKeyState, _
            "struct*", $tBuf, _
            "int", 4, _
            "uint", 0)

    If @error Or Not IsArray($aRet) Or $aRet[0] <= 0 Then Return ""

    Local $sResult = DllStructGetData($tBuf, 1)
    If StringLen($sResult) = 0 Then Return ""
    Local $iAsc = AscW($sResult)
    If $iAsc < 32 Then Return ""
    Return $sResult
EndFunc

;--- Saisie numerique ------------------------------------------------------

Func EditorCommon_BeginNumberEdit($iInitialValue, $bHex = False)
    $g_iEditorNumberSign = 1
    $g_bEditorNumberIsHex = $bHex
    If $bHex Then
        $g_sEditorNumberBuffer = "0x" & Hex(Int($iInitialValue), 8)
    Else
        $g_sEditorNumberBuffer = ""
    EndIf
EndFunc

Func EditorCommon_GetNumberIsHex()
    Return $g_bEditorNumberIsHex
EndFunc

; Valeur entiere finale : applique signe (decimal) ou parse hex.
Func EditorCommon_GetNumberValue()
    If $g_sEditorNumberBuffer = "" Then Return 0
    Return Number($g_sEditorNumberBuffer) * $g_iEditorNumberSign
EndFunc

; Renvoie la chaine a afficher dans l'UI de saisie (avec signe si applicable).
Func EditorCommon_GetNumberDisplay()
    Local $sShown = $g_sEditorNumberBuffer
    If Not $g_bEditorNumberIsHex And $g_iEditorNumberSign < 0 Then $sShown = "-" & $sShown
    Return $sShown
EndFunc

Func EditorCommon_HandleNumberInput($bEscEdge)
    If $bEscEdge Then
        $g_sEditorNumberBuffer = ""
        Return $EDITOR_INPUT_CANCELLED
    EndIf

    Local $bEnter = Input_IsKeyDown(0x0D)
    If $bEnter And Not $g_bEditorKeyEnterDown Then
        $g_bEditorKeyEnterDown = $bEnter
        Return $EDITOR_INPUT_COMMITTED
    EndIf
    $g_bEditorKeyEnterDown = $bEnter

    Local $bBs = Input_IsKeyDown(0x08)
    If $bBs And Not $g_bEditorKeyBackspaceDown Then
        If StringLen($g_sEditorNumberBuffer) > 0 Then
            $g_sEditorNumberBuffer = StringLeft($g_sEditorNumberBuffer, StringLen($g_sEditorNumberBuffer) - 1)
        EndIf
    EndIf
    $g_bEditorKeyBackspaceDown = $bBs

    ; Signe - en saisie decimale uniquement.
    If Not $g_bEditorNumberIsHex Then
        Local $bMin = Input_IsKeyDown(0xBD) Or Input_IsKeyDown(0x6D)
        If $bMin And Not $g_bEditorKeyMinusDown Then
            $g_iEditorNumberSign = -$g_iEditorNumberSign
        EndIf
        $g_bEditorKeyMinusDown = $bMin
    EndIf

    Local $iMaxLen = 8
    If $g_bEditorNumberIsHex Then $iMaxLen = 10  ; "0x" + 8 chiffres hex

    Static $aDownNum[256]
    Local $bShift = (Input_IsKeyDown(0x10) Or Input_IsKeyDown(0xA0) Or Input_IsKeyDown(0xA1))

    ; Chiffres top row 0-9.
    For $iVk = 0x30 To 0x39
        Local $bDown = Input_IsKeyDown($iVk)
        If $bDown And Not $aDownNum[$iVk] Then
            If StringLen($g_sEditorNumberBuffer) < $iMaxLen Then
                $g_sEditorNumberBuffer &= Chr($iVk)
            EndIf
        EndIf
        $aDownNum[$iVk] = $bDown
    Next

    ; Pave numerique 0-9.
    For $iVk = 0x60 To 0x69
        Local $bDown = Input_IsKeyDown($iVk)
        If $bDown And Not $aDownNum[$iVk] Then
            If StringLen($g_sEditorNumberBuffer) < $iMaxLen Then
                $g_sEditorNumberBuffer &= Chr($iVk - 0x30)
            EndIf
        EndIf
        $aDownNum[$iVk] = $bDown
    Next

    ; Hex digits (a-f, x) en mode hex.
    If $g_bEditorNumberIsHex Then
        For $iVk = 0x41 To 0x46
            Local $bDown = Input_IsKeyDown($iVk)
            If $bDown And Not $aDownNum[$iVk] Then
                If StringLen($g_sEditorNumberBuffer) < $iMaxLen Then
                    Local $sCh = Chr($iVk)
                    If Not $bShift Then $sCh = StringLower($sCh)
                    $g_sEditorNumberBuffer &= $sCh
                EndIf
            EndIf
            $aDownNum[$iVk] = $bDown
        Next
        Local $bX = Input_IsKeyDown(0x58)
        If $bX And Not $aDownNum[0x58] Then
            If StringLen($g_sEditorNumberBuffer) < $iMaxLen Then
                If $bShift Then
                    $g_sEditorNumberBuffer &= "X"
                Else
                    $g_sEditorNumberBuffer &= "x"
                EndIf
            EndIf
        EndIf
        $aDownNum[0x58] = $bX
    EndIf

    Return $EDITOR_INPUT_IN_PROGRESS
EndFunc

;--- Edge detection clavier "publique" -------------------------------------

; Permet aux editeurs de detecter Esc (²) sans dupliquer la logique.
; Etat partage : un seul appelant a la fois.
Global $g_bEditorKeyEscDown = False

Func EditorCommon_DetectEscEdge()
    Local $bEsc = Input_IsKeyDown(0xDF)
    Local $bEdge = ($bEsc And Not $g_bEditorKeyEscDown)
    $g_bEditorKeyEscDown = $bEsc
    Return $bEdge
EndFunc

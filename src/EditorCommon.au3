#include-once

; Helpers des panneaux de debug en jeu (selecteur d'attaque, US #1016) :
; couleurs de panneau, primitives de rendu, saisie texte avec layout clavier
; (AZERTY/QWERTY).
;
; Conventions : un seul panneau actif a la fois, donc l'etat de saisie ici est
; un singleton. Le panneau appelle Begin/Handle/GetTextBuffer puis lit le statut.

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

;--- Layout panneaux -------------------------------------------------------

Global Const $EDITOR_LIST_LINE_H    = 13

Global Const $EDITOR_MAX_TEXT_LEN = 64

;--- Statuts saisie --------------------------------------------------------

Global Enum _
        $EDITOR_INPUT_IN_PROGRESS = 0, _
        $EDITOR_INPUT_COMMITTED, _
        $EDITOR_INPUT_CANCELLED

;--- Etat singleton saisie -------------------------------------------------

Global $g_sEditorTextBuffer = ""

; Edge detection partagee.
Global $g_bEditorKeyEnterDown = False
Global $g_bEditorKeyBackspaceDown = False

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

;--- Edge detection clavier "publique" -------------------------------------

; Permet aux panneaux de detecter Esc (²) sans dupliquer la logique.
; Etat partage : un seul appelant a la fois.
Global $g_bEditorKeyEscDown = False

Func EditorCommon_DetectEscEdge()
    Local $bEsc = Input_IsKeyDown(0xDF)
    Local $bEdge = ($bEsc And Not $g_bEditorKeyEscDown)
    $g_bEditorKeyEscDown = $bEsc
    Return $bEdge
EndFunc

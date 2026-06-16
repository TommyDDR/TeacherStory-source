#include-once

; === Menu de personnalisation de la deco (scene Home) =======================
;
; Bouton "Personnaliser la deco" en haut a gauche de la scene Home. Un clic
; ouvre / ferme la liste des elements de deco ; un clic sur un element fait
; defiler sa variante (cf. HomeDeco_Cycle). Les lignes "> Couleur" sont
; affichees mais inertes (les couleurs ne sont pas encore implementees).

; Type de ligne du menu.
Global Const $HOMEDECO_ROW_HEADER = 0
Global Const $HOMEDECO_ROW_CATEGORY = 1
Global Const $HOMEDECO_ROW_COLOR = 2

; Taille de police (petite police bitmap).
Global Const $HOMEDECO_MENU_TEXT_SIZE = 1

; Definition des lignes (de haut en bas). La premiere est l'en-tete cliquable
; qui ouvre / ferme le reste.
Global $g_aHomeDecoMenuRowLabel[15] = [ _
    "Personnaliser la déco", _
    "Mur chambre", "> Couleur", _
    "Sol chambre", "> Couleur", _
    "Sol SdB", "> Couleur", _
    "Mur SdB", "> Couleur", _
    "Baignoire", _
    "Lavabo", _
    "WC", _
    "Table basse", _
    "Canapé", _
    "Lit"]

Global $g_aHomeDecoMenuRowKind[15] = [ _
    $HOMEDECO_ROW_HEADER, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY]

Global $g_aHomeDecoMenuRowCat[15] = [ _
    -1, _
    $HOMEDECO_MUR_CHAMBRE, -1, _
    $HOMEDECO_SOL_CHAMBRE, -1, _
    $HOMEDECO_SOL_SDB, -1, _
    $HOMEDECO_MUR_SDB, -1, _
    $HOMEDECO_BAIGNOIRE, _
    $HOMEDECO_LAVABO, _
    $HOMEDECO_WC, _
    $HOMEDECO_TABLE_BASSE, _
    $HOMEDECO_CANAPE, _
    $HOMEDECO_LIT]

Global $g_bHomeDecoMenuOpen = False
Global $g_iHomeDecoMenuWidth = 0
Global $g_iHomeDecoMenuRowH = 0

; Calcule (une seule fois) la largeur du menu et la hauteur de ligne a partir
; de la mesure des libelles.
Func HomeDecoMenu_EnsureMetrics($hGfx)
    If $g_iHomeDecoMenuRowH > 0 Then
        Return
    EndIf
    Local $iMaxW = 0
    Local $iTextH = 0
    For $i = 0 To UBound($g_aHomeDecoMenuRowLabel) - 1
        Local $aMeasure = Render_MeasureSmallText($hGfx, $g_aHomeDecoMenuRowLabel[$i], $HOMEDECO_MENU_TEXT_SIZE)
        If IsArray($aMeasure) Then
            If $aMeasure[0] > $iMaxW Then
                $iMaxW = $aMeasure[0]
            EndIf
            If $aMeasure[1] > $iTextH Then
                $iTextH = $aMeasure[1]
            EndIf
        EndIf
    Next
    If $iTextH <= 0 Then
        $iTextH = Render_ScaledOffset(7)
    EndIf
    $g_iHomeDecoMenuRowH = $iTextH
    $g_iHomeDecoMenuWidth = $iMaxW + Render_ScaledOffset(8)
EndFunc

Func HomeDecoMenu_GetRowRect($iRow, ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    $iW = $g_iHomeDecoMenuWidth
    $iH = $g_iHomeDecoMenuRowH
    ; Ancre en haut a droite de la game view. On utilise la constante
    ; $GAME_VIEW_WIDTH (et non $ENGINE_LOGICAL_WIDTH) : c'est l'espace stable
    ; dans lequel la scene home est rendue ET dans lequel les coordonnees souris
    ; sont converties (RenderOutGameUi_ScreenToGamePoint). $ENGINE_LOGICAL_WIDTH
    ; est restaure a une autre valeur apres le rendu de la game view, donc il
    ; differe entre le rendu et le clic.
    $iX = $GAME_VIEW_WIDTH - $iW - Render_ScaledOffset(2)
    $iY = Render_ScaledOffset(2) + $iRow * $g_iHomeDecoMenuRowH
EndFunc

Func HomeDecoMenu_IsPointInRow($iMouseX, $iMouseY, $iRow)
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    HomeDecoMenu_GetRowRect($iRow, $iX, $iY, $iW, $iH)
    Return ($iMouseX >= $iX And $iMouseX <= $iX + $iW And $iMouseY >= $iY And $iMouseY <= $iY + $iH)
EndFunc

Func HomeDecoMenu_GetVisibleRowCount()
    If $g_bHomeDecoMenuOpen Then
        Return UBound($g_aHomeDecoMenuRowLabel)
    EndIf
    Return 1
EndFunc

Func HomeDecoMenu_Render($hGfx)
    If Not Scene_IsHome() Then
        Return
    EndIf
    HomeDecoMenu_EnsureMetrics($hGfx)

    Local $iRowCount = HomeDecoMenu_GetVisibleRowCount()
    For $i = 0 To $iRowCount - 1
        HomeDecoMenu_DrawRow($hGfx, $i)
    Next
EndFunc

Func HomeDecoMenu_DrawRow($hGfx, $iRow)
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    HomeDecoMenu_GetRowRect($iRow, $iX, $iY, $iW, $iH)
    Local $iKind = $g_aHomeDecoMenuRowKind[$iRow]

    ; Fond noir translucide.
    Local $hBg = Render_CreateSolidBrush(0xE6101010)
    _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Bande bleue a gauche pour l'en-tete.
    If $iKind = $HOMEDECO_ROW_HEADER Then
        Local $hBand = Render_CreateSolidBrush(0xFF2E6FB0)
        _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, Render_ScaledOffset(3), $iH, $hBand)
        _GDIPlus_BrushDispose($hBand)
    EndIf

    ; Surbrillance au survol pour les lignes cliquables.
    Local $bClickable = ($iKind = $HOMEDECO_ROW_HEADER Or $iKind = $HOMEDECO_ROW_CATEGORY)
    If $bClickable And HomeDecoMenu_IsPointInRow($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y], $iRow) Then
        Local $hHover = Render_CreateSolidBrush(0x33FFFFFF)
        _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iW, $iH, $hHover)
        _GDIPlus_BrushDispose($hHover)
    EndIf

    ; Texte.
    Local $iTextColor = 0xFFFFFFFF
    Local $iTextX = $iX + Render_ScaledOffset(4)
    If $iKind = $HOMEDECO_ROW_COLOR Then
        $iTextColor = 0xFF888888
        $iTextX = $iX + Render_ScaledOffset(8)
    EndIf
    Local $iTextY = $iY + Render_ScaledOffset(1)
    Render_DrawSmallTextOnGraphics($hGfx, $g_aHomeDecoMenuRowLabel[$iRow], $iTextX, $iTextY, $HOMEDECO_MENU_TEXT_SIZE, $iTextColor, $iW, $iH)
EndFunc

; Gere un clic souris. Renvoie True si le clic a ete consomme par le menu.
Func HomeDecoMenu_HandleClick($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf
    If $g_iHomeDecoMenuRowH <= 0 Then
        Return False
    EndIf

    Local $iRowCount = HomeDecoMenu_GetVisibleRowCount()
    For $i = 0 To $iRowCount - 1
        If HomeDecoMenu_IsPointInRow($iMouseX, $iMouseY, $i) Then
            Local $iKind = $g_aHomeDecoMenuRowKind[$i]
            If $iKind = $HOMEDECO_ROW_HEADER Then
                $g_bHomeDecoMenuOpen = Not $g_bHomeDecoMenuOpen
            ElseIf $iKind = $HOMEDECO_ROW_CATEGORY Then
                HomeDeco_Cycle($g_aHomeDecoMenuRowCat[$i])
            EndIf
            ; Les lignes "> Couleur" consomment aussi le clic (inertes).
            Return True
        EndIf
    Next
    Return False
EndFunc

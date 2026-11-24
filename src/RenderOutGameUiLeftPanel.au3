#include-once

; Panneau gauche de l'UI hors-jeu (issue #527) : objectifs, mission suivante,
; liste de classe, bouton "Envoyer un eleve", rich text. Fonctions extraites de
; RenderOutGameUi sans modification ; globals/constantes/primitives et les
; helpers partages (GetGradeColor...) restent dans RenderOutGameUi (inclus avant)
; et sont vus au runtime.

Func RenderOutGameUi_DrawObjectivesPanel($hGraphics)
    Local $iX = $OUT_UI_LEFT_X
    Local $iY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60 + RenderOutGameUi_GetSeasonBreakOffset()

    RenderOutGameUi_DrawTextFit($hGraphics, L10n_Get("OutUi_ObjectivesTitle"), $iX, $iY, 13, $COLOR_BRAND_ORANGE, True, 150, 20)
    $iY += 28
    RenderOutGameUi_DrawMissionBox($hGraphics, $iX, $iY, $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD, $OUT_UI_MISSION_BOX_SLOT_HUB)
    $iY += $OUT_UI_MISSION_BOX_H + $OUT_UI_MISSION_BOX_BOTTOM_GAP
    RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY, 0)
    $iY += $OUT_UI_BONUS_BOX_H + 10
    RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY, 1)
EndFunc

; Bloc « Mission suivante » : hauteur du titre, marge interieure et interligne de
; l'encadre.
Global Const $OUT_UI_NEXT_MISSION_TITLE_H = 28
Global Const $OUT_UI_NEXT_MISSION_PAD = 10
Global Const $OUT_UI_NEXT_MISSION_LINE_H = 18

; Bloc « Mission suivante » affiche en HOME post-mission (aucune mission active),
; a la place des objectifs masques : invite le joueur a relancer un cours.
Func RenderOutGameUi_DrawNextMissionPanel($hGraphics)
    Local $iX = $OUT_UI_LEFT_X
    Local $iY = RenderOutGameUi_GetNextMissionBoxY() + RenderOutGameUi_GetLeftColumnOffsetY()
    Local $iW = $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    Local $iTextX = $iX + $OUT_UI_NEXT_MISSION_PAD
    Local $iTextY = $iY + $OUT_UI_NEXT_MISSION_PAD
    Local $iBoxH = RenderOutGameUi_GetNextMissionBoxHeight()

    RenderOutGameUi_DrawTextFit($hGraphics, L10n_Get("OutUi_NextMissionTitle"), $iX, $iY - $OUT_UI_NEXT_MISSION_TITLE_H, 13, $COLOR_BRAND_ORANGE, True, $iW, 20)
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iBoxH, 0xFFEAF3F5)
    RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iBoxH, $COLOR_BRAND_TEAL_MUTED)
    RenderOutGameUi_DrawWrappedRichText($hGraphics, L10n_Get("OutUi_ChooseClass"), $iTextX, $iTextY, _
            $iW - ($OUT_UI_NEXT_MISSION_PAD * 2), 10, $OUT_UI_TEXT_BLUE_COLOR, $OUT_UI_NEXT_MISSION_LINE_H, True)
EndFunc

; Haut de l'encadre « Mission suivante » (sous son titre), colonne au repos.
Func RenderOutGameUi_GetNextMissionBoxY()
    Return RenderOutGameUi_GetLeftColumnTop() + 60 + RenderOutGameUi_GetSeasonBreakOffset() + $OUT_UI_NEXT_MISSION_TITLE_H
EndFunc

; Hauteur de l'encadre, mesuree une fois par texte (il change avec la langue).
Func RenderOutGameUi_GetNextMissionBoxHeight()
    Local Static $sMeasured = "", $iHeight = 0
    Local $sText = L10n_Get("OutUi_ChooseClass")
    If $sText == $sMeasured Then Return $iHeight
    If $g_tEngine[$ENGINE_LOGICAL_GFX] = 0 Then Return 0
    $iHeight = RenderOutGameUi_DrawWrappedRichText($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, 0, 0, _
            $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD - ($OUT_UI_NEXT_MISSION_PAD * 2), 10, _
            $OUT_UI_TEXT_BLUE_COLOR, $OUT_UI_NEXT_MISSION_LINE_H, False) + ($OUT_UI_NEXT_MISSION_PAD * 2)
    $sMeasured = $sText
    Return $iHeight
EndFunc

; Dessine un texte multi-lignes avec gras inline (portions entre marqueurs **...**)
; et couleur inline (balises « [0xRRGGBB] », meme convention que les popups, cf.
; Render_ParseColorMarkup), en gerant le retour a la ligne au mot pres dans la
; largeur $iMaxW. Retourne la hauteur totale occupee. $bDraw a False ne fait que
; mesurer (pas de rendu). Sans balise couleur, tout le texte prend $iColor.
Func RenderOutGameUi_DrawWrappedRichText($hGraphics, $sText, $iX, $iY, $iMaxW, $iSize, $iColor, $iLineH, $bDraw = True)
    ; Largeur d'une espace (MeasureString rogne les espaces de fin : on la deduit
    ; de la difference entre deux mots colles et separes par une espace).
    Local $iSpaceW = RenderOutGameUi_MeasureTextWidth($hGraphics, "n n", $iSize, False) - _
            RenderOutGameUi_MeasureTextWidth($hGraphics, "nn", $iSize, False)
    If $iSpaceW < 1 Then $iSpaceW = Int($iSize / 2) + 1

    ; Decoupe en segments alternes normal/gras autour des marqueurs "**".
    Local $aSegments = StringSplit($sText, "**", 1)
    Local $iCurX = $iX
    Local $iCurY = $iY
    ; Couleur courante : posee par la derniere balise rencontree, elle traverse les
    ; mots et les segments gras (comme dans le markup des popups).
    Local $iCurColor = $iColor
    For $iSeg = 1 To $aSegments[0]
        Local $bBold = (Mod($iSeg, 2) = 0)
        Local $aWords = StringSplit($aSegments[$iSeg], " ", 2)
        For $iWord = 0 To UBound($aWords) - 1
            Local $sWord = $aWords[$iWord]
            If $sWord = "" Then ContinueLoop
            ; Un mot peut porter des balises couleur (ex. « [0xEF6F32]Invitez ») :
            ; on l'eclate en fragments, la largeur du mot etant la somme des seuls
            ; fragments de texte (les balises ne se dessinent pas).
            Local $aParts = StringRegExp($sWord, "(\[0x[0-9A-Fa-f]{6}\]|[^\[]+|\[)", 3)
            If Not IsArray($aParts) Then ContinueLoop
            Local $iWordW = 0
            For $iPart = 0 To UBound($aParts) - 1
                If StringRegExp($aParts[$iPart], "^\[0x[0-9A-Fa-f]{6}\]$") Then ContinueLoop
                $iWordW += RenderOutGameUi_MeasureTextWidth($hGraphics, $aParts[$iPart], $iSize, $bBold)
            Next
            Local $bNeedSpace = ($iCurX > $iX)
            ; Retour a la ligne si le mot (precede de son espace) deborde.
            If $bNeedSpace And ($iCurX + $iSpaceW + $iWordW > $iX + $iMaxW) Then
                $iCurY += $iLineH
                $iCurX = $iX
                $bNeedSpace = False
            EndIf
            If $bNeedSpace Then $iCurX += $iSpaceW
            For $iPart = 0 To UBound($aParts) - 1
                Local $sPart = $aParts[$iPart]
                If StringRegExp($sPart, "^\[0x[0-9A-Fa-f]{6}\]$") Then
                    $iCurColor = Int("0xFF" & StringMid($sPart, 4, 6))
                    ContinueLoop
                EndIf
                Local $iPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sPart, $iSize, $bBold)
                If $bDraw Then RenderOutGameUi_DrawText($hGraphics, $sPart, $iCurX, $iCurY, $iSize, $iCurColor, $bBold, $iPartW + 8, $iLineH)
                $iCurX += $iPartW
            Next
        Next
    Next
    Return ($iCurY - $iY) + $iLineH
EndFunc

Func RenderOutGameUi_GetClassListY()
    Return $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60 + $OUT_UI_MISSION_BOX_H + $OUT_UI_MISSION_BOX_BOTTOM_GAP + _
            $OUT_UI_BONUS_BOX_H + 10 + $OUT_UI_BONUS_BOX_H + 45 + RenderOutGameUi_GetSeasonBreakOffset()
EndFunc

Func RenderOutGameUi_GetDisplayedStudentRows()
    ; Affiche toute la classe (jusqu'a 8 eleves) : pas de plafond. La feuille
    ; s'allonge si besoin via RenderOutGameUi_GetPaperHeight (cf. issue #407).
    Local $iRows = UBound($g_aStudents)
    If $iRows < 0 Then
        $iRows = 0
    EndIf
    Return $iRows
EndFunc

; Haut du bouton « Envoyer un eleve », colonne au repos.
Func RenderOutGameUi_GetSendStudentY()
    Return RenderOutGameUi_GetClassListY() + 26 + 20 + (RenderOutGameUi_GetDisplayedStudentRows() * 21) + 4
EndFunc

; --- Colonne qui accompagne le defilement du hub (issue #1457) ------------------
; La colonne est mise en page au repos, en haut de la feuille. Quand le defilement
; amene son haut a $OUT_UI_LEFT_COLUMN_SCROLL_MARGIN px du haut de la fenetre, elle y
; reste, jusqu'a ce que son bas atteigne celui de la feuille.
; Ses calques sont poses decales, sans etre redessines. Ses zones de survol restent
; au repos : souris, ancres d'infobulles et cibles de la manette passent par
; RenderOutGameUi_GetLeftColumnOffsetY. Le bouton « Grandes vacances » et le bloc
; « Mission suivante », hors calque, sont poses a leur place reelle.

; Marge gardee entre le haut de la fenetre et celui de la colonne qui descend (0 :
; elle descend au moment ou elle sortirait de la fenetre).
Global Const $OUT_UI_LEFT_COLUMN_SCROLL_MARGIN = 14

; Haut de la colonne au repos (bloc de statut).
Func RenderOutGameUi_GetLeftColumnTop()
    Return $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
EndFunc

; Bas de la colonne au repos : bouton « Envoyer un eleve », ou encadre « Mission
; suivante » sans mission active.
Func RenderOutGameUi_GetLeftColumnBottom()
    If Mission_HasActive() Then Return RenderOutGameUi_GetSendStudentY() + $OUT_UI_SEND_STUDENT_H
    Return RenderOutGameUi_GetNextMissionBoxY() + RenderOutGameUi_GetNextMissionBoxHeight()
EndFunc

; Plus grand decalage de la colonne.
Func RenderOutGameUi_GetLeftColumnMaxOffsetY()
    If RenderOutGameUi_GetPageKind() <> $OUT_UI_PAGE_HUB Then Return 0
    Return WindowLayoutRules_ColumnMaxOffset(RenderOutGameUi_GetLeftColumnBottom(), _
            $OUT_UI_PAPER_Y + RenderOutGameUi_GetPaperHeight() - $OUT_UI_PAPER_BOTTOM_PAD)
EndFunc

; Decalage vertical de la colonne, nul hors du hub.
Func RenderOutGameUi_GetLeftColumnOffsetY()
    Local $iStart = RenderOutGameUi_GetLeftColumnTop() - $OUT_UI_LEFT_COLUMN_SCROLL_MARGIN
    If ViewScroll_GetY() <= $iStart Then Return 0
    Return WindowLayoutRules_ColumnOffset(ViewScroll_GetY(), $iStart, RenderOutGameUi_GetLeftColumnMaxOffsetY())
EndFunc

; Vrai si le rectangle (repere du buffer) est dans la colonne.
Func RenderOutGameUi_IsInLeftColumn($iX, $iY, $iW)
    Return ($iX >= $OUT_UI_LEFT_X And $iX + $iW <= $OUT_UI_FRAME_X And $iY >= RenderOutGameUi_GetLeftColumnTop())
EndFunc

Func RenderOutGameUi_UpdateSendStudentRect()
    $g_iOutUiSendStudentX = $OUT_UI_LEFT_X
    $g_iOutUiSendStudentY = RenderOutGameUi_GetSendStudentY()
    ; Bouton « fin » (issue #599) : largeur ajustee au libelle + marge interieure.
    $g_iOutUiSendStudentW = RenderOutGameUi_MeasureButtonWidth($g_tEngine[$ENGINE_LOGICAL_GFX], L10n_Get("OutUi_SendStudent"), 8, False)
    $g_iOutUiSendStudentH = $OUT_UI_SEND_STUDENT_H
EndFunc

Func RenderOutGameUi_DrawClassList($hGraphics)
    RenderOutGameUi_DrawClassInfo($hGraphics, $OUT_UI_LEFT_X, RenderOutGameUi_GetClassListY(), False)
EndFunc

Func RenderOutGameUi_DrawSendStudentButton($hGraphics)
    RenderOutGameUi_UpdateSendStudentRect()
    RenderOutGameUi_DrawButtonRect($hGraphics, L10n_Get("OutUi_SendStudent"), $g_iOutUiSendStudentX, $g_iOutUiSendStudentY, _
            $g_iOutUiSendStudentW, $g_iOutUiSendStudentH, 8, False, $g_iOutUiHoveredSendStudent)
EndFunc

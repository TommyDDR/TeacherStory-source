#include-once

; Selecteur d'attaque d'eleve du mode debug (US #1016).
;
; En classe, mode debug F1 (Skills_DebugToggleRandomHand), un slot de competence
; supplementaire porte l'icone debug.png. Le clic dessus ouvre ce selecteur : la
; liste des attaques de la table `student_attacks`, filtrable au clavier et
; parcourable aux fleches -- haut / bas a la ligne, gauche / droite d'une page --
; la ligne selectionnee, celle qu'Entree valide, partant toujours de la premiere.
; Une fois une attaque choisie, le slot reste selectionne et le jeu passe en mode
; selection d'eleve ; l'eleve clique LANCE l'attaque (StudentAttacks_ApplyAttack),
; mise en scene et effets compris.
;
; Aucun filtre d'eligibilite (charge ultima, caractere, condition d'etat) : c'est
; un outil de dev, on veut pouvoir tout declencher. Les attaques qui ont une mise
; en scene dediee (StudentAttackAnim_RegisterAll) sont affichees en bleu, celles
; qui retombent sur la partition generique en blanc.
;
; La liste est celle de $g_aStudentAttacks, c'est-a-dire les attaques CIBLEES :
; Data_LoadStudentAttacks ecarte les 10 lignes de `student_attacks` dont la
; colonne `target` est vide (78 sur 88). Elles ne sont lancables par personne, ni
; par le tour des eleves ni ici, et aucune ne porte de mise en scene dediee. La
; cible de l'attaque lancee ici est tiree sans condition (StudentAttacks_ApplyAttack).
;
; Modalite : le selecteur est modal COTE CLAVIER AUSSI. Input_Handle lui donne la
; main avant Input_HandleDevKeyboard, si bien qu'aucun raccourci de scene (a-z, F*,
; pave numerique) ne repond tant qu'il est ouvert -- les lettres vont au filtre.
; Le clic est garde dans la chaine modale de Input_HandleMouse, comme BuyPopup.
;
; Textes non traduits, comme le badge DEBUG RANDOM_HAND et la grille F8.

;--- Etat ------------------------------------------------------------------

Global $g_bDebugAttackPickerOpen = False
Global $g_iDebugAttackPickerScrollTop = 0
Global $g_iDebugAttackPickerHoverRow = -1
; Ligne SELECTIONNEE au clavier (fleches haut / bas), c'est elle qu'Entree
; valide. Toujours une ligne reelle des que la liste n'est pas vide : 0 par
; defaut, et remise a 0 a chaque changement de filtre.
Global $g_iDebugAttackPickerSelectedRow = 0
; Repetition des fleches (la saisie du filtre ne touche pas ces touches) :
; premier appui joue tout de suite, puis maintien = repetition automatique.
; 0 = aucune fleche tenue, sinon le code de touche virtuel en cours.
Global $g_iDebugAttackPickerRepeatKey = 0
Global $g_fDebugAttackPickerRepeatMs = 0
Global $g_bDebugAttackPickerRepeating = False
; Attaque choisie en attente de son lanceur : index de LIGNE dans
; $g_aStudentAttacks (pas un id d'attaque). -1 = aucune.
Global $g_iDebugAttackPickerPendingAttack = -1

;--- Layout ----------------------------------------------------------------

Global Const $DBG_ATK_PANEL_W = 200
Global Const $DBG_ATK_PANEL_MARGIN = 8
Global Const $DBG_ATK_HEADER_H = 26     ; titre + ligne de filtre
Global Const $DBG_ATK_FOOTER_H = 24     ; rappel des commandes, sur deux lignes
Global Const $DBG_ATK_SCROLL_STEP = 3   ; lignes par cran de molette

; Repetition d'une fleche maintenue : delai avant la premiere repetition, puis
; intervalle entre deux.
Global Const $DBG_ATK_REPEAT_DELAY_MS = 500
Global Const $DBG_ATK_REPEAT_INTERVAL_MS = 50

; Colonnes d'une ligne de la liste construite par DebugAttackPicker_BuildRows.
Global Enum $DBG_ATK_ROW_INDEX = 0, $DBG_ATK_ROW_NAME, $DBG_ATK_ROW_HAS_ANIM, $DBG_ATK_ROW_COLS

;--- Ouverture / fermeture -------------------------------------------------

Func DebugAttackPicker_IsOpen()
    Return $g_bDebugAttackPickerOpen
EndFunc

Func DebugAttackPicker_Open()
    $g_bDebugAttackPickerOpen = True
    $g_iDebugAttackPickerScrollTop = 0
    $g_iDebugAttackPickerHoverRow = -1
    $g_iDebugAttackPickerSelectedRow = 0
    $g_iDebugAttackPickerPendingAttack = -1
    DebugAttackPicker_ResetArrowRepeat()
    EditorCommon_BeginTextEdit("")
    Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
    Return True
EndFunc

Func DebugAttackPicker_Close()
    $g_bDebugAttackPickerOpen = False
    $g_iDebugAttackPickerHoverRow = -1
    DebugAttackPicker_ResetArrowRepeat()
    EditorCommon_BeginTextEdit("")
EndFunc

;--- Attaque en attente ----------------------------------------------------

; Le mode debug est reteste ici : sortir du mode (F1) ou de la classe doit rendre
; le clic sur un eleve a son comportement normal, meme si une attaque tramait.
Func DebugAttackPicker_IsAwaitingStudent()
    Return ($g_iDebugAttackPickerPendingAttack >= 0 And Skills_IsDebugRandomHandEnabled())
EndFunc

Func DebugAttackPicker_GetPendingAttackIndex()
    Return $g_iDebugAttackPickerPendingAttack
EndFunc

Func DebugAttackPicker_ClearPendingAttack()
    $g_iDebugAttackPickerPendingAttack = -1
EndFunc

; Nom de l'attaque en attente, "" si aucune. Sert au titre qui suit le curseur
; pendant le ciblage (Render_DrawTargetingSkillTitleToGraphics).
Func DebugAttackPicker_GetPendingAttackName()
    Local $iIndex = $g_iDebugAttackPickerPendingAttack
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentAttacks) Then
        Return ""
    EndIf
    Return String($g_aStudentAttacks[$iIndex][$STUDENT_ATTACK_DEF_NAME])
EndFunc

; L'eleve clique lance l'attaque en attente. Meme point d'entree que le tour des
; eleves : la popup du nom, la mise en scene et les effets suivent le chemin
; normal (StudentAttacks_ApplyAttack -> StudentAttackAnim_Start -> $SKS_RESOLVE).
Func DebugAttackPicker_LaunchOnStudent($iStudent)
    Local $iIndex = $g_iDebugAttackPickerPendingAttack
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentAttacks) Then
        Return False
    EndIf
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    DebugAttackPicker_ClearPendingAttack()
    Hud_ClearSelection()
    Sound_PlaySfx("assets/sounds/sfx/21__SFX_actionSend.wav")
    StudentAttacks_ApplyAttack($iStudent, $iIndex)
    Return True
EndFunc

;--- Construction de la liste ---------------------------------------------

; Replie une chaine pour la comparaison : minuscules et accents retires. Le
; filtre tape au clavier n'a donc pas a porter les accents des noms d'attaques
; (« debilite » matche « débilité »).
Func DebugAttackPicker_Fold($sText)
    Local $sOut = StringLower(String($sText))
    Local $aFrom[6] = ["àâä", "éèêë", "îï", "ôö", "ùûü", "ç"]
    Local $aTo[6] = ["a", "e", "i", "o", "u", "c"]
    For $i = 0 To UBound($aFrom) - 1
        Local $sChars = $aFrom[$i]
        For $j = 1 To StringLen($sChars)
            $sOut = StringReplace($sOut, StringMid($sChars, $j, 1), $aTo[$i])
        Next
    Next
    Return $sOut
EndFunc

; Lignes a afficher : toutes les attaques dont le nom contient le filtre, triees
; par nom. Fonction pure (hors lecture de $g_aStudentAttacks et du registre
; d'animations) : c'est elle que la suite de tests couvre.
Func DebugAttackPicker_BuildRows($sFilter, ByRef $aRows)
    ReDim $aRows[0][$DBG_ATK_ROW_COLS]
    Local $sNeedle = DebugAttackPicker_Fold($sFilter)
    Local $iWrite = 0

    For $i = 0 To UBound($g_aStudentAttacks) - 1
        Local $sName = String($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_NAME])
        If $sNeedle <> "" And Not StringInStr(DebugAttackPicker_Fold($sName), $sNeedle) Then
            ContinueLoop
        EndIf

        Local $iAttackId = Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_ID])
        ReDim $aRows[$iWrite + 1][$DBG_ATK_ROW_COLS]
        $aRows[$iWrite][$DBG_ATK_ROW_INDEX] = $i
        $aRows[$iWrite][$DBG_ATK_ROW_NAME] = $sName
        $aRows[$iWrite][$DBG_ATK_ROW_HAS_ANIM] = (StudentAttackAnim_FindBuilder($iAttackId) <> "")
        $iWrite += 1
    Next

    DebugAttackPicker_SortRowsByName($aRows)
EndFunc

; Tri par insertion sur le nom replie : 83 lignes au plus, et le projet n'inclut
; pas Array.au3.
Func DebugAttackPicker_SortRowsByName(ByRef $aRows)
    Local $iCount = UBound($aRows)
    For $i = 1 To $iCount - 1
        Local $iIndex = $aRows[$i][$DBG_ATK_ROW_INDEX]
        Local $sName = $aRows[$i][$DBG_ATK_ROW_NAME]
        Local $bHasAnim = $aRows[$i][$DBG_ATK_ROW_HAS_ANIM]
        Local $sKey = DebugAttackPicker_Fold($sName)

        Local $j = $i - 1
        While $j >= 0 And DebugAttackPicker_Fold($aRows[$j][$DBG_ATK_ROW_NAME]) > $sKey
            $aRows[$j + 1][$DBG_ATK_ROW_INDEX] = $aRows[$j][$DBG_ATK_ROW_INDEX]
            $aRows[$j + 1][$DBG_ATK_ROW_NAME] = $aRows[$j][$DBG_ATK_ROW_NAME]
            $aRows[$j + 1][$DBG_ATK_ROW_HAS_ANIM] = $aRows[$j][$DBG_ATK_ROW_HAS_ANIM]
            $j -= 1
        WEnd

        $aRows[$j + 1][$DBG_ATK_ROW_INDEX] = $iIndex
        $aRows[$j + 1][$DBG_ATK_ROW_NAME] = $sName
        $aRows[$j + 1][$DBG_ATK_ROW_HAS_ANIM] = $bHasAnim
    Next
EndFunc

; Liste courante, memoisee sur (filtre, taille du pool) : le tri replie chaque
; nom a CHAQUE comparaison, bien trop cher a refaire aux trois ou quatre appels
; par frame (rendu, survol, molette). Rien d'autre ne peut la changer tant que le
; selecteur est ouvert.
Global $g_sDebugAttackPickerRowsKey = ""
Global $g_aDebugAttackPickerRowsCache[0][$DBG_ATK_ROW_COLS]

Func DebugAttackPicker_GetRows(ByRef $aRows)
    Local $sFilter = EditorCommon_GetTextBuffer()
    Local $sKey = $sFilter & "|" & UBound($g_aStudentAttacks)
    If $sKey <> $g_sDebugAttackPickerRowsKey Then
        DebugAttackPicker_BuildRows($sFilter, $g_aDebugAttackPickerRowsCache)
        $g_sDebugAttackPickerRowsKey = $sKey
    EndIf
    $aRows = $g_aDebugAttackPickerRowsCache
    Return UBound($aRows)
EndFunc

;--- Geometrie -------------------------------------------------------------

; Geometrie du panneau, partagee par le rendu et les hit-tests (patron BuyPopup).
; Renvoie False si le selecteur est ferme ou si la fenetre est trop basse pour
; afficher ne serait-ce qu'une ligne.
;
; Les dimensions viennent de $ENGINE_GAME_VIEW_WIDTH/HEIGHT et NON de
; $ENGINE_LOGICAL_WIDTH/HEIGHT : ces dernieres ne valent la vue de jeu que
; PENDANT son rendu (RenderOutGameUi_DrawGameView les echange puis les
; restaure). Appelee depuis l'input, la version logique rendait la hauteur de
; l'UI plein ecran, donc une page de ~51 lignes au lieu de 24 -- un cran de
; pagination sautait deux fois trop loin.
Func DebugAttackPicker_ComputeLayout(ByRef $iPanelX, ByRef $iPanelY, ByRef $iPanelW, ByRef $iPanelH, _
        ByRef $iListY, ByRef $iVisibleRows)
    If Not DebugAttackPicker_IsOpen() Then
        Return False
    EndIf

    $iPanelW = $DBG_ATK_PANEL_W
    $iPanelX = Int(($g_tEngine[$ENGINE_GAME_VIEW_WIDTH] - $iPanelW) / 2)
    $iPanelY = $DBG_ATK_PANEL_MARGIN
    $iPanelH = $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT] - ($DBG_ATK_PANEL_MARGIN * 2)
    $iListY = $iPanelY + $DBG_ATK_HEADER_H

    Local $iListH = ($iPanelY + $iPanelH - $DBG_ATK_FOOTER_H) - $iListY
    $iVisibleRows = Int($iListH / $EDITOR_LIST_LINE_H)
    Return ($iVisibleRows >= 1)
EndFunc

; Borne le defilement pour que la derniere page reste pleine.
Func DebugAttackPicker_ClampScroll($iRowCount, $iVisibleRows)
    Local $iMax = $iRowCount - $iVisibleRows
    If $iMax < 0 Then
        $iMax = 0
    EndIf
    If $g_iDebugAttackPickerScrollTop > $iMax Then
        $g_iDebugAttackPickerScrollTop = $iMax
    EndIf
    If $g_iDebugAttackPickerScrollTop < 0 Then
        $g_iDebugAttackPickerScrollTop = 0
    EndIf
    Return $g_iDebugAttackPickerScrollTop
EndFunc

; Nombre de lignes de la liste courante et hauteur de la fenetre visible, les
; deux mesures dont vivent le defilement et la selection. Renvoie False si le
; panneau ne peut pas s'afficher.
Func DebugAttackPicker_GetListMetrics(ByRef $iRowCount, ByRef $iVisibleRows)
    $iRowCount = 0
    $iVisibleRows = 0

    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0, $iListY = 0
    If Not DebugAttackPicker_ComputeLayout($iPanelX, $iPanelY, $iPanelW, $iPanelH, $iListY, $iVisibleRows) Then
        Return False
    EndIf

    Local $aRows[0][$DBG_ATK_ROW_COLS]
    $iRowCount = DebugAttackPicker_GetRows($aRows)
    Return True
EndFunc

; Borne la ligne selectionnee sur la liste courante et fait suivre le
; defilement, pour qu'elle reste toujours visible (meme auto-scroll que la liste
; de nodes de NodeEditor). Renvoie la ligne selectionnee.
Func DebugAttackPicker_ClampSelection($iRowCount, $iVisibleRows)
    If $iRowCount <= 0 Then
        $g_iDebugAttackPickerSelectedRow = 0
        $g_iDebugAttackPickerScrollTop = 0
        Return 0
    EndIf

    If $g_iDebugAttackPickerSelectedRow < 0 Then
        $g_iDebugAttackPickerSelectedRow = 0
    ElseIf $g_iDebugAttackPickerSelectedRow > $iRowCount - 1 Then
        $g_iDebugAttackPickerSelectedRow = $iRowCount - 1
    EndIf

    If $iVisibleRows >= 1 Then
        If $g_iDebugAttackPickerSelectedRow < $g_iDebugAttackPickerScrollTop Then
            $g_iDebugAttackPickerScrollTop = $g_iDebugAttackPickerSelectedRow
        ElseIf $g_iDebugAttackPickerSelectedRow >= $g_iDebugAttackPickerScrollTop + $iVisibleRows Then
            $g_iDebugAttackPickerScrollTop = $g_iDebugAttackPickerSelectedRow - $iVisibleRows + 1
        EndIf
    EndIf

    DebugAttackPicker_ClampScroll($iRowCount, $iVisibleRows)
    Return $g_iDebugAttackPickerSelectedRow
EndFunc

; Ligne de la liste (index dans $aRows) sous le curseur, ou -1.
Func DebugAttackPicker_GetRowAt($iMouseX, $iMouseY, ByRef $aRows)
    ReDim $aRows[0][$DBG_ATK_ROW_COLS]
    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0, $iListY = 0, $iVisibleRows = 0
    If Not DebugAttackPicker_ComputeLayout($iPanelX, $iPanelY, $iPanelW, $iPanelH, $iListY, $iVisibleRows) Then
        Return -1
    EndIf

    DebugAttackPicker_GetRows($aRows)
    DebugAttackPicker_ClampSelection(UBound($aRows), $iVisibleRows)

    If $iMouseX < $iPanelX Or $iMouseX > $iPanelX + $iPanelW Then
        Return -1
    EndIf
    If $iMouseY < $iListY Then
        Return -1
    EndIf

    Local $iOffset = Int(($iMouseY - $iListY) / $EDITOR_LIST_LINE_H)
    If $iOffset < 0 Or $iOffset >= $iVisibleRows Then
        Return -1
    EndIf

    Local $iRow = $g_iDebugAttackPickerScrollTop + $iOffset
    If $iRow < 0 Or $iRow >= UBound($aRows) Then
        Return -1
    EndIf
    Return $iRow
EndFunc

;--- Entrees ---------------------------------------------------------------

; Verrou clavier : renvoie True tant que le selecteur est ouvert, ce qui coupe
; Input_HandleDevKeyboard en amont. La saisie du filtre est deleguee a EditorCommon
; (edge par touche, layout clavier, retour arriere), qui ne touche NI aux fleches
; NI a Entree : les fleches haut / bas deplacent la ligne selectionnee, Entree la
; valide, « ² » annule.
Func DebugAttackPicker_HandleKeyboard()
    If Not DebugAttackPicker_IsOpen() Then
        Return False
    EndIf

    Local $sFilterBefore = EditorCommon_GetTextBuffer()
    Local $iStatus = EditorCommon_HandleTextInput(EditorCommon_DetectEscEdge())
    If $iStatus = $EDITOR_INPUT_CANCELLED Then
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
        DebugAttackPicker_Close()
        Hud_ClearSelection()
        Return True
    EndIf

    If $iStatus = $EDITOR_INPUT_COMMITTED Then
        Local $aRows[0][$DBG_ATK_ROW_COLS]
        DebugAttackPicker_GetRows($aRows)
        If UBound($aRows) > 0 Then
            DebugAttackPicker_SelectRow($aRows, $g_iDebugAttackPickerSelectedRow)
        EndIf
        Return True
    EndIf

    ; Le filtre a change : la liste n'est plus la meme, on repart de sa premiere
    ; ligne (haut de liste et selection).
    If EditorCommon_GetTextBuffer() <> $sFilterBefore Then
        $g_iDebugAttackPickerScrollTop = 0
        $g_iDebugAttackPickerSelectedRow = 0
    EndIf

    DebugAttackPicker_HandleArrowKeys()
    Return True
EndFunc

; Fleches : haut / bas deplacent la selection d'une LIGNE, en bouclant aux
; extremites (comme la pagination debug de la main aleatoire) ; gauche / droite
; font defiler la liste d'une PAGE sans boucler, la selection gardant sa place a
; l'ecran.
; Une fleche maintenue se repete : le premier appui joue tout de suite, puis la
; touche rejoue toutes les $DBG_ATK_REPEAT_INTERVAL_MS apres un premier delai de
; $DBG_ATK_REPEAT_DELAY_MS.
Func DebugAttackPicker_HandleArrowKeys()
    Local $iKey = 0
    If Input_IsKeyDown(0x28) Then
        $iKey = 0x28
    ElseIf Input_IsKeyDown(0x26) Then
        $iKey = 0x26
    ElseIf Input_IsKeyDown(0x27) Then
        $iKey = 0x27
    ElseIf Input_IsKeyDown(0x25) Then
        $iKey = 0x25
    EndIf

    If $iKey = 0 Then
        DebugAttackPicker_ResetArrowRepeat()
        Return
    EndIf

    ; Nouvelle touche (ou changement de touche) : action immediate, l'attente du
    ; delai initial commence maintenant.
    If $iKey <> $g_iDebugAttackPickerRepeatKey Then
        $g_iDebugAttackPickerRepeatKey = $iKey
        $g_fDebugAttackPickerRepeatMs = 0
        $g_bDebugAttackPickerRepeating = False
        DebugAttackPicker_ApplyArrowKey($iKey)
        Return
    EndIf

    Local $iRepeats = DebugAttackPicker_ResolveRepeatCount($g_fDebugAttackPickerRepeatMs, _
            $g_bDebugAttackPickerRepeating, $g_tEngine[$ENGINE_DELTA_MS])
    For $i = 1 To $iRepeats
        DebugAttackPicker_ApplyArrowKey($iKey)
    Next
EndFunc

Func DebugAttackPicker_ResetArrowRepeat()
    $g_iDebugAttackPickerRepeatKey = 0
    $g_fDebugAttackPickerRepeatMs = 0
    $g_bDebugAttackPickerRepeating = False
EndFunc

; Nombre de repetitions dues sur cette frame, l'horloge de maintien et l'etat
; « deja en repetition » etant avances par reference. Fonction pure (aucune
; lecture d'etat global), donc testee : une frame longue peut devoir en rendre
; plusieurs, et le tout premier declenchement attend le delai initial.
Func DebugAttackPicker_ResolveRepeatCount(ByRef $fAccumMs, ByRef $bRepeating, $fDeltaMs)
    $fAccumMs += $fDeltaMs
    Local $iCount = 0

    While True
        Local $fThreshold = $bRepeating ? $DBG_ATK_REPEAT_INTERVAL_MS : $DBG_ATK_REPEAT_DELAY_MS
        If $fThreshold <= 0 Or $fAccumMs < $fThreshold Then
            ExitLoop
        EndIf
        $fAccumMs -= $fThreshold
        $bRepeating = True
        $iCount += 1
    WEnd

    Return $iCount
EndFunc

Func DebugAttackPicker_ApplyArrowKey($iKey)
    Switch $iKey
        Case 0x28
            DebugAttackPicker_MoveSelection(1)
        Case 0x26
            DebugAttackPicker_MoveSelection(-1)
        Case 0x27
            DebugAttackPicker_MoveSelectionByPage(1)
        Case 0x25
            DebugAttackPicker_MoveSelectionByPage(-1)
    EndSwitch
EndFunc

; Ligne d'arrivee d'un pas de ligne, avec bouclage. Fonction pure : c'est elle
; que la suite de tests couvre, le deplacement n'etant que layout et etat.
Func DebugAttackPicker_ResolveLineMove($iSelected, $iDelta, $iRowCount)
    If $iRowCount <= 0 Then
        Return 0
    EndIf
    Local $iNext = Int($iSelected) + Int($iDelta)
    Return Mod(Mod($iNext, $iRowCount) + $iRowCount, $iRowCount)
EndFunc

Func DebugAttackPicker_MoveSelection($iDelta)
    Local $iRowCount = 0, $iVisibleRows = 0
    If Not DebugAttackPicker_GetListMetrics($iRowCount, $iVisibleRows) Then
        Return
    EndIf
    If $iRowCount <= 0 Then
        Return
    EndIf

    $g_iDebugAttackPickerSelectedRow = DebugAttackPicker_ResolveLineMove($g_iDebugAttackPickerSelectedRow, _
            $iDelta, $iRowCount)
    DebugAttackPicker_ClampSelection($iRowCount, $iVisibleRows)
EndFunc

; Saut de page : la selection avance d'une page DANS LA LISTE et la fenetre
; avance du meme pas, si bien que la ligne selectionnee garde sa place a l'ecran.
; Les deux sont bornees separement : sur la derniere page, la fenetre ne peut
; plus suivre (elle s'arrete en montrant la fin de la liste) et c'est alors la
; place a l'ecran de la selection qui se decale. Fonction pure, testee.
Func DebugAttackPicker_ResolvePageMove($iSelected, $iScrollTop, $iDirection, $iRowCount, $iVisibleRows, _
        ByRef $iOutScroll, ByRef $iOutSelected)
    $iOutScroll = 0
    $iOutSelected = 0
    If $iRowCount <= 0 Or $iVisibleRows < 1 Then
        Return
    EndIf

    Local $iStep = Int($iDirection) * $iVisibleRows
    Local $iMaxScroll = $iRowCount - $iVisibleRows
    If $iMaxScroll < 0 Then
        $iMaxScroll = 0
    EndIf

    $iOutSelected = Int($iSelected) + $iStep
    If $iOutSelected < 0 Then
        $iOutSelected = 0
    ElseIf $iOutSelected > $iRowCount - 1 Then
        $iOutSelected = $iRowCount - 1
    EndIf

    $iOutScroll = Int($iScrollTop) + $iStep
    If $iOutScroll < 0 Then
        $iOutScroll = 0
    ElseIf $iOutScroll > $iMaxScroll Then
        $iOutScroll = $iMaxScroll
    EndIf

    ; Filet : la selection doit rester dans la fenetre.
    If $iOutSelected < $iOutScroll Then
        $iOutScroll = $iOutSelected
    ElseIf $iOutSelected > $iOutScroll + $iVisibleRows - 1 Then
        $iOutScroll = $iOutSelected - $iVisibleRows + 1
    EndIf

    If $iOutScroll > $iMaxScroll Then
        $iOutScroll = $iMaxScroll
    EndIf
    If $iOutScroll < 0 Then
        $iOutScroll = 0
    EndIf
EndFunc

Func DebugAttackPicker_MoveSelectionByPage($iDirection)
    Local $iRowCount = 0, $iVisibleRows = 0
    If Not DebugAttackPicker_GetListMetrics($iRowCount, $iVisibleRows) Then
        Return
    EndIf
    If $iRowCount <= 0 Then
        Return
    EndIf

    Local $iScroll = 0, $iSelected = 0
    DebugAttackPicker_ResolvePageMove($g_iDebugAttackPickerSelectedRow, $g_iDebugAttackPickerScrollTop, _
            $iDirection, $iRowCount, $iVisibleRows, $iScroll, $iSelected)
    $g_iDebugAttackPickerScrollTop = $iScroll
    $g_iDebugAttackPickerSelectedRow = $iSelected
EndFunc

Func DebugAttackPicker_UpdateHover($iMouseX, $iMouseY)
    If Not DebugAttackPicker_IsOpen() Then
        Return
    EndIf
    Local $aRows[0][$DBG_ATK_ROW_COLS]
    $g_iDebugAttackPickerHoverRow = DebugAttackPicker_GetRowAt($iMouseX, $iMouseY, $aRows)
EndFunc

; Clic modal : consomme toujours le clic. Hors panneau, il ferme le selecteur.
Func DebugAttackPicker_HandleClick($iMouseX, $iMouseY)
    If Not DebugAttackPicker_IsOpen() Then
        Return False
    EndIf

    Local $aRows[0][$DBG_ATK_ROW_COLS]
    Local $iRow = DebugAttackPicker_GetRowAt($iMouseX, $iMouseY, $aRows)
    If $iRow < 0 Then
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
        DebugAttackPicker_Close()
        Hud_ClearSelection()
        Return True
    EndIf

    ; La ligne cliquee devient aussi la ligne selectionnee : le selecteur se
    ; ferme juste apres, mais la coherence tient si un jour il reste ouvert.
    $g_iDebugAttackPickerSelectedRow = $iRow
    DebugAttackPicker_SelectRow($aRows, $iRow)
    Return True
EndFunc

; Attaque retenue : le selecteur se ferme et le slot debug reste selectionne,
; en attente de l'eleve qui la lancera (mode selection d'eleve).
Func DebugAttackPicker_SelectRow(ByRef $aRows, $iRow)
    If $iRow < 0 Or $iRow >= UBound($aRows) Then
        Return False
    EndIf

    $g_iDebugAttackPickerPendingAttack = Int($aRows[$iRow][$DBG_ATK_ROW_INDEX])
    DebugAttackPicker_Close()

    ; Le slot debug prend la selection du HUD : c'est ce qui allume son glow et,
    ; via Skills_IsSelectedHudSkillAwaitingStudentTarget, met la scene en mode
    ; selection d'eleve.
    $g_iHudSelectedType = $HUD_SLOT_SKILL
    $g_iHudSelectedIndex = Skills_GetSchoolVisibleSkillCount() - 1
    $g_tScene[$SCENE_SELECTION_MODE] = 0

    Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
    Return True
EndFunc

Func DebugAttackPicker_HandleScroll($iWheelDelta)
    If Not DebugAttackPicker_IsOpen() Then
        Return False
    EndIf

    Local $iRowCount = 0, $iVisibleRows = 0
    If Not DebugAttackPicker_GetListMetrics($iRowCount, $iVisibleRows) Then
        Return True
    EndIf

    If $iWheelDelta > 0 Then
        $g_iDebugAttackPickerScrollTop -= $DBG_ATK_SCROLL_STEP
    ElseIf $iWheelDelta < 0 Then
        $g_iDebugAttackPickerScrollTop += $DBG_ATK_SCROLL_STEP
    EndIf
    DebugAttackPicker_ClampScroll($iRowCount, $iVisibleRows)
    Return True
EndFunc

;--- Rendu -----------------------------------------------------------------

Func DebugAttackPicker_Render($hGraphics)
    If Not DebugAttackPicker_IsOpen() Or $hGraphics = 0 Then
        Return
    EndIf

    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0, $iListY = 0, $iVisibleRows = 0
    If Not DebugAttackPicker_ComputeLayout($iPanelX, $iPanelY, $iPanelW, $iPanelH, $iListY, $iVisibleRows) Then
        Return
    EndIf

    Local $aRows[0][$DBG_ATK_ROW_COLS]
    Local $iRowCount = DebugAttackPicker_GetRows($aRows)
    DebugAttackPicker_ClampSelection($iRowCount, $iVisibleRows)

    EditorCommon_FillRect($hGraphics, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $EDITOR_BG_COLOR)

    EditorCommon_DrawText($hGraphics, "DEBUG ATTAQUE  " & $iRowCount & "/" & UBound($g_aStudentAttacks), _
            $iPanelX + 4, $iPanelY + 2, $EDITOR_BADGE_COLOR)
    EditorCommon_DrawText($hGraphics, "filtre: " & EditorCommon_GetTextBuffer() & "_", _
            $iPanelX + 4, $iPanelY + 13, $EDITOR_TEXT_DIM_COLOR)

    Local $iLineY = $iListY
    For $i = $g_iDebugAttackPickerScrollTop To $iRowCount - 1
        If $iLineY + $EDITOR_LIST_LINE_H > $iListY + ($iVisibleRows * $EDITOR_LIST_LINE_H) Then
            ExitLoop
        EndIf

        ; Fond de la ligne selectionnee au clavier, sous celui du survol : les
        ; deux peuvent tomber sur la meme ligne.
        If $iRowCount > 0 And $i = $g_iDebugAttackPickerSelectedRow Then
            EditorCommon_FillRect($hGraphics, $iPanelX + 1, $iLineY + 3, $iPanelW - 2, _
                    $EDITOR_LIST_LINE_H, $EDITOR_LIST_SELECTED_COLOR)
        EndIf

        If $i = $g_iDebugAttackPickerHoverRow Then
            EditorCommon_FillRect($hGraphics, $iPanelX + 1, $iLineY + 3, $iPanelW - 2, _
                    $EDITOR_LIST_LINE_H, $EDITOR_HIGHLIGHT_COLOR)
        EndIf

        Local $iColor = $aRows[$i][$DBG_ATK_ROW_HAS_ANIM] ? $EDITOR_TEXT_ACCENT_COLOR : $EDITOR_TEXT_COLOR
        EditorCommon_DrawText($hGraphics, String($aRows[$i][$DBG_ATK_ROW_NAME]), $iPanelX + 3, $iLineY, $iColor)
        $iLineY += $EDITOR_LIST_LINE_H
    Next

    EditorCommon_DrawText($hGraphics, "haut/bas=ligne  gauche/droite=page", _
            $iPanelX + 3, $iPanelY + $iPanelH - $DBG_ATK_FOOTER_H, $EDITOR_TEXT_DIM_COLOR)
    EditorCommon_DrawText($hGraphics, "entree=valider  clic droit/2=annuler", _
            $iPanelX + 3, $iPanelY + $iPanelH - 12, $EDITOR_TEXT_DIM_COLOR)
EndFunc

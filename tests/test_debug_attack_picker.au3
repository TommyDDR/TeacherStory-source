#include-once
#include "..\src\DebugAttackPicker.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests du selecteur d'attaque du mode debug (US #1016).
;
; POURQUOI CE TEST EXISTE : le selecteur renvoie un INDEX DE LIGNE dans
; $g_aStudentAttacks, pas un id d'attaque, et cet index part directement dans
; StudentAttacks_ApplyAttack. Un decalage d'un cran (tri, filtre, defilement)
; declencherait donc silencieusement la MAUVAISE attaque : la mise en scene se
; jouerait, ses degats tomberaient, et rien ne signalerait l'erreur. Le tri et le
; filtre sont donc verifies avec le mapping index -> nom a chaque fois.
;
; DebugAttackPicker.au3 est incluable ici (aucun #include, et les fonctions de
; rendu / de son ne sont pas appelees par les chemins testes). Il manque en
; revanche deux choses, remplacees par des bouchons :
;
;   - le pool $g_aStudentAttacks. StudentAttacksDb.au3 n'est PAS incluable : il
;     tire StateEngine -> StateRuntime, dont State_IsStudentActive entre en
;     collision avec le bouchon de test_sequenced_effect_rows. On declare donc
;     ici les deux seules colonnes que lit BuildRows et on remplit le pool par
;     SQL, avec le MEME filtre que Data_LoadStudentAttacks (target <> '').
;   - StudentAttackAnim_FindBuilder : StudentAttackAnim.au3 tire toute la couche
;     de rendu. Le bouchon LIT le registre dans src\, comme le fait
;     test_student_attack_registry -- la couleur bleue des mises en scene dediees
;     est ainsi verifiee contre la vraie liste, pas contre une copie.
;
; A RETIRER si ces modules entrent un jour dans la suite (doublons de Func).

Global Enum $STUDENT_ATTACK_DEF_ID = 0, $STUDENT_ATTACK_DEF_NAME, $STUDENT_ATTACK_DEF_MAX
Global $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]

Global $g_aTestRegisteredAttackIds[0]
Global $g_bTestRegistryLoaded = False

; Charge le pool d'attaques ciblees depuis la base seedee.
Func _Test_LoadStudentAttacksPool()
    ReDim $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]

    Local $aRes, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, "SELECT id, name FROM student_attacks WHERE target <> '' ORDER BY id", _
            $aRes, $iRows, $iCols) <> $SQLITE_OK Then
        Return
    EndIf

    ReDim $g_aStudentAttacks[$iRows][$STUDENT_ATTACK_DEF_MAX]
    For $i = 1 To $iRows
        $g_aStudentAttacks[$i - 1][$STUDENT_ATTACK_DEF_ID] = Int($aRes[$i][0])
        $g_aStudentAttacks[$i - 1][$STUDENT_ATTACK_DEF_NAME] = String($aRes[$i][1])
    Next
EndFunc

Func StudentAttackAnim_FindBuilder($iAttackId)
    _Test_LoadRegisteredAttackIds()
    For $i = 0 To UBound($g_aTestRegisteredAttackIds) - 1
        If Int($g_aTestRegisteredAttackIds[$i]) = Int($iAttackId) Then
            Return "StudentAttackAnim_BuildStub"
        EndIf
    Next
    Return ""
EndFunc

; Ids enregistres dans StudentAttackAnim_RegisterAll, lus dans le source.
Func _Test_LoadRegisteredAttackIds()
    If $g_bTestRegistryLoaded Then Return
    $g_bTestRegistryLoaded = True

    Local $sSrc = FileRead(@ScriptDir & "\..\src\StudentAttackAnim.au3")
    Local $aMatches = StringRegExp($sSrc, "StudentAttackAnim_Register\(\s*(\d+)\s*,", 3)
    If Not IsArray($aMatches) Then Return
    $g_aTestRegisteredAttackIds = $aMatches
EndFunc

Func Test_DebugAttackPicker()
    _Test_Section("DebugAttackPicker")
    _Test_OpenSharedSeededDb()
    _Test_LoadStudentAttacksPool()

    Local $iTotal = UBound($g_aStudentAttacks)
    ; Le pool en memoire ecarte les attaques sans cible (target = ''), qui ne
    ; sont lancables par personne : c'est bien lui que le selecteur doit lister.
    _eq($iTotal, _Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE target <> ''"), _
            "pool charge = lignes ciblees de student_attacks")
    _ok($iTotal > 0, "pool charge non vide")

    _Test_DebugAttackPickerFold()
    _Test_DebugAttackPickerFullList($iTotal)
    _Test_DebugAttackPickerFilter($iTotal)
    _Test_DebugAttackPickerAnimFlag()
    _Test_DebugAttackPickerScroll()
    _Test_DebugAttackPickerSelection()
EndFunc

Func _Test_DebugAttackPickerFold()
    _eq(DebugAttackPicker_Fold("Pavé de la Sorbonne"), "pave de la sorbonne", "repli : accents et casse")
    _eq(DebugAttackPicker_Fold("Aura de débilité"), "aura de debilite", "repli : e accentues")
    _eq(DebugAttackPicker_Fold("Crise de timidité"), "crise de timidite", "repli : chaine mixte")
    _eq(DebugAttackPicker_Fold(""), "", "repli : chaine vide")
EndFunc

; Sans filtre : toutes les lignes, triees, et chaque index pointe bien sur son nom.
Func _Test_DebugAttackPickerFullList($iTotal)
    Local $aRows[0][$DBG_ATK_ROW_COLS]
    DebugAttackPicker_BuildRows("", $aRows)
    _eq(UBound($aRows), $iTotal, "sans filtre : toutes les attaques listees")

    Local $bSorted = True
    Local $bMapped = True
    For $i = 0 To UBound($aRows) - 1
        Local $iIndex = Int($aRows[$i][$DBG_ATK_ROW_INDEX])
        If $iIndex < 0 Or $iIndex >= $iTotal Then
            $bMapped = False
            ContinueLoop
        EndIf
        If String($aRows[$i][$DBG_ATK_ROW_NAME]) <> String($g_aStudentAttacks[$iIndex][$STUDENT_ATTACK_DEF_NAME]) Then
            $bMapped = False
        EndIf
        If $i > 0 Then
            If DebugAttackPicker_Fold($aRows[$i - 1][$DBG_ATK_ROW_NAME]) > DebugAttackPicker_Fold($aRows[$i][$DBG_ATK_ROW_NAME]) Then
                $bSorted = False
            EndIf
        EndIf
    Next
    _ok($bSorted, "sans filtre : liste triee par nom")
    _ok($bMapped, "sans filtre : chaque index pointe sur son nom")
EndFunc

Func _Test_DebugAttackPickerFilter($iTotal)
    Local $aRows[0][$DBG_ATK_ROW_COLS]

    DebugAttackPicker_BuildRows("pa", $aRows)
    Local $iCount = UBound($aRows)
    _ok($iCount > 0 And $iCount < $iTotal, "filtre 'pa' : sous-ensemble strict")

    Local $bAllMatch = True
    Local $bMapped = True
    For $i = 0 To $iCount - 1
        If Not StringInStr(DebugAttackPicker_Fold($aRows[$i][$DBG_ATK_ROW_NAME]), "pa") Then
            $bAllMatch = False
        EndIf
        Local $iIndex = Int($aRows[$i][$DBG_ATK_ROW_INDEX])
        If String($aRows[$i][$DBG_ATK_ROW_NAME]) <> String($g_aStudentAttacks[$iIndex][$STUDENT_ATTACK_DEF_NAME]) Then
            $bMapped = False
        EndIf
    Next
    _ok($bAllMatch, "filtre 'pa' : toutes les lignes contiennent le motif")
    _ok($bMapped, "filtre 'pa' : index conserves")

    ; Le filtre est replie des DEUX cotes : « debilite » sans accent doit trouver
    ; « Aura de débilité ».
    DebugAttackPicker_BuildRows("debilite", $aRows)
    _ok(UBound($aRows) > 0, "filtre sans accent : trouve un nom accentue")

    ; Casse indifferente : StringInStr est insensible par defaut, et le repli
    ; passe tout en minuscules.
    Local $aUpper[0][$DBG_ATK_ROW_COLS]
    DebugAttackPicker_BuildRows("PA", $aUpper)
    _eq(UBound($aUpper), $iCount, "filtre 'PA' : meme resultat que 'pa'")

    DebugAttackPicker_BuildRows("zzqzz", $aRows)
    _eq(UBound($aRows), 0, "filtre sans resultat : liste vide")
EndFunc

; Marquage bleu / blanc : le drapeau suit le registre des mises en scene.
Func _Test_DebugAttackPickerAnimFlag()
    _Test_LoadRegisteredAttackIds()
    _ok(UBound($g_aTestRegisteredAttackIds) > 0, "registre des mises en scene lu dans src")

    Local $aRows[0][$DBG_ATK_ROW_COLS]
    DebugAttackPicker_BuildRows("", $aRows)

    Local $iFlagged = 0
    Local $bFlagMatchesRegistry = True
    For $i = 0 To UBound($aRows) - 1
        Local $iIndex = Int($aRows[$i][$DBG_ATK_ROW_INDEX])
        Local $iAttackId = Int($g_aStudentAttacks[$iIndex][$STUDENT_ATTACK_DEF_ID])
        Local $bExpected = (StudentAttackAnim_FindBuilder($iAttackId) <> "")
        If ($aRows[$i][$DBG_ATK_ROW_HAS_ANIM] = True) <> $bExpected Then
            $bFlagMatchesRegistry = False
        EndIf
        If $aRows[$i][$DBG_ATK_ROW_HAS_ANIM] Then $iFlagged += 1
    Next
    _ok($bFlagMatchesRegistry, "drapeau de mise en scene = registre")
    _ok($iFlagged > 0, "au moins une attaque mise en scene dans la liste")
    _ok($iFlagged < UBound($aRows), "au moins une attaque sur la partition generique")

    ; Deux temoins : « Avion en papier » (id 3, mise en scene a projectile #1009)
    ; et une attaque sans mise en scene dediee.
    _ok(StudentAttackAnim_FindBuilder(3) <> "", "id 3 (Avion en papier) : mise en scene dediee")
    _eq(StudentAttackAnim_FindBuilder(9999), "", "id inconnu : pas de mise en scene")
EndFunc

Func _Test_DebugAttackPickerScroll()
    ; Liste plus courte que la fenetre : le defilement reste a zero.
    $g_iDebugAttackPickerScrollTop = 5
    _eq(DebugAttackPicker_ClampScroll(3, 10), 0, "liste plus courte que la fenetre : pas de defilement")

    ; Derniere page pleine : le haut ne depasse pas count - visibleRows.
    $g_iDebugAttackPickerScrollTop = 100
    _eq(DebugAttackPicker_ClampScroll(71, 20), 51, "borne haute : derniere page pleine")

    $g_iDebugAttackPickerScrollTop = -4
    _eq(DebugAttackPicker_ClampScroll(71, 20), 0, "borne basse : jamais negatif")

    $g_iDebugAttackPickerScrollTop = 10
    _eq(DebugAttackPicker_ClampScroll(71, 20), 10, "valeur valide conservee")

    $g_iDebugAttackPickerScrollTop = 0
EndFunc

; Navigation aux fleches : la ligne selectionnee reste dans la liste ET dans la
; fenetre visible, sinon Entree validerait une ligne qu'on ne voit pas.
Func _Test_DebugAttackPickerSelection()
    ; Liste vide : selection et defilement remis a zero.
    $g_iDebugAttackPickerSelectedRow = 7
    $g_iDebugAttackPickerScrollTop = 3
    _eq(DebugAttackPicker_ClampSelection(0, 20), 0, "liste vide : selection remise a zero")
    _eq($g_iDebugAttackPickerScrollTop, 0, "liste vide : defilement remis a zero")

    ; Selection au-dela de la liste (filtre qui vient de raccourcir) : ramenee
    ; sur la derniere ligne, avec le defilement qui suit.
    $g_iDebugAttackPickerSelectedRow = 60
    $g_iDebugAttackPickerScrollTop = 0
    _eq(DebugAttackPicker_ClampSelection(10, 5), 9, "selection hors liste : ramenee a la derniere")
    _eq($g_iDebugAttackPickerScrollTop, 5, "defilement suit la derniere ligne")

    ; Selection au-dessus de la fenetre : le haut de liste remonte sur elle.
    $g_iDebugAttackPickerSelectedRow = 2
    $g_iDebugAttackPickerScrollTop = 10
    _eq(DebugAttackPicker_ClampSelection(71, 20), 2, "selection valide conservee")
    _eq($g_iDebugAttackPickerScrollTop, 2, "defilement remonte sur la selection")

    ; Selection sous la fenetre : le haut de liste descend juste ce qu'il faut.
    $g_iDebugAttackPickerSelectedRow = 25
    $g_iDebugAttackPickerScrollTop = 0
    DebugAttackPicker_ClampSelection(71, 20)
    _eq($g_iDebugAttackPickerScrollTop, 6, "defilement descend sur la selection")

    ; Selection deja visible : le defilement ne bouge pas.
    $g_iDebugAttackPickerSelectedRow = 12
    $g_iDebugAttackPickerScrollTop = 5
    DebugAttackPicker_ClampSelection(71, 20)
    _eq($g_iDebugAttackPickerScrollTop, 5, "selection visible : defilement inchange")

    $g_iDebugAttackPickerSelectedRow = 0
    $g_iDebugAttackPickerScrollTop = 0

    _Test_DebugAttackPickerResolveMove()
EndFunc

; Pas de ligne (haut / bas) : bouclage aux deux extremites.
Func _Test_DebugAttackPickerResolveMove()
    _eq(DebugAttackPicker_ResolveLineMove(0, 1, 71), 1, "ligne : +1")
    _eq(DebugAttackPicker_ResolveLineMove(70, 1, 71), 0, "ligne : +1 depuis la fin boucle au debut")
    _eq(DebugAttackPicker_ResolveLineMove(0, -1, 71), 70, "ligne : -1 depuis le debut boucle a la fin")
    _eq(DebugAttackPicker_ResolveLineMove(0, 1, 1), 0, "ligne : liste d'une seule ligne")
    _eq(DebugAttackPicker_ResolveLineMove(0, 1, 0), 0, "ligne : liste vide reste a zero")

    _Test_DebugAttackPickerResolvePageMove()
EndFunc

; Saut de page (gauche / droite) : la selection avance d'une page dans la liste,
; la fenetre avance du meme pas -- la selection garde donc sa place a l'ecran,
; sauf sur la derniere page ou la fenetre ne peut plus suivre.
Func _Test_DebugAttackPickerResolvePageMove()
    Local $iScroll = 0, $iSelected = 0

    ; Premiere ligne, page vers le bas : la liste avance d'une page, la selection
    ; reste en haut de l'ecran.
    DebugAttackPicker_ResolvePageMove(0, 0, 1, 71, 24, $iScroll, $iSelected)
    _eq($iScroll, 24, "page bas : la liste defile d'une page")
    _eq($iSelected, 24, "page bas : la selection reste en haut de l'ecran")

    ; Selection au milieu de l'ecran : son decalage est conserve.
    DebugAttackPicker_ResolvePageMove(10, 5, 1, 71, 24, $iScroll, $iSelected)
    _eq($iScroll, 29, "page bas depuis le milieu : liste +24")
    _eq($iSelected, 34, "page bas depuis le milieu : decalage conserve")

    ; Cas de l'US : 11 lignes cachees en haut, selection sur la 3e ligne visible
    ; (ligne 13). Apres un cran : 35 cachees, selection toujours 3e (ligne 37).
    DebugAttackPicker_ResolvePageMove(13, 11, 1, 71, 24, $iScroll, $iSelected)
    _eq($iScroll, 35, "page bas : 11 lignes cachees deviennent 35")
    _eq($iSelected, 37, "page bas : selection toujours 3e ligne visible")

    ; Derniere page : la selection avance bien d'une page (44 -> 68), mais la
    ; fenetre s'arrete en montrant la fin de la liste, donc la selection change
    ; de place a l'ecran (5e ligne visible -> 22e).
    DebugAttackPicker_ResolvePageMove(44, 40, 1, 71, 24, $iScroll, $iSelected)
    _eq($iSelected, 68, "page bas en fin de liste : selection avance quand meme d'une page")
    _eq($iScroll, 47, "page bas en fin de liste : la fenetre s'arrete sur la fin")

    ; Selection qui depasse la fin : bornee a la derniere ligne.
    DebugAttackPicker_ResolvePageMove(50, 40, 1, 71, 24, $iScroll, $iSelected)
    _eq($iSelected, 70, "page bas : selection bornee a la derniere ligne")
    _eq($iScroll, 47, "page bas : fenetre bornee sur la fin")

    DebugAttackPicker_ResolvePageMove(70, 47, 1, 71, 24, $iScroll, $iSelected)
    _eq($iSelected, 70, "page bas depuis la derniere ligne : y reste")
    _eq($iScroll, 47, "page bas depuis la derniere ligne : fenetre inchangee")

    ; Page vers le haut, decalage conserve.
    DebugAttackPicker_ResolvePageMove(34, 29, -1, 71, 24, $iScroll, $iSelected)
    _eq($iScroll, 5, "page haut : liste -24")
    _eq($iSelected, 10, "page haut : decalage conserve")

    ; Debut de liste : la selection est bornee a la premiere ligne et la fenetre
    ; ne peut plus reculer.
    DebugAttackPicker_ResolvePageMove(10, 5, -1, 71, 24, $iScroll, $iSelected)
    _eq($iScroll, 0, "page haut au debut : defilement borne a zero")
    _eq($iSelected, 0, "page haut au debut : selection sur la premiere ligne")

    DebugAttackPicker_ResolvePageMove(5, 0, -1, 71, 24, $iScroll, $iSelected)
    _eq($iScroll, 0, "page haut deja en haut : defilement inchange")
    _eq($iSelected, 0, "page haut deja en haut : selection sur la premiere ligne")

    ; Liste plus courte que la fenetre : rien ne peut defiler, la selection va
    ; jusqu'au bout de la liste.
    DebugAttackPicker_ResolvePageMove(2, 0, 1, 10, 24, $iScroll, $iSelected)
    _eq($iScroll, 0, "liste plus courte que la fenetre : pas de defilement")
    _eq($iSelected, 9, "liste plus courte que la fenetre : selection au bout")

    DebugAttackPicker_ResolvePageMove(0, 0, 1, 0, 24, $iScroll, $iSelected)
    _eq($iScroll, 0, "liste vide : defilement a zero")
    _eq($iSelected, 0, "liste vide : selection a zero")

    _Test_DebugAttackPickerRepeat()
EndFunc

; Repetition d'une fleche maintenue : rien avant le delai initial, puis un cran
; par intervalle, frames longues comprises.
;
; Les durees sont derivees des DEUX CONSTANTES, jamais ecrites en dur : c'est un
; test d'algorithme, pas de reglage. La cadence est faite pour etre retouchee au
; ressenti (elle l'a ete par l'issue #1018, 1000/100 -> 500/50) et un chiffre en
; dur ici transforme chaque retouche en faux echec.
Func _Test_DebugAttackPickerRepeat()
    Local $iDelay = $DBG_ATK_REPEAT_DELAY_MS
    Local $iInterval = $DBG_ATK_REPEAT_INTERVAL_MS

    ; Le decoupage ci-dessous n'a de sens qu'avec des durees d'au moins 2 ms, et
    ; un delai initial au moins aussi long que l'intervalle (sinon la premiere
    ; repetition serait plus lente que les suivantes, pas plus rapide).
    _ok($iInterval >= 2, "intervalle de repetition exploitable (obtenu " & $iInterval & " ms)")
    _ok($iDelay >= $iInterval, "delai initial au moins aussi long que l'intervalle")

    Local $iHalf = Int($iInterval / 2)

    Local $fAccum = 0
    Local $bRepeating = False

    ; Sous le delai initial : aucune repetition, l'horloge s'accumule.
    _eq(DebugAttackPicker_ResolveRepeatCount($fAccum, $bRepeating, $iDelay - 1), 0, "sous le delai initial : pas encore de repetition")
    _eq($bRepeating, False, "sous le delai initial : pas encore en repetition")
    _eq($fAccum, $iDelay - 1, "sous le delai initial : l'horloge s'accumule")

    ; Delai initial franchi : une repetition, puis le rythme passe a l'intervalle.
    _eq(DebugAttackPicker_ResolveRepeatCount($fAccum, $bRepeating, 1), 1, "delai initial atteint : une repetition")
    _eq($bRepeating, True, "delai initial atteint : passe en repetition")
    _eq($fAccum, 0, "delai initial atteint : reliquat nul")

    _eq(DebugAttackPicker_ResolveRepeatCount($fAccum, $bRepeating, $iInterval - 1), 0, "sous l'intervalle : rien")
    _eq(DebugAttackPicker_ResolveRepeatCount($fAccum, $bRepeating, 1), 1, "intervalle atteint : une repetition")

    ; Frame longue : autant de crans que d'intervalles ecoules, reliquat garde.
    _eq(DebugAttackPicker_ResolveRepeatCount($fAccum, $bRepeating, (3 * $iInterval) + $iHalf), 3, "frame de trois intervalles : trois repetitions")
    _eq($fAccum, $iHalf, "frame longue : reliquat garde pour la suite")

    ; Depuis zero, une frame plus longue que le delai initial rend le premier
    ; cran ET les intervalles deja ecoules derriere.
    Local $fFresh = 0
    Local $bFreshRepeating = False
    _eq(DebugAttackPicker_ResolveRepeatCount($fFresh, $bFreshRepeating, $iDelay + (2 * $iInterval) + $iHalf), 3, "frame longue depuis zero : delai initial puis deux intervalles")
    _eq($fFresh, $iHalf, "frame longue depuis zero : reliquat garde")
EndFunc

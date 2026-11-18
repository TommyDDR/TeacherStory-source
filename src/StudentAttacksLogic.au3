#include-once
#include "StudentAttacksDb.au3"
#include "AttackTargetRoll.au3"
#include "AttackTablePick.au3"
#include "StudentTurn.au3"

Global Const $STUDENT_ATTACK_POPUP_DURATION_MS = 2000
; Chance de chaque élève d'être touché par « Gaz hilarant », « Concert privé » et
; « Malaise vagal » (US #1059). Tirée élève par élève par AttackTargetRoll_Pick.
Global Const $STUDENT_ATTACK_TARGET_ROLL_PCT = 20
; Quand la popup d'attaque part en dessous du point d'ancrage, on la descend
; de ce decalage supplementaire pour que l'eleve reste visible au-dessus.
Global Const $STUDENT_ATTACK_POPUP_BELOW_EXTRA_Y = 40
Global $g_iAttackPopupAttacker = -1
Global $g_sAttackPopupName = ""
Global $g_iAttackPopupRemainingMs = 0
; Fond de la bulle (s.event(str, col) de l'original) : le rouge du nom d'attaque
; par defaut, une autre couleur pour l'annonce d'un eleve recu (issue #1187).
Global Const $STUDENT_ATTACK_POPUP_BG = 0xFF871A00
Global $g_iAttackPopupBgColor = $STUDENT_ATTACK_POPUP_BG
Global $g_iPendingStudentTurns = 0
; Attaques qu'un etat impose a un eleve (issue #1196 : « Enragé » lance Rage au
; tour suivant), en plus de l'action normale du tour et AVANT elle. Une ligne =
; (eleve, id d'attaque). Servies une par une comme les tours en file.
Global $g_aForcedStudentAttacks[0][2]

; Joue le tour des élèves (issue #1195).
;
; Les compteurs d'initiative descendent, puis UN élève agit :
;   1. l'ultime du cours, si son compte à rebours arrive à zéro ;
;   2. sinon « Passe un truc », si le sien arrive à zéro ;
;   3. sinon l'élève au compteur le plus bas, avec une action tirée au poids dans
;      la table de son caractère -- ou, s'il n'est pas hostile, une action calme.
; Le compteur de celui qui agit repart du début.
Func StudentAttacks_ProcessTurn()
    StudentTurn_TickInitiatives()

    Local $iAttacker = -1
    Local $iAttackIndex = -1
    If Not StudentTurn_TryUltima($iAttacker, $iAttackIndex) Then
        If Not StudentTurn_TryPassObject($iAttacker, $iAttackIndex) Then
            If Not StudentTurn_PickAction($iAttacker, $iAttackIndex) Then Return
        EndIf
    EndIf

    $g_aStudents[$iAttacker][$STUDENT_INITIATIVE] = $STR_INITIATIVE_START
    $g_aStudents[$iAttacker][$STUDENT_LAST_ATTACK] = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ID])
    StudentAttacks_ApplyAttack($iAttacker, $iAttackIndex)
EndFunc

; Demande ($STR_HAND_*) portée par la clé logique d'une attaque « Lève la main ».
Func StudentAttacks_GetHandRequest($sLogicKey)
    Switch StringLower($sLogicKey)
        Case "attack_raise_hand_out"
            Return $STR_HAND_OUT
        Case "attack_raise_hand_heal"
            Return $STR_HAND_HEAL
        Case "attack_raise_hand_note"
            Return $STR_HAND_NOTE
    EndSwitch
    Return $STR_HAND_QUESTION
EndFunc

; Déclenche une attaque : la popup du nom, puis sa MISE EN SCÈNE.
;
; Les effets ne tombent plus ici (US #1006). Ils sont appliqués par
; StudentAttacks_ResolveEffects, appelée depuis la partition jouée par
; StudentAttackAnim -- au moment que celle-ci choisit, à sa fin pour la mise en
; scène générique, à l'impact du projectile pour les attaques qui en lancent un.
; C'est la seule façon que le prof perde sa vie QUAND l'avion en papier le
; touche, et non quand l'élève le lance.
Func StudentAttacks_ApplyAttack($iAttacker, $iAttackIndex)
    If $iAttackIndex < 0 Or $iAttackIndex >= UBound($g_aStudentAttacks) Then Return

    Local $sName = String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_NAME])
    StudentAttacks_ShowPopup($iAttacker, $sName)

    Local $sLogicKey = StringLower(String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_LOGIC_KEY]))
    Switch $sLogicKey
        Case "attack_raise_hand_question", "attack_raise_hand_out", "attack_raise_hand_heal", "attack_raise_hand_note"
            ; Lève la main (US #735) : l'élève réclame l'attention du prof, la
            ; demande est mise en scène par le module RaiseHand. Sans effet si
            ; l'élève a déjà la main levée (une par élève, issue #1215).
            ;
            ; Elle garde SA mise en scène : elle n'a pas d'effet à différer, tout
            ; se joue dans l'échange qui suit le clic du joueur.
            ;
            ; La nature de la demande est celle de l'attaque tirée (issue #1195).
            RaiseHand_TryStart($iAttacker, StudentAttacks_GetHandRequest($sLogicKey))
            Return
        Case "attack_pass_object"
            ; Passe un truc (US #745) : l'élève envoie un objet en parabole vers
            ; un camarade bordant un couloir. Sans effet si un objet a déjà été
            ; lancé pendant ce cours ou si aucune cible ne borde un couloir.
            ;
            ; Même raison : sa mise en scène est déjà complète, projectile compris.
            ClassroomObject_TryThrow($iAttacker)
            Return
    EndSwitch

    StudentAttackAnim_Start($iAttacker, $iAttackIndex, $sLogicKey)
EndFunc

; Applique les conséquences de l'attaque : dégâts, ennui, états. Appelée par le
; verbe $SATK_RESOLVE de la partition, jamais directement par le tour des élèves.
;
; La clé logique est rejouée ici et non à l'armement : les gestionnaires scriptés
; ci-dessous posent eux aussi des effets, ils doivent donc tomber au même moment
; que les effets simples -- après la mise en scène, pas avant.
;
; $iVictim : victime d'une cible 'other' déjà tirée par la mise en scène (#1049),
; pour que l'état tombe sur l'élève que l'effet a désigné. -1 = tirage ici.
Func StudentAttacks_ResolveEffects($iAttacker, $iAttackIndex, $sLogicKey, $iVictim = -1)
    If $iAttackIndex < 0 Or $iAttackIndex >= UBound($g_aStudentAttacks) Then Return

    Switch $sLogicKey
        Case "self_or_others_random"
            StudentAttacks_HandleSelfOrOthersRandom($iAttacker, $iAttackIndex)
            Return
        Case "malaise_vagal"
            StudentAttacks_HandleMalaiseVagal($iAttacker, $iAttackIndex)
            Return
        Case "attack_rupture"
            StudentAttacks_HandleRupture($iAttacker, $iAttackIndex)
            Return
        Case "attack_sale_chouchou"
            StudentAttacks_HandleSaleChouchou($iAttacker, $iAttackIndex)
            Return
        Case "attack_tornado"
            StudentAttacks_HandleTornado($iAttacker, $iAttackIndex)
            Return
        Case "attack_clone"
            StudentAttacks_HandleClone($iAttacker, $iAttackIndex)
            Return
        Case "attack_supersonic"
            StudentAttacks_HandleSupersonic($iAttacker, $iAttackIndex)
            Return
        Case "attack_calomnie"
            StudentAttacks_HandleCalomnie($iAttacker, $iAttackIndex)
            Return
    EndSwitch

    StudentAttacks_ApplySimpleEffects($iAttacker, $iAttackIndex, $iVictim)
EndFunc

Func StudentAttacks_ApplySimpleEffects($iAttacker, $iAttackIndex, $iVictim = -1)
    Local $sTarget = String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_TARGET])
    Local $iDamages = StudentAttacks_ResolveDamages($iAttackIndex)
    Local $iBoredom = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_BOREDOM])
    Local $iEtat = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ETAT])

    Local $aTargetStudents[0]
    Local $bTargetTeacher = False
    StudentAttacks_ResolveTargets($iAttacker, $sTarget, $aTargetStudents, $bTargetTeacher, $iVictim)

    StudentAttacks_HitTeacher($iAttacker, $iDamages)

    For $j = 0 To UBound($aTargetStudents) - 1
        Local $iTarget = $aTargetStudents[$j]
        If $iTarget < 0 Or $iTarget >= UBound($g_aStudents) Then ContinueLoop
        If Int($g_aStudents[$iTarget][$STUDENT_HP]) <= 0 Then ContinueLoop

        If $iBoredom > 0 Then
            Student_ApplyBoredomDelta($iTarget, $iBoredom)
        EndIf
        If $iEtat >= 0 Then
            State_AddActiveState($iTarget, $iEtat, $iAttacker)
        EndIf
    Next
EndFunc

; Coup d'une attaque de l'eleve sur James : ses degats (StudentAttacks_ResolveDamages),
; puis ses etats (StudentAttacks_ApplyAttackerStates), puis le jet. Ces degats
; visent toujours le prof, jamais la betise d'un eleve, quel que soit le point
; d'entree (cible simple ou gestionnaire scripte). Toute attaque y passe, meme a
; 0 degat : un eleve Enervé frappe alors pour 1 (issue #1213).
Func StudentAttacks_HitTeacher($iAttacker, $iDamages)
    Local $iCritPct = $HIT_STUDENT_CRIT_PCT
    StudentAttacks_ApplyAttackerStates($iAttacker, $iDamages, $iCritPct)
    StudentAttacks_DealTeacherDamage($iAttacker, $iDamages, $iCritPct)
EndFunc

; Etats de l'attaquant sur ses degats et sa chance de critique (St, methode 4850) :
; Enervé +1 et +3 %, Ramollo -1, Inoffensif 0. Sur toutes ses attaques, coups
; portes par un etat et renvoi de Dissipé compris -- pas sur la Bombe.
Func StudentAttacks_ApplyAttackerStates($iAttacker, ByRef $iDamages, ByRef $iCritPct)
    HitRules_ApplyAttackerStates($iDamages, $iCritPct, _
            State_StudentHasEtat($iAttacker, $STUDENT_ETAT_ID_ANGRY), _
            State_StudentHasEtat($iAttacker, $STUDENT_ETAT_ID_SOFTENED), _
            State_StudentHasEtat($iAttacker, $STUDENT_ETAT_ID_HARMLESS))
EndFunc

; Inflige $iDamages, deja passes par les etats de l'attaquant, au self-control de
; James. Rien si le coup est nul, comme dans l'original.
;
; Le coup est tire UNE fois (HitRules.au3, issue #1197) : le meme jet decide du
; critique de l'eleve (degats x 1,5, $iCritPct) et de la resistance de James --
; sa base, ses niveaux de « Résistance améliorée » et le bonus d'Eddy. Jamais les
; deux.
Func StudentAttacks_DealTeacherDamage($iAttacker, $iDamages, $iCritPct = $HIT_STUDENT_CRIT_PCT)
    If $iDamages <= 0 Then Return

    ; L'assistant etranger encaisse AVANT le jet : le coup arrive nul sur James,
    ; et un coup nul est un coup resiste.
    If Scene_IsSchool() And Scene_HasForeignAssistant() Then
        Scene_AbsorbDamageWithForeignAssistant($iDamages)
        $iDamages = 0
    EndIf

    Local $bEddy = (Scene_IsSchool() And CourseAssistant_IsActive($COURSE_ASSISTANT_EDDY))
    Local $iResistChance = HitRules_TeacherResistChance(SkillChoice_GetPassiveTotal("damage_resist_pct"), _
            ($bEddy ? $COURSE_ASSISTANT_EDDY_RESIST_BONUS : 0))
    Local $iType = HitRules_Resolve(HitRules_Roll(), $iDamages, $iCritPct, $iResistChance, True)

    If $iType = $GFB_HIT_RESIST Then
        ; Eddy present : sa replique, James clignote en blanc (L_TriggerHelper(Eddy)
        ; de l'original, issue #1138), puis le coup resiste.
        If $bEddy Then GameFeedback_Enqueue(SceneScoreBook_EddyTriggered())
        ; Coup resiste (L_TeacherHit de type Resist, issue #1137) : « Resiste »
        ; en gris, sans reaction.
        GameFeedback_PlayTeacherHit(0, $GFB_HIT_RESIST)
        Skills_ClearTeacherDamageMemory()
        Return
    EndIf
    $iDamages = HitRules_StudentDamage($iDamages, $iType)

    Local $iHpBefore = Int($g_tScene[$SCENE_PROF_HP])
    ; La crise de nerfs a HP 0 est declenchee par Scene_AdjustProfHp
    ; (check centralise, commun a toutes les sources de degats).
    Scene_AdjustProfHp(-$iDamages, False, True, $iType)
    Local $iApplied = $iHpBefore - Int($g_tScene[$SCENE_PROF_HP])
    If $iApplied > 0 Then
        Skills_RegisterTeacherDamage($iAttacker, $iApplied)
    Else
        Skills_ClearTeacherDamageMemory()
    EndIf
EndFunc

Func StudentAttacks_ResolveDamages($iAttackIndex)
    Local $sFormula = String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_DAMAGES_FORMULA])
    Switch StringLower($sFormula)
        Case "x"
            ; Niveau + 1, grandi par le niveau de James (issue #1213).
            Return HitRules_StudentAttackDamage(Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_LEVEL]) + 1, _
                    Int($g_tScene[$SCENE_PROF_LEVEL]))
        Case "fixed"
            Return Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_DAMAGES_VALUE])
        Case "half_hp"
            ; Moitie des HP courants de James (pas des HP max), arrondie au
            ; superieur : a 1 HP l'attaque inflige 1 degat et peut donc
            ; declencher la crise de nerfs.
            Local $iProfHp = Int($g_tScene[$SCENE_PROF_HP])
            If $iProfHp <= 0 Then Return 0
            Return Int(Ceiling($iProfHp / 2))
    EndSwitch
    Return 0
EndFunc

; $iVictim : victime 'other' tiree d'avance (#1049). Reprise telle quelle tant
; qu'elle peut encore etre visee, retiree sinon -- elle a pu quitter la classe
; pendant la mise en scene. Les autres cibles l'ignorent.
Func StudentAttacks_ResolveTargets($iAttacker, $sTarget, ByRef $aTargetStudents, ByRef $bTargetTeacher, $iVictim = -1)
    ReDim $aTargetStudents[0]
    $bTargetTeacher = False

    Local $sNorm = StringLower(StringStripWS($sTarget, 3))
    Switch $sNorm
        Case "teacher"
            $bTargetTeacher = True
        Case "self"
            StudentAttacks_AppendTarget($aTargetStudents, $iAttacker)
        Case "other"
            Local $iOther = $iVictim
            If Not StudentAttacks_IsValidOther($iAttacker, $iOther) Then $iOther = StudentAttacks_PickRandomOther($iAttacker)
            If $iOther >= 0 Then StudentAttacks_AppendTarget($aTargetStudents, $iOther)
        Case "others"
            StudentAttacks_AppendAllOthers($aTargetStudents, $iAttacker)
        Case "neighbour"
            Local $iNeighbour = StudentAttacks_PickRandomNeighbour($iAttacker)
            If $iNeighbour >= 0 Then StudentAttacks_AppendTarget($aTargetStudents, $iNeighbour)
        Case "neighbours"
            StudentAttacks_AppendAllNeighbours($aTargetStudents, $iAttacker)
        Case "table"
            Local $aTable[0]
            Skills_GetContiguousTableStudents($iAttacker, $aTable)
            For $i = 0 To UBound($aTable) - 1
                StudentAttacks_AppendTarget($aTargetStudents, $aTable[$i])
            Next
        Case "all"
            For $i = 0 To UBound($g_aStudents) - 1
                If Not State_IsStudentActive($i) Then ContinueLoop
                StudentAttacks_AppendTarget($aTargetStudents, $i)
            Next
        Case "self+other"
            StudentAttacks_AppendTarget($aTargetStudents, $iAttacker)
            Local $iOther2 = StudentAttacks_PickRandomOther($iAttacker)
            If $iOther2 >= 0 Then StudentAttacks_AppendTarget($aTargetStudents, $iOther2)
        Case "self+others"
            StudentAttacks_AppendTarget($aTargetStudents, $iAttacker)
            StudentAttacks_AppendAllOthers($aTargetStudents, $iAttacker)
        Case "self+neighbour"
            StudentAttacks_AppendTarget($aTargetStudents, $iAttacker)
            Local $iN = StudentAttacks_PickRandomNeighbour($iAttacker)
            If $iN >= 0 Then StudentAttacks_AppendTarget($aTargetStudents, $iN)
        Case "self/other"
            If Random(0, 1, 1) = 0 Then
                StudentAttacks_AppendTarget($aTargetStudents, $iAttacker)
            Else
                Local $iOther3 = StudentAttacks_PickRandomOther($iAttacker)
                If $iOther3 >= 0 Then StudentAttacks_AppendTarget($aTargetStudents, $iOther3)
            EndIf
        Case "loved"
            Local $iLoved = StudentAttacks_FindStudentWithEtat(13)
            If $iLoved >= 0 Then StudentAttacks_AppendTarget($aTargetStudents, $iLoved)
        Case "chouchou"
            Local $iChouchou = StudentAttacks_FindStudentWithEtat($STUDENT_ETAT_ID_FAVORITE)
            If $iChouchou >= 0 Then StudentAttacks_AppendTarget($aTargetStudents, $iChouchou)
    EndSwitch
EndFunc

Func StudentAttacks_AppendTarget(ByRef $aArr, $iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    For $i = 0 To UBound($aArr) - 1
        If $aArr[$i] = $iStudent Then Return
    Next
    ReDim $aArr[UBound($aArr) + 1]
    $aArr[UBound($aArr) - 1] = $iStudent
EndFunc

Func StudentAttacks_PickRandomOther($iAttacker)
    Local $aPool[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iAttacker Then ContinueLoop
        If Not State_IsStudentActive($i) Then ContinueLoop
        ReDim $aPool[UBound($aPool) + 1]
        $aPool[UBound($aPool) - 1] = $i
    Next
    If UBound($aPool) = 0 Then Return -1
    Return $aPool[Random(0, UBound($aPool) - 1, 1)]
EndFunc

; Vrai si $iStudent fait partie du tirage de StudentAttacks_PickRandomOther : un
; autre eleve que le lanceur, encore actif. Memes criteres, a garder alignes.
Func StudentAttacks_IsValidOther($iAttacker, $iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If $iStudent = $iAttacker Then Return False
    Return State_IsStudentActive($iStudent)
EndFunc

Func StudentAttacks_AppendAllOthers(ByRef $aArr, $iAttacker)
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iAttacker Then ContinueLoop
        If Not State_IsStudentActive($i) Then ContinueLoop
        StudentAttacks_AppendTarget($aArr, $i)
    Next
EndFunc

Func StudentAttacks_GetNeighbours($iAttacker, ByRef $aOut)
    ReDim $aOut[0]
    If $iAttacker < 0 Or $iAttacker >= UBound($g_aStudents) Then Return

    Local $iRow = Int($g_aStudents[$iAttacker][$STUDENT_ROW])
    Local $iCol = Int($g_aStudents[$iAttacker][$STUDENT_COL])

    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iAttacker Then ContinueLoop
        If Not State_IsStudentActive($i) Then ContinueLoop
        Local $dRow = Abs(Int($g_aStudents[$i][$STUDENT_ROW]) - $iRow)
        Local $dCol = Abs(Int($g_aStudents[$i][$STUDENT_COL]) - $iCol)
        If $dRow <= 1 And $dCol <= 1 And ($dRow + $dCol) > 0 Then
            ReDim $aOut[UBound($aOut) + 1]
            $aOut[UBound($aOut) - 1] = $i
        EndIf
    Next
EndFunc

Func StudentAttacks_PickRandomNeighbour($iAttacker)
    Local $aN[0]
    StudentAttacks_GetNeighbours($iAttacker, $aN)
    If UBound($aN) = 0 Then Return -1
    Return $aN[Random(0, UBound($aN) - 1, 1)]
EndFunc

Func StudentAttacks_AppendAllNeighbours(ByRef $aArr, $iAttacker)
    Local $aN[0]
    StudentAttacks_GetNeighbours($iAttacker, $aN)
    For $i = 0 To UBound($aN) - 1
        StudentAttacks_AppendTarget($aArr, $aN[$i])
    Next
EndFunc

Func StudentAttacks_FindStudentWithEtat($iEtatId)
    Local $aMatches[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then ContinueLoop
        If StudentAttacks_StudentHasEtat($i, $iEtatId) Then
            ReDim $aMatches[UBound($aMatches) + 1]
            $aMatches[UBound($aMatches) - 1] = $i
        EndIf
    Next
    If UBound($aMatches) = 0 Then Return -1
    Return $aMatches[Random(0, UBound($aMatches) - 1, 1)]
EndFunc

; Concert privé / Gaz hilarant (US #1059) : le lanceur et chaque autre élève actif
; ont chacun $STUDENT_ATTACK_TARGET_ROLL_PCT % de chance d'être touchés -- sans
; sort à part pour le lanceur, et jamais personne (AttackTargetRoll_Pick).
;
; Le tirage et les dégâts au prof restent synchrones ; les états, eux, tombent
; élève par élève, $SEQUENCED_STEP_MS d'écart, le lanceur en premier s'il est
; touché. Posés dans la même frame, ils faisaient rire toute la classe d'un coup
; (règle générale #878, file unique depuis #972).
Func StudentAttacks_HandleSelfOrOthersRandom($iAttacker, $iAttackIndex)
    Local $iDamages = StudentAttacks_ResolveDamages($iAttackIndex)
    Local $iBoredom = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_BOREDOM])
    Local $iEtat = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ETAT])

    Local $aCandidates[0]
    If State_IsStudentActive($iAttacker) Then StudentAttacks_AppendTarget($aCandidates, $iAttacker)
    StudentAttacks_AppendAllOthers($aCandidates, $iAttacker)
    Local $aTargets[0]
    AttackTargetRoll_Pick($aCandidates, $STUDENT_ATTACK_TARGET_ROLL_PCT, $aTargets)

    StudentAttacks_HitTeacher($iAttacker, $iDamages)
    StudentAttacks_EnqueueStaggeredEffects($aTargets, $iEtat, $iBoredom)
EndFunc

; Enfile l'état et l'ennui de l'attaque pour chaque élève de $aTargets, dans leur
; ordre : élève par élève, $SEQUENCED_STEP_MS d'écart (règle générale #878, file
; unique depuis #972).
Func StudentAttacks_EnqueueStaggeredEffects(ByRef $aTargets, $iEtat, $iBoredom)
    Skills_BeginSequencedBatch()
    For $j = 0 To UBound($aTargets) - 1
        Local $iCadenceMs = Skills_GetSequencedBatchCadence($j)
        If $iEtat >= 0 Then
            Skills_EnqueueSequencedState($iEtat, $aTargets[$j], $iCadenceMs)
            ; L'ennui de l'élève tombe avec son état, pas un pas plus tard.
            $iCadenceMs = 0
        EndIf
        Skills_EnqueueSequencedBoredomGain($aTargets[$j], $iBoredom, $iCadenceMs)
    Next
EndFunc

; Calomnie (US #1061) : le lanceur calomnie une AUTRE table que la sienne, tirée au
; hasard parmi celles où un élève est disponible, et tous ses élèves sont touchés.
; Sans autre table, il se rabat sur la sienne : ses voisins de table encaissent,
; lui jamais (AttackTablePick_Pick).
;
; Même étalement que Concert privé : le tirage et les dégâts au prof restent
; synchrones, les états tombent élève par élève, de gauche à droite.
Func StudentAttacks_HandleCalomnie($iAttacker, $iAttackIndex)
    Local $iDamages = StudentAttacks_ResolveDamages($iAttackIndex)
    Local $iBoredom = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_BOREDOM])
    Local $iEtat = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ETAT])

    Local $aSeats[0]
    Local $aSeatTables[0]
    StudentAttacks_BuildClassTables($aSeats, $aSeatTables)
    Local $aTargets[0]
    AttackTablePick_Pick($aSeats, $aSeatTables, $iAttacker, $aTargets)

    StudentAttacks_HitTeacher($iAttacker, $iDamages)
    StudentAttacks_EnqueueStaggeredEffects($aTargets, $iEtat, $iBoredom)
EndFunc

; La classe à plat, table par table, pour AttackTablePick_Pick : chaque élève
; disponible et l'identifiant de sa table. Une table est lue d'un bloc par
; Skills_GetContiguousTableStudents (de gauche à droite) depuis le premier de ses
; élèves rencontré ; ses voisins de table sont alors marqués, pour ne pas la relire.
Func StudentAttacks_BuildClassTables(ByRef $aSeats, ByRef $aSeatTables)
    ReDim $aSeats[0]
    ReDim $aSeatTables[0]
    Local $iStudentCount = UBound($g_aStudents)
    If $iStudentCount = 0 Then Return

    Local $aSeated[$iStudentCount]
    Local $aTable[0]
    Local $iTableId = 0
    For $i = 0 To $iStudentCount - 1
        If $aSeated[$i] Then ContinueLoop
        If Not State_IsStudentActive($i) Then ContinueLoop

        Skills_GetContiguousTableStudents($i, $aTable)
        For $j = 0 To UBound($aTable) - 1
            $aSeated[$aTable[$j]] = True
            Local $iSeat = UBound($aSeats)
            ReDim $aSeats[$iSeat + 1]
            ReDim $aSeatTables[$iSeat + 1]
            $aSeats[$iSeat] = $aTable[$j]
            $aSeatTables[$iSeat] = $iTableId
        Next
        $iTableId += 1
    Next
EndFunc

; Malaise vagal (US #1059) : le lanceur tombe KO ; chaque autre élève actif a
; $STUDENT_ATTACK_TARGET_ROLL_PCT % de chance de gagner Mort de rire (1) ou
; Dissipé (2), tiré à pile ou face -- au moins un d'entre eux (AttackTargetRoll_Pick).
;
; Même étalement que ci-dessus : le KO du lanceur ouvre le lot, à la résolution de
; la partition comme avant, et ses camarades le suivent $SEQUENCED_STEP_MS après
; l'autre. Les tirages, eux, sont faits ici, à l'enfilage.
Func StudentAttacks_HandleMalaiseVagal($iAttacker, $iAttackIndex)
    Local $iDamages = StudentAttacks_ResolveDamages($iAttackIndex)
    StudentAttacks_HitTeacher($iAttacker, $iDamages)

    Local $aCandidates[0]
    StudentAttacks_AppendAllOthers($aCandidates, $iAttacker)
    Local $aTargets[0]
    AttackTargetRoll_Pick($aCandidates, $STUDENT_ATTACK_TARGET_ROLL_PCT, $aTargets)

    Skills_BeginSequencedBatch()
    Skills_EnqueueSequencedState($STUDENT_ETAT_ID_KO, $iAttacker, Skills_GetSequencedBatchCadence(0))
    For $j = 0 To UBound($aTargets) - 1
        Skills_EnqueueSequencedState(Random(1, 2, 1), $aTargets[$j], Skills_GetSequencedBatchCadence($j + 1))
    Next
EndFunc

; Rupture : cherche un élève "amoureux" (état 13) et lui applique Coeur brisé (état 14).
Func StudentAttacks_HandleRupture($iAttacker, $iAttackIndex)
    Local $iLoved = StudentAttacks_FindStudentWithEtat($STUDENT_ATTACK_ETAT_IN_LOVE)
    If $iLoved < 0 Then Return
    StudentAttacks_HitTeacher($iAttacker, StudentAttacks_ResolveDamages($iAttackIndex))
    State_AddActiveState($iLoved, 14, $iAttacker)
EndFunc

; Sale Chouchou : applique état 6 (KO) au chouchou (état 19) + dégâts.
Func StudentAttacks_HandleSaleChouchou($iAttacker, $iAttackIndex)
    Local $iChouchou = StudentAttacks_FindStudentWithEtat($STUDENT_ETAT_ID_FAVORITE)
    If $iChouchou < 0 Then Return
    Local $iDamages = StudentAttacks_ResolveDamages($iAttackIndex)
    StudentAttacks_HitTeacher($iAttacker, $iDamages)
    Local $iEtat = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ETAT])
    If $iEtat >= 0 Then State_AddActiveState($iChouchou, $iEtat, $iAttacker)
EndFunc

; Tornade : tous les élèves changent de place. Shuffle des positions de table.
Func StudentAttacks_HandleTornado($iAttacker, $iAttackIndex)
    Local $aActive[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then ContinueLoop
        ReDim $aActive[UBound($aActive) + 1]
        $aActive[UBound($aActive) - 1] = $i
    Next
    If UBound($aActive) < 2 Then Return

    StudentAttacks_HitTeacher($iAttacker, StudentAttacks_ResolveDamages($iAttackIndex))
    For $iLoop = UBound($aActive) - 1 To 1 Step -1
        Local $iSwap = Random(0, $iLoop, 1)
        If $iSwap = $iLoop Then ContinueLoop
        Scene_SwapStudentsTables($aActive[$iLoop], $aActive[$iSwap])
    Next
EndFunc

; Clonage : applique l'état Clone (id 11) à l'attaquant.
Func StudentAttacks_HandleClone($iAttacker, $iAttackIndex)
    StudentAttacks_HitTeacher($iAttacker, StudentAttacks_ResolveDamages($iAttackIndex))
    State_AddActiveState($iAttacker, 11, $iAttacker)
EndFunc

; Supersonique : applique l'état Accélération (id 4) à l'attaquant.
Func StudentAttacks_HandleSupersonic($iAttacker, $iAttackIndex)
    StudentAttacks_HitTeacher($iAttacker, StudentAttacks_ResolveDamages($iAttackIndex))
    State_AddActiveState($iAttacker, 4, $iAttacker)
EndFunc

Func StudentAttacks_ShowPopup($iAttacker, $sName, $iBgColor = $STUDENT_ATTACK_POPUP_BG, $iMs = $STUDENT_ATTACK_POPUP_DURATION_MS)
    $g_iAttackPopupAttacker = $iAttacker
    $g_sAttackPopupName = $sName
    $g_iAttackPopupBgColor = $iBgColor
    $g_iAttackPopupRemainingMs = $iMs
EndFunc

Func StudentAttacks_QueueTurn()
    $g_iPendingStudentTurns += 1
EndFunc

; Vrai tant que le tour des élèves n'est pas entièrement résolu : une attaque
; reste en file, ou ses animations (perte de HP/ennui) sont encore en cours. Sert
; à différer le tirage du pool de skills du tour suivant jusqu'après le tour des
; élèves (#448).
Func StudentAttacks_IsTurnPending()
    If $g_iPendingStudentTurns > 0 Then Return True
    If UBound($g_aForcedStudentAttacks) > 0 Then Return True
    Return StudentAttacks_HasPendingAnimations()
EndFunc

; Impose une attaque a un eleve : elle partira avant l'action normale du tour.
Func StudentAttacks_QueueForcedAttack($iAttacker, $iAttackId)
    Local $iRow = UBound($g_aForcedStudentAttacks)
    ReDim $g_aForcedStudentAttacks[$iRow + 1][2]
    $g_aForcedStudentAttacks[$iRow][0] = Int($iAttacker)
    $g_aForcedStudentAttacks[$iRow][1] = Int($iAttackId)
EndFunc

Func StudentAttacks_ClearForcedAttacks()
    ReDim $g_aForcedStudentAttacks[0][2]
EndFunc

; Arrivee en classe (issue #1199) : la file des tours d'eleves et des attaques
; imposees est videe sans rien jouer. Un cours fini avant que les eleves aient
; joue leurs tours (sablier force a 0) ne les laisse pas reprendre au cours
; suivant : ils visaient la classe qui s'en va.
Func StudentAttacks_ClearPendingTurns()
    $g_iPendingStudentTurns = 0
    StudentAttacks_ClearForcedAttacks()
    StudentAttacks_ResetPopup()
EndFunc

; Sort de la file la prochaine attaque imposee encore jouable : celles d'un eleve
; qui n'est plus la, ou d'une attaque inconnue, sont perdues. Vrai si une attaque
; est a jouer ($iAttackIndex : index de $g_aStudentAttacks).
Func StudentAttacks_PopForcedAttack(ByRef $iAttacker, ByRef $iAttackIndex)
    While UBound($g_aForcedStudentAttacks) > 0
        $iAttacker = Int($g_aForcedStudentAttacks[0][0])
        $iAttackIndex = StudentAttacks_GetIndexById(Int($g_aForcedStudentAttacks[0][1]))

        Local $iLast = UBound($g_aForcedStudentAttacks) - 1
        For $i = 0 To $iLast - 1
            $g_aForcedStudentAttacks[$i][0] = $g_aForcedStudentAttacks[$i + 1][0]
            $g_aForcedStudentAttacks[$i][1] = $g_aForcedStudentAttacks[$i + 1][1]
        Next
        ReDim $g_aForcedStudentAttacks[$iLast][2]

        If $iAttackIndex < 0 Or Not Scene_IsSchool() Then ContinueLoop
        If Not State_IsStudentActive($iAttacker) Then ContinueLoop
        Return True
    WEnd
    Return False
EndFunc

; Une attaque ne peut se déclencher que lorsque l'action du prof est ENTIEREMENT
; jouée : sa mise en scène finie (James revenu à sa place) et les animations de
; perte de HP/ennui des élèves attaqués retombées. Ce verrou retient aussi le
; changement de tour différé (Scene_UpdatePendingTurnAdvance) et le tirage de la
; main du tour suivant.
Func StudentAttacks_HasPendingAnimations()
    ; REGLE GENERALE (issue #920) : les eleves ne ripostent qu'une fois JAMES
    ; REVENU A SA PLACE. Sa mise en scene de lancer de skill ne se solde
    ; (SkillCast_OnEnd) qu'au retour au tableau : tant qu'elle tourne, la phase
    ; attend, quel que soit le skill. Sans cette garde la riposte partait pendant
    ; le trajet retour -- flagrant sur les mises en scene ou James descend dans la
    ; classe (« Un peu de sérieux ! » #916, « Pichenette éducative » #918), ou ce
    ; retour dure plusieurs secondes.
    ; La cinematique est testee EN PLUS du drapeau : celui-ci peut survivre a une
    ; cinematique ecrasee par une autre, dont le callback de fin n'a jamais tourne
    ; (cas solde paresseusement par SkillCast_TryStart). Sans ce garde-fou, un
    ; drapeau reste leve figerait tout le tour, pas seulement le prochain lancer.
    If SkillCast_IsActive() And TeacherCutscene_IsActive() Then Return True
    ; Mise en scene de l'attaque precedente encore en cours (US #1006) : c'est
    ; elle qui porte l'application des degats, un second tour lance par-dessus
    ; la solderait a sa place et enchainerait deux ripostes en une.
    If StudentAttackAnim_IsActive() Then Return True
    If UBound($g_aStudentLossIcons) > 0 Then Return True
    If UBound($g_aStudentBoredomShiftIcons) > 0 Then Return True
    If UBound($g_aStudentPendingDefeatBoredomClears) > 0 Then Return True
    ; Attaque multi-cible sequencee de James encore en cours (#609) : les eleves
    ; ne ripostent qu'une fois toute la sequence resolue.
    If UBound($g_aPendingSequencedAttacks) > 0 Then Return True
    ; Retours de jeu encore en cours (issue #1137) : dans l'original, les logs
    ; passent un par un, la riposte attend donc la fin du dernier (coup, defaite
    ; et note gagnee, XP, etat pose).
    If GameFeedback_IsBusy() Then Return True
    ; « Au tableau ! » (US #912) : l'eleve appele regagne sa chaise a pied, et ce
    ; retour-la survit a la cinematique de James (garde ci-dessus). Les eleves ne
    ; ripostent qu'une fois qu'il est rassis -- sinon la riposte part pendant
    ; qu'il traverse encore la classe.
    If SkillScore_IsStudentWalkPending() Then Return True
    Return False
EndFunc

Func StudentAttacks_DispatchPendingTurn()
    If $g_iPendingStudentTurns <= 0 And UBound($g_aForcedStudentAttacks) = 0 Then Return
    If StudentAttacks_HasPendingAnimations() Then Return
    ; Animations coupees (US #1075) : sans mise en scene, l'attaque suivante
    ; partirait des la frame d'apres et ecraserait la bulle du nom de celle-ci.
    ; Chaque bulle reste donc affichee jusqu'au bout.
    If Anim_IsDisabled() And StudentAttacks_IsPopupShown() Then Return
    If $g_tScene[$SCENE_PROF_HP] <= 0 Then
        $g_iPendingStudentTurns = 0
        StudentAttacks_ClearForcedAttacks()
        Return
    EndIf

    ; Une attaque imposee par un etat passe avant l'action du tour (issue #1196),
    ; et seule : l'action du tour attendra la fin de sa mise en scene.
    Local $iAttacker = -1
    Local $iAttackIndex = -1
    If StudentAttacks_PopForcedAttack($iAttacker, $iAttackIndex) Then
        StudentAttacks_ApplyAttack($iAttacker, $iAttackIndex)
        Return
    EndIf

    If $g_iPendingStudentTurns <= 0 Then Return
    $g_iPendingStudentTurns -= 1
    StudentAttacks_ProcessTurn()
EndFunc

; Fermeture du jeu (issue #575) : resout instantanement les tours des eleves
; encore en file, sans attendre les animations qui sequencent normalement la
; phase (StudentAttacks_DispatchPendingTurn ne traite qu'un tour par frame).
; Une attaque peut faire tomber James a 0 HP et declencher la crise de nerfs :
; sa cinematique est fast-forwardee comme le reste de la fermeture (#571)
; avant de poursuivre.
Func StudentAttacks_FlushPendingTurnsForShutdown()
    Local $iAttacker = -1
    Local $iAttackIndex = -1
    While $g_iPendingStudentTurns > 0 Or UBound($g_aForcedStudentAttacks) > 0
        If $g_tScene[$SCENE_PROF_HP] <= 0 Then
            $g_iPendingStudentTurns = 0
            StudentAttacks_ClearForcedAttacks()
            ExitLoop
        EndIf
        ; Meme ordre qu'en jeu : les attaques imposees par un etat d'abord.
        If StudentAttacks_PopForcedAttack($iAttacker, $iAttackIndex) Then
            StudentAttacks_ApplyAttack($iAttacker, $iAttackIndex)
        ElseIf $g_iPendingStudentTurns > 0 Then
            $g_iPendingStudentTurns -= 1
            StudentAttacks_ProcessTurn()
        Else
            ExitLoop
        EndIf
        ; La mise en scene de l'attaque (US #1006) est fast-forwardee comme la
        ; cinematique : ses degats sont appliques sur-le-champ, sinon l'attaque
        ; partirait a la fermeture sans jamais avoir d'effet.
        StudentAttackAnim_SkipToEnd()
        TeacherCutscene_SkipToEnd()
        ; Etats etales par la file sequencee (US #1059) : poses avant le tour
        ; suivant, sinon le lanceur KO de « Malaise vagal » rejouerait.
        Skills_FlushPendingSequencedAttacks()
    WEnd
EndFunc

Func StudentAttacks_UpdatePopup()
    If $g_iAttackPopupRemainingMs <= 0 Then Return
    $g_iAttackPopupRemainingMs -= Int($g_tEngine[$ENGINE_DELTA_MS])
    If $g_iAttackPopupRemainingMs <= 0 Then
        $g_iAttackPopupAttacker = -1
        $g_sAttackPopupName = ""
        $g_iAttackPopupRemainingMs = 0
    EndIf
EndFunc

; Vrai tant que la popup du nom de l'attaque est a l'ecran : animations coupees,
; la riposte suivante attend qu'elle s'efface (StudentAttacks_DispatchPendingTurn).
Func StudentAttacks_IsPopupShown()
    Return ($g_iAttackPopupRemainingMs > 0)
EndFunc

; Efface immediatement la popup d'attaque (issue #577). Appelee au changement de
; scene : sinon le minuteur, mis a jour uniquement en classe, gele et la popup
; ressurgit au retour en cours.
Func StudentAttacks_ResetPopup()
    $g_iAttackPopupAttacker = -1
    $g_sAttackPopupName = ""
    $g_iAttackPopupRemainingMs = 0
EndFunc

Func StudentAttacks_DrawPopupOverlay($hGraphics)
    If $g_iAttackPopupRemainingMs <= 0 Then Return
    If $g_iAttackPopupAttacker < 0 Or $g_iAttackPopupAttacker >= UBound($g_aStudents) Then Return
    If Int($g_aStudents[$g_iAttackPopupAttacker][$STUDENT_HP]) <= 0 Then Return

    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$g_iAttackPopupAttacker][$STUDENT_WORLD_X])
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$g_iAttackPopupAttacker][$STUDENT_WORLD_Y])
    Local $iAnchorX = $iScreenX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2))
    Local $iAnchorY = $iScreenY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP) - 4
    ; Meme popup au meme endroit : son calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sKey = $g_sAttackPopupName & "|" & $iAnchorX & "|" & $iAnchorY & "|" & $g_iAttackPopupBgColor
    If PopupAnim_ReuseLayer($hGraphics, "student_attack", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "student_attack")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $g_sAttackPopupName, $g_iAttackPopupBgColor, True, $COLOR_WHITE, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, $STUDENT_ATTACK_POPUP_BELOW_EXTRA_Y)
    PopupAnim_EndLayer($hGraphics, "student_attack", False, $sKey)
EndFunc

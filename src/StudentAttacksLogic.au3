#include-once
#include "StudentAttacksDb.au3"
#include "StudentAttackRules.au3"
#include "StudentTurn.au3"

; Duree pendant laquelle le nom de l'attaque retient la suite du tour.
Global Const $STUDENT_ATTACK_POPUP_DURATION_MS = 2000
Global $g_iAttackPopupAttacker = -1
Global $g_sAttackPopupName = ""
Global $g_iAttackPopupRemainingMs = 0
; Fond de la bulle (s.event(data.name, 0xDD2100) de l'original, Manager.hx
; l. 8150) : le rouge du nom d'attaque par defaut, une autre couleur pour
; l'annonce d'un eleve recu (issue #1187). Borne a la valeur 0,5 au dessin.
Global Const $STUDENT_ATTACK_POPUP_BG = 0xFFDD2100
Global $g_iAttackPopupBgColor = $STUDENT_ATTACK_POPUP_BG
; La bulle elle-meme vit le temps d'Iso.event (1200 ms + 50 par caractere), puis
; part dans son fondu (issue #1309). Tampon : SpeechBubble_Submit.
Global $g_hAttackPopupBubbleTimer = 0
Global $g_iAttackPopupBubbleMs = 0
Global $g_iAttackPopupStamp = 0
Global $g_iPendingStudentTurns = 0
; Attaques imposees a un eleve, jouees AVANT l'action normale du tour. Une ligne
; = (eleve, id d'attaque). Servies une par une comme les tours en file :
;   - « Enragé » lance Rage au tour suivant (issue #1196) ;
;   - un Clone rejoue l'attaque de l'eleve qu'il copie, juste apres lui (issue
;     #1214 ; Solver 4779, l. 4739).
Global $g_aForcedStudentAttacks[0][2]
; Actions EN PLUS que joue un eleve dans le tour (Supersonique : deux de plus,
; effet « .4 » de l'original). Une case = un eleve, servies apres les attaques
; imposees.
Global $g_aStudentExtraActions[0]

; Cible d'une attaque qui ne vise aucun eleve (James, ou personne).
Global Const $SATK_NO_VICTIM = -1
; Victime a tirer au lancement : outil de debug, qui lance une attaque sans
; passer par le tirage (DebugAttackPicker).
Global Const $SATK_VICTIM_DRAW = -2
; Portee de « le plus proche » : on elargit l'anneau de 1 a 5 (St 4852).
Global Const $SATK_CLOSEST_MAX_RING = 5
; Portee des « autour de » de l'Aura de débilité et du Gaz hilarant.
Global Const $SATK_AREA_DISTANCE = 2
; « Passe un truc » vise un eleve quelconque une fois sur trois.
Global Const $SATK_PASS_OBJECT_ANY_SIDES = 3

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
    Local $iVictim = $SATK_NO_VICTIM
    If Not StudentTurn_TryUltima($iAttacker, $iAttackIndex, $iVictim) Then
        If Not StudentTurn_TryPassObject($iAttacker, $iAttackIndex, $iVictim) Then
            If Not StudentTurn_PickAction($iAttacker, $iAttackIndex, $iVictim) Then Return
        EndIf
    EndIf
    StudentAttacks_Launch($iAttacker, $iAttackIndex, $iVictim)
EndFunc

;--- Choix de l'attaque et de sa cible (St, methode 4852) ---------------------

; Engage l'attaque choisie : elle devient la derniere jouee, l'eleve prend sa
; recharge, puis sa cible est tiree. False si elle n'a pas de cible : l'eleve ne
; fait alors rien, mais garde la recharge -- comme l'original, qui la pose
; avant de chercher la cible.
Func StudentAttacks_CommitChoice($iStudent, $iAttackIndex, ByRef $iVictim)
    $g_aStudents[$iStudent][$STUDENT_LAST_ATTACK] = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ID])
    $g_aStudents[$iStudent][$STUDENT_ATTACK_COOLDOWN] = StudentAttackRules_NextCooldown( _
            $g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_COOLDOWN], $g_aStudents[$iStudent][$STUDENT_ATTACK_COOLDOWN])
    Return StudentAttacks_PickTarget($iStudent, $iAttackIndex, $iVictim)
EndFunc

; La cible de l'attaque, selon sa colonne `target` :
;   teacher            aucun eleve ;
;   self               le lanceur ;
;   any_active         un autre eleve actif ;
;   any_active_calm    un autre eleve actif et non hostile (Calomnie) ;
;   any                un autre eleve present, actif ou non ;
;   closest            le plus proche des autres eleves actifs : anneau de
;                      distance 1, puis 2... jusqu'a 5 ;
;   closest_other_sex  idem, main levee admise et de l'autre sexe ;
;   pass_object        une fois sur trois un eleve actif quelconque, sinon le
;                      plus proche (main levee admise) ;
;   neighbour          un voisin actif ;
;   neighbour_any      un voisin present, actif ou non ;
;   lover              l'amoureux du lanceur.
; Parmi les candidats, on tire au hasard un eleve qui n'a pas deja l'etat de la
; colonne `target_not_etat` (Data, methode 4721). False si aucun ne convient.
Func StudentAttacks_PickTarget($iStudent, $iAttackIndex, ByRef $iVictim)
    $iVictim = $SATK_NO_VICTIM
    Local $aCandidates[0]
    Switch StringLower(StringStripWS(String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_TARGET]), 3))
        Case "teacher"
            Return True
        Case "self"
            StudentAttacks_AppendTarget($aCandidates, $iStudent)
        Case "any_active"
            StudentAttacks_CollectOthers($iStudent, $aCandidates, "active")
        Case "any_active_calm"
            StudentAttacks_CollectOthers($iStudent, $aCandidates, "active_calm")
        Case "any"
            StudentAttacks_CollectOthers($iStudent, $aCandidates, "present")
        Case "closest"
            StudentAttacks_CollectClosest($iStudent, $aCandidates, "active")
        Case "closest_other_sex"
            StudentAttacks_CollectClosest($iStudent, $aCandidates, "other_sex")
        Case "pass_object"
            If Random(0, $SATK_PASS_OBJECT_ANY_SIDES - 1, 1) = 0 Then
                StudentAttacks_CollectOthers($iStudent, $aCandidates, "active_hand")
            Else
                StudentAttacks_CollectClosest($iStudent, $aCandidates, "active_hand")
            EndIf
        Case "neighbour"
            StudentAttacks_CollectWithin($iStudent, 1, $aCandidates, "active")
        Case "neighbour_any"
            StudentAttacks_CollectWithin($iStudent, 1, $aCandidates, "present")
        Case "lover"
            Local $iLover = StudentAttacks_GetLover($iStudent)
            If $iLover >= 0 Then StudentAttacks_AppendTarget($aCandidates, $iLover)
        Case Else
            Return True
    EndSwitch

    Local $iForbiddenEtat = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_TARGET_NOT_ETAT])
    While UBound($aCandidates) > 0
        Local $iPick = Random(0, UBound($aCandidates) - 1, 1)
        Local $iCandidate = $aCandidates[$iPick]
        If $iForbiddenEtat < 0 Or Not State_StudentHasEtat($iCandidate, $iForbiddenEtat) Then
            $iVictim = $iCandidate
            Return True
        EndIf
        StudentTurn_RemoveAt($aCandidates, $iPick)
    WEnd
    Return False
EndFunc

; L'eleve passe-t-il le filtre de cible ?
;   present      present et pas battu, actif ou non ;
;   active       actif, main levee exclue ;
;   active_hand  actif, main levee admise ;
;   active_calm  actif et non hostile ;
;   other_sex    actif, main levee admise, de l'autre sexe que $iFrom.
Func StudentAttacks_MatchesFilter($iCandidate, $sFilter, $iFrom)
    Switch $sFilter
        Case "present"
            Return State_IsStudentActive($iCandidate)
        Case "active"
            Return StudentAttacks_IsActive($iCandidate)
        Case "active_hand"
            Return StudentAttacks_IsActive($iCandidate, True)
        Case "active_calm"
            Return StudentAttacks_IsActive($iCandidate) And Not StudentTurn_IsHostile($iCandidate)
        Case "other_sex"
            If Not StudentAttacks_IsActive($iCandidate, True) Then Return False
            Return (Int($g_aStudents[$iCandidate][$STUDENT_SEX]) <> Int($g_aStudents[$iFrom][$STUDENT_SEX]))
    EndSwitch
    Return False
EndFunc

; Tous les autres eleves qui passent le filtre.
Func StudentAttacks_CollectOthers($iStudent, ByRef $aOut, $sFilter)
    ReDim $aOut[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iStudent Then ContinueLoop
        If Not StudentAttacks_MatchesFilter($i, $sFilter, $iStudent) Then ContinueLoop
        StudentAttacks_AppendTarget($aOut, $i)
    Next
EndFunc

; Les autres eleves a $iDist au plus (rangs et colonnes ordinaux) qui passent le
; filtre.
Func StudentAttacks_CollectWithin($iStudent, $iDist, ByRef $aOut, $sFilter)
    ReDim $aOut[0]
    Local $aNear = State_GetStudentsWithinDistance($iStudent, $iDist)
    For $i = 0 To UBound($aNear) - 1
        If Not StudentAttacks_MatchesFilter($aNear[$i], $sFilter, $iStudent) Then ContinueLoop
        StudentAttacks_AppendTarget($aOut, $aNear[$i])
    Next
EndFunc

; Le premier anneau de voisinage, de distance 1 a 5, ou un eleve passe le filtre.
Func StudentAttacks_CollectClosest($iStudent, ByRef $aOut, $sFilter)
    For $iRing = 1 To $SATK_CLOSEST_MAX_RING
        StudentAttacks_CollectWithin($iStudent, $iRing, $aOut, $sFilter)
        If UBound($aOut) > 0 Then Return
    Next
EndFunc

Func StudentAttacks_AppendTarget(ByRef $aArr, $iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    For $i = 0 To UBound($aArr) - 1
        If $aArr[$i] = $iStudent Then Return
    Next
    ReDim $aArr[UBound($aArr) + 1]
    $aArr[UBound($aArr) - 1] = $iStudent
EndFunc

;--- Lancement ----------------------------------------------------------------

; L'eleve lance l'attaque engagee : son compteur d'initiative repart du debut, et
; chacun de ses clones actifs rejouera la meme attaque juste apres lui (Solver
; 4779, fin de la methode), avec sa propre cible.
Func StudentAttacks_Launch($iAttacker, $iAttackIndex, $iVictim)
    $g_aStudents[$iAttacker][$STUDENT_INITIATIVE] = $STR_INITIATIVE_START
    StudentAttacks_QueueCloneReplays($iAttacker, Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ID]))
    StudentAttacks_ApplyAttack($iAttacker, $iAttackIndex, $iVictim)
EndFunc

; Les clones de $iSource : les eleves dont l'etat Clone a $iSource pour source.
Func StudentAttacks_QueueCloneReplays($iSource, $iAttackId)
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iSource Then ContinueLoop
        If Not State_StudentHasEtat($i, $SATK_ETAT_CLONE) Then ContinueLoop
        If State_GetActiveStateSourceId($i, $SATK_ETAT_CLONE) <> $iSource Then ContinueLoop
        StudentAttacks_QueueForcedAttack($i, $iAttackId)
    Next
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
;
; $iVictim : la cible tiree au choix de l'attaque (StudentAttacks_PickTarget).
; $SATK_VICTIM_DRAW : la tirer ici, sans condition (outil de debug).
Func StudentAttacks_ApplyAttack($iAttacker, $iAttackIndex, $iVictim = $SATK_VICTIM_DRAW)
    If $iAttackIndex < 0 Or $iAttackIndex >= UBound($g_aStudentAttacks) Then Return
    If $iVictim = $SATK_VICTIM_DRAW Then StudentAttacks_PickTarget($iAttacker, $iAttackIndex, $iVictim)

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
            ; sa cible, tirée au choix de l'attaque.
            ;
            ; Même raison : sa mise en scène est déjà complète, projectile compris.
            ; Comme toute attaque a 0 degat, elle frappe James pour 1 si l'eleve est
            ; Enervé (Solver 4779, l. 2850).
            ClassroomObject_TryThrow($iAttacker, $iVictim)
            StudentAttacks_HitTeacher($iAttacker, StudentAttacks_ResolveDamages($iAttackIndex))
            Return
    EndSwitch

    StudentAttackAnim_Start($iAttacker, $iAttackIndex, $sLogicKey, $iVictim)
EndFunc

;--- Effets (Solver, methode 4779) --------------------------------------------

; Applique les conséquences de l'attaque : dégâts, ennui, états. Appelée par le
; verbe $SKS_RESOLVE de la partition, jamais directement par le tour des élèves.
;
; La clé logique est rejouée ici et non à l'armement : les gestionnaires scriptés
; ci-dessous posent eux aussi des effets, ils doivent donc tomber au même moment
; que les effets simples -- après la mise en scène, pas avant.
;
; $iVictim : la cible tiree au choix de l'attaque. Elle a pu quitter la classe
; pendant la mise en scene : l'effet qui la vise est alors perdu.
Func StudentAttacks_ResolveEffects($iAttacker, $iAttackIndex, $sLogicKey, $iVictim = $SATK_NO_VICTIM)
    If $iAttackIndex < 0 Or $iAttackIndex >= UBound($g_aStudentAttacks) Then Return
    If $iVictim >= 0 And Not State_IsStudentActive($iVictim) Then $iVictim = $SATK_NO_VICTIM

    Local $iDamages = StudentAttacks_ResolveDamages($iAttackIndex)
    Switch $sLogicKey
        Case "attack_punaises"
            StudentAttacks_HandlePunaises($iAttacker, $iAttackIndex, $iVictim)
        Case "attack_odeur_deplaisante"
            StudentAttacks_HandleOdeurDeplaisante($iAttacker)
        Case "attack_tu_m_expliques"
            StudentAttacks_HandleTuMExpliques($iAttacker, $iAttackIndex, $iVictim)
        Case "attack_redoublants"
            StudentAttacks_HandleRedoublants()
            ; Le coup de l'attaque, lui, vaut 0 (Enervé : 1) : il n'est pas joue
            ; dans l'original (Solver 4779, l. 1381).
            Return
        Case "attack_rupture"
            StudentAttacks_HandleRupture($iAttacker, $iVictim)
        Case "attack_coup_de_foudre"
            StudentAttacks_HandleCoupDeFoudre($iAttacker, $iVictim)
        Case "attack_clone"
            If $iVictim >= 0 Then State_AddActiveState($iAttacker, $SATK_ETAT_CLONE, $iVictim)
        Case "attack_prendre_exemple"
            StudentAttacks_HandlePrendreExemple($iAttacker, $iVictim)
        Case "attack_papote"
            StudentAttacks_HandlePapote($iAttacker, $iVictim)
        Case "attack_nuage_gazeux"
            StudentAttacks_HandleNuageGazeux($iAttacker)
        Case "attack_concert"
            StudentAttacks_HandleConcert()
        Case "attack_aura_debilite"
            StudentAttacks_HandleAuraDebilite($iAttacker)
        Case "attack_sale_chouchou"
            Local $iPet = StudentAttacks_FindPet()
            If $iPet >= 0 Then StudentAttacks_KnockOut($iPet)
        Case "attack_tornado"
            StudentAttacks_HandleTornado()
        Case "attack_supersonic"
            ; Deux actions en plus dans le tour, et pas de coup : l'original
            ; n'en joue pas pour cette attaque (Solver 4779, l. 4348).
            StudentAttacks_QueueExtraAction($iAttacker)
            StudentAttacks_QueueExtraAction($iAttacker)
            Return
        Case "attack_odeurs_cantine"
            StudentAttacks_HandleOdeursCantine()
        Case "attack_calomnie"
            StudentAttacks_HandleCalomnie($iVictim)
        Case "attack_morphee"
            Scene_LoseCourseTurns(2)
        Case "attack_ko"
            ; Lancé de voisin : le coup, puis le KO du voisin (l. 4667).
            StudentAttacks_HitTeacher($iAttacker, $iDamages)
            If $iVictim >= 0 Then StudentAttacks_KnockOut($iVictim)
            Return
        Case "malaise_vagal"
            StudentAttacks_HandleMalaiseVagal($iAttacker)
        Case "attack_gaz_hilarant"
            StudentAttacks_HandleGazHilarant($iVictim)
        Case Else
            StudentAttacks_ApplySimpleEffects($iAttacker, $iAttackIndex, $iVictim)
    EndSwitch

    StudentAttacks_HitTeacher($iAttacker, $iDamages)
EndFunc

; Attaque simple : l'etat de l'attaque, puis son ennui, sur sa cible (le lanceur
; pour une attaque « sur soi »). Le coup sur James suit (ResolveEffects).
Func StudentAttacks_ApplySimpleEffects($iAttacker, $iAttackIndex, $iVictim)
    If $iVictim < 0 Then Return
    Local $iEtat = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ETAT])
    Local $iBoredom = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_BOREDOM])
    If $iEtat = $SATK_ETAT_KO Then
        StudentAttacks_KnockOut($iVictim)
    ElseIf $iEtat >= 0 Then
        State_AddActiveState($iVictim, $iEtat, $iAttacker)
    EndIf
    If $iBoredom > 0 Then Student_ApplyBoredomDelta($iVictim, $iBoredom)
EndFunc

; KO pose par une attaque (St, methode 4812) : rien s'il l'est deja ; sinon il
; perd aussi Endormi, Mort de rire, Tétanisé et Discute.
Func StudentAttacks_KnockOut($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not State_IsStudentActive($iStudent) Then Return
    If State_StudentHasEtat($iStudent, $SATK_ETAT_KO) Then Return
    State_AddActiveState($iStudent, $SATK_ETAT_KO)
    Local $aCleared[4] = [$SATK_ETAT_ASLEEP, $SATK_ETAT_LAUGHING, $SATK_ETAT_TETANIZED, $SATK_ETAT_CHATTING]
    For $i = 0 To UBound($aCleared) - 1
        If State_StudentHasEtat($iStudent, $aCleared[$i]) Then State_RemoveActiveState($iStudent, $aCleared[$i])
    Next
EndFunc

; {life} donnes a un eleve par une attaque (St, methode 4810). $iAmount suit la
; convention de l'original : negatif, l'eleve REGAGNE des {life} ; positif, il en
; perd. Ses etats y jouent dans l'ordre ou il les porte (Débile, Largué). Une
; perte passe d'abord par l'ennui ; un gain n'est pas plafonne.
Func StudentAttacks_GiveLife($iStudent, $iAmount)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not State_IsStudentActive($iStudent) Then Return

    Local $aEtats[0]
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID]) <> $iStudent Then ContinueLoop
        ReDim $aEtats[UBound($aEtats) + 1]
        $aEtats[UBound($aEtats) - 1] = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
    Next
    $iAmount = StudentAttackRules_ApplyReceiverStates(Int($iAmount), $aEtats)

    If $iAmount > 0 Then
        Local $iBoredom = Int($g_aStudents[$iStudent][$STUDENT_BOREDOM])
        Local $iFromBoredom = ($iAmount > $iBoredom) ? $iBoredom : $iAmount
        Local $iFromLife = $iAmount - $iFromBoredom
        If $iFromBoredom > 0 Then Student_ApplyBoredomDelta($iStudent, -$iFromBoredom, $iFromLife)
        If $iFromLife > 0 Then Student_ApplyHpDelta($iStudent, -$iFromLife)
    ElseIf $iAmount < 0 Then
        Student_ApplyHpDelta($iStudent, -$iAmount, True)
    EndIf
EndFunc

; Punaises : l'autre eleve regagne des {life} selon le niveau de l'attaque.
Func StudentAttacks_HandlePunaises($iAttacker, $iAttackIndex, $iVictim)
    If $iVictim < 0 Then Return
    StudentAttacks_GiveLife($iVictim, StudentAttackRules_LifeGivenByLevel($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_LEVEL]))
EndFunc

; Odeur déplaisante : chaque voisin actif, une chance sur deux, regagne 1 {life}
; (St 4849 : 1 point pour cette attaque).
Func StudentAttacks_HandleOdeurDeplaisante($iAttacker)
    Local $aNear = State_GetStudentsWithinDistance($iAttacker, 1)
    Local $aTargets[0]
    For $i = 0 To UBound($aNear) - 1
        If Not StudentAttacks_IsActive($aNear[$i], True) Then ContinueLoop
        If Random(0, 1, 1) <> 0 Then ContinueLoop
        StudentAttacks_AppendTarget($aTargets, $aNear[$i])
    Next
    StudentAttacks_EnqueueStaggeredCall($aTargets, "StudentAttacks_SeqGiveLife", -1)
EndFunc

; Tu m'expliques ? : le voisin regagne des {life} selon le niveau de l'attaque
; (3), le lanceur en perd le tiers (1).
Func StudentAttacks_HandleTuMExpliques($iAttacker, $iAttackIndex, $iVictim)
    If $iVictim < 0 Then Return
    Local $iGiven = StudentAttackRules_LifeGivenByLevel($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_LEVEL])
    StudentAttacks_GiveLife($iVictim, $iGiven)
    StudentAttacks_GiveLife($iAttacker, -Int($iGiven / 3))
EndFunc

; Redoublants tourmenteurs : James perd la moitie de son self-control, arrondie
; en dessous, sans jet ni assistant etranger (Solver 4779, l. 1400).
Func StudentAttacks_HandleRedoublants()
    Local $iLoss = Floor(Int($g_tScene[$SCENE_PROF_HP]) / 2)
    If $iLoss <= 0 Then Return
    Scene_AdjustProfHp(-$iLoss, False, True)
EndFunc

; Rupture : si la cible est bien son amoureux, le lanceur perd Amoureux ; la
; cible le perd aussi et devient Coeur brisé.
Func StudentAttacks_HandleRupture($iAttacker, $iVictim)
    If $iVictim < 0 Then Return
    If StudentAttacks_GetLover($iAttacker) = $iVictim Then State_RemoveActiveState($iAttacker, $SATK_ETAT_IN_LOVE)
    State_RemoveActiveState($iVictim, $SATK_ETAT_IN_LOVE)
    State_AddActiveState($iVictim, $SATK_ETAT_HEARTBROKEN, $iAttacker)
EndFunc

; Coup de foudre : le lanceur et sa cible tombent amoureux l'un de l'autre (St,
; methode 4811 : chacun perd Coeur brisé, la cible perd l'amour qu'elle avait).
Func StudentAttacks_HandleCoupDeFoudre($iAttacker, $iVictim)
    If $iVictim < 0 Then Return
    StudentAttacks_FallInLove($iAttacker, $iVictim)
    If State_StudentHasEtat($iVictim, $SATK_ETAT_IN_LOVE) Then State_RemoveActiveState($iVictim, $SATK_ETAT_IN_LOVE)
    StudentAttacks_FallInLove($iVictim, $iAttacker)
EndFunc

Func StudentAttacks_FallInLove($iStudent, $iLover)
    If State_StudentHasEtat($iStudent, $SATK_ETAT_HEARTBROKEN) Then State_RemoveActiveState($iStudent, $SATK_ETAT_HEARTBROKEN)
    If State_StudentHasEtat($iStudent, $SATK_ETAT_IN_LOVE) Then
        State_SetActiveStateSourceId($iStudent, $SATK_ETAT_IN_LOVE, $iLover)
        Return
    EndIf
    State_AddActiveState($iStudent, $SATK_ETAT_IN_LOVE, $iLover)
EndFunc

; Prendre exemple (St, methode 4858) : le lanceur perd sa copie en cours, puis
; copie la cible si elle a un autre caractere que le sien -- sa table s'ajoute
; alors a la sienne tant que Copiage tient (StudentAttacks_GetStudentWeight).
Func StudentAttacks_HandlePrendreExemple($iAttacker, $iVictim)
    If State_StudentHasEtat($iAttacker, $SATK_ETAT_COPYING) Then State_RemoveActiveState($iAttacker, $SATK_ETAT_COPYING)
    If $iVictim < 0 Then Return
    If Int($g_aStudents[$iVictim][$STUDENT_CHARACTER_ID]) = Int($g_aStudents[$iAttacker][$STUDENT_CHARACTER_ID]) Then Return
    State_AddActiveState($iAttacker, $SATK_ETAT_COPYING, $iVictim)
EndFunc

; Papote : le lanceur (s'il ne discute pas deja) et son voisin discutent ensemble.
Func StudentAttacks_HandlePapote($iAttacker, $iVictim)
    If $iVictim < 0 Then Return
    If Not State_StudentHasEtat($iAttacker, $SATK_ETAT_CHATTING) Then State_AddActiveState($iAttacker, $SATK_ETAT_CHATTING, $iVictim)
    State_AddActiveState($iVictim, $SATK_ETAT_CHATTING, $iAttacker)
EndFunc

; Nuage gazeux : chaque voisin actif tombe KO.
Func StudentAttacks_HandleNuageGazeux($iAttacker)
    Local $aNear = State_GetStudentsWithinDistance($iAttacker, 1)
    Local $aTargets[0]
    For $i = 0 To UBound($aNear) - 1
        If StudentAttacks_IsActive($aNear[$i], True) Then StudentAttacks_AppendTarget($aTargets, $aNear[$i])
    Next
    StudentAttacks_EnqueueStaggeredCall($aTargets, "StudentAttacks_SeqKnockOut", 0)
EndFunc

; Concert privé : chaque eleve actif, lanceur compris, une chance sur deux,
; devient Dissipé s'il ne l'est pas deja.
Func StudentAttacks_HandleConcert()
    Local $aTargets[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Random(0, 1, 1) <> 0 Then ContinueLoop
        If State_StudentHasEtat($i, $SATK_ETAT_DISSIPATED) Then ContinueLoop
        If Not StudentAttacks_IsActive($i, True) Then ContinueLoop
        StudentAttacks_AppendTarget($aTargets, $i)
    Next
    StudentAttacks_EnqueueStaggeredStates($aTargets, $SATK_ETAT_DISSIPATED)
EndFunc

; Aura de débilité : 2 ou 3 eleves a distance 2 au plus deviennent Débiles.
Func StudentAttacks_HandleAuraDebilite($iAttacker)
    Local $iCount = 2 + Random(0, 1, 1)
    Local $aNear = State_GetStudentsWithinDistance($iAttacker, $SATK_AREA_DISTANCE)
    Local $aPool[0]
    For $i = 0 To UBound($aNear) - 1
        If State_IsStudentActive($aNear[$i]) Then StudentAttacks_AppendTarget($aPool, $aNear[$i])
    Next
    StudentAttackRules_TrimToCount($aPool, $iCount)
    Local $aTargets[0]
    For $i = 0 To UBound($aPool) - 1
        If Not StudentAttacks_IsActive($aPool[$i], True) Then ContinueLoop
        If State_StudentHasEtat($aPool[$i], $SATK_ETAT_DUMB) Then ContinueLoop
        StudentAttacks_AppendTarget($aTargets, $aPool[$i])
    Next
    StudentAttacks_EnqueueStaggeredStates($aTargets, $SATK_ETAT_DUMB)
EndFunc

; Tornade : chaque eleve actif part sur une place libre tiree au hasard ; celle
; qu'il quitte se libere. Plus de place libre : les suivants restent ou ils sont.
Func StudentAttacks_HandleTornado()
    Local $aFree[0]
    For $t = 0 To UBound($g_aTables) - 1
        If Int($g_aTables[$t][$TABLE_OCCUPANT]) >= 0 Then ContinueLoop
        ReDim $aFree[UBound($aFree) + 1]
        $aFree[UBound($aFree) - 1] = $t
    Next
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentAttacks_IsActive($i, True) Then ContinueLoop
        If UBound($aFree) = 0 Then ExitLoop
        Local $iOld = Scene_FindTableIndex($g_aStudents[$i][$STUDENT_ROW], $g_aStudents[$i][$STUDENT_COL])
        Local $iPick = Random(0, UBound($aFree) - 1, 1)
        Local $iTable = $aFree[$iPick]
        StudentTurn_RemoveAt($aFree, $iPick)
        If Scene_MoveStudentToTable($i, $iTable) And $iOld >= 0 Then
            ReDim $aFree[UBound($aFree) + 1]
            $aFree[UBound($aFree) - 1] = $iOld
        EndIf
    Next
EndFunc

; Odeurs de cantine : chaque eleve actif, lanceur compris, gagne 1 point d'ennui.
Func StudentAttacks_HandleOdeursCantine()
    Skills_BeginSequencedBatch()
    Local $iQueued = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentAttacks_IsActive($i, True) Then ContinueLoop
        Skills_EnqueueSequencedBoredomGain($i, 1, Skills_GetSequencedBatchCadence($iQueued))
        $iQueued += 1
    Next
EndFunc

; Calomnie : la cible et ses voisins de table deviennent hostiles, et Enervés
; s'ils ne le sont pas deja.
Func StudentAttacks_HandleCalomnie($iVictim)
    If $iVictim < 0 Then Return
    Local $aTable[0]
    Skills_GetContiguousTableStudents($iVictim, $aTable)
    StudentAttacks_AppendTarget($aTable, $iVictim)
    Local $aTargets[0]
    For $i = 0 To UBound($aTable) - 1
        If Not State_IsStudentActive($aTable[$i]) Then ContinueLoop
        StudentTurn_SetHostile($aTable[$i], True)
        If Not State_StudentHasEtat($aTable[$i], $SATK_ETAT_ANGRY) Then StudentAttacks_AppendTarget($aTargets, $aTable[$i])
    Next
    StudentAttacks_EnqueueStaggeredStates($aTargets, $SATK_ETAT_ANGRY)
EndFunc

; Malaise vagal : le lanceur tombe KO ; puis 2 ou 3 tirages parmi les autres
; eleves actifs, un meme eleve pouvant sortir deux fois : chacun prend Dissipé
; ou Mort de rire, a pile ou face, s'il ne l'a pas deja.
Func StudentAttacks_HandleMalaiseVagal($iAttacker)
    Local $iDraws = 2 + Random(0, 1, 1)
    Local $aPool[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iAttacker Then ContinueLoop
        If StudentAttacks_IsActive($i, True) Then StudentAttacks_AppendTarget($aPool, $i)
    Next

    Skills_BeginSequencedBatch()
    Skills_EnqueueSequencedEntry($SEQUENCED_KIND_CALL, 0, $iAttacker, 0, Skills_GetSequencedBatchCadence(0), -2, -1, "StudentAttacks_SeqKnockOut")
    If UBound($aPool) = 0 Then Return
    For $n = 1 To $iDraws
        Local $iStudent = $aPool[Random(0, UBound($aPool) - 1, 1)]
        Local $iEtat = (Random(0, 1, 1) = 0) ? $SATK_ETAT_DISSIPATED : $SATK_ETAT_LAUGHING
        If State_StudentHasEtat($iStudent, $iEtat) Then ContinueLoop
        Skills_EnqueueSequencedState($iEtat, $iStudent, Skills_GetSequencedBatchCadence($n))
    Next
EndFunc

; Gaz hilarant : autour de la cible, 3 ou 4 eleves actifs a distance 2 au plus
; perdent Boude, Endormi, Mort de rire et Tétanisé, puis prennent Mort de rire.
Func StudentAttacks_HandleGazHilarant($iVictim)
    If $iVictim < 0 Then Return
    Local $iCount = 3 + Random(0, 1, 1)
    Local $aPool[0]
    StudentAttacks_CollectWithin($iVictim, $SATK_AREA_DISTANCE, $aPool, "active_hand")
    StudentAttackRules_TrimToCount($aPool, $iCount)
    StudentAttacks_EnqueueStaggeredCall($aPool, "StudentAttacks_SeqLaughingGas", 0)
EndFunc

;--- Etalement eleve par eleve ------------------------------------------------
; Plusieurs eleves touches : un a la fois, $SEQUENCED_STEP_MS d'ecart, dans
; l'ordre de $aTargets (regle generale #878, file unique depuis #972). Le tirage
; et le coup sur James, eux, restent synchrones.

Func StudentAttacks_EnqueueStaggeredStates(ByRef $aTargets, $iEtat)
    Skills_BeginSequencedBatch()
    For $j = 0 To UBound($aTargets) - 1
        Skills_EnqueueSequencedState($iEtat, $aTargets[$j], Skills_GetSequencedBatchCadence($j))
    Next
EndFunc

Func StudentAttacks_EnqueueStaggeredCall(ByRef $aTargets, $sFunc, $iPayload)
    Skills_BeginSequencedBatch()
    For $j = 0 To UBound($aTargets) - 1
        Skills_EnqueueSequencedEntry($SEQUENCED_KIND_CALL, $iPayload, $aTargets[$j], 0, Skills_GetSequencedBatchCadence($j), -2, -1, $sFunc)
    Next
EndFunc

; Entrees de la file ($SEQUENCED_KIND_CALL), appelees par nom.
Func StudentAttacks_SeqGiveLife($iStudent, $iAmount)
    StudentAttacks_GiveLife($iStudent, $iAmount)
EndFunc

Func StudentAttacks_SeqKnockOut($iStudent, $iUnused = 0)
    #forceref $iUnused
    StudentAttacks_KnockOut($iStudent)
EndFunc

Func StudentAttacks_SeqLaughingGas($iStudent, $iUnused = 0)
    #forceref $iUnused
    If Not State_IsStudentActive($iStudent) Then Return
    Local $aCleared[4] = [$SATK_ETAT_SULKING, $SATK_ETAT_ASLEEP, $SATK_ETAT_LAUGHING, $SATK_ETAT_TETANIZED]
    For $i = 0 To UBound($aCleared) - 1
        If State_StudentHasEtat($iStudent, $aCleared[$i]) Then State_RemoveActiveState($iStudent, $aCleared[$i])
    Next
    State_AddActiveState($iStudent, $SATK_ETAT_LAUGHING)
EndFunc

;--- Coup sur James -----------------------------------------------------------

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
        Return
    EndIf
    $iDamages = HitRules_StudentDamage($iDamages, $iType)

    Local $iHpBefore = Int($g_tScene[$SCENE_PROF_HP])
    ; La crise de nerfs a HP 0 est declenchee par Scene_AdjustProfHp
    ; (check centralise, commun a toutes les sources de degats).
    Scene_AdjustProfHp(-$iDamages, False, True, $iType)
    ; « Contre attaque » retient le PREMIER coup qui blesse James depuis son
    ; action (Teacher, methode 4897 ; Solver, methode 4743 ; issue #1212) : un
    ; coup resiste ou nul ne compte pas et n'efface rien.
    Local $iApplied = $iHpBefore - Int($g_tScene[$SCENE_PROF_HP])
    If $iApplied > 0 Then Skills_RegisterTeacherDamage($iAttacker, $iApplied)
EndFunc

; Degats de base de l'attaque sur James (St, methode 4850) : « x » = niveau + 1,
; grandi par le niveau de James ; « fixed » = sa valeur ; sinon 0.
Func StudentAttacks_ResolveDamages($iAttackIndex)
    Local $sFormula = String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_DAMAGES_FORMULA])
    Switch StringLower($sFormula)
        Case "x"
            ; Niveau + 1, grandi par le niveau de James (issue #1213).
            Return HitRules_StudentAttackDamage(Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_LEVEL]) + 1, _
                    Int($g_tScene[$SCENE_PROF_LEVEL]))
        Case "fixed"
            Return Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_DAMAGES_VALUE])
    EndSwitch
    Return 0
EndFunc

Func StudentAttacks_ShowPopup($iAttacker, $sName, $iBgColor = $STUDENT_ATTACK_POPUP_BG, $iMs = $STUDENT_ATTACK_POPUP_DURATION_MS)
    $g_iAttackPopupAttacker = $iAttacker
    $g_sAttackPopupName = $sName
    $g_iAttackPopupBgColor = $iBgColor
    $g_iAttackPopupRemainingMs = $iMs
    $g_hAttackPopupBubbleTimer = TimerInit()
    $g_iAttackPopupBubbleMs = BubbleRules_EventMs($sName)
    $g_iAttackPopupStamp = SpeechBubble_NewStamp()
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
    If StudentAttacks_HasQueuedActions() Then Return True
    Return StudentAttacks_HasPendingAnimations()
EndFunc

; Une attaque imposee ou une action en plus attend-elle son tour ?
Func StudentAttacks_HasQueuedActions()
    Return (UBound($g_aForcedStudentAttacks) > 0 Or UBound($g_aStudentExtraActions) > 0)
EndFunc

; Impose une attaque a un eleve : elle partira avant l'action normale du tour.
Func StudentAttacks_QueueForcedAttack($iAttacker, $iAttackId)
    Local $iRow = UBound($g_aForcedStudentAttacks)
    ReDim $g_aForcedStudentAttacks[$iRow + 1][2]
    $g_aForcedStudentAttacks[$iRow][0] = Int($iAttacker)
    $g_aForcedStudentAttacks[$iRow][1] = Int($iAttackId)
EndFunc

; Une action en plus pour cet eleve, dans ce tour (Supersonique).
Func StudentAttacks_QueueExtraAction($iStudent)
    ReDim $g_aStudentExtraActions[UBound($g_aStudentExtraActions) + 1]
    $g_aStudentExtraActions[UBound($g_aStudentExtraActions) - 1] = Int($iStudent)
EndFunc

Func StudentAttacks_ClearForcedAttacks()
    ReDim $g_aForcedStudentAttacks[0][2]
    ReDim $g_aStudentExtraActions[0]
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

; Sort de la file la prochaine attaque imposee encore jouable, et l'engage :
; possible pour l'eleve (StudentAttacks_IsAttackFeasible -- un clone ou un enrage
; qui n'est plus actif ne la joue pas), recharge posee, cible tiree. Celles qui
; ne le sont pas sont perdues. Vrai si une attaque est a lancer.
Func StudentAttacks_PopForcedAttack(ByRef $iAttacker, ByRef $iAttackIndex, ByRef $iVictim)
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
        If Not StudentAttacks_IsAttackFeasible($iAttacker, $iAttackIndex) Then ContinueLoop
        If Not StudentAttacks_CommitChoice($iAttacker, $iAttackIndex, $iVictim) Then ContinueLoop
        Return True
    WEnd
    Return False
EndFunc

; Sort de la file la prochaine action en plus et la tire (StudentTurn_PickActionFor).
; Vrai si une attaque est a lancer.
Func StudentAttacks_PopExtraAction(ByRef $iAttacker, ByRef $iAttackIndex, ByRef $iVictim)
    While UBound($g_aStudentExtraActions) > 0
        $iAttacker = Int($g_aStudentExtraActions[0])
        StudentTurn_RemoveAt($g_aStudentExtraActions, 0)
        If Not Scene_IsSchool() Or Not State_IsStudentActive($iAttacker) Then ContinueLoop
        If StudentTurn_PickActionFor($iAttacker, $iAttackIndex, $iVictim) Then Return True
    WEnd
    Return False
EndFunc

; Prochaine attaque a lancer hors du tirage normal : une attaque imposee d'abord
; (rage, clone), puis une action en plus (Supersonique) -- l'ordre de l'original,
; ou les clones rejouent a la fin de chaque action et les actions en plus suivent
; l'action du tour.
Func StudentAttacks_PopQueuedAction(ByRef $iAttacker, ByRef $iAttackIndex, ByRef $iVictim)
    If StudentAttacks_PopForcedAttack($iAttacker, $iAttackIndex, $iVictim) Then Return True
    Return StudentAttacks_PopExtraAction($iAttacker, $iAttackIndex, $iVictim)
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
    ; Un eleve sort seul (exclu, toilettes) : L_StudentGoOut se joue jusqu'a la porte
    ; claquee avant les logs suivants (issue #1485).
    If StudentExclude_CountRunners() > 0 Then Return True
    Return False
EndFunc

Func StudentAttacks_DispatchPendingTurn()
    If $g_iPendingStudentTurns <= 0 And Not StudentAttacks_HasQueuedActions() Then Return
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

    ; Une attaque imposee (etat, clone) ou une action en plus passe avant l'action
    ; du tour suivant (issues #1196, #1214), et seule : la suite attendra la fin de
    ; sa mise en scene.
    Local $iAttacker = -1
    Local $iAttackIndex = -1
    Local $iVictim = $SATK_NO_VICTIM
    If StudentAttacks_PopQueuedAction($iAttacker, $iAttackIndex, $iVictim) Then
        StudentAttacks_Launch($iAttacker, $iAttackIndex, $iVictim)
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
    Local $iVictim = $SATK_NO_VICTIM
    While $g_iPendingStudentTurns > 0 Or StudentAttacks_HasQueuedActions()
        If $g_tScene[$SCENE_PROF_HP] <= 0 Then
            $g_iPendingStudentTurns = 0
            StudentAttacks_ClearForcedAttacks()
            ExitLoop
        EndIf
        ; Meme ordre qu'en jeu : les attaques imposees et les actions en plus
        ; d'abord.
        If StudentAttacks_PopQueuedAction($iAttacker, $iAttackIndex, $iVictim) Then
            StudentAttacks_Launch($iAttacker, $iAttackIndex, $iVictim)
        ElseIf $g_iPendingStudentTurns > 0 Then
            $g_iPendingStudentTurns -= 1
            StudentAttacks_ProcessTurn()
        ElseIf Not StudentAttacks_HasQueuedActions() Then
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
    $g_hAttackPopupBubbleTimer = 0
EndFunc

; s.event(nom de l'attaque) au-dessus du lanceur (SpeechBubble_DrawAll). Meme
; personnage que sa replique (StudentSay) : la plus recente des deux l'emporte.
Func StudentAttacks_SubmitPopupBubble()
    If $g_hAttackPopupBubbleTimer = 0 Or $g_sAttackPopupName = "" Then Return
    If TimerDiff($g_hAttackPopupBubbleTimer) >= $g_iAttackPopupBubbleMs Then Return
    Local $iStudent = $g_iAttackPopupAttacker
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0 Then Return
    Local $iX = 0, $iY = 0
    If Not StudentSay_GetSpriteScreenPoint($iStudent, $iX, $iY) Then Return
    SpeechBubble_Submit("student:" & $iStudent, $g_iAttackPopupStamp, $BUBBLE_KIND_EVENT, $g_sAttackPopupName, _
            StudentSay_GetSpeechRgb($iStudent), BitAND($g_iAttackPopupBgColor, 0xFFFFFF), False, True, _
            $iX, $iY, $BUBBLE_HEAD_Y_STUDENT)
EndFunc

#include-once
#include "SkillsModel.au3"
#include "SkillsDb.au3"

Global $g_aSkillCache[0][$SKILL_DEF_MAX]
Global $g_aSkillRuntime[0][$SKILL_RUNTIME_MAX]
Global $g_aSkillAvailability[0][$SKILL_AVAIL_MAX]
Global $g_aSkillUnlocks[0][$SKILL_UNLOCK_MAX]
Global $g_aSkillEffects[0][$SKILL_EFFECT_MAX]
Global $g_aSkillIdToIndex[0]
Global $g_aSkillAvailabilityStart[0]
Global $g_aSkillAvailabilityCount[0]
Global $g_aSkillUnlockStart[0]
Global $g_aSkillUnlockCount[0]
Global $g_aSkillEffectStart[0]
Global $g_aSkillEffectCount[0]
Global $g_aSkillAvailCourseSkills[0]
Global $g_aSkillAvailCourseActions[0]
Global $g_aSkillAvailEventActions[0]
Global $g_aSkillAvailFavoriteActions[0]
Global $g_aSkillAvailTeacherLounge[0]
Global $g_aSkillAvailHome[0]
Global $g_sSkillsLastError = ""
Global $g_sSkillsActiveEventTrigger = ""
Global $g_iSkillsActiveEventTurnsRemaining = 0
Global $g_iSkillsActiveEventStudent = -1
Global $g_iSkillsLastTeacherDamageStudent = -1
Global $g_iSkillsLastTeacherDamageAmount = 0
; Depart echelonne du skill Meneur (issue #632) : fenetre (ms) sur laquelle les
; eleves partent ~en meme temps ; chaque eleve tire un delai aleatoire dans
; [0, cette valeur] avant de quitter sa place, pour un aspect moins robotise.
Global Const $SKILLS_LEADER_WALK_STAGGER_MS = 500
; Natures d'entree de la file sequencee ($g_aPendingSequencedAttacks, colonne
; $SEQQ_KIND). La mecanique de la file vit dans SequencedQueue.au3, qui ne les
; interprete jamais : elle les transporte jusqu'a Skills_ResolveSequencedEntry.
;
; EFFECT_ROW   la charge est un index de ligne d'effet, rejouee telle quelle sur
;              l'eleve. C'est la nature « generique » du pipeline data-driven.
; ADD_STATE    la charge est un id d'etat DEJA resolu a l'enfilage (#854) : il
;              n'y a plus qu'a le poser, avec sa duree imposee eventuelle (#878).
; BOMB_ADVANCE aucune charge utile (#868) : l'etat a descendre est celui que
;              l'eleve porte au moment ou l'entree tombe.
; LIFE_LOSS    base du tick de tour d'un etat (#880 ; Exercice, Travail
;              personnel), NON pre-modulee : la resolution tire le coup
;              (Student_TakeHit, #1213) sur l'etat de l'eleve d'alors.
; STAT_EFFECT  effet chiffre generique (stat, operateur, valeur) rejoue par
;              Skills_ApplyStatEffectToStudent (#972). NON pre-module : les
;              modificateurs de l'eleve jouent a la resolution, sur son etat
;              d'alors. C'est par lui que passent les retraits et les gains
;              d'ennui, et les degats d'un handler ecrit a la main.
; BOMB_BLAST   nombre de points du souffle, NON pre-module non plus (#964) :
;              tire le coup sur le voisin (Student_TakeHit) avec ses etats ET
;              le flag « defeated_by_bomb », sans lequel un voisin mine abattu
;              par le souffle n'exploserait pas a son tour.
; CALL         effet d'une attaque d'eleve deja tire (issue #1214) : la
;              colonne $sStat porte le nom de la fonction, appelee a la
;              resolution avec (eleve, charge utile) -- {life} rendus, KO, gaz
;              hilarant.
Global Const $SEQUENCED_KIND_EFFECT_ROW = 0
Global Const $SEQUENCED_KIND_ADD_STATE = 1
Global Const $SEQUENCED_KIND_BOMB_ADVANCE = 2
Global Const $SEQUENCED_KIND_LIFE_LOSS = 3
Global Const $SEQUENCED_KIND_STAT_EFFECT = 4
Global Const $SEQUENCED_KIND_BOMB_BLAST = 5
Global Const $SEQUENCED_KIND_CALL = 6
Global $g_sSkillsVisibilityCacheKey = ""
; Frame du dernier refresh : evite de reconstruire la cle de visibilite (O(skills
; debloques)) a chaque appel. Le hit-test du HUD et le rendu appellent
; Skills_RefreshVisibilityCache des dizaines de fois par frame ; on ne fait donc
; le travail qu'une fois par frame. Mis a -1 par toute invalidation explicite.
Global $g_iSkillsVisibilityCacheFrame = -1
; Filet periodique de la cle de visibilite (issue #565) : la cle complete est
; O(skills) (~0,7 ms, JoinIntList + boucle cooldowns) ; toute mutation connue
; passant par Skills_InvalidateVisibilityCache, la cle ne sert que de
; rattrapage et n'est reconstruite qu'une fois toutes les 12 frames.
Global $g_iSkillsVisibilityKeyFrames = 999
Global $g_aSkillsCachedSchoolVisible[0]
Global $g_aSkillsCachedHudActions[0]
Global $g_aSkillsCachedOffClassSkills[0]
Global $g_iSkillsCachedHudAddSkill = -1
Global $g_iProfSkillTempBonus = 0
; « Plus de choix » a deja ete paye pendant ce cours (issue #1198) : seul le
; premier achat du cours passe par la popup de confirmation. Jamais sauvegarde :
; une partie rechargee redemande la confirmation.
Global $g_bSkillsMoreChoicesBought = False
; Infobulle de la case au cadenas, posee par un clic sur la case et retiree des
; que la souris la quitte (issue #1269, Skills_IsLockedSlotTipShown).
Global $g_bSkillsLockedSlotTipShown = False
; Tirage de la main bloque tant que la cinematique d'arrivee en classe joue : la
; main n'est tiree (et animee en roulette) qu'a la fin de l'entree (issue #325).
Global $g_bSkillsRollPendingArrival = False
; Vrai pour le seul tirage d'entree en classe (tour 1) : ce tirage n'est pas une
; vraie transition de tour (le marqueur est deja aligne), on force malgre tout
; l'annonce "Tour X" (#535). Consomme par Skills_RollTurnHand.
Global $g_bSkillsArrivalRoll = False
Global Const $SKILLS_DEBUG_RANDOM_HAND_PAGE_SIZE = 10
Global $g_bSkillsDebugRandomHandEnabled = False
Global $g_iSkillsDebugRandomHandPage = 0
; Colonne `extra` d'une ligne d'effet 'stat' : le coup part sans le bonus de
; degats Twinoide / Nuke et ne le consomme pas (« Explications », issue #1212).
Global Const $SKILL_EFFECT_EXTRA_NO_BONUS = "no_bonus"
; Vrai le temps d'un tel coup : CourseAssistant_ModifyDirectDamageToStudent
; rend alors la base telle quelle.
Global $g_bSkillsDamageWithoutBonus = False
; « Alzheimer » : baisse de toutes les recharges avant le nouveau tirage.
Global Const $SKILLS_ALZHEIMER_COOLDOWN_DROP = 2
; « Sacrifice » : points du coup (Teacher, methode 4904).
Global Const $SKILLS_SACRIFICE_DAMAGE = 3
Global Const $SKILLS_STATE_SLEEPING = 0
Global Const $SKILLS_STATE_INVISIBLE = 9
Global Const $SKILLS_STATE_CHAT = 21
; « Note +1 » que pose « Antisèche ».
Global Const $SKILLS_STATE_GRADE_UP = 15
Global Const $SKILLS_CHEAT_SHEET_SKILL_ID = 60
Global Const $SKILLS_CORNER_SKILL_ID = 69
; Erreur d'un « Déménageur » refuse (table qui ne peut pas avancer).
Global Const $SKILLS_ERR_CANT_MOVE_TABLE = "Table non deplacable."
; Punitions « Au coin » simultanees au plus : une par coin de la classe.
Global Const $SKILLS_CORNER_MAX_STUDENTS = 2
; Attaque d'eleve « Papote » (table student_attacks), tentee par un bavard
; qu'on change de place.
Global Const $SKILLS_PAPOTE_ATTACK_ID = 55
; Etat « Attentif » de la table `etats`.
Global Const $SKILLS_STATE_ATTENTIVE = 22

Func Skills_LoadCache()
    Local $aSkillRows[0][$SKILL_DEF_MAX]
    Local $aAvailabilityRows[0][$SKILL_AVAIL_MAX]
    Local $aUnlockRows[0][$SKILL_UNLOCK_MAX]
    Local $aEffectRows[0][$SKILL_EFFECT_MAX]

    ReDim $g_aSkillCache[0][$SKILL_DEF_MAX]
    ReDim $g_aSkillRuntime[0][$SKILL_RUNTIME_MAX]
    ReDim $g_aSkillAvailability[0][$SKILL_AVAIL_MAX]
    ReDim $g_aSkillUnlocks[0][$SKILL_UNLOCK_MAX]
    ReDim $g_aSkillEffects[0][$SKILL_EFFECT_MAX]
    ReDim $g_aSkillIdToIndex[0]
    ReDim $g_aSkillAvailabilityStart[0]
    ReDim $g_aSkillAvailabilityCount[0]
    ReDim $g_aSkillUnlockStart[0]
    ReDim $g_aSkillUnlockCount[0]
    ReDim $g_aSkillEffectStart[0]
    ReDim $g_aSkillEffectCount[0]
    ReDim $g_aSkillAvailCourseSkills[0]
    ReDim $g_aSkillAvailCourseActions[0]
    ReDim $g_aSkillAvailEventActions[0]
    ReDim $g_aSkillAvailFavoriteActions[0]
    ReDim $g_aSkillAvailTeacherLounge[0]
    ReDim $g_aSkillAvailHome[0]
    ReDim $g_aSkillsCachedSchoolVisible[0]
    ReDim $g_aSkillsCachedHudActions[0]
    ReDim $g_aSkillsCachedOffClassSkills[0]
    $g_sSkillsVisibilityCacheKey = ""
    $g_iSkillsCachedHudAddSkill = -1
    $g_iSkillsLastTeacherDamageStudent = -1
    $g_iSkillsLastTeacherDamageAmount = 0
    $g_iProfSkillTempBonus = 0
    $g_bSkillsMoreChoicesBought = False

    If Not SkillsDb_LoadDefinitions($aSkillRows) Then
        Return False
    EndIf

    SkillsDb_LoadAvailability($aAvailabilityRows)
    SkillsDb_LoadUnlocks($aUnlockRows)
    SkillsDb_LoadEffects($aEffectRows)

    ReDim $g_aSkillCache[UBound($aSkillRows)][$SKILL_DEF_MAX]
    ReDim $g_aSkillRuntime[UBound($aSkillRows)][$SKILL_RUNTIME_MAX]
    For $i = 0 To UBound($aSkillRows) - 1
        For $j = 0 To $SKILL_DEF_MAX - 1
            $g_aSkillCache[$i][$j] = $aSkillRows[$i][$j]
        Next
        $g_aSkillRuntime[$i][$SKILL_RUNTIME_ID] = $aSkillRows[$i][$SKILL_DEF_ID]
        $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = 0
    Next

    ReDim $g_aSkillAvailability[UBound($aAvailabilityRows)][$SKILL_AVAIL_MAX]
    For $i = 0 To UBound($aAvailabilityRows) - 1
        For $j = 0 To $SKILL_AVAIL_MAX - 1
            $g_aSkillAvailability[$i][$j] = $aAvailabilityRows[$i][$j]
        Next
    Next

    ReDim $g_aSkillUnlocks[UBound($aUnlockRows)][$SKILL_UNLOCK_MAX]
    For $i = 0 To UBound($aUnlockRows) - 1
        For $j = 0 To $SKILL_UNLOCK_MAX - 1
            $g_aSkillUnlocks[$i][$j] = $aUnlockRows[$i][$j]
        Next
    Next

    ReDim $g_aSkillEffects[UBound($aEffectRows)][$SKILL_EFFECT_MAX]
    For $i = 0 To UBound($aEffectRows) - 1
        For $j = 0 To $SKILL_EFFECT_MAX - 1
            $g_aSkillEffects[$i][$j] = $aEffectRows[$i][$j]
        Next
    Next

    Skills_BuildStaticIndexes()

    Return True
EndFunc

Func Skills_GetIndexById($iSkillId)
    $iSkillId = Int($iSkillId)
    If $iSkillId < 0 Or $iSkillId >= UBound($g_aSkillIdToIndex) Then
        Return -1
    EndIf
    Return Int($g_aSkillIdToIndex[$iSkillId])
EndFunc

Func Skills_GetCacheValueById($iSkillId, $iField, $vDefault = "")
    Local $iIndex = Skills_GetIndexById($iSkillId)
    If $iIndex < 0 Then
        Return $vDefault
    EndIf
    Return $g_aSkillCache[$iIndex][$iField]
EndFunc

; Remplace les tokens de valeur EN MAJUSCULES d'une description de skill par leur
; valeur de jeu reelle a l'affichage (issue #545). No-op si le texte n'en contient
; aucun (court-circuit ::). Tokens gérés : ::FREEHEAL:: (soin du repos off-class),
; ::XPBONUS:: (gain d'XP du partage d'experience).
Func Skills_ResolveDescValueTokens($sDesc)
    If Not StringInStr($sDesc, "::") Then
        Return $sDesc
    EndIf
    If StringInStr($sDesc, "::FREEHEAL::") Then
        $sDesc = StringReplace($sDesc, "::FREEHEAL::", String(Teacher_GetRestHealAmount()))
    EndIf
    If StringInStr($sDesc, "::XPBONUS::") Then
        $sDesc = StringReplace($sDesc, "::XPBONUS::", String(Teacher_GetShareExperienceGain()))
    EndIf
    Return $sDesc
EndFunc

Func Skills_GetSkillTargetType($iSkillId)
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_TYPE, ""))
EndFunc

Func Skills_GetSkillLogicKey($iSkillId)
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_LOGIC_KEY, ""))
EndFunc

; Cooldown restant vu par le JEU (issue #936). Le mode debug (F1 en cours) ignore
; tous les cooldowns : passage unique, donc les trois gardes de validation et le
; chiffre affiche sur l'icone du HUD sont couverts d'un coup. La valeur reelle
; reste dans $g_aSkillRuntime -- c'est elle que lit la persistance, et sortir du
; mode debug la restaure telle quelle.
Func Skills_GetCooldownRemaining($iSkillId)
    If Skills_IsDebugRandomHandEnabled() Then
        Return 0
    EndIf

    Local $iIndex = Skills_GetIndexById($iSkillId)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillRuntime) Then
        Return 0
    EndIf
    Return Int($g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN])
EndFunc

Func Skills_SetCooldownRemaining($iSkillId, $iCooldown)
    Local $iIndex = Skills_GetIndexById($iSkillId)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillRuntime) Then
        Return
    EndIf

    $g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN] = Int($iCooldown)
    If $g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN] < 0 Then
        $g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN] = 0
    EndIf
EndFunc

; Baisse de $iDrop toutes les recharges en cours, sans passer sous zero (Teacher,
; methode 4878).
Func Skills_ReduceAllCooldowns($iDrop)
    For $i = 0 To UBound($g_aSkillRuntime) - 1
        If Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN]) <= 0 Then ContinueLoop
        $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN]) - Int($iDrop)
        If $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] < 0 Then $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = 0
    Next
    Skills_InvalidateVisibilityCache()
EndFunc

Func Skills_ResetAllCooldowns()
    For $i = 0 To UBound($g_aSkillRuntime) - 1
        $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = 0
    Next
    If $g_hSaveDb <> 0 Then
        Save_Exec("DELETE FROM skill_cooldowns")
    EndIf
EndFunc

; Cooldowns en cours restaures depuis la base (issue #936). Appelee par
; Save_LoadGame, donc apres Skills_LoadCache : les index de skills existent et
; $g_aSkillRuntime est deja dimensionne. Un skill disparu de la base de
; definitions est simplement ignore.
Func Skills_LoadCooldownsFromDb()
    For $i = 0 To UBound($g_aSkillRuntime) - 1
        $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = 0
    Next
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT skill_id, remaining FROM skill_cooldowns", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        Skills_SetCooldownRemaining(Int(Number($aRow[0])), Int(Number($aRow[1])))
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

; Ecriture groupee (DELETE + N INSERT) des seuls cooldowns encore en cours :
; l'absence de ligne vaut zero. Imbriquee dans la transaction de Save_SaveGame.
Func Skills_SaveCooldownsToDb()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Save_BeginTx()
    Save_Exec("DELETE FROM skill_cooldowns")
    For $i = 0 To UBound($g_aSkillRuntime) - 1
        Local $iCooldown = Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN])
        If $iCooldown <= 0 Then
            ContinueLoop
        EndIf
        Save_Exec("INSERT INTO skill_cooldowns (skill_id, remaining) VALUES (" & _
                Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_ID]) & ", " & $iCooldown & ")")
    Next
    Save_CommitTx()
EndFunc

Func Skills_IsTeacherSkillIdAllowed($iSkillId)
    Return Skills_IsUnlocked($iSkillId)
EndFunc

Func Skills_CanUseSkillNow($iSkillId)
    Local $iValidation = Skills_ValidateUse($iSkillId, -1, False)
    Return ($iValidation = $SKILL_VALIDATE_OK Or $iValidation = $SKILL_VALIDATE_TARGET)
EndFunc

; Vrai tant que le tirage doit attendre la fin de la cinematique d'arrivee.
Func Skills_IsTurnHandRollBlocked()
    Return $g_bSkillsRollPendingArrival
EndFunc

; Vrai en classe entre l'usage d'un skill (le tour a avance) et le tirage de la
; main du tour suivant : tout le HUD doit rester grise/inerte pendant cette
; fenetre (tour des eleves puis roulette du pool) (#449). Le marqueur est remis a
; jour par Skills_RollTurnHand, qui demarre la roulette ; SkillRoulette_IsActive
; prend ensuite le relais jusqu'a l'apparition de la nouvelle main.
Func Skills_IsAwaitingNextTurnHand()
    If Not Scene_IsSchool() Or Skills_IsTurnHandRollBlocked() Then
        Return False
    EndIf
    Return ($g_iProfSkillHandTurnMarker <> $g_tScene[$SCENE_TURN_ELAPSED])
EndFunc

; Entree en classe : vide la main et bloque tout tirage jusqu'a la fin de
; l'animation d'entree (les slots restent vides pendant la cinematique).
Func Skills_BeginArrivalRollDefer()
    $g_bSkillsRollPendingArrival = True
    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        $g_aProfTurnSkills[$i] = -1
    Next
    $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
    Skills_InvalidateVisibilityCache()
EndFunc

; Fin de la cinematique d'arrivee : leve le blocage (le tirage + la roulette
; sont declenches juste apres par l'appelant via Skills_RollTurnHand).
Func Skills_EndArrivalRollDefer()
    $g_bSkillsRollPendingArrival = False
    $g_bSkillsArrivalRoll = True
EndFunc

Func Skills_RollTurnHand()
    If Skills_IsTurnHandRollBlocked() Then
        Return
    EndIf
    ; Tant que l'ecran de choix de mission est ouvert, aucun tirage : sinon, au
    ; 1er choix d'une partie neuve (scene deja l'ecole), Skills_EnsureTurnHand
    ; lancerait la roulette pendant l'overlay. Ses SFX, coupes par l'overlay,
    ; se feraient entendre des l'acceptation (overlay ferme) en plus de la vraie
    ; roulette d'apres-cinematique. Le tirage n'aura lieu qu'a la fin de la
    ; cinematique d'entree (#417).
    If Mission_ShouldChooseOffer() Then
        Return
    EndIf

    ; Tirage d'un nouveau tour (marqueur different du tour ecoule) vs simple
    ; reroll de la main du tour courant : sert a n'armer l'alerte de fin de cours
    ; qu'une seule fois, au vrai passage au tour concerne (pas sur un reroll).
    Local $bNewTurnRoll = ($g_iProfSkillHandTurnMarker <> $g_tScene[$SCENE_TURN_ELAPSED])

    ; Tirage d'entree en classe (tour 1) : consomme le signal. Ce tirage n'est pas
    ; une transition de tour (marqueur deja aligne) mais doit annoncer "Tour X".
    Local $bArrivalRoll = $g_bSkillsArrivalRoll
    $g_bSkillsArrivalRoll = False

    ; Le bonus du « + » (Plus de choix) ne vaut que pour le tour ecoule : on le
    ; remet a zero ici, au tirage de la nouvelle main (et non au changement de
    ; tour). Les slots supplementaires restent ainsi affiches/grises pendant la
    ; fenetre d'attente du tour suivant, et « + » ne reapparait qu'avec la
    ; nouvelle main. La main fraiche repart a la taille de base.
    $g_iProfSkillTempBonus = 0

    ; Tirage au poids de l'original (issue #1218) : la main encore en place est
    ; celle du tour precedent, lue par Skills_DrawHandSlots avant d'etre videe.
    Local $aPicked[0]
    Skills_DrawHandSlots(Skills_GetCurrentHandSize(), $aPicked, False)

    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        $g_aProfTurnSkills[$i] = -1
    Next

    If UBound($aPicked) = 0 Then
        $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
        Skills_InvalidateVisibilityCache()
        Hud_ValidateSelection()
        Return
    EndIf

    For $i = 0 To UBound($aPicked) - 1
        If $i >= UBound($g_aProfTurnSkills) Then ExitLoop
        $g_aProfTurnSkills[$i] = $aPicked[$i]
    Next

    $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
    ; La main et le bonus du « + » viennent de changer : sans invalidation
    ; immediate, le filet 12 frames (#565) laisserait SkillRoulette_Start lire
    ; l'ancien nombre de slots visibles (roues en trop apres un « + » au tour
    ; precedent, roulette muette sur main encore vide a l'arrivee en classe).
    Skills_InvalidateVisibilityCache()
    Hud_ValidateSelection()

    ; Alerte de fin de cours (#533) : au tirage de la main d'un tour ou il ne
    ; reste que $GAME_TIP_TIME_TURNS tours de jeu ou moins, on avertit le joueur.
    ; Une fois par cours (gameTip("ttime") de L_Time, issue #1291), au vrai passage
    ; de tour et seulement en classe.
    If $bNewTurnRoll And Scene_IsSchool() And GameTipRules_IsTimeDue(Mission_GetRemainingRounds()) Then
        GameTip_Request($GAME_TIP_TIME)
    EndIf

    ; Annonce "Tour X" (#535) : a chaque vrai passage de tour et au tirage d'entree
    ; en classe (tour 1), texte flottant sur le modele de l'invocation d'assistant.
    ; Numero = tours ecoules + 1. Pas sur un simple reroll de la main du tour.
    If ($bNewTurnRoll Or $bArrivalRoll) And Scene_IsSchool() Then
        TurnAnnounce_Trigger($g_tScene[$SCENE_TURN_ELAPSED] + 1)
    EndIf

    ; Animation de roulette sur la main fraichement tiree (no-op hors ecole).
    SkillRoulette_Start()
EndFunc

; $bShutdownFlush : fermeture du jeu (issue #575) — les animations cosmetiques
; encore en cours (icones de perte HP/ennui) ne retiennent plus le tirage, plus
; aucune frame ne viendra les terminer. Les autres gardes restent valables.
Func Skills_EnsureTurnHand($bShutdownFlush = False)
    If Scene_IsSchool() And $g_iProfSkillHandTurnMarker <> $g_tScene[$SCENE_TURN_ELAPSED] Then
        ; Le pool du tour suivant n'est tiré (roulette comprise) qu'une fois le
        ; tour des élèves entièrement joué : ils attaquent d'abord, on retire
        ; ensuite (#448). L'ancienne main reste affichée entre-temps.
        If Not $bShutdownFlush And StudentAttacks_IsTurnPending() Then
            Return
        EndIf
        ; Crise de nerfs / fin de mission en cours : on ne tire pas de nouvelle
        ; main (ni roulette, ni annonce « Tour X ») par-dessus la cinematique de
        ; mort. La crise se termine par MissionEnd_Trigger(GAMEOVER) puis un
        ; changement de scene, donc la main n'aura jamais a etre tiree (#569).
        If TeacherCutscene_IsActive() Or MissionEnd_IsActive() Then
            Return
        EndIf
        ; Le tour des eleves est joue : dernier des trois tests de la classe
        ; inactive (issue #1217). Pas a la fermeture : une entree armee n'aurait
        ; plus de frame pour asseoir l'eleve.
        If Not $bShutdownFlush Then ClassRevive_Check()
        Skills_RollTurnHand()
    EndIf
EndFunc

; Fermeture du jeu pendant la fenetre de fin de tour (issue #575) : le tour des
; eleves puis le tirage de la main suivante sont normalement etales sur les
; frames (StudentAttacks_DispatchPendingTurn puis Skills_EnsureTurnHand), en
; attente des animations. A la fermeture, plus aucune frame ne tourne : sans
; resolution ici, la sauvegarde capture le tour suivant avec la main du tour
; precedent (jamais retiree au chargement, le marqueur y est realigne) et des
; eleves qui n'ont jamais riposte — exploit quitter/recharger.
Func Skills_FlushTurnEndForShutdown()
    If Not Scene_IsSchool() Then
        Return
    EndIf

    ; Attaque multi-cible sequencee encore en file (#609) : on applique tous les
    ; degats restants AVANT de resoudre le tour des eleves, pour que James finisse
    ; son attaque avant leur riposte (et que la sauvegarde capture l'etat complet -
    ; sinon exploit quitter/recharger en pleine sequence).
    Skills_FlushPendingSequencedAttacks()

    ; Changement de tour mis en attente derriere ces animations (issue #810) :
    ; applique maintenant que les degats sont tous poses, sinon la sauvegarde
    ; capturerait le tour precedent - exploit quitter/recharger.
    Scene_UpdatePendingTurnAdvance(True)

    StudentAttacks_FlushPendingTurnsForShutdown()

    ; Pas besoin de resoudre la file d'ennui des eleves battus (remise a zero
    ; differee le temps de l'animation de defaite) : la sauvegarde normalise
    ; deja l'ennui a zero des eleves a 0 HP a l'ecriture (Save_SaveClassroomState).
    Skills_EnsureTurnHand(True)
EndFunc

Func Skills_EnsureTeacherState()
    Local $bNeedReroll = False
    Local $iBaseHandSize = Skills_GetBaseHandSize()
    Local $iCurrentHandSize = Skills_GetCurrentHandSize()
    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        If $i >= $iCurrentHandSize And $g_aProfTurnSkills[$i] >= 0 Then
            $g_aProfTurnSkills[$i] = -1
            ContinueLoop
        EndIf
        If $g_aProfTurnSkills[$i] < 0 Then
            ContinueLoop
        EndIf
        If Not Skills_IsTeacherSkillIdAllowed($g_aProfTurnSkills[$i]) Or Skills_GetIndexById($g_aProfTurnSkills[$i]) < 0 Then
            $g_aProfTurnSkills[$i] = -1
            If $i < $iBaseHandSize Then
                $bNeedReroll = True
            EndIf
        EndIf
    Next
    Skills_RecalculateTemporaryTurnHandBonusFromHand()

    If Scene_IsSchool() And ($bNeedReroll Or Skills_AreAllTurnHandSlotsEmpty()) Then
        Skills_RollTurnHand()
    EndIf
EndFunc

Func Skills_GetHudSlotSkillId($iSlotIndex)
    If Not Scene_IsSchool() Then
        Return Skills_GetOffClassSlotSkillId($iSlotIndex)
    EndIf

    Return Skills_GetSchoolVisibleSkillId($iSlotIndex)
EndFunc

Func Skills_GetHudSlotAsset($iSlotIndex)
    If Skills_IsDebugAttackSlotIndex($iSlotIndex) Then
        ; Icone absente : pas de slot fantome dans la rangee.
        If $g_aAssets[$ASSET_SKILL_DEBUG] = 0 Then
            Return -1
        EndIf
        Return $ASSET_SKILL_DEBUG
    EndIf

    If Skills_IsLockedPurchaseSlotIndex($iSlotIndex) Then
        ; Pendant la cinematique d'entree (tirage differe), le slot verrou
        ; reste cache comme les skills normaux ; il apparait avec eux a la
        ; fin de la cinematique via la roulette.
        If Skills_IsTurnHandRollBlocked() Then
            Return -1
        EndIf
        Return $ASSET_SKILL_LOCK
    EndIf

    Local $iSkillId = Skills_GetHudSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return -1
    EndIf

    Return Int(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_ASSET_ID, -1))
EndFunc

Func Skills_HasEnoughCost($iCost)
    $iCost = Int($iCost)
    If $iCost <= 0 Then
        Return True
    EndIf

    Local $iTurnsRemaining = $g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]
    Return ($iTurnsRemaining >= $iCost)
EndFunc

Func Skills_IsStudentTargetRequired($iSkillId)
    Return SkillsModel_TargetRequiresStudent(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_TYPE, ""))
EndFunc

Func Skills_IsTableTargetRequired($iSkillId)
    Return (StringLower(String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_TYPE, ""))) = $SKILL_TARGET_TABLE)
EndFunc

Func Skills_IsRowTargetRequired($iSkillId)
    Return (StringLower(String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_TYPE, ""))) = $SKILL_TARGET_ROW)
EndFunc

Func Skills_IsColumnTargetRequired($iSkillId)
    Return (StringLower(String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_TYPE, ""))) = $SKILL_TARGET_COLUMN)
EndFunc

; Cible « place » (« Déménageur », issue #1212) : une table, occupee ou non.
Func Skills_IsSeatTargetRequired($iSkillId)
    Return (StringLower(String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_TYPE, ""))) = $SKILL_TARGET_SEAT)
EndFunc

Func Skills_IsStudentClickTargetRequired($iSkillId)
    Return (Skills_IsStudentTargetRequired($iSkillId) Or Skills_IsTableTargetRequired($iSkillId) Or _
            Skills_IsRowTargetRequired($iSkillId) Or Skills_IsColumnTargetRequired($iSkillId) Or _
            Skills_IsSeatTargetRequired($iSkillId))
EndFunc

Func Skills_IsFavoriteGrantedActionSkill($iSkillId)
    For $i = 0 To UBound($g_aSkillAvailFavoriteActions) - 1
        If Int($g_aSkillAvailFavoriteActions[$i]) = Int($iSkillId) Then
            Return True
        EndIf
    Next

    Local $sAssetPath = StringLower(String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_ASSET_PATH, "")))
    Return (StringLeft($sAssetPath, 23) = "images/skills/chouchou/")
EndFunc

Func Skills_IsSleepingStudent($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    Return State_StudentHasEtat($iStudent, $SKILLS_STATE_SLEEPING)
EndFunc

;--- Qui un skill vise, qui il touche (issue #1212) ---------------------------

; Present dans la classe au sens de l'original (St, methode 4828) : ni battu, ni
; exclu, ni hors de la classe (retard, toilettes), ni au coin.
Func Skills_IsStudentPresent($iStudent)
    If Not State_IsStudentActive($iStudent) Then Return False
    Return Not State_StudentHasEtat($iStudent, $STUDENT_ETAT_ID_CORNER)
EndFunc

; Ciblable (St, methode 4868) : present et pas Invisible.
Func Skills_IsStudentTargetable($iStudent)
    If Not Skills_IsStudentPresent($iStudent) Then Return False
    Return Not State_StudentHasEtat($iStudent, $SKILLS_STATE_INVISIBLE)
EndFunc

; L'eleve repond-il a la regle $sRule ($SKILL_RULE_*) ? Actif = St, methode 4833,
; main levee admise : c'est la forme qu'emploient toutes les actions de James.
Func Skills_StudentMatchesRule($iStudent, $sRule)
    Switch $sRule
        Case $SKILL_RULE_PRESENT
            Return Skills_IsStudentPresent($iStudent)
        Case $SKILL_RULE_TARGETABLE
            Return Skills_IsStudentTargetable($iStudent)
    EndSwitch
    Return StudentAttacks_IsActive($iStudent, True)
EndFunc

; Regle de l'eleve clique (colonne `target_rule`).
Func Skills_GetTargetRule($iSkillId)
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_RULE, $SKILL_RULE_ACTIVE))
EndFunc

; Regle des eleves touches par l'effet de zone (colonne `area_rule`). Un effet
; sans skill d'origine (-1) touche les eleves actifs.
Func Skills_GetAreaRule($iSkillId)
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_AREA_RULE, $SKILL_RULE_ACTIVE))
EndFunc

Func Skills_IsStudentInSkillArea($iSkillId, $iStudent)
    Return Skills_StudentMatchesRule($iStudent, Skills_GetAreaRule($iSkillId))
EndFunc

Func Skills_IsTargetStudentValid($iSkillId, $iStudent)
    If Not Skills_IsStudentClickTargetRequired($iSkillId) Then
        Return ($iStudent < 0)
    EndIf

    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If Not Skills_StudentMatchesRule($iStudent, Skills_GetTargetRule($iSkillId)) Then
        Return False
    EndIf
    If Skills_IsFavoriteDirectTargetForbidden($iSkillId, $iStudent) Then
        Return False
    EndIf

    If Not Skills_IsTargetCompatibleWithActiveEvent($iSkillId, $iStudent) Then
        Return False
    EndIf
    If Not Skills_IsTargetCompatibleWithSkillLogic($iSkillId, $iStudent) Then
        Return False
    EndIf

    Return True
EndFunc

Func Skills_ValidateUse($iSkillId, $iTargetStudent = -1, $bRequireImplementation = True)
    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        $g_sSkillsLastError = "Skill introuvable."
        Return $SKILL_VALIDATE_NOT_FOUND
    EndIf

    If Not Skills_DebugCanUseRandomHandSkill($iSkillId) And Not Skills_DebugCanUseHudActionSkill($iSkillId) Then
        If Not Skills_IsUnlocked($iSkillId) Then
            $g_sSkillsLastError = "Skill verrouillee."
            Return $SKILL_VALIDATE_LOCKED
        EndIf

        If Not Skills_MatchesCurrentContext($iSkillId) Then
            $g_sSkillsLastError = "Skill indisponible dans ce contexte."
            Return $SKILL_VALIDATE_CONTEXT
        EndIf

        If Not Skills_AreTriggersValidForCurrentContext($iSkillId) Then
            $g_sSkillsLastError = "Trigger de skill indisponible."
            Return $SKILL_VALIDATE_TRIGGER
        EndIf

        If Not Skills_IsUseConditionMet($iSkillId) Then
            $g_sSkillsLastError = "Skill indisponible pour le moment."
            Return $SKILL_VALIDATE_TRIGGER
        EndIf

        If Not Skills_HasEnoughCost($g_aSkillCache[$iSkillIndex][$SKILL_DEF_COST]) Then
            $g_sSkillsLastError = "Cout insuffisant."
            Return $SKILL_VALIDATE_COST
        EndIf

        If Skills_GetCooldownRemaining($iSkillId) > 0 Then
            $g_sSkillsLastError = "Skill en cooldown."
            Return $SKILL_VALIDATE_COOLDOWN
        EndIf
    EndIf

    If Not Skills_IsTargetStudentValid($iSkillId, $iTargetStudent) Then
        If Skills_IsFavoriteDirectTargetForbidden($iSkillId, $iTargetStudent) Then
            $g_sSkillsLastError = L10n_Get("_Err_CantTargetPet")
        Else
            $g_sSkillsLastError = "Cible invalide."
        EndIf
        Return $SKILL_VALIDATE_TARGET
    EndIf

    If $bRequireImplementation And Not Skills_IsRuntimeImplementedByIndex($iSkillIndex) Then
        $g_sSkillsLastError = "Effet de skill non implemente."
        Return $SKILL_VALIDATE_EFFECT
    EndIf

    $g_sSkillsLastError = ""
    Return $SKILL_VALIDATE_OK
EndFunc

; Conditions d'usage de canDo (Teacher, methode 4916) : l'action reste affichee
; mais grisee et sans clic tant qu'elle n'est pas remplie, sans message
; (isActionVisible ne la masque pas ; issue #1201). Les conditions de
; skill_availability, elles, decident si l'action est presente.
Func Skills_IsUseConditionMet($iSkillId)
    Switch StringLower(String(Skills_GetSkillLogicKey($iSkillId)))
        Case "offclass_sick_leave"
            Return Skills_IsSickLeaveAllowed($g_tScene[$SCENE_PROF_HP], $g_tScene[$SCENE_PROF_HP_MAX])
    EndSwitch
    Return True
EndFunc

; Arret-maladie : self-control a la moitie du maximum ou moins (Teacher,
; methode 4892 : life <= maxLife / 2, division flottante).
Func Skills_IsSickLeaveAllowed($iHp, $iHpMax)
    Return (Int($iHp) * 2 <= Int($iHpMax))
EndFunc

Func Skills_UseSkill($iSkillId, $iTargetStudent = -1)
    Local $iValidation = Skills_ValidateUse($iSkillId, $iTargetStudent, True)
    If $iValidation <> $SKILL_VALIDATE_OK Then
        Return False
    EndIf

    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        Return False
    EndIf

    ; Action sans effet dans la situation : refusee avant toute mise en scene,
    ; rien n'est consomme (L_Error de l'original, issue #1201).
    If Skills_IsUselessUse($iSkillId) Then
        ErrorOverlay_Show("_Err_UselessAction")
        Return False
    EndIf

    ; En classe, l'effet est mis en scene (issue #684) : James marche jusqu'au
    ; repere ACT_SPOT, joue son animation, et l'application reelle est rejouee par
    ; SkillCast_ApplyPending a l'arrivee.
    If SkillCast_TryStart($SKILL_CAST_KIND_SINGLE, $iSkillIndex, $iSkillId, $iTargetStudent) Then
        Return True
    EndIf

    If Not Skills_ApplySkillByIndex($iSkillIndex, $iTargetStudent) Then
        If $g_sSkillsLastError = "" Then
            $g_sSkillsLastError = "Effet de skill non applique."
        EndIf
        Return False
    EndIf

    Return Skills_FinalizeAppliedSkillByIndex($iSkillIndex)
EndFunc

; L'original refuse une action qui ne changerait rien (_Err_UselessAction) : le
; seul cas en classe est Meneur quand aucun eleve ne peut avancer (Solver,
; methode 4783). Le refus tombe avant le cast, comme le throw du Solver.
Func Skills_IsUselessUse($iSkillId)
    Local $iStart = Skills_GetIndexedRowStart($g_aSkillEffectStart, $iSkillId)
    Local $iCount = Skills_GetIndexedRowCount($g_aSkillEffectCount, $iSkillId)
    If $iStart < 0 Or $iCount <= 0 Then Return False
    For $i = $iStart To $iStart + $iCount - 1
        If StringLower(String($g_aSkillEffects[$i][$SKILL_EFFECT_TYPE])) = "advance_to_front" Then
            Return Not Skills_HandleLeaderAction($iSkillId, True)
        EndIf
    Next
    Return False
EndFunc

Func Skills_OnTurnAdvance($iTurnDelta)
    $iTurnDelta = Int($iTurnDelta)
    If $iTurnDelta <= 0 Then
        Return
    EndIf

    ; Le bonus du « + » et ses slots supplementaires ne sont PLUS vides ici : ils
    ; restent affiches/grises pendant la fenetre d'attente du tour suivant. Le
    ; reset (bonus a zero + slots vides) a lieu au tirage de la nouvelle main,
    ; dans Skills_RollTurnHand.

    For $i = 0 To UBound($g_aSkillRuntime) - 1
        If $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] <= 0 Then
            ContinueLoop
        EndIf

        $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] -= $iTurnDelta
        If $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] < 0 Then
            $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = 0
        EndIf
    Next

    If $g_iSkillsActiveEventTurnsRemaining > 0 Then
        $g_iSkillsActiveEventTurnsRemaining -= $iTurnDelta
        If $g_iSkillsActiveEventTurnsRemaining <= 0 Then
            Skills_ClearEventTrigger()
        EndIf
    EndIf

    Skills_EnsureActiveEventIsValid()
EndFunc

Func Skills_GetHudCacheKey()
    Skills_RefreshVisibilityCache()

    Local $sKey = Save_JoinIntList($g_aProfTurnSkills) & "|"
    $sKey &= Int($g_bSkillsDebugRandomHandEnabled) & ":" & Int($g_iSkillsDebugRandomHandPage) & "|"
    $sKey &= Skills_GetCurrentContext() & "|"
    $sKey &= Int(Skills_GetBaseHandSize()) & ":" & Int($g_iProfSkillTempBonus) & ":" & Int(Skills_GetCurrentHandSize()) & "|"
    $sKey &= $g_sSkillsActiveEventTrigger & ":" & Int($g_iSkillsActiveEventTurnsRemaining) & ":" & Int($g_iSkillsActiveEventStudent) & "|"
    For $i = 0 To UBound($g_aSkillRuntime) - 1
        $sKey &= Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_ID]) & ":" & Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN]) & ","
    Next
    $sKey &= "|" & Save_JoinIntList($g_aSkillsCachedSchoolVisible) & "|"
    $sKey &= Save_JoinIntList($g_aSkillsCachedHudActions) & "|"
    $sKey &= Int($g_iSkillsCachedHudAddSkill) & "|"
    $sKey &= Save_JoinIntList($g_aSkillsCachedOffClassSkills)
    Return $sKey
EndFunc

Func Skills_IsHudSlotUsable($iSlotIndex)
    ; Slot debug (US #1016) : toujours disponible, jamais de cooldown ni de cout.
    If Skills_IsDebugAttackSlotIndex($iSlotIndex) Then
        Return True
    EndIf

    If Skills_IsLockedPurchaseSlotIndex($iSlotIndex) Then
        Return True
    EndIf

    Local $iSkillId = Skills_GetHudSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf
    Return Skills_CanUseSkillNow($iSkillId)
EndFunc

Func Skills_IsSelectedHudSkillAwaitingStudentTarget()
    If $g_iHudSelectedType <> $HUD_SLOT_SKILL Then
        Return False
    EndIf

    ; Slot debug (US #1016) : une fois l'attaque choisie dans le selecteur, le
    ; slot attend l'eleve qui la lancera. Ce seul crochet suffit a mettre la
    ; scene en mode selection d'eleve (Scene_IsStudentSelectionMode) et a
    ; allumer le glow des eleves ciblables.
    If Skills_IsDebugAttackSlotIndex($g_iHudSelectedIndex) Then
        Return DebugAttackPicker_IsAwaitingStudent()
    EndIf

    Local $iSkillId = Skills_GetHudSlotSkillId($g_iHudSelectedIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_IsStudentClickTargetRequired($iSkillId)
EndFunc

Func Skills_GetHudActionSlotSkillId($iSlotIndex)
    Skills_RefreshVisibilityCache()

    If Not Scene_IsSchool() Then
        Return -1
    EndIf

    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aSkillsCachedHudActions) Then
        Return -1
    EndIf

    Return Int($g_aSkillsCachedHudActions[$iSlotIndex])
EndFunc

Func Skills_GetHudActionSlotAsset($iSlotIndex)
    Local $iSkillId = Skills_GetHudActionSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return -1
    EndIf

    Return Int(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_ASSET_ID, -1))
EndFunc

Func Skills_GetHudAddSlotSkillId()
    Skills_RefreshVisibilityCache()

    If Not Scene_IsSchool() Then
        Return -1
    EndIf
    ; Pendant la cinematique d'arrivee en cours, le bouton "plus d'actions" est
    ; cache au meme titre que la main (issue #325).
    If Skills_IsTurnHandRollBlocked() Then
        Return -1
    EndIf
    If Skills_HasTemporaryTurnHandBonus() Then
        Return -1
    EndIf

    Return Int($g_iSkillsCachedHudAddSkill)
EndFunc

Func Skills_IsHudActionSlotUsable($iSlotIndex)
    Local $iSkillId = Skills_GetHudActionSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Local $iValidation = Skills_ValidateUse($iSkillId, -1, True)
    Return ($iValidation = $SKILL_VALIDATE_OK Or _
            $iValidation = $SKILL_VALIDATE_TARGET)
EndFunc

Func Skills_IsHudAddSlotUsable()
    Local $iSkillId = Skills_GetHudAddSlotSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return (Skills_ValidateUse($iSkillId, -1, True) = $SKILL_VALIDATE_OK)
EndFunc

; Les actions sans cible (Volonte de fer, Exercice, Punition generale...) partent
; directement au clic sur le slot HUD : elles ne passent jamais par l'etat
; « selectionne, en attente de cible » et n'avaient donc aucun son (issue #926).
; On rejoue ici le SFX d'envoi des actions ciblees, uniquement si le cast reussit.
Func Skills_UseNoTargetSkill($iSkillId)
    Local $bOk = Skills_UseSkill($iSkillId, -1)
    If $bOk Then
        ActionLock_OnActionSent()
    EndIf
    Return $bOk
EndFunc

Func Skills_TryUseHudAddSlot()
    Local $iSkillId = Skills_GetHudAddSlotSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_UseNoTargetSkill($iSkillId)
EndFunc

; Clic sur « Plus de choix » (issue #1198). Le premier achat du cours passe par
; la popup de confirmation ancree a James ; les suivants achetent directement.
; Le clic est consomme dans tous les cas.
Func Skills_RequestMoreChoices()
    If Skills_GetHudAddSlotSkillId() < 0 Then
        Return True
    EndIf
    If BudgetRules_MoreSlotsNeedsConfirm($g_bSkillsMoreChoicesBought) Then
        ; Une action en attente de cible est abandonnee avant d'ouvrir la popup.
        Hud_ClearSelection()
        Return BuyPopup_OpenMoreSlots()
    EndIf
    Return Skills_BuyMoreChoices()
EndFunc

; Achat de « Plus de choix » : clic direct, ou validation de la popup. Le budget
; est verifie et debite par l'action elle-meme (Skills_HandleMoreChoicesAction).
; L'achat ne compte comme « deja fait pendant ce cours » que si le budget le
; couvrait : un refus redemandera la confirmation.
Func Skills_BuyMoreChoices()
    ; sendAction(TAction.MoreSlots) : l'action part, meme sans popup (issue #1291).
    ActionLock_NotifyActionSent()
    $g_bSkillsMoreChoicesBought = BudgetRules_MoreSlotsBoughtAfter($g_bSkillsMoreChoicesBought, _
            Int($g_tScene[$SCENE_PROF_BUDGET]))
    Skills_TryUseHudAddSlot()
    Return True
EndFunc

; Debut d'un cours : « Plus de choix » redemandera sa confirmation.
Func Skills_ResetMoreChoicesPurchase()
    $g_bSkillsMoreChoicesBought = False
EndFunc

Func Skills_GetSelectedHudActionSkillId()
    If $g_iHudSelectedType <> $HUD_SLOT_ACTION Then
        Return -1
    EndIf

    Return Skills_GetHudActionSlotSkillId($g_iHudSelectedIndex)
EndFunc

Func Skills_IsSelectedHudActionSkillAwaitingStudentTarget()
    Local $iSkillId = Skills_GetSelectedHudActionSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_IsStudentClickTargetRequired($iSkillId)
EndFunc

Func Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget()
    Local $iSkillId = Skills_GetSelectedHudActionSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return (StringLower(String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_TARGET_TYPE, ""))) = $SKILL_TARGET_STUDENT_PAIR)
EndFunc

Func Skills_UseSelectedHudActionSkillOnStudent($iStudent)
    Local $iSkillId = Skills_GetSelectedHudActionSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    ; « Déménageur » sur un eleve : c'est sa place qui est visee (issue #1212).
    If Skills_IsSeatTargetRequired($iSkillId) Then
        Return Skills_UseSelectedHudActionSkillOnSeat(Scene_FindTableIndex($g_aStudents[$iStudent][$STUDENT_ROW], _
                $g_aStudents[$iStudent][$STUDENT_COL]))
    EndIf

    If Skills_IsSelectedHudActionSkillAwaitingStudentTarget() Then
        Local $bOk = Skills_UseSkill($iSkillId, $iStudent)
        If $bOk Then
            ActionLock_OnActionSent()
        Else
            Skills_ShowTargetError($iSkillId, $iStudent)
        EndIf
        Return $bOk
    EndIf

    If Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
        Local $iSelectedTable = Scene_GetSwapSelectedEmptyTable()
        Local $iSourceStudent = Student_GetActiveGlowSelectedIndex()
        ; Garde unique des trois chemins (US #998) : 1ere selection, 2eme
        ; selection d'un echange, ou eleve envoye sur la place vide retenue.
        ; Seul le re-clic qui ANNULE la selection en cours y echappe, sinon un
        ; eleve mis KO apres avoir ete selectionne bloquerait sa propre
        ; deselection.
        If $iSourceStudent <> $iStudent And Not Skills_ValidateSwapStudentAvailable($iStudent) Then
            Return True
        EndIf

        ; 1ere selection posee sur une place VIDE (US #994) : l'eleve clique est
        ; la 2eme selection, il vient donc occuper cette place.
        If $iSelectedTable >= 0 Then
            Local $bMoveOk = Skills_UsePairSkillOnEmptyTable($iSkillId, $iStudent, $iSelectedTable)
            If $bMoveOk Then ActionLock_OnActionSent()
            Return $bMoveOk
        EndIf

        If $iSourceStudent < 0 Or $iSourceStudent = $iStudent Then
            ; Re-clic sur la 1ere selection = annulation, sinon c'est la 1ere
            ; selection qui se pose (US #994).
            ; Le son est le meme dans les deux cas (onClick, Manager.hx l. 3840 a
            ; 3854, issue #1344) : cible retiree ou ajoutee, tant qu'il en manque
            ; une l'original joue actionSelect.
            Local $bToggleOk = Student_ToggleActiveGlowSelection($iStudent)
            If $bToggleOk Then
                Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
            EndIf
            Return $bToggleOk
        EndIf

        Local $bPairOk = Skills_UseSkillOnStudentPair($iSkillId, $iSourceStudent, $iStudent)
        If $bPairOk Then ActionLock_OnActionSent()
        Return $bPairOk
    EndIf

    Return False
EndFunc

; Clic sur un siege vide pendant le changement de place (US #994). Une place vide
; est desormais une 1ere selection valide : selon l'etat courant, le clic pose la
; selection, l'annule, part en erreur (deux sieges vides) ou lance le
; deplacement. Tous les chemins consomment le clic pour qu'il ne retombe pas sur
; le decor derriere le fantome.
Func Skills_UseSelectedHudActionSkillOnEmptyTable($iTableIndex)
    If Not Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
        Return False
    EndIf

    Local $iSkillId = Skills_GetSelectedHudActionSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    Local $iSelectedTable = Scene_GetSwapSelectedEmptyTable()
    If $iSelectedTable = $iTableIndex Then
        Scene_ClearSwapEmptyTableSelection()
        ; Cible retiree : actionSelect, comme pour un eleve (issue #1344).
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        Return True
    EndIf
    If $iSelectedTable >= 0 Then
        ; Deux sieges vides : la 1ere selection est conservee, le joueur n'a plus
        ; qu'a choisir une autre 2eme place.
        ErrorOverlay_Show("_Err_CantSwapEmptySeats")
        Return True
    EndIf

    Local $iSourceStudent = Student_GetActiveGlowSelectedIndex()
    If $iSourceStudent < 0 Then
        Scene_SelectSwapEmptyTable($iTableIndex)
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        Return True
    EndIf

    Local $bOk = Skills_UsePairSkillOnEmptyTable($iSkillId, $iSourceStudent, $iTableIndex)
    If $bOk Then ActionLock_OnActionSent()
    Return $bOk
EndFunc

; Clic sur une place, vide ou occupee, avec une action qui vise une place
; (« Déménageur », issue #1212).
Func Skills_UseSelectedHudActionSkillOnSeat($iTableIndex)
    Local $iSkillId = Skills_GetSelectedHudActionSkillId()
    If $iSkillId < 0 Or Not Skills_IsSeatTargetRequired($iSkillId) Then
        Return False
    EndIf

    Local $bOk = Skills_UseSeatSkill($iSkillId, $iTableIndex)
    If $bOk Then
        ActionLock_OnActionSent()
    Else
        ErrorOverlay_Show(($g_sSkillsLastError = $SKILLS_ERR_CANT_MOVE_TABLE) ? "_Err_CantMoveTable" : "_Err_StudentUnavailable")
    EndIf
    Return $bOk
EndFunc

; « Déménageur » (63 ; Solver, methode 4783, issue #1212) : la table visee,
; occupee ou non, avance d'un rang vers le tableau (MoveTableAnim_CanMoveTable).
Func Skills_UseSeatSkill($iSkillId, $iTableIndex)
    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        $g_sSkillsLastError = "Skill introuvable."
        Return False
    EndIf
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        $g_sSkillsLastError = "Place cible invalide."
        Return False
    EndIf
    If Not Skills_ValidateSkillBeforeApplyByIndex($iSkillIndex) Then
        Return False
    EndIf
    If Not MoveTableAnim_CanStart($iTableIndex) Then
        $g_sSkillsLastError = $SKILLS_ERR_CANT_MOVE_TABLE
        Return False
    EndIf

    ; La mise en scene se tourne vers l'eleve assis, s'il y en a un.
    Local $iOccupant = Int($g_aTables[$iTableIndex][$TABLE_OCCUPANT])
    If $iOccupant >= UBound($g_aStudents) Then $iOccupant = -1
    If SkillCast_TryStart($SKILL_CAST_KIND_SEAT, $iSkillIndex, $iSkillId, $iOccupant, $iTableIndex) Then
        Return True
    EndIf

    Return Skills_ApplySeatSkillNow($iSkillIndex, $iTableIndex)
EndFunc

; Corps d'application de Skills_UseSeatSkill, rejoue a la fin de la mise en
; scene (SkillCast_ApplyPending).
Func Skills_ApplySeatSkillNow($iSkillIndex, $iTableIndex)
    If Not MoveTableAnim_TryStart($iTableIndex) Then
        $g_sSkillsLastError = $SKILLS_ERR_CANT_MOVE_TABLE
        Return False
    EndIf
    Return Skills_FinalizeAppliedSkillByIndex($iSkillIndex)
EndFunc

Func Skills_TryUseHudActionSlot($iSlotIndex)
    Local $iSkillId = Skills_GetHudActionSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    If Skills_IsStudentClickTargetRequired($iSkillId) Or _
            SkillsModel_TargetRequiresTwoStudents(Skills_GetSkillTargetType($iSkillId)) Then
        Return False
    EndIf

    Return Skills_UseNoTargetSkill($iSkillId)
EndFunc

Func Skills_UseSelectedHudSkillOnStudent($iStudent)
    If Not Skills_IsSelectedHudSkillAwaitingStudentTarget() Then
        Return False
    EndIf

    Local $iSkillId = Skills_GetHudSlotSkillId($g_iHudSelectedIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Local $bOk = Skills_UseSkill($iSkillId, $iStudent)
    If $bOk Then
        ActionLock_OnActionSent()
    Else
        Skills_ShowTargetError($iSkillId, $iStudent)
    EndIf
    Return $bOk
EndFunc

; Overlay d'erreur (ErrorOverlay_Show, meme UX que les autres erreurs fonctionnelles)
; quand le cast d'un skill sur l'élève cliqué échoue : chouchou visé directement
; -> _Err_CantTargetPet, tout autre échec de ciblage -> _Err_StudentUnavailable
; (issue #717). « Déménageur » a le sien (Skills_UseSelectedHudActionSkillOnSeat).
Func Skills_ShowTargetError($iSkillId, $iStudent)
    Local $sKey = "_Err_StudentUnavailable"
    If Skills_IsFavoriteDirectTargetForbidden($iSkillId, $iStudent) Then
        $sKey = "_Err_CantTargetPet"
    EndIf

    ErrorOverlay_Show($sKey)
EndFunc

; Changement de place (US #998) : seul un eleve actif est deplacable -- ni battu,
; en retard, exclu ou aux toilettes, ni endormi, KO, tetanise, invisible, en
; travail personnel ou au coin (Solver, methode 4783 ; issue #1212). Le refus
; etait muet a tous les etages (Student_ToggleActiveGlowSelection et Skills_ValidatePairTargets se
; contentaient de rendre False) ; il passe desormais par l'overlay d'erreur
; commun, avec sa propre cle, distincte du _Err_StudentUnavailable des skills
; a cible simple.
Func Skills_ValidateSwapStudentAvailable($iStudent)
    If StudentAttacks_IsActive($iStudent, True) Then
        Return True
    EndIf

    ErrorOverlay_Show("_Err_CantSwapUnavailableStudent")
    Return False
EndFunc

Func Skills_TryUseHudSlot($iSlotIndex)
    ; Slot debug (US #1016) : ouvre le selecteur d'attaque, ne consomme aucun tour.
    If Skills_IsDebugAttackSlotIndex($iSlotIndex) Then
        Return DebugAttackPicker_Open()
    EndIf

    If Skills_IsLockedPurchaseSlotIndex($iSlotIndex) Then
        Return Skills_HandleLockedPurchaseSlot()
    EndIf

    Local $iSkillId = Skills_GetHudSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    If Skills_IsStudentClickTargetRequired($iSkillId) Then
        Return False
    EndIf

    Return Skills_UseNoTargetSkill($iSkillId)
EndFunc

Func Skills_SetEventTrigger($sTriggerKey, $iTurnsRemaining = 1)
    $g_sSkillsActiveEventTrigger = String($sTriggerKey)
    $g_iSkillsActiveEventTurnsRemaining = Int($iTurnsRemaining)
    $g_iSkillsActiveEventStudent = -1
    If $g_iSkillsActiveEventTurnsRemaining < 0 Then
        $g_iSkillsActiveEventTurnsRemaining = 0
    EndIf
    Skills_InvalidateVisibilityCache()
EndFunc

Func Skills_SetEventTriggerForStudent($sTriggerKey, $iStudent, $iTurnsRemaining = 1)
    Skills_SetEventTrigger($sTriggerKey, $iTurnsRemaining)
    $g_iSkillsActiveEventStudent = Int($iStudent)
    Skills_InvalidateVisibilityCache()
EndFunc

Func Skills_ClearEventTrigger()
    $g_sSkillsActiveEventTrigger = ""
    $g_iSkillsActiveEventTurnsRemaining = 0
    $g_iSkillsActiveEventStudent = -1
    Skills_InvalidateVisibilityCache()
EndFunc

Func Skills_InvalidateVisibilityCache()
    $g_sSkillsVisibilityCacheKey = ""
    ; Force un vrai refresh meme si on a deja rafraichi dans la frame courante.
    $g_iSkillsVisibilityCacheFrame = -1
    ; La main a change : le memo d'usabilite des slots HUD est perime (issue #565).
    Hud_InvalidateSlotUsableCache()
EndFunc

Func Skills_GetActiveEventTrigger()
    If Not Skills_EnsureActiveEventIsValid() Then
        Return ""
    EndIf
    Return String($g_sSkillsActiveEventTrigger)
EndFunc

Func Skills_GetActiveEventStudent()
    If Not Skills_EnsureActiveEventIsValid() Then
        Return -1
    EndIf
    Return Int($g_iSkillsActiveEventStudent)
EndFunc

Func Skills_DoesEventRequireActiveStudent($sTriggerKey)
    Switch StringLower(String($sTriggerKey))
        Case "student_hand_raised", "student_answer_requested"
            Return True
    EndSwitch
    Return False
EndFunc

Func Skills_EnsureActiveEventIsValid()
    If $g_sSkillsActiveEventTrigger = "" Or $g_iSkillsActiveEventTurnsRemaining <= 0 Then
        If $g_sSkillsActiveEventTrigger <> "" Or $g_iSkillsActiveEventTurnsRemaining <> 0 Or $g_iSkillsActiveEventStudent <> -1 Then
            Skills_ClearEventTrigger()
        EndIf
        Return False
    EndIf

    If Skills_DoesEventRequireActiveStudent($g_sSkillsActiveEventTrigger) Then
        If $g_iSkillsActiveEventStudent < 0 Or $g_iSkillsActiveEventStudent >= UBound($g_aStudents) Then
            Skills_ClearEventTrigger()
            Return False
        EndIf
        If Not State_IsStudentActive($g_iSkillsActiveEventStudent) Then
            Skills_ClearEventTrigger()
            Return False
        EndIf
    EndIf

    Return True
EndFunc

Func Skills_GetCurrentContext()
    If Scene_IsSchool() Then
        Return $SKILL_CONTEXT_IN_CLASS
    EndIf
    If Scene_IsStaffRoom() Then
        Return $SKILL_CONTEXT_TEACHER_LOUNGE
    EndIf
    Return $SKILL_CONTEXT_HOME
EndFunc

Func Skills_GetOffClassSlotSkillId($iSlotIndex)
    ; Arret maladie (game over) : aucune action inter-cours n'est disponible.
    ; On masque tous les slots de skills off-class (affichage HUD et clics) ;
    ; seul le bouton "Se lever !" (chrono) reste actif.
    If Mission_IsCurrentSceneSickLeave() Then
        Return -1
    EndIf

    Skills_RefreshVisibilityCache()

    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aSkillsCachedOffClassSkills) Then
        Return -1
    EndIf
    Return Int($g_aSkillsCachedOffClassSkills[$iSlotIndex])
EndFunc

; Nombre de slots off-class a parcourir pour le HUD (Hud_GetSkillSlotCount) :
; base sur la taille reelle de la main off-class, pour qu'une action de
; priorite basse (ex. arret maladie, conditionnee au HP) reste atteignable
; meme derriere d'autres actions fixes deja presentes.
Func Skills_GetOffClassSlotCount()
    If Mission_IsCurrentSceneSickLeave() Then
        Return 0
    EndIf

    Skills_RefreshVisibilityCache()
    Return UBound($g_aSkillsCachedOffClassSkills)
EndFunc

Func Skills_GetSchoolVisibleSkillCount()
    Skills_RefreshVisibilityCache()
    Local $iCount = UBound($g_aSkillsCachedSchoolVisible)
    If Not Skills_IsDebugRandomHandEnabled() And Skills_HasLockedPurchaseSlot() Then
        $iCount += 1
    EndIf
    ; Slot debug (US #1016) : un slot de plus, en fin de rangee.
    If Skills_IsDebugRandomHandEnabled() Then
        $iCount += 1
    EndIf
    Return $iCount
EndFunc

Func Skills_GetSchoolVisibleSkillId($iSlotIndex)
    Skills_RefreshVisibilityCache()

    ; Slot debug (US #1016) : aucun skill derriere cet index.
    If Skills_IsDebugAttackSlotIndex($iSlotIndex) Then
        Return -1
    EndIf

    If Not Skills_IsDebugRandomHandEnabled() And Skills_HasLockedPurchaseSlot() Then
        If $iSlotIndex = 0 Then
            Return 74
        EndIf
        $iSlotIndex -= 1
    EndIf

    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aSkillsCachedSchoolVisible) Then
        Return -1
    EndIf
    Return Int($g_aSkillsCachedSchoolVisible[$iSlotIndex])
EndFunc

Func Skills_CollectHudActionSkillIds(ByRef $aSkillIds)
    ReDim $aSkillIds[0]
    Local $aCandidates[0]
    If Not Skills_CollectSkillIdsByAvailability($SKILL_CONTEXT_IN_CLASS, $SKILL_MODE_FIXED_EVERY_TURN, $SKILL_SLOT_GROUP_COURSE_ACTIONS, $aCandidates, False) Then
        Return False
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($aCandidates) - 1
        Local $iSkillId = Int($aCandidates[$i])
        Local $iSkillIndex = Skills_GetIndexById($iSkillId)
        If $iSkillIndex < 0 Then
            ContinueLoop
        EndIf

        Local $sLogicKey = StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY]))
        If $sLogicKey = "select_favorite" Then
            Local $iFavoriteSkillId = Skills_GetFavoriteGrantedSkillId()
            If $iFavoriteSkillId >= 0 Then
                $iSkillId = $iFavoriteSkillId
                $iSkillIndex = Skills_GetIndexById($iSkillId)
                If $iSkillIndex < 0 Then
                    ContinueLoop
                EndIf
                $sLogicKey = StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY]))
            EndIf
        EndIf

        If $sLogicKey = "more_choices" Or $sLogicKey = "buy" Or $sLogicKey = "use_item_menu" Then
            ContinueLoop
        EndIf
        If Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ASSET_ID]) < 0 Then
            ContinueLoop
        EndIf
        If Not Skills_IsRuntimeImplementedByIndex($iSkillIndex) Then
            ContinueLoop
        EndIf
        If Skills_ContainsSkillId($aSkillIds, $iSkillId) Then
            ContinueLoop
        EndIf

        ReDim $aSkillIds[$iWrite + 1]
        $aSkillIds[$iWrite] = $iSkillId
        $iWrite += 1
        If $iWrite >= 2 Then
            ExitLoop
        EndIf
    Next

    Return ($iWrite > 0)
EndFunc

Func Skills_RefreshVisibilityCache()
    ; Garde par frame : la visibilite ne peut pas changer entre deux appels d'une
    ; meme frame (toute mutation passe par Skills_InvalidateVisibilityCache, qui
    ; remet le stamp a -1). On evite ainsi de reconstruire la cle O(skills) a
    ; chaque appel — le hit-test du HUD en fait des dizaines par frame.
    Local $iFrame = $g_tEngine[$ENGINE_FRAME_COUNTER]
    If $iFrame = $g_iSkillsVisibilityCacheFrame Then
        Return
    EndIf
    $g_iSkillsVisibilityCacheFrame = $iFrame

    ; Filet periodique (issue #565) : cache deja valide et pas encore l'heure
    ; du rattrapage -> on saute la reconstruction de la cle complete (~0,7 ms).
    ; Toute mutation immediate passe par Skills_InvalidateVisibilityCache (qui
    ; vide la cle, donc ne prend pas ce raccourci).
    $g_iSkillsVisibilityKeyFrames += 1
    If $g_sSkillsVisibilityCacheKey <> "" And $g_iSkillsVisibilityKeyFrames < 12 Then
        Return
    EndIf
    $g_iSkillsVisibilityKeyFrames = 0

    Local $sCacheKey = Skills_BuildVisibilityCacheKey()
    If $sCacheKey = $g_sSkillsVisibilityCacheKey Then
        Return
    EndIf

    ReDim $g_aSkillsCachedSchoolVisible[0]
    ReDim $g_aSkillsCachedHudActions[0]
    ReDim $g_aSkillsCachedOffClassSkills[0]
    $g_iSkillsCachedHudAddSkill = -1

    If Scene_IsSchool() Then
        Skills_RebuildSchoolVisibilityCache()
        ; Les actions speciales (deplacer eleves, choisir un chouchou) restent
        ; presentes meme en mode debug random hand (issue #356). Seul le bouton
        ; "plus d'actions" (more_choices) demeure masque en debug.
        Skills_CollectHudActionSkillIds($g_aSkillsCachedHudActions)
        If Not Skills_IsDebugRandomHandEnabled() Then
            If Not Skills_HasTemporaryTurnHandBonus() Then
                $g_iSkillsCachedHudAddSkill = Skills_FindMoreChoicesSkillId()
            EndIf
        EndIf
    Else
        Skills_CollectSkillIdsByAvailability(Skills_GetCurrentContext(), $SKILL_MODE_FIXED_EVERY_TURN, $SKILL_SLOT_GROUP_OFFCLASS_SKILLS, $g_aSkillsCachedOffClassSkills, True)
        ; Hub post-mission (maison, mission validee) : « corriger des exercices »
        ; n'a plus de cours precedent a noter, et l'arret maladie n'a plus de
        ; cours a remplacer ; on ne laisse que repos + partage (canape +
        ; ordinateur).
        If Not Mission_HasActive() Then
            Skills_RemoveOffClassSkillsByLogicKey("offclass_correct_copies")
            Skills_RemoveOffClassSkillsByLogicKey("offclass_sick_leave")
        EndIf
    EndIf

    $g_sSkillsVisibilityCacheKey = $sCacheKey
    Hud_ValidateSelection()
EndFunc

; Renvoie l'id de la competence off-class actuellement disponible au logic_key
; donne, ou -1 si aucune. Sert au survol des objets de la rest room (canape =
; offclass_rest, copies = offclass_correct_copies, ordi = offclass_share_experience) :
; comme la lecture passe par la main off-class reelle, une action masquee (ex.
; correct_copies dans le hub post-mission) renvoie -1, donc pas de popup.
Func Skills_GetOffClassSkillIdByLogicKey($sLogicKey)
    Skills_RefreshVisibilityCache()

    Local $sTarget = StringLower($sLogicKey)
    For $i = 0 To UBound($g_aSkillsCachedOffClassSkills) - 1
        Local $iSkillId = Int($g_aSkillsCachedOffClassSkills[$i])
        Local $iIdx = Skills_GetIndexById($iSkillId)
        If $iIdx >= 0 And StringLower(String($g_aSkillCache[$iIdx][$SKILL_DEF_LOGIC_KEY])) = $sTarget Then
            Return $iSkillId
        EndIf
    Next
    Return -1
EndFunc

; Retire de la main off-class toutes les competences au logic_key donne.
Func Skills_RemoveOffClassSkillsByLogicKey($sLogicKey)
    Local $iCount = UBound($g_aSkillsCachedOffClassSkills)
    If $iCount = 0 Then
        Return
    EndIf

    Local $aKept[$iCount]
    Local $iKept = 0
    For $i = 0 To $iCount - 1
        Local $iSkillId = Int($g_aSkillsCachedOffClassSkills[$i])
        Local $iIdx = Skills_GetIndexById($iSkillId)
        If $iIdx >= 0 And StringLower(String($g_aSkillCache[$iIdx][$SKILL_DEF_LOGIC_KEY])) = StringLower($sLogicKey) Then
            ContinueLoop
        EndIf
        $aKept[$iKept] = $iSkillId
        $iKept += 1
    Next
    ReDim $aKept[$iKept]
    $g_aSkillsCachedOffClassSkills = $aKept
EndFunc

Func Skills_BuildVisibilityCacheKey()
    Skills_EnsureActiveEventIsValid()

    Local $sKey = Skills_GetCurrentContext() & "|"
    ; Le hub post-mission masque « corriger des exercices » : la cle doit suivre
    ; l'etat de mission pour reconstruire la main off-class a la transition.
    $sKey &= (Mission_HasActive() ? 1 : 0) & "|"
    $sKey &= Int($g_bSkillsDebugRandomHandEnabled) & ":" & Int($g_iSkillsDebugRandomHandPage) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_LEVEL]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_MONEY_SPENT]) & "|"
    $sKey &= Int($g_tScene[$SCENE_TURN_ELAPSED]) & ":" & Int($g_tScene[$SCENE_TURN_MAX]) & "|"
    $sKey &= Int(Skills_GetBaseHandSize()) & ":" & Int($g_iProfSkillTempBonus) & ":" & Int(Skills_GetCurrentHandSize()) & "|"
    $sKey &= Save_JoinIntList($g_aProfTurnSkills) & "|"
    $sKey &= Int(Scene_GetProfItemCount(0)) & ":" & Int(Scene_GetProfItemCount(1)) & ":" & Int(Scene_GetProfItemCount(2)) & "|"
    $sKey &= Int(Skills_GetFavoriteStudentIndex()) & ":" & Int(Skills_GetFavoriteGrantedSkillId()) & "|"
    ; HP de James : l'arret maladie se grise et se degrise au seuil de la moitie
    ; (Skills_IsUseConditionMet) ; la cle suit donc le self-control, sinon le
    ; filet periodique (cf. Skills_RefreshVisibilityCache) ne verrait rien.
    $sKey &= Int($g_tScene[$SCENE_PROF_HP]) & ":" & Int($g_tScene[$SCENE_PROF_HP_MAX]) & "|"
    ; Cadeaux de Noel : « Ouvrir un cadeau » n'existe que s'il en reste (#1271).
    $sKey &= Int(XmasGift_GetStock()) & "|"
    $sKey &= StringLower($g_sSkillsActiveEventTrigger) & ":" & Int($g_iSkillsActiveEventTurnsRemaining) & ":" & Int($g_iSkillsActiveEventStudent) & "|"
    For $i = 0 To UBound($g_aSkillRuntime) - 1
        $sKey &= Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_ID]) & ":" & Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN]) & ","
    Next
    Return $sKey
EndFunc

Func Skills_RebuildSchoolVisibilityCache()
    If Skills_IsDebugRandomHandEnabled() Then
        Skills_DebugRebuildRandomHandVisibilityCache()
        Return
    EndIf

    Local $aEventSkillIds[0]
    Local $aRandomSkillIds[0]
    Local $iWrite = 0

    Skills_CollectSkillIdsByAvailability($SKILL_CONTEXT_EVENT, $SKILL_MODE_EVENT_TRIGGERED, $SKILL_SLOT_GROUP_EVENT_ACTIONS, $aEventSkillIds, True)
    Skills_CollectSkillIdsByAvailability($SKILL_CONTEXT_IN_CLASS, $SKILL_MODE_RANDOM_HAND, $SKILL_SLOT_GROUP_COURSE_SKILLS, $aRandomSkillIds, False)

    For $i = 0 To UBound($aEventSkillIds) - 1
        ReDim $g_aSkillsCachedSchoolVisible[$iWrite + 1]
        $g_aSkillsCachedSchoolVisible[$iWrite] = $aEventSkillIds[$i]
        $iWrite += 1
    Next

    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        Local $iSkillId = Int($g_aProfTurnSkills[$i])
        If $iSkillId < 0 Then
            ContinueLoop
        EndIf
        If Not Skills_ContainsSkillId($aRandomSkillIds, $iSkillId) Then
            ContinueLoop
        EndIf
        ReDim $g_aSkillsCachedSchoolVisible[$iWrite + 1]
        $g_aSkillsCachedSchoolVisible[$iWrite] = $iSkillId
        $iWrite += 1
    Next
EndFunc

Func Skills_IsDebugRandomHandEnabled()
    Return (Scene_IsSchool() And $g_bSkillsDebugRandomHandEnabled)
EndFunc

; Slot debug de declenchement d'attaque (US #1016) : index virtuel ajoute en FIN
; de rangee de competences quand le mode debug F1 est actif. Meme patron que le
; slot verrou (Skills_IsLockedPurchaseSlotIndex) : aucun skill derriere, juste
; quelques court-circuits sur l'asset, l'usabilite et le clic. Le cache debug ne
; porte jamais le slot verrou, l'index est donc simplement le dernier.
Func Skills_IsDebugAttackSlotIndex($iSlotIndex)
    If Not Skills_IsDebugRandomHandEnabled() Then
        Return False
    EndIf
    Skills_RefreshVisibilityCache()
    Return (Int($iSlotIndex) = UBound($g_aSkillsCachedSchoolVisible))
EndFunc

Func Skills_DebugSetRandomHandEnabled($bEnabled)
    $g_bSkillsDebugRandomHandEnabled = ($bEnabled <> 0)
    $g_iSkillsDebugRandomHandPage = 0
    Hud_ClearSelection()
    Skills_InvalidateVisibilityCache()
    ; Le bypass des cooldowns (issue #936) change l'usabilite des slots sans
    ; toucher a la cle scalaire du memo : on la casse explicitement, sinon un
    ; skill en cooldown resterait grise jusqu'au filet des 12 frames.
    Hud_InvalidateSlotUsableCache()
EndFunc

Func Skills_DebugToggleRandomHand()
    Skills_DebugSetRandomHandEnabled(Not $g_bSkillsDebugRandomHandEnabled)
EndFunc

Func Skills_DebugChangeRandomHandPage($iDelta)
    If Not $g_bSkillsDebugRandomHandEnabled Then
        Return
    EndIf

    Local $aSkillIds[0]
    Skills_DebugCollectRandomHandSkillIds($aSkillIds)
    Local $iPageCount = Skills_DebugGetRandomHandPageCount(UBound($aSkillIds))
    If $iPageCount <= 0 Then
        $g_iSkillsDebugRandomHandPage = 0
        Return
    EndIf

    $g_iSkillsDebugRandomHandPage += Int($iDelta)
    If $g_iSkillsDebugRandomHandPage < 0 Then
        $g_iSkillsDebugRandomHandPage = $iPageCount - 1
    ElseIf $g_iSkillsDebugRandomHandPage >= $iPageCount Then
        $g_iSkillsDebugRandomHandPage = 0
    EndIf

    Hud_ClearSelection()
    Skills_InvalidateVisibilityCache()
EndFunc

Func Skills_DebugGetRandomHandPageSize()
    Return $SKILLS_DEBUG_RANDOM_HAND_PAGE_SIZE
EndFunc

Func Skills_DebugGetRandomHandPageCount($iSkillCount)
    Local $iPageSize = Skills_DebugGetRandomHandPageSize()
    If $iPageSize < 1 Then
        $iPageSize = 1
    EndIf
    If $iSkillCount <= 0 Then
        Return 0
    EndIf
    Return Int(($iSkillCount + $iPageSize - 1) / $iPageSize)
EndFunc

Func Skills_DebugGetRandomHandPageLabel()
    If Not Skills_IsDebugRandomHandEnabled() Then
        Return ""
    EndIf

    Local $aSkillIds[0]
    Skills_DebugCollectRandomHandSkillIds($aSkillIds)
    Local $iCount = UBound($aSkillIds)
    If $iCount <= 0 Then
        Return "DEBUG RANDOM_HAND 0/0"
    EndIf

    Local $iPageCount = Skills_DebugGetRandomHandPageCount($iCount)
    Skills_DebugClampRandomHandPage($iPageCount)
    Return "DEBUG RANDOM_HAND " & ($g_iSkillsDebugRandomHandPage + 1) & "/" & $iPageCount
EndFunc

Func Skills_DebugClampRandomHandPage($iPageCount)
    If $iPageCount <= 0 Then
        $g_iSkillsDebugRandomHandPage = 0
        Return
    EndIf
    If $g_iSkillsDebugRandomHandPage < 0 Then
        $g_iSkillsDebugRandomHandPage = 0
    ElseIf $g_iSkillsDebugRandomHandPage >= $iPageCount Then
        $g_iSkillsDebugRandomHandPage = $iPageCount - 1
    EndIf
EndFunc

Func Skills_DebugRebuildRandomHandVisibilityCache()
    Local $aSkillIds[0]
    Skills_DebugCollectRandomHandSkillIds($aSkillIds)

    Local $iPageSize = Skills_DebugGetRandomHandPageSize()
    If $iPageSize < 1 Then
        $iPageSize = 1
    EndIf

    Local $iPageCount = Skills_DebugGetRandomHandPageCount(UBound($aSkillIds))
    Skills_DebugClampRandomHandPage($iPageCount)

    Local $iStart = $g_iSkillsDebugRandomHandPage * $iPageSize
    Local $iWrite = 0
    For $i = $iStart To UBound($aSkillIds) - 1
        If $iWrite >= $iPageSize Then
            ExitLoop
        EndIf
        ReDim $g_aSkillsCachedSchoolVisible[$iWrite + 1]
        $g_aSkillsCachedSchoolVisible[$iWrite] = $aSkillIds[$i]
        $iWrite += 1
    Next
EndFunc

Func Skills_DebugCollectRandomHandSkillIds(ByRef $aSkillIds)
    ReDim $aSkillIds[0]
    Local $aPriorities[0]

    For $i = 0 To UBound($g_aSkillAvailability) - 1
        If Int($g_aSkillAvailability[$i][$SKILL_AVAIL_ENABLED]) = 0 Then
            ContinueLoop
        EndIf
        If $g_aSkillAvailability[$i][$SKILL_AVAIL_CONTEXT] <> $SKILL_CONTEXT_IN_CLASS Then
            ContinueLoop
        EndIf
        If $g_aSkillAvailability[$i][$SKILL_AVAIL_MODE] <> $SKILL_MODE_RANDOM_HAND Then
            ContinueLoop
        EndIf
        If $g_aSkillAvailability[$i][$SKILL_AVAIL_SLOT_GROUP] <> $SKILL_SLOT_GROUP_COURSE_SKILLS Then
            ContinueLoop
        EndIf

        Local $iSkillId = Int($g_aSkillAvailability[$i][$SKILL_AVAIL_SKILL_ID])
        Local $iSkillIndex = Skills_GetIndexById($iSkillId)
        If $iSkillIndex < 0 Then
            ContinueLoop
        EndIf
        If Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ASSET_ID]) < 0 Then
            ContinueLoop
        EndIf
        If Skills_ContainsSkillId($aSkillIds, $iSkillId) Then
            ContinueLoop
        EndIf

        Skills_InsertSkillIdByPriority($aSkillIds, $aPriorities, $iSkillId, Int($g_aSkillAvailability[$i][$SKILL_AVAIL_PRIORITY]))
    Next

    Return (UBound($aSkillIds) > 0)
EndFunc

Func Skills_DebugCanUseRandomHandSkill($iSkillId)
    If Not Skills_IsDebugRandomHandEnabled() Then
        Return False
    EndIf

    Local $aSkillIds[0]
    Skills_DebugCollectRandomHandSkillIds($aSkillIds)
    Return Skills_ContainsSkillId($aSkillIds, $iSkillId)
EndFunc

; En mode debug (F1), les actions speciales presentes dans la rangee d'actions
; (deplacer eleves, choisir un chouchou, et l'action du chouchou deja choisi)
; doivent etre utilisables librement, sans contrainte de cout/cooldown/verrou,
; au meme titre que les skills du random hand (issue #356).
Func Skills_DebugCanUseHudActionSkill($iSkillId)
    If Not Skills_IsDebugRandomHandEnabled() Then
        Return False
    EndIf
    Return Skills_ContainsSkillId($g_aSkillsCachedHudActions, $iSkillId)
EndFunc

Func Skills_FindMoreChoicesSkillId()
    Local $aSkillIds[0]
    If Not Skills_CollectSkillIdsByAvailability($SKILL_CONTEXT_IN_CLASS, $SKILL_MODE_FIXED_EVERY_TURN, $SKILL_SLOT_GROUP_COURSE_ACTIONS, $aSkillIds, False) Then
        Return -1
    EndIf

    For $i = 0 To UBound($aSkillIds) - 1
        Local $iSkillIndex = Skills_GetIndexById($aSkillIds[$i])
        If $iSkillIndex < 0 Then
            ContinueLoop
        EndIf
        If StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY])) = "more_choices" And Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ASSET_ID]) >= 0 Then
            Return Int($aSkillIds[$i])
        EndIf
    Next

    Return -1
EndFunc

Func Skills_CollectSkillIdsByAvailability($sContext, $sMode, $sSlotGroup, ByRef $aSkillIds, $bUsableOnly = False)
    ReDim $aSkillIds[0]
    Local $iExcludedRandomSkillId = -1
    If $sContext = $SKILL_CONTEXT_IN_CLASS And $sMode = $SKILL_MODE_RANDOM_HAND And $sSlotGroup = $SKILL_SLOT_GROUP_COURSE_SKILLS Then
        $iExcludedRandomSkillId = Skills_GetFavoriteGrantedSkillId()
    EndIf

    Local $aCandidates[0]
    If Skills_TryGetStaticAvailabilityCandidates($sContext, $sMode, $sSlotGroup, $aCandidates) Then
        For $i = 0 To UBound($aCandidates) - 1
            Local $iSkillId = Int($aCandidates[$i])
            If $iExcludedRandomSkillId >= 0 And $iSkillId = $iExcludedRandomSkillId Then
                ContinueLoop
            EndIf
            If Skills_GetIndexById($iSkillId) < 0 Then
                ContinueLoop
            EndIf
            If Not Skills_IsUnlocked($iSkillId) Then
                ContinueLoop
            EndIf
            If Not Skills_IsAvailabilityResolvedForSkill($iSkillId, $sContext, $sMode, $sSlotGroup) Then
                ContinueLoop
            EndIf
            If $bUsableOnly And Not Skills_IsSkillUsableForListing($iSkillId) Then
                ContinueLoop
            EndIf

            Local $iCount = UBound($aSkillIds)
            ReDim $aSkillIds[$iCount + 1]
            $aSkillIds[$iCount] = $iSkillId
        Next
        Return (UBound($aSkillIds) > 0)
    EndIf

    Local $aPriorities[0]
    For $i = 0 To UBound($g_aSkillAvailability) - 1
        If Int($g_aSkillAvailability[$i][$SKILL_AVAIL_ENABLED]) = 0 Then
            ContinueLoop
        EndIf
        If $sContext <> "" And $g_aSkillAvailability[$i][$SKILL_AVAIL_CONTEXT] <> $sContext Then
            ContinueLoop
        EndIf
        If $sMode <> "" And $g_aSkillAvailability[$i][$SKILL_AVAIL_MODE] <> $sMode Then
            ContinueLoop
        EndIf
        If $sSlotGroup <> "" And $g_aSkillAvailability[$i][$SKILL_AVAIL_SLOT_GROUP] <> $sSlotGroup Then
            ContinueLoop
        EndIf

        Local $iSkillId = Int($g_aSkillAvailability[$i][$SKILL_AVAIL_SKILL_ID])
        If $iExcludedRandomSkillId >= 0 And $iSkillId = $iExcludedRandomSkillId Then
            ContinueLoop
        EndIf
        If Skills_GetIndexById($iSkillId) < 0 Then
            ContinueLoop
        EndIf
        If Not Skills_IsUnlocked($iSkillId) Then
            ContinueLoop
        EndIf
        If Not Skills_IsAvailabilityConditionMet($g_aSkillAvailability[$i][$SKILL_AVAIL_CONDITION_KEY], $iSkillId) Then
            ContinueLoop
        EndIf
        If Not Skills_IsAvailabilityTriggerMet($g_aSkillAvailability[$i][$SKILL_AVAIL_TRIGGER_KEY], $iSkillId) Then
            ContinueLoop
        EndIf
        If $bUsableOnly And Not Skills_IsSkillUsableForListing($iSkillId) Then
            ContinueLoop
        EndIf

        Skills_InsertSkillIdByPriority($aSkillIds, $aPriorities, $iSkillId, Int($g_aSkillAvailability[$i][$SKILL_AVAIL_PRIORITY]))
    Next

    Return (UBound($aSkillIds) > 0)
EndFunc

Func Skills_BuildStaticIndexes()
    Local $iMaxSkillId = -1
    For $i = 0 To UBound($g_aSkillCache) - 1
        If Int($g_aSkillCache[$i][$SKILL_DEF_ID]) > $iMaxSkillId Then
            $iMaxSkillId = Int($g_aSkillCache[$i][$SKILL_DEF_ID])
        EndIf
    Next

    If $iMaxSkillId < 0 Then
        ReDim $g_aSkillIdToIndex[0]
        ReDim $g_aSkillAvailabilityStart[0]
        ReDim $g_aSkillAvailabilityCount[0]
        ReDim $g_aSkillUnlockStart[0]
        ReDim $g_aSkillUnlockCount[0]
        ReDim $g_aSkillEffectStart[0]
        ReDim $g_aSkillEffectCount[0]
    Else
        ReDim $g_aSkillIdToIndex[$iMaxSkillId + 1]
        ReDim $g_aSkillAvailabilityStart[$iMaxSkillId + 1]
        ReDim $g_aSkillAvailabilityCount[$iMaxSkillId + 1]
        ReDim $g_aSkillUnlockStart[$iMaxSkillId + 1]
        ReDim $g_aSkillUnlockCount[$iMaxSkillId + 1]
        ReDim $g_aSkillEffectStart[$iMaxSkillId + 1]
        ReDim $g_aSkillEffectCount[$iMaxSkillId + 1]
        For $i = 0 To UBound($g_aSkillIdToIndex) - 1
            $g_aSkillIdToIndex[$i] = -1
            $g_aSkillAvailabilityStart[$i] = -1
            $g_aSkillAvailabilityCount[$i] = 0
            $g_aSkillUnlockStart[$i] = -1
            $g_aSkillUnlockCount[$i] = 0
            $g_aSkillEffectStart[$i] = -1
            $g_aSkillEffectCount[$i] = 0
        Next
        For $i = 0 To UBound($g_aSkillCache) - 1
            $g_aSkillIdToIndex[Int($g_aSkillCache[$i][$SKILL_DEF_ID])] = $i
        Next
    EndIf

    Skills_BuildSkillRowIndex($g_aSkillAvailability, $SKILL_AVAIL_SKILL_ID, $g_aSkillAvailabilityStart, $g_aSkillAvailabilityCount)
    Skills_BuildSkillRowIndex($g_aSkillUnlocks, $SKILL_UNLOCK_SKILL_ID, $g_aSkillUnlockStart, $g_aSkillUnlockCount)
    Skills_BuildSkillRowIndex($g_aSkillEffects, $SKILL_EFFECT_SKILL_ID, $g_aSkillEffectStart, $g_aSkillEffectCount)

    ReDim $g_aSkillAvailCourseSkills[0]
    ReDim $g_aSkillAvailCourseActions[0]
    ReDim $g_aSkillAvailEventActions[0]
    ReDim $g_aSkillAvailFavoriteActions[0]
    ReDim $g_aSkillAvailTeacherLounge[0]
    ReDim $g_aSkillAvailHome[0]

    Local $aPriorCourseSkills[0]
    Local $aPriorCourseActions[0]
    Local $aPriorEventActions[0]
    Local $aPriorFavoriteActions[0]
    Local $aPriorTeacherLounge[0]
    Local $aPriorHome[0]

    For $i = 0 To UBound($g_aSkillAvailability) - 1
        If Int($g_aSkillAvailability[$i][$SKILL_AVAIL_ENABLED]) = 0 Then
            ContinueLoop
        EndIf

        Local $iSkillId = Int($g_aSkillAvailability[$i][$SKILL_AVAIL_SKILL_ID])
        Local $iPriority = Int($g_aSkillAvailability[$i][$SKILL_AVAIL_PRIORITY])
        Local $sContext = $g_aSkillAvailability[$i][$SKILL_AVAIL_CONTEXT]
        Local $sMode = $g_aSkillAvailability[$i][$SKILL_AVAIL_MODE]
        Local $sSlotGroup = $g_aSkillAvailability[$i][$SKILL_AVAIL_SLOT_GROUP]

        If $sContext = $SKILL_CONTEXT_IN_CLASS And $sMode = $SKILL_MODE_RANDOM_HAND And $sSlotGroup = $SKILL_SLOT_GROUP_COURSE_SKILLS Then
            Skills_InsertSkillIdByPriority($g_aSkillAvailCourseSkills, $aPriorCourseSkills, $iSkillId, $iPriority)
        ElseIf $sContext = $SKILL_CONTEXT_IN_CLASS And $sMode = $SKILL_MODE_FIXED_EVERY_TURN And $sSlotGroup = $SKILL_SLOT_GROUP_COURSE_ACTIONS Then
            Skills_InsertSkillIdByPriority($g_aSkillAvailCourseActions, $aPriorCourseActions, $iSkillId, $iPriority)
        ElseIf $sContext = $SKILL_CONTEXT_EVENT And $sMode = $SKILL_MODE_EVENT_TRIGGERED And $sSlotGroup = $SKILL_SLOT_GROUP_EVENT_ACTIONS Then
            Skills_InsertSkillIdByPriority($g_aSkillAvailEventActions, $aPriorEventActions, $iSkillId, $iPriority)
        ElseIf $sContext = $SKILL_CONTEXT_IN_CLASS And $sMode = $SKILL_MODE_FAVORITE_GRANTED And $sSlotGroup = $SKILL_SLOT_GROUP_FAVORITE_ACTIONS Then
            Skills_InsertSkillIdByPriority($g_aSkillAvailFavoriteActions, $aPriorFavoriteActions, $iSkillId, $iPriority)
        ElseIf $sContext = $SKILL_CONTEXT_TEACHER_LOUNGE And $sMode = $SKILL_MODE_FIXED_EVERY_TURN And $sSlotGroup = $SKILL_SLOT_GROUP_OFFCLASS_SKILLS Then
            Skills_InsertSkillIdByPriority($g_aSkillAvailTeacherLounge, $aPriorTeacherLounge, $iSkillId, $iPriority)
        ElseIf $sContext = $SKILL_CONTEXT_HOME And $sMode = $SKILL_MODE_FIXED_EVERY_TURN And $sSlotGroup = $SKILL_SLOT_GROUP_OFFCLASS_SKILLS Then
            Skills_InsertSkillIdByPriority($g_aSkillAvailHome, $aPriorHome, $iSkillId, $iPriority)
        EndIf
    Next
EndFunc

Func Skills_BuildSkillRowIndex(ByRef $aRows, $iSkillIdColumn, ByRef $aStartIndex, ByRef $aCountIndex)
    For $i = 0 To UBound($aRows) - 1
        Local $iSkillId = Int($aRows[$i][$iSkillIdColumn])
        If $iSkillId < 0 Or $iSkillId >= UBound($aStartIndex) Then
            ContinueLoop
        EndIf
        If Int($aStartIndex[$iSkillId]) < 0 Then
            $aStartIndex[$iSkillId] = $i
        EndIf
        $aCountIndex[$iSkillId] += 1
    Next
EndFunc

Func Skills_TryGetStaticAvailabilityCandidates($sContext, $sMode, $sSlotGroup, ByRef $aSkillIds)
    If $sContext = $SKILL_CONTEXT_IN_CLASS And $sMode = $SKILL_MODE_RANDOM_HAND And $sSlotGroup = $SKILL_SLOT_GROUP_COURSE_SKILLS Then
        Return Skills_CopyIntArray($g_aSkillAvailCourseSkills, $aSkillIds)
    EndIf
    If $sContext = $SKILL_CONTEXT_IN_CLASS And $sMode = $SKILL_MODE_FIXED_EVERY_TURN And $sSlotGroup = $SKILL_SLOT_GROUP_COURSE_ACTIONS Then
        Return Skills_CopyIntArray($g_aSkillAvailCourseActions, $aSkillIds)
    EndIf
    If $sContext = $SKILL_CONTEXT_EVENT And $sMode = $SKILL_MODE_EVENT_TRIGGERED And $sSlotGroup = $SKILL_SLOT_GROUP_EVENT_ACTIONS Then
        Return Skills_CopyIntArray($g_aSkillAvailEventActions, $aSkillIds)
    EndIf
    If $sContext = $SKILL_CONTEXT_IN_CLASS And $sMode = $SKILL_MODE_FAVORITE_GRANTED And $sSlotGroup = $SKILL_SLOT_GROUP_FAVORITE_ACTIONS Then
        Return Skills_CopyIntArray($g_aSkillAvailFavoriteActions, $aSkillIds)
    EndIf
    If $sContext = $SKILL_CONTEXT_TEACHER_LOUNGE And $sMode = $SKILL_MODE_FIXED_EVERY_TURN And $sSlotGroup = $SKILL_SLOT_GROUP_OFFCLASS_SKILLS Then
        Return Skills_CopyIntArray($g_aSkillAvailTeacherLounge, $aSkillIds)
    EndIf
    If $sContext = $SKILL_CONTEXT_HOME And $sMode = $SKILL_MODE_FIXED_EVERY_TURN And $sSlotGroup = $SKILL_SLOT_GROUP_OFFCLASS_SKILLS Then
        Return Skills_CopyIntArray($g_aSkillAvailHome, $aSkillIds)
    EndIf

    ReDim $aSkillIds[0]
    Return False
EndFunc

Func Skills_CopyIntArray(ByRef $aSource, ByRef $aTarget)
    ReDim $aTarget[UBound($aSource)]
    For $i = 0 To UBound($aSource) - 1
        $aTarget[$i] = $aSource[$i]
    Next
    Return (UBound($aTarget) > 0)
EndFunc

Func Skills_IsAvailabilityResolvedForSkill($iSkillId, $sContext, $sMode, $sSlotGroup)
    Local $iStart = Skills_GetIndexedRowStart($g_aSkillAvailabilityStart, $iSkillId)
    Local $iCount = Skills_GetIndexedRowCount($g_aSkillAvailabilityCount, $iSkillId)
    If $iStart < 0 Or $iCount <= 0 Then
        Return False
    EndIf

    For $i = $iStart To $iStart + $iCount - 1
        If $sContext <> "" And $g_aSkillAvailability[$i][$SKILL_AVAIL_CONTEXT] <> $sContext Then
            ContinueLoop
        EndIf
        If $sMode <> "" And $g_aSkillAvailability[$i][$SKILL_AVAIL_MODE] <> $sMode Then
            ContinueLoop
        EndIf
        If $sSlotGroup <> "" And $g_aSkillAvailability[$i][$SKILL_AVAIL_SLOT_GROUP] <> $sSlotGroup Then
            ContinueLoop
        EndIf
        If Not Skills_IsAvailabilityConditionMet($g_aSkillAvailability[$i][$SKILL_AVAIL_CONDITION_KEY], $iSkillId) Then
            ContinueLoop
        EndIf
        If Not Skills_IsAvailabilityTriggerMet($g_aSkillAvailability[$i][$SKILL_AVAIL_TRIGGER_KEY], $iSkillId) Then
            ContinueLoop
        EndIf
        Return True
    Next

    Return False
EndFunc

Func Skills_GetIndexedRowStart(ByRef $aIndex, $iSkillId)
    $iSkillId = Int($iSkillId)
    If $iSkillId < 0 Or $iSkillId >= UBound($aIndex) Then
        Return -1
    EndIf
    Return Int($aIndex[$iSkillId])
EndFunc

Func Skills_GetIndexedRowCount(ByRef $aIndex, $iSkillId)
    $iSkillId = Int($iSkillId)
    If $iSkillId < 0 Or $iSkillId >= UBound($aIndex) Then
        Return 0
    EndIf
    Return Int($aIndex[$iSkillId])
EndFunc

Func Skills_InsertSkillIdByPriority(ByRef $aSkillIds, ByRef $aPriorities, $iSkillId, $iPriority)
    If Skills_ContainsSkillId($aSkillIds, $iSkillId) Then
        Return
    EndIf

    Local $iCount = UBound($aSkillIds)
    ReDim $aSkillIds[$iCount + 1]
    ReDim $aPriorities[$iCount + 1]

    Local $iInsertAt = $iCount
    For $i = 0 To $iCount - 1
        If Int($aPriorities[$i]) > Int($iPriority) Then
            $iInsertAt = $i
            ExitLoop
        EndIf
    Next

    For $i = $iCount To $iInsertAt + 1 Step -1
        $aSkillIds[$i] = $aSkillIds[$i - 1]
        $aPriorities[$i] = $aPriorities[$i - 1]
    Next

    $aSkillIds[$iInsertAt] = Int($iSkillId)
    $aPriorities[$iInsertAt] = Int($iPriority)
EndFunc

Func Skills_IsUnlocked($iSkillId)
    Local $bHasRule = False
    Local $iStart = Skills_GetIndexedRowStart($g_aSkillUnlockStart, $iSkillId)
    Local $iCount = Skills_GetIndexedRowCount($g_aSkillUnlockCount, $iSkillId)
    If $iStart < 0 Or $iCount <= 0 Then
        Return True
    EndIf

    For $i = $iStart To $iStart + $iCount - 1
        If Int($g_aSkillUnlocks[$i][$SKILL_UNLOCK_ENABLED]) = 0 Then
            ContinueLoop
        EndIf

        $bHasRule = True
        Switch $g_aSkillUnlocks[$i][$SKILL_UNLOCK_TYPE]
            Case $SKILL_UNLOCK_DEFAULT
                Return True
            Case $SKILL_UNLOCK_LEVEL
                If Int($g_tScene[$SCENE_PROF_LEVEL]) >= Int($g_aSkillUnlocks[$i][$SKILL_UNLOCK_VALUE]) Then
                    Return True
                EndIf
            Case $SKILL_UNLOCK_CHOICE
                If SkillChoice_IsActiveSkillChosen($iSkillId) Then
                    Return True
                EndIf
        EndSwitch
    Next

    Return (Not $bHasRule)
EndFunc

Func Skills_MatchesCurrentContext($iSkillId)
    Local $sContext = Skills_GetCurrentContext()
    Local $iStart = Skills_GetIndexedRowStart($g_aSkillAvailabilityStart, $iSkillId)
    Local $iCount = Skills_GetIndexedRowCount($g_aSkillAvailabilityCount, $iSkillId)
    If $iStart < 0 Or $iCount <= 0 Then
        Return False
    EndIf

    For $i = $iStart To $iStart + $iCount - 1
        If Int($g_aSkillAvailability[$i][$SKILL_AVAIL_ENABLED]) = 0 Then
            ContinueLoop
        EndIf
        If Not Skills_DoesAvailabilityMatchSceneContext($g_aSkillAvailability[$i][$SKILL_AVAIL_CONTEXT], $sContext) Then
            ContinueLoop
        EndIf
        If Not Skills_IsAvailabilityConditionMet($g_aSkillAvailability[$i][$SKILL_AVAIL_CONDITION_KEY], $iSkillId) Then
            ContinueLoop
        EndIf
        Return Skills_IsAvailabilityTriggerMet($g_aSkillAvailability[$i][$SKILL_AVAIL_TRIGGER_KEY], $iSkillId)
    Next

    Return False
EndFunc

Func Skills_AreTriggersValidForCurrentContext($iSkillId)
    Local $sContext = Skills_GetCurrentContext()
    Local $iStart = Skills_GetIndexedRowStart($g_aSkillAvailabilityStart, $iSkillId)
    Local $iCount = Skills_GetIndexedRowCount($g_aSkillAvailabilityCount, $iSkillId)
    If $iStart < 0 Or $iCount <= 0 Then
        Return False
    EndIf

    For $i = $iStart To $iStart + $iCount - 1
        If Int($g_aSkillAvailability[$i][$SKILL_AVAIL_ENABLED]) = 0 Then
            ContinueLoop
        EndIf
        If Not Skills_DoesAvailabilityMatchSceneContext($g_aSkillAvailability[$i][$SKILL_AVAIL_CONTEXT], $sContext) Then
            ContinueLoop
        EndIf
        If Skills_IsAvailabilityConditionMet($g_aSkillAvailability[$i][$SKILL_AVAIL_CONDITION_KEY], $iSkillId) Then
            Return Skills_IsAvailabilityTriggerMet($g_aSkillAvailability[$i][$SKILL_AVAIL_TRIGGER_KEY], $iSkillId)
        EndIf
    Next

    Return False
EndFunc

Func Skills_IsAvailabilityConditionMet($sConditionKey, $iSkillId = -1)
    $sConditionKey = StringLower(String($sConditionKey))
    Switch $sConditionKey
        Case "", "always"
            Return True
        Case "teacher_turn"
            Return Scene_IsSchool()
        Case "teacher_lounge"
            Return Scene_IsStaffRoom()
        Case "home"
            Return (Not Scene_IsSchool() And Not Scene_IsStaffRoom())
        Case "no_item_stock"
            Return (Scene_GetProfItemCount(0) <= 0 Or Scene_GetProfItemCount(1) <= 0 Or Scene_GetProfItemCount(2) <= 0)
        Case "has_favorite"
            Return Skills_HasFavoriteStudent()
        Case "has_xmas_gift"
            ; « Ouvrir un cadeau » : au moins un cadeau de Noel en stock (#1271).
            Return XmasGiftRules_CanOpen(XmasGift_GetStock())
    EndSwitch

    Return False
EndFunc

Func Skills_DoesAvailabilityMatchSceneContext($sAvailabilityContext, $sCurrentContext)
    If $sAvailabilityContext = $sCurrentContext Then
        Return True
    EndIf

    If $sAvailabilityContext = $SKILL_CONTEXT_EVENT And $sCurrentContext = $SKILL_CONTEXT_IN_CLASS Then
        Return True
    EndIf

    Return False
EndFunc

Func Skills_IsAvailabilityTriggerMet($sTriggerKey, $iSkillId = -1)
    $sTriggerKey = StringLower(String($sTriggerKey))
    If $sTriggerKey = "" Then
        Return True
    EndIf

    If $sTriggerKey = "favorite_selected" Then
        If $iSkillId < 0 Then
            Return Skills_HasFavoriteStudent()
        EndIf
        Return (Skills_GetFavoriteGrantedSkillId() = Int($iSkillId))
    EndIf

    If StringLower(Skills_GetActiveEventTrigger()) = $sTriggerKey Then
        Return True
    EndIf

    Return False
EndFunc

Func Skills_IsSkillUsableForListing($iSkillId)
    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        Return False
    EndIf
    If Skills_GetCooldownRemaining($iSkillId) > 0 Then
        Return False
    EndIf
    If Not Skills_HasEnoughCost($g_aSkillCache[$iSkillIndex][$SKILL_DEF_COST]) Then
        Return False
    EndIf
    Return Skills_IsRuntimeImplementedByIndex($iSkillIndex)
EndFunc

Func Skills_IsRuntimeImplementedByIndex($iSkillIndex)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        Return False
    EndIf

    Local $sEffectMode = StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_EFFECT_MODE]))
    Switch $sEffectMode
        Case $SKILL_EFFECT_MODE_DIRECT
            Return Skills_HasOnUseEffectRows($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ID])
        Case $SKILL_EFFECT_MODE_SCRIPTED
            Return Skills_IsSupportedScriptedLogic($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY])
    EndSwitch

    Return False
EndFunc

Func Skills_HasOnUseEffectRows($iSkillId)
    Local $iStart = Skills_GetIndexedRowStart($g_aSkillEffectStart, $iSkillId)
    Local $iCount = Skills_GetIndexedRowCount($g_aSkillEffectCount, $iSkillId)
    If $iStart < 0 Or $iCount <= 0 Then
        Return False
    EndIf

    For $i = $iStart To $iStart + $iCount - 1
        If $g_aSkillEffects[$i][$SKILL_EFFECT_TIMING] = "on_use" Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func Skills_IsSupportedScriptedLogic($sLogicKey)
    Switch StringLower(String($sLogicKey))
        Case "event_hand_raise", "event_answer", "pick_up", "buy", "more_choices", "select_favorite", _
                "swap_students", "counter_attack", "offclass_rest", "offclass_correct_copies", "offclass_share_experience", "offclass_go_to_class", _
                "offclass_sick_leave", "offclass_change_assistants", "offclass_open_gift", "add_actions", "assistant", "move_table"
            Return True
    EndSwitch
    Return False
EndFunc

Func Skills_ApplySkillByIndex($iSkillIndex, $iTargetStudent)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        Return False
    EndIf

    CourseAssistant_BeginTeacherAction()
    ; Portee du drapeau "tour deja pris en charge par l'action" (issue #812) :
    ; une utilisation de skill. Une action d'intercours lancee par un clic sur
    ; l'asset l'a peut-etre laisse arme, il ne doit pas fausser ce skill-ci.
    $g_bOffClassTurnHandled = False
    Local $sEffectMode = StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_EFFECT_MODE]))
    Local $bResult = False
    Switch $sEffectMode
        Case $SKILL_EFFECT_MODE_DIRECT
            $bResult = Skills_ApplyDirectEffectsByIndex($iSkillIndex, $iTargetStudent)
        Case $SKILL_EFFECT_MODE_SCRIPTED
            $bResult = Skills_ApplyScriptedLogicByIndex($iSkillIndex, $iTargetStudent)
    EndSwitch

    CourseAssistant_EndTeacherAction($bResult)
    Return $bResult
EndFunc

Func Skills_ApplyDirectEffectsByIndex($iSkillIndex, $iTargetStudent)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        Return False
    EndIf

    Local $iSkillId = Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ID])
    Local $bApplied = False
    Local $iPostStateStudent = Skills_GetSingleFocusedConcentrationStudent($iSkillId, $iTargetStudent)
    Local $iStart = Skills_GetIndexedRowStart($g_aSkillEffectStart, $iSkillId)
    Local $iCount = Skills_GetIndexedRowCount($g_aSkillEffectCount, $iSkillId)
    If $iStart < 0 Or $iCount <= 0 Then
        $g_sSkillsLastError = "Effet direct non implemente."
        Return False
    EndIf

    ; REGLE GENERALE DES EFFETS MULTI-ELEVES (#972) : toute ligne qui vise la
    ; SELECTION passe par la file sequencee, quelle que soit sa nature -- perte
    ; de betise, retrait ou gain d'ennui, etat pose, effet scripte. Les eleves
    ; sont servis un par un, $SEQUENCED_STEP_MS d'ecart, dans l'ordre
    ; geometrique. On met ces lignes de cote ici ; celles qui visent autre chose
    ; (la classe entiere, James) suivent le chemin immediat juste en dessous.
    Local $aSequenced[0]
    Skills_CollectSequencedEffectRows($iStart, $iCount, $iTargetStudent, $aSequenced)

    For $i = $iStart To $iStart + $iCount - 1
        If $g_aSkillEffects[$i][$SKILL_EFFECT_TIMING] <> "on_use" Then
            ContinueLoop
        EndIf
        If Not Skills_IsEffectConditionMet($g_aSkillEffects[$i][$SKILL_EFFECT_CONDITION_KEY], $iTargetStudent) Then
            ContinueLoop
        EndIf
        If Skills_IsEffectRowInList($i, $aSequenced) Then
            ContinueLoop
        EndIf
        If Not Skills_ApplyEffectRowByIndex($i, $iTargetStudent) Then
            Return False
        EndIf
        $bApplied = True
    Next

    If UBound($aSequenced) > 0 Then
        If Skills_ApplySequencedEffectRows($iSkillId, $iTargetStudent, $aSequenced) Then
            $bApplied = True
        EndIf
    EndIf

    If $bApplied Then
        Return Skills_ApplyDirectPostProcessing($iSkillId, $iTargetStudent, $iPostStateStudent)
    EndIf

    $g_sSkillsLastError = "Effet direct non implemente."
    Return False
EndFunc

Func Skills_ApplyDirectPostProcessing($iSkillId, $iTargetStudent, $iPostStateStudent = -1)
    Switch Int($iSkillId)
        Case 3, 16
            Return Skills_HandleSingleFocusedConcentration($iPostStateStudent)
    EndSwitch

    Return True
EndFunc

; Lignes d'effet a poser eleve par eleve : TOUTES celles qui visent la selection
; (#972). Une cible unique en fait partie -- elle n'a qu'une entree, mais elle
; passe par la meme file, ce qui evite d'avoir deux chemins d'application selon
; le nombre de cibles.
; Les lignes qui visent autre chose que la selection (classe entiere, James)
; n'ont aucun eleve a balayer et gardent le chemin immediat.
; La condition de ligne est evaluee sur l'ancre, comme dans le chemin generique.
Func Skills_CollectSequencedEffectRows($iStart, $iCount, $iAnchorStudent, ByRef $aEffectRows)
    ReDim $aEffectRows[0]
    For $i = $iStart To $iStart + $iCount - 1
        If $g_aSkillEffects[$i][$SKILL_EFFECT_TIMING] <> "on_use" Then
            ContinueLoop
        EndIf
        If StringLower(String($g_aSkillEffects[$i][$SKILL_EFFECT_TARGET])) <> "selected" Then
            ContinueLoop
        EndIf
        If Not Skills_IsEffectConditionMet($g_aSkillEffects[$i][$SKILL_EFFECT_CONDITION_KEY], $iAnchorStudent) Then
            ContinueLoop
        EndIf
        ReDim $aEffectRows[UBound($aEffectRows) + 1]
        $aEffectRows[UBound($aEffectRows) - 1] = $i
    Next
EndFunc

; True si le lot enfile inflige des degats DIRECTS a l'eleve, c'est-a-dire les
; lignes qui passent par Skills_ApplyTeacherDirectLife(2)Damage donc par
; CourseAssistant_ModifyDirectDamageToStudent. C'est la seule famille d'effets
; qui consomme une charge de twinoide : une competence sans degat ne doit pas
; l'entamer, ce que l'ancien chemin synchrone garantissait de fait.
Func Skills_SequencedRowsDealDirectDamage(ByRef $aEffectRows)
    For $i = 0 To UBound($aEffectRows) - 1
        Local $iIndex = Int($aEffectRows[$i])
        If StringLower(String($g_aSkillEffects[$iIndex][$SKILL_EFFECT_TYPE])) <> "stat" Then
            ContinueLoop
        EndIf
        If StringLower(String($g_aSkillEffects[$iIndex][$SKILL_EFFECT_OPERATOR])) <> "sub" Then
            ContinueLoop
        EndIf
        If String($g_aSkillEffects[$iIndex][$SKILL_EFFECT_EXTRA]) = $SKILL_EFFECT_EXTRA_NO_BONUS Then
            ContinueLoop
        EndIf
        Local $sStat = StringLower(String($g_aSkillEffects[$iIndex][$SKILL_EFFECT_STAT]))
        If $sStat = "life" Or $sStat = "life2" Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Certains effets scriptes savent REFUSER (eleve deja sorti...). Tant qu'ils
; etaient appliques dans la foulee, leur False refusait la competence et le joueur voyait l'erreur ; enfiles, leur echec
; tombe trois frames plus tard, sang-froid et cooldown deja payes. On rejoue
; donc leur garde ICI, avant tout enfilage. True par defaut : un effet qui ne
; sait pas refuser n'a rien a valider.
Func Skills_CanApplySequencedRow($iEffectIndex, $iStudent)
    Switch StringLower(String($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_TYPE]))
        Case "exclude"
            If Not State_IsStudentActive($iStudent) Then
                $g_sSkillsLastError = "Eleve indisponible."
                Return False
            EndIf
    EndSwitch

    Return True
EndFunc

Func Skills_IsEffectRowInList($iEffectIndex, ByRef $aEffectRows)
    For $i = 0 To UBound($aEffectRows) - 1
        If Int($aEffectRows[$i]) = Int($iEffectIndex) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Enfile les effets d'une action eleve par eleve (#609, #844, #850, generalise
; par l'US #972). L'ordre est ELEVE-MAJEUR : toutes les lignes d'effet d'un
; meme eleve tombent ensemble -- seule la premiere porte le delai, les suivantes
; sont enfilees a 0 -- puis on passe a l'eleve suivant, $SEQUENCED_STEP_MS plus
; tard.
;
; Le premier eleve n'est PAS applique a part : il est enfile comme les autres, a
; cadence 0, et tombe donc a la frame suivante. C'est ce qui donne un chemin
; unique, et ce qui laisse l'animation de gain d'XP d'un eleve battu passer
; devant les suivants (garde de Skills_UpdatePendingSequencedAttacks).
;
; La VALIDATION, elle, reste synchrone : cibles introuvables ou toutes filtrees
; renvoient False ici, tant que l'action n'est pas consommee, pour que l'erreur
; remonte au joueur (ErrorOverlay_Show) plutot que d'echouer en silence dans la
; file trois frames plus tard.
Func Skills_ApplySequencedEffectRows($iSkillId, $iAnchorStudent, ByRef $aEffectRows)
    Local $aTargetStudents[0]
    If Not Skills_ResolveSelectedTargets($iSkillId, $iAnchorStudent, $aTargetStudents) Then
        Return False
    EndIf
    ; Aucun eleve touche (Chut ! sur la table d'un eleve devenu invisible) :
    ; l'action part quand meme et ne fait rien, comme dans l'original.
    If UBound($aTargetStudents) = 0 Then
        Return True
    EndIf
    Skills_OrderSequencedTargets($iSkillId, $iAnchorStudent, $aTargetStudents)

    ; Passe de validation, tout ou rien : au premier couple (ligne, eleve) qui
    ; refuse, on sort sans avoir rien enfile, l'action n'est pas consommee et
    ; l'erreur remonte au joueur.
    For $i = 0 To UBound($aTargetStudents) - 1
        For $r = 0 To UBound($aEffectRows) - 1
            If Not Skills_CanApplySequencedRow(Int($aEffectRows[$r]), $aTargetStudents[$i]) Then
                Return False
            EndIf
        Next
    Next

    ; Bonus de l'action (Twinoide + Nuke), capture tant que la fenetre synchrone
    ; est ouverte, pour qu'il touche toutes les cibles et pas seulement la
    ; premiere (#636, #1216) -- il ne serait plus actif au moment ou la file les
    ; resout. Sa consommation est marquee ici pour la meme raison (#974) : la
    ; fenetre sera refermee quand la file resoudra la premiere cible.
    Local $iTwinoidBonus = CourseAssistant_GetActiveActionBonus()
    If $iTwinoidBonus > 0 And Skills_SequencedRowsDealDirectDamage($aEffectRows) Then
        CourseAssistant_MarkActionBonusUsed()
    EndIf

    Skills_BeginSequencedBatch()
    For $i = 0 To UBound($aTargetStudents) - 1
        For $r = 0 To UBound($aEffectRows) - 1
            Skills_EnqueueSequencedAttack(Int($aEffectRows[$r]), $aTargetStudents[$i], $iTwinoidBonus, _
                    ($r = 0) ? Skills_GetSequencedBatchCadence($i) : 0)
        Next
    Next

    Return True
EndFunc

Func Skills_ResolveSelectedTargets($iSkillId, $iTargetStudent, ByRef $aTargetStudents)
    ReDim $aTargetStudents[0]
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Cible invalide."
        Return False
    EndIf

    ; Les eleves touches suivent la regle de zone du skill (issue #1212) : la
    ; cible elle-meme n'est comptee que si elle y repond aussi.
    Local $sRule = Skills_GetAreaRule($iSkillId)
    If Skills_IsTableTargetRequired($iSkillId) Then
        Return Skills_GetTableStudentsByRule($iTargetStudent, $sRule, $aTargetStudents)
    EndIf
    If Skills_IsRowTargetRequired($iSkillId) Then
        Return Skills_GetLineStudentsByRule($iTargetStudent, $STUDENT_ROW, $sRule, $aTargetStudents)
    EndIf
    If Skills_IsColumnTargetRequired($iSkillId) Then
        Return Skills_GetLineStudentsByRule($iTargetStudent, $STUDENT_COL, $sRule, $aTargetStudents)
    EndIf

    ReDim $aTargetStudents[1]
    $aTargetStudents[0] = $iTargetStudent
    Return True
EndFunc

; Eleves de la table de $iAnchorStudent qui repondent a $sRule, de gauche a
; droite (le balayage de Skills_BuildContiguousTableStudents).
Func Skills_GetTableStudentsByRule($iAnchorStudent, $sRule, ByRef $aTargetStudents)
    ReDim $aTargetStudents[0]
    If $iAnchorStudent < 0 Or $iAnchorStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf

    Local $aTable[0]
    Skills_BuildContiguousTableStudents($iAnchorStudent, True, $aTable, $SKILL_RULE_PRESENT)
    For $i = 0 To UBound($aTable) - 1
        If Not Skills_StudentMatchesRule($aTable[$i], $sRule) Then ContinueLoop
        ReDim $aTargetStudents[UBound($aTargetStudents) + 1]
        $aTargetStudents[UBound($aTargetStudents) - 1] = $aTable[$i]
    Next
    Return True
EndFunc

; Eleves du rang ($iField = $STUDENT_ROW) ou de la colonne ($STUDENT_COL) de
; $iAnchorStudent qui repondent a $sRule (Solver, methode 4768).
Func Skills_GetLineStudentsByRule($iAnchorStudent, $iField, $sRule, ByRef $aTargetStudents)
    ReDim $aTargetStudents[0]
    If $iAnchorStudent < 0 Or $iAnchorStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf

    Local $iLine = Int($g_aStudents[$iAnchorStudent][$iField])
    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$iField]) <> $iLine Then ContinueLoop
        If Not Skills_StudentMatchesRule($i, $sRule) Then ContinueLoop
        ReDim $aTargetStudents[UBound($aTargetStudents) + 1]
        $aTargetStudents[UBound($aTargetStudents) - 1] = $i
    Next
    Return True
EndFunc

; Eleves ACTIFS de la table de $iStudent, lui compris (« Transfert vital » ;
; Solver, methode 4753, issue #1212) : ses voisins de table ciblables (St,
; methode 4844), puis le filtre actif sur chacun.
Func Skills_CountActiveTableStudents($iStudent)
    Local $aTable[0]
    Skills_BuildContiguousTableStudents($iStudent, True, $aTable, $SKILL_RULE_TARGETABLE)
    Local $iCount = 0
    For $i = 0 To UBound($aTable) - 1
        If StudentAttacks_IsActive($aTable[$i], True) Then $iCount += 1
    Next
    Return $iCount
EndFunc

Func Skills_GetContiguousTableStudents($iAnchorStudent, ByRef $aTargetStudents)
    ReDim $aTargetStudents[0]
    If $iAnchorStudent < 0 Or $iAnchorStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    If Not State_IsStudentActive($iAnchorStudent) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf

    Return Skills_BuildContiguousTableStudents($iAnchorStudent, True, $aTargetStudents)
EndFunc

; Le balayage nu de la table contigue de $iAnchorStudent : les eleves ACTIFS
; assis a la meme table, de gauche a droite, l'ancre incluse ou non selon
; $bIncludeAnchor -- et SANS exiger que celle-ci soit encore active. C'est la
; seule difference avec Skills_GetContiguousTableStudents ci-dessus, et elle
; compte : le flux de defaite s'en sert sur l'eleve qui vient d'etre battu, donc
; deja inactif (#966).
; $sRule ($SKILL_RULE_*) filtre les voisins ; vide, ce sont les eleves
; presents et non battus (State_IsStudentActive).
Func Skills_BuildContiguousTableStudents($iAnchorStudent, $bIncludeAnchor, ByRef $aTargetStudents, $sRule = "")
    ReDim $aTargetStudents[0]
    If $iAnchorStudent < 0 Or $iAnchorStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf

    Local $iRow = Int($g_aStudents[$iAnchorStudent][$STUDENT_ROW])
    Local $iCol = Int($g_aStudents[$iAnchorStudent][$STUDENT_COL])
    Local $aLeftStudents[0]
    Local $aRightStudents[0]

    ; On scanne tant qu'une table existe sur le siege : une table vide (ou
    ; occupee par un eleve inactif) ne coupe pas le groupe, seul l'absence de
    ; table (allee / bord de salle) arrete le scan. (issue #307)
    Local $iScanCol = $iCol - 1
    While Scene_FindTableIndex($iRow, $iScanCol) >= 0
        Local $iNeighborStudent = Skills_GetActiveStudentAtSeat($iRow, $iScanCol, $sRule)
        If $iNeighborStudent >= 0 Then
            ReDim $aLeftStudents[UBound($aLeftStudents) + 1]
            $aLeftStudents[UBound($aLeftStudents) - 1] = $iNeighborStudent
        EndIf
        $iScanCol -= 1
    WEnd

    $iScanCol = $iCol + 1
    While Scene_FindTableIndex($iRow, $iScanCol) >= 0
        Local $iNeighborStudent = Skills_GetActiveStudentAtSeat($iRow, $iScanCol, $sRule)
        If $iNeighborStudent >= 0 Then
            ReDim $aRightStudents[UBound($aRightStudents) + 1]
            $aRightStudents[UBound($aRightStudents) - 1] = $iNeighborStudent
        EndIf
        $iScanCol += 1
    WEnd

    ReDim $aTargetStudents[UBound($aLeftStudents) + ($bIncludeAnchor ? 1 : 0) + UBound($aRightStudents)]
    Local $iWrite = 0
    For $i = UBound($aLeftStudents) - 1 To 0 Step -1
        $aTargetStudents[$iWrite] = $aLeftStudents[$i]
        $iWrite += 1
    Next
    If $bIncludeAnchor Then
        $aTargetStudents[$iWrite] = $iAnchorStudent
        $iWrite += 1
    EndIf
    For $i = 0 To UBound($aRightStudents) - 1
        $aTargetStudents[$iWrite] = $aRightStudents[$i]
        $iWrite += 1
    Next

    Return (UBound($aTargetStudents) > 0)
EndFunc

Func Skills_GetActiveStudentAtSeat($iRow, $iCol, $sRule = "")
    Local $iTableIndex = Scene_FindTableIndex($iRow, $iCol)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return -1
    EndIf

    Local $iStudent = Int($g_aTables[$iTableIndex][$TABLE_OCCUPANT])
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return -1
    EndIf
    If $sRule = "" Then
        If Not State_IsStudentActive($iStudent) Then Return -1
    ElseIf Not Skills_StudentMatchesRule($iStudent, $sRule) Then
        Return -1
    EndIf
    Return $iStudent
EndFunc

; --- Effets multi-eleves sequences (#609, generalises par l'US #972) ---------
; Il n'y a plus de tri « attaque ou soutien » : toute ligne visant la selection
; passe par la file, cf. Skills_CollectSequencedEffectRows.

; Cle de tri geometrique : colonne -> rang (1er->dernier) ; table/rangee -> colonne
; (gauche->droite).
Func Skills_GetSequencedSortKey($iStudent, $bByRow)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return 0
    EndIf
    If $bByRow Then
        Return Int($g_aStudents[$iStudent][$STUDENT_ROW])
    EndIf
    Return Int($g_aStudents[$iStudent][$STUDENT_COL])
EndFunc

; Reordonne les cibles : l'eleve cible d'abord, puis les autres dans l'ordre
; geometrique du type de cible (table/rangee = gauche->droite). La cible n'est pas
; rejouee dans le balayage geometrique.
; Cible colonne (US #750) et cible rangee (US #844) : la selection porte sur la
; bande entiere, pas sur un eleve — l'ordre est donc purement geometrique (colonne :
; 1er rang -> dernier ; rangee : gauche -> droite), sans ancre prioritaire.
Func Skills_OrderSequencedTargets($iSkillId, $iAnchorStudent, ByRef $aTargets)
    Local $iCount = UBound($aTargets)
    If $iCount <= 1 Then
        Return
    EndIf

    Local $bByRow = Skills_IsColumnTargetRequired($iSkillId)
    If $bByRow Or Skills_IsRowTargetRequired($iSkillId) Then
        $iAnchorStudent = -1
    EndIf

    ; On extrait tout sauf la cible (si elle est encore presente apres filtrage).
    Local $bAnchorPresent = False
    Local $aOthers[$iCount]
    Local $iOthers = 0
    For $i = 0 To $iCount - 1
        If $aTargets[$i] = $iAnchorStudent Then
            $bAnchorPresent = True
            ContinueLoop
        EndIf
        $aOthers[$iOthers] = $aTargets[$i]
        $iOthers += 1
    Next
    ReDim $aOthers[$iOthers]

    ; Tri par insertion croissant selon la cle geometrique.
    For $i = 1 To $iOthers - 1
        Local $iCur = $aOthers[$i]
        Local $iKey = Skills_GetSequencedSortKey($iCur, $bByRow)
        Local $j = $i - 1
        While $j >= 0 And Skills_GetSequencedSortKey($aOthers[$j], $bByRow) > $iKey
            $aOthers[$j + 1] = $aOthers[$j]
            $j -= 1
        WEnd
        $aOthers[$j + 1] = $iCur
    Next

    Local $iWrite = 0
    If $bAnchorPresent Then
        $aTargets[0] = $iAnchorStudent
        $iWrite = 1
    EndIf
    For $i = 0 To $iOthers - 1
        $aTargets[$iWrite] = $aOthers[$i]
        $iWrite += 1
    Next
EndFunc

; Ouvre un LOT d'entrees -- les eleves d'une meme action. A appeler AVANT le
; premier enfilage : l'horloge repart de zero, si bien que la premiere entree
; (enfilee a cadence 0) tombe des la frame suivante et que les autres se
; succedent a $SEQUENCED_STEP_MS a partir d'elle.
;
; Rien n'est remis a zero quand la file tourne encore : on retarderait d'autant
; l'entree deja en tete, qui appartient a un lot precedent (une defaite peut
; ouvrir un lot depuis la resolution d'un autre).
Func Skills_BeginSequencedBatch()
    If SeqQueue_Count($g_aPendingSequencedAttacks) = 0 Then
        $g_fSequencedAttackDelayMs = 0
    EndIf
EndFunc

; Cadence a donner a la $iIndex-ieme entree d'un lot : 0 pour la premiere (elle
; part tout de suite), $SEQUENCED_STEP_MS pour les suivantes.
Func Skills_GetSequencedBatchCadence($iIndex)
    Return ($iIndex <= 0) ? 0 : $SEQUENCED_STEP_MS
EndFunc

; Enfile un eleve pour une resolution differee, $iCadenceMs apres la cible
; precedente (Skills_UpdatePendingSequencedAttacks).
; $iTwinoidBonus (#636) : bonus de l'action (Twinoide + Nuke) a reappliquer sur cette
; cible differee (0 = aucun).
; $iCadenceMs (#844) : delai a attendre avant CETTE entree. Defaut = la cadence
; generale (#792) ; 0 pour tomber en meme temps que l'entree precedente.
Func Skills_EnqueueSequencedAttack($iEffectIndex, $iStudent, $iTwinoidBonus = 0, $iCadenceMs = $SEQUENCED_STEP_MS)
    Skills_EnqueueSequencedEntry($SEQUENCED_KIND_EFFECT_ROW, $iEffectIndex, $iStudent, $iTwinoidBonus, $iCadenceMs)
EndFunc

; Enfile la POSE D'UN ETAT sur un eleve, meme file et meme cadence (#854). Un
; effet peut avoir a etaler des etats qui ne correspondent a aucune ligne d'effet
; rejouable -- « La bosse des maths » tire ses cibles au sort une seule fois, a
; l'application : rejouer sa ligne referait le tirage ET le KO. On enfile donc le
; couple (eleve, etat) deja resolu.
; $iDurationOverride (#878) : -2 pour la duree par defaut de l'etat, sinon la duree
; imposee par la ligne d'effet -- l'entree doit la porter, la pose etant differee.
Func Skills_EnqueueSequencedState($iStateId, $iStudent, $iCadenceMs = $SEQUENCED_STEP_MS, $iDurationOverride = -2)
    Skills_EnqueueSequencedEntry($SEQUENCED_KIND_ADD_STATE, $iStateId, $iStudent, 0, $iCadenceMs, $iDurationOverride)
EndFunc

; Enfile un CRAN DE BOMBE (#868) : a la resolution, l'eleve perdra l'etat de bombe
; qu'il porte alors au profit du suivant. Meme file, pour que le changement d'etat
; tombe APRES la perte de point de vie qui l'a declenche, et non dans la meme
; frame. L'entree ne porte donc pas de charge utile : tout est dans
; State_ResolveBombAdvance, qui relit l'etat courant de l'eleve.
Func Skills_EnqueueSequencedBombAdvance($iStudent, $iCadenceMs)
    Skills_EnqueueSequencedEntry($SEQUENCED_KIND_BOMB_ADVANCE, 0, $iStudent, 0, $iCadenceMs)
EndFunc

; Enfile une PERTE DE POINTS DE VIE deja calculee (#880) : le tick de tour d'un
; etat, retire eleve par eleve au lieu de tomber sur toute la classe dans la meme
; frame. $iAmount est un nombre de points POSITIF, module par les resistances de
; l'eleve a l'enfilage -- la resolution ne fait plus que l'appliquer.
;
; Le premier tick de la passe ouvre le lot et part a 0 : la file est vide quand
; un tour avance (Scene_AdjustTurnElapsed le reporte tant que des animations de
; degats tournent), il tombe donc a la frame suivante, et les autres se
; succedent a $SEQUENCED_STEP_MS. La passe appelant cette fonction une fois par
; eleve, c'est elle qui detecte le debut du lot.
Func Skills_EnqueueSequencedLifeLoss($iStudent, $iAmount, $iSourceEtatId = -1)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iAmount <= 0 Then
        Return
    EndIf

    Local $iCadenceMs = Skills_GetSequencedBatchCadence(SeqQueue_Count($g_aPendingSequencedAttacks))
    Skills_BeginSequencedBatch()
    Skills_EnqueueSequencedEntry($SEQUENCED_KIND_LIFE_LOSS, $iAmount, $iStudent, 0, $iCadenceMs, -2, $iSourceEtatId)
EndFunc

; Leve le drapeau de chaque eleve qui attend encore le tick de perte de vie de CET
; etat. Le rendu s'en sert pour tenir une pose jusqu'a la perte : l'etat peut avoir
; expire (sa duree est consommee dans la passe de tour) alors que son dernier tick
; est encore en file. Un seul balayage de la file, le tableau etant deja indexe par
; eleve chez l'appelant.
Func Skills_FlagPendingLifeLossStudents($iEtatId, ByRef $aFlags)
    For $i = 0 To SeqQueue_Count($g_aPendingSequencedAttacks) - 1
        If Int(SeqQueue_GetEntry($g_aPendingSequencedAttacks, $i, $SEQQ_KIND)) <> $SEQUENCED_KIND_LIFE_LOSS Then ContinueLoop
        If Int(SeqQueue_GetEntry($g_aPendingSequencedAttacks, $i, $SEQQ_SOURCE_STATE)) <> Int($iEtatId) Then ContinueLoop

        Local $iStudent = Int(SeqQueue_GetEntry($g_aPendingSequencedAttacks, $i, $SEQQ_STUDENT))
        If $iStudent < 0 Or $iStudent >= UBound($aFlags) Then ContinueLoop
        $aFlags[$iStudent] = True
    Next
EndFunc

; Enfile le SOUFFLE D'UNE EXPLOSION sur un voisin (#964) : les 8 tables autour de
; l'eleve que la bombe vient d'abattre encaissaient dans la meme frame, elles sont
; desormais servies une par une. $iAmount est un nombre de points POSITIF, NON
; pre-module : la resolution tire le coup sur le voisin (Student_TakeHit), avec
; le flag « defeated_by_bomb » -- c'est lui qui fait exploser a son tour un voisin
; mine que le souffle abat.
Func Skills_EnqueueSequencedBombBlast($iStudent, $iAmount, $iCadenceMs = $SEQUENCED_STEP_MS)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iAmount <= 0 Then
        Return
    EndIf
    Skills_EnqueueSequencedEntry($SEQUENCED_KIND_BOMB_BLAST, $iAmount, $iStudent, 0, $iCadenceMs)
EndFunc

; Enfile un EFFET CHIFFRE sur un eleve : ("life"|"life2"|"boredom") x
; ("sub"|"add"|"set") x valeur, rejoue par Skills_ApplyStatEffectToStudent a la
; resolution (#972). C'est la nature generique par laquelle passent les retraits
; et les gains de points d'ennui/betise de toute action multi-eleves, qu'elle
; vienne du pipeline data-driven ou d'un handler ecrit a la main.
;
; La valeur n'est PAS pre-modulee : les modificateurs d'etat de l'eleve, les
; resistances et le tirage de coup critique jouent a la resolution, sur son etat
; d'alors -- exactement comme quand tout tombait dans la meme frame.
Func Skills_EnqueueSequencedStatEffect($iStudent, $sStat, $sOperator, $iValue, $iCadenceMs = $SEQUENCED_STEP_MS)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    Skills_EnqueueSequencedEntry($SEQUENCED_KIND_STAT_EFFECT, $iValue, $iStudent, 0, $iCadenceMs, -2, -1, _
            $sStat, $sOperator)
EndFunc

; Enfile un GAIN DE POINTS D'ENNUI (#962) : cas particulier de l'effet chiffre
; ci-dessus, garde pour ses appelants et pour son garde-fou (un gain nul ou
; negatif n'a rien a enfiler).
Func Skills_EnqueueSequencedBoredomGain($iStudent, $iAmount, $iCadenceMs = $SEQUENCED_STEP_MS)
    If $iAmount <= 0 Then
        Return
    EndIf
    Skills_EnqueueSequencedStatEffect($iStudent, "boredom", "add", $iAmount, $iCadenceMs)
EndFunc

Func Skills_EnqueueSequencedEntry($iKind, $iPayload, $iStudent, $iTwinoidBonus, $iCadenceMs, $iDurationOverride = -2, _
        $iSourceEtatId = -1, $sStat = "", $sOperator = "")
    SeqQueue_Enqueue($g_aPendingSequencedAttacks, $iKind, $iStudent, $iCadenceMs, $iPayload, $iTwinoidBonus, _
            $iDurationOverride, $iSourceEtatId, $sStat, $sOperator)
EndFunc

; Resout une entree de la file, quelle que soit sa nature. Appelee par nom
; depuis SequencedQueue.au3 : la signature doit suivre l'ordre des colonnes
; $SEQQ_* et ne pas changer sans mettre a jour __SeqQueue_Dispatch. D'ou
; $iSourceEtatId, recu mais inutilise ici : c'est le rendu qui le lit, en
; balayant la file (Skills_FlagPendingLifeLossStudents).
; Le bonus Twinoide n'encadre que les lignes d'effet : un etat pose ne fait
; aucun degat.
Func Skills_ResolveSequencedEntry($iKind, $iPayload, $iStudent, $iTwinoidBonus, $iDurationOverride = -2, _
        $iSourceEtatId = -1, $sStat = "", $sOperator = "")
    ; Cran de bombe : sans charge utile, l'etat a descendre est celui que porte
    ; l'eleve au moment ou l'entree tombe.
    If $iKind = $SEQUENCED_KIND_BOMB_ADVANCE Then
        State_ResolveBombAdvance($iStudent)
        Return
    EndIf

    ; Tick d'un etat (#880 ; Exercice, Travail personnel) : un coup ordinaire sur
    ; l'eleve, tire au moment ou il tombe (issue #1213, Solver 4753). Le critique
    ; est celui de James, sans le bonus Twinoide ; les etats de l'eleve y jouent.
    ; L'Exercice ne peut pas etre resiste, le Travail personnel si.
    If $iKind = $SEQUENCED_KIND_LIFE_LOSS Then
        ; L'Exercice ne frappe qu'un eleve actif, main levee exclue (Solver,
        ; methode 4753 ; issue #1212) : endormi, KO ou la main en l'air, il
        ; laisse passer le tour.
        If $iSourceEtatId = $STUDENT_ETAT_ID_EXERCISE And Not StudentAttacks_IsActive($iStudent, False) Then Return
        ; Un eleve peut avoir ete battu entre l'enfilage et son tour : la perte est
        ; alors perdue avec lui (Student_TakeHit ne frappe qu'un eleve actif).
        Student_TakeHit($iStudent, $iPayload, Skills_GetTeacherCritChance(), $HIT_STUDENT_RESIST_PCT, _
                ($iSourceEtatId = $STUDENT_ETAT_ID_EXERCISE))
        Return
    EndIf

    ; Souffle d'explosion differe (#964) : un coup sans critique ni resistance de
    ; base, tire quand le souffle atteint le voisin -- ses etats y jouent (issue
    ; #1213). Le flag est celui de la boucle d'origine : il enchaine les explosions.
    If $iKind = $SEQUENCED_KIND_BOMB_BLAST Then
        Student_TakeHit($iStudent, $iPayload, 0, 0, False, False, "|defeated_by_bomb|")
        Return
    EndIf

    ; Effet chiffre differe (#972) : retrait ou gain de points d'ennui/betise. Un
    ; eleve peut avoir ete battu entre l'enfilage et son tour, l'effet est alors
    ; perdu avec lui.
    If $iKind = $SEQUENCED_KIND_STAT_EFFECT Then
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) And State_IsStudentActive($iStudent) Then
            Skills_ApplyStatEffectToStudent($iStudent, $sStat, $sOperator, $iPayload)
        EndIf
        Return
    EndIf

    ; Effet d'une attaque d'eleve (issue #1214) : la fonction nommee relit
    ; elle-meme l'eleve, qui a pu quitter la classe entre-temps.
    If $iKind = $SEQUENCED_KIND_CALL Then
        Call($sStat, $iStudent, $iPayload)
        Return
    EndIf

    If $iKind = $SEQUENCED_KIND_ADD_STATE Then
        ; Un eleve peut avoir ete battu entre l'enfilage et son tour : l'etat ne
        ; tombe alors pas, l'entree est simplement perdue.
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) And State_IsStudentActive($iStudent) Then
            State_AddActiveState($iStudent, $iPayload, -1, $iDurationOverride)
        EndIf
        Return
    EndIf

    CourseAssistant_BeginSequencedTwinoid($iTwinoidBonus)
    Skills_ApplyEffectRowByIndex($iPayload, $iStudent)
    CourseAssistant_EndSequencedTwinoid()
EndFunc

; Fait avancer la file chaque frame, a cadence FIXE (#792) : l'eleve suivant
; (ordre d'enfilage = ordre geometrique) est resolu apres le delai porte par son
; entree, que les animations du precedent soient finies ou non. Elles durent bien
; plus longtemps que ce delai et se chevauchent donc : c'est la cadence reguliere
; qui prime.
;
; Mais l'entree suivante attend aussi que la FILE DES RETOURS DE JEU soit vide
; (predicat GameFeedback_IsQueueBusy, issue #1137) : dans l'original chaque coup
; est un log, et les logs passent un par un -- le coup suivant ne tombe qu'une fois
; joues le coup precedent (350 ms), l'XP de l'eleve qu'il a abattu, les etats
; qu'il a poses. Une fois la file videe, l'entree part aussitot : son delai est deja
; ecoule. Le souffle d'une explosion ne fait pas exception (#964) : l'XP de l'eleve
; que la bombe vient d'abattre passe devant, les voisins encaissent apres elle.
; La defaite elle-meme (doneAnim) joue en parallele et ne retient rien.
Func Skills_UpdatePendingSequencedAttacks()
    SeqQueue_Update($g_aPendingSequencedAttacks, $g_fSequencedAttackDelayMs, $g_tEngine[$ENGINE_DELTA_MS], _
            "Skills_ResolveSequencedEntry", "GameFeedback_IsQueueBusy")
EndFunc

; Resout instantanement toute la file (fermeture / sauvegarde / transition) : les
; degats restants sont appliques dans l'ordre, sans attendre la fin des animations.
Func Skills_FlushPendingSequencedAttacks()
    SeqQueue_Flush($g_aPendingSequencedAttacks, $g_fSequencedAttackDelayMs, "Skills_ResolveSequencedEntry")
EndFunc

; Vide la file sans appliquer (nouveau cours : les index/eleves de la file
; visent l'ancienne classe, les appliquer apres reset serait errone).
Func Skills_ClearPendingSequencedAttacks()
    SeqQueue_Clear($g_aPendingSequencedAttacks, $g_fSequencedAttackDelayMs)
EndFunc

Func Skills_ApplyEffectRowByIndex($iEffectIndex, $iTargetStudent)
    If $iEffectIndex < 0 Or $iEffectIndex >= UBound($g_aSkillEffects) Then
        $g_sSkillsLastError = "Ligne d'effet introuvable."
        Return False
    EndIf

    Local $sTarget = StringLower(String($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_TARGET]))
    Local $sEffectType = StringLower(String($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_TYPE]))
    Local $sStat = StringLower(String($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_STAT]))
    Local $sOperator = StringLower(String($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_OPERATOR]))
    Local $iValue = Int($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_VALUE])
    Local $sExtra = String($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_EXTRA])
    Local $iSkillId = Int($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_SKILL_ID])

    Switch $sEffectType
        Case "stat"
            Switch $sTarget
                Case "selected"
                    ; « Explications » (51) frappe sans le bonus Twinoide / Nuke et ne
                    ; le consomme pas (Teacher, methode 4904, avecBonus = false ;
                    ; issue #1212).
                    If $sExtra = $SKILL_EFFECT_EXTRA_NO_BONUS Then
                        $g_bSkillsDamageWithoutBonus = True
                        Local $bDone = Skills_ApplyStatEffectToStudent($iTargetStudent, $sStat, $sOperator, $iValue)
                        $g_bSkillsDamageWithoutBonus = False
                        Return $bDone
                    EndIf
                    Return Skills_ApplyStatEffectToStudent($iTargetStudent, $sStat, $sOperator, $iValue)
                Case "self"
                    Return Skills_ApplyStatEffectToTeacher($sStat, $sOperator, $iValue)
                Case "all_students"
                    Return Skills_ApplyStatEffectToAllActiveStudents($sStat, $sOperator, $iValue, $iSkillId)
            EndSwitch

        ; « Perd un etat negatif » (issue #1212) : les $iValue etats negatifs les
        ; plus recents, jamais un critique (St, methode 4863).
        Case "remove_recent_negative"
            If $sTarget = "selected" Then
                State_RemoveRecentNegativeStates($iTargetStudent, $iValue)
                Return True
            EndIf

        ; « Chut ! » (68) : l'ennui ($sExtra) ne vient que si un etat est tombe.
        Case "remove_recent_negative_then_boredom"
            If $sTarget = "selected" Then
                If State_RemoveRecentNegativeStates($iTargetStudent, $iValue) Then
                    Skills_ApplyBoredomDelta($iTargetStudent, Int(Number($sExtra)))
                EndIf
                Return True
            EndIf

        Case "add_state"
            If $sTarget = "selected" And ($sStat = "state_id" Or $sStat = "") Then
                State_AddActiveState($iTargetStudent, $iValue, -1, Skills_GetEffectDurationOverrideByIndex($iEffectIndex))
                Return True
            ElseIf $sTarget = "all_students" And ($sStat = "state_id" Or $sStat = "") Then
                Return Skills_AddStateToAllActiveStudents($iValue, Skills_GetEffectDurationOverrideByIndex($iEffectIndex), $iSkillId)
            ElseIf $sTarget = "self" And ($sStat = "state_id" Or $sStat = "") Then
                State_AddTeacherActiveState($iValue, -1, Skills_GetEffectDurationOverrideByIndex($iEffectIndex))
                Return True
            EndIf

        Case "remove_state"
            If $sTarget = "selected" And ($sStat = "state_id" Or $sStat = "") Then
                State_RemoveActiveState($iTargetStudent, $iValue)
                Return True
            ElseIf $sTarget = "all_students" And ($sStat = "state_id" Or $sStat = "") Then
                ; Branche manquante jusqu'a l'US #942, alors que la fonction
                ; existait et que la jumelle Skills_ApplyEffectRow l'aiguillait
                ; deja : une ligne seedee 'all_students' + 'remove_state' tombait
                ; sur « Ligne d'effet non supportee », erreur jamais affichee
                ; ($g_sSkillsLastError est write-only). Aucune ligne du seed ne
                ; l'emprunte aujourd'hui, mais le couple est desormais valide --
                ; et le test de contrat de test_seed_db le tient a jour.
                Return Skills_RemoveStateFromAllActiveStudents($iValue, $iSkillId)
            EndIf

        Case "reroll_hand", "life2_to_self_control", "advance_to_front", "exclude", "transfer_boredom", _
                "defeat_neighbors_state", "defeat_grade_bonus", "defeat_xp_bonus", "anchor_life", "clear_negative_then_random_boredom", _
                "negative_life2_else_life", "life2_to_self_control_from_boredom", "math_whiz", "boredom_state_if_had", _
                "wake_sleeping_students"
            Return Skills_ApplyCustomEffect($sEffectType, $sTarget, $iValue, $iTargetStudent, $sExtra, $iSkillId)
    EndSwitch

    $g_sSkillsLastError = "Ligne d'effet non supportee."
    Return False
EndFunc

; REGLE GENERALE (US #878) : un etat pose sur PLUSIEURS eleves tombe eleve par
; eleve, $SEQUENCED_STEP_MS d'ecart -- jamais sur toute la classe dans la meme
; frame, ce qui ne se lit pas a l'ecran. Meme lot que tout effet multi-eleves
; (cf. Skills_ApplySequencedEffectRows), premier eleve compris. La duree voyage
; avec l'entree, la pose etant differee.
Func Skills_AddStateToAllActiveStudents($iStateId, $iDurationOverride = -2, $iSourceSkillId = -1)
    Local $aTargets[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not Skills_IsStudentInSkillArea($iSourceSkillId, $i) Then
            ContinueLoop
        EndIf
        ReDim $aTargets[UBound($aTargets) + 1]
        $aTargets[UBound($aTargets) - 1] = $i
    Next
    If UBound($aTargets) = 0 Then
        Return False
    EndIf

    Skills_BeginSequencedBatch()
    For $i = 0 To UBound($aTargets) - 1
        Skills_EnqueueSequencedState($iStateId, $aTargets[$i], Skills_GetSequencedBatchCadence($i), $iDurationOverride)
    Next

    Return True
EndFunc

Func Skills_GetEffectDurationOverrideByIndex($iEffectIndex)
    If $iEffectIndex < 0 Or $iEffectIndex >= UBound($g_aSkillEffects) Then
        Return -2
    EndIf

    Local $iDuration = Int($g_aSkillEffects[$iEffectIndex][$SKILL_EFFECT_DURATION])
    If $iDuration >= 0 Then
        Return $iDuration
    EndIf

    Return -2
EndFunc

Func Skills_ApplyCustomEffect($sEffectType, $sTarget, $iValue, $iTargetStudent, $sExtra = "", $iSourceSkillId = -1)
    Switch StringLower(String($sEffectType))
        Case "reroll_hand"
            ; « Alzheimer » (54) : toutes les recharges baissent de 2 avant le
            ; nouveau tirage (Solver, methode 4783 ; Teacher, methode 4878).
            Skills_ReduceAllCooldowns($SKILLS_ALZHEIMER_COOLDOWN_DROP)
            Skills_RollTurnHand()
            Return True

        Case "life2_to_self_control"
            If StringLower(String($sTarget)) <> "selected" Then
                Return False
            EndIf
            If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
                Return False
            EndIf

            ; Les degats traversent d'abord l'ennui (boredom) puis la betise (HP).
            ; Le self-control gagne ne compte que la betise reellement retiree.
            Local $iHpBefore = Int($g_aStudents[$iTargetStudent][$STUDENT_HP])
            Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, $iValue)
            Local $iHpLost = $iHpBefore - Int($g_aStudents[$iTargetStudent][$STUDENT_HP])
            If $iHpLost > 0 Then
                Scene_AdjustProfHp($iHpLost)
            EndIf
            Return True

        Case "advance_to_front"
            Return Skills_HandleLeaderAction($iSourceSkillId)

        Case "exclude"
            Return Skills_HandleExcludeStudent($iTargetStudent)

        Case "transfer_boredom"
            Return Skills_HandleTransferBoredom($iTargetStudent)

        Case "defeat_neighbors_state"
            Local $iStateId = Int(Number($sExtra))
            If $iStateId <= 0 Then
                $iStateId = 22
            EndIf
            Return Skills_HandleDefeatTriggersAttentiveNeighbors($iTargetStudent, $iValue, $iStateId)

        Case "defeat_grade_bonus"
            Return Skills_HandleDefeatTriggersGradeBonus($iTargetStudent, $iValue, Number($sExtra))

        Case "defeat_xp_bonus"
            Return Skills_HandleDefeatTriggersExperienceBonus($iTargetStudent, $iValue, Int(Number($sExtra)))

        Case "anchor_life"
            If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
                Return False
            EndIf
            Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, $iValue)
            Return True

        Case "clear_negative_then_random_boredom"
            Return Skills_HandleGeneralPunishmentWithChance(Int($iValue), Int(Number($sExtra)))

        Case "negative_life2_else_life"
            If Skills_StudentHasNegativeState($iTargetStudent) Then
                Skills_ApplyTeacherDirectLife2Damage($iTargetStudent, $iValue)
            Else
                Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, $iValue)
            EndIf
            Return True

        Case "life2_to_self_control_from_boredom"
            Return Skills_HandleSacrificeAction($iTargetStudent)

        Case "math_whiz"
            Return Skills_HandleMathWhizAction($iTargetStudent)

        Case "wake_sleeping_students"
            Return Skills_HandleBellWakeSleepers($iValue)

        Case "boredom_state_if_had"
            If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
                Return False
            EndIf
            Local $iBoredomBefore = Int($g_aStudents[$iTargetStudent][$STUDENT_BOREDOM])
            Skills_ApplyBoredomDelta($iTargetStudent, -$iValue)
            If $iBoredomBefore > 0 Then
                Local $iStateId = Int(Number($sExtra))
                ; Un eleve qui a deja l'etat le garde tel quel (St, methode 4869).
                If $iStateId > 0 And Not State_StudentHasEtat($iTargetStudent, $iStateId) Then
                    State_AddActiveState($iTargetStudent, $iStateId)
                EndIf
            EndIf
            Return True
    EndSwitch

    Return False
EndFunc

; « Sonnerie » (US #942) : la sonnerie retentit sur toute la classe, mais SEULS
; LES ELEVES ENDORMIS y changent quelque chose -- ils se reveillent et deviennent
; attentifs. Un eleve deja eveille n'est pas touche : il ne gagne pas
; « Attentif ».
;
; Les deux moities sont indissociables et tiennent donc dans UN effet scripte
; plutot que dans deux lignes 'remove_state' + 'add_state' : retirer « Endormi »
; efface justement ce qui distingue les cibles, la seconde ligne ne saurait plus
; qui reveiller. Les deux tombent ici, a la resolution du skill, comme dans
; l'original : la partition de la sonnerie (issue #1134) ne reveille personne.
;
; « Attentif » suit la REGLE GENERALE des etats poses sur plusieurs eleves
; (US #878) : le premier tout de suite, les autres enfiles a
; $SEQUENCED_STEP_MS d'ecart.
;
; Renvoie TOUJOURS True, y compris quand personne ne dort. Une ligne d'effet qui
; renvoie False solde tout le skill (cf. Skills_ApplyDirectEffectsByIndex) : la
; mise en scene aurait deja ete jouee, mais ni le cooldown ni l'action n'auraient
; ete consommes. La cloche a sonne -- elle n'a simplement reveille personne.
Func Skills_HandleBellWakeSleepers($iStateId)
    Local $aSleepers[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf
        If Not Skills_IsSleepingStudent($i) Then
            ContinueLoop
        EndIf
        ReDim $aSleepers[UBound($aSleepers) + 1]
        $aSleepers[UBound($aSleepers) - 1] = $i
    Next

    For $i = 0 To UBound($aSleepers) - 1
        State_RemoveActiveState($aSleepers[$i], $SKILLS_STATE_SLEEPING)
    Next

    If UBound($aSleepers) = 0 Then
        Return True
    EndIf

    If $iStateId <= 0 Then
        Return True
    EndIf

    Skills_BeginSequencedBatch()
    For $i = 0 To UBound($aSleepers) - 1
        Skills_EnqueueSequencedState($iStateId, $aSleepers[$i], Skills_GetSequencedBatchCadence($i))
    Next

    Return True
EndFunc

Func Skills_ApplyStatEffectToAllActiveStudents($sStat, $sOperator, $iValue, $iSourceSkillId = -1)
    ; Le couple stat/operateur est valide ICI, avant d'enfiler : la resolution
    ; est differee, son echec ne remonterait plus au joueur.
    If Not Skills_IsSupportedStatEffect($sStat, $sOperator) Then
        Return False
    EndIf

    ; Les cibles sont figees AVANT d'enfiler quoi que ce soit : les entrees sont
    ; etalees dans le temps et la classe peut changer entre deux d'entre elles.
    Local $aTargets[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not Skills_IsStudentInSkillArea($iSourceSkillId, $i) Then
            ContinueLoop
        EndIf
        ReDim $aTargets[UBound($aTargets) + 1]
        $aTargets[UBound($aTargets) - 1] = $i
    Next
    If UBound($aTargets) = 0 Then
        Return False
    EndIf

    ; REGLE GENERALE DES EFFETS MULTI-ELEVES (#962, generalisee par l'US #972) :
    ; les points tombent eleve par eleve, $SEQUENCED_STEP_MS d'ecart, GAINS COMME
    ; PERTES. La classe entiere qui perd son ennui d'un bloc (« Documentaire »)
    ; ne se lisait pas mieux qu'une classe qui en gagnait d'un bloc.
    ; Le premier eleve est enfile comme les autres, a cadence 0 : un seul chemin,
    ; et l'animation de gain d'XP d'un eleve battu peut passer devant le suivant.
    Skills_BeginSequencedBatch()
    For $i = 0 To UBound($aTargets) - 1
        Skills_EnqueueSequencedStatEffect($aTargets[$i], $sStat, $sOperator, $iValue, _
                Skills_GetSequencedBatchCadence($i))
    Next

    Return True
EndFunc

Func Skills_RemoveStateFromAllActiveStudents($iStateId, $iSourceSkillId = -1)
    Local $bHadTarget = False
    For $i = 0 To UBound($g_aStudents) - 1
        If Not Skills_IsStudentInSkillArea($iSourceSkillId, $i) Then
            ContinueLoop
        EndIf
        $bHadTarget = True
        State_RemoveActiveState($i, $iStateId)
    Next
    Return $bHadTarget
EndFunc

; Le couple stat/operateur est-il implemente par Skills_ApplyStatEffectToStudent ?
; A tester AVANT d'enfiler une entree $SEQUENCED_KIND_STAT_EFFECT : l'echec de la
; resolution differee ne remonterait plus a l'appelant.
Func Skills_IsSupportedStatEffect($sStat, $sOperator)
    Switch $sStat
        Case "life", "life2"
            Return ($sOperator = "sub" Or $sOperator = "add")
        Case "boredom"
            Return ($sOperator = "sub" Or $sOperator = "add" Or $sOperator = "set")
    EndSwitch
    Return False
EndFunc

Func Skills_ApplyStatEffectToStudent($iStudent, $sStat, $sOperator, $iValue)
    Switch $sStat
        Case "life"
            If $sOperator = "sub" Then
                Skills_ApplyTeacherDirectLifeDamage($iStudent, $iValue)
                Return True
            ElseIf $sOperator = "add" Then
                Student_ApplyLifeDelta($iStudent, $iValue)
                Return True
            EndIf

        Case "life2"
            If $sOperator = "sub" Then
                Skills_ApplyTeacherDirectLife2Damage($iStudent, $iValue)
                Return True
            ElseIf $sOperator = "add" Then
                Student_ApplyLifeDelta($iStudent, $iValue)
                Return True
            EndIf

        Case "boredom"
            If $sOperator = "sub" Then
                Skills_ApplyBoredomDelta($iStudent, -$iValue)
                Return True
            ElseIf $sOperator = "add" Then
                Skills_ApplyBoredomDelta($iStudent, $iValue)
                Return True
            ElseIf $sOperator = "set" Then
                Skills_ApplyBoredomDelta($iStudent, $iValue - Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]))
                Return True
            EndIf
    EndSwitch

    Return False
EndFunc

; Chance de critique de James : sa base et ses niveaux de « Coup critique
; amélioré ». Le bonus de Tippex est celui de l'eleve touche : Student_TakeHit
; l'ajoute.
Func Skills_GetTeacherCritChance()
    Return HitRules_TeacherCritChance(SkillChoice_GetPassiveTotal("crit_chance_up"))
EndFunc

; Coup de James sur un eleve (issue #1213) : la base de l'action, plus le bonus
; Twinoide / Nuke, puis Student_TakeHit -- etats de l'eleve, jet unique (critique
; x 2, resistance d'etat), perte ou gain (Largué). Rend le changement de points de
; l'eleve (negatif pour une perte).
Func Skills_ApplyTeacherDirectLifeDamage($iStudent, $iDamage)
    Local $iBase = CourseAssistant_ModifyDirectDamageToStudent($iStudent, $iDamage)
    If $iBase <= 0 Then Return 0
    Return Student_TakeHit($iStudent, $iBase, Skills_GetTeacherCritChance(), $HIT_STUDENT_RESIST_PCT)
EndFunc

; Meme coup, « a travers l'ennui » : il ne touche que les points de vie.
Func Skills_ApplyTeacherDirectLife2Damage($iStudent, $iDamage)
    Local $iBase = CourseAssistant_ModifyDirectDamageToStudent($iStudent, $iDamage)
    If $iBase <= 0 Then Return 0
    Return Student_TakeHit($iStudent, $iBase, Skills_GetTeacherCritChance(), $HIT_STUDENT_RESIST_PCT, False, True)
EndFunc

Func Skills_ApplyStatEffectToTeacher($sStat, $sOperator, $iValue)
    If $sStat = "self_control" Or $sStat = "hp" Then
        If $sOperator = "add" Then
            Scene_AdjustProfHp($iValue)
            Return True
        ElseIf $sOperator = "sub" Then
            Scene_AdjustProfHp(-$iValue)
            Return True
        EndIf
    EndIf

    Return False
EndFunc

Func Skills_IsEffectConditionMet($sConditionKey, $iTargetStudent)
    If $sConditionKey = "" Then
        Return True
    EndIf
    Return False
EndFunc

Func Skills_ApplyScriptedLogicByIndex($iSkillIndex, $iTargetStudent)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        Return False
    EndIf

    Local $sLogicKey = StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY]))
    Switch $sLogicKey
        Case "event_hand_raise"
            Skills_SetEventTriggerForStudent("student_answer_requested", $iTargetStudent, 1)
            Return True
        Case "event_answer"
            Teacher_ShowFloatingText("Reponse", 0xFFCCE6FF)
            Skills_ClearEventTrigger()
            Return True
        Case "pick_up"
            Return Skills_HandlePickUpAction()
        Case "buy"
            Return Skills_HandleBuyAction()
        Case "more_choices"
            Return Skills_HandleMoreChoicesAction()
        Case "add_actions"
            Return Skills_HandleLockedPurchaseSlot()
        Case "select_favorite"
            Return Skills_HandleSelectFavorite($iTargetStudent)
        Case "counter_attack"
            Return Skills_HandleCounterAttackAction($iTargetStudent)
        Case "offclass_rest"
            Return Teacher_StartRestAction()
        Case "offclass_correct_copies"
            Return Teacher_StartCorrectCopiesAction()
        Case "offclass_share_experience"
            Return Teacher_StartShareExperienceAction()
        Case "offclass_go_to_class"
            Return Teacher_StartGoToClassAction()
        Case "offclass_sick_leave"
            Return Teacher_StartSickLeaveAction()
        Case "offclass_change_assistants"
            ; Nouveau tirage payant (issue #1198), refuse une fois un assistant
            ; engage : il n'y a plus rien a choisir.
            Return StaffRoom_BuyAssistantReroll()
        Case "offclass_open_gift"
            Return XmasGift_Open()
        Case "assistant"
            Return Scene_SummonForeignAssistant()
        Case "move_table"
            ; « Déménageur » vise une place, pas un eleve : Skills_UseSeatSkill.
            $g_sSkillsLastError = "Place requise."
            Return False
    EndSwitch

    $g_sSkillsLastError = "Action scriptée non implemente."
    Return False
EndFunc

Func Skills_UseSkillOnStudentPair($iSkillId, $iSourceStudent, $iTargetStudent)
    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        $g_sSkillsLastError = "Skill introuvable."
        Return False
    EndIf
    If StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_TARGET_TYPE])) <> $SKILL_TARGET_STUDENT_PAIR Then
        $g_sSkillsLastError = "Type de cible invalide."
        Return False
    EndIf
    If Not Skills_ValidatePairTargets($iSourceStudent, $iTargetStudent) Then
        Return False
    EndIf
    If Not Skills_ValidateFavoriteGrantedDirectTarget($iSkillId, $iSourceStudent) Or _
            Not Skills_ValidateFavoriteGrantedDirectTarget($iSkillId, $iTargetStudent) Then
        Return False
    EndIf
    If Not Skills_ValidateSkillBeforeApplyByIndex($iSkillIndex) Then
        Return False
    EndIf

    If SkillCast_TryStart($SKILL_CAST_KIND_PAIR, $iSkillIndex, $iSkillId, $iSourceStudent, $iTargetStudent) Then
        Return True
    EndIf

    Return Skills_ApplyPairSkillNow($iSkillIndex, $iSourceStudent, $iTargetStudent)
EndFunc

; Corps d'application de Skills_UseSkillOnStudentPair, isole pour pouvoir etre
; rejoue a la fin de la cinematique d'attaque (issue #684).
Func Skills_ApplyPairSkillNow($iSkillIndex, $iSourceStudent, $iTargetStudent)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        $g_sSkillsLastError = "Skill introuvable."
        Return False
    EndIf

    Local $sLogicKey = StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY]))
    Switch $sLogicKey
        Case "swap_students"
            ; Mis en scene par sa partition (SkillScore_BuildSwap, issue #1134),
            ; l'echange a deja ete annonce et ses places marquees : l'annonce et
            ; les effets ci-dessous ne valent que pour une application directe.
            Local $bStaged = SkillScore_IsPlaying()
            ; James annonce l'echange avant que les eleves ne se deplacent (#605).
            If Not $bStaged Then
                Local $mSwapNames[]
                $mSwapNames["name1"] = Render_GetStudentFirstName($iSourceStudent)
                $mSwapNames["name2"] = Render_GetStudentFirstName($iTargetStudent)
                Room_StartDecorSay("T_SwapTwoStudents", 0, $mSwapNames)
            EndIf
            ; Places relevees AVANT l'echange : Scene_SwapStudentsTables ecrase
            ; les ROW/COL des deux eleves (US #902).
            Local $iRowA = $g_aStudents[$iSourceStudent][$STUDENT_ROW]
            Local $iColA = $g_aStudents[$iSourceStudent][$STUDENT_COL]
            Local $iRowB = $g_aStudents[$iTargetStudent][$STUDENT_ROW]
            Local $iColB = $g_aStudents[$iTargetStudent][$STUDENT_COL]
            If Not Scene_SwapStudentsTables($iSourceStudent, $iTargetStudent) Then
                $g_sSkillsLastError = "Echange impossible."
                Return False
            EndIf
            Local $bSourceChatted = Skills_StopChatOnSeatChange($iSourceStudent)
            Local $bTargetChatted = Skills_StopChatOnSeatChange($iTargetStudent)
            If $bSourceChatted Then Skills_QueueChatOnNewSeat($iSourceStudent)
            If $bTargetChatted Then Skills_QueueChatOnNewSeat($iTargetStudent)
            If Not $bStaged Then SkillCast_PlaySwapSeatFx($iRowA, $iColA, $iRowB, $iColB)
            ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
        Case Else
            $g_sSkillsLastError = "Action de paire non implemente."
            Return False
    EndSwitch

    Return Skills_FinalizeAppliedSkillByIndex($iSkillIndex)
EndFunc

Func Skills_UsePairSkillOnEmptyTable($iSkillId, $iSourceStudent, $iTableIndex)
    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        $g_sSkillsLastError = "Skill introuvable."
        Return False
    EndIf
    If StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY])) <> "swap_students" Then
        $g_sSkillsLastError = "Action incompatible."
        Return False
    EndIf
    If $iSourceStudent < 0 Or $iSourceStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve source invalide."
        Return False
    EndIf
    ; Pendant de Skills_ValidatePairTargets pour le deplacement vers une place
    ; vide (US #998) : sans ce test, un eleve battu partait quand meme s'asseoir
    ; sur la place retenue en 1ere selection.
    If Not StudentAttacks_IsActive($iSourceStudent, True) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Or Scene_IsTableOccupiedForMovement($iTableIndex) Then
        $g_sSkillsLastError = "Place cible invalide."
        Return False
    EndIf
    If Not Skills_ValidateFavoriteGrantedDirectTarget($iSkillId, $iSourceStudent) Then
        Return False
    EndIf
    If Not Skills_ValidateSkillBeforeApplyByIndex($iSkillIndex) Then
        Return False
    EndIf

    If SkillCast_TryStart($SKILL_CAST_KIND_PAIR_TABLE, $iSkillIndex, $iSkillId, $iSourceStudent, $iTableIndex) Then
        Return True
    EndIf

    Return Skills_ApplyPairTableSkillNow($iSkillIndex, $iSourceStudent, $iTableIndex)
EndFunc

; Corps d'application de Skills_UsePairSkillOnEmptyTable, isole pour pouvoir
; etre rejoue a la fin de la cinematique d'attaque (issue #684).
Func Skills_ApplyPairTableSkillNow($iSkillIndex, $iSourceStudent, $iTableIndex)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        $g_sSkillsLastError = "Skill introuvable."
        Return False
    EndIf

    ; Mis en scene par sa partition (issue #1134) : annonce et places deja jouees.
    Local $bStaged = SkillScore_IsPlaying()
    ; James annonce le changement de place avant que l'eleve ne se deplace (#605).
    If Not $bStaged Then
        Local $mSwapName[]
        $mSwapName["name"] = Render_GetStudentFirstName($iSourceStudent)
        Room_StartDecorSay("T_SwapOneStudent", 0, $mSwapName)
    EndIf
    ; Place de depart relevee AVANT le deplacement, celle d'arrivee lue sur la
    ; table visee : Scene_MoveStudentToTable ecrase les ROW/COL (US #902).
    Local $iFromRow = $g_aStudents[$iSourceStudent][$STUDENT_ROW]
    Local $iFromCol = $g_aStudents[$iSourceStudent][$STUDENT_COL]
    Local $iToRow = $g_aTables[$iTableIndex][$TABLE_ROW]
    Local $iToCol = $g_aTables[$iTableIndex][$TABLE_COL]
    If Not Scene_MoveStudentToTable($iSourceStudent, $iTableIndex) Then
        $g_sSkillsLastError = "Deplacement impossible."
        Return False
    EndIf
    If Skills_StopChatOnSeatChange($iSourceStudent) Then Skills_QueueChatOnNewSeat($iSourceStudent)
    If Not $bStaged Then SkillCast_PlaySwapSeatFx($iFromRow, $iFromCol, $iToRow, $iToCol)
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)

    Return Skills_FinalizeAppliedSkillByIndex($iSkillIndex)
EndFunc

; « Changement de place » (7 ; Solver, methode 4783, issue #1212) : un eleve
; deplace qui discutait perd Discute -- ses interlocuteurs sont liberes
; (StateLinks.au3) --, puis tente aussitot Papote avec un nouveau voisin. Les deux
; eleves d'un echange perdent Discute avant que l'un ou l'autre ne papote.
Func Skills_StopChatOnSeatChange($iStudent)
    If Not State_StudentHasEtat($iStudent, $SKILLS_STATE_CHAT) Then Return False
    State_RemoveActiveState($iStudent, $SKILLS_STATE_CHAT)
    Return True
EndFunc

; L'attaque imposee part des que l'action de James est jouee
; (StudentAttacks_DispatchPendingTurn) ; elle est perdue si l'eleve ne peut plus
; la lancer ou n'a pas de voisin libre (StudentAttacks_PopForcedAttack).
Func Skills_QueueChatOnNewSeat($iStudent)
    StudentAttacks_QueueForcedAttack($iStudent, $SKILLS_PAPOTE_ATTACK_ID)
EndFunc

Func Skills_ValidatePairTargets($iSourceStudent, $iTargetStudent)
    If $iSourceStudent < 0 Or $iSourceStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve source invalide."
        Return False
    EndIf
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve cible invalide."
        Return False
    EndIf
    If $iSourceStudent = $iTargetStudent Then
        $g_sSkillsLastError = "Deux eleves distincts sont requis."
        Return False
    EndIf
    ; Les deux eleves doivent etre actifs (Solver, methode 4783 ; issue #1212).
    If Not StudentAttacks_IsActive($iSourceStudent, True) Or Not StudentAttacks_IsActive($iTargetStudent, True) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf
    Return True
EndFunc

Func Skills_ValidateFavoriteGrantedDirectTarget($iSkillId, $iStudent)
    If Skills_IsFavoriteDirectTargetForbidden($iSkillId, $iStudent) Then
        $g_sSkillsLastError = L10n_Get("_Err_CantTargetPet")
        Return False
    EndIf
    Return True
EndFunc

Func Skills_IsFavoriteDirectTargetForbidden($iSkillId, $iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    Local $iFavoriteStudent = Skills_GetFavoriteStudentIndex()
    If $iFavoriteStudent < 0 Or $iStudent <> $iFavoriteStudent Then
        Return False
    EndIf

    Local $iFavoriteSkillId = Skills_GetFavoriteGrantedSkillId()
    If $iFavoriteSkillId < 0 Then
        Return False
    EndIf

    ; Les actions de chouchou sur une table (Même pas drôle, Chut !) ne refusent
    ; pas le chouchou : l'original ne le teste que sur une cible unique (Solver,
    ; methode 4783 ; issue #1212).
    If Skills_IsTableTargetRequired($iSkillId) Then
        Return False
    EndIf

    Return (Int($iSkillId) = Int($iFavoriteSkillId))
EndFunc

Func Skills_ValidateSkillBeforeApplyByIndex($iSkillIndex)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        $g_sSkillsLastError = "Skill introuvable."
        Return False
    EndIf

    Local $iSkillId = Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ID])
    If Not Skills_IsUnlocked($iSkillId) Then
        $g_sSkillsLastError = "Skill verrouillee."
        Return False
    EndIf
    If Not Skills_MatchesCurrentContext($iSkillId) Then
        $g_sSkillsLastError = "Skill indisponible dans ce contexte."
        Return False
    EndIf
    If Not Skills_AreTriggersValidForCurrentContext($iSkillId) Then
        $g_sSkillsLastError = "Trigger de skill indisponible."
        Return False
    EndIf
    If Not Skills_HasEnoughCost($g_aSkillCache[$iSkillIndex][$SKILL_DEF_COST]) Then
        $g_sSkillsLastError = "Cout insuffisant."
        Return False
    EndIf
    If Skills_GetCooldownRemaining($iSkillId) > 0 Then
        $g_sSkillsLastError = "Skill en cooldown."
        Return False
    EndIf
    If Not Skills_IsRuntimeImplementedByIndex($iSkillIndex) Then
        $g_sSkillsLastError = "Effet de skill non implemente."
        Return False
    EndIf

    $g_sSkillsLastError = ""
    Return True
EndFunc

Func Skills_FinalizeAppliedSkillByIndex($iSkillIndex)
    If $iSkillIndex < 0 Or $iSkillIndex >= UBound($g_aSkillCache) Then
        Return False
    EndIf

    ; Un eleve qui leve la main ne perd plus sa demande des que le prof fait
    ; autre chose (US #751) : elle tient le nombre de tours tire avec elle, et
    ; c'est l'avance de tour qui la fait retomber (RaiseHand_OnTurnAdvance,
    ; issue #1195).

    ; Statistiques de carriere (issue #1317) : competence lancee en classe, hors
    ; « Plus de choix » (un achat, pas une competence).
    If Scene_IsSchool() And StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY])) <> "more_choices" Then
        CareerStats_Add($CAREER_STAT_SKILLS_CAST)
    EndIf

    If Skills_DebugCanUseRandomHandSkill($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ID]) Then
        Hud_ClearSelection()
        Return True
    EndIf

    If Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_CD]) > 0 Then
        Skills_SetCooldownRemaining($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ID], $g_aSkillCache[$iSkillIndex][$SKILL_DEF_CD])
    EndIf

    Hud_ClearSelection()
    ; Action d'intercours (offclass_*) : le tour est consomme par
    ; OffClass_FinishAction a la fin de la cinematique, pas ici, sinon il serait
    ; compte deux fois pour le chemin HUD (issue #812).
    Local $bOffClassTurnHandled = $g_bOffClassTurnHandled
    $g_bOffClassTurnHandled = False
    If $bOffClassTurnHandled Then
        Return True
    EndIf

    If SkillsModel_ShouldEndTurn($g_aSkillCache[$iSkillIndex][$SKILL_DEF_COST]) Then
        Scene_AdjustTurnElapsed($g_aSkillCache[$iSkillIndex][$SKILL_DEF_COST])
    ElseIf Skills_IsFavoriteGrantedActionSkill($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ID]) Then
        ; Action du chouchou : gratuite (ne consomme pas de tour) -> "Rejouez !" (#463)
        ReplayText_Request()
    EndIf

    Return True
EndFunc

Func Skills_HasFavoriteStudent()
    Return (Skills_GetFavoriteStudentIndex() >= 0)
EndFunc

Func Skills_GetFavoriteStudentIndex()
    For $i = 0 To UBound($g_aStudents) - 1
        If State_StudentHasEtat($i, $STUDENT_ETAT_ID_FAVORITE) And State_IsStudentActive($i) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Skills_GetFavoriteGrantedSkillId()
    Local $iFavoriteStudent = Skills_GetFavoriteStudentIndex()
    If $iFavoriteStudent < 0 Then
        Return -1
    EndIf
    Return Data_GetStudentSpecialActionId($iFavoriteStudent)
EndFunc

; Index du slot d'action de la rangee basse qui porte l'action accordee par le
; chouchou (celui qui remplace « choisir un chouchou », cf.
; Skills_CollectHudActionSkillIds), ou -1 : pas de chouchou, ou un chouchou sans
; action speciale — dans ce cas l'icone du slot ne change pas.
Func Skills_GetFavoriteActionSlotIndex()
    Local $iFavoriteSkillId = Skills_GetFavoriteGrantedSkillId()
    If $iFavoriteSkillId < 0 Then
        Return -1
    EndIf

    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Skills_GetHudActionSlotSkillId($i) = $iFavoriteSkillId Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Skills_AreAllTurnHandSlotsEmpty()
    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        If Int($g_aProfTurnSkills[$i]) >= 0 Then
            Return False
        EndIf
    Next
    Return True
EndFunc

Func Skills_HandleBuyAction()
    For $i = 0 To 2
        If Scene_GetProfItemCount($i) <= 0 Then
            Scene_SetProfItemCount($i, 1)
            Teacher_ShowFloatingText("+1 " & Skills_GetItemPickupLabel($i), 0xFFB7F0A4)
            Return True
        EndIf
    Next

    $g_sSkillsLastError = "Aucun objet a acheter."
    Return False
EndFunc

Func Skills_HandlePickUpAction()
    Local $iItemIndex = Skills_SelectPickupItemIndex()
    If $iItemIndex < 0 Then
        $g_sSkillsLastError = "Aucun objet a ramasser."
        Return False
    EndIf

    Scene_SetProfItemCount($iItemIndex, Scene_GetProfItemCount($iItemIndex) + 1)
    Teacher_ShowFloatingText("+1 " & Skills_GetItemPickupLabel($iItemIndex), $COLOR_FLOAT_PEACH)
    Skills_ClearEventTrigger()
    Return True
EndFunc

Func Skills_SelectPickupItemIndex()
    Local $aEmptyItems[0]
    Local $aAllItems[3] = [0, 1, 2]

    For $i = 0 To 2
        If Scene_GetProfItemCount($i) <= 0 Then
            ReDim $aEmptyItems[UBound($aEmptyItems) + 1]
            $aEmptyItems[UBound($aEmptyItems) - 1] = $i
        EndIf
    Next

    If UBound($aEmptyItems) > 0 Then
        Return Int($aEmptyItems[Random(0, UBound($aEmptyItems) - 1, 1)])
    EndIf

    Return Int($aAllItems[Random(0, UBound($aAllItems) - 1, 1)])
EndFunc

Func Skills_GetItemPickupLabel($iItemIndex)
    Switch Int($iItemIndex)
        Case 0
            Return "boisson"
        Case 1
            Return "eponge"
        Case 2
            Return "pilule"
    EndSwitch

    Return "objet"
EndFunc

; « Plus de choix » : 2 actions de plus pour ce tour, contre du budget (issue
; #1198). Budget insuffisant : refus avec le message d'erreur, rien n'est ajoute.
; Le budget n'est debite qu'une fois les actions reellement ajoutees.
Func Skills_HandleMoreChoicesAction()
    If Skills_HasTemporaryTurnHandBonus() Then
        $g_sSkillsLastError = "Plus de choix deja utilise."
        Return False
    EndIf

    If Not BudgetRules_CanAfford(Int($g_tScene[$SCENE_PROF_BUDGET]), $BUDGET_COST_MORE_SLOTS) Then
        $g_sSkillsLastError = "Budget insuffisant."
        ErrorOverlay_Show("_Err_NotEnoughMoney")
        Return False
    EndIf

    Local $iAddedCount = Skills_AddTemporaryTurnHandSkills($BUDGET_MORE_SLOTS_COUNT)
    If $iAddedCount <= 0 Then
        $g_sSkillsLastError = "Aucun emplacement supplementaire disponible."
        Return False
    EndIf

    ; Les actions ajoutees comptent dans la main AVANT la depense : si elle
    ; debloque la case au cadenas (issue #1269), le decalage de la main les
    ; emporte avec les autres.
    $g_iProfSkillTempBonus += $iAddedCount
    Budget_Spend($BUDGET_COST_MORE_SLOTS)
    Skills_InvalidateVisibilityCache()
    Hud_ValidateSelection()

    ; Roulette uniquement sur les actions supplementaires qui viennent d'apparaitre
    ; (les dernieres roues visibles), les actions deja en place restent affichees.
    ; Elle ne bloque pas les actions : elles se degrisent des que les nouvelles
    ; apparaissent, comme dans l'original.
    SkillRoulette_StartRange(Hud_GetVisibleSkillCount() - $iAddedCount, $iAddedCount, False)
    ; James met la main a la poche, sans quitter sa place (issue #1211).
    SceneScore_StartMoreSlots()
    Return True
EndFunc

Func Skills_HasTemporaryTurnHandBonus()
    Return (Int($g_iProfSkillTempBonus) > 0)
EndFunc

Func Skills_RecalculateTemporaryTurnHandBonusFromHand()
    Local $iBaseHandSize = Skills_GetBaseHandSize()
    Local $iBonus = 0
    For $i = $iBaseHandSize To UBound($g_aProfTurnSkills) - 1
        If Int($g_aProfTurnSkills[$i]) < 0 Then
            ContinueLoop
        EndIf
        If Not Skills_IsTeacherSkillIdAllowed($g_aProfTurnSkills[$i]) Or Skills_GetIndexById($g_aProfTurnSkills[$i]) < 0 Then
            $g_aProfTurnSkills[$i] = -1
            ContinueLoop
        EndIf
        $iBonus += 1
    Next
    $g_iProfSkillTempBonus = $iBonus
EndFunc

Func Skills_AddTemporaryTurnHandSkills($iRequestedCount)
    Local $iTargetCount = Int($iRequestedCount)
    If $iTargetCount < 1 Then
        Return 0
    EndIf

    ; Le « + » (Plus de choix) tire comme la main du tour, parmi les actions qui
    ; n'y sont pas deja (Teacher, methode 4894 ; issue #1218). Une action en
    ; recharge ne sort qu'en repli, recharge alors remise a 0.
    Local $aPicked[0]
    Skills_DrawHandSlots($iTargetCount, $aPicked, True)
    If UBound($aPicked) = 0 Then
        Return 0
    EndIf

    Local $iStartSlot = Skills_GetCurrentHandSize()
    Local $iRequiredSize = $iStartSlot + $iTargetCount
    If $iRequiredSize > UBound($g_aProfTurnSkills) Then
        Local $iOldSize = UBound($g_aProfTurnSkills)
        ReDim $g_aProfTurnSkills[$iRequiredSize]
        For $i = $iOldSize To $iRequiredSize - 1
            $g_aProfTurnSkills[$i] = -1
        Next
    EndIf

    Local $iAddedCount = 0
    For $iSlot = $iStartSlot To UBound($g_aProfTurnSkills) - 1
        If $iAddedCount >= $iTargetCount Or $iAddedCount >= UBound($aPicked) Then
            ExitLoop
        EndIf

        $g_aProfTurnSkills[$iSlot] = $aPicked[$iAddedCount]
        $iAddedCount += 1
    Next

    Return $iAddedCount
EndFunc

; Seul point d'entree des depenses de budget (issue #1269) : « Plus de choix »,
; assistants, objets, dossiers du psy et toute depense future passent par ici.
; Budget insuffisant : rien ne change, False. Sinon le budget est debite et la
; premiere depense debloque a vie l'emplacement au cadenas (MONEY_SPENT, garde en
; sauvegarde) ; en classe, la case se remplit tout de suite.
Func Budget_Spend($iCost)
    Local $iBudget = Int($g_tScene[$SCENE_PROF_BUDGET])
    If Not BudgetRules_CanAfford($iBudget, $iCost) Then
        Return False
    EndIf

    Local $bSlotUnlocked = (Int($g_tScene[$SCENE_PROF_MONEY_SPENT]) > 0)
    $g_tScene[$SCENE_PROF_BUDGET] = BudgetRules_Spend($iBudget, $iCost)
    CareerStats_Add($CAREER_STAT_BUDGET_SPENT, Int($iCost))
    If BudgetRules_SpendUnlocksSlot($bSlotUnlocked, $iCost) Then
        Skills_UnlockPurchaseSlot()
    EndIf
    Return True
EndFunc

; Seul point d'entree des gains de budget (issue #1317) : recompenses de fin de
; cours, objectifs bonus, prime de professeur du mois. Un montant nul ou negatif
; ne change rien. Compte le budget gagne de la carriere.
; Pendant Noel, le montant est majore de 20 % (issue #1390, Xmas_BoostGain) :
; $iAmount est le montant de base, et tout montant affiche avant d'etre credite
; passe par Budget_GetEarnedAmount. Renvoie le budget reellement credite.
Func Budget_Earn($iAmount)
    $iAmount = Budget_GetEarnedAmount($iAmount)
    If $iAmount <= 0 Then Return 0
    $g_tScene[$SCENE_PROF_BUDGET] = Int($g_tScene[$SCENE_PROF_BUDGET]) + $iAmount
    CareerStats_Add($CAREER_STAT_BUDGET_EARNED, $iAmount)
    Return $iAmount
EndFunc

; Budget que crediterait Budget_Earn pour un montant de base (bonus de Noel).
Func Budget_GetEarnedAmount($iAmount)
    Return Xmas_BoostGain(Int($iAmount))
EndFunc

; Ennui retire ou ajoute par une competence de James : Student_ApplyBoredomDelta,
; plus le compte de l'ennui retire de la carriere (issue #1317). Les etats, les
; objets et les attaques d'eleves passent directement par Student_ApplyBoredomDelta.
Func Skills_ApplyBoredomDelta($iStudent, $iDelta)
    Local $iApplied = Student_ApplyBoredomDelta($iStudent, $iDelta)
    If $iApplied < 0 Then CareerStats_Add($CAREER_STAT_BOREDOM_REMOVED, -$iApplied)
    Return $iApplied
EndFunc

; Deblocage a vie de l'emplacement au cadenas. En classe, la case recoit tout de
; suite une action, tiree comme le « + » et revelee par la roulette ; hors classe,
; la main du prochain cours la comptera d'elle-meme (Skills_GetBaseHandSize ne
; retire plus la case).
Func Skills_UnlockPurchaseSlot()
    Local $bWasConfigured = Skills_HasLockedPurchaseSlot()
    Local $iOldHandSize = Skills_GetCurrentHandSize()
    $g_tScene[$SCENE_PROF_MONEY_SPENT] = 1
    ; Echec du tirage (aucune action disponible) : la case reste vide jusqu'a la
    ; main du tour suivant, le deblocage, lui, est acquis.
    Local $bFilled = False
    If $bWasConfigured Then
        $bFilled = Skills_FillUnlockedPurchaseSlot($iOldHandSize)
    EndIf

    Skills_InvalidateVisibilityCache()
    Render_InvalidateHudCache()
    Hud_ValidateSelection()

    If $bFilled Then
        Skills_StartUnlockedSlotRoulette(Int($g_aProfTurnSkills[0]))
    EndIf
EndFunc

; Roue sur la case qui vient de se debloquer (issue #1269). Elle tourne seule,
; a cote de la roulette de « Plus de choix » qui peut demarrer dans la foulee,
; sans bloquer les actions. Les actions d'evenement passent avant la main dans
; la rangee : on cherche donc le slot qui porte l'action tiree.
Func Skills_StartUnlockedSlotRoulette($iSkillId)
    If $iSkillId < 0 Then
        Return
    EndIf
    For $i = 0 To Hud_GetSkillSlotCount() - 1
        If Skills_GetHudSlotSkillId($i) = $iSkillId Then
            Local $aReels[1] = [$i]
            SkillRoulette_StartSlots($HUD_SLOT_SKILL, $aReels)
            Return
        EndIf
    Next
EndFunc

; Clic sur la case au cadenas : elle ne se debloque plus au clic (issue #1269),
; une infobulle rappelle qu'il faut depenser du budget. Le clic est consomme.
Func Skills_HandleLockedPurchaseSlot()
    $g_bSkillsLockedSlotTipShown = True
    Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
    Return True
EndFunc

; Infobulle de la case au cadenas : affichee apres un clic, tant que la souris
; reste sur la case.
Func Skills_IsLockedSlotTipShown()
    If Not $g_bSkillsLockedSlotTipShown Then
        Return False
    EndIf
    If $g_iHudHoverType <> $HUD_SLOT_SKILL Or Not Skills_IsLockedPurchaseSlotIndex($g_iHudHoverIndex) Then
        $g_bSkillsLockedSlotTipShown = False
    EndIf
    Return $g_bSkillsLockedSlotTipShown
EndFunc

Func Skills_FillUnlockedPurchaseSlot($iOldHandSize)
    Local $iNewHandSize = Skills_GetCurrentHandSize()
    If $iNewHandSize <= $iOldHandSize Then
        $g_sSkillsLastError = "Aucun emplacement supplementaire disponible."
        Return False
    EndIf

    ; Meme tirage que le « + » : au poids, hors actions deja en main (#1218).
    Local $aPicked[0]
    Skills_DrawHandSlots(1, $aPicked, True)
    If UBound($aPicked) = 0 Then
        $g_sSkillsLastError = "Aucun nouveau skill disponible."
        Return False
    EndIf

    ; La main s'allonge d'une case : le tableau doit la contenir, sinon le
    ; decalage perdrait la derniere action (« Plus de choix » deja en main).
    If $iNewHandSize > UBound($g_aProfTurnSkills) Then
        Local $iOldSize = UBound($g_aProfTurnSkills)
        ReDim $g_aProfTurnSkills[$iNewHandSize]
        For $i = $iOldSize To $iNewHandSize - 1
            $g_aProfTurnSkills[$i] = -1
        Next
    EndIf

    Local $iShiftEnd = $iOldHandSize
    If $iShiftEnd > UBound($g_aProfTurnSkills) - 1 Then
        $iShiftEnd = UBound($g_aProfTurnSkills) - 1
    EndIf
    For $i = $iShiftEnd To 1 Step -1
        $g_aProfTurnSkills[$i] = $g_aProfTurnSkills[$i - 1]
    Next

    $g_aProfTurnSkills[0] = $aPicked[0]
    Return True
EndFunc

; Tirage de $iSlots actions de la main aleatoire, regle de l'original (Teacher,
; methode 4894 ; issue #1218). Pool = actions debloquees de la main aleatoire dont
; la logique existe, recharge comprise ; le cout en tours n'entre pas en compte.
; $bExcludeHand : les actions deja en main sont exclues (« Plus de choix »,
; emplacement achete) ; sinon elles forment la main du tour precedent et pesent
; 1 de moins. Les actions prises en repli (aucune hors recharge) voient leur
; recharge remise a 0. $aPicked recoit les ids dans l'ordre du tirage.
Func Skills_DrawHandSlots($iSlots, ByRef $aPicked, $bExcludeHand)
    ReDim $aPicked[0]
    Local $aPool[0]
    Skills_CollectSkillIdsByAvailability($SKILL_CONTEXT_IN_CLASS, $SKILL_MODE_RANDOM_HAND, $SKILL_SLOT_GROUP_COURSE_SKILLS, $aPool, False)

    Local $iLearnedCount = Skills_CountLearnedSkills()
    Local $aIds[0], $aWeights[0], $aCooldowns[0]
    For $i = 0 To UBound($aPool) - 1
        Local $iSkillId = Int($aPool[$i])
        Local $iIndex = Skills_GetIndexById($iSkillId)
        If Not Skills_IsRuntimeImplementedByIndex($iIndex) Then ContinueLoop
        Local $bInHand = Skills_ContainsSkillId($g_aProfTurnSkills, $iSkillId)
        If $bExcludeHand And $bInHand Then ContinueLoop

        Local $iCount = UBound($aIds)
        ReDim $aIds[$iCount + 1]
        ReDim $aWeights[$iCount + 1]
        ReDim $aCooldowns[$iCount + 1]
        $aIds[$iCount] = $iSkillId
        $aWeights[$iCount] = HandDrawRules_Weight( _
                ($g_aSkillCache[$iIndex][$SKILL_DEF_HAND_GROUP] = $SKILL_HAND_GROUP_LEARNED), _
                $iLearnedCount, $bInHand)
        $aCooldowns[$iCount] = Skills_GetCooldownRemaining($iSkillId)
    Next

    Local $aResetIds[0]
    HandDrawRules_DrawSlots($aIds, $aWeights, $aCooldowns, $iSlots, $aPicked, $aResetIds)
    For $i = 0 To UBound($aResetIds) - 1
        Skills_SetCooldownRemaining($aResetIds[$i], 0)
    Next
    Return UBound($aPicked)
EndFunc

; Skills appris de James au sens du tirage (Teacher, methode 4894) : actions
; 'learned' debloquees, hors actions rapides. Fixe les paliers de poids.
Func Skills_CountLearnedSkills()
    Local $iCount = 0
    For $i = 0 To UBound($g_aSkillCache) - 1
        If $g_aSkillCache[$i][$SKILL_DEF_HAND_GROUP] <> $SKILL_HAND_GROUP_LEARNED Then ContinueLoop
        If Int($g_aSkillCache[$i][$SKILL_DEF_QUICK]) <> 0 Then ContinueLoop
        If Not Skills_IsUnlocked($g_aSkillCache[$i][$SKILL_DEF_ID]) Then ContinueLoop
        $iCount += 1
    Next
    Return $iCount
EndFunc

Func Skills_GetBaseHandSize()
    Local $iCount = Int($g_tScene[$SCENE_PROF_SKILL_COUNT])
    If Skills_HasLockedPurchaseSlotConfigured() Then
        $iCount -= 1
    EndIf
    If $iCount < 1 Then
        $iCount = 1
    ElseIf $iCount > Skills_GetPermanentHandSizeCap() Then
        $iCount = Skills_GetPermanentHandSizeCap()
    EndIf

    ; +1 skill tiré au hasard par tour et par niveau du passif extra_action_draw.
    ; Le dernier slot du tableau reste réservé au bonus temporaire (more_choices).
    $iCount += SkillChoice_GetPassiveTotal("extra_action_draw")
    Local $iMaxSlots = UBound($g_aProfTurnSkills) - 1
    If $iCount > $iMaxSlots Then
        $iCount = $iMaxSlots
    EndIf
    Return $iCount
EndFunc

Func Skills_GetLockedPurchaseSkillId()
    Return 74
EndFunc

Func Skills_HasLockedPurchaseSlotConfigured()
    If Int($g_tScene[$SCENE_PROF_MONEY_SPENT]) > 0 Then
        Return False
    EndIf
    Return (Skills_GetIndexById(Skills_GetLockedPurchaseSkillId()) >= 0)
EndFunc

Func Skills_HasLockedPurchaseSlot()
    If Not Scene_IsSchool() Then
        Return False
    EndIf
    If Skills_IsDebugRandomHandEnabled() Then
        Return False
    EndIf
    Return Skills_HasLockedPurchaseSlotConfigured()
EndFunc

Func Skills_IsLockedPurchaseSlotIndex($iSlotIndex)
    Return (Skills_HasLockedPurchaseSlot() And Int($iSlotIndex) = 0)
EndFunc

; Cap des slots permanents achetables (hors passif extra_action_draw et bonus
; temporaire) : valeur historique, decorrelee de la taille du tableau.
Func Skills_GetPermanentHandSizeCap()
    Return 4
EndFunc

Func Skills_GetCurrentHandSize()
    Local $iCount = Skills_GetBaseHandSize() + Int($g_iProfSkillTempBonus)
    If $iCount < 1 Then
        Return 1
    EndIf
    If $iCount > UBound($g_aProfTurnSkills) Then
        Return UBound($g_aProfTurnSkills)
    EndIf
    Return $iCount
EndFunc

; $bDryRun : compte seulement les eleves qui avanceraient, sans rien deplacer
; (refus _Err_UselessAction avant le cast, cf. Skills_IsUselessUse).
Func Skills_HandleLeaderAction($iSourceSkillId = -1, $bDryRun = False)
    Local $iMaxCol = -1
    Local $iMaxRow = -1
    For $i = 0 To UBound($g_aTables) - 1
        If Int($g_aTables[$i][$TABLE_COL]) > $iMaxCol Then
            $iMaxCol = Int($g_aTables[$i][$TABLE_COL])
        EndIf
        If Int($g_aTables[$i][$TABLE_ROW]) > $iMaxRow Then
            $iMaxRow = Int($g_aTables[$i][$TABLE_ROW])
        EndIf
    Next
    If $iMaxCol < 0 Or $iMaxRow < 1 Then
        $g_sSkillsLastError = "Aucun eleve a avancer."
        Return False
    EndIf

    ; Compactage vers l'avant (issue #632). On traite les rangs des eleves du
    ; FOND vers le tableau : chaque eleve vise la place libre la plus avancee
    ; possible (scan du 1er rang vers l'arriere, arret a son propre rang). Les
    ; places retenues sont reservees dans une occupation locale pour que les
    ; eleves suivants les voient prises, mais le deplacement reel est DIFFERE :
    ; l'eleve reste assis a sa place jusqu'a l'expiration de son delai aleatoire
    ; (depart ~simultane sur une fenetre de 500 ms, sans se lever avant). Des
    ; qu'un eleve ne peut pas avancer on s'arrete : traiter du fond garantit
    ; qu'aucun eleve plus avance ne le pourra (les rangs devant sont tous pleins).
    Local $aOccupied[UBound($g_aTables)]
    For $i = 0 To UBound($g_aTables) - 1
        $aOccupied[$i] = Scene_IsTableOccupiedForMovement($i)
    Next

    Local $iMoveCount = 0
    Local $bStop = False
    For $iRow = $iMaxRow To 1 Step -1
        For $iCol = 0 To $iMaxCol
            Local $iSourceTable = Scene_FindTableIndex($iRow, $iCol)
            If $iSourceTable < 0 Then
                ContinueLoop
            EndIf

            Local $iStudent = Int($g_aTables[$iSourceTable][$TABLE_OCCUPANT])
            If $iStudent < 0 Or Not Skills_IsStudentInSkillArea($iSourceSkillId, $iStudent) Then
                ContinueLoop
            EndIf

            Local $iTargetTable = Skills_FindFrontmostFreeSeat($iRow, $iCol, $iMaxCol, $aOccupied)
            If $iTargetTable < 0 Then
                $bStop = True
                ExitLoop
            EndIf

            $aOccupied[$iTargetTable] = True
            If Not $bDryRun Then
                StudentMove_EnqueueDelayed($iStudent, $iTargetTable, Random(0, $SKILLS_LEADER_WALK_STAGGER_MS, 1))
            EndIf
            $iMoveCount += 1
        Next
        If $bStop Then
            ExitLoop
        EndIf
    Next

    If $iMoveCount = 0 Then
        $g_sSkillsLastError = "Aucun eleve a avancer."
        Return False
    EndIf
    Return True
EndFunc

; Place libre la plus proche du tableau devant un eleve assis en
; ($iCurrentRow, $iCurrentCol). Balaye les rangs du 1er (0) jusqu'a celui juste
; devant l'eleve ; sur le premier rang offrant une place, retient la colonne la
; plus proche de l'eleve. $aOccupied (par table) reflete les places deja prises
; ou reservees. Retourne l'index de table, ou -1 si rien devant.
Func Skills_FindFrontmostFreeSeat($iCurrentRow, $iCurrentCol, $iMaxCol, ByRef $aOccupied)
    For $iRow = 0 To $iCurrentRow - 1
        Local $iBestTable = -1
        Local $iBestDist = 0
        For $iCol = 0 To $iMaxCol
            Local $iTable = Scene_FindTableIndex($iRow, $iCol)
            If $iTable < 0 Then
                ContinueLoop
            EndIf
            If $aOccupied[$iTable] Then
                ContinueLoop
            EndIf
            Local $iDist = Abs($iCol - $iCurrentCol)
            If $iBestTable < 0 Or $iDist < $iBestDist Then
                $iBestTable = $iTable
                $iBestDist = $iDist
            EndIf
        Next
        If $iBestTable >= 0 Then
            Return $iBestTable
        EndIf
    Next
    Return -1
EndFunc

; « Punition generale » (skill 25) : chaque eleve actif perd son etat negatif le
; plus recent, et a $iChancePercent % de gagner $iBoredomDelta point d'ennui.
;
; Le nettoyage d'etats est immediat pour tout le monde -- il ne retire ni ne
; donne de POINT, la regle des $SEQUENCED_STEP_MS ne le concerne pas, et la
; classe doit se calmer d'un bloc au moment de la punition. Les points d'ennui,
; eux, tombent eleve par eleve (#972) : la classe entiere qui vire au rouge dans
; la meme frame ne se lisait pas.
;
; Le TIRAGE est fait ICI, dans la fenetre synchrone de l'action : seuls les
; eleves tires produisent une entree, et le sort d'un eleve ne depend pas de
; l'etat de la classe au moment ou son entree tombe.
Func Skills_HandleGeneralPunishmentWithChance($iChancePercent, $iBoredomDelta)
    Local $bApplied = False
    Local $aPunished[0]
    For $i = 0 To UBound($g_aStudents) - 1
        ; Eleves actifs seulement ; chacun perd son etat negatif le plus recent
        ; (Solver, methode 4783 ; issue #1212).
        If Not StudentAttacks_IsActive($i, True) Then
            ContinueLoop
        EndIf

        State_RemoveRecentNegativeStates($i, 1)
        If Random(1, 100, 1) <= Int($iChancePercent) And Int($iBoredomDelta) <> 0 Then
            ReDim $aPunished[UBound($aPunished) + 1]
            $aPunished[UBound($aPunished) - 1] = $i
        EndIf
        $bApplied = True
    Next

    Local $sOperator = (Int($iBoredomDelta) > 0) ? "add" : "sub"
    Local $iAmount = Abs(Int($iBoredomDelta))
    Skills_BeginSequencedBatch()
    For $i = 0 To UBound($aPunished) - 1
        Skills_EnqueueSequencedStatEffect($aPunished[$i], "boredom", $sOperator, $iAmount, _
                Skills_GetSequencedBatchCadence($i))
    Next

    Return $bApplied
EndFunc

Func Skills_GetSingleFocusedConcentrationStudent($iSkillId, $iTargetStudent)
    If Int($iSkillId) <> 3 And Int($iSkillId) <> 16 Then
        Return -1
    EndIf

    Local $aTargetStudents[0]
    If Not Skills_ResolveSelectedTargets($iSkillId, $iTargetStudent, $aTargetStudents) Then
        Return -1
    EndIf

    Local $iEligibleCount = 0
    Local $iEligibleStudent = -1
    For $i = 0 To UBound($aTargetStudents) - 1
        Local $iStudent = $aTargetStudents[$i]
        If Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) > 0 Then
            $iEligibleCount += 1
            $iEligibleStudent = $iStudent
        EndIf
    Next

    If $iEligibleCount = 1 Then
        Return $iEligibleStudent
    EndIf
    Return -1
EndFunc

; « Concentration ! » / « Chut ! » (skills 3 et 16) : l'etat n'existe pas comme
; ligne d'effet, il est pose apres coup sur l'unique eleve qui avait de l'ennui.
; Il est ENFILE a cadence 0 (#972), donc derriere les retraits d'ennui de
; l'action : sans cela il tomberait dans la fenetre synchrone et l'eleve
; deviendrait attentif AVANT d'avoir perdu son ennui.
Func Skills_HandleSingleFocusedConcentration($iStudent)
    If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
        Skills_EnqueueSequencedState(22, $iStudent, 0)
    EndIf
    Return True
EndFunc

Func Skills_StudentHasNegativeState($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID]) <> $iStudent Then
            ContinueLoop
        EndIf
        If State_GetDefinitionType(Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])) <= 0 Then
            Return True
        EndIf
    Next

    Return False
EndFunc

Func Skills_HandleSacrificeAction($iTargetStudent)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    If Not State_IsStudentActive($iTargetStudent) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf

    ; « Sacrifice » (28 ; Solver, methode 4783 ; Teacher, methode 4904) : 3
    ; points, a travers l'ennui si l'eleve en porte, et James PERD 1 point de
    ; self-control par point d'ennui que porte l'eleve -- tous, pas seulement
    ; ceux que le coup traverse (issue #1212).
    Local $iBoredom = Int($g_aStudents[$iTargetStudent][$STUDENT_BOREDOM])
    If $iBoredom > 0 Then
        Skills_ApplyTeacherDirectLife2Damage($iTargetStudent, $SKILLS_SACRIFICE_DAMAGE)
        Scene_AdjustProfHp(-$iBoredom)
    Else
        Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, $SKILLS_SACRIFICE_DAMAGE)
    EndIf
    Return True
EndFunc

Func Skills_HandleCounterAttackAction($iTargetStudent)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    ; La riposte ne porte que sur l'eleve qui vient de frapper James (#870) : sur
    ; tout autre eleve, le skill est bel et bien lance -- il coute son
    ; self-control, part en cooldown et joue sa mise en scene -- mais n'inflige
    ; rien. D'ou le True : un False annulerait le lancer.
    If $g_iSkillsLastTeacherDamageAmount <= 0 Or $g_iSkillsLastTeacherDamageStudent <> $iTargetStudent Then
        Return True
    EndIf

    Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, Int($g_iSkillsLastTeacherDamageAmount) * 2)
    Skills_ClearTeacherDamageMemory()
    Return True
EndFunc

Func Skills_HandleDefeatTriggersAttentiveNeighbors($iTargetStudent, $iDamage, $iStateId = 22)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    If Not State_IsStudentActive($iTargetStudent) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf

    Local $iOldHp = Int($g_aStudents[$iTargetStudent][$STUDENT_HP])
    Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, Int($iDamage))
    If $iOldHp > 0 And Int($g_aStudents[$iTargetStudent][$STUDENT_HP]) <= 0 Then
        ; Les voisins, ce sont les eleves de SA TABLE (#966) : la suite contigue
        ; de sieges de sa rangee, arretee par les allees et les bords de salle --
        ; et non les 8 tables autour, que l'US #962 avait mises la. C'est ce que
        ; disent les descriptions des skills qui portent cet effet.
        ; Voisins actifs seulement (Solver, methode 4783 ; issue #1212).
        Local $aNeighbors[0]
        Skills_BuildContiguousTableStudents($iTargetStudent, False, $aNeighbors, $SKILL_RULE_ACTIVE)

        ; L'etat ne tombe sur PERSONNE avant la fin de l'animation de gain d'XP de
        ; l'eleve battu (#966) : tous les voisins passent donc par la file
        ; sequencee, qui retient deja sur GameFeedback_IsQueueBusy -- aucun n'est pose
        ; dans la frame de la defaite. Le premier est enfile a cadence 0, il part
        ; des la fin de l'animation sans 250 ms de plus ; les suivants gardent le
        ; $SEQUENCED_STEP_MS d'ecart de tout etat pose sur plusieurs
        ; eleves (#878). L'horloge de la file n'est pas remise a zero : la premiere
        ; entree tombant a 0, elle passe quel qu'en soit l'etat -- et une file deja
        ; en vol n'est pas retardee.
        For $i = 0 To UBound($aNeighbors) - 1
            Skills_EnqueueSequencedState($iStateId, $aNeighbors[$i], Skills_GetSequencedBatchCadence($i))
        Next
    EndIf
    Return True
EndFunc

Func Skills_HandleDefeatTriggersGradeBonus($iTargetStudent, $iDamage, $fGradeBonus)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    If Not State_IsStudentActive($iTargetStudent) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf

    ; Le bonus de note du skill est applique dans le flux de defaite (via la note en
    ; attente) afin qu'il soit compte dans le total affiche par le texte flottant
    ; "Note : +X". S'il n'y a pas de defaite, le bonus en attente est simplement remis a 0.
    $g_fPendingDefeatGradeBonus = Number($fGradeBonus)
    Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, Int($iDamage))
    $g_fPendingDefeatGradeBonus = 0
    Return True
EndFunc

Func Skills_HandleDefeatTriggersExperienceBonus($iTargetStudent, $iDamage, $iXpBonus)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    If Not State_IsStudentActive($iTargetStudent) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf

    Local $iOldHp = Int($g_aStudents[$iTargetStudent][$STUDENT_HP])
    Skills_ApplyTeacherDirectLifeDamage($iTargetStudent, Int($iDamage))
    If $iOldHp > 0 And Int($g_aStudents[$iTargetStudent][$STUDENT_HP]) <= 0 And $iXpBonus > 0 Then
        Teacher_AddExperience($iXpBonus)
    EndIf
    Return True
EndFunc

Func Skills_HandleMathWhizAction($iTargetStudent)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    If Not State_IsStudentActive($iTargetStudent) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf

    ; « Devient KO » est un ETAT ($STUDENT_ETAT_ID_KO), pas une mise a zero des
    ; points de vie : l'eleve garde ses {life}, n'est pas battu (ni note, ni XP) et
    ; reste a sa table. L'etat porte lui-meme les drapeaux qui le sortent du jeu --
    ; untargetable, insensible, cannot_act. Il finit par tomber seul, par le tirage
    ; du tour des etats (StateTurn.au3, issue #1196).
    Local $iBoredomBefore = Int($g_aStudents[$iTargetStudent][$STUDENT_BOREDOM])
    State_AddActiveState($iTargetStudent, $STUDENT_ETAT_ID_KO)
    If $iBoredomBefore <= 0 Then
        Return True
    EndIf

    ; Un « attentif » par point d'ennui, mais au plus UN par eleve, tire parmi
    ; les eleves actifs qui ne sont pas deja Attentifs -- un Tres attentif peut
    ; l'etre (Solver, methode 4783 ; issue #1212).
    Local $aEligibleStudents[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iTargetStudent Then
            ContinueLoop
        EndIf
        If Not StudentAttacks_IsActive($i, True) Then
            ContinueLoop
        EndIf
        If State_StudentHasEtat($i, $SKILLS_STATE_ATTENTIVE) Then
            ContinueLoop
        EndIf
        ReDim $aEligibleStudents[UBound($aEligibleStudents) + 1]
        $aEligibleStudents[UBound($aEligibleStudents) - 1] = $i
    Next

    ; Moins d'eleves eligibles que de points d'ennui : les points en trop sont
    ; perdus, 4 {boredom} sur 2 eleves eligibles ne posent que 2 « attentif ».
    Local $iToApply = UBound($aEligibleStudents)
    If $iToApply = 0 Then
        Return True
    EndIf
    If $iToApply > $iBoredomBefore Then
        $iToApply = $iBoredomBefore
    EndIf

    ; Les etats tombent un par un, $SEQUENCED_STEP_MS d'ecart, le premier a
    ; cette meme distance du KO (#854) : la classe s'allume de proche en proche au
    ; lieu de basculer d'un bloc. Le tirage, lui, est fait ICI, dans la fenetre
    ; synchrone de l'action -- il porte sur les eleves eligibles a l'instant du KO.
    ; Tirage SANS remise : l'eleve tire est remplace par le dernier du sac, qui
    ; retrecit d'autant -- pas deux fois le meme eleve, et pas de re-tirage a vide.
    Skills_BeginSequencedBatch()
    Local $iBagSize = UBound($aEligibleStudents)
    For $i = 1 To $iToApply
        Local $iPick = Random(0, $iBagSize - 1, 1)
        Skills_EnqueueSequencedState($SKILLS_STATE_ATTENTIVE, $aEligibleStudents[$iPick])
        $iBagSize -= 1
        $aEligibleStudents[$iPick] = $aEligibleStudents[$iBagSize]
    Next
    Return True
EndFunc

Func Skills_HandleExcludeStudent($iTargetStudent)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf
    If Not State_IsStudentActive($iTargetStudent) Then
        $g_sSkillsLastError = "Eleve indisponible."
        Return False
    EndIf

    ; Exclusion (US #711) : l'eleve quitte le cours mais n'est PAS battu. Son
    ; cartable reste en place (on conserve l'occupation de sa table) ; il n'est
    ; plus ciblable/attaquant (Student_IsExcluded -> State_IsStudentActive = False)
    ; et le reste jusqu'au prochain cours. Le drapeau logique est pose tout de
    ; suite ; l'eleve reste toutefois dessine tant que son runner de sortie vit.
    $g_aStudents[$iTargetStudent][$STUDENT_EXCLUDED] = 1
    ; L'exclu perd ses etats negatifs et critiques, Discute compris, et garde les
    ; positifs (St, methode 4853 ; issue #1217). Son bavard et son amoureux en
    ; subissent les suites (StateLinks.au3).
    Local $bStatesLost = State_RemoveNegativeAndCriticalStates($iTargetStudent)

    ; L'eleve sort par la porte (marche + porte + fondu), la sortie de classe de
    ; l'original (L_StudentGoOut). Sa partition (SkillScore_BuildExclusion) joue
    ; encore le petit saut et les 500 ms qui la precedent : c'est elle qui le fait
    ; partir (issue #1485). Sans partition en cours, il part aussitot. Le runner
    ; passe $STUDENT_SEATED a False et dessine l'eleve jusqu'a la fin du fondu.
    If StudentExclude_DeferLeave($iTargetStudent) Then
        ; L_RemoveState : s.updatePose(), la pose SA_Cry est levee.
        If $bStatesLost Then SkillScore_ClearStudentPose($iTargetStudent)
    Else
        StudentExclude_Leave($iTargetStudent)
    EndIf
    Return True
EndFunc

Func Skills_HandleTransferBoredom($iTargetStudent)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf

    ; « Transfert » (66 ; Solver, methode 4783, issue #1212) : la cible perd la
    ; moitie arrondie de son ennui ; chaque voisin de TABLE ciblable (St,
    ; methode 4844) en recoit sa part entiere, le reste est perdu ; sans voisin
    ; de table, la cible recupere sa moitie. La regle vit dans BoredomShare.au3,
    ; ou la suite de tests peut l'atteindre.
    Local $iPot = BoredomShare_GetPot(Int($g_aStudents[$iTargetStudent][$STUDENT_BOREDOM]))
    If $iPot <= 0 Then
        Return True
    EndIf
    Skills_ApplyBoredomDelta($iTargetStudent, -$iPot)

    Local $aNeighbors[0]
    Skills_BuildContiguousTableStudents($iTargetStudent, False, $aNeighbors, $SKILL_RULE_TARGETABLE)
    Local $iNeighborCount = UBound($aNeighbors)
    If $iNeighborCount = 0 Then
        Skills_EnqueueSequencedBoredomGain($iTargetStudent, $iPot, 0)
        Return True
    EndIf

    Local $iShare = BoredomShare_GetShare($iPot, $iNeighborCount)
    If $iShare <= 0 Then
        Return True
    EndIf

    ; Les voisins sont servis L'UN APRES L'AUTRE, $SEQUENCED_STEP_MS d'ecart
    ; (regle generale des effets multi-eleves, #962). Le premier voisin est
    ; enfile comme les autres, a cadence 0 : il gagne son ennui juste apres que la
    ; cible a perdu le sien, et non dans la meme frame.
    Skills_BeginSequencedBatch()
    For $i = 0 To $iNeighborCount - 1
        Skills_EnqueueSequencedBoredomGain($aNeighbors[$i], $iShare, Skills_GetSequencedBatchCadence($i))
    Next

    Return True
EndFunc

Func Skills_HandleSelectFavorite($iTargetStudent)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        $g_sSkillsLastError = "Eleve invalide."
        Return False
    EndIf

    ; Designer un chouchou est le seul moyen de debloquer son caractere (#761) :
    ; son action bonus cesse alors d'etre masquee dans toute l'UI. C'est aussi le
    ; moment du tirage au sort du skill dans le pool du caractere (US #822) ; le
    ; tirage vaut pour tout le grade, donc un caractere deja tire garde le sien.
    ; A faire avant l'overlay de deblocage, qui affiche ce skill.
    Local $iCharacterId = Int($g_aStudents[$iTargetStudent][$STUDENT_CHARACTER_ID])
    CharacterPet_EnsureDrawnSkillId($iCharacterId)
    ; L'etat tombe ici, a la resolution, comme dans l'original (L_AddState). Mis
    ; en scene par sa partition (SkillScore_BuildChoosePet, issue #1134), l'ecran
    ; de deblocage (#764) attend la fin du rire (showPetAction de l'original) :
    ; ouvert plus tot, son assombrissement masquerait la sequence.
    Skills_ApplyFavoriteState($iTargetStudent)
    If SkillScore_IsPlaying() Then
        SkillScore_DeferPetUnlock($iCharacterId)
    Else
        PetUnlockOverlay_Show($iCharacterId)
    EndIf
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
    Return True
EndFunc

; Pose reelle de l'etat Chouchou : un seul a la fois, donc l'ancien tombe
; d'abord. Appelee a la resolution de « Choisir un chouchou »
; (Skills_HandleSelectFavorite).
Func Skills_ApplyFavoriteState($iTargetStudent)
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    For $i = 0 To UBound($g_aStudents) - 1
        State_RemoveActiveState($i, $STUDENT_ETAT_ID_FAVORITE)
    Next

    State_AddActiveState($iTargetStudent, $STUDENT_ETAT_ID_FAVORITE, $iTargetStudent)
    ; Choisir un chouchou est une action gratuite (cout 0) : on ne reroll pas la
    ; main de sorts du tour. L'invalidation du cache de visibilite suffit a faire
    ; apparaitre l'action speciale du chouchou (groupe d'actions HUD). (#461)
    Skills_InvalidateVisibilityCache()

    ; Mise en scene de cette apparition (US #906) : le slot d'action se vide et
    ; sa roue tourne comme au tirage de la main, pour s'arreter sur l'icone de
    ; l'action du chouchou. No-op si l'eleve n'a pas d'action speciale (index -1,
    ; l'icone du slot ne change alors pas). L'index est lu APRES l'invalidation :
    ; il porte deja la nouvelle action.
    SkillRoulette_StartActionSlot(Skills_GetFavoriteActionSlotIndex())
EndFunc

Func Skills_IsTargetCompatibleWithActiveEvent($iSkillId, $iStudent)
    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        Return False
    EndIf

    Local $sLogicKey = StringLower(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_LOGIC_KEY]))
    Switch $sLogicKey
        Case "event_hand_raise", "event_answer"
            Local $iActiveEventStudent = Skills_GetActiveEventStudent()
            If $iActiveEventStudent >= 0 And $iStudent <> $iActiveEventStudent Then
                Return False
            EndIf
    EndSwitch

    Return True
EndFunc

Func Skills_IsTargetCompatibleWithSkillLogic($iSkillId, $iStudent)
    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        Return False
    EndIf

    Switch Int($iSkillId)
        ; « Antisèche » : refusee sur un eleve qui l'a deja (Solver, methode
        ; 4783 ; issue #1212).
        Case $SKILLS_CHEAT_SHEET_SKILL_ID
            If State_StudentHasEtat($iStudent, $SKILLS_STATE_GRADE_UP) Then Return False

        ; « Au coin ! » : refuse quand deux eleves y sont deja -- l'original
        ; compte les punitions en cours (issue #1212).
        Case $SKILLS_CORNER_SKILL_ID
            If Skills_CountStudentsInCorner() >= $SKILLS_CORNER_MAX_STUDENTS Then Return False
    EndSwitch

    ; « Contre attaque » n'a PLUS de restriction de cible ici (#870) : tout eleve
    ; est ciblable, la mise en scene se joue et le skill se consomme. C'est son
    ; effet, et lui seul, qui ne porte que sur l'eleve ayant frappe James juste
    ; avant (Skills_HandleCounterAttackAction).
    Return True
EndFunc

; Eleves qui purgent une punition « Au coin ».
Func Skills_CountStudentsInCorner()
    Local $iCount = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If State_StudentHasEtat($i, $STUDENT_ETAT_ID_CORNER) Then $iCount += 1
    Next
    Return $iCount
EndFunc

Func Skills_RegisterTeacherDamage($iStudent, $iDamage)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    $iDamage = Int($iDamage)
    If $iDamage <= 0 Then
        Return
    EndIf
    ; Le premier coup depuis l'action de James est garde : les suivants ne le
    ; remplacent pas (Solver, methode 4743 ; issue #1212).
    If $g_iSkillsLastTeacherDamageStudent >= 0 Then
        Return
    EndIf

    $g_iSkillsLastTeacherDamageStudent = $iStudent
    $g_iSkillsLastTeacherDamageAmount = $iDamage
    Skills_InvalidateVisibilityCache()
EndFunc

Func Skills_ClearTeacherDamageMemory()
    $g_iSkillsLastTeacherDamageStudent = -1
    $g_iSkillsLastTeacherDamageAmount = 0
    Skills_InvalidateVisibilityCache()
EndFunc

Func Skills_ContainsSkillId(ByRef $aSkillIds, $iSkillId)
    For $i = 0 To UBound($aSkillIds) - 1
        If Int($aSkillIds[$i]) = Int($iSkillId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc


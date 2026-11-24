#include-once

Global Const $MISSION_END_TITLE_COLOR = $COLOR_BRAND_ORANGE
Global Const $MISSION_END_TEXT_COLOR = $COLOR_BRAND_TEAL
; Bouton « gras » de fin de cours / mission (issue #599) : largeur ajustee au
; libelle ; hauteur = texte size 12 gras (~18px) + marge interieure 10px x2.
Global Const $MISSION_END_BUTTON_H = 38
; Bas du recap (issue #1388) : ecart entre les blocs empiles au-dessus du bouton
; (encart du cadeau de Noel, « Niveau de vie augmente ») et ce qui les surmonte.
Global Const $MISSION_END_RECAP_STACK_GAP = 16
; Encart « cadeau de Noel » du recap (issue #1388, d'apres une capture de
; l'original) : marges interieures, titre, icone a gauche du texte.
Global Const $MISSION_END_XMAS_CARD_MARGIN = 16
Global Const $MISSION_END_XMAS_CARD_TITLE_SIZE = 13
Global Const $MISSION_END_XMAS_CARD_TITLE_GAP = 8
Global Const $MISSION_END_XMAS_CARD_BODY_SIZE = 11
Global Const $MISSION_END_XMAS_CARD_ICON_SIZE = 32
Global Const $MISSION_END_XMAS_CARD_ICON_GAP = 10
; Ecart du haut de la page aux colonnes du milieu et de droite, ecart entre les
; blocs de la colonne du milieu, et hauteurs fixes de ses blocs.
Global Const $MISSION_END_SIDE_TOP = 32
Global Const $MISSION_END_BLOCK_GAP = 16
Global Const $MISSION_END_EXPERIENCE_H = 98
Global Const $MISSION_END_BUDGET_H = 42
; Hauteurs minimales des textes replies de la colonne du milieu.
Global Const $MISSION_END_PERFECT_TEXT_H = 32
Global Const $MISSION_END_GAMEOVER_TEXT_H = 48
; Place gardee sous la colonne du milieu quand la feuille s'allonge.
Global Const $MISSION_END_MIDDLE_BOTTOM_PAD = 8
; Bas de la feuille du bilan mesure (MissionEnd_GetBilanSheetBottom), et ce qu'elle
; gagne en hauteur sur la page affichee.
Global $g_iMissionEndSheetBottom = 0
Global $g_sMissionEndSheetBottomKey = ""
Global $g_iMissionEndBilanExtraH = 0
; Les valeurs numeriques (xp / budget gagnes) sont remontees de ce nombre de px
; pour mieux s'aligner avec leurs libelles et icones (issue #589).
Global Const $MISSION_END_VALUE_RAISE = 3

; Badge « +N pt » du bloc « Objets confisques » (US #781) : place sous l'image
; de l'objet, dont la taille varie d'un objet a l'autre.
Global Const $MISSION_END_CONFISCATED_GAP = 4
Global Const $MISSION_END_CONFISCATED_BADGE_W = 40
Global Const $MISSION_END_CONFISCATED_BADGE_H = 20
Global Const $MISSION_END_CONFISCATED_BADGE_RADIUS = 3
; Ligne « Vous avez assemble » sous un objet gagne (issue #1401) : ecart au-dessus
; et hauteur minimale (celle du texte, l'image l'agrandit).
Global Const $MISSION_END_CRAFTED_GAP = 6
Global Const $MISSION_END_CRAFTED_TEXT_H = 16
; Ecart entre le nom de l'objet assemble et son image.
Global Const $MISSION_END_CRAFTED_IMAGE_GAP = 6
; Ecart entre les trois blocs de la popup de l'objet (nom / description /
; prochain assistant) ; les lignes d'un meme bloc restent collees.
Global Const $MISSION_END_CONFISCATED_TIP_BLOCK_GAP = 10

; Phases de la sequence de fin de mission :
;  - BILAN : ecran « Bilan du cours » (recompenses detaillees, bouton « Valider votre mission ! »)
;  - RECAP : ecran « Mission accomplie ! » affiche apres validation, avant le retour au hub maison
Global Const $MISSION_END_PHASE_BILAN = 0
Global Const $MISSION_END_PHASE_RECAP = 1

Global Const $MISSION_END_RECAP_TITLE_KEY = "MissionEnd_RecapTitle" ; cle L10n (resolue au rendu)

Global $g_bMissionEndSequence = False
Global $g_iMissionEndPhase = $MISSION_END_PHASE_BILAN
Global $g_iMissionEndCause = $MISSION_END_CAUSE_NONE
Global $g_iMissionEndDefeatedCount = 0
Global $g_iMissionEndRemainingTurns = 0
Global $g_iMissionEndPerfectXpBonus = 0
Global $g_iMissionEndPerfectCoinBonus = 0
Global $g_iMissionEndBudgetGain = 0
; Objet confisque pendant le cours (US #781) : renseigne au ramassage, lu par le
; bloc « Objets confisques » du bilan. En memoire seulement, comme l'etat de
; l'objet lance en classe : un rechargement en plein bilan retombe sur « aucun ».
Global $g_iMissionEndConfiscatedItemId = -1
Global $g_iMissionEndConfiscatedPoints = 0
; Objet assemble que cette confiscation a complete (issue #1401), -1 : aucun.
Global $g_iMissionEndCraftedItemId = -1

; Zone de survol de l'image de l'objet confisque et cache de sa popup (US #781).
; La popup est rendue une fois dans son propre bitmap puis blittee chaque frame
; (PopupAnim_BlitBitmap) : le parsing du markup, l'enroulement et les mesures de
; la description ne sont pas refaits tant que le texte et l'ancre ne bougent pas.
Global $g_iMissionEndConfiscatedRectX = 0
; Bloc d'experience du bilan, en coordonnees de base, pour animer sa jauge pleine
; par-dessus le calque (MissionEnd_DrawXpBarFx, issue #1365). Absent du recap.
Global $g_bMissionEndXpBlockShown = False
Global $g_iMissionEndXpTopX = 0
Global $g_iMissionEndXpTopY = 0
Global $g_iMissionEndConfiscatedRectY = 0
Global $g_iMissionEndConfiscatedRectW = 0
Global $g_iMissionEndConfiscatedRectH = 0
Global $g_iMissionEndHoveredConfiscated = 0
Global $g_hMissionEndConfiscatedTipBmp = 0
Global $g_sMissionEndConfiscatedTipKey = ""
Global $g_iMissionEndConfiscatedTipX = 0
Global $g_iMissionEndConfiscatedTipY = 0
; Objets gagnes par les objectifs bonus au recap (issue #1187) : zone de survol
; [emplacement][x, y, l, h] de leur image, et emplacement survole (-1 = aucun).
; Meme popup que l'objet ramasse en cours, meme cache de bitmap.
Global $g_aMissionEndBonusItemRects[2][4]
Global $g_iMissionEndHoveredBonusItem = -1
; Image des objets assembles (issue #1405) : zone de survol [emplacement][x, y,
; l, h, id d'objet], et emplacement survole (-1 = aucun). Emplacement 0 : sous
; l'objet confisque du bilan ; 1 + i : sous l'objectif bonus i du recap. Meme
; popup que dans l'onglet collection, meme cache de bitmap que l'objet confisque.
Global Const $MISSION_END_CRAFTED_SLOT_CONFISCATED = 0
Global Const $MISSION_END_CRAFTED_SLOT_COUNT = 1 + UBound($g_aMissionEndBonusItemRects)
Global $g_aMissionEndCraftedRects[$MISSION_END_CRAFTED_SLOT_COUNT][5]
Global $g_iMissionEndHoveredCrafted = -1

Global $g_iMissionEndContinueX = 0
Global $g_iMissionEndContinueY = 0
Global $g_iMissionEndContinueW = 0
Global $g_iMissionEndContinueH = 0

; Zone de survol de la jauge « Prochain assistant » (popup au survol, issue #369).
Global $g_iMissionEndAssistantRectX = 0
Global $g_iMissionEndAssistantRectY = 0
Global $g_iMissionEndAssistantRectW = 0
Global $g_iMissionEndAssistantRectH = 0
Global $g_iOutUiHoveredAssistant = 0

; Zone de survol du reste du bloc « Prochain assistant » (hors icone WHAT) : popup
; explicative sur le role des assistants (issue #425).
Global $g_iMissionEndAssistantBlockX = 0
Global $g_iMissionEndAssistantBlockY = 0
Global $g_iMissionEndAssistantBlockW = 0
Global $g_iMissionEndAssistantBlockH = 0
Global $g_iMissionEndHoveredAssistantBlock = 0

; Survol du bouton « Continuer » du recap (popup au survol, issue #423).
Global $g_iMissionEndHoveredContinue = 0

; Survol du bouton « Valider votre mission ! » du bilan (popup au survol, issue #425).
Global $g_iMissionEndHoveredValidate = 0

; Survol de la ligne XP + cours de l'encadre « Objectif en cours » du bilan
; (popup de recompense, issue #1079).
Global $g_iMissionEndHoveredObjectiveReward = 0

; Survol du texte de l'objectif de cet encadre quand il a une popup d'explication
; (mention ou aucun redoublant, issue #1081).
Global $g_iMissionEndHoveredObjectiveText = 0

Func MissionEnd_IsActive()
    Return $g_bMissionEndSequence
EndFunc

; Objet ramasse en cours : le bilan l'affiche avec les points qu'il a rapportes,
; et dessous l'objet assemble qu'il a complete ($iCraftedId, -1 : aucun).
Func MissionEnd_SetConfiscatedItem($iItemId, $iPoints, $iCraftedId = -1)
    $g_iMissionEndConfiscatedItemId = Int($iItemId)
    $g_iMissionEndConfiscatedPoints = Int($iPoints)
    $g_iMissionEndCraftedItemId = Int($iCraftedId)
EndFunc

Func MissionEnd_ResetConfiscatedItem()
    $g_iMissionEndConfiscatedItemId = -1
    $g_iMissionEndConfiscatedPoints = 0
    $g_iMissionEndCraftedItemId = -1
    $g_iMissionEndConfiscatedRectW = 0
    $g_iMissionEndConfiscatedRectH = 0
    $g_iMissionEndHoveredConfiscated = 0
    MissionEnd_ClearCraftedRects()
    $g_iMissionEndHoveredCrafted = -1
EndFunc

Func MissionEnd_Reset()
    $g_bMissionEndSequence = False
    $g_iMissionEndPhase = $MISSION_END_PHASE_BILAN
    $g_iMissionEndCause = $MISSION_END_CAUSE_NONE
    $g_iMissionEndDefeatedCount = 0
    $g_iMissionEndRemainingTurns = 0
    $g_iMissionEndPerfectXpBonus = 0
    $g_iMissionEndPerfectCoinBonus = 0
    $g_iMissionEndBudgetGain = 0
    MissionEnd_ResetConfiscatedItem()
EndFunc

; Nom d'une cause de fin de cours pour le journal (#1092).
Func MissionEnd_GetCauseLogName($iCause)
    Switch $iCause
        Case $MISSION_END_CAUSE_GAMEOVER
            Return "game over"
        Case $MISSION_END_CAUSE_VICTORY_TIMEOUT
            Return "fin du temps"
        Case $MISSION_END_CAUSE_VICTORY_PERFECT
            Return "classe entierement battue"
    EndSwitch
    Return "cause " & $iCause
EndFunc

Func MissionEnd_Trigger($iCause)
    If $iCause = $MISSION_END_CAUSE_NONE Then
        Return
    EndIf
    Log_Info("Fin de cours : " & MissionEnd_GetCauseLogName($iCause) & ", " & Mission_GetDefeatedStudentCount() & " eleve(s) battu(s)")

    $g_bMissionEndSequence = True
    $g_iMissionEndPhase = $MISSION_END_PHASE_BILAN
    $g_tScene[$SCENE_PROF_MISSION_END_PHASE] = $MISSION_END_PHASE_BILAN
    $g_iMissionEndCause = $iCause
    $g_iMissionEndDefeatedCount = Mission_GetDefeatedStudentCount()
    $g_iMissionEndRemainingTurns = Mission_GetRemainingRounds()

    If $iCause = $MISSION_END_CAUSE_GAMEOVER Then
        Mission_RecordDefeatedCourseCell(RenderOutGameUi_GetActiveTimelineCell())
    ElseIf $iCause = $MISSION_END_CAUSE_VICTORY_PERFECT Then
        ; Cours parfait, rappele par la popup de sa case (issue #1431).
        Mission_RecordPerfectCourseCell(RenderOutGameUi_GetActiveTimelineCell())
    EndIf
    ; Record d'eleves battus en un cours (issue #1264).
    Ranking_OnCourseEnded()
    CareerStats_Add($CAREER_STAT_COURSES_PLAYED)

    ; Palier atteint PENDANT le cours (issue #379) : on intercale le choix de
    ; skill AVANT le bilan. La capture se fait avant MissionEnd_ApplyRewards pour
    ; distinguer ce cas du palier atteint via l'XP du bilan lui-meme (qui, lui,
    ; s'affiche en validant le bilan, cf. MissionEnd_Continue).
    Local $bSkillChoiceFromCourse = SkillChoice_HasPending()

    MissionEnd_ApplyRewards($iCause)

    $g_tScene[$SCENE_PROF_MISSION_END_CAUSE] = $iCause
    Save_PersistMissionEndCause()

    Render_InvalidateAllCaches()

    ; Le bilan reste actif dessous : l'ecran de choix (rendu en priorite sur le
    ; bilan, cf. Render_Frame) s'affiche par-dessus puis, une fois valide, laisse
    ; place au bilan (continuation NONE, pas d'enchainement de transition).
    If $bSkillChoiceFromCourse Then
        SkillChoice_Open($SKILL_CHOICE_CONT_NONE)
    EndIf
EndFunc

; Objectif valide en dehors du bilan de cours (ex. apres « Corriger les copies »
; dans le hub) : on bascule directement sur l'ecran recapitulatif « Mission
; accomplie ! », sans repasser par le bilan. Le bouton « Continuer » du recap
; cloture ensuite la mission via MissionEnd_Continue -> Mission_ValidateAndGoHome,
; ce qui ramene au HOME post-mission (meme depuis la salle des profs).
; Aucune recompense de cours n'est (re)appliquee : le bilan du cours a deja eu lieu.
Func MissionEnd_TriggerObjectiveValidatedFromHub()
    If Not Mission_HasActive() Or Not Mission_IsObjectiveReached() Then
        Return False
    EndIf
    Log_Info("Objectif de mission atteint hors classe : " & Mission_GetClassDisplayName())

    $g_bMissionEndSequence = True
    $g_iMissionEndPhase = $MISSION_END_PHASE_RECAP
    $g_tScene[$SCENE_PROF_MISSION_END_PHASE] = $MISSION_END_PHASE_RECAP
    $g_iMissionEndCause = $MISSION_END_CAUSE_VICTORY_TIMEOUT
    $g_iMissionEndDefeatedCount = Mission_GetDefeatedStudentCount()
    $g_iMissionEndRemainingTurns = Mission_GetRemainingRounds()
    $g_iMissionEndBudgetGain = Budget_GetEarnedAmount($g_iMissionEndDefeatedCount * 3)
    $g_iMissionEndPerfectXpBonus = 0
    $g_iMissionEndPerfectCoinBonus = 0

    ; Objectif valide depuis le hub : on credite l'XP de mission a James, comme
    ; le fait MissionEnd_ApplyRewards pour la validation en fin de cours (ici en
    ; pause, le dernier cours est deja compte dans MISSION_COURSES_ELAPSED ; cf.
    ; Mission_GetCurrentXpReward). Une seule fois : ce trigger n'est appele qu'a
    ; la validation, pas au rechargement (MissionEnd_RestoreFromState).
    Teacher_AddExperience(Mission_GetCurrentXpReward(), False)
    ; XP vraiment recue, marquee au classement (issue #1365).
    Ranking_SetJamesCreditedXp($g_iTeacherLastXpGain)
    BonusStudent_ResolveRewards()

    $g_tScene[$SCENE_PROF_MISSION_END_CAUSE] = $MISSION_END_CAUSE_VICTORY_TIMEOUT
    Save_PersistMissionEndCause()

    Render_InvalidateAllCaches()
    Return True
EndFunc

Func MissionEnd_RestoreFromState()
    Local $iCause = Mission_DeriveEndOfCourseCauseFromState()
    If $iCause = $MISSION_END_CAUSE_NONE Then
        Return
    EndIf

    $g_bMissionEndSequence = True
    ; La phase RECAP n'est valide que si l'objectif est rempli ; sinon on revient
    ; au bilan (l'objectif a pu evoluer entre la sauvegarde et le rechargement).
    $g_iMissionEndPhase = Int($g_tScene[$SCENE_PROF_MISSION_END_PHASE])
    If $g_iMissionEndPhase <> $MISSION_END_PHASE_RECAP Or Not Mission_IsObjectiveReached() Then
        $g_iMissionEndPhase = $MISSION_END_PHASE_BILAN
        $g_tScene[$SCENE_PROF_MISSION_END_PHASE] = $MISSION_END_PHASE_BILAN
    EndIf
    $g_iMissionEndCause = $iCause
    $g_iMissionEndDefeatedCount = Mission_GetDefeatedStudentCount()
    $g_iMissionEndRemainingTurns = Mission_GetRemainingRounds()
    $g_iMissionEndBudgetGain = Budget_GetEarnedAmount($g_iMissionEndDefeatedCount * 3)
    If $iCause = $MISSION_END_CAUSE_VICTORY_PERFECT Then
        $g_iMissionEndPerfectXpBonus = $g_iMissionEndRemainingTurns
        $g_iMissionEndPerfectCoinBonus = Budget_GetEarnedAmount($g_iMissionEndRemainingTurns * 5)
    Else
        $g_iMissionEndPerfectXpBonus = 0
        $g_iMissionEndPerfectCoinBonus = 0
    EndIf
EndFunc

; Filet au chargement (issue #1464) : partie hors classe dont l'objectif est
; atteint sans que le recap ait ete ouvert. Apres MissionEnd_RestoreFromState, qui
; a la priorite : un recap deja persiste ne doit pas recrediter l'XP.
Func MissionEnd_EnsureObjectiveValidatedOnLoad()
    If MissionEnd_IsActive() Or Not Scene_IsRestRoom() Then Return False
    Return MissionEnd_TriggerObjectiveValidatedFromHub()
EndFunc

; Fermeture du jeu alors qu'une cause de fin de cours est POSEE MAIS PAS ENCORE
; CONSOMMEE (US #881). $g_iMissionPendingEndCause est purement runtime : seul
; MissionEnd_Trigger persiste la cause, et il n'est appele par la boucle de jeu
; qu'a l'accalmie des animations. Fermer entre les deux (typiquement pendant
; l'etalement des pertes de vie d'un etat, US #880 : le dernier eleve tombe, la
; cause est posee, les icones de perte tournent encore) sauvegardait donc une
; classe entierement battue avec mission_end_cause = NONE -- au rechargement, le
; joueur reprenait la main en classe sans plus personne a cibler, au lieu du
; bilan.
; Appelee par Game_Shutdown APRES Skills_FlushTurnEndForShutdown (qui vide les
; files de degats et peut justement poser la cause) et AVANT Save_SaveGame.
; La cinematique de sortie de classe (School_TryStartCourseEndCutscene) est
; volontairement sautee : on ferme le jeu, comme TeacherCutscene_SkipToEnd saute
; deja les cinematiques en cours.
Func MissionEnd_FlushPendingForShutdown()
    If $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE Then
        Return
    EndIf

    Local $iCause = $g_iMissionPendingEndCause
    $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE

    ; Bilan deja ouvert, ou classe deja quittee : la cause n'a plus d'objet
    ; (meme purge que Scene_UpdatePendingTurnAdvance).
    If MissionEnd_IsActive() Or Not Scene_IsSchool() Or Not Mission_HasActive() Then
        Return
    EndIf

    MissionEnd_Trigger($iCause)
EndFunc

; Filet du meme garde-fou, cote chargement (US #881) : la sauvegarde decrit une
; classe dont le cours est objectivement fini (tous les eleves battus, PV de
; James a zero ou sablier epuise) alors qu'aucune cause n'est persistee. Couvre
; ce que MissionEnd_FlushPendingForShutdown ne peut pas couvrir -- fermeture
; brutale ou Game_Shutdown ne tourne pas (crash, kill du processus), et
; sauvegardes deja corrompues par ce bug.
; Appelee juste apres MissionEnd_RestoreFromState : celle-ci a la priorite, un
; bilan deja persiste doit etre restaure tel quel (phase, cause) sans repasser
; par MissionEnd_Trigger, qui recrediterait les recompenses.
Func MissionEnd_EnsureCourseEndedOnLoad()
    If MissionEnd_IsActive() Or Not Scene_IsSchool() Or Not Mission_HasActive() Then
        Return
    EndIf
    If Mission_DeriveEndOfCourseCauseFromState() <> $MISSION_END_CAUSE_NONE Then
        Return
    EndIf

    ; Willadd = 0 : aucun tour n'est consomme au chargement, seul l'etat
    ; sauvegarde compte.
    Local $iCause = Mission_ResolveEndOfCourse(0)
    If $iCause = $MISSION_END_CAUSE_NONE Then
        Return
    EndIf

    MissionEnd_Trigger($iCause)
EndFunc

Func MissionEnd_ApplyRewards($iCause)
    Local $iDefeated = Mission_GetDefeatedStudentCount()
    Local $iRemaining = Mission_GetRemainingRounds()

    ; Montants affiches = montants credites (bonus de Noel compris, #1390).
    $g_iMissionEndBudgetGain = Budget_Earn($iDefeated * 3)

    If $iCause = $MISSION_END_CAUSE_VICTORY_PERFECT Then
        $g_iMissionEndPerfectXpBonus = $iRemaining
        $g_iMissionEndPerfectCoinBonus = Budget_Earn($iRemaining * 5)
        Teacher_AddExperience($iRemaining, False)
    Else
        $g_iMissionEndPerfectXpBonus = 0
        $g_iMissionEndPerfectCoinBonus = 0
    EndIf

    ; NB : l'XP de recompense de mission (Mission_GetCurrentXpReward) n'est PAS
    ; creditee ici. Affichee sur l'ecran recapitulatif « Mission accomplie ! »
    ; (phase RECAP, bloc « Vos recompenses »), elle est creditee au passage du
    ; bilan vers ce recap (cf. MissionEnd_Continue, transition BILAN->RECAP).
    ; Seuls l'XP gagnee en cours et le bonus « cours parfait » (ci-dessus),
    ; affiches sur le bilan, sont credites a ce stade.
EndFunc

Func MissionEnd_Continue()
    If Not $g_bMissionEndSequence Then
        Return
    EndIf

    ; Level-up pendant le cours : le choix de skill s'intercale avant la
    ; sortie du bilan ; MissionEnd_Continue est rappelé une fois le choix fait.
    If SkillChoice_HasPending() Then
        If SkillChoice_Open($SKILL_CHOICE_CONT_MISSION_END) Then
            Return
        EndIf
    EndIf

    ; Objectif atteint : la mission est validee et cloturee ; on rentre a la
    ; maison en mode « hub post-mission » (cf. Mission_ValidateAndGoHome).
    Local $bValidated = Mission_IsObjectiveReached()

    ; Capture de la cause avant MissionEnd_Reset (qui la remet a NONE) : sert a
    ; router vers la pause "arret maladie" forcee en cas de game over.
    Local $iCause = Int($g_iMissionEndCause)

    ; Objectif rempli depuis le bilan : on intercale l'ecran recapitulatif
    ; « Mission accomplie ! ». Son bouton « Continuer » rappelle MissionEnd_Continue
    ; avec la phase RECAP active, ce qui poursuit la cloture ci-dessous.
    If $bValidated And $g_iMissionEndPhase = $MISSION_END_PHASE_BILAN Then
        ; On credite ici l'XP de recompense de mission a James (100% dans les
        ; temps, la moitie au-dela ; cf. Mission_GetCurrentXpReward), au moment ou le
        ; recap « Mission accomplie ! » qui l'affiche s'ouvre, et non au bilan.
        ; Une seule fois : MissionEnd_RestoreFromState ne repasse pas par ici au
        ; rechargement. Une eventuelle montee de niveau est drainee par le bloc
        ; SkillChoice_HasPending ci-dessus au clic « Continuer » du recap.
        Teacher_AddExperience(Mission_GetCurrentXpReward(), False)
        ; XP vraiment recue, marquee au classement (issue #1365).
        Ranking_SetJamesCreditedXp($g_iTeacherLastXpGain)
        ; Objectifs bonus juges et recompenses versees (issue #1187).
        BonusStudent_ResolveRewards()

        $g_iMissionEndPhase = $MISSION_END_PHASE_RECAP
        $g_tScene[$SCENE_PROF_MISSION_END_PHASE] = $MISSION_END_PHASE_RECAP
        Save_PersistMissionEndCause()
        Render_InvalidateAllCaches()
        Return
    EndIf

    $g_tScene[$SCENE_PROF_MISSION_END_CAUSE] = $MISSION_END_CAUSE_NONE
    $g_tScene[$SCENE_PROF_MISSION_END_PHASE] = $MISSION_END_PHASE_BILAN
    Save_PersistMissionEndCause()

    MissionEnd_Reset()
    ; Libere le bitmap plein ecran de la couche en cache, inutile hors bilan.
    RenderOutGameUi_DisposeCacheLayer($OUT_UI_CACHE_MISSION_END)

    ; James survit a son craquage : on le ramene a 1 PV (il etait a 0 depuis la
    ; crise de nerfs), qu'il parte en arret maladie (jauge plus vide pendant la
    ; convalescence) ou que la mission soit validee sur ce cours (issue #1175 :
    ; il rentrait au hub a 0 PV). Avant la validation, qui sauvegarde.
    If $iCause = $MISSION_END_CAUSE_GAMEOVER And Int($g_tScene[$SCENE_PROF_HP]) < 1 Then
        $g_tScene[$SCENE_PROF_HP] = 1
    EndIf

    If $bValidated Then
        Mission_ValidateAndGoHome()
        Return
    EndIf

    ; Game over : James est mis en arret maladie. La scene est forcee a home
    ; (quel que soit le moment de la journee) au lieu de la pause habituelle
    ; salle des profs / home. La cellule de pause (impaire) qui suit le cours
    ; perdu devient une cellule "arret maladie" sur la timeline.
    If $iCause = $MISSION_END_CAUSE_GAMEOVER Then
        Scene_SetActiveScene($SCENE_TYPE_HOME)
        ; James alite : on le positionne a l'emplacement "malade" (le clip
        ; malade de la feuille est rendu a partir de cette position monde).
        $g_tScene[$SCENE_PROF_X] = 185
        $g_tScene[$SCENE_PROF_Y] = 100
        Return
    EndIf

    Scene_SetActiveScene(Mission_GetNextSceneAfterCourse())
    ; James entre par la porte (US #1165).
    Room_BeginEntrance()
EndFunc

; Mission validee (objectif atteint) : on cloture la mission (statut completed,
; persiste en base) puis on bascule a la maison. Mission_HasActive() devient
; faux, ce qui masque le HUD mission (timeline / objectifs / eleves) et ne
; laisse que les actions canape + ordinateur. Le statut est passe a completed
; AVANT le changement de scene pour eviter l'increment de courses_elapsed du
; cas HOME de Scene_SetActiveScene (qui ne s'applique qu'a une mission active).
Func Mission_ValidateAndGoHome()
    Log_Info("Mission terminee : " & Mission_GetClassDisplayName() & ", " & Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE]))
    ; Filet : un recap restaure apres rechargement n'a pas juge les objectifs bonus.
    BonusStudent_ResolveRewards()
    ; Statuts et recompenses des objectifs bonus avant que la mission ne soit close.
    Save_SaveMissionState()
    ; Cadeau de Noel (issue #1271) : une mission terminee pendant Noel en rapporte
    ; un, annonce au recap ; la sauvegarde complete ci-dessous l'enregistre.
    Local $iGifts = XmasGift_GrantForMission()
    ; Classement (issue #1264) : professeur du mois, records et tableau d'honneur,
    ; tant que la mission et ses eleves sont encore en memoire. Le budget d'un
    ; titre de professeur du mois part avec la sauvegarde complete ci-dessous.
    Ranking_OnMissionValidated()
    ; Forum de l'ecole (issue #1265) : un fil tire parmi les evenements de la
    ; mission, dont ceux du classement ci-dessus.
    Forum_OnMissionValidated()
    $g_tMission[$MISSION_STATUS] = $MISSION_STATUS_COMPLETED
    Save_PersistMissionStatusUpdate()
    ; Une mission de plus est terminee : le compteur (deblocages deco) doit se
    ; recalculer pour refleter les nouveaux elements debloques dans le Home.
    Save_InvalidateCompletedMissionCount()
    ; Une astuce du forum peut se debloquer a ce nombre de missions (issue #1265).
    Forum_RefreshUnread()

    Scene_SetActiveScene($SCENE_TYPE_HOME)
    Room_BeginEntrance()
    ; Le bouton « Ouvrir un cadeau » est surligne a l'arrivee a la maison.
    If $iGifts > 0 Then XmasGift_HighlightButton()
    ; Persiste la scene HOME + le statut pour revenir au hub apres rechargement.
    Save_SaveGame()
EndFunc

Func MissionEnd_HandleClick($iMouseX, $iMouseY)
    If Not $g_bMissionEndSequence Then
        Return False
    EndIf

    If $g_iMissionEndContinueW <= 0 Or $g_iMissionEndContinueH <= 0 Then
        Return True
    EndIf

    ; Bornes mi-ouvertes ici (le survol, lui, teste des bornes inclusives).
    If HitTest_PointInRectWH($iMouseX, $iMouseY, $g_iMissionEndContinueX, $g_iMissionEndContinueY, $g_iMissionEndContinueW, $g_iMissionEndContinueH) Then
        MissionEnd_Continue()
    EndIf
    Return True
EndFunc

; Survol des elements interactifs de l'ecran de fin de mission. En phase BILAN :
; barre d'XP / grade / jauge assistant (le bloc Experience n'existe pas en RECAP).
; En phase RECAP : bouton « Continuer » (popup d'aide, issue #423). Met a jour
; l'etat de survol partage avec l'UI de jeu (issue #349).
Func MissionEnd_UpdateXpHover($iMouseX, $iMouseY)
    ; Objet assemble : repose par la phase qui l'affiche (issue #1405).
    $g_iMissionEndHoveredCrafted = -1
    If $g_bMissionEndSequence And $g_iMissionEndPhase = $MISSION_END_PHASE_BILAN Then
        $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredAssistant = MissionEnd_IsAssistantRectHovered($iMouseX, $iMouseY)
        ; Reste du bloc « Prochain assistant » (hors icone WHAT) : popup explicative.
        ; L'icone garde sa propre popup (points restants, issue #369), donc on
        ; n'active la popup du bloc que hors de l'icone (issue #425).
        $g_iMissionEndHoveredAssistantBlock = (Not $g_iOutUiHoveredAssistant And MissionEnd_IsAssistantBlockRectHovered($iMouseX, $iMouseY))
        ; Bouton « Valider votre mission ! » : popup d'aide uniquement quand l'objectif
        ; est atteint (sinon le label est « Continuer », issue #425).
        $g_iMissionEndHoveredValidate = (Mission_IsObjectiveReached() And MissionEnd_IsContinueRectHovered($iMouseX, $iMouseY))
        ; Image de l'objet confisque : popup nom / description / progression vers
        ; le prochain assistant (US #781).
        $g_iMissionEndHoveredConfiscated = MissionEnd_IsConfiscatedRectHovered($iMouseX, $iMouseY)
        ; Image de l'objet assemble sous l'objet confisque (issue #1405).
        $g_iMissionEndHoveredCrafted = MissionEnd_GetHoveredCrafted($iMouseX, $iMouseY)
        $g_iMissionEndHoveredObjectiveReward = RenderOutGameUi_IsMissionBoxRewardHovered($OUT_UI_MISSION_BOX_SLOT_MISSION_END, $iMouseX, $iMouseY)
        $g_iMissionEndHoveredObjectiveText = RenderOutGameUi_IsMissionBoxObjectiveHovered($OUT_UI_MISSION_BOX_SLOT_MISSION_END, $iMouseX, $iMouseY)
    Else
        $g_iOutUiHoveredXp = 0
        $g_iOutUiHoveredGrade = 0
        $g_iOutUiHoveredAssistant = 0
        $g_iMissionEndHoveredAssistantBlock = 0
        $g_iMissionEndHoveredValidate = 0
        $g_iMissionEndHoveredConfiscated = 0
        $g_iMissionEndHoveredObjectiveReward = 0
        $g_iMissionEndHoveredObjectiveText = 0
    EndIf

    ; Phase RECAP : survol du bouton « Continuer » (popup d'aide, issue #423). Le
    ; rect est renseigne chaque frame par MissionEnd_DrawRecapContinueButton.
    If $g_bMissionEndSequence And $g_iMissionEndPhase = $MISSION_END_PHASE_RECAP Then
        $g_iMissionEndHoveredContinue = MissionEnd_IsContinueRectHovered($iMouseX, $iMouseY)
        ; Objets gagnes par les objectifs bonus (issue #1187).
        $g_iMissionEndHoveredBonusItem = MissionEnd_GetHoveredBonusItem($iMouseX, $iMouseY)
        ; Objets assembles sous les objectifs bonus (issue #1405).
        $g_iMissionEndHoveredCrafted = MissionEnd_GetHoveredCrafted($iMouseX, $iMouseY)
    Else
        $g_iMissionEndHoveredContinue = 0
        $g_iMissionEndHoveredBonusItem = -1
    EndIf
EndFunc

Func MissionEnd_IsContinueRectHovered($iMouseX, $iMouseY)
    If $g_iMissionEndContinueW <= 0 Or $g_iMissionEndContinueH <= 0 Then
        Return 0
    EndIf
    If HitTest_PointInRect($iMouseX, $iMouseY, $g_iMissionEndContinueX, $g_iMissionEndContinueY, $g_iMissionEndContinueX + $g_iMissionEndContinueW, $g_iMissionEndContinueY + $g_iMissionEndContinueH) Then
        Return 1
    EndIf
    Return 0
EndFunc

Func MissionEnd_IsAssistantRectHovered($iMouseX, $iMouseY)
    If $g_iMissionEndAssistantRectW <= 0 Or $g_iMissionEndAssistantRectH <= 0 Then
        Return 0
    EndIf
    If HitTest_PointInRect($iMouseX, $iMouseY, $g_iMissionEndAssistantRectX, $g_iMissionEndAssistantRectY, $g_iMissionEndAssistantRectX + $g_iMissionEndAssistantRectW, $g_iMissionEndAssistantRectY + $g_iMissionEndAssistantRectH) Then
        Return 1
    EndIf
    Return 0
EndFunc

Func MissionEnd_IsConfiscatedRectHovered($iMouseX, $iMouseY)
    If $g_iMissionEndConfiscatedRectW <= 0 Or $g_iMissionEndConfiscatedRectH <= 0 Then
        Return 0
    EndIf
    If HitTest_PointInRect($iMouseX, $iMouseY, $g_iMissionEndConfiscatedRectX, $g_iMissionEndConfiscatedRectY, $g_iMissionEndConfiscatedRectX + $g_iMissionEndConfiscatedRectW, $g_iMissionEndConfiscatedRectY + $g_iMissionEndConfiscatedRectH) Then
        Return 1
    EndIf
    Return 0
EndFunc

Func MissionEnd_IsAssistantBlockRectHovered($iMouseX, $iMouseY)
    If $g_iMissionEndAssistantBlockW <= 0 Or $g_iMissionEndAssistantBlockH <= 0 Then
        Return 0
    EndIf
    If HitTest_PointInRect($iMouseX, $iMouseY, $g_iMissionEndAssistantBlockX, $g_iMissionEndAssistantBlockY, $g_iMissionEndAssistantBlockX + $g_iMissionEndAssistantBlockW, $g_iMissionEndAssistantBlockY + $g_iMissionEndAssistantBlockH) Then
        Return 1
    EndIf
    Return 0
EndFunc

Func MissionEnd_DrawXpPopup($hGraphics)
    If Not $g_bMissionEndSequence Then
        Return
    EndIf
    If $g_iMissionEndPhase = $MISSION_END_PHASE_BILAN Then
        RenderOutGameUi_DrawXpPopup($hGraphics)
        RenderOutGameUi_DrawGradePopup($hGraphics)
        MissionEnd_DrawNextAssistantPopup($hGraphics)
        MissionEnd_DrawAssistantBlockPopup($hGraphics)
        MissionEnd_DrawConfiscatedPopup($hGraphics)
        MissionEnd_DrawCraftedPopup($hGraphics)
        MissionEnd_DrawBilanValidatePopup($hGraphics)
        If $g_iMissionEndHoveredObjectiveReward Then
            RenderOutGameUi_DrawMissionBoxRewardPopup($hGraphics, $OUT_UI_MISSION_BOX_SLOT_MISSION_END)
        EndIf
        If $g_iMissionEndHoveredObjectiveText Then
            RenderOutGameUi_DrawMissionBoxObjectivePopup($hGraphics, $OUT_UI_MISSION_BOX_SLOT_MISSION_END)
        EndIf
    ElseIf $g_iMissionEndPhase = $MISSION_END_PHASE_RECAP Then
        MissionEnd_DrawRecapContinuePopup($hGraphics)
        MissionEnd_DrawBonusItemPopup($hGraphics)
        MissionEnd_DrawCraftedPopup($hGraphics)
    EndIf
EndFunc

; Popup au survol du bouton « Valider votre mission ! » du bilan du cours (issue #425).
Func MissionEnd_DrawBilanValidatePopup($hGraphics)
    If Not $g_iMissionEndHoveredValidate Then
        Return
    EndIf

    Local $iAnchorX = $g_iMissionEndContinueX + Int($g_iMissionEndContinueW / 2)
    Local $iAnchorY = $g_iMissionEndContinueY
    ; Meme contenu au meme endroit : le calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sText = L10n_Get("MissionEnd_ValidatePopup")
    Local $sLayerKey = $sText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "missionend_validate", $sLayerKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "missionend_validate")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sText)
    PopupAnim_EndLayer($hGraphics, "missionend_validate", False, $sLayerKey)
EndFunc

; Popup au survol du bouton « Continuer » du recap « Mission accomplie ! » (issue #423).
Func MissionEnd_DrawRecapContinuePopup($hGraphics)
    If Not $g_iMissionEndHoveredContinue Then
        Return
    EndIf

    Local $iAnchorX = $g_iMissionEndContinueX + Int($g_iMissionEndContinueW / 2)
    Local $iAnchorY = $g_iMissionEndContinueY
    ; Meme contenu au meme endroit : le calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sText = L10n_Get("MissionEnd_RecapContinuePopup")
    Local $sLayerKey = $sText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "missionend_recap", $sLayerKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "missionend_recap")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sText)
    PopupAnim_EndLayer($hGraphics, "missionend_recap", False, $sLayerKey)
EndFunc

; Popup au survol de la jauge « Prochain assistant » : nombre de points restants
; avant le prochain palier, ou message lorsque tout est deja debloque (issue #369).
Func MissionEnd_DrawNextAssistantPopup($hGraphics)
    If Not $g_iOutUiHoveredAssistant Then
        Return
    EndIf

    Local $sValue
    Local $iRemaining = AssistantUnlock_GetPointsToNextUnlock()
    If $iRemaining <= 0 Then
        $sValue = L10n_Get("MissionEnd_AllAssistantsUnlocked")
    Else
        Local $mP[]
        $mP["n"] = $iRemaining
        $sValue = L10n_Get("MissionEnd_AssistantPoints", $mP)
    EndIf

    Local $iAnchorX = $g_iMissionEndAssistantRectX + Int($g_iMissionEndAssistantRectW / 2)
    Local $iAnchorY = $g_iMissionEndAssistantRectY
    ; Meme contenu au meme endroit : le calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sText = "[0xFFFFFF]" & L10n_Get("MissionEnd_NextAssistant") & @LF & "[0xFFC400]" & $sValue
    Local $sLayerKey = $sText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "missionend_nextassistant", $sLayerKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "missionend_nextassistant")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sText)
    PopupAnim_EndLayer($hGraphics, "missionend_nextassistant", False, $sLayerKey)
EndFunc

; Popup au survol du reste du bloc « Prochain assistant » (hors icone WHAT) :
; explique le role des assistants et comment les debloquer (issue #425).
Func MissionEnd_DrawAssistantBlockPopup($hGraphics)
    If Not $g_iMissionEndHoveredAssistantBlock Then
        Return
    EndIf

    Local $iAnchorX = $g_iMissionEndAssistantBlockX + Int($g_iMissionEndAssistantBlockW / 2)
    Local $iAnchorY = $g_iMissionEndAssistantBlockY
    ; Meme contenu au meme endroit : le calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sText = L10n_Get("MissionEnd_AssistantHelpL1") & @LF & L10n_Get("MissionEnd_AssistantHelpL2")
    Local $sLayerKey = $sText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "missionend_assistantblock", $sLayerKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "missionend_assistantblock")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sText)
    PopupAnim_EndLayer($hGraphics, "missionend_assistantblock", False, $sLayerKey)
EndFunc

; Popup au survol de l'image de l'objet confisque (US #781) : nom, description,
; et progression vers le prochain assistant. Meme chrome ancree que la popup
; d'XP, le pointeur vise le haut de l'image.
Func MissionEnd_DrawConfiscatedPopup($hGraphics)
    If Not $g_iMissionEndHoveredConfiscated Or $g_iMissionEndConfiscatedItemId < 0 Then
        Return
    EndIf

    Local $iAnchorX = $g_iMissionEndConfiscatedRectX + Int($g_iMissionEndConfiscatedRectW / 2)
    Local $iAnchorY = $g_iMissionEndConfiscatedRectY
    MissionEnd_EnsureConfiscatedTipCache($hGraphics, MissionEnd_BuildConfiscatedTipText(), $iAnchorX, $iAnchorY)
    If $g_hMissionEndConfiscatedTipBmp = 0 Then
        Return
    EndIf

    PopupAnim_BlitBitmap($hGraphics, "missionend_confiscated", $g_hMissionEndConfiscatedTipBmp, _
            $g_iMissionEndConfiscatedTipX, $g_iMissionEndConfiscatedTipY, False)
EndFunc

; Contenu de la popup pour l'objet confisque du cours.
Func MissionEnd_BuildConfiscatedTipText()
    Return MissionEnd_BuildItemTipText($g_iMissionEndConfiscatedItemId, $g_iMissionEndConfiscatedPoints)
EndFunc

; Contenu de la popup d'un objet de collection : les trois lignes de la cle sont
; separees par « | » (convention des popups « Titre|Texte »), les couleurs
; viennent du markup. Partage avec l'onglet « Objets de collection » de l'ecran
; Chez soi (US #783), qui affiche la meme popup au survol d'un objet.
Func MissionEnd_BuildItemTipText($iItemId, $iPoints)
    $iItemId = Int($iItemId)

    ; Objet assemble (issue #1401) : il ne rapporte aucun point d'assistant.
    If CollectionItems_IsCraft($iItemId) Then
        Local $mCraft[]
        $mCraft["name"] = CollectionItems_GetNameById($iItemId)
        $mCraft["desc"] = CollectionItems_GetDescById($iItemId)
        Return StringReplace(L10n_Get("MissionEnd_CraftedTip", $mCraft), "|", @LF)
    EndIf

    ; Points rapportes par CET objet (rarete + 1), pas le reste a parcourir avant
    ; le prochain palier : la popup dit ce que la confiscation a fait gagner.
    Local $mEarned[]
    $mEarned["n"] = Int($iPoints)
    Local $sPoints = L10n_Get("MissionEnd_AssistantPoints", $mEarned)

    Local $mParams[]
    $mParams["name"] = CollectionItems_GetNameById($iItemId)
    $mParams["desc"] = CollectionItems_GetDescById($iItemId)
    $mParams["assistant"] = L10n_Get("MissionEnd_NextAssistant")
    $mParams["points"] = $sPoints
    Return StringReplace(L10n_Get("MissionEnd_ConfiscatedTip", $mParams), "|", @LF)
EndFunc

; Rend la popup une seule fois dans son propre bitmap : tant que le texte et
; l'ancre ne changent pas, le survol ne coute plus qu'un blit (le parsing du
; markup, l'enroulement et les mesures de la description sont bien plus chers).
Func MissionEnd_EnsureConfiscatedTipCache($hGraphics, $sText, $iAnchorX, $iAnchorY)
    Local $sKey = $sText & "|" & Int($iAnchorX) & "|" & Int($iAnchorY)
    If $g_hMissionEndConfiscatedTipBmp <> 0 And $g_sMissionEndConfiscatedTipKey = $sKey Then
        Return
    EndIf

    If $sText = "" Or $hGraphics = 0 Then
        Return
    EndIf

    ; La chrome choisit elle-meme le placement (au-dessus / en dessous de l'ancre,
    ; borne aux bords de l'ecran) et le rapporte dans $g_iPopupBounds*. On la
    ; laisse donc dessiner dans un calque aux dimensions de la cible, puis on ne
    ; garde que ce rectangle : le cache reste a la taille de la popup.
    Local $iLayerW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLayerH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $hLayerGfx = 0
    Local $hLayerBmp = Render_CreateOffscreenBitmap($iLayerW, $iLayerH, $hLayerGfx)
    If $hLayerBmp = 0 Then
        Return
    EndIf
    Render_ConfigurePixelArtGraphics($hLayerGfx)

    Render_DrawSimpleHelperPopupToGraphics($hLayerGfx, $iAnchorX, $iAnchorY, $sText, _
            $COLOR_POPUP_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 220, _
            False, $MISSION_END_CONFISCATED_TIP_BLOCK_GAP)

    Local $iX = Int($g_iPopupBoundsX)
    Local $iY = Int($g_iPopupBoundsY)
    Local $iW = Int($g_iPopupBoundsW)
    Local $iH = Int($g_iPopupBoundsH)
    If $iX < 0 Then
        $iW += $iX
        $iX = 0
    EndIf
    If $iY < 0 Then
        $iH += $iY
        $iY = 0
    EndIf
    If $iX + $iW > $iLayerW Then $iW = $iLayerW - $iX
    If $iY + $iH > $iLayerH Then $iH = $iLayerH - $iY

    Local $hNewBmp = 0
    If $iW > 0 And $iH > 0 Then
        $hNewBmp = _GDIPlus_BitmapCloneArea($hLayerBmp, $iX, $iY, $iW, $iH, $GDIP_PXF32PARGB)
    EndIf

    _GDIPlus_GraphicsDispose($hLayerGfx)
    _GDIPlus_BitmapDispose($hLayerBmp)

    ; L'ancien bitmap n'est libere qu'une fois le nouveau pret : PopupAnim garde
    ; le handle emprunte le temps du fade-out, le liberer sans remplacant laisserait
    ; un handle mort a compositer.
    If $hNewBmp = 0 Then
        Return
    EndIf
    MissionEnd_DisposeConfiscatedTipCache()
    $g_hMissionEndConfiscatedTipBmp = $hNewBmp
    $g_sMissionEndConfiscatedTipKey = $sKey
    $g_iMissionEndConfiscatedTipX = $iX
    $g_iMissionEndConfiscatedTipY = $iY
    Render_RegisterDisposer("MissionEnd_DisposeConfiscatedTipCache")
EndFunc

Func MissionEnd_DisposeConfiscatedTipCache()
    If $g_hMissionEndConfiscatedTipBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hMissionEndConfiscatedTipBmp)
        $g_hMissionEndConfiscatedTipBmp = 0
    EndIf
    $g_sMissionEndConfiscatedTipKey = ""
EndFunc

Func MissionEnd_GetCharacterAsset()
    Switch Int($g_iMissionEndCause)
        Case $MISSION_END_CAUSE_GAMEOVER
            Return $ASSET_WWW_GAMEOVER
        Case $MISSION_END_CAUSE_VICTORY_TIMEOUT
            Return $ASSET_WWW_VICTORY_1
        Case $MISSION_END_CAUSE_VICTORY_PERFECT
            Return $ASSET_WWW_VICTORY_2
    EndSwitch
    Return -1
EndFunc

Func MissionEnd_BuildCacheKey()
    ; Doit couvrir tout ce que MissionEnd_Draw affiche : si une de ces valeurs
    ; change, la couche en cache est reconstruite.
    Local $sKey = "mission-end|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            Int($g_iMissionEndPhase) & "|" & _
            Int($g_iMissionEndCause) & "|" & Int($g_tMission[$MISSION_COURSE_TYPE]) & "|" & _
            Int($g_iMissionEndRemainingTurns) & "|" & Int($g_iMissionEndPerfectXpBonus) & "|" & _
            Int($g_iMissionEndPerfectCoinBonus) & "|" & Int($g_iMissionEndBudgetGain) & "|" & _
            Int($g_tScene[$SCENE_PROF_GRADE]) & "|" & Int($g_tScene[$SCENE_PROF_LEVEL]) & "|" & _
            Int($g_tScene[$SCENE_PROF_XP]) & "|" & Int($g_tScene[$SCENE_PROF_XP_EARNED_IN_CLASS]) & "|" & _
            Mission_GetObjectiveText() & "|" & Int(Mission_GetCurrentXpReward()) & "|" & _
            Mission_GetRemainingRoundsText() & "|" & (Mission_IsObjectiveReached() ? 1 : 0) & "|" & _
            "mc" & Save_GetCompletedMissionCount() & "|" & _
            "ap" & AssistantUnlock_GetPoints() & ":" & UBound(AssistantUnlock_GetNewlyUnlocked()) & "|" & _
            "ci" & Int($g_iMissionEndConfiscatedItemId) & ":" & Int($g_iMissionEndConfiscatedPoints) & ":" & _
            Int($g_iMissionEndCraftedItemId) & "|" & _
            "bo" & BonusStudent_GetObjectiveText(0) & Int(BonusStudent_IsTargetMet(0)) & ":" & _
            BonusStudent_GetObjectiveText(1) & Int(BonusStudent_IsTargetMet(1)) & ":" & _
            BonusStudent_GetRewardCrafted(0) & ":" & BonusStudent_GetRewardCrafted(1) & "|" & _
            "xg" & XmasGift_GetMissionReward() & "|"
    For $i = 0 To UBound($g_aStudents) - 1
        $sKey &= String($g_aStudents[$i][$STUDENT_NAME]) & ":" & Student_FormatGrade($g_aStudents[$i][$STUDENT_GRADE]) & ":" & _
                ((Int($g_aStudents[$i][$STUDENT_HP]) <= 0) ? 1 : 0) & "|"
    Next
    Return $sKey
EndFunc

Func MissionEnd_Draw($hGraphics)
    If Not $g_bMissionEndSequence Or $hGraphics = 0 Then
        Return
    EndIf
    ; Repose par MissionEnd_DrawExperienceBlock si le bloc est dessine.
    $g_bMissionEndXpBlockShown = False

    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_BG, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
    RenderOutGameUi_DrawBackgroundDecorations($hGraphics, 0)
    ; Feuille a sa taille finale : son bas suit l'agrandissement du contenu par le
    ; zoom de la fenetre (issue #1340).
    ; Bilan : elle s'allonge avec la colonne du milieu, repliee (issue #1452).
    Local $iSheetBottom = $OUT_UI_PAPER_Y + RenderOutGameUi_GetPaperHeight()
    $g_iMissionEndBilanExtraH = 0
    If Not MissionEnd_IsRecapPhase() Then
        Local $iBilanBottom = MissionEnd_GetBilanSheetBottom(ZoomedPage_GetZoneW())
        $g_iMissionEndBilanExtraH = $iBilanBottom - MissionEnd_GetBilanBaseSheetBottom()
        If $iBilanBottom > $iSheetBottom Then $iSheetBottom = $iBilanBottom
    EndIf
    RenderOutGameUi_DrawSheet($hGraphics, $OUT_UI_PAPER_Y, ZoomedPage_ToPageY($iSheetBottom) - $OUT_UI_PAPER_Y)

    If $g_iMissionEndPhase = $MISSION_END_PHASE_RECAP Then
        ; Recapitulatif : tout le contenu de la feuille est agrandi.
        Local $hRecapZone = ZoomedPage_BeginZone($hGraphics, $OUT_UI_TIMELINE_Y, $OUT_UI_PAPER_Y + $OUT_UI_PAPER_H)
        MissionEnd_DrawRecap($hRecapZone)
        ZoomedPage_EndZone($hGraphics)
        ZoomedPage_ScaleRectCols($g_aMissionEndBonusItemRects, 0, 1, 2, 3)
        ZoomedPage_ScaleRectCols($g_aMissionEndCraftedRects, 0, 1, 2, 3)
        Return
    EndIf

    Local $iContentTop = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
    Local $iContentBottom = $OUT_UI_PAPER_Y + $OUT_UI_PAPER_H + $g_iMissionEndBilanExtraH - $OUT_UI_PAPER_BOTTOM_PAD - $MISSION_END_BUTTON_H - 8
    Local $iSideContentTop = $iContentTop + $MISSION_END_SIDE_TOP

    Local $iLeftX = $OUT_UI_LEFT_X
    Local $iLeftW = $g_iOutUiBilanLeftW

    Local $iRightW = $OUT_UI_MID_RIGHT_W
    Local $iRightX = $OUT_UI_PAPER_X + $OUT_UI_PAPER_W - $OUT_UI_PAPER_PAD_X - $iRightW

    ; Colonne du milieu : occupe tout l'espace entre la colonne de gauche et celle
    ; de droite, avec $MISSION_END_COL_GAP de marge de chaque cote (issue #589).
    Local $iMiddleX = $iLeftX + $iLeftW + $MISSION_END_COL_GAP
    Local $iMiddleW = $iRightX - $MISSION_END_COL_GAP - $iMiddleX

    MissionEnd_DrawLeftPanel($hGraphics, $iLeftX, $iContentTop, $iLeftW, $iContentBottom - $iContentTop)
    ; Colonnes du milieu et de droite : agrandies par le zoom de la fenetre (issue
    ; #1340), la colonne de gauche reste en x1.
    Local $hZone = ZoomedPage_BeginZone($hGraphics, $iContentTop, $iSheetBottom)
    MissionEnd_LayoutMiddlePanel($hZone, $iMiddleX, $iSideContentTop, $iMiddleW, True)
    MissionEnd_DrawRightPanel($hZone, $iRightX, $iSideContentTop, $iRightW, $iContentBottom - $iSideContentTop)
    ZoomedPage_EndZone($hGraphics)
    MissionEnd_ScaleZoneRects()
    ; Le bouton Continuer / Valider est dessine hors cache, par-dessus le calque
    ; (MissionEnd_DrawContinueButtonOverlay), pour le survol (issue #599).
EndFunc

; Bas normal de la feuille du bilan (coordonnees de base) : celui de la feuille du
; hub, rangee des boutons du bas comprise.
Func MissionEnd_GetBilanBaseSheetBottom()
    Return $OUT_UI_TIMELINE_Y + $OUT_UI_ZOOM_ZONE_H + $OUT_UI_VOLUME_BTN_FRAME_GAP + _
            RenderOutGameUi_GetBottomRowHeight(1) + $OUT_UI_PAPER_VOLUME_PAD
EndFunc

; Bas de la feuille du bilan (coordonnees de base) pour une zone large de $iZoneW :
; la feuille s'allonge si la colonne du milieu, repliee, la depasse (issue #1452).
; Mesure une fois par largeur et contenu.
Func MissionEnd_GetBilanSheetBottom($iZoneW)
    Local $iBottom = MissionEnd_GetBilanBaseSheetBottom()
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hGfx = 0 Then Return $iBottom
    Local $sKey = $iZoneW & "|" & L10n_Locale() & "|" & MissionEnd_BuildCacheKey()
    If $sKey == $g_sMissionEndSheetBottomKey Then Return $g_iMissionEndSheetBottom

    Local $iMiddleW = $iZoneW - $MISSION_END_COL_GAP - $OUT_UI_MID_RIGHT_W
    Local $iMiddleBottom = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + $MISSION_END_SIDE_TOP + _
            MissionEnd_LayoutMiddlePanel($hGfx, 0, 0, $iMiddleW, False) + $MISSION_END_MIDDLE_BOTTOM_PAD
    If $iMiddleBottom > $iBottom Then $iBottom = $iMiddleBottom
    $g_iMissionEndSheetBottom = $iBottom
    $g_sMissionEndSheetBottomKey = $sKey
    Return $iBottom
EndFunc

Func MissionEnd_IsRecapPhase()
    Return $g_iMissionEndPhase = $MISSION_END_PHASE_RECAP
EndFunc

; Zones de survol posees par les colonnes agrandies du bilan : coordonnees de
; base -> ecran (zoom de la fenetre, issue #1340). Le bilan ne defile pas.
Func MissionEnd_ScaleZoneRects()
    If Not ZoomedPage_IsZoomed() Then Return
    ZoomedPage_ScaleRect($g_iMissionEndAssistantRectX, $g_iMissionEndAssistantRectY, $g_iMissionEndAssistantRectW, $g_iMissionEndAssistantRectH)
    ZoomedPage_ScaleRect($g_iMissionEndAssistantBlockX, $g_iMissionEndAssistantBlockY, $g_iMissionEndAssistantBlockW, $g_iMissionEndAssistantBlockH)
    ZoomedPage_ScaleRect($g_iMissionEndConfiscatedRectX, $g_iMissionEndConfiscatedRectY, $g_iMissionEndConfiscatedRectW, $g_iMissionEndConfiscatedRectH)
    ZoomedPage_ScaleRectRow($g_aMissionEndCraftedRects, $MISSION_END_CRAFTED_SLOT_CONFISCATED, 0, 1, 2, 3)
    ; Bloc d'experience (jauge d'XP et grade, RenderOutGameUi_DrawTopStatusAt).
    ZoomedPage_ScaleRect($g_iOutUiXpRectX, $g_iOutUiXpRectY, $g_iOutUiXpRectW, $g_iOutUiXpRectH)
    ZoomedPage_ScaleRect($g_iOutUiGradeRectX, $g_iOutUiGradeRectY, $g_iOutUiGradeRectW, $g_iOutUiGradeRectH)
    ; Encadre « Objectif en cours » de la colonne de droite.
    ZoomedPage_ScaleRectRow($g_aOutUiMissionBoxRewardRects, $OUT_UI_MISSION_BOX_SLOT_MISSION_END, _
            $OUT_UI_MISSION_LINE_HOVER_X, $OUT_UI_MISSION_LINE_HOVER_Y, $OUT_UI_MISSION_LINE_HOVER_W, $OUT_UI_MISSION_LINE_HOVER_H, _
            $OUT_UI_MISSION_LINE_HOVER_ANCHOR_X, $OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y)
    ZoomedPage_ScaleRectRow($g_aOutUiMissionBoxObjectiveRects, $OUT_UI_MISSION_BOX_SLOT_MISSION_END, _
            $OUT_UI_MISSION_LINE_HOVER_X, $OUT_UI_MISSION_LINE_HOVER_Y, $OUT_UI_MISSION_LINE_HOVER_W, $OUT_UI_MISSION_LINE_HOVER_H, _
            $OUT_UI_MISSION_LINE_HOVER_ANCHOR_X, $OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y)
EndFunc

; Ecran « Mission accomplie ! » : recapitulatif affiche apres validation de la
; mission (objectif rempli), avant le retour au hub maison post-mission.
Func MissionEnd_DrawRecap($hGraphics)
    Local $iInnerX = $OUT_UI_PAPER_X + $OUT_UI_PAPER_PAD_X
    Local $iInnerW = $OUT_UI_PAPER_W - ($OUT_UI_PAPER_PAD_X * 2)
    Local $iContentTop = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y

    Local $sRecapTitle = L10n_Get($MISSION_END_RECAP_TITLE_KEY)
    Local $iTitleW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sRecapTitle, 16, True)
    RenderOutGameUi_DrawText($hGraphics, $sRecapTitle, $iInnerX + Int(($iInnerW - $iTitleW) / 2), _
            $iContentTop, 16, $OUT_UI_TEXT_BLUE_COLOR, True, $iTitleW + 8, 24)

    Local $iColTop = $iContentTop + 44
    Local $iButtonY = $OUT_UI_PAPER_Y + $OUT_UI_PAPER_H - $OUT_UI_PAPER_BOTTOM_PAD - $MISSION_END_BUTTON_H
    Local $iContentBottom = $iButtonY - 16

    ; Deux blocs rapproches du centre : on centre l'ensemble (recompenses + gap +
    ; resultats) dans la largeur du papier au lieu de coller aux bords.
    ; Ecart et largeur des resultats elargis (issue #1187) : l'image de l'objet
    ; bonus, a droite des recompenses, touchait le bloc, et son titre etait rogne.
    Local $iRewardsW = 300
    Local $iResultsW = 230
    Local $iGap = 60
    Local $iTotalW = $iRewardsW + $iGap + $iResultsW
    Local $iLeftX = $OUT_UI_PAPER_X + Int(($OUT_UI_PAPER_W - $iTotalW) / 2)
    Local $iRightX = $iLeftX + $iRewardsW + $iGap

    ; Bas du recap, empile au-dessus du bouton « Continuer » (issue #1388) :
    ; l'encart du cadeau de Noel colle au bouton, le bloc « Niveau de vie
    ; augmente » juste au-dessus. Les resultats de la classe s'arretent sous le
    ; plus haut des deux ; la colonne des recompenses n'est pas touchee.
    Local $iStackBottom = $iButtonY - 12
    Local $iGiftTop = MissionEnd_DrawRecapXmasGift($hGraphics, $iLeftX, $iStackBottom, $iTotalW)
    If $iGiftTop < $iStackBottom Then
        $iStackBottom = $iGiftTop - $MISSION_END_RECAP_STACK_GAP
        $iContentBottom = $iStackBottom
    EndIf
    Local $iUnlocksTop = MissionEnd_DrawRecapUnlocks($hGraphics, $iStackBottom)
    If $iUnlocksTop < $iStackBottom Then $iContentBottom = $iUnlocksTop - $MISSION_END_RECAP_STACK_GAP

    MissionEnd_DrawRecapRewards($hGraphics, $iLeftX, $iColTop, $iRewardsW)
    RenderOutGameUi_DrawClassResultsBox($hGraphics, $iRightX, $iColTop, $iResultsW, $iContentBottom - $iColTop, L10n_Get("MissionEnd_ClassResults"), False)
EndFunc

; Bloc « Niveau de vie augmenté : » centre en bas du recap, son bas a $iBottomY
; (au-dessus du bouton « Continuer » et de l'encart du cadeau de Noel). Liste
; la/les description(s) des recompenses de deco debloquees par cette mission. Au
; moment du recap la mission n'est pas encore cloturee (cf.
; Mission_ValidateAndGoHome) : le palier franchi vaut donc le nombre de missions
; terminees + 1. Rien n'est dessine si aucun deblocage. Renvoie le haut du bloc
; ($iBottomY s'il n'y en a pas).
Func MissionEnd_DrawRecapUnlocks($hGraphics, $iBottomY)
    Local $aDescs = HomeUnlocks_GetDescriptionsForThreshold(Save_GetCompletedMissionCount() + 1)
    If UBound($aDescs) < 1 Then
        Return $iBottomY
    EndIf

    Local $sBody = ""
    For $i = 0 To UBound($aDescs) - 1
        If $i > 0 Then
            $sBody &= @CRLF
        EndIf
        $sBody &= $aDescs[$i]
    Next

    Local $iBlockW = 420
    If $iBlockW > $OUT_UI_PAPER_W - 40 Then
        $iBlockW = $OUT_UI_PAPER_W - 40
    EndIf
    Local $iBlockX = $OUT_UI_PAPER_X + Int(($OUT_UI_PAPER_W - $iBlockW) / 2)

    Local $sTitle = L10n_Get("MissionEnd_LifeLevelUp")
    Local $iTitleH = MissionEnd_MeasureCenteredWrappedTextHeight($hGraphics, $sTitle, $iBlockW, 12, True)
    Local $iGap = 4
    Local $iBodyH = MissionEnd_MeasureCenteredWrappedTextHeight($hGraphics, $sBody, $iBlockW, 11, True)

    Local $iBlockY = $iBottomY - ($iTitleH + $iGap + $iBodyH)

    MissionEnd_DrawCenteredWrappedText($hGraphics, $sTitle, $iBlockX, $iBlockY, $iBlockW, 12, $OUT_UI_TEXT_BLUE_COLOR, True)
    MissionEnd_DrawCenteredWrappedText($hGraphics, $sBody, $iBlockX, $iBlockY + $iTitleH + $iGap, $iBlockW, 11, 0xFF7AA7B0, True)
    Return $iBlockY
EndFunc

; Texte centre horizontalement et renvoye a la ligne dans une largeur donnee.
; Retourne la hauteur occupee (pour empiler titre + corps).
Func MissionEnd_DrawCenteredWrappedText($hGraphics, $sText, $iX, $iY, $iW, $iSize, $iColor, $bBold = True)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $hFont = Render_GetStyledFont($iSize, ($bBold ? 1 : 0))
    If $hFont = 0 Then
        Return 0
    EndIf
    ; StringFormat centre : propre a ce bloc, donc pas celui partage.
    Local $hFmt = _GDIPlus_StringFormatCreate()
    _GDIPlus_StringFormatSetAlign($hFmt, 1) ; centre horizontal
    Local $fW = 0, $fH = 0
    Render_MeasureStringWH($hGraphics, $sText, $hFont, $hFmt, $iW, 1000, $fW, $fH)
    Local $iHeight = Int($fH + 0.5)
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iW, 1000)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $hFmt, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_StringFormatDispose($hFmt)
    Return $iHeight
EndFunc

Func MissionEnd_MeasureCenteredWrappedTextHeight($hGraphics, $sText, $iW, $iSize, $bBold = True)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $hFont = Render_GetStyledFont($iSize, ($bBold ? 1 : 0))
    If $hFont = 0 Then
        Return 0
    EndIf
    Local $hFmt = _GDIPlus_StringFormatCreate()
    _GDIPlus_StringFormatSetAlign($hFmt, 1)
    Local $fW = 0, $fH = 0
    Local $bOk = Render_MeasureStringWH($hGraphics, $sText, $hFont, $hFmt, $iW, 1000, $fW, $fH)
    _GDIPlus_StringFormatDispose($hFmt)
    If Not $bOk Then
        Return 0
    EndIf
    Return Int($fH + 0.5)
EndFunc

Func MissionEnd_DrawRecapRewards($hGraphics, $iX, $iY, $iW)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_Rewards"), $iX, $iY, 14, $OUT_UI_TEXT_BLUE_COLOR, True, $iW, 22)

    ; Objectif dans son cadre (comme les autres ecrans) mais sans la ligne
    ; XP/cours restants : cadre plus bas et plus large, avec la coche verte
    ; (objectif rempli) a droite a l'interieur du cadre.
    Local $iBoxY = $iY + 30
    Local $iBoxW = 230
    Local $iBoxH = 30
    RenderOutGameUi_DrawInfoBlockBg($hGraphics, $iX, $iBoxY, $iBoxW, $iBoxH, $COLOR_LIGHT_GREY, $OUT_UI_MISSION_BOX_RADIUS, $COLOR_BRAND_TEAL_MUTED)
    RenderOutGameUi_DrawText($hGraphics, Mission_GetObjectiveText(), $iX + 8, $iBoxY + 9, 10, $COLOR_BRAND_TEAL, False, $iBoxW - 16, 16)

    ; Coche a taille reelle : elle deborde volontairement du cadre (trop bas).
    If $g_aAssets[$ASSET_WWW_GREEN_TICK_BIG] <> 0 Then
        Local $iTickW = Render_GetAssetWidth($ASSET_WWW_GREEN_TICK_BIG)
        Local $iTickH = Render_GetAssetHeight($ASSET_WWW_GREEN_TICK_BIG)
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_GREEN_TICK_BIG, _
                $iX + $iBoxW - $iTickW - 4, $iBoxY + Int(($iBoxH - $iTickH) / 2), 1)
    EndIf

    ; XP de la mission + icone, juste a droite du cadre objectif.
    Local $sXp = String(Mission_GetCurrentXpReward())
    Local $iXpX = $iX + $iBoxW + 12
    Local $iXpY = $iBoxY + Int(($iBoxH - 18) / 2)
    RenderOutGameUi_DrawText($hGraphics, $sXp, $iXpX, $iXpY, 13, $MISSION_END_TITLE_COLOR, True, 50, 18)
    If $g_aAssets[$ASSET_WWW_ICON_SMALL_XP] <> 0 Then
        Local $iXpValW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sXp, 13, True)
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_SMALL_XP, $iXpX + $iXpValW + 4, $iXpY + 3, 1)
    EndIf

    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_ObjectiveInTime"), $iX, $iBoxY + $iBoxH + 12, 11, $MISSION_END_TEXT_COLOR, True, $iW, 18)

    ; Objectifs bonus (issue #1187) : meme presentation que l'objectif principal --
    ; cadre, coche s'il est atteint, recompense a droite (budget), ligne de bilan
    ; dessous (l'objet gagne, ou l'objectif manque).
    Local $iBonusBoxY = $iBoxY + $iBoxH + 40
    For $i = 0 To UBound($g_aMissionEndBonusItemRects) - 1
        $g_aMissionEndBonusItemRects[$i][2] = 0
        $g_aMissionEndBonusItemRects[$i][3] = 0
    Next
    MissionEnd_ClearCraftedRects()
    For $i = 0 To BonusStudent_GetSlotCount() - 1
        Local $bReached = BonusStudent_IsReached($i)
        RenderOutGameUi_DrawInfoBlockBg($hGraphics, $iX, $iBonusBoxY, $iBoxW, $iBoxH, $COLOR_LIGHT_GREY, $OUT_UI_MISSION_BOX_RADIUS, $COLOR_BRAND_TEAL_MUTED)
        RenderOutGameUi_DrawBonusObjectiveLine($hGraphics, $i, $iX + 8, $iBonusBoxY + 9, 10)
        If $bReached Then
            If $g_aAssets[$ASSET_WWW_GREEN_TICK_BIG] <> 0 Then
                Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_GREEN_TICK_BIG, _
                        $iX + $iBoxW - Render_GetAssetWidth($ASSET_WWW_GREEN_TICK_BIG) - 4, _
                        $iBonusBoxY + Int(($iBoxH - Render_GetAssetHeight($ASSET_WWW_GREEN_TICK_BIG)) / 2), 1)
            EndIf
            Local $sBudget = String(BonusStudent_GetRewardBudget($i))
            Local $iRewardY = $iBonusBoxY + Int(($iBoxH - 18) / 2)
            RenderOutGameUi_DrawText($hGraphics, $sBudget, $iXpX, $iRewardY, 13, $MISSION_END_TITLE_COLOR, True, 50, 18)
            Local $iRewardX = $iXpX + RenderOutGameUi_MeasureTextWidth($hGraphics, $sBudget, 13, True) + 4
            If $g_aAssets[$ASSET_WWW_COIN] <> 0 Then
                Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_COIN, $iRewardX, $iRewardY + 3, 1)
                $iRewardX += Render_GetAssetWidth($ASSET_WWW_COIN)
            EndIf
            ; L'objet gagne en image, comme l'objet ramasse en cours au bilan, avec
            ; la meme popup au survol.
            MissionEnd_DrawBonusItem($hGraphics, $i, $iRewardX + 10, $iBonusBoxY + Int($iBoxH / 2))
        EndIf
        RenderOutGameUi_DrawText($hGraphics, BonusStudent_GetRecapText($i), $iX, $iBonusBoxY + $iBoxH + 12, 11, _
                $bReached ? $MISSION_END_TEXT_COLOR : $COLOR_BONUS_FAILED, True, $iW, 18)
        ; Objet assemble complete par l'objet gagne (issue #1401), sous le bilan :
        ; les objectifs suivants descendent d'autant.
        Local $iCrafted = BonusStudent_GetRewardCrafted($i)
        If $bReached And $iCrafted >= 0 Then
            $iBonusBoxY += MissionEnd_DrawCraftedLine($hGraphics, $iCrafted, $iX, $iBonusBoxY + $iBoxH + 30 + $MISSION_END_CRAFTED_GAP, $iW, 1 + $i) + _
                    $MISSION_END_CRAFTED_GAP
        EndIf
        $iBonusBoxY += $iBoxH + 40
    Next
EndFunc

; Encart « cadeau de Noel » du recap (issue #1271, presentation de l'original
; #1388) : carte blanche a ombre portee, sur la largeur des deux colonnes, son
; bas a $iBottomY. Titre centre (orange, gras), puis l'icone du bouton « Ouvrir
; un cadeau » a gauche du texte renvoye a la ligne. Rien si la mission n'en
; rapporte pas (hors de Noel). Renvoie le haut de l'encart ($iBottomY sinon).
Func MissionEnd_DrawRecapXmasGift($hGraphics, $iX, $iBottomY, $iW)
    If XmasGift_GetMissionReward() <= 0 Then Return $iBottomY

    Local $iMargin = $MISSION_END_XMAS_CARD_MARGIN
    Local $iContentW = $iW - ($iMargin * 2)
    Local $iIconSize = $MISSION_END_XMAS_CARD_ICON_SIZE
    Local $bIcon = ($g_aAssets[$ASSET_HUD_ACTION_GIFT] <> 0)
    Local $iBodyX = $iX + $iMargin
    If $bIcon Then $iBodyX += $iIconSize + $MISSION_END_XMAS_CARD_ICON_GAP
    Local $iBodyW = $iX + $iW - $iMargin - $iBodyX

    Local $sTitle = L10n_Get("MissionEnd_XmasGiftTitle")
    Local $sBody = L10n_Get("MissionEnd_XmasGiftBody")
    Local $iTitleH = MissionEnd_MeasureCenteredWrappedTextHeight($hGraphics, $sTitle, $iContentW, $MISSION_END_XMAS_CARD_TITLE_SIZE, True)
    Local $iBodyH = MissionEnd_MeasureWrappedTextHeight($hGraphics, $sBody, $iBodyW, $MISSION_END_XMAS_CARD_BODY_SIZE, False)
    Local $iRowH = $iBodyH
    If $bIcon And $iIconSize > $iRowH Then $iRowH = $iIconSize

    Local $iCardH = $iMargin + $iTitleH + $MISSION_END_XMAS_CARD_TITLE_GAP + $iRowH + $iMargin
    Local $iCardY = $iBottomY - $iCardH
    RenderOutGameUi_DrawInfoBlockBg($hGraphics, $iX, $iCardY, $iW, $iCardH, $COLOR_WHITE)

    Local $iY = $iCardY + $iMargin
    MissionEnd_DrawCenteredWrappedText($hGraphics, $sTitle, $iX + $iMargin, $iY, $iContentW, _
            $MISSION_END_XMAS_CARD_TITLE_SIZE, $MISSION_END_TITLE_COLOR, True)
    $iY += $iTitleH + $MISSION_END_XMAS_CARD_TITLE_GAP

    ; Icone et texte centres verticalement l'un sur l'autre dans la rangee.
    If $bIcon Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_ACTION_GIFT], _
                $iX + $iMargin, $iY + Int(($iRowH - $iIconSize) / 2), $iIconSize, $iIconSize)
    EndIf
    RenderOutGameUi_DrawText($hGraphics, $sBody, $iBodyX, $iY + Int(($iRowH - $iBodyH) / 2), _
            $MISSION_END_XMAS_CARD_BODY_SIZE, $MISSION_END_TEXT_COLOR, False, $iBodyW, $iBodyH + 4)
    Return $iCardY
EndFunc

; Hauteur d'un texte aligne a gauche (format partage) renvoye a la ligne dans $iW.
Func MissionEnd_MeasureWrappedTextHeight($hGraphics, $sText, $iW, $iSize, $bBold = False)
    If $g_hFontFamily = 0 Or $sText = "" Then Return 0
    Local $hFont = Render_GetStyledFont($iSize, ($bBold ? 1 : 0))
    If $hFont = 0 Then Return 0
    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, $iW, 1000, $fW, $fH) Then Return 0
    Return Int($fH + 0.5)
EndFunc

; Image de l'objet gagne par l'objectif bonus $iSlot, centree verticalement sur
; $iCenterY, et sa zone de survol.
Func MissionEnd_DrawBonusItem($hGraphics, $iSlot, $iX, $iCenterY)
    If $iSlot < 0 Or $iSlot >= UBound($g_aMissionEndBonusItemRects) Then Return
    Local $iItem = BonusStudent_GetRewardItem($iSlot)
    If $iItem < 0 Then Return
    Local $hImage = CollectionItems_GetImageById($iItem)
    If $hImage = 0 Then Return
    Local $iW = _GDIPlus_ImageGetWidth($hImage)
    Local $iH = _GDIPlus_ImageGetHeight($hImage)
    Local $iY = $iCenterY - Int($iH / 2)
    Render_DrawImageWithAlphaToGraphics($hGraphics, $hImage, $iX, $iY, $iW, $iH)
    $g_aMissionEndBonusItemRects[$iSlot][0] = $iX
    $g_aMissionEndBonusItemRects[$iSlot][1] = $iY
    $g_aMissionEndBonusItemRects[$iSlot][2] = $iW
    $g_aMissionEndBonusItemRects[$iSlot][3] = $iH
EndFunc

; Emplacement dont l'image d'objet bonus est survolee, -1 sinon.
Func MissionEnd_GetHoveredBonusItem($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aMissionEndBonusItemRects) - 1
        If $g_aMissionEndBonusItemRects[$i][2] <= 0 Then ContinueLoop
        If HitTest_PointInRect($iMouseX, $iMouseY, $g_aMissionEndBonusItemRects[$i][0], $g_aMissionEndBonusItemRects[$i][1], _
                $g_aMissionEndBonusItemRects[$i][0] + $g_aMissionEndBonusItemRects[$i][2], _
                $g_aMissionEndBonusItemRects[$i][1] + $g_aMissionEndBonusItemRects[$i][3]) Then Return $i
    Next
    Return -1
EndFunc

; Popup de l'objet bonus survole : celle de l'objet ramasse en cours (nom,
; description, points d'assistant), meme cache de bitmap.
Func MissionEnd_DrawBonusItemPopup($hGraphics)
    Local $i = $g_iMissionEndHoveredBonusItem
    If $i < 0 Or $i >= UBound($g_aMissionEndBonusItemRects) Then Return
    Local $iItem = BonusStudent_GetRewardItem($i)
    If $iItem < 0 Then Return
    Local $iAnchorX = $g_aMissionEndBonusItemRects[$i][0] + Int($g_aMissionEndBonusItemRects[$i][2] / 2)
    Local $iAnchorY = $g_aMissionEndBonusItemRects[$i][1]
    MissionEnd_EnsureConfiscatedTipCache($hGraphics, MissionEnd_BuildItemTipText($iItem, CollectionItems_GetConfiscationPoints($iItem)), $iAnchorX, $iAnchorY)
    If $g_hMissionEndConfiscatedTipBmp = 0 Then Return
    PopupAnim_BlitBitmap($hGraphics, "missionend_bonus_item", $g_hMissionEndConfiscatedTipBmp, _
            $g_iMissionEndConfiscatedTipX, $g_iMissionEndConfiscatedTipY, False)
EndFunc

Func MissionEnd_DrawRecapContinueButton($hGraphics)
    Local $sLabel = L10n_Get("MissionEnd_Continue")
    Local $iButtonW = RenderOutGameUi_MeasureButtonWidth($hGraphics, $sLabel, 12, True)
    MissionEnd_DrawContinueButtonAt($hGraphics, $sLabel, $OUT_UI_PAPER_X + Int(($OUT_UI_PAPER_W - $iButtonW) / 2), $iButtonW)
EndFunc

Func MissionEnd_DrawLeftPanel($hGraphics, $iX, $iY, $iW, $iH)
    Local $sPrefix = L10n_Get("MissionEnd_CourseSummaryPrefix") & " "
    Local $sCourseName = Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE])
    RenderOutGameUi_DrawText($hGraphics, $sPrefix, $iX, $iY, 14, $MISSION_END_TEXT_COLOR, True, $iW, 22)
    Local $iPrefixWidth = RenderOutGameUi_MeasureTextWidth($hGraphics, $sPrefix, 14, True)
    ; Colonne resserree (issue #1452) : le cours passe sous le libelle s'il deborde.
    If $iPrefixWidth + RenderOutGameUi_MeasureTextWidth($hGraphics, $sCourseName, 14, True) > $iW Then
        RenderOutGameUi_DrawText($hGraphics, $sCourseName, $iX, $iY + 22, 14, $MISSION_END_TITLE_COLOR, True, $iW, 22)
    Else
        RenderOutGameUi_DrawText($hGraphics, $sCourseName, $iX + $iPrefixWidth, $iY, 14, $MISSION_END_TITLE_COLOR, True, $iW - $iPrefixWidth + 20, 22)
    EndIf

    Local $iCharacterAsset = MissionEnd_GetCharacterAsset()
    If $iCharacterAsset < 0 Or $g_aAssets[$iCharacterAsset] = 0 Then
        Return
    EndIf

    Local $iAssetW = Render_GetAssetWidth($iCharacterAsset)
    Local $iAssetH = Render_GetAssetHeight($iCharacterAsset)
    If $iAssetW <= 0 Or $iAssetH <= 0 Then
        Return
    EndIf

    Local $iDrawX = $iX
    Local $iDrawY = $iY + 60
    Render_DrawAssetScreenToGraphics($hGraphics, $iCharacterAsset, $iDrawX, $iDrawY, 1)
EndFunc

; Colonne du milieu du bilan. Mesure ($bDraw = False) et dessin partagent le meme
; code ; renvoie la hauteur.
Func MissionEnd_LayoutMiddlePanel($hGraphics, $iX, $iY, $iW, $bDraw)
    Local $iCurY = $iY

    If $g_iMissionEndCause = $MISSION_END_CAUSE_VICTORY_PERFECT Then
        $iCurY += MissionEnd_LayoutPerfectBlock($hGraphics, $iX, $iCurY, $iW, $bDraw) + $MISSION_END_BLOCK_GAP
    ElseIf $g_iMissionEndCause = $MISSION_END_CAUSE_GAMEOVER Then
        $iCurY += MissionEnd_LayoutGameOverBlock($hGraphics, $iX, $iCurY, $iW, $bDraw) + $MISSION_END_BLOCK_GAP
    EndIf

    If $bDraw Then MissionEnd_DrawExperienceBlock($hGraphics, $iX, $iCurY, $iW)
    $iCurY += $MISSION_END_EXPERIENCE_H + $MISSION_END_BLOCK_GAP
    If $bDraw Then MissionEnd_DrawBudgetBlock($hGraphics, $iX, $iCurY, $iW)
    $iCurY += $MISSION_END_BUDGET_H + $MISSION_END_BLOCK_GAP
    $iCurY += MissionEnd_LayoutConfiscatedBlock($hGraphics, $iX, $iCurY, $iW, $bDraw) + $MISSION_END_BLOCK_GAP
    $iCurY += MissionEnd_LayoutNextAssistantBlock($hGraphics, $iX, $iCurY, $iW, $bDraw)
    Return $iCurY - $iY
EndFunc

; Hauteur d'un texte replie a $iW (taille 10), au moins $iMinH.
Func MissionEnd_GetBlockTextHeight($hGraphics, $sText, $iW, $iMinH)
    Local $iH = MissionEnd_MeasureWrappedTextHeight($hGraphics, $sText, $iW, 10)
    Return ($iH > $iMinH ? $iH : $iMinH)
EndFunc

Func MissionEnd_DrawIconValueIcon($hGraphics, $iX, $iY, $iLeftAsset, $sValue, $iRightAsset, $sTrailingText)
    Local $iCurX = $iX
    If $iLeftAsset >= 0 And $g_aAssets[$iLeftAsset] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $iLeftAsset, $iCurX, $iY, 1)
        $iCurX += Render_GetAssetWidth($iLeftAsset) + 4
    EndIf
    RenderOutGameUi_DrawText($hGraphics, $sValue, $iCurX, $iY - $MISSION_END_VALUE_RAISE, 11, $MISSION_END_TITLE_COLOR, True, 40, 16)
    ; Icone de droite collee juste apres la valeur (largeur mesuree), pas a un pas fixe (issue #589).
    $iCurX += RenderOutGameUi_MeasureTextWidth($hGraphics, $sValue, 11, True) + 4
    If $iRightAsset >= 0 And $g_aAssets[$iRightAsset] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $iRightAsset, $iCurX, $iY, 1)
        $iCurX += Render_GetAssetWidth($iRightAsset) + 4
    EndIf
    If $sTrailingText <> "" Then
        RenderOutGameUi_DrawText($hGraphics, $sTrailingText, $iCurX, $iY - $MISSION_END_VALUE_RAISE, 10, $MISSION_END_TEXT_COLOR, False, 320, 16)
    EndIf
EndFunc

Func MissionEnd_LayoutPerfectBlock($hGraphics, $iX, $iY, $iW, $bDraw)
    Local $mPerfect[]
    $mPerfect["n"] = $g_iMissionEndRemainingTurns
    Local $sLine = L10n_Get("MissionEnd_PerfectIntro", $mPerfect)
    Local $iLineH = MissionEnd_GetBlockTextHeight($hGraphics, $sLine, $iW, $MISSION_END_PERFECT_TEXT_H)
    Local $iIconY = $iY + 22 + $iLineH + 4
    If Not $bDraw Then Return $iIconY + 40 - $iY

    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_PerfectTitle"), $iX, $iY, 13, $MISSION_END_TITLE_COLOR, True, $iW, 20)
    RenderOutGameUi_DrawText($hGraphics, $sLine, $iX, $iY + 22, 10, $MISSION_END_TEXT_COLOR, False, $iW, $iLineH)
    MissionEnd_DrawIconValueIcon($hGraphics, $iX, $iIconY, _
            $ASSET_WWW_POINT, String($g_iMissionEndPerfectXpBonus), $ASSET_WWW_ICON_SMALL_XP, L10n_Get("MissionEnd_XpBonusLabel"))

    MissionEnd_DrawIconValueIcon($hGraphics, $iX, $iIconY + 20, _
            $ASSET_WWW_POINT, String($g_iMissionEndPerfectCoinBonus), $ASSET_WWW_COIN, L10n_Get("MissionEnd_CoinReductionLabel"))

    Return $iIconY + 40 - $iY
EndFunc

Func MissionEnd_LayoutGameOverBlock($hGraphics, $iX, $iY, $iW, $bDraw)
    Local $sLine = L10n_Get("MissionEnd_GameOverText")
    Local $iLineH = MissionEnd_GetBlockTextHeight($hGraphics, $sLine, $iW, $MISSION_END_GAMEOVER_TEXT_H)
    If $bDraw Then
        RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_GameOverTitle"), $iX, $iY, 13, $MISSION_END_TITLE_COLOR, True, $iW, 20)
        RenderOutGameUi_DrawText($hGraphics, $sLine, $iX, $iY + 22, 10, $MISSION_END_TEXT_COLOR, False, $iW, $iLineH)
    EndIf

    Return 22 + $iLineH
EndFunc

; Jauge pleine animee par-dessus le calque du bilan (issue #1365) : bloc dans la
; colonne agrandie par le zoom de la fenetre, ecran non defilant.
Func MissionEnd_DrawXpBarFx($hGraphics)
    If Not $g_bMissionEndXpBlockShown Then
        Return
    EndIf
    RenderOutGameUi_DrawXpBarFx($hGraphics, $g_iMissionEndXpTopX, $g_iMissionEndXpTopY, $OUT_UI_LEFT_W, 0, True)
EndFunc

Func MissionEnd_DrawExperienceBlock($hGraphics, $iX, $iY, $iW)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_Experience"), $iX, $iY, 13, $MISSION_END_TEXT_COLOR, True, $iW, 20)

    ; Enregistre la zone de survol de la barre d'XP : permet d'afficher la popup
    ; d'experience au survol sur l'ecran de bilan (issue #349). Largeur fixe
    ; $OUT_UI_LEFT_W pour que le bloc soit identique a celui affiche en cours et
    ; Chez soi (et non etire sur la largeur de la colonne du milieu) (issue #589).
    RenderOutGameUi_DrawTopStatusAt($hGraphics, $iX, $iY + 22, $OUT_UI_LEFT_W, True)
    $g_bMissionEndXpBlockShown = True
    $g_iMissionEndXpTopX = $iX
    $g_iMissionEndXpTopY = $iY + 22

    Local $iTotalXp = Int($g_tScene[$SCENE_PROF_XP_EARNED_IN_CLASS]) + Int($g_iMissionEndPerfectXpBonus)
    Local $iLineY = $iY + 22 + 56
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_YouGain"), $iX, $iLineY, 10, $MISSION_END_TEXT_COLOR, False, 85, 16)
    Local $iValueX = $iX + 85
    Local $sValue = String($iTotalXp)
    RenderOutGameUi_DrawText($hGraphics, $sValue, $iValueX, $iLineY, 11, $MISSION_END_TITLE_COLOR, True, 40, 16)
    ; Icone collee juste apres la valeur (largeur mesuree), pas a une position fixe (issue #589).
    Local $iIconX = $iValueX + RenderOutGameUi_MeasureTextWidth($hGraphics, $sValue, 11, True) + 4
    If $g_aAssets[$ASSET_WWW_ICON_SMALL_XP] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_SMALL_XP, $iIconX, $iLineY + 3, 1)
    EndIf

EndFunc

Func MissionEnd_DrawBudgetBlock($hGraphics, $iX, $iY, $iW)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_Budget"), $iX, $iY, 13, $MISSION_END_TEXT_COLOR, True, $iW, 20)

    Local $iLineY = $iY + 22
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_YouGain"), $iX, $iLineY, 10, $MISSION_END_TEXT_COLOR, False, 85, 16)
    Local $iValueX = $iX + 85
    Local $sValue = String($g_iMissionEndBudgetGain)
    RenderOutGameUi_DrawText($hGraphics, $sValue, $iValueX, $iLineY, 11, $MISSION_END_TITLE_COLOR, True, 40, 16)
    ; Icone collee juste apres la valeur (largeur mesuree), pas a une position fixe (issue #589).
    Local $iIconX = $iValueX + RenderOutGameUi_MeasureTextWidth($hGraphics, $sValue, 11, True) + 4
    If $g_aAssets[$ASSET_WWW_COIN] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_COIN, $iIconX, $iLineY + 1, 1)
    EndIf
EndFunc

Func MissionEnd_LayoutConfiscatedBlock($hGraphics, $iX, $iY, $iW, $bDraw)
    If $bDraw Then RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_ConfiscatedItems"), $iX, $iY, 13, $MISSION_END_TEXT_COLOR, True, $iW, 20)

    Local $iContentY = $iY + 22
    If $bDraw Then
        $g_aMissionEndCraftedRects[$MISSION_END_CRAFTED_SLOT_CONFISCATED][2] = 0
        $g_aMissionEndCraftedRects[$MISSION_END_CRAFTED_SLOT_CONFISCATED][3] = 0
    EndIf
    Local $hImage = ($g_iMissionEndConfiscatedItemId >= 0) ? CollectionItems_GetImageById($g_iMissionEndConfiscatedItemId) : 0
    If $hImage = 0 Then
        If Not $bDraw Then Return 42
        $g_iMissionEndConfiscatedRectW = 0
        $g_iMissionEndConfiscatedRectH = 0
        RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_NoConfiscatedItems"), $iX, $iContentY, 10, $MISSION_END_TEXT_COLOR, False, $iW, 16)
        Return 42
    EndIf

    ; Les images d'objets n'ont pas toutes la meme taille : le badge de points se
    ; place sous celle-ci et la hauteur rendue au panneau suit (US #781).
    Local $iImageW = _GDIPlus_ImageGetWidth($hImage)
    Local $iImageH = _GDIPlus_ImageGetHeight($hImage)
    Local $iBadgeY = $iContentY + $iImageH + $MISSION_END_CONFISCATED_GAP
    If $bDraw Then
        Render_DrawImageWithAlphaToGraphics($hGraphics, $hImage, $iX, $iContentY, $iImageW, $iImageH)
        ; Zone de survol de l'image : popup nom / description / prochain assistant.
        $g_iMissionEndConfiscatedRectX = $iX
        $g_iMissionEndConfiscatedRectY = $iContentY
        $g_iMissionEndConfiscatedRectW = $iImageW
        $g_iMissionEndConfiscatedRectH = $iImageH
        MissionEnd_DrawConfiscatedPointsBadge($hGraphics, $iX, $iBadgeY, $g_iMissionEndConfiscatedPoints)
    EndIf
    Local $iBottomY = $iBadgeY + $MISSION_END_CONFISCATED_BADGE_H

    ; Objet assemble complete par cette confiscation (issue #1401).
    If $g_iMissionEndCraftedItemId >= 0 Then
        $iBottomY += $MISSION_END_CRAFTED_GAP
        $iBottomY += MissionEnd_DrawCraftedLine($hGraphics, $g_iMissionEndCraftedItemId, $iX, $iBottomY, $iW, _
                $MISSION_END_CRAFTED_SLOT_CONFISCATED, $bDraw)
    EndIf

    Return $iBottomY - $iY
EndFunc

; Ligne « Vous avez assemble <nom> <image> » sous un objet gagne qui a complete
; l'objet assemble $iItemId (issue #1401) : libelle, nom en gras de la couleur
; des valeurs, puis l'image a taille reelle, centree sur le nom, survolable
; (emplacement $iSlot de $g_aMissionEndCraftedRects, issue #1405). Si le tout
; deborde de $iW, le nom et l'image passent a la ligne sous le libelle. Renvoie
; la hauteur occupee ; $bDraw a False ne fait que la mesurer.
Func MissionEnd_DrawCraftedLine($hGraphics, $iItemId, $iX, $iY, $iW, $iSlot, $bDraw = True)
    Local $sPrefix = L10n_Get("MissionEnd_Crafted") & " "
    Local $sName = CollectionItems_GetNameById($iItemId)
    Local $hImage = CollectionItems_GetImageById($iItemId)
    Local $iImageW = 0, $iImageH = 0
    If $hImage <> 0 Then
        $iImageW = _GDIPlus_ImageGetWidth($hImage)
        $iImageH = _GDIPlus_ImageGetHeight($hImage)
    EndIf
    Local $iPrefixW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sPrefix, 10, False)
    Local $iNameW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sName, 10, True)
    Local $iTailW = $iNameW
    If $hImage <> 0 Then $iTailW += $MISSION_END_CRAFTED_IMAGE_GAP + $iImageW

    ; Rangee du nom et de l'image : a la suite du libelle, ou dessous s'il n'y a
    ; pas la place.
    Local $bWrap = ($iPrefixW + $iTailW > $iW)
    Local $iRowY = $iY
    Local $iNameX = $iX + $iPrefixW
    If $bWrap Then
        $iRowY = $iY + $MISSION_END_CRAFTED_TEXT_H
        $iNameX = $iX
    EndIf
    Local $iRowH = ($iImageH > $MISSION_END_CRAFTED_TEXT_H) ? $iImageH : $MISSION_END_CRAFTED_TEXT_H
    If Not $bDraw Then Return $iRowY - $iY + $iRowH
    Local $iTextY = $iRowY + Int(($iRowH - $MISSION_END_CRAFTED_TEXT_H) / 2)
    Local $iPrefixY = $bWrap ? $iY : $iTextY

    RenderOutGameUi_DrawText($hGraphics, $sPrefix, $iX, $iPrefixY, 10, $MISSION_END_TEXT_COLOR, False, $iW, $MISSION_END_CRAFTED_TEXT_H)
    RenderOutGameUi_DrawText($hGraphics, $sName, $iNameX, $iTextY, 10, $MISSION_END_TITLE_COLOR, True, $iW, $MISSION_END_CRAFTED_TEXT_H)
    If $hImage <> 0 Then
        Local $iImageX = $iNameX + $iNameW + $MISSION_END_CRAFTED_IMAGE_GAP
        Local $iImageY = $iRowY + Int(($iRowH - $iImageH) / 2)
        Render_DrawImageWithAlphaToGraphics($hGraphics, $hImage, $iImageX, $iImageY, $iImageW, $iImageH)
        If $iSlot >= 0 And $iSlot < UBound($g_aMissionEndCraftedRects) Then
            $g_aMissionEndCraftedRects[$iSlot][0] = $iImageX
            $g_aMissionEndCraftedRects[$iSlot][1] = $iImageY
            $g_aMissionEndCraftedRects[$iSlot][2] = $iImageW
            $g_aMissionEndCraftedRects[$iSlot][3] = $iImageH
            $g_aMissionEndCraftedRects[$iSlot][4] = Int($iItemId)
        EndIf
    EndIf
    Return $iRowY - $iY + $iRowH
EndFunc

; Plus aucune image d'objet assemble survolable.
Func MissionEnd_ClearCraftedRects()
    For $i = 0 To UBound($g_aMissionEndCraftedRects) - 1
        $g_aMissionEndCraftedRects[$i][2] = 0
        $g_aMissionEndCraftedRects[$i][3] = 0
    Next
EndFunc

; Emplacement dont l'image d'objet assemble est survolee, -1 sinon.
Func MissionEnd_GetHoveredCrafted($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aMissionEndCraftedRects) - 1
        If $g_aMissionEndCraftedRects[$i][2] <= 0 Then ContinueLoop
        If HitTest_PointInRect($iMouseX, $iMouseY, $g_aMissionEndCraftedRects[$i][0], $g_aMissionEndCraftedRects[$i][1], _
                $g_aMissionEndCraftedRects[$i][0] + $g_aMissionEndCraftedRects[$i][2], _
                $g_aMissionEndCraftedRects[$i][1] + $g_aMissionEndCraftedRects[$i][3]) Then Return $i
    Next
    Return -1
EndFunc

; Popup de l'objet assemble survole : nom et description, comme dans l'onglet
; collection de Chez soi (MissionEnd_BuildItemTipText), meme cache de bitmap.
; Meme entree PopupAnim que l'objet gagne de la phase : le cache est partage, un
; fondu de sortie sous une autre entree compositerait le bitmap qu'il remplace.
Func MissionEnd_DrawCraftedPopup($hGraphics)
    Local $i = $g_iMissionEndHoveredCrafted
    If $i < 0 Or $i >= UBound($g_aMissionEndCraftedRects) Then Return
    If $g_aMissionEndCraftedRects[$i][2] <= 0 Then Return
    Local $iItem = Int($g_aMissionEndCraftedRects[$i][4])
    Local $iAnchorX = $g_aMissionEndCraftedRects[$i][0] + Int($g_aMissionEndCraftedRects[$i][2] / 2)
    Local $iAnchorY = $g_aMissionEndCraftedRects[$i][1]
    MissionEnd_EnsureConfiscatedTipCache($hGraphics, MissionEnd_BuildItemTipText($iItem, 0), $iAnchorX, $iAnchorY)
    If $g_hMissionEndConfiscatedTipBmp = 0 Then Return
    Local $sAnimId = ($i = $MISSION_END_CRAFTED_SLOT_CONFISCATED) ? "missionend_confiscated" : "missionend_bonus_item"
    PopupAnim_BlitBitmap($hGraphics, $sAnimId, $g_hMissionEndConfiscatedTipBmp, _
            $g_iMissionEndConfiscatedTipX, $g_iMissionEndConfiscatedTipY, False)
EndFunc

; Badge « +N pt » sous l'image de l'objet : rectangle plein arrondi, libelle
; blanc centre.
Func MissionEnd_DrawConfiscatedPointsBadge($hGraphics, $iX, $iY, $iPoints)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 2)
    Local $hBrush = Render_CreateSolidBrush($COLOR_CONFISCATED_BADGE_BG)
    If $hBrush <> 0 Then
        Render_FillRoundedRect($hGraphics, $iX, $iY, $MISSION_END_CONFISCATED_BADGE_W, $MISSION_END_CONFISCATED_BADGE_H, _
                $MISSION_END_CONFISCATED_BADGE_RADIUS, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
    EndIf
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)

    Local $ifontSize = 8
    Local $mPoints[]
    $mPoints["point"] = $iPoints
    $mPoints["s"] = L10n_PluralMark($iPoints)
    Local $sLabel = L10n_Get("MissionEnd_ConfiscatedPoints", $mPoints)
    ; Libelle centre dans les deux axes : la hauteur du texte est mesuree, pas
    ; supposee, pour rester centre si la police du badge change.
    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $ifontSize, True)
    Local $iTextH = RenderOutGameUi_MeasureTextHeight($hGraphics, $sLabel, $ifontSize, True)
    Local $iTextX = $iX + Int(($MISSION_END_CONFISCATED_BADGE_W - $iTextW) / 2)
    Local $iTextY = $iY + Int(($MISSION_END_CONFISCATED_BADGE_H - $iTextH) / 2)
    RenderOutGameUi_DrawText($hGraphics, $sLabel, $iTextX, $iTextY, _
            $ifontSize, $COLOR_WHITE, True, $MISSION_END_CONFISCATED_BADGE_W, $MISSION_END_CONFISCATED_BADGE_H)
EndFunc

Func MissionEnd_LayoutNextAssistantBlock($hGraphics, $iX, $iY, $iW, $bDraw)
    ; Carte blanche arrondie : le rect recu est celui du bloc ; le contenu se
    ; place a $OUT_UI_INFO_BLOCK_MARGIN px des quatre bords (issue #597).
    Local $iContentX = $iX + $OUT_UI_INFO_BLOCK_MARGIN
    Local $iContentY = $iY + $OUT_UI_INFO_BLOCK_MARGIN
    Local $iContentW = $iW - ($OUT_UI_INFO_BLOCK_MARGIN * 2)

    ; Dimensions calculees avant tout dessin : le fond de la carte doit etre
    ; rempli avant le titre et la jauge.
    Local $iIconY = $iContentY + 22
    Local $iIconW = 0
    Local $iIconH = 0
    If $g_aAssets[$ASSET_WWW_ICON_WHAT] <> 0 Then
        $iIconW = Render_GetAssetWidth($ASSET_WWW_ICON_WHAT)
        $iIconH = Render_GetAssetHeight($ASSET_WWW_ICON_WHAT)
    EndIf

    Local $iTextX = $iContentX + $iIconW + 8
    Local $iTextW = $iContentW - $iIconW - 8
    If $iTextW < 80 Then
        $iTextW = 80
    EndIf

    ; Assistant(s) debloque(s) pendant ce cours : la jauge s'affiche pleine et le
    ; texte annonce le(s) nom(s) plutot que la phrase explicative (issue #369).
    Local $aNewly = AssistantUnlock_GetNewlyUnlocked()
    Local $bJustUnlocked = (UBound($aNewly) > 0)
    Local $sText = L10n_Get("MissionEnd_AssistantHint")
    If $bJustUnlocked Then
        Local $sNames = ""
        For $i = 0 To UBound($aNewly) - 1
            If $i > 0 Then
                $sNames &= ", "
            EndIf
            $sNames &= StaffRoom_GetAssistantNameByRosterIndex(Int($aNewly[$i]))
        Next
        Local $mNames[]
        $mNames["names"] = $sNames
        $sText = L10n_Get("MissionEnd_NewAssistantUnlocked", $mNames)
    EndIf

    ; La carte grandit avec le texte quand il est plus haut que l'icone.
    Local $iTextH = MissionEnd_MeasureWrappedTextHeight($hGraphics, $sText, $iTextW, 9)
    If $iTextH < $iIconH Then $iTextH = $iIconH
    Local $iContentH = 22 + $iTextH
    If $iContentH < 64 Then
        $iContentH = 64
    EndIf
    Local $iBlockH = $iContentH + ($OUT_UI_INFO_BLOCK_MARGIN * 2)

    If Not $bDraw Then Return $iBlockH

    RenderOutGameUi_DrawInfoBlockBg($hGraphics, $iX, $iY, $iW, $iBlockH, $COLOR_WHITE)

    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_NextAssistant"), $iContentX, $iContentY, 13, $MISSION_END_TITLE_COLOR, True, $iContentW, 20)

    If $g_aAssets[$ASSET_WWW_ICON_WHAT] <> 0 Then
        ; Jauge de progression : icone « vide » en fond, puis portion gauche de
        ; l'icone « pleine » selon l'avancement vers le prochain palier (issue #369).
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_WHAT, $iContentX, $iIconY, 1)
        If $g_aAssets[$ASSET_WWW_ICON_WHAT_FULL] <> 0 Then
            ; Un palier vient d'etre franchi : on force l'icone pleine en entier.
            Local $fProgress = ($bJustUnlocked ? 1.0 : AssistantUnlock_GetNextUnlockProgress())
            Render_DrawAssetClippedLeftToGraphics($hGraphics, $ASSET_WWW_ICON_WHAT_FULL, $iContentX, $iIconY, $fProgress)
        EndIf
    EndIf

    ; Enregistre la zone de survol de l'icone pour la popup « Prochain assistant ».
    $g_iMissionEndAssistantRectX = $iContentX
    $g_iMissionEndAssistantRectY = $iIconY
    $g_iMissionEndAssistantRectW = $iIconW
    $g_iMissionEndAssistantRectH = $iIconH

    RenderOutGameUi_DrawText($hGraphics, $sText, _
            $iTextX, $iIconY, 9, $MISSION_END_TEXT_COLOR, False, $iTextW, $iTextH)

    ; Zone de survol du bloc entier (carte complete) pour la popup explicative ;
    ; l'icone WHAT conserve sa propre popup (points restants, issue #425/#369).
    $g_iMissionEndAssistantBlockX = $iX
    $g_iMissionEndAssistantBlockY = $iY
    $g_iMissionEndAssistantBlockW = $iW
    $g_iMissionEndAssistantBlockH = $iBlockH

    Return $iBlockH
EndFunc

Func MissionEnd_DrawRightPanel($hGraphics, $iX, $iY, $iW, $iH)
    Local $iCurY = $iY
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("MissionEnd_ObjectiveOngoing"), $iX, $iCurY, 13, $MISSION_END_TITLE_COLOR, True, $iW, 20)
    $iCurY += 24

    Local $iListW = $iW - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    RenderOutGameUi_DrawMissionBox($hGraphics, $iX, $iCurY, $iListW, $OUT_UI_MISSION_BOX_SLOT_MISSION_END)

    ; Objectif rempli : tampon vert a droite du cadre « Objectif en cours ».
    If Mission_IsObjectiveReached() And $g_aAssets[$ASSET_WWW_GREEN_TICK_BIG] <> 0 Then
        Local $iTickW = Render_GetAssetWidth($ASSET_WWW_GREEN_TICK_BIG)
        Local $iTickH = Render_GetAssetHeight($ASSET_WWW_GREEN_TICK_BIG)
        Local $iTickX = $iX + $iListW - $iTickW - 6
        Local $iTickY = $iCurY + Int(($OUT_UI_MISSION_BOX_H - $iTickH) / 2)
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_GREEN_TICK_BIG, $iTickX, $iTickY, 1)
    EndIf
    $iCurY += $OUT_UI_MISSION_BOX_H + $OUT_UI_MISSION_BOX_BOTTOM_GAP

    ; Objectifs bonus des eleves recus (issue #1187) : leurs cadres, comme dans le
    ; panneau de gauche, sous l'objectif principal ; la liste descend d'autant.
    For $i = 0 To BonusStudent_GetSlotCount() - 1
        RenderOutGameUi_DrawFilledBonusFrame($hGraphics, $iX, $iCurY, $iListW, $i)
        $iCurY += $OUT_UI_BONUS_BOX_H + 10
    Next

    Local $iListBottom = $iY + $iH
    Local $iAvailableListH = $iListBottom - $iCurY
    If $iAvailableListH < 60 Then
        Return
    EndIf

    ; Tableau Prenom / Note partage avec l'ecran recapitulatif (affichage des
    ; notes identique partout) ; pas de titre interne sur le bilan.
    RenderOutGameUi_DrawClassResultsBox($hGraphics, $iX, $iCurY, $iListW, $iAvailableListH, "")
EndFunc

Func MissionEnd_DrawContinueButton($hGraphics)
    ; Objectif rempli : on valide la mission ; sinon on poursuit le cours.
    Local $sLabel = L10n_Get("MissionEnd_Continue")
    If Mission_IsObjectiveReached() Then
        $sLabel = L10n_Get("MissionEnd_ValidateMission")
    EndIf
    Local $iButtonW = RenderOutGameUi_MeasureButtonWidth($hGraphics, $sLabel, 12, True)
    MissionEnd_DrawContinueButtonAt($hGraphics, $sLabel, $OUT_UI_PAPER_X + $OUT_UI_PAPER_W - $OUT_UI_PAPER_PAD_X - $iButtonW, $iButtonW)
EndFunc

; Bouton Continuer / Valider en ($iX, bas de la feuille), coordonnees de base. Il
; est dans la partie agrandie par le zoom de la fenetre (issue #1340) : dessine
; en x1 dans un calque etire, son rect de clic passe en coordonnees ecran.
Func MissionEnd_DrawContinueButtonAt($hGraphics, $sLabel, $iX, $iW)
    Local $iY = $OUT_UI_PAPER_Y + $OUT_UI_PAPER_H + $g_iMissionEndBilanExtraH - $OUT_UI_PAPER_BOTTOM_PAD - $MISSION_END_BUTTON_H
    Local $iH = $MISSION_END_BUTTON_H
    Local $bHovered = ZoomedPage_IsBaseRectHoveredNow($iX, $iY, $iW, $iH)

    Local $hZone = ZoomedPage_BeginZone($hGraphics, $iY - 2, $iY + $iH + 2)
    RenderOutGameUi_DrawButtonRect($hZone, $sLabel, $iX, $iY, $iW, $iH, 12, True, $bHovered)
    ZoomedPage_EndZone($hGraphics)

    ZoomedPage_ScaleRect($iX, $iY, $iW, $iH)
    $g_iMissionEndContinueX = $iX
    $g_iMissionEndContinueY = $iY
    $g_iMissionEndContinueW = $iW
    $g_iMissionEndContinueH = $iH
EndFunc

; Bouton Continuer / Valider dessine hors du calque en cache, par-dessus le blit
; (issue #599, patron du survol hors cache #563) : sa couleur de survol change
; chaque frame sans reconstruire la page, et son rect de clic reste a jour.
Func MissionEnd_DrawContinueButtonOverlay($hGraphics)
    If Not $g_bMissionEndSequence Or $hGraphics = 0 Then
        Return
    EndIf
    If $g_iMissionEndPhase = $MISSION_END_PHASE_RECAP Then
        MissionEnd_DrawRecapContinueButton($hGraphics)
    Else
        MissionEnd_DrawContinueButton($hGraphics)
    EndIf
EndFunc

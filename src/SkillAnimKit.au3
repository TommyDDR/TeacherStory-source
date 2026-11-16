#include-once

; Boite a outils partagee par les modules d'animation de skill (US #978).
;
; POURQUOI : les 34 modules *Anim.au3 ont ete ecrits par copie les uns des
; autres. Le meme test d'appartenance au skill y figurait 33 fois a l'identique,
; la meme recherche du nom de l'eleve cible 5 fois, la meme cinematique "James
; s'avance, joue son effet, revient au tableau" 8 fois. Ce module tient la
; mecanique commune ; chaque module d'animation ne garde que ce qui lui est
; propre (ses ids de skill, ses reglages, ses effets).
;
; PLACE DANS main.au3 : inclus en zone 3, juste avant le bloc des *Anim.au3 --
; ses fonctions doivent exister avant que ceux-ci ne s'en servent (l'ordre de
; parse est indifferent pour les fonctions, mais l'include reste range la ou il
; se lit).

;--- Appartenance au skill --------------------------------------------------

; Vrai si $iSkillId figure dans la liste d'ids d'un module d'animation.
;
; Les deux Int() ne sont pas decoratifs : un id de skill circule tantot en
; entier, tantot en chaine dans ce codebase (retours de DB), et "12" = 12 est
; faux en comparaison AutoIt stricte de types mixtes selon la provenance.
;
; ByRef : le tableau n'est jamais modifie, mais le passer par valeur le
; recopierait a chaque appel -- et cette fonction est appelee en boucle sur les
; 34 modules a chaque lancement de skill.
Func SkillAnim_IsSkillInList(ByRef $aSkillIds, $iSkillId)
    For $i = 0 To UBound($aSkillIds) - 1
        If Int($aSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

;--- Cible de la replique ---------------------------------------------------

; Prenom de l'eleve vise, pour le placeholder d'une replique de James
; (::name:: de [T_ComeOn], ::word:: de [T_Exclamation]...).
;
; Chaine vide hors bornes plutot qu'une erreur : un skill peut etre lance sans
; cible (index -1), et la replique se contente alors de perdre son prenom.
Func SkillAnim_GetTargetName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return ""
    Return Render_GetStudentFirstName($iStudent)
EndFunc

;--- Gabarits de cinematique ------------------------------------------------

; Nombre de steps de la queue commune posee par SkillAnim_FillTailSteps.
Global Const $SKILLANIM_TAIL_STEPS = 5

; La cinematique nue : James va au node ATTACK, se tourne, applique l'effet,
; attend que les animations declenchees soient finies, puis revient au tableau.
;
; C'est la mise en scene des skills qui n'ont RIEN a jouer eux-memes -- l'effet
; se voit ailleurs (un etat pose sur les eleves, une valeur qui monte). Les
; modules qui ont un geste a montrer ecrivent leur propre tableau et ne se
; servent que de SkillAnim_FillTailSteps pour la queue.
;
; Le MOVE_NODE de l'aller est bloquant, comme tout step de deplacement :
; l'effet ne tombe donc pas pendant le trajet, mais bien une fois James plante
; au node ATTACK.
;
; Le step FACE est garde meme quand $bFlipX vaut toujours 0 : l'orientation par
; defaut est ainsi posee explicitement plutot que subie.
Func SkillAnim_BuildPlainCutscene($bFlipX)
    Local $aSteps[6][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; La meme, avec une pause de $iHoldMs entre l'application de l'effet et le
; retour au tableau : James reste plante le temps que l'effet se voie.
;
; Ce delai n'est PAS $ATTACK_FX_TO_LOSS_MS -- celui-la separe un Fx de la perte
; de PV qu'il annonce. Ici il n'y a pas de perte, seulement une pose tenue,
; d'ou une duree propre a chaque module.
Func SkillAnim_BuildPlainHoldCutscene($bFlipX, $iHoldMs)
    Local $aSteps[7][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $iHoldMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; La queue commune aux 17 mises en scene qui jouent d'abord un geste : le temps
; que le Fx atteigne l'eleve, l'application de l'effet, l'attente des animations
; qu'elle declenche, le retour au tableau, la fin.
;
; ELLE N'EST PAS CELLE DE SkillAnim_BuildPlainCutscene : le $TCS_WAIT
; $ATTACK_FX_TO_LOSS_MS d'ouverture n'a de sens que derriere un Fx a l'ecran.
; Les deux gabarits sont donc distincts, l'un n'est pas un sur-ensemble de
; l'autre.
;
; Le module declare son tableau a sa taille FINALE et n'en ecrit que les steps
; qui lui sont propres ; les 5 dernieres lignes, laissees a zero, sont remplies
; ici. Aucun index n'est a passer : la queue se termine par $TCS_END, elle est
; donc toujours en fin de tableau.
Func SkillAnim_FillTailSteps(ByRef $aSteps)
    Local $iRow = UBound($aSteps) - $SKILLANIM_TAIL_STEPS

    SkillAnim_SetStep($aSteps, $iRow, $TCS_WAIT, $ATTACK_FX_TO_LOSS_MS)
    SkillAnim_SetStep($aSteps, $iRow + 1, $TCS_CALL, "SkillCast_ApplyPending")
    SkillAnim_SetStep($aSteps, $iRow + 2, $TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", _
            $SKILL_CAST_WAIT_TIMEOUT_MS)
    SkillAnim_SetStep($aSteps, $iRow + 3, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD)
    SkillAnim_SetStep($aSteps, $iRow + 4, $TCS_END)
EndFunc

; Ecrit une ligne de step, LES HUIT COLONNES.
;
; Les colonnes non fournies sont remises a 0 et non laissees telles quelles : une
; ligne de tableau qu'aucun litteral n'a initialisee contient "" (chaine vide),
; la ou le litteral d'origine posait 0. Les deux ne se valent pas partout dans
; le moteur de cinematique.
Func SkillAnim_SetStep(ByRef $aSteps, $iRow, $iType, $vArg1 = 0, $vArg2 = 0, $vArg3 = 0, $vArg4 = 0, _
        $vArg5 = 0, $vArg6 = 0, $vArg7 = 0)
    $aSteps[$iRow][0] = $iType
    $aSteps[$iRow][1] = $vArg1
    $aSteps[$iRow][2] = $vArg2
    $aSteps[$iRow][3] = $vArg3
    $aSteps[$iRow][4] = $vArg4
    $aSteps[$iRow][5] = $vArg5
    $aSteps[$iRow][6] = $vArg6
    $aSteps[$iRow][7] = $vArg7
EndFunc

;--- Effets partages --------------------------------------------------------

; L'anneau psy sur la tete de James, avec son son (Explication apaisante et
; Hypnotisme, qui ne different que par la teinte et le SFX).
;
; L'emetteur attend la TETE de James et pose lui-meme le decalage vers la droite
; ($CFG_PSYTEACH_OFFSET_X/_Y, cf. Fx_PsyAttackTeacher). James retourne regarde de
; l'AUTRE cote : on recule alors l'ancre de deux fois cet offset pour que le
; decalage interne la ramene a la meme distance, a gauche de sa tete.
Func SkillAnim_PlayPsyOnTeacherHead($iColor, $sSfx)
    If Not Scene_IsSchool() Then Return

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iHeadX -= (2 * $CFG_PSYTEACH_OFFSET_X)

    Gfx_PlayAtWorld($TCS_GFX_PSY_TEACHER, $iHeadX, $iHeadY, 0, $iColor)
    Sound_PlaySfx($sSfx)
EndFunc

;============================================================================
; Vagues de sauts (« Exercice », « Sonnerie », « Punition generale »)
;
; Une vague fait sauter PLUSIEURS eleves, chacun a son heure : les departs sont
; tires dans une fenetre, plusieurs tables sont donc hors du cache de composite
; en meme temps. Deux calculs sont communs aux trois modules -- la repartition
; des sauteurs sur les tables, et la progression du saut d'une table donnee.
;
; L'HORLOGE ET L'ETAT RESTENT CHEZ CHAQUE MODULE : leurs vagues ne demarrent ni
; ne s'arretent aux memes conditions (une phase pour « Punition generale », un
; drapeau pour les deux autres), et « Exercice » enchaine sur une pose d'ecriture
; qui survit a la cinematique. Ce qui est partage, c'est le calcul, pas la vague.
;============================================================================

; Repartit les sauteurs sur les tables : $aSlots[table] = rang de l'eleve DANS LA
; VAGUE (l'index qui sert a lire son heure de depart), -1 si la table ne saute
; pas. Une table portant deux eleves de la vague garde le dernier -- elle ne peut
; sauter qu'une fois, et les deux occupants montent ensemble de toute facon.
;
; $bSeatedOnly : « Sonnerie » est la seule vague a embarquer les eleves qui ne
; sont pas assis a leur table (les battus, avachis dessus) -- le dessin direct
; sait deja les rendre.
Func SkillAnim_WaveBuildSlots(ByRef $aSlots, ByRef $aStudents, $bSeatedOnly = True)
    Local $iTables = UBound($g_aTables)
    ReDim $aSlots[$iTables]
    For $i = 0 To $iTables - 1
        $aSlots[$i] = -1
    Next

    For $i = 0 To UBound($aStudents) - 1
        Local $iStudent = Int($aStudents[$i])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        If $bSeatedOnly And Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then ContinueLoop

        Local $iTable = Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
                Int($g_aStudents[$iStudent][$STUDENT_COL]))
        If $iTable < 0 Or $iTable >= $iTables Then ContinueLoop
        $aSlots[$iTable] = $i
    Next
EndFunc

; Progression du saut de cette table, dans [0, 1[ -- ou -1 quand elle ne saute
; pas (pas de sauteur, pas encore parti, deja retombe). L'appelant a deja verifie
; que sa vague est armee.
;
; $fWaveMs est l'horloge de la vague et $aStartMs[rang] l'heure de depart de
; chaque sauteur, comptee depuis ce meme zero.
Func SkillAnim_WaveGetProgress(ByRef $aSlots, ByRef $aStartMs, $fWaveMs, $iHopMs, $iTableIndex)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($aSlots) Then Return -1

    Local $iSlot = Int($aSlots[$iTableIndex])
    If $iSlot < 0 Then Return -1

    Local $fElapsed = $fWaveMs - Int($aStartMs[$iSlot])
    If $fElapsed < 0 Or $fElapsed >= $iHopMs Then Return -1
    Return ($fElapsed / $iHopMs)
EndFunc

;============================================================================
; Registre des modules d'animation de skill
;
; Colonnes et globals : cf. l'en-tete de main.au3 ($SKILLMOD_*). Ce fichier
; tient l'enregistrement et les six dispatchers qui ont remplace les six listes
; de noms de modules.
;
; AJOUTER UNE ANIMATION = une ligne dans SkillAnim_RegisterAll(). Rien d'autre.
;============================================================================

Global $g_bSkillAnimRegistered = False

; Enregistrement paresseux, au premier usage : evite un point d'init a ne pas
; oublier au demarrage (meme choix que StreetActor_EnsureConfigured, #980). Les
; appels de fonctions, eux, ignorent l'ordre de parse.
Func SkillAnim_EnsureRegistered()
    If $g_bSkillAnimRegistered Then Return
    $g_bSkillAnimRegistered = True
    SkillAnim_RegisterAll()
EndFunc

; Declare un module et les hooks qu'il implemente. Les hooks sont des NOMS de
; fonction ; une chaine vide veut dire « pas de hook ».
;
; $aSkillIds est la liste d'ids que le module met en scene ; elle alimente la
; table id -> proprietaire lue au lancement d'un skill. Tableau vide pour un
; module qui reconnait ses skills autrement (PetSelect, sur la cle logique).
Func SkillAnim_RegisterModule($sPrefix, ByRef $aSkillIds, $sReset = "", $sBusy = "", $sNewCourse = "", _
        $sUpdate = "", $sUpdateAlways = "", $sHopTest = "", $sHopOffsetY = "", $sMoveXy = "", _
        $sMoveActive = "", $sResetTeacher = "")
    Local $iRow = UBound($g_aSkillAnimModules)
    ReDim $g_aSkillAnimModules[$iRow + 1][$SKILLMOD_COLS]

    $g_aSkillAnimModules[$iRow][$SKILLMOD_PREFIX] = $sPrefix
    $g_aSkillAnimModules[$iRow][$SKILLMOD_RESET_TEACHER] = $sResetTeacher
    $g_aSkillAnimModules[$iRow][$SKILLMOD_RESET] = $sReset
    $g_aSkillAnimModules[$iRow][$SKILLMOD_BUSY] = $sBusy
    $g_aSkillAnimModules[$iRow][$SKILLMOD_NEWCOURSE] = $sNewCourse
    $g_aSkillAnimModules[$iRow][$SKILLMOD_UPDATE] = $sUpdate
    $g_aSkillAnimModules[$iRow][$SKILLMOD_UPDATE_ALWAYS] = $sUpdateAlways
    $g_aSkillAnimModules[$iRow][$SKILLMOD_HOP_TEST] = $sHopTest
    $g_aSkillAnimModules[$iRow][$SKILLMOD_HOP_OFFSET_Y] = $sHopOffsetY
    $g_aSkillAnimModules[$iRow][$SKILLMOD_MOVE_XY] = $sMoveXy
    $g_aSkillAnimModules[$iRow][$SKILLMOD_MOVE_ACTIVE] = $sMoveActive

    If $sHopTest <> "" Or $sMoveXy <> "" Then
        Local $iMoveRow = UBound($g_aSkillAnimMovers)
        ReDim $g_aSkillAnimMovers[$iMoveRow + 1][$SKILLMOVE_COLS]
        $g_aSkillAnimMovers[$iMoveRow][$SKILLMOVE_HOP_TEST] = $sHopTest
        $g_aSkillAnimMovers[$iMoveRow][$SKILLMOVE_HOP_OFFSET_Y] = $sHopOffsetY
        $g_aSkillAnimMovers[$iMoveRow][$SKILLMOVE_XY] = $sMoveXy
        ; Hook de prefiltre (issue #1032). Un mover qui n'en declare pas est
        ; considere actif a chaque frame : l'oubli coute le parcours d'avant,
        ; jamais une table figee. tests	est_skill_anim_registry.au3 le voit.
        $g_aSkillAnimMovers[$iMoveRow][$SKILLMOVE_ACTIVE] = $sMoveActive
        ReDim $g_aSkillAnimMoveActive[$iMoveRow + 1]
    EndIf

    For $i = 0 To UBound($aSkillIds) - 1
        Local $iIdRow = UBound($g_aSkillAnimIds)
        ReDim $g_aSkillAnimIds[$iIdRow + 1][$SKILLANIMID_COLS]
        $g_aSkillAnimIds[$iIdRow][$SKILLANIMID_ID] = Int($aSkillIds[$i])
        $g_aSkillAnimIds[$iIdRow][$SKILLANIMID_PREFIX] = $sPrefix
    Next
EndFunc

; Attribue une liste d'ids au module « SkillScore » (issue #1133) et retient,
; pour chacun, le nom de la fonction qui construit sa partition et l'approche de
; James avant elle ($SKS_APPROACH_*, issue #1134). Le module lui-meme est
; enregistre une seule fois par SkillAnim_RegisterModule : ses hooks ne doivent
; pas tourner une fois par partition.
Func SkillAnim_RegisterScore(ByRef $aSkillIds, $sBuilder, $iApproach = 0)
    For $i = 0 To UBound($aSkillIds) - 1
        Local $iIdRow = UBound($g_aSkillAnimIds)
        ReDim $g_aSkillAnimIds[$iIdRow + 1][$SKILLANIMID_COLS]
        $g_aSkillAnimIds[$iIdRow][$SKILLANIMID_ID] = Int($aSkillIds[$i])
        $g_aSkillAnimIds[$iIdRow][$SKILLANIMID_PREFIX] = "SkillScore"

        Local $iRow = UBound($g_aSkillScoreBuilders)
        ReDim $g_aSkillScoreBuilders[$iRow + 1][$SKILLSCORE_COLS]
        $g_aSkillScoreBuilders[$iRow][$SKILLSCORE_ID] = Int($aSkillIds[$i])
        $g_aSkillScoreBuilders[$iRow][$SKILLSCORE_BUILDER] = $sBuilder
        $g_aSkillScoreBuilders[$iRow][$SKILLSCORE_APPROACH] = Int($iApproach)
    Next
EndFunc

; Approche de James avant la partition de ce skill (0 = node ATTACK).
Func SkillAnim_FindScoreApproach($iSkillId)
    SkillAnim_EnsureRegistered()
    Local $iId = Int($iSkillId)
    For $i = 0 To UBound($g_aSkillScoreBuilders) - 1
        If $g_aSkillScoreBuilders[$i][$SKILLSCORE_ID] = $iId Then Return Int($g_aSkillScoreBuilders[$i][$SKILLSCORE_APPROACH])
    Next
    Return 0
EndFunc

; Nom de la fonction qui construit la partition de ce skill, "" si aucune.
Func SkillAnim_FindScoreBuilder($iSkillId)
    SkillAnim_EnsureRegistered()
    Local $iId = Int($iSkillId)
    For $i = 0 To UBound($g_aSkillScoreBuilders) - 1
        If $g_aSkillScoreBuilders[$i][$SKILLSCORE_ID] = $iId Then Return $g_aSkillScoreBuilders[$i][$SKILLSCORE_BUILDER]
    Next
    Return ""
EndFunc

; L'ORDRE DES LIGNES est celui du dispatch de decalage de table, le seul des six
; ou il comptait (premier module qui revendique la table, on sort). Les cinq
; autres parcours sont insensibles a l'ordre : une seule mise en scene est active
; a la fois ($g_bSkillCastActive interdit un second lancement).
;
; TOUT MOVER DECLARE SON HOOK DE PREFILTRE ($sMoveActive, issue #1032) : un test
; de phase ou de drapeau, sans parametre, qui dit si le module peut revendiquer
; une table cette frame. Sans lui le mover serait consulte pour les ~24 tables de
; chaque frame, meme au repos.
Func SkillAnim_RegisterAll()
    ; Partitions de skill de James fideles a l'original (issue #1133). Le module
    ; « SkillScore » est enregistre UNE fois, sans ids : ce sont les lignes
    ; SkillAnim_RegisterScore qui suivent qui lui attribuent les siens, une par
    ; partition. Il bouge les tables des eleves qui sautent.
    SkillAnim_RegisterModule("SkillScore", $g_aSkillAnimNoIds, _
            "SkillScore_Reset", "SkillScore_IsActive", "SkillScore_ResetForNewCourse", _
            "SkillScore_Update", "", "", "", "SkillScore_GetTableMoveOffset", _
            "SkillScore_IsTableMoveActive", "SkillScore_ResetTeacher")
    ; AJOUTER UNE PARTITION = une ligne ici (issue #1134 : toutes les mises en
    ; scene des skills de James que l'original sait jouer).
    SkillAnim_RegisterScore($g_aTeachAttackSkillIds, "SkillScore_BuildTeach")                 ; Manager.hx:6884
    SkillAnim_RegisterScore($g_aMathWhizSkillIds, "SkillScore_BuildMathBump")                ; Manager.hx:6710
    SkillAnim_RegisterScore($g_aSwapSkillIds, "SkillScore_BuildSwap")                        ; Manager.hx:6213
    SkillAnim_RegisterScore($g_aConcentrationSkillIds, "SkillScore_BuildConcentration")      ; Manager.hx:6274
    SkillAnim_RegisterScore($g_aToTheBoardSkillIds, "SkillScore_BuildToTheBoard")            ; Manager.hx:6573
    SkillAnim_RegisterScore($g_aShoutAttackSkillIds, "SkillScore_BuildShout", $SKS_APPROACH_COLUMN) ; Manager.hx:6614
    SkillAnim_RegisterScore($g_aOrderRecallSkillIds, "SkillScore_BuildOrderRecall")          ; Manager.hx:6653
    ; « Grand nettoyage » et « Grand menage » restent deux skills ; l'original
    ; leur joue la meme partition (case BigClean, OtherBigClean).
    SkillAnim_RegisterScore($g_aBigCleanupSkillIds, "SkillScore_BuildBigClean")              ; Manager.hx:6722
    SkillAnim_RegisterScore($g_aSpringCleaningSkillIds, "SkillScore_BuildBigClean")          ; Manager.hx:6722
    SkillAnim_RegisterScore($g_aThinkSkillIds, "SkillScore_BuildThink")                      ; Manager.hx:6738
    SkillAnim_RegisterScore($g_aChoosePetSkillIds, "SkillScore_BuildChoosePet")              ; Manager.hx:6755
    SkillAnim_RegisterScore($g_aVitalTransferSkillIds, "SkillScore_BuildVitalTransfer")      ; Manager.hx:6772
    SkillAnim_RegisterScore($g_aExerciseSkillIds, "SkillScore_BuildExercise")                ; Manager.hx:6782
    SkillAnim_RegisterScore($g_aDocumentarySkillIds, "SkillScore_BuildDocumentary")          ; Manager.hx:6795
    SkillAnim_RegisterScore($g_aGeneralPunishmentSkillIds, "SkillScore_BuildGeneralPunishment") ; Manager.hx:6819
    SkillAnim_RegisterScore($g_aHelpingHandSkillIds, "SkillScore_BuildHelpingHand")          ; Manager.hx:6913
    SkillAnim_RegisterScore($g_aQuestionAttackSkillIds, "SkillScore_BuildQuestion")          ; Manager.hx:7029
    SkillAnim_RegisterScore($g_aHypoGunSkillIds, "SkillScore_BuildHypoGun")                  ; Manager.hx:7175
    SkillAnim_RegisterScore($g_aSonnerieSkillIds, "SkillScore_BuildSonnerie")                ; Manager.hx:7223
    SkillAnim_RegisterScore($g_aElbowNudgeSkillIds, "SkillScore_BuildElbowNudge")            ; Manager.hx:7274
    SkillAnim_RegisterScore($g_aFlickSkillIds, "SkillScore_BuildFlick", $SKS_APPROACH_CLOSE) ; Manager.hx:7291
    SkillAnim_RegisterScore($g_aHypnosisSkillIds, "SkillScore_BuildHypnosis")                ; Manager.hx:7320
    SkillAnim_RegisterScore($g_aSoothingSkillIds, "SkillScore_BuildSoothing")                ; Manager.hx:7334
    SkillAnim_RegisterScore($g_aOldStorySkillIds, "SkillScore_BuildOldStory")                ; Manager.hx:7350
    SkillAnim_RegisterScore($g_aSacrificeSkillIds, "SkillScore_BuildSacrifice")              ; Manager.hx:7370
    SkillAnim_RegisterScore($g_aSeriousSkillIds, "SkillScore_BuildSerious", $SKS_APPROACH_CLOSE) ; Manager.hx:7400
    SkillAnim_RegisterScore($g_aTrickQuestionSkillIds, "SkillScore_BuildTrickQuestion")      ; Manager.hx:7426
    SkillAnim_RegisterScore($g_aExplanationsSkillIds, "SkillScore_BuildExplanations")        ; Manager.hx:7462
    SkillAnim_RegisterScore($g_aExclusionSkillIds, "SkillScore_BuildExclusion")              ; Manager.hx:7510
    ; Issue #1135 : les deux dernieres mises en scene de l'original, et son geste
    ; Smite, donne a « Contre attaque ».
    SkillAnim_RegisterScore($g_aExtensiveTeachSkillIds, "SkillScore_BuildExtensiveTeach")    ; Manager.hx:7306
    SkillAnim_RegisterScore($g_aToTheCornerSkillIds, "SkillScore_BuildToTheCorner")          ; Manager.hx:7257
    SkillAnim_RegisterScore($g_aCounterAttackSkillIds, "SkillScore_BuildSmite")              ; Manager.hx:6850
    ; Issue #1138 : l'invocation de l'assistant etranger.
    SkillAnim_RegisterScore($g_aForeignAssistantSkillIds, "SkillScore_BuildForeignAssistant") ; Manager.hx:7485

    ; Retours de jeu fideles a l'original (GameFeedback.au3, issue #1137) : coups,
    ; soins, defaite, XP, etats. Mis a jour dans TOUTES les scenes (l'XP s'affiche
    ; aussi hors de la classe) ; son occupation retient la fin des mises en scene
    ; de James. Pas de hook de reset : une fin de cast n'a pas a jeter les retours
    ; encore en file, seul un nouveau cours les vide.
    SkillAnim_RegisterModule("GameFeedback", $g_aSkillAnimNoIds, _
            "", "GameFeedback_IsBusy", "GameFeedback_Reset", "", "GameFeedback_Update")
    ; Scenes hors skills fideles a l'original (SceneScore.au3, issue #1138) : fin
    ; de cours, crise de nerfs, assistants, objets, allees et venues. Elles jouent
    ; sur le moteur de « SkillScore » ; ce module avance ce moteur hors de la
    ; classe (boisson chez soi, pyjama, livraison) et fait courir la poussiere de
    ; la crise de nerfs. Rien a solder : la cinematique de la scene la range.
    SkillAnim_RegisterModule("SceneScore", $g_aSkillAnimNoIds, _
            "", "", "", "SceneScore_Update", "SceneScore_UpdateAway")
    ; Sa lumiere au sol (GroundGlow.au3) : en classe seulement, et elle ne retient
    ; rien -- elle survit de loin a la defaite qui l'a posee.
    SkillAnim_RegisterModule("GroundGlow", $g_aSkillAnimNoIds, _
            "", "", "GroundGlow_Reset", "GroundGlow_Update")

    ; La pose d'ecriture de l'etat « Exercice » (ExerciseWriting.au3) : plus une
    ; mise en scene, un rendu d'etat. Mise a jour HORS du bloc "ecole" pour que le
    ; drapeau d'ecriture de chaque eleve soit rabaisse en quittant la classe.
    SkillAnim_RegisterModule("Exercise", $g_aSkillAnimNoIds, _
            "", "", "Exercise_ResetForNewCourse", "", "Exercise_Update")
    ; L'eleve « Au coin » (StudentCorner.au3, issue #1135) : comme « Exercice », un
    ; rendu d'etat. Il marche jusqu'au coin tant qu'il porte l'etat et regagne sa
    ; place quand il le perd ; mis a jour en classe seulement.
    SkillAnim_RegisterModule("StudentCorner", $g_aSkillAnimNoIds, _
            "", "", "StudentCorner_ResetForNewCourse", "StudentCorner_Update")

    ; Modules sans aucun hook : ils ne font que construire leur cinematique.
    SkillAnim_RegisterModule("WakeUp", $g_aWakeUpSkillIds)
    SkillAnim_RegisterModule("AcademicBomb", $g_aAcademicBombSkillIds)
    SkillAnim_RegisterModule("PersonalWork", $g_aPersonalWorkSkillIds)
    SkillAnim_RegisterModule("IronWill", $g_aIronWillSkillIds)
    SkillAnim_RegisterModule("Meditation", $g_aMeditationSkillIds)
    SkillAnim_RegisterModule("Valium", $g_aValiumSkillIds)
    ; En dernier par habitude seulement : la table id -> proprietaire n'a pas
    ; d'ordre, la contrainte « PlainCast teste apres tous les autres » a disparu
    ; avec la chaine de If qu'elle protegeait.
    SkillAnim_RegisterModule("PlainCast", $g_aPlainCastSkillIds)

    ; Les attaques d'ELEVES (US #1006) n'ont plus de module ici : leurs partitions
    ; sont jouees par « SkillScore » (issue #1136), dont les mouvements de table
    ; couvrent aussi les eleves qui ripostent.
EndFunc

;--- Dispatchers ------------------------------------------------------------

; Prefixe du module qui met en scene ce skill, "" si aucun.
Func SkillAnim_FindOwner($iSkillId)
    SkillAnim_EnsureRegistered()
    Local $iId = Int($iSkillId)
    For $i = 0 To UBound($g_aSkillAnimIds) - 1
        If $g_aSkillAnimIds[$i][$SKILLANIMID_ID] = $iId Then Return $g_aSkillAnimIds[$i][$SKILLANIMID_PREFIX]
    Next
    Return ""
EndFunc

; Solde toutes les mises en scene en cours. Le hook « teacher » passe avant le
; hook principal : c'est l'ordre qu'avait la liste d'origine, ou James etait
; remis d'aplomb avant les eleves.
Func SkillAnim_ResetAll()
    SkillAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aSkillAnimModules) - 1
        If $g_aSkillAnimModules[$i][$SKILLMOD_RESET_TEACHER] <> "" Then
            Call($g_aSkillAnimModules[$i][$SKILLMOD_RESET_TEACHER])
        EndIf
        If $g_aSkillAnimModules[$i][$SKILLMOD_RESET] <> "" Then
            Call($g_aSkillAnimModules[$i][$SKILLMOD_RESET])
        EndIf
    Next
EndFunc

; Vrai quand plus aucun module d'animation n'a d'eleve en l'air, de tete figee ou
; de file en cours.
Func SkillAnim_AreAllIdle()
    SkillAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aSkillAnimModules) - 1
        If $g_aSkillAnimModules[$i][$SKILLMOD_BUSY] = "" Then ContinueLoop
        If Call($g_aSkillAnimModules[$i][$SKILLMOD_BUSY]) Then Return False
    Next
    Return True
EndFunc

; Jette l'etat visuel qui visait la classe qui s'en va.
Func SkillAnim_ResetAllForNewCourse()
    SkillAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aSkillAnimModules) - 1
        If $g_aSkillAnimModules[$i][$SKILLMOD_NEWCOURSE] = "" Then ContinueLoop
        Call($g_aSkillAnimModules[$i][$SKILLMOD_NEWCOURSE])
    Next
EndFunc

; Premiere passe : les modules mis a jour dans TOUTES les scenes.
Func SkillAnim_UpdateAlways()
    SkillAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aSkillAnimModules) - 1
        If $g_aSkillAnimModules[$i][$SKILLMOD_UPDATE_ALWAYS] = "" Then ContinueLoop
        Call($g_aSkillAnimModules[$i][$SKILLMOD_UPDATE_ALWAYS])
    Next
EndFunc

; Seconde passe : les modules qui n'ont de sens qu'en classe. Appelee depuis le
; bloc Scene_IsSchool de Game_Update, a la place qu'occupait la liste d'origine.
Func SkillAnim_UpdateSchool()
    SkillAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aSkillAnimModules) - 1
        If $g_aSkillAnimModules[$i][$SKILLMOD_UPDATE] = "" Then ContinueLoop
        Call($g_aSkillAnimModules[$i][$SKILLMOD_UPDATE])
    Next
EndFunc

; Decalage a appliquer aux couches de l'eleve de cette table, en pixels ECRAN.
; Vrai (avec $g_iSkillAnimMoveDx/Dy renseignes) des qu'un module la revendique --
; MEME pour un decalage nul : le module qui repond vrai a zero le fait expres,
; pour que la table ne reparte pas au cache de composite en plein mouvement et ne
; clignote pas.
;
; Le premier module qui revendique la table gagne. Un seul peut etre actif a la
; fois, le parcours s'arrete donc de toute facon a la premiere reponse.
Func SkillAnim_GetTableMoveOffset($iTableIndex)
    SkillAnim_EnsureFrameMovers()
    $g_iSkillAnimMoveDx = 0
    $g_iSkillAnimMoveDy = 0
    ; Cas courant, aucune mise en scene en vol : on sort sans un seul Call().
    If $g_iSkillAnimMoveActiveCount = 0 Then Return False

    For $iActive = 0 To $g_iSkillAnimMoveActiveCount - 1
        Local $i = $g_aSkillAnimMoveActive[$iActive]
        Local $sMoveXy = $g_aSkillAnimMovers[$i][$SKILLMOVE_XY]
        If $sMoveXy <> "" Then
            ; Sorties par globals : Call() ne passe pas de ByRef.
            If Call($sMoveXy, $iTableIndex) Then Return True
            $g_iSkillAnimMoveDx = 0
            $g_iSkillAnimMoveDy = 0
            ContinueLoop
        EndIf

        If Not Call($g_aSkillAnimMovers[$i][$SKILLMOVE_HOP_TEST], $iTableIndex) Then ContinueLoop
        $g_iSkillAnimMoveDy = Call($g_aSkillAnimMovers[$i][$SKILLMOVE_HOP_OFFSET_Y], $iTableIndex)
        Return True
    Next
    Return False
EndFunc

; Retient, une fois par frame, les movers susceptibles de revendiquer une table
; (issue #1032) : leur hook de prefiltre ne lit qu'une phase ou un drapeau, la ou
; le test par table resout en plus l'eleve et sa table. L'ORDRE DU REGISTRE est
; conserve -- premier mover qui revendique la table, on sort.
Func SkillAnim_EnsureFrameMovers()
    SkillAnim_EnsureRegistered()
    If $g_iSkillAnimMoveActiveFrame = $g_iEngineFrameId Then Return
    $g_iSkillAnimMoveActiveFrame = $g_iEngineFrameId

    $g_iSkillAnimMoveActiveCount = 0
    For $i = 0 To UBound($g_aSkillAnimMovers) - 1
        Local $sActive = $g_aSkillAnimMovers[$i][$SKILLMOVE_ACTIVE]
        If $sActive <> "" And Not Call($sActive) Then ContinueLoop
        $g_aSkillAnimMoveActive[$g_iSkillAnimMoveActiveCount] = $i
        $g_iSkillAnimMoveActiveCount += 1
    Next
EndFunc

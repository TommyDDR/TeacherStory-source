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
; Etat de reaction des eleves, mutualise
;
; Slots et colonnes : cf. l'en-tete de main.au3 ($SKILLHOP_*). Un slot tient la
; phase courante d'un module, son horloge et l'eleve vise ; le module garde ses
; propres valeurs de phase et son propre Update.
;
; CONVENTION : la phase 0 est l'inactivite, dans tous les modules. Les slots
; naissent donc a 0 et n'ont pas de valeur d'initialisation a inventer.
;============================================================================

Global Const $SKILLHOP_PHASE_IDLE = 0

; Etat de depart : phase IDLE, aucun eleve, et une phase de saut impossible (-1)
; pour qu'un slot jamais demarre ne revendique aucune table.
Func SkillAnim_HopEnsureInit()
    If $g_bSkillHopInit Then Return
    $g_bSkillHopInit = True
    For $i = 0 To $SKILLHOP_SLOT_COUNT - 1
        $g_aSkillHop[$i][$SKILLHOP_PHASE] = $SKILLHOP_PHASE_IDLE
        $g_aSkillHop[$i][$SKILLHOP_MS] = 0
        $g_aSkillHop[$i][$SKILLHOP_STUDENT] = -1
        $g_aSkillHop[$i][$SKILLHOP_HOP_PHASE] = -1
        $g_aSkillHop[$i][$SKILLHOP_HOP_MS] = 0
        $g_aSkillHop[$i][$SKILLHOP_HOP_PX] = 0
    Next
EndFunc

Func SkillAnim_HopGetPhase($iSlot)
    SkillAnim_HopEnsureInit()
    Return $g_aSkillHop[$iSlot][$SKILLHOP_PHASE]
EndFunc

Func SkillAnim_HopGetMs($iSlot)
    SkillAnim_HopEnsureInit()
    Return $g_aSkillHop[$iSlot][$SKILLHOP_MS]
EndFunc

Func SkillAnim_HopGetStudent($iSlot)
    SkillAnim_HopEnsureInit()
    Return $g_aSkillHop[$iSlot][$SKILLHOP_STUDENT]
EndFunc

; Duree du SAUT porte par ce slot, telle que SkillAnim_HopSetCurve l'a posee. Lue
; par les modules qui soldent l'atterrissage sur l'horloge du slot plutot que dans
; le step qui a lance le saut : une mise en scene d'attaque peut rendre la main AU
; SOMMET et laisser l'eleve retomber pendant les pas suivants (US #1010).
Func SkillAnim_HopGetCurveMs($iSlot)
    SkillAnim_HopEnsureInit()
    Return $g_aSkillHop[$iSlot][$SKILLHOP_HOP_MS]
EndFunc

; Vrai tant que la reaction joue, saut ET phases qui le suivent : lu par
; SkillCast_ArePostAnimationsDone, James ne repart donc pas au tableau avant que
; l'eleve n'ait retrouve sa tete.
Func SkillAnim_HopIsActive($iSlot)
    Return (SkillAnim_HopGetPhase($iSlot) <> $SKILLHOP_PHASE_IDLE)
EndFunc

; Fait avancer l'horloge de la phase courante d'une frame. A n'appeler QU'UNE
; FOIS par frame et par slot : deux appels feraient courir la phase deux fois
; plus vite (le saut retomberait avant l'heure, hors de sa courbe).
Func SkillAnim_HopAdvance($iSlot, $fDeltaMs)
    SkillAnim_HopEnsureInit()
    $g_aSkillHop[$iSlot][$SKILLHOP_MS] += $fDeltaMs
EndFunc

; Passe a la phase suivante. L'horloge repart de zero : chaque phase mesure sa
; propre duree.
Func SkillAnim_HopSetPhase($iSlot, $iPhase)
    SkillAnim_HopEnsureInit()
    $g_aSkillHop[$iSlot][$SKILLHOP_PHASE] = $iPhase
    $g_aSkillHop[$iSlot][$SKILLHOP_MS] = 0
EndFunc

; Passe a la phase suivante SANS remettre l'horloge a zero : la nouvelle phase
; compte alors depuis le debut de la reaction et non depuis son propre debut.
; « Coup de pouce » est dans ce cas -- sa duree de reaction couvre le saut ET la
; tete surprise qui le suit, pas la tete seule.
Func SkillAnim_HopSetPhaseKeepClock($iSlot, $iPhase)
    SkillAnim_HopEnsureInit()
    $g_aSkillHop[$iSlot][$SKILLHOP_PHASE] = $iPhase
EndFunc

; Arme la reaction d'un eleve. L'appelant a deja valide l'index.
;
; $iStartPhase et $iHopPhase sont distincts : « Question vicieuse » demarre sur
; une phase d'attente et ne saute qu'au step suivant. $iHopPhase, $iHopMs et
; $iHopPx decrivent LE SAUT, et ne servent qu'a SkillAnim_HopIsHoppingTable /
; SkillAnim_HopGetTableOffsetY.
Func SkillAnim_HopBegin($iSlot, $iStudent, $iStartPhase, $iHopPhase, $iHopMs, $iHopPx)
    SkillAnim_HopSetStudent($iSlot, $iStudent)
    SkillAnim_HopSetCurve($iSlot, $iHopPhase, $iHopMs, $iHopPx)
    SkillAnim_HopSetPhase($iSlot, $iStartPhase)
EndFunc

; Les deux moities de HopBegin, pour les modules qui jouent des effets entre la
; designation de l'eleve et l'entree en phase (une volee a lancer, une bulle a
; poser) et ne peuvent donc pas tout faire d'un coup.
Func SkillAnim_HopSetStudent($iSlot, $iStudent)
    SkillAnim_HopEnsureInit()
    $g_aSkillHop[$iSlot][$SKILLHOP_STUDENT] = Int($iStudent)
EndFunc

Func SkillAnim_HopSetCurve($iSlot, $iHopPhase, $iHopMs, $iHopPx)
    SkillAnim_HopEnsureInit()
    $g_aSkillHop[$iSlot][$SKILLHOP_HOP_PHASE] = $iHopPhase
    $g_aSkillHop[$iSlot][$SKILLHOP_HOP_MS] = $iHopMs
    $g_aSkillHop[$iSlot][$SKILLHOP_HOP_PX] = $iHopPx
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas d'expression
; figee. Le module reste libre d'ajouter ce qui lui est propre autour.
Func SkillAnim_HopClear($iSlot)
    SkillAnim_HopEnsureInit()
    Local $iStudent = $g_aSkillHop[$iSlot][$SKILLHOP_STUDENT]
    If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
        Student_ClearExpression($iStudent)
    EndIf

    $g_aSkillHop[$iSlot][$SKILLHOP_STUDENT] = -1
    $g_aSkillHop[$iSlot][$SKILLHOP_PHASE] = $SKILLHOP_PHASE_IDLE
    $g_aSkillHop[$iSlot][$SKILLHOP_MS] = 0
EndFunc

; Vrai tant que la table porte l'eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps du saut seulement.
Func SkillAnim_HopIsHoppingTable($iSlot, $iTableIndex)
    If Not SkillAnim_HopIsSlotHopping($iSlot) Then Return False
    Return SkillAnim_HopIsStudentTable($iSlot, $iTableIndex)
EndFunc

; Le slot est-il DANS sa phase de saut, table mise a part ? C'est la moitie du
; test ci-dessus qui ne depend pas de la table : elle sert de hook de prefiltre
; ($SKILLMOVE_ACTIVE, issue #1032) aux modules qui sautent par slot.
Func SkillAnim_HopIsSlotHopping($iSlot)
    SkillAnim_HopEnsureInit()
    Return ($g_aSkillHop[$iSlot][$SKILLHOP_PHASE] = $g_aSkillHop[$iSlot][$SKILLHOP_HOP_PHASE])
EndFunc

; La table ou est assis l'eleve du slot, quelle que soit la phase. Un eleve
; debout (exclu, aux toilettes, au tableau) n'a pas de table : il ne sort alors
; aucun composite du cache.
Func SkillAnim_HopIsStudentTable($iSlot, $iTableIndex)
    SkillAnim_HopEnsureInit()
    If $iTableIndex < 0 Then Return False
    Local $iStudent = $g_aSkillHop[$iSlot][$SKILLHOP_STUDENT]
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return False

    Return (Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$iStudent][$STUDENT_COL])) = $iTableIndex)
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de cette
; table (0 quand elle ne saute pas). Demi-sinus, sans composante horizontale :
; l'eleve est souleve sur place. Courbe et arrondi signe : SkillHopCurve.au3
; (cf. issue #591).
Func SkillAnim_HopGetTableOffsetY($iSlot, $iTableIndex)
    If Not SkillAnim_HopIsHoppingTable($iSlot, $iTableIndex) Then Return 0

    Return SkillHop_OffsetY($g_aSkillHop[$iSlot][$SKILLHOP_MS] / $g_aSkillHop[$iSlot][$SKILLHOP_HOP_MS], _
            $g_aSkillHop[$iSlot][$SKILLHOP_HOP_PX], $WORLD_RENDER_SCALE)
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
; pour chacun, le nom de la fonction qui construit sa partition. Le module
; lui-meme est enregistre une seule fois par SkillAnim_RegisterModule : ses hooks
; ne doivent pas tourner une fois par partition.
Func SkillAnim_RegisterScore(ByRef $aSkillIds, $sBuilder)
    For $i = 0 To UBound($aSkillIds) - 1
        Local $iIdRow = UBound($g_aSkillAnimIds)
        ReDim $g_aSkillAnimIds[$iIdRow + 1][$SKILLANIMID_COLS]
        $g_aSkillAnimIds[$iIdRow][$SKILLANIMID_ID] = Int($aSkillIds[$i])
        $g_aSkillAnimIds[$iIdRow][$SKILLANIMID_PREFIX] = "SkillScore"

        Local $iRow = UBound($g_aSkillScoreBuilders)
        ReDim $g_aSkillScoreBuilders[$iRow + 1][$SKILLSCORE_COLS]
        $g_aSkillScoreBuilders[$iRow][$SKILLSCORE_ID] = Int($aSkillIds[$i])
        $g_aSkillScoreBuilders[$iRow][$SKILLSCORE_BUILDER] = $sBuilder
    Next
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
    ; AJOUTER UNE PARTITION = une ligne ici.
    SkillAnim_RegisterScore($g_aTeachAttackSkillIds, "SkillScore_BuildTeach")   ; Manager.hx:6884
    SkillAnim_RegisterScore($g_aMathWhizSkillIds, "SkillScore_BuildMathBump")  ; Manager.hx:6710

    ; Modules qui bougent une table pendant leur mise en scene.
    SkillAnim_RegisterModule("OrderRecall", $g_aOrderRecallSkillIds, _
            "OrderRecall_Reset", "OrderRecall_IsActive", "OrderRecall_ResetForNewCourse", _
            "OrderRecall_Update", "", "", "", "OrderRecall_GetTableHopOffset", _
            "OrderRecall_IsTableMoveActive", "OrderRecall_ResetTeacher")
    SkillAnim_RegisterModule("QuestionAttack", $g_aQuestionAttackSkillIds, _
            "QuestionAttack_Reset", "QuestionAttack_IsActive", "QuestionAttack_ResetForNewCourse", _
            "QuestionAttack_Update", "", "QuestionAttack_IsHoppingTable", "QuestionAttack_GetTableHopOffsetY", _
            "", "QuestionAttack_IsTableMoveActive")
    SkillAnim_RegisterModule("GeneralPunishment", $g_aGeneralPunishmentSkillIds, _
            "GeneralPunishment_Reset", "GeneralPunishment_IsActive", "GeneralPunishment_ResetForNewCourse", _
            "GeneralPunishment_Update", "", "GeneralPunishment_IsHoppingTable", _
            "GeneralPunishment_GetTableHopOffsetY", "", "GeneralPunishment_IsTableMoveActive")
    SkillAnim_RegisterModule("HelpingHand", $g_aHelpingHandSkillIds, _
            "HelpingHand_Reset", "HelpingHand_IsActive", "HelpingHand_ResetForNewCourse", _
            "HelpingHand_Update", "", "HelpingHand_IsHoppingTable", "HelpingHand_GetTableHopOffsetY", "", _
            "HelpingHand_IsTableMoveActive", "HelpingHand_ResetTeacher")
    SkillAnim_RegisterModule("Think", $g_aThinkSkillIds, _
            "Think_Reset", "Think_IsActive", "Think_ResetForNewCourse", _
            "Think_Update", "", "Think_IsHoppingTable", "Think_GetTableHopOffsetY", _
            "", "Think_IsTableMoveActive")
    ; « Exercice » : mis a jour HORS du bloc "ecole" pour que le drapeau
    ; d'ecriture de chaque eleve soit rabaisse en quittant la classe.
    SkillAnim_RegisterModule("Exercise", $g_aExerciseSkillIds, _
            "Exercise_Reset", "Exercise_IsActive", "Exercise_ResetForNewCourse", _
            "", "Exercise_Update", "Exercise_IsHoppingTable", "Exercise_GetTableHopOffsetY", _
            "", "Exercise_IsTableMoveActive")
    SkillAnim_RegisterModule("Soothing", $g_aSoothingSkillIds, _
            "Soothing_Reset", "Soothing_IsActive", "Soothing_ResetForNewCourse", _
            "Soothing_Update", "", "Soothing_IsHoppingTable", "Soothing_GetTableHopOffsetY", _
            "", "Soothing_IsTableMoveActive")
    SkillAnim_RegisterModule("Hypnosis", $g_aHypnosisSkillIds, _
            "Hypnosis_Reset", "Hypnosis_IsActive", "Hypnosis_ResetForNewCourse", _
            "Hypnosis_Update", "", "Hypnosis_IsHoppingTable", "Hypnosis_GetTableHopOffsetY", _
            "", "Hypnosis_IsTableMoveActive")
    ; « Choisir un chouchou » n'a pas de liste d'ids : il reconnait son skill sur
    ; la cle logique 'select_favorite', d'ou un tableau vide et un test qui reste
    ; explicite dans SkillCast_BuildCutscene.
    SkillAnim_RegisterModule("PetSelect", $g_aSkillAnimNoIds, _
            "PetSelect_Reset", "PetSelect_IsActive", "PetSelect_ResetForNewCourse", _
            "PetSelect_Update", "", "PetSelect_IsHoppingTable", "PetSelect_GetTableHopOffsetY", _
            "", "PetSelect_IsTableMoveActive")
    SkillAnim_RegisterModule("TrickQuestion", $g_aTrickQuestionSkillIds, _
            "TrickQuestion_Reset", "TrickQuestion_IsActive", "TrickQuestion_ResetForNewCourse", _
            "TrickQuestion_Update", "", "", "", "TrickQuestion_GetTableMoveOffset", _
            "TrickQuestion_IsTableMoveActive")
    ; « Fusil hypodermique » et « Sonnerie » : mis a jour HORS du bloc "ecole"
    ; pour que leur vague se solde toute seule si la scene change en plein vol,
    ; au lieu de faire patienter la cinematique jusqu'a son timeout (et, pour la
    ; sonnerie, de continuer a retentir).
    SkillAnim_RegisterModule("HypoGun", $g_aHypoGunSkillIds, _
            "HypoGun_Reset", "", "HypoGun_ResetForNewCourse", _
            "", "HypoGun_Update", "", "", "HypoGun_GetTableMoveOffset", _
            "HypoGun_IsTableMoveActive")
    SkillAnim_RegisterModule("Sonnerie", $g_aSonnerieSkillIds, _
            "Sonnerie_Reset", "", "Sonnerie_ResetForNewCourse", _
            "", "Sonnerie_Update", "Sonnerie_IsHoppingTable", "Sonnerie_GetTableHopOffsetY", _
            "", "Sonnerie_IsTableMoveActive")

    ; Modules qui ne bougent aucune table.
    SkillAnim_RegisterModule("Concentration", $g_aConcentrationSkillIds, _
            "Concentration_Reset", "Concentration_IsActive", "Concentration_ResetForNewCourse", _
            "Concentration_Update")
    SkillAnim_RegisterModule("ShoutAttack", $g_aShoutAttackSkillIds, "ShoutAttack_Reset")
    SkillAnim_RegisterModule("Explanations", $g_aExplanationsSkillIds, _
            "Explanations_Reset", "", "Explanations_ResetForNewCourse", "Explanations_Update")
    SkillAnim_RegisterModule("BigCleanup", $g_aBigCleanupSkillIds, _
            "BigCleanup_Reset", "BigCleanup_IsActive", "BigCleanup_ResetForNewCourse", "BigCleanup_Update")
    SkillAnim_RegisterModule("SpringCleaning", $g_aSpringCleaningSkillIds, _
            "SpringCleaning_Reset", "SpringCleaning_IsActive", "SpringCleaning_ResetForNewCourse", _
            "SpringCleaning_Update")
    SkillAnim_RegisterModule("Sacrifice", $g_aSacrificeSkillIds, "Sacrifice_Reset")
    SkillAnim_RegisterModule("ToTheBoard", $g_aToTheBoardSkillIds, _
            "ToTheBoard_Reset", "", "ToTheBoard_ResetForNewCourse", "ToTheBoard_Update")
    SkillAnim_RegisterModule("Serious", $g_aSeriousSkillIds, _
            "Serious_Reset", "Serious_IsActive", "Serious_ResetForNewCourse", "Serious_Update")

    ; Modules sans aucun hook : ils ne font que construire leur cinematique.
    SkillAnim_RegisterModule("WakeUp", $g_aWakeUpSkillIds)
    SkillAnim_RegisterModule("VitalTransfer", $g_aVitalTransferSkillIds)
    SkillAnim_RegisterModule("AcademicBomb", $g_aAcademicBombSkillIds)
    SkillAnim_RegisterModule("CounterAttack", $g_aCounterAttackSkillIds)
    SkillAnim_RegisterModule("Documentary", $g_aDocumentarySkillIds)
    SkillAnim_RegisterModule("PersonalWork", $g_aPersonalWorkSkillIds)
    SkillAnim_RegisterModule("ElbowNudge", $g_aElbowNudgeSkillIds)
    SkillAnim_RegisterModule("IronWill", $g_aIronWillSkillIds)
    SkillAnim_RegisterModule("Meditation", $g_aMeditationSkillIds)
    SkillAnim_RegisterModule("Valium", $g_aValiumSkillIds)
    SkillAnim_RegisterModule("OldStory", $g_aOldStorySkillIds)
    ; En dernier par habitude seulement : la table id -> proprietaire n'a pas
    ; d'ordre, la contrainte « PlainCast teste apres tous les autres » a disparu
    ; avec la chaine de If qu'elle protegeait.
    SkillAnim_RegisterModule("PlainCast", $g_aPlainCastSkillIds)

    ; Mises en scene des attaques d'ELEVES (US #1006). Le seul module du registre
    ; qui ne met pas en scene un skill de James : il n'y figure QUE pour le
    ; dispatch de decalage de table, le seul des six a devoir connaitre toutes
    ; les tables qui sautent, d'ou qu'elles viennent.
    ;
    ; Aucun autre hook n'est declare, et c'est delibere : SkillAnim_ResetAll est
    ; appelee a la fin d'un lancer de James et solderait la riposte d'un eleve au
    ; mauvais moment, tandis que le hook de disponibilite ferait attendre une
    ; cinematique de James apres une attaque d'eleve. Le cycle de vie du module
    ; est donc branche explicitement (main.au3, Scene.au3, StudentLogic.au3).
    SkillAnim_RegisterModule("StudentAttackAnim", $g_aSkillAnimNoIds, _
            "", "", "", "", "", _
            "StudentAttackAnim_IsHoppingTable", "StudentAttackAnim_GetTableHopOffsetY", _
            "", "StudentAttackAnim_IsTableMoveActive")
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

#include-once

; Mise en scene du skill « Reflechis un peu ! » ($g_aThinkSkillIds, US #862).
; Treizieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852)
; et « La bosse des maths » (#854), dont ce module reprend la structure : une
; cinematique branchee sur le pipeline SkillCast d'un cote, une machine a etats
; avancee par frame de l'autre.
;
; James fait reflechir, l'eleve se remet au travail :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers l'eleve vise. Il ne joue
;      AUCUN geste d'attaque : il reste neutre, comme « Debout là-dedans ! ».
;
;   2. L'eleve reagit, et la cinematique l'attend : un hop sur place, bouche
;      $STUDENT_MOUTH_OOH et yeux $STUDENT_EYES_ETONNE.
;
;   3. Un Fx_ProjDots part de la main de James vers la tete de l'eleve. SANS
;      ease : c'est le defaut de l'emetteur ($bEase = False), et donc celui de
;      Gfx_PlayFromTo -- les points filent droit, a vitesse constante.
;
;   4. Le temps du vol passe, la tete de l'eleve est rendue au jeu et il se met a
;      ecrire ($STUDENT_ARMS_WRITE_FIRST, 6 frames en boucle). C'est un depart
;      ASYNCHRONE : la cinematique enchaine sans attendre la fin de l'ecriture.
;
;   5. $THINK_WRITE_TO_SHINE_MS plus tard, un Fx_Shine sur l'eleve. L'ecriture
;      tourne encore -- elle est tenue jusqu'a $THINK_WRITE_MS depuis son debut,
;      soit le temps du Shine plus un battement.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; L'id unique du skill vise un eleve UNIQUE (target_type 'student') : la reaction
; n'en tient donc qu'un, celui que le joueur a clique.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps de la sequence (meme echappatoire que
; « Coup de pouce », cf. Render_DrawTableGroup) et n'est applique qu'aux couches
; de l'eleve : chaise, plateau et sac ne bougent pas.
;
; Cout a garder en tete, le meme que « Concentration » : l'animation d'ecriture
; change la pose de bras toutes les $THINK_WRITE_FRAME_MS : elle suspend le
; recuit des contours de glow ($g_bStudentGlowRebuildSuspended), sinon chaque
; changement de pose paierait trois convolutions.

;--- Constantes -------------------------------------------------------------

; $g_aThinkSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Think_BuildCutscene.

; Hop de l'eleve interpelle : hauteur en px monde et duree d'un aller-retour
; complet (courbe sinus, pic a mi-parcours). Memes valeurs que « Coup de
; pouce », c'est la meme surprise. Pas de composante horizontale, il est souleve
; sur place.
Global Const $THINK_HOP_PX = 3
Global Const $THINK_HOP_MS = 220

; Point de depart des points, compte depuis l'ancre de TETE de James (celle que
; prennent tous les effets joues sur un personnage) : sa main, dans le sens ou il
; regarde. Memes offsets que les craies de « Rappel a l'ordre ».
Global Const $THINK_DOTS_FROM_OFFSET_X = 6
Global Const $THINK_DOTS_FROM_OFFSET_Y = 0

; Couleur de la volee ET de ses impacts (cf. Think_PlayDots) : le defaut de
; l'emetteur, repasse explicitement pour que les deux bouts partagent le meme
; halo. Le moteur ne prend pas d'ARGB libre mais un index de sa palette.
Global Const $THINK_DOTS_COLOR = $FX_COL_PROJDOTS

; Temps laisse aux points pour couvrir la distance avant que l'eleve ne rende sa
; tete surprise et ne se mette a ecrire. L'emetteur etale ses departs (delai
; tire jusqu'a $CFG_PROJDOTS_COUNT * $CFG_PROJDOTS_DELAY_RATIO frames) : les
; retardataires arrivent donc pendant l'ecriture, c'est voulu -- on cale sur les
; premiers, pas sur les derniers.
Global Const $THINK_DOTS_FLIGHT_MS = 500

; Hauteur du Fx_Shine au-dessus de l'ancre de l'eleve, en unites MONDE : l'ancre
; est sa tete, les etincelles sont posees un peu plus haut, au-dessus de lui.
Global Const $THINK_SHINE_OFFSET_Y = -8

; Cadence de l'animation d'ecriture ($STUDENT_ARMS_WRITE_FIRST, 6 frames).
Global Const $THINK_WRITE_FRAME_MS = 120
; Temps entre le debut de l'ecriture et le Fx_Shine.
Global Const $THINK_WRITE_TO_SHINE_MS = 500
; Duree totale de l'ecriture, comptee depuis son debut : elle couvre le Shine et
; le laisse respirer avant que les bras ne soient rendus au jeu.
Global Const $THINK_WRITE_MS = $THINK_WRITE_TO_SHINE_MS + 500

Global Enum _
        $THINK_PHASE_IDLE = 0, _
        $THINK_PHASE_HOP, _
        $THINK_PHASE_SURPRISED, _
        $THINK_PHASE_WRITE

;--- Etat -------------------------------------------------------------------

; L'eleve vise, la phase de sa reaction et son horloge vivent dans le slot
; $SKILLHOP_SLOT_THINK de la table partagee (US #978, cf. SkillAnimKit.au3).

; Frame d'ecriture courante et son horloge, propres a ce module.
Global $g_iThinkWriteFrame = 0
Global $g_fThinkWriteMs = 0

;--- Cinematique de James ---------------------------------------------------

Func Think_IsSkill($iSkillId)
    Return SkillAnim_IsSkillInList($g_aThinkSkillIds, $iSkillId)
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func Think_BuildCutscene($bFlipX)
    Local $aSteps[14][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Think_OnReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Think_IsHopDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Think_OnDots", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $THINK_DOTS_FLIGHT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Think_OnWrite", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $THINK_WRITE_TO_SHINE_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Think_OnShine", 0, 0, 0, 0, 0, 0] _
            ]
    SkillAnim_FillTailSteps($aSteps)
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; La reaction de l'eleve : hop et tete surprise, ensemble.
Func Think_OnReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Think_StartReaction($g_iSkillCastArg1)
EndFunc

; Les points, de la main de James vers la tete de l'eleve.
Func Think_OnDots($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Think_PlayDots()
EndFunc

; L'eleve retrouve sa tete de jeu et se met a ecrire. Depart asynchrone : la
; boucle d'ecriture vit dans Think_Update, la cinematique enchaine.
Func Think_OnWrite($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Think_StartWrite()
EndFunc

Func Think_OnShine($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Think_PlayShine()
EndFunc

;--- Effets -----------------------------------------------------------------

; Les points partent de la main de James, comptee depuis sa TETE (l'ancre que
; prennent les effets poses sur un personnage) : l'offset X est compte dans le
; sens ou il regarde. L'arrivee est l'ancre de l'eleve, sa tete.
;
; Couleur passee EXPLICITEMENT, seule entorse a l'habitude du « laisse a la
; source » : le meme parametre sert aux deux bouts de l'effet -- la volee de
; points ($PAL_VAR_PROJ) et l'anneau d'impact que chaque point seme en mourant
; ($PRJ_END_HIT, donc Fx_Hit en $PAL_VAR_HIT), dont le halo porte la couleur
; nue. Laisse a -1, chacun retomberait sur SON defaut : $FX_COL_PROJDOTS pour la
; volee, $FX_COL_HIT (l'orange) pour les impacts -- deux halos de teintes
; differentes dans le meme effet. On repasse donc le defaut de la volee pour que
; l'impact prenne le meme glow qu'elle ; rien ne change pour les points.
Func Think_PlayDots()
    If Not Scene_IsSchool() Then Return
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_THINK)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iToX = 0
    Local $iToY = 0
    If Not Gfx_GetStudentAnchorPoint($iStudent, $iToX, $iToY) Then Return

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return

    Local $iFromOffsetX = $THINK_DOTS_FROM_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iFromOffsetX = -$iFromOffsetX
    Local $iFromX = Gfx_WorldToLayerX($iHeadX + $iFromOffsetX)
    Local $iFromY = Gfx_WorldToLayerY($iHeadY + $THINK_DOTS_FROM_OFFSET_Y)

    Gfx_PlayFromTo($TCS_GFX_PROJ_DOTS, $iFromX, $iFromY, $iToX, $iToY, $THINK_DOTS_COLOR)
EndFunc

; Les etincelles sur l'eleve qui ecrit. L'ancre d'un eleve est deja sa tete : le
; seul reglage est la hauteur, $THINK_SHINE_OFFSET_Y au-dessus d'elle. Couleur
; laissee a la SOURCE.
Func Think_PlayShine()
    If Not Scene_IsSchool() Then Return
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_THINK)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Gfx_PlayAtStudent($TCS_GFX_SHINE, $iStudent, 0, $THINK_SHINE_OFFSET_Y)
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

Func Think_IsActive()
    Return SkillAnim_HopIsActive($SKILLHOP_SLOT_THINK)
EndFunc

; Step WAIT_CALL : vrai quand l'eleve est retombe sur sa chaise. Sans cible
; valide la reaction n'est jamais armee et la phase reste IDLE : la cinematique
; enchaine alors sans attendre.
Func Think_IsHopDone()
    Return (SkillAnim_HopGetPhase($SKILLHOP_SLOT_THINK) <> $THINK_PHASE_HOP)
EndFunc

; Arme la reaction. Cible unique : « Reflechis un peu ! » est un target_type
; 'student'. Sans cible valide rien n'est joue -- l'effet, lui, reste applique.
Func Think_StartReaction($iStudent)
    Think_Reset()
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    SkillAnim_HopBegin($SKILLHOP_SLOT_THINK, $iStudent, $THINK_PHASE_HOP, $THINK_PHASE_HOP, _
            $THINK_HOP_MS, $THINK_HOP_PX)
    Student_SetExpression(SkillAnim_HopGetStudent($SKILLHOP_SLOT_THINK), $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, -1)
EndFunc

; Passe l'eleve a l'ecriture : bouche et yeux rendus au jeu (-1), premiere frame
; de pose posee tout de suite. Le recuit des contours de glow est suspendu tant
; que la pose change (cf. Student_EnsureCompositeUpper).
Func Think_StartWrite()
    If Not SkillAnim_HopIsActive($SKILLHOP_SLOT_THINK) Then Return
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_THINK)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iThinkWriteFrame = 0
    $g_fThinkWriteMs = 0
    SkillAnim_HopSetPhase($SKILLHOP_SLOT_THINK, $THINK_PHASE_WRITE)

    $g_bStudentGlowRebuildSuspended = True
    Think_ApplyWritePose()
EndFunc

Func Think_Update()
    If Not SkillAnim_HopIsActive($SKILLHOP_SLOT_THINK) Then Return
    If Not Scene_IsSchool() Then
        Think_Reset()
        Return
    EndIf

    SkillAnim_HopAdvance($SKILLHOP_SLOT_THINK, $g_tEngine[$ENGINE_DELTA_MS])

    Switch SkillAnim_HopGetPhase($SKILLHOP_SLOT_THINK)
        Case $THINK_PHASE_HOP
            If SkillAnim_HopGetMs($SKILLHOP_SLOT_THINK) < $THINK_HOP_MS Then Return
            ; Retombe sur sa chaise : il garde sa tete surprise jusqu'a ce que les
            ; points l'atteignent.
            SkillAnim_HopSetPhase($SKILLHOP_SLOT_THINK, $THINK_PHASE_SURPRISED)

        Case $THINK_PHASE_SURPRISED
            ; Rien a avancer : c'est la cinematique qui decide quand l'ecriture
            ; commence (Think_StartWrite).

        Case $THINK_PHASE_WRITE
            Think_UpdateWriteFrame()
            If SkillAnim_HopGetMs($SKILLHOP_SLOT_THINK) < $THINK_WRITE_MS Then Return
            Think_Reset()
    EndSwitch
EndFunc

; Avance la frame d'ecriture. Rien n'est fait tant que la frame ne change pas :
; le composite haut n'est recuit qu'aux six changements de pose par boucle, pas
; a chaque frame de jeu.
Func Think_UpdateWriteFrame()
    $g_fThinkWriteMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fThinkWriteMs < $THINK_WRITE_FRAME_MS Then Return

    $g_fThinkWriteMs -= $THINK_WRITE_FRAME_MS
    $g_iThinkWriteFrame = Mod($g_iThinkWriteFrame + 1, $STUDENT_ARMS_WRITE_FRAME_COUNT)
    Think_ApplyWritePose()
EndFunc

; Frame d'ecriture courante. Bouche et yeux sont rendus a l'etat de jeu (-1) :
; c'est ce meme appel qui solde la tete surprise.
Func Think_ApplyWritePose()
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_THINK)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    Student_SetExpression($iStudent, -1, -1, $STUDENT_ARMS_WRITE_FIRST + $g_iThinkWriteFrame)
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde ni tete surprise
; ni pose d'ecriture figee. Le recuit des contours de glow est relache AVANT le
; retour a la pose de jeu : c'est un changement de silhouette comme un autre, il
; doit recuire.
Func Think_Reset()
    $g_bStudentGlowRebuildSuspended = False
    $g_iThinkWriteFrame = 0
    $g_fThinkWriteMs = 0
    SkillAnim_HopClear($SKILLHOP_SLOT_THINK)
EndFunc

; Nouveau cours : la reaction vise l'ancienne classe, on la jette sans jouer.
Func Think_ResetForNewCourse()
    Think_Reset()
EndFunc

;--- Rendu du hop de l'eleve ------------------------------------------------

; Hooks de rendu du registre. La mecanique est celle du slot partage : la table
; sort du cache de composite le temps du hop, et le decalage est le demi-sinus de
; SkillHopCurve.au3.
; Prefiltre du dispatch de decalage de table (issue #1032) : la moitie du test
; ci-dessous qui ne depend pas de la table, evaluee une fois par frame.
Func Think_IsTableMoveActive()
    Return SkillAnim_HopIsSlotHopping($SKILLHOP_SLOT_THINK)
EndFunc

Func Think_IsHoppingTable($iTableIndex)
    Return SkillAnim_HopIsHoppingTable($SKILLHOP_SLOT_THINK, $iTableIndex)
EndFunc

Func Think_GetTableHopOffsetY($iTableIndex)
    Return SkillAnim_HopGetTableOffsetY($SKILLHOP_SLOT_THINK, $iTableIndex)
EndFunc

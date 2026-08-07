#include-once

; Mise en scene de l'attaque « Rappel a l'ordre » (ids $g_aOrderRecallSkillIds,
; US #802). Cinquieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798)
; et « Hurler le cours » (#800), dont ce module reprend la structure : une
; cinematique branchee sur le pipeline SkillCast d'un cote, une machine a etats
; avancee par frame de l'autre.
;
; James charge, puis jette sa craie :
;
;   1. Il marche jusqu'au node ATTACK, puis joue $JAMES_ANIM_CHARGE en entier
;      (5 frames, figee sur la derniere). PENDANT cette charge, tout part
;      ensemble : un Fx_ChargeGround sous ses pieds, UNE Fx_ChargeBall au niveau
;      de sa main, un son de charge, et une bande de veste au vent
;      (veste_vent.png, 4 frames a $ORDER_RECALL_WIND_FRAME_MS) posee par-dessus
;      sa veste. La pose est tenue jusqu'a $ORDER_RECALL_CHARGE_HOLD_MS depuis le
;      DEBUT de la charge.
;
;   2. Il lance sa replique [T_Exclamation] (le ::word:: est le PRENOM de l'eleve
;      vise) en asynchrone, prend la 2eme frame de $JAMES_ANIM_SHOOT (figee) en
;      encaissant le recul -- une translation seche de
;      ($ORDER_RECALL_SHOOT_OFFSET_X, $ORDER_RECALL_SHOOT_OFFSET_Y), tenue puis
;      resorbee -- et jette sa craie sur un coup de vent.
;
;   3. La craie est un Fx_ProjObject : une boite BLANCHE en cloche, de la main de
;      James a la tete de l'eleve. Elle n'a PAS la bordure noire demandee a
;      l'origine : la couche des projectiles est composee en additif
;      (SRCPAINT, dst = dst OR src, cf. Gfx.au3), ou le noir n'ecrit rien.
;
;   4. A l'impact : son de choc, Fx_Surprise sur l'eleve, et l'eleve fait un hop
;      en arriere qui le ramene a sa place.
;
; Le pool de projectiles n'a AUCUN rappel vers le jeu ($PRJ_END_* ne declenche
; que des effets internes au moteur) : le temps de vol est donc CALCULE ici
; (OrderRecall_EstimateFlightMs, la trajectoire etant deterministe) et c'est la
; machine a etats qui declenche l'impact a l'echeance. La cloche de projObject ne
; rallonge pas le vol -- elle ne deplace que le rendu, pas le point courant.
;
; Cible unique (ids 8 / 20) ou table entiere (id 21) : la file est resolue comme
; celle du pipeline de degats, et pour une table TOUTES les craies partent en
; meme temps, tous les eleves touches faisant leur hop ensemble.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps de la sequence (meme echappatoire que
; « Enseigner », cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas. Contrairement au hop
; d'« Enseigner », celui-ci a une composante horizontale.
;
; Le recul de James, lui, est un offset de RENDU (meme patron que
; « Hurler le cours ») : sa position monde, et donc son tri en profondeur et le
; point d'ou part la craie, ne bougent pas d'un pixel.

;--- Constantes -------------------------------------------------------------

; $g_aOrderRecallSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; OrderRecall_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $ORDER_RECALL_FRAME_MS = 90

; Charge : $JAMES_ANIM_CHARGE en entier (5 frames), figee sur la derniere.
Global Const $ORDER_RECALL_CHARGE_FRAME_FIRST = 0
Global Const $ORDER_RECALL_CHARGE_FRAME_LAST = 4

; Temps total de la charge, compte depuis son DEBUT : les frames d'animation
; sont deja consommees par le step $TCS_ANIM_RANGE, on n'attend ensuite que le
; reste (cf. OrderRecall_BuildCutscene).
Global Const $ORDER_RECALL_CHARGE_HOLD_MS = 1000

; L'emetteur chargeGround ancre sur le sprite NU et descend lui-meme de
; $CFG_CHARGEGROUND_OFFSET_Y (24) pour trouver le sol -- c'est du source, et
; l'emetteur reste une transcription litterale. On rend donc ce decalage ici pour
; poser l'anneau sur les PIEDS de James (meme correction que « Hurler le cours »).
Global Const $ORDER_RECALL_GROUND_ANCHOR_OFFSET_Y = -$CFG_CHARGEGROUND_OFFSET_Y

; L'unique boule de charge, comptee depuis les pieds de James. Valeurs de depart
; a regler a l'oeil.
Global Const $ORDER_RECALL_BALL_OFFSET_X = 7
Global Const $ORDER_RECALL_BALL_OFFSET_Y = -8

; Son de la charge, joue avec elle.
Global Const $ORDER_RECALL_CHARGE_SFX = "assets/sounds/sfx/63__SFX_powerUp03.wav"

; chargeBall est une charge qu'on TIENT : sa duree vient de l'appelant, en frames
; de simulation ($CFG_SIM_FPS). Elle couvre la charge entiere.
Global Const $ORDER_RECALL_BALL_FRAMES = _
        Int($ORDER_RECALL_CHARGE_HOLD_MS * $CFG_SIM_FPS / 1000)

; Veste au vent : cadence de la bande. Sa geometrie et son calage sur le sprite
; de James ($JAMES_VESTE_VENT_*) vivent dans la section d'en-tete de main.au3 --
; le chargement de l'asset et RenderTeacher.au3 les lisent avant cet include.
Global Const $ORDER_RECALL_WIND_FRAME_MS = 100

; Replique lancee en asynchrone au moment du tir : elle reste affichee pendant le
; vol de la craie.
Global Const $ORDER_RECALL_SAY_MS = 2000

; Tir : 2eme frame de $JAMES_ANIM_SHOOT, et elle seule (figee).
Global Const $ORDER_RECALL_SHOOT_FRAME = 1
; Son du coup de vent, joue avec le tir.
Global Const $ORDER_RECALL_SHOOT_SFX = "assets/sounds/sfx/45__SFX_windShort.wav"

; Recul du tir : translation seche appliquee au DEBUT de la pose de tir. L'axe X
; est compte dans le sens ou James regarde -- il part donc vers la gauche quand le
; sprite est retourne.
Global Const $ORDER_RECALL_SHOOT_OFFSET_X = 4
Global Const $ORDER_RECALL_SHOOT_OFFSET_Y = -2
; Temps pendant lequel la pose de tir (et son recul) est tenue, puis duree du
; retour a la position d'origine.
Global Const $ORDER_RECALL_SHOOT_HOLD_MS = 500
Global Const $ORDER_RECALL_RETURN_MS = 100

; --- La craie ---
;
; Une boite BLANCHE : contrairement au reste de l'epic, la couleur n'est PAS
; laissee a la source de l'effet (projObject part sur un gris bleute), une craie
; est blanche. Pas de bordure noire : la couche des projectiles est composee en
; additif (SRCPAINT), le noir n'y ecrit rien.
Global Const $ORDER_RECALL_CHALK_COLOR = $PAL_WHITE
Global Const $ORDER_RECALL_CHALK_W = 3
Global Const $ORDER_RECALL_CHALK_H = 2
; Vitesse (unites de couche par frame de simulation) et courbure de la cloche,
; les deux parametres de Fx_ProjObject.
Global Const $ORDER_RECALL_CHALK_SPEED = 4
Global Const $ORDER_RECALL_CHALK_CURVE = 0.6
; Depart de la craie, compte depuis la TETE de James (l'ancre que prend
; l'emetteur, qui descend lui-meme de $CFG_PROJOBJECT_START_DY). L'axe X est
; compte dans le sens ou James regarde.
Global Const $ORDER_RECALL_CHALK_FROM_OFFSET_X = 6
Global Const $ORDER_RECALL_CHALK_FROM_OFFSET_Y = 0

; Impact : son de choc et delai de securite ajoute au temps de vol calcule.
Global Const $ORDER_RECALL_HIT_SFX = "assets/sounds/sfx/91__SFX_projHit.wav"
Global Const $ORDER_RECALL_FLIGHT_EXTRA_MS = 0

; Hop de l'eleve touche : un aller-retour, en pixels MONDE, le long de l'axe des
; rangees (vers le fond de la classe, comme le saut de « Déménageur ») avec un
; pic de hauteur au milieu. Le profil est un demi-sinus sur les trois axes : a la
; fin de la courbe l'eleve est EXACTEMENT revenu a sa place, sans reajustement.
Global Const $ORDER_RECALL_HOP_BACK_X = 4
Global Const $ORDER_RECALL_HOP_BACK_Y = -2
Global Const $ORDER_RECALL_HOP_RISE = 3
Global Const $ORDER_RECALL_HOP_MS = 320

Global Const $ORDER_RECALL_PI = 3.14159265358979

Global Enum _
        $ORDER_RECALL_PHASE_IDLE = 0, _
        $ORDER_RECALL_PHASE_FLIGHT, _
        $ORDER_RECALL_PHASE_HOP

;--- Etat -------------------------------------------------------------------

; Interpolation de l'offset de rendu de James : point de depart, cible, duree et
; timer. Timer a 0 = aucun offset (hors mise en scene).
Global $g_iOrderRecallOffsetFromX = 0
Global $g_iOrderRecallOffsetFromY = 0
Global $g_iOrderRecallOffsetToX = 0
Global $g_iOrderRecallOffsetToY = 0
Global $g_iOrderRecallOffsetMs = 0
Global $g_hOrderRecallOffsetTimer = 0

; Veste au vent : timer de la bande (0 = bande eteinte).
Global $g_hOrderRecallWindTimer = 0

; Craies en vol puis eleves qui sautent : la file des cibles (toutes traitees en
; meme temps), la phase et son horloge. Le temps de vol est celui de la craie la
; plus longue -- toutes partent ensemble, elles touchent donc ensemble.
Global $g_iOrderRecallPhase = $ORDER_RECALL_PHASE_IDLE
Global $g_fOrderRecallPhaseMs = 0
Global $g_iOrderRecallFlightMs = 0
Global $g_aOrderRecallStudents[0]

;--- Cinematique de James ---------------------------------------------------

Func OrderRecall_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aOrderRecallSkillIds) - 1
        If Int($g_aOrderRecallSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func OrderRecall_BuildCutscene($bFlipX)
    ; Le step d'animation tient deja les frames de la charge : on ne fait
    ; patienter James que du reste, pour que le tir parte bien
    ; $ORDER_RECALL_CHARGE_HOLD_MS apres le DEBUT de la charge.
    Local $iChargeAnimMs = ($ORDER_RECALL_CHARGE_FRAME_LAST - $ORDER_RECALL_CHARGE_FRAME_FIRST) * $ORDER_RECALL_FRAME_MS
    Local $iChargeWaitMs = $ORDER_RECALL_CHARGE_HOLD_MS - $iChargeAnimMs
    If $iChargeWaitMs < 0 Then $iChargeWaitMs = 0

    ; [T_Exclamation] porte le PRENOM de l'eleve vise. Sans cible resolvable
    ; (ce que SkillCast n'interdit pas), la replique tombe sur un nom vide plutot
    ; que de faire echouer la mise en scene.
    Local $sSayLine = L10n_Get("T_Exclamation", __L10n_P("word", OrderRecall_GetTargetName($g_iSkillCastArg1)))

    Local $aSteps[17][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "OrderRecall_OnCharge", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE, $ORDER_RECALL_CHARGE_FRAME_FIRST, $ORDER_RECALL_CHARGE_FRAME_LAST, _
                    $ORDER_RECALL_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_SAY, $sSayLine, $ORDER_RECALL_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_SHOOT, $ORDER_RECALL_SHOOT_FRAME, $ORDER_RECALL_SHOOT_FRAME, _
                    $ORDER_RECALL_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_CALL, "OrderRecall_OnShoot", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ORDER_RECALL_SHOOT_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "OrderRecall_OnRecenter", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ORDER_RECALL_RETURN_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "OrderRecall_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Prenom de l'eleve vise, tel que l'attend le ::word:: de [T_Exclamation].
Func OrderRecall_GetTargetName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return ""
    Return Render_GetStudentFirstName($iStudent)
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; Debut de la charge : les effets, le son et la veste au vent partent ensemble.
Func OrderRecall_OnCharge($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_hOrderRecallWindTimer = TimerInit()
    OrderRecall_PlayChargeFx()
EndFunc

; Tir : recul instantane dans le sens ou James regarde, coup de vent, et la craie
; part. La veste retombe.
Func OrderRecall_OnShoot($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_hOrderRecallWindTimer = 0

    Local $iOffsetX = $ORDER_RECALL_SHOOT_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iOffsetX = -$iOffsetX
    OrderRecall_StartOffset($iOffsetX, $ORDER_RECALL_SHOOT_OFFSET_Y, 0)

    Sound_PlaySfx($ORDER_RECALL_SHOOT_SFX)
    OrderRecall_StartThrow($g_iSkillCastSkillId, $g_iSkillCastArg1)
EndFunc

; Resorption du recul.
Func OrderRecall_OnRecenter($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    OrderRecall_StartOffset(0, 0, $ORDER_RECALL_RETURN_MS)
EndFunc

; L'anneau au sol et la boule de charge sont poses sur les pieds de James (sa
; position MONDE). Couleur laissee a la SOURCE des effets, comme partout ailleurs.
Func OrderRecall_PlayChargeFx()
    Local $iFeetX = Int($g_tScene[$SCENE_PROF_X])
    Local $iFeetY = Int($g_tScene[$SCENE_PROF_Y])

    Gfx_PlayAtWorld($TCS_GFX_CHARGE_GROUND, $iFeetX, $iFeetY + $ORDER_RECALL_GROUND_ANCHOR_OFFSET_Y)
    Sound_PlaySfx($ORDER_RECALL_CHARGE_SFX)

    ; La boule suit la main : son offset X est compte dans le sens ou James
    ; regarde, comme le recul du tir.
    Local $iBallX = $ORDER_RECALL_BALL_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iBallX = -$iBallX
    Gfx_PlayAtWorld($TCS_GFX_CHARGE_BALL, $iFeetX + $iBallX, $iFeetY + $ORDER_RECALL_BALL_OFFSET_Y, _
            $ORDER_RECALL_BALL_FRAMES)
EndFunc

;--- Craies et reaction des eleves ------------------------------------------

Func OrderRecall_IsActive()
    Return ($g_iOrderRecallPhase <> $ORDER_RECALL_PHASE_IDLE)
EndFunc

; Step WAIT_CALL : vrai quand les craies ont touche et que les eleves sont
; retombes. C'est ce qui separe les deux moities de la sequence -- les Fx
; d'abord, puis $ATTACK_FX_TO_LOSS_MS plus tard le flux de perte habituel.
Func OrderRecall_AreFxDone()
    Return Not OrderRecall_IsActive()
EndFunc

; Lance les craies. La file rejoue EXACTEMENT la resolution de cibles du pipeline
; de degats : la portee vient du target_type du skill -- tout le groupe de tables
; contigu (Skills_GetContiguousTableStudents) pour l'id 21, le seul eleve clique
; pour les autres --, puis meme ordonnancement (Skills_OrderSequencedTargets).
; TOUTES les craies partent en meme temps ; l'ordre ne fixe donc que celui des
; emissions dans la frame, pas un rythme.
; Sans cible valide rien n'est joue -- les degats, eux, restent appliques.
Func OrderRecall_StartThrow($iSkillId, $iTargetStudent)
    OrderRecall_Reset()
    If Not Scene_IsSchool() Then Return

    Local $aStudents[0]
    If Skills_IsTableTargetRequired($iSkillId) Then
        If Not Skills_GetContiguousTableStudents($iTargetStudent, $aStudents) Then Return
    Else
        If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then Return
        ReDim $aStudents[1]
        $aStudents[0] = Int($iTargetStudent)
    EndIf
    If UBound($aStudents) = 0 Then Return
    Skills_OrderSequencedTargets($iSkillId, $iTargetStudent, $aStudents)

    ; Point de depart commun a toutes les craies : la main de James, comptee
    ; depuis sa tete (l'ancre que prend l'emetteur).
    Local $iHeadX = 0
    Local $iHeadY = 0
    Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY)
    Local $iFromOffsetX = $ORDER_RECALL_CHALK_FROM_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iFromOffsetX = -$iFromOffsetX
    Local $iFromX = Gfx_WorldToLayerX($iHeadX + $iFromOffsetX)
    Local $iFromY = Gfx_WorldToLayerY($iHeadY + $ORDER_RECALL_CHALK_FROM_OFFSET_Y)

    ; Le vol dure celui de la craie la plus longue : elles partent ensemble, elles
    ; touchent donc ensemble.
    Local $iFlightMs = 0
    ReDim $g_aOrderRecallStudents[UBound($aStudents)]
    Local $iCount = 0
    For $i = 0 To UBound($aStudents) - 1
        Local $iStudent = Int($aStudents[$i])
        Local $iToX = 0
        Local $iToY = 0
        If Not Gfx_GetStudentAnchorPoint($iStudent, $iToX, $iToY) Then ContinueLoop

        Local $iChalk = Gfx_PlayFromTo($TCS_GFX_PROJ_OBJECT, $iFromX, $iFromY, $iToX, $iToY, _
                $ORDER_RECALL_CHALK_COLOR, $ORDER_RECALL_CHALK_SPEED, $ORDER_RECALL_CHALK_CURVE, _
                $ORDER_RECALL_CHALK_W, $ORDER_RECALL_CHALK_H)
        ; Debris a l'arrivee : le seul effet que le moteur sait poser tout seul sur
        ; la mort d'un projectile. Le son et Fx_Surprise, eux, sont a nous.
        If $iChalk >= 0 Then Projectile_SetEnd($iChalk, $PRJ_END_PROJHIT)

        Local $iStudentFlightMs = OrderRecall_EstimateFlightMs($iFromX, $iFromY, $iToX, $iToY)
        If $iStudentFlightMs > $iFlightMs Then $iFlightMs = $iStudentFlightMs

        $g_aOrderRecallStudents[$iCount] = $iStudent
        $iCount += 1
    Next
    ReDim $g_aOrderRecallStudents[$iCount]
    If $iCount = 0 Then Return

    $g_iOrderRecallFlightMs = $iFlightMs
    $g_iOrderRecallPhase = $ORDER_RECALL_PHASE_FLIGHT
    $g_fOrderRecallPhaseMs = 0
EndFunc

; Temps de vol d'une craie, en ms. La trajectoire de projObject est LINEAIRE et a
; vitesse constante ($ORDER_RECALL_CHALK_SPEED unites de couche par frame de
; simulation) : la cloche ne deplace que le RENDU, pas le point courant. Le
; projectile meurt une frame apres son arrivee (cf. Projectile_UpdateAndEmit),
; d'ou le +1.
Func OrderRecall_EstimateFlightMs($iFromX, $iFromY, $iToX, $iToY)
    Local $fDist = Sqrt(($iToX - $iFromX) * ($iToX - $iFromX) + ($iToY - $iFromY) * ($iToY - $iFromY))
    Local $iFrames = Ceiling($fDist / $ORDER_RECALL_CHALK_SPEED) + 1
    Return Int($iFrames * 1000 / $CFG_SIM_FPS) + $ORDER_RECALL_FLIGHT_EXTRA_MS
EndFunc

Func OrderRecall_Update()
    If $g_iOrderRecallPhase = $ORDER_RECALL_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        OrderRecall_Reset()
        Return
    EndIf

    $g_fOrderRecallPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iOrderRecallPhase
        Case $ORDER_RECALL_PHASE_FLIGHT
            If $g_fOrderRecallPhaseMs < $g_iOrderRecallFlightMs Then Return
            OrderRecall_PlayImpact()
            $g_iOrderRecallPhase = $ORDER_RECALL_PHASE_HOP
            $g_fOrderRecallPhaseMs = 0

        Case $ORDER_RECALL_PHASE_HOP
            If $g_fOrderRecallPhaseMs < $ORDER_RECALL_HOP_MS Then Return
            OrderRecall_Reset()
    EndSwitch
EndFunc

; Impact : un choc pour toutes les craies (elles touchent ensemble, un seul son
; suffit) et un Fx_Surprise par eleve. L'ancre d'un eleve EST sa tete, celle
; qu'attend l'emetteur : aucun offset. Couleur laissee a la SOURCE de l'effet.
Func OrderRecall_PlayImpact()
    Sound_PlaySfx($ORDER_RECALL_HIT_SFX)
    For $i = 0 To UBound($g_aOrderRecallStudents) - 1
        Gfx_PlayAtStudent($TCS_GFX_SURPRISE, Int($g_aOrderRecallStudents[$i]))
    Next
EndFunc

Func OrderRecall_Reset()
    ReDim $g_aOrderRecallStudents[0]
    $g_iOrderRecallPhase = $ORDER_RECALL_PHASE_IDLE
    $g_fOrderRecallPhaseMs = 0
    $g_iOrderRecallFlightMs = 0
EndFunc

; Nouveau cours : la file vise l'ancienne classe, on la jette sans jouer.
Func OrderRecall_ResetForNewCourse()
    OrderRecall_Reset()
EndFunc

;--- Rendu du hop de l'eleve ------------------------------------------------

; True tant que la table porte un eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps du hop seulement. Pour
; une table entiere, plusieurs tables sautent en meme temps.
Func OrderRecall_IsHoppingTable($iTableIndex)
    If $g_iOrderRecallPhase <> $ORDER_RECALL_PHASE_HOP Then Return False
    If $iTableIndex < 0 Then Return False

    For $i = 0 To UBound($g_aOrderRecallStudents) - 1
        Local $iStudent = Int($g_aOrderRecallStudents[$i])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then ContinueLoop
        If Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
                Int($g_aStudents[$iStudent][$STUDENT_COL])) = $iTableIndex Then Return True
    Next
    Return False
EndFunc

; Decalage, en pixels ECRAN, a appliquer aux couches de l'eleve de cette table
; (0 quand elle ne saute pas). Demi-sinus sur les trois axes : l'eleve recule,
; monte, et revient EXACTEMENT a sa place a la fin de la courbe.
Func OrderRecall_GetTableHopOffset($iTableIndex, ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If Not OrderRecall_IsHoppingTable($iTableIndex) Then Return False

    Local $fProgress = $g_fOrderRecallPhaseMs / $ORDER_RECALL_HOP_MS
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf

    Local $fArc = Sin($ORDER_RECALL_PI * $fProgress)
    $iDx = OrderRecall_RoundSigned($ORDER_RECALL_HOP_BACK_X * $fArc * $WORLD_RENDER_SCALE)
    $iDy = OrderRecall_RoundSigned(($ORDER_RECALL_HOP_BACK_Y - $ORDER_RECALL_HOP_RISE) * $fArc * $WORLD_RENDER_SCALE)
    Return ($iDx <> 0 Or $iDy <> 0)
EndFunc

; Arrondi signe : Int() tronque vers zero et ecraserait la moitie negative des
; courbes (cf. issue #591).
Func OrderRecall_RoundSigned($fValue)
    If $fValue >= 0 Then Return Int($fValue + 0.5)
    Return -Int(-$fValue + 0.5)
EndFunc

;--- Offset de rendu de James -----------------------------------------------

; Arme une interpolation de l'offset courant vers ($iToX, $iToY) en $iMs ms
; (0 = instantane). Le point de depart est l'offset AFFICHE a cet instant : deux
; interpolations qui s'enchainent ne sautent pas.
Func OrderRecall_StartOffset($iToX, $iToY, $iMs)
    Local $iCurrentX = 0
    Local $iCurrentY = 0
    OrderRecall_GetRenderOffset($iCurrentX, $iCurrentY)

    $g_iOrderRecallOffsetFromX = $iCurrentX
    $g_iOrderRecallOffsetFromY = $iCurrentY
    $g_iOrderRecallOffsetToX = $iToX
    $g_iOrderRecallOffsetToY = $iToY
    $g_iOrderRecallOffsetMs = $iMs
    $g_hOrderRecallOffsetTimer = TimerInit()
EndFunc

; Decalage de rendu courant de James, en pixels MONDE (l'appelant l'echelonne).
; Retourne False quand il n'y a rien a decaler -- le cas de toutes les frames hors
; mise en scene, teste par le timer seul.
Func OrderRecall_GetRenderOffset(ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If $g_hOrderRecallOffsetTimer = 0 Then Return False
    ; Filet : une cinematique peut etre coupee net sans passer par son callback de
    ; fin (RaiseHand, editeur de cinematiques...). L'offset ne survit alors pas a
    ; la mise en scene qui l'a arme.
    If Not TeacherCutscene_IsActive() Then Return False

    Local $fProgress = 1.0
    If $g_iOrderRecallOffsetMs > 0 Then
        $fProgress = TimerDiff($g_hOrderRecallOffsetTimer) / $g_iOrderRecallOffsetMs
        If $fProgress < 0 Then $fProgress = 0
        If $fProgress > 1 Then $fProgress = 1
    EndIf

    $iDx = Round($g_iOrderRecallOffsetFromX + ($g_iOrderRecallOffsetToX - $g_iOrderRecallOffsetFromX) * $fProgress)
    $iDy = Round($g_iOrderRecallOffsetFromY + ($g_iOrderRecallOffsetToY - $g_iOrderRecallOffsetFromY) * $fProgress)
    Return ($iDx <> 0 Or $iDy <> 0)
EndFunc

; Cinematique finie ou soldee en cours de route : James est repose a sa place et
; la veste retombe.
Func OrderRecall_ResetTeacher()
    $g_iOrderRecallOffsetFromX = 0
    $g_iOrderRecallOffsetFromY = 0
    $g_iOrderRecallOffsetToX = 0
    $g_iOrderRecallOffsetToY = 0
    $g_iOrderRecallOffsetMs = 0
    $g_hOrderRecallOffsetTimer = 0
    $g_hOrderRecallWindTimer = 0
EndFunc

;--- Veste au vent ----------------------------------------------------------

; Frame courante de la bande, -1 quand elle est eteinte. Meme filet que l'offset
; de rendu : une cinematique coupee net ne doit pas laisser la veste au vent.
Func OrderRecall_GetWindFrame()
    If $g_hOrderRecallWindTimer = 0 Then Return -1
    If Not TeacherCutscene_IsActive() Then Return -1
    Return Mod(Int(TimerDiff($g_hOrderRecallWindTimer) / $ORDER_RECALL_WIND_FRAME_MS), $JAMES_VESTE_VENT_FRAME_COUNT)
EndFunc

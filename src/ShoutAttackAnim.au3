#include-once

; Mise en scene de l'attaque « Hurler le cours » (ids $g_aShoutAttackSkillIds,
; US #800). Quatrieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796) et « Pointe de sagesse » (#798).
;
; « Inculquer » (US #852) la partage a l'identique : meme portee (une COLONNE),
; donc meme calage de James et de la vague depuis l'eleve cible. Rien a
; distinguer ici, l'id est simplement dans la meme liste.
;
; James charge, puis tire :
;
;   0. Il marche jusqu'au node ATTACK, puis, toujours a pied, GLISSE sur la lane
;      de ce node -- le seul axe iso haut-gauche / bas-droite -- jusqu'a se
;      retrouver devant la COLONNE visee : le node est un point fixe, la colonne
;      non. Sa distance aux tables ne change pas, seul l'ecart de colonne est
;      parcouru. Le point d'arrivee est calcule a l'entree du step
;      (ShoutAttack_ResolveColumnStand) ; c'est de la que partira la vague de
;      Fx_Column, qui remontera la colonne.
;
;   1. Il joue $JAMES_ANIM_CHARGE_BACK en
;      entier (3 frames, figee sur la derniere). PENDANT cette charge, tout part
;      ensemble : il decolle du sol de $SHOUT_ATTACK_RISE_PX px, un
;      Fx_ChargeGround s'ouvre sous ses pieds A SON EMPLACEMENT AU SOL (celui
;      qu'il vient de quitter, pas la position en l'air) et deux Fx_ChargeBall
;      tournent au niveau de ses mains, le tout sur un son de charge. La pose est
;      tenue jusqu'a $SHOUT_ATTACK_CHARGE_HOLD_MS depuis le DEBUT de la charge.
;
;   2. Il redescend au sol, lance sa replique [T_BigAttack] en asynchrone et
;      joue $JAMES_ANIM_SHOOT en encaissant le recul : une translation seche de
;      ($SHOUT_ATTACK_SHOOT_OFFSET_X, $SHOUT_ATTACK_SHOOT_OFFSET_Y), tenue
;      $SHOUT_ATTACK_SHOOT_HOLD_MS de plus, puis resorbee en
;      $SHOUT_ATTACK_RETURN_MS.
;
;   3. Tout a la fin, une fois James repose : Fx_Column part de ses pieds et
;      remonte la colonne, une case par frame, sur une explosion et trois
;      secousses verticales de l'ecran.
;
; Comme toute attaque mise en scene, la perte de points ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; Pas de reaction dediee des eleves de la colonne visee (hors perimetre de
; l'US) : ils perdent leurs points par le flux habituel. Ce module n'a donc
; aucune file a tenir -- rien qu'un offset de RENDU applique a James.
;
; Pourquoi un offset de rendu, et pas un step de deplacement : $TCS_MOVE_REL
; deplacerait la position MONDE de James, donc son tri en profondeur et le point
; d'ou partent les effets poses sur lui, et $TCS_HOP est un arc sinus qui
; retombe -- ni l'un ni l'autre ne sait TENIR un decalage. L'offset vit ici et
; n'est lu qu'au dessin (Render_DrawTeacherSprite, a cote du hop et du shake) :
; le corps, la bouche, le chapeau et le halo suivent, la position monde ne bouge
; pas d'un pixel. Il est interpole par timer, sans etat avance par frame.

;--- Constantes -------------------------------------------------------------

; $g_aShoutAttackSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; ShoutAttack_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $SHOUT_ATTACK_FRAME_MS = 90

; Charge : $JAMES_ANIM_CHARGE_BACK en entier (3 frames), figee sur la derniere.
Global Const $SHOUT_ATTACK_CHARGE_FRAME_FIRST = 0
Global Const $SHOUT_ATTACK_CHARGE_FRAME_LAST = 2

; Temps total de la charge, compte depuis son DEBUT : les frames d'animation
; sont deja consommees par le step $TCS_ANIM_RANGE, on n'attend ensuite que le
; reste (cf. ShoutAttack_BuildCutscene).
Global Const $SHOUT_ATTACK_CHARGE_HOLD_MS = 1000

; Decollage : hauteur tenue pendant toute la charge, et duree de la montee /
; de la redescente.
Global Const $SHOUT_ATTACK_RISE_PX = 5
Global Const $SHOUT_ATTACK_RISE_MS = 180
Global Const $SHOUT_ATTACK_DESCEND_MS = 150

; L'emetteur chargeGround ancre sur le sprite NU et descend lui-meme de
; $CFG_CHARGEGROUND_OFFSET_Y (24) pour trouver le sol -- c'est du source, et
; l'emetteur reste une transcription litterale. On rend donc ce decalage ici
; pour poser l'anneau sur les PIEDS de James, comme le halo sacre de
; « Concentration » rend le sien.
Global Const $SHOUT_ATTACK_GROUND_ANCHOR_OFFSET_Y = -$CFG_CHARGEGROUND_OFFSET_Y

; Les deux boules de charge, comptees depuis les pieds de James UNE FOIS EN
; L'AIR (elles suivent ses mains, contrairement a l'anneau reste au sol).
; Valeurs de depart a regler a l'oeil.
Global Const $SHOUT_ATTACK_BALL_LEFT_OFFSET_X = -5
Global Const $SHOUT_ATTACK_BALL_LEFT_OFFSET_Y = -8
Global Const $SHOUT_ATTACK_BALL_RIGHT_OFFSET_X = 9
Global Const $SHOUT_ATTACK_BALL_RIGHT_OFFSET_Y = -7

; Son de la charge, joue avec elle.
Global Const $SHOUT_ATTACK_CHARGE_SFX = "assets/sounds/sfx/90__SFX_powerUp01.wav"

; chargeBall est une charge qu'on TIENT : sa duree vient de l'appelant, en
; frames de simulation ($CFG_SIM_FPS). Elle couvre la charge entiere, descente
; comprise.
Global Const $SHOUT_ATTACK_BALL_FRAMES = _
        Int(($SHOUT_ATTACK_CHARGE_HOLD_MS + $SHOUT_ATTACK_DESCEND_MS) * $CFG_SIM_FPS / 1000)

; Replique lancee en asynchrone une fois James revenu au sol : elle reste
; affichee pendant le tir.
Global Const $SHOUT_ATTACK_SAY_MS = 2000

; Recul du tir : translation seche appliquee au DEBUT de $JAMES_ANIM_SHOOT.
; L'axe X est compte dans le sens ou James regarde -- il part donc vers la
; gauche quand le sprite est retourne.
Global Const $SHOUT_ATTACK_SHOOT_OFFSET_X = 4
Global Const $SHOUT_ATTACK_SHOOT_OFFSET_Y = -2
; Temps pendant lequel la pose de tir (et son recul) est tenue, puis duree du
; retour a la position d'origine.
Global Const $SHOUT_ATTACK_SHOOT_HOLD_MS = 500
Global Const $SHOUT_ATTACK_RETURN_MS = 100

; --- Calage sur la colonne visee ---
;
; Deux axes iso, a ne pas confondre :
;   - le pas de LIGNE ($SCENE_GRID_STEP_X/_Y = (28, -14)) : la direction d'une
;     colonne d'eleves, celle que remonte Fx_Column -- qui avance, lui, de
;     ($CFG_COLUMN_STEP_X, _Y) = (14, -7) par case, soit une DEMI-table ;
;   - le pas de COLONNE ($SCENE_COLUMN_STEP_X/_Y = (14, 7), du haut-gauche vers
;     le bas-droite) : celui que James emprunte, et LE SEUL. Il glisse sur la
;     lane du node ATTACK jusqu'a tomber devant la colonne visee, sans jamais
;     s'approcher ni s'eloigner des tables.
;
; Decalage, en colonnes, entre la colonne visee et celle ou James se plante. Le
; -2 est mesure en jeu : le node ATTACK n'est pas pose sur la meme reference que
; les tables (leur position monde est un coin de DESSIN, pas la case), et l'ecart
; entre les deux tombe pile sur deux pas de colonne -- donc invisible dans le
; calcul, qui reste exact sur la lane. Il s'applique aussi bien au point d'arret
; qu'a la case visee par la vague, qui restent ainsi dans le meme repere.
Global Const $SHOUT_ATTACK_COLUMN_OFFSET = -2
; Reglage fin du point d'arrivee, en unites monde, applique par-dessus. Le point
; de base EST le node ATTACK glisse sur sa lane, une position debout valide : il
; n'y a rien a rattraper, d'ou les deux zeros.
Global Const $SHOUT_ATTACK_COLUMN_STAND_OFFSET_X = 0
Global Const $SHOUT_ATTACK_COLUMN_STAND_OFFSET_Y = 0

; L'emetteur column ancre sur la case et descend lui-meme de
; $CFG_COLUMN_OFFSET_Y (24) pour trouver le sol -- meme litteral que
; chargeGround, meme correction rendue ici pour partir des pieds de James.
Global Const $SHOUT_ATTACK_COLUMN_ANCHOR_OFFSET_Y = -$CFG_COLUMN_OFFSET_Y
; Longueur de la vague : elle n'est pas reglee en dur mais MESUREE, de la case de
; James a celle de la derniere rangee de la classe, divisee par le pas de
; l'effet. Elle s'etire donc toute seule selon l'endroit d'ou James tire.
; Cases ajoutees au-dela de la derniere rangee (0 = la vague s'arrete pile
; dessus).
Global Const $SHOUT_ATTACK_COLUMN_CELLS_EXTRA = 2

; Son de la vague, joue avec elle.
Global Const $SHOUT_ATTACK_COLUMN_SFX = "assets/sounds/sfx/103__SFX_explosion03.wav"
; Et la secousse d'ecran qui va avec : trois allers-retours verticaux pile sur la
; duree (onde sinusoidale deterministe, l'ecran revient donc a sa place sans
; saut). Meme profil que le tremblement de la porte de la salle (issue #652).
Global Const $SHOUT_ATTACK_COLUMN_SHAKE_DELTA_Y = 4
Global Const $SHOUT_ATTACK_COLUMN_SHAKE_DURATION_MS = 360
Global Const $SHOUT_ATTACK_COLUMN_SHAKE_OSCILLATIONS = 3

;--- Etat -------------------------------------------------------------------

; Interpolation de l'offset de rendu : point de depart, cible, duree et timer.
; Timer a 0 = aucun offset (hors mise en scene).
Global $g_iShoutAttackOffsetFromX = 0
Global $g_iShoutAttackOffsetFromY = 0
Global $g_iShoutAttackOffsetToX = 0
Global $g_iShoutAttackOffsetToY = 0
Global $g_iShoutAttackOffsetMs = 0
Global $g_hShoutAttackOffsetTimer = 0

;--- Cinematique de James ---------------------------------------------------

Func ShoutAttack_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aShoutAttackSkillIds) - 1
        If Int($g_aShoutAttackSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func ShoutAttack_BuildCutscene($bFlipX)
    ; Le step d'animation tient deja les frames de la charge : on ne fait
    ; patienter James que du reste, pour que la descente parte bien
    ; $SHOUT_ATTACK_CHARGE_HOLD_MS apres le DEBUT de la charge.
    Local $iChargeAnimMs = ($SHOUT_ATTACK_CHARGE_FRAME_LAST - $SHOUT_ATTACK_CHARGE_FRAME_FIRST) * $SHOUT_ATTACK_FRAME_MS
    Local $iChargeWaitMs = $SHOUT_ATTACK_CHARGE_HOLD_MS - $iChargeAnimMs
    If $iChargeWaitMs < 0 Then $iChargeWaitMs = 0

    ; L'orientation vient du point ou James finira par se planter, pas du node
    ; ATTACK qu'il ne fait que traverser. Sans colonne resolvable, on garde celle
    ; calculee par SkillCast.
    Local $iStandX = 0
    Local $iStandY = 0
    If ShoutAttack_GetColumnStandPoint($g_iSkillCastArg1, $iStandX, $iStandY) Then
        $bFlipX = ((Int($g_aStudents[$g_iSkillCastArg1][$STUDENT_WORLD_X]) < $iStandX) ? 1 : 0)
    EndIf

    Local $aSteps[20][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_RESOLVED, "ShoutAttack_ResolveColumnStand", 0, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ShoutAttack_OnCharge", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE_BACK, $SHOUT_ATTACK_CHARGE_FRAME_FIRST, $SHOUT_ATTACK_CHARGE_FRAME_LAST, _
                    $SHOUT_ATTACK_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ShoutAttack_OnLand", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $SHOUT_ATTACK_DESCEND_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_BigAttack"), $SHOUT_ATTACK_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_CALL, "ShoutAttack_OnShoot", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_ONCE, $JAMES_ANIM_SHOOT, 0, $SHOUT_ATTACK_FRAME_MS, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $SHOUT_ATTACK_SHOOT_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ShoutAttack_OnRecenter", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $SHOUT_ATTACK_RETURN_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ShoutAttack_OnColumn", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; Debut de la charge : James decolle et les trois effets partent ensemble.
Func ShoutAttack_OnCharge($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ShoutAttack_StartOffset(0, -$SHOUT_ATTACK_RISE_PX, $SHOUT_ATTACK_RISE_MS)
    ShoutAttack_PlayChargeFx()
EndFunc

; Fin de la charge : James revient au sol.
Func ShoutAttack_OnLand($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ShoutAttack_StartOffset(0, 0, $SHOUT_ATTACK_DESCEND_MS)
EndFunc

; Tir : recul instantane, dans le sens ou James regarde.
Func ShoutAttack_OnShoot($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iOffsetX = $SHOUT_ATTACK_SHOOT_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iOffsetX = -$iOffsetX
    ShoutAttack_StartOffset($iOffsetX, $SHOUT_ATTACK_SHOOT_OFFSET_Y, 0)
EndFunc

; Resorption du recul.
Func ShoutAttack_OnRecenter($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ShoutAttack_StartOffset(0, 0, $SHOUT_ATTACK_RETURN_MS)
EndFunc

; Bouquet final : la vague de colonnes remonte la rangee depuis les pieds de
; James.
Func ShoutAttack_OnColumn($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ShoutAttack_PlayColumnFx($g_iSkillCastArg1)
EndFunc

;--- Calage sur la colonne visee --------------------------------------------

; Point ou James se plante pour tirer. Il ne quitte JAMAIS la lane du node
; ATTACK : il ne fait que glisser dessus, sur le seul axe iso haut-gauche /
; bas-droite, jusqu'a se retrouver devant la colonne visee. Le node ATTACK garde
; donc sa distance aux tables, et seul l'ecart de COLONNE est parcouru.
;
; Le node ne tombe pas sur une case entiere : sa colonne fractionnaire est
; obtenue en inversant la base de la grille (dx = 28r + 14c, dy = -14r + 7c,
; d'ou c = (dx + 2dy) / 28). C'est cet ecart-la, et non un indice arrondi, qui
; est parcouru -- sans quoi James se decalerait d'un demi-pas a chaque lancer.
;
; False quand la colonne n'est pas resolvable (hors classe, cible invalide,
; colonne videe entre-temps) : la mise en scene se joue alors telle quelle,
; depuis le node ATTACK.
Func ShoutAttack_GetColumnStandPoint($iTargetStudent, ByRef $iWorldX, ByRef $iWorldY)
    $iWorldX = 0
    $iWorldY = 0
    If Not Scene_IsSchool() Then Return False
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then Return False
    If Not State_IsStudentActive($iTargetStudent) Then Return False

    Local $iAttackX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK)
    Local $iAttackY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK)

    Local $iOriginX = 0
    Local $iOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iOriginX, $iOriginY)

    Local $iStepX = Int($g_tScene[$SCENE_COLUMN_STEP_X])
    Local $iStepY = Int($g_tScene[$SCENE_COLUMN_STEP_Y])
    Local $iRowStepX = Int($g_tScene[$SCENE_GRID_STEP_X])
    If $iRowStepX = 0 Then Return False

    ; Colonne (fractionnaire) sur laquelle tombe le node ATTACK.
    Local $fAttackCol = (($iAttackX - $iOriginX) + 2 * ($iAttackY - $iOriginY)) / $iRowStepX

    Local $fDeltaCol = Int($g_aStudents[$iTargetStudent][$STUDENT_COL]) + $SHOUT_ATTACK_COLUMN_OFFSET - $fAttackCol
    $iWorldX = Round($iAttackX + $fDeltaCol * $iStepX) + $SHOUT_ATTACK_COLUMN_STAND_OFFSET_X
    $iWorldY = Round($iAttackY + $fDeltaCol * $iStepY) + $SHOUT_ATTACK_COLUMN_STAND_OFFSET_Y
    Return True
EndFunc

; Resolveur du step $TCS_MOVE_RESOLVED : le chemin de marche vers ce point,
; calcule a l'ENTREE du step (et non a la construction des steps -- une table
; peut avoir bouge, un eleve avoir quitte la classe). Un tableau vide laisse
; James ou il est, le step passe alors sans attendre.
Func ShoutAttack_ResolveColumnStand($iArg1 = 0, $iArg2 = 0)
    Local $aPath[0][2]
    Local $iStandX = 0
    Local $iStandY = 0
    If Not ShoutAttack_GetColumnStandPoint($g_iSkillCastArg1, $iStandX, $iStandY) Then Return $aPath

    ReDim $aPath[1][2]
    $aPath[0][0] = $iStandX
    $aPath[0][1] = $iStandY
    Return $aPath
EndFunc

; La vague part de la case de James (l'emetteur descend lui-meme au sol) et
; remonte la colonne jusqu'a la DERNIERE rangee de la classe. Son pas est fixe --
; ($CFG_COLUMN_STEP_X, _Y) par case, une demi-table, valeur du source --, seul le
; NOMBRE de cases est a nous : on le mesure sur l'ecart reel entre James et cette
; derniere case, ce qui etire la vague pile jusqu'a elle d'ou qu'il tire.
; Couleur laissee a la SOURCE de l'effet, comme partout ailleurs.
Func ShoutAttack_PlayColumnFx($iTargetStudent)
    Local $iJamesX = Int($g_tScene[$SCENE_PROF_X])
    Local $iJamesY = Int($g_tScene[$SCENE_PROF_Y])

    Local $iCells = 1
    Local $iLastX = 0
    Local $iLastY = 0
    If ShoutAttack_GetColumnLastCell($iTargetStudent, $iLastX, $iLastY) Then
        ; L'ecart se lit en X : le pas de l'effet y est franc (14 par case) la ou
        ; le Y ne bouge que de 7, et les deux points sont dans le meme repere.
        $iCells = Round(($iLastX - $iJamesX) / $CFG_COLUMN_STEP_X) + 1 + $SHOUT_ATTACK_COLUMN_CELLS_EXTRA
        If $iCells < 1 Then $iCells = 1
    EndIf

    Gfx_PlayAtWorld($TCS_GFX_COLUMN, $iJamesX, $iJamesY + $SHOUT_ATTACK_COLUMN_ANCHOR_OFFSET_Y, $iCells)
    Sound_PlaySfx($SHOUT_ATTACK_COLUMN_SFX)
    TeacherCutscene_StartScreenShake(0, $SHOUT_ATTACK_COLUMN_SHAKE_DELTA_Y, _
            $SHOUT_ATTACK_COLUMN_SHAKE_DURATION_MS, $SHOUT_ATTACK_COLUMN_SHAKE_OSCILLATIONS)
EndFunc

; Case de la derniere rangee de la classe, sur la colonne visee : le bout que la
; vague doit atteindre. Meme repere que le point d'arret de James (meme
; $SHOUT_ATTACK_COLUMN_OFFSET), pour que l'ecart entre les deux soit exact.
Func ShoutAttack_GetColumnLastCell($iTargetStudent, ByRef $iWorldX, ByRef $iWorldY)
    $iWorldX = 0
    $iWorldY = 0
    If Not Scene_IsSchool() Then Return False
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then Return False

    Local $iOriginX = 0
    Local $iOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iOriginX, $iOriginY)

    Local $iRow = $CLASSROOM_LAYOUT_ROWS - 1
    Local $iCol = Int($g_aStudents[$iTargetStudent][$STUDENT_COL]) + $SHOUT_ATTACK_COLUMN_OFFSET
    $iWorldX = $iOriginX + ($iRow * Int($g_tScene[$SCENE_GRID_STEP_X])) + ($iCol * Int($g_tScene[$SCENE_COLUMN_STEP_X]))
    $iWorldY = $iOriginY + ($iRow * Int($g_tScene[$SCENE_GRID_STEP_Y])) + ($iCol * Int($g_tScene[$SCENE_COLUMN_STEP_Y]))
    Return True
EndFunc

; L'anneau au sol reste a l'aplomb des pieds de James (sa position MONDE, que le
; decollage ne touche pas) ; les deux boules, elles, suivent ses mains et sont
; donc comptees depuis les pieds une fois en l'air.
Func ShoutAttack_PlayChargeFx()
    Local $iFeetX = Int($g_tScene[$SCENE_PROF_X])
    Local $iFeetY = Int($g_tScene[$SCENE_PROF_Y])

    ; Couleur laissee a la SOURCE de l'effet, comme partout ailleurs.
    Gfx_PlayAtWorld($TCS_GFX_CHARGE_GROUND, $iFeetX, $iFeetY + $SHOUT_ATTACK_GROUND_ANCHOR_OFFSET_Y)
    Sound_PlaySfx($SHOUT_ATTACK_CHARGE_SFX)

    Local $iHandsY = $iFeetY - $SHOUT_ATTACK_RISE_PX
    Gfx_PlayAtWorld($TCS_GFX_CHARGE_BALL, _
            $iFeetX + $SHOUT_ATTACK_BALL_LEFT_OFFSET_X, $iHandsY + $SHOUT_ATTACK_BALL_LEFT_OFFSET_Y, _
            $SHOUT_ATTACK_BALL_FRAMES)
    Gfx_PlayAtWorld($TCS_GFX_CHARGE_BALL, _
            $iFeetX + $SHOUT_ATTACK_BALL_RIGHT_OFFSET_X, $iHandsY + $SHOUT_ATTACK_BALL_RIGHT_OFFSET_Y, _
            $SHOUT_ATTACK_BALL_FRAMES)
EndFunc

;--- Offset de rendu --------------------------------------------------------

; Arme une interpolation de l'offset courant vers ($iToX, $iToY) en $iMs ms
; (0 = instantane). Le point de depart est l'offset AFFICHE a cet instant : deux
; interpolations qui s'enchainent ne sautent pas.
Func ShoutAttack_StartOffset($iToX, $iToY, $iMs)
    Local $iCurrentX = 0
    Local $iCurrentY = 0
    ShoutAttack_GetRenderOffset($iCurrentX, $iCurrentY)

    $g_iShoutAttackOffsetFromX = $iCurrentX
    $g_iShoutAttackOffsetFromY = $iCurrentY
    $g_iShoutAttackOffsetToX = $iToX
    $g_iShoutAttackOffsetToY = $iToY
    $g_iShoutAttackOffsetMs = $iMs
    $g_hShoutAttackOffsetTimer = TimerInit()
EndFunc

; Decalage de rendu courant, en pixels MONDE (l'appelant l'echelonne). Retourne
; False quand il n'y a rien a decaler -- le cas de toutes les frames hors mise
; en scene, teste par le timer seul.
Func ShoutAttack_GetRenderOffset(ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If $g_hShoutAttackOffsetTimer = 0 Then Return False
    ; Filet : une cinematique peut etre coupee net sans passer par son callback
    ; de fin (RaiseHand, editeur de cinematiques...). L'offset ne survit alors
    ; pas a la mise en scene qui l'a arme, James ne reste pas en l'air.
    If Not TeacherCutscene_IsActive() Then Return False

    Local $fProgress = 1.0
    If $g_iShoutAttackOffsetMs > 0 Then
        $fProgress = TimerDiff($g_hShoutAttackOffsetTimer) / $g_iShoutAttackOffsetMs
        If $fProgress < 0 Then $fProgress = 0
        If $fProgress > 1 Then $fProgress = 1
    EndIf

    ; Round() (et non Int(), qui tronque vers zero et ecraserait les valeurs
    ; negatives, cf. issue #591).
    $iDx = Round($g_iShoutAttackOffsetFromX + ($g_iShoutAttackOffsetToX - $g_iShoutAttackOffsetFromX) * $fProgress)
    $iDy = Round($g_iShoutAttackOffsetFromY + ($g_iShoutAttackOffsetToY - $g_iShoutAttackOffsetFromY) * $fProgress)
    Return ($iDx <> 0 Or $iDy <> 0)
EndFunc

; Cinematique finie ou soldee en cours de route : James est repose a sa place.
Func ShoutAttack_Reset()
    $g_iShoutAttackOffsetFromX = 0
    $g_iShoutAttackOffsetFromY = 0
    $g_iShoutAttackOffsetToX = 0
    $g_iShoutAttackOffsetToY = 0
    $g_iShoutAttackOffsetMs = 0
    $g_hShoutAttackOffsetTimer = 0
EndFunc

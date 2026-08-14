#include-once

; Mise en scene de l'attaque « Sacrifice » ($g_aSacrificeSkillIds, US #908).
; Vingt-quatrieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840), « Debout là-dedans ! »
; (#842), « Grand nettoyage » (#850), « Inculquer » (#852), « La bosse des maths »
; (#854), « Reflechis un peu ! » (#862), « Transfert vital » (#864),
; « Apprentissage avancé » (#866), « Bombe académique » (#868),
; « Contre attaque » (#870), « Documentaire » (#876), « Exercice » (#878),
; « Explication apaisante » (#883), « Grand menage » (#885), « Hypnotisme »
; (#891), « Question vicieuse » (#893) et « Choisir un chouchou » (#904), dont ce
; module reprend la structure : une cinematique branchee sur le pipeline
; SkillCast.
;
; James se charge a blanc, puis se vide sur l'eleve :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers l'eleve vise.
;
;   2. Il se charge : $JAMES_ANIM_CHARGE en entier (5 frames, figee sur la
;      derniere), un Fx_Charge ($SACRIFICE_CHARGE_COLOR) sur lui et un son de
;      charge, tout sur la MEME frame. La pose est tenue jusqu'a
;      $SACRIFICE_CHARGE_HOLD_MS depuis le DEBUT de la charge.
;
;   3. Il pousse la charge : $JAMES_ANIM_CHARGE_BACK en entier (3 frames, figee
;      sur la derniere) et, pendant tout ce temps, il decolle du sol de
;      $SACRIFICE_RISE_PX px. Meme tenue que ci-dessus, comptee depuis le DEBUT
;      de cette seconde charge.
;
;   4. Il se vide : son d'explosion, une gerbe de points jaunes
;      (Fx_DotsExplosion) sur lui, une volee de points (Fx_ProjDots) de sa main
;      vers l'eleve et un Fx_FlashBang. C'est sur cette meme frame qu'il retombe,
;      et il retombe POUSSE : la descente l'amene en
;      ($SACRIFICE_PUSH_OFFSET_X, $SACRIFICE_PUSH_OFFSET_Y) et non a sa place --
;      un seul mouvement, le corps vide qui recule. Il reprend en meme temps sa
;      silhouette de FACE, figee sur la premiere frame de $JAMES_ANIM_CHARGE.
;
;   5. Quand les points touchent l'eleve, $SACRIFICE_DOTS_FLIGHT_MS plus tard :
;      son de gros impact et un second Fx_FlashBang.
;
;   6. La poussee n'est resorbee qu'a la toute fin, une fois les pertes de points
;      tombees : James tient sa pose de vide, puis se remet droit pour repartir au
;      tableau.
;
; Comme toute attaque mise en scene, la perte de points ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; L'id unique du skill vise un eleve UNIQUE (target_type 'student'). Aucune
; reaction dediee de l'eleve touche (hors perimetre de l'US) : il perd ses points
; par le flux habituel. Ce module n'a donc aucune file a tenir -- rien qu'un
; offset de RENDU applique a James, exactement comme « Hurler le cours » : la
; position MONDE de James ne bouge pas d'un pixel (son tri en profondeur et le
; point d'ou partent les effets poses sur lui non plus), seul le dessin est
; decale, et l'offset est interpole par timer sans etat avance par frame.

;--- Constantes -------------------------------------------------------------

; $g_aSacrificeSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Sacrifice_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $SACRIFICE_FRAME_MS = 90

; La premiere charge : $JAMES_ANIM_CHARGE en entier (5 frames), figee sur la
; derniere.
Global Const $SACRIFICE_CHARGE_FRAME_FIRST = 0
Global Const $SACRIFICE_CHARGE_FRAME_LAST = 4
; Temps total de la charge, compte depuis son DEBUT : les frames d'animation sont
; deja consommees par le step $TCS_ANIM_RANGE, on n'attend ensuite que le reste
; (cf. Sacrifice_BuildCutscene).
Global Const $SACRIFICE_CHARGE_HOLD_MS = 500
Global Const $SACRIFICE_CHARGE_SFX = "assets/sounds/sfx/63__SFX_powerUp03.wav"

; La seconde charge : $JAMES_ANIM_CHARGE_BACK en entier (3 frames), figee sur la
; derniere. Meme calcul de tenue que ci-dessus.
Global Const $SACRIFICE_CHARGE_BACK_FRAME_FIRST = 0
Global Const $SACRIFICE_CHARGE_BACK_FRAME_LAST = 2
Global Const $SACRIFICE_CHARGE_BACK_HOLD_MS = 500

; Decollage : hauteur tenue pendant la seconde charge, et duree de la montee /
; de la redescente. Memes valeurs que « Hurler le cours », c'est le meme geste.
Global Const $SACRIFICE_RISE_PX = 5
Global Const $SACRIFICE_RISE_MS = 180
Global Const $SACRIFICE_DESCEND_MS = 150

; La poussee de l'explosion, encaissee en meme temps que la redescente : James ne
; revient pas exactement a sa place, il est repousse. L'axe X est compte dans le
; sens ou il regarde -- il part donc vers la droite quand le sprite est retourne.
; C'est le meme genre de decalage que le recul de tir de « Hurler le cours », a
; ceci pres qu'il n'est pas atteint sec mais parcouru avec la descente : les deux
; sont un seul mouvement, le corps qui retombe en arriere.
Global Const $SACRIFICE_PUSH_OFFSET_X = -2
Global Const $SACRIFICE_PUSH_OFFSET_Y = 1
; La pose de retombee : la PREMIERE frame de $JAMES_ANIM_CHARGE, figee. C'est un
; step $TCS_ANIM_FRAME (instantane, il ne fait pas patienter la cinematique) : la
; pose est donc prise sur la frame meme de l'explosion et tenue jusqu'au retour au
; tableau, ou le step de deplacement la relache.
Global Const $SACRIFICE_LAND_FRAME = 0
; Resorption de la poussee, jouee juste avant le retour au tableau : James tient
; sa pose de vide tout le temps des pertes de points, puis se remet droit pour
; repartir -- sans quoi il marcherait decale jusqu'a ce que SkillCast solde la
; mise en scene.
Global Const $SACRIFICE_RETURN_MS = 100

; Couleur du Fx_Charge : celle de la SOURCE de l'effet, repassee explicitement
; pour que l'appel dise quelle teinte il joue. Un emetteur ne prend pas un ARGB
; libre mais un INDEX de la palette du moteur.
Global Const $SACRIFICE_CHARGE_COLOR = $FX_COL_CHARGE

; L'explosion et la volee de points : le jaune pur, l'entree $FX_COL_RAINDOTS de
; la palette. Les deux bouts partagent la meme teinte, c'est la meme energie qui
; sort de James et file vers l'eleve.
Global Const $SACRIFICE_DOTS_COLOR = $FX_COL_RAINDOTS
Global Const $SACRIFICE_BURST_SFX = "assets/sounds/sfx/101__SFX_explosion02.wav"
Global Const $SACRIFICE_IMPACT_SFX = "assets/sounds/sfx/77__SFX_bigHit02.wav"

; Point de depart des points, compte depuis l'ancre de TETE de James (celle que
; prennent tous les effets joues sur un personnage) : sa main, dans le sens ou il
; regarde. Memes offsets que la volee de « Reflechis un peu ! ».
Global Const $SACRIFICE_DOTS_FROM_OFFSET_X = 6
Global Const $SACRIFICE_DOTS_FROM_OFFSET_Y = 0

; Temps laisse aux points pour couvrir la distance avant l'impact. L'emetteur
; etale ses departs (delai tire jusqu'a $CFG_PROJDOTS_COUNT *
; $CFG_PROJDOTS_DELAY_RATIO frames) : les retardataires arrivent donc apres le
; son d'impact, c'est voulu -- on cale sur les premiers, pas sur les derniers.
Global Const $SACRIFICE_DOTS_FLIGHT_MS = 500

; Les deux voiles plein ecran, celui du depart et celui de l'impact : bien plus
; courts que les 1700 ms du portage, ils doivent claquer et non rester allumes --
; ils tombent a 500 ms d'ecart. Sous $CFG_FLASHBANG_MIN_FPS (20 fps) le voile est
; purement et simplement saute par Tween_FlashBang, garde-fou fidele au source :
; les points et les sons restent, la sequence se degrade sans se casser.
Global Const $SACRIFICE_FLASH_ALPHA = 0.5
Global Const $SACRIFICE_FLASH_MS = 200

;--- Etat -------------------------------------------------------------------

; Interpolation de l'offset de rendu : point de depart, cible, duree et timer.
; Timer a 0 = aucun offset (hors mise en scene).
Global $g_iSacrificeOffsetFromX = 0
Global $g_iSacrificeOffsetFromY = 0
Global $g_iSacrificeOffsetToX = 0
Global $g_iSacrificeOffsetToY = 0
Global $g_iSacrificeOffsetMs = 0
Global $g_hSacrificeOffsetTimer = 0

;--- Cinematique de James ---------------------------------------------------

Func Sacrifice_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aSacrificeSkillIds) - 1
        If Int($g_aSacrificeSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func Sacrifice_BuildCutscene($bFlipX)
    ; Les steps d'animation tiennent deja les frames de leur plage : on ne fait
    ; patienter James que du reste, pour que chaque temps soit bien compte depuis
    ; le DEBUT du geste qui le precede.
    Local $iChargeWaitMs = $SACRIFICE_CHARGE_HOLD_MS _
            - (($SACRIFICE_CHARGE_FRAME_LAST - $SACRIFICE_CHARGE_FRAME_FIRST) * $SACRIFICE_FRAME_MS)
    If $iChargeWaitMs < 0 Then $iChargeWaitMs = 0

    Local $iChargeBackWaitMs = $SACRIFICE_CHARGE_BACK_HOLD_MS _
            - (($SACRIFICE_CHARGE_BACK_FRAME_LAST - $SACRIFICE_CHARGE_BACK_FRAME_FIRST) * $SACRIFICE_FRAME_MS)
    If $iChargeBackWaitMs < 0 Then $iChargeBackWaitMs = 0

    Local $aSteps[19][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Sacrifice_OnCharge", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE, $SACRIFICE_CHARGE_FRAME_FIRST, $SACRIFICE_CHARGE_FRAME_LAST, _
                    $SACRIFICE_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Sacrifice_OnChargeBack", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE_BACK, $SACRIFICE_CHARGE_BACK_FRAME_FIRST, _
                    $SACRIFICE_CHARGE_BACK_FRAME_LAST, $SACRIFICE_FRAME_MS, _
                    $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeBackWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Sacrifice_OnBurst", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_CHARGE, $SACRIFICE_LAND_FRAME, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $SACRIFICE_DOTS_FLIGHT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Sacrifice_OnImpact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Sacrifice_OnRecenter", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $SACRIFICE_RETURN_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; Debut de la premiere charge : l'aura et le son partent ensemble. James est
; encore au sol, l'aura est donc posee sur son ancre de tete telle quelle.
Func Sacrifice_OnCharge($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($SACRIFICE_CHARGE_SFX)
    Sacrifice_PlayCharge()
EndFunc

; Debut de la seconde charge : James decolle et tient sa hauteur jusqu'a
; l'explosion.
Func Sacrifice_OnChargeBack($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sacrifice_StartOffset(0, -$SACRIFICE_RISE_PX, $SACRIFICE_RISE_MS)
EndFunc

; L'explosion : le son, la gerbe sur James, la volee vers l'eleve et le voile,
; tout sur la meme frame. C'est aussi la frame ou James retombe -- et il retombe
; POUSSE, la descente et la poussee etant un seul et meme mouvement.
Func Sacrifice_OnBurst($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($SACRIFICE_BURST_SFX)
    Sacrifice_PlayBurst($g_iSkillCastArg1)
    Gfx_PlayScreen($TCS_GFX_FLASH_BANG, -1, $SACRIFICE_FLASH_ALPHA, $SACRIFICE_FLASH_MS)

    Local $iPushX = $SACRIFICE_PUSH_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iPushX = -$iPushX
    Sacrifice_StartOffset($iPushX, $SACRIFICE_PUSH_OFFSET_Y, $SACRIFICE_DESCEND_MS)
EndFunc

; Les points touchent l'eleve : gros impact et second voile.
Func Sacrifice_OnImpact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($SACRIFICE_IMPACT_SFX)
    Gfx_PlayScreen($TCS_GFX_FLASH_BANG, -1, $SACRIFICE_FLASH_ALPHA, $SACRIFICE_FLASH_MS)
EndFunc

; Juste avant de repartir : la poussee est resorbee, James se remet droit.
Func Sacrifice_OnRecenter($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sacrifice_StartOffset(0, 0, $SACRIFICE_RETURN_MS)
EndFunc

;--- Effets -----------------------------------------------------------------

; L'aura de charge, posee sur l'ancre de TETE de James : c'est celle que prennent
; tous les effets joues sur un personnage, et celle qu'attend l'emetteur.
Func Sacrifice_PlayCharge()
    If Not Scene_IsSchool() Then Return

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return

    Gfx_PlayAtWorld($TCS_GFX_CHARGE, $iHeadX, $iHeadY, 0, $SACRIFICE_CHARGE_COLOR)
EndFunc

; L'explosion sur James et la volee vers l'eleve. James est EN L'AIR a cet
; instant (sa redescente ne fait que commencer) : les deux effets sont donc
; comptes depuis son ancre de tete remontee de $SACRIFICE_RISE_PX, la ou le
; joueur le voit. Son ancre monde, elle, n'a pas bouge -- c'est tout l'interet
; d'un offset de rendu.
;
; La volee part de sa main, dans le sens ou il regarde, et arrive sur l'ancre de
; l'eleve. SANS ease : c'est le defaut de l'emetteur, les points filent droit.
; Sans cible resolvable (ce que SkillCast n'interdit pas), seule l'explosion est
; jouee.
Func Sacrifice_PlayBurst($iTargetStudent)
    If Not Scene_IsSchool() Then Return

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return
    $iHeadY -= $SACRIFICE_RISE_PX

    Gfx_PlayAtWorld($TCS_GFX_DOTS_EXPLOSION, $iHeadX, $iHeadY, 0, $SACRIFICE_DOTS_COLOR)

    Local $iToX = 0
    Local $iToY = 0
    If Not Gfx_GetStudentAnchorPoint($iTargetStudent, $iToX, $iToY) Then Return

    Local $iFromOffsetX = $SACRIFICE_DOTS_FROM_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iFromOffsetX = -$iFromOffsetX
    Local $iFromX = Gfx_WorldToLayerX($iHeadX + $iFromOffsetX)
    Local $iFromY = Gfx_WorldToLayerY($iHeadY + $SACRIFICE_DOTS_FROM_OFFSET_Y)

    Gfx_PlayFromTo($TCS_GFX_PROJ_DOTS, $iFromX, $iFromY, $iToX, $iToY, $SACRIFICE_DOTS_COLOR)
EndFunc

;--- Offset de rendu --------------------------------------------------------

; Arme une interpolation de l'offset courant vers ($iToX, $iToY) en $iMs ms (0 =
; instantane). Le point de depart est l'offset AFFICHE a cet instant : deux
; interpolations qui s'enchainent ne sautent pas.
Func Sacrifice_StartOffset($iToX, $iToY, $iMs)
    Local $iCurrentDx = 0
    Local $iCurrentDy = 0
    Sacrifice_GetRenderOffset($iCurrentDx, $iCurrentDy)

    $g_iSacrificeOffsetFromX = $iCurrentDx
    $g_iSacrificeOffsetFromY = $iCurrentDy
    $g_iSacrificeOffsetToX = $iToX
    $g_iSacrificeOffsetToY = $iToY
    $g_iSacrificeOffsetMs = $iMs
    $g_hSacrificeOffsetTimer = TimerInit()
EndFunc

; Decalage de rendu courant, en pixels MONDE (l'appelant l'echelonne). Retourne
; False quand il n'y a rien a decaler -- le cas de toutes les frames hors mise en
; scene, teste par le timer seul.
Func Sacrifice_GetRenderOffset(ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If $g_hSacrificeOffsetTimer = 0 Then Return False
    ; Filet : une cinematique peut etre coupee net sans passer par son callback de
    ; fin (RaiseHand, editeur de cinematiques...). L'offset ne survit alors pas a
    ; la mise en scene qui l'a arme, James ne reste pas en l'air.
    If Not TeacherCutscene_IsActive() Then Return False

    Local $fProgress = 1.0
    If $g_iSacrificeOffsetMs > 0 Then
        $fProgress = TimerDiff($g_hSacrificeOffsetTimer) / $g_iSacrificeOffsetMs
        If $fProgress < 0 Then $fProgress = 0
        If $fProgress > 1 Then $fProgress = 1
    EndIf

    ; Round() (et non Int(), qui tronque vers zero et ecraserait les valeurs
    ; negatives, cf. issue #591).
    $iDx = Round($g_iSacrificeOffsetFromX + ($g_iSacrificeOffsetToX - $g_iSacrificeOffsetFromX) * $fProgress)
    $iDy = Round($g_iSacrificeOffsetFromY + ($g_iSacrificeOffsetToY - $g_iSacrificeOffsetFromY) * $fProgress)
    Return ($iDx <> 0 Or $iDy <> 0)
EndFunc

; Cinematique finie ou soldee en cours de route : James est repose a sa place.
Func Sacrifice_Reset()
    $g_iSacrificeOffsetFromX = 0
    $g_iSacrificeOffsetFromY = 0
    $g_iSacrificeOffsetToX = 0
    $g_iSacrificeOffsetToY = 0
    $g_iSacrificeOffsetMs = 0
    $g_hSacrificeOffsetTimer = 0
EndFunc

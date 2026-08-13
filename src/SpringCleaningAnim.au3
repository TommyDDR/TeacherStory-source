#include-once

; Mise en scene du skill « Grand menage » (id $g_aSpringCleaningSkillIds, US #885).
; Dix-huitieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840), « Debout là-dedans ! »
; (#842), « Grand nettoyage » (#850), « La bosse des maths » (#854),
; « Reflechis un peu ! » (#862), « Transfert vital » (#864), « Bombe academique »
; (#868), « Contre attaque » (#870), « Documentaire » (#876), « Exercice » (#878)
; et « Explication apaisante » (#883), dont ce module reprend la structure : une
; cinematique branchee sur le pipeline SkillCast d'un cote, une machine a etats
; avancee par frame de l'autre.
;
; « Grand menage » (rangee) et « Grand nettoyage » (colonne, BigCleanupAnim.au3,
; #850) ont exactement les memes effets de jeu et le meme souffle de depart, mais
; PAS la meme mise en scene : ici la pose de charge n'est pas tenue, l'averse est
; jaune et chaque eleve prend un flash. Les deux modules restent donc separes.
;
; James souffle un coup de vent sur la rangee, puis l'averse lave les eleves :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers la rangee visee.
;
;   2. Il charge : $JAMES_ANIM_CHARGE en entier (5 frames, figee sur la
;      derniere), et AU MEME INSTANT un Fx_AirWave devant lui plus
;      45__SFX_windShort.wav. La bande de veste au vent souffle pendant toute la
;      pose sans que ce module ne l'arme : le rendu la joue sur toute
;      $JAMES_ANIM_CHARGE (US #848). La charge est SYNCHRONE : rien ne part avant
;      sa derniere frame, et l'averse ne suit qu'apres un battement de
;      $SPRING_CLEANING_POST_CHARGE_MS.
;
;   3. L'averse tombe eleve par eleve, de gauche a droite,
;      $BAND_EFFECT_TO_EFFECT_MS d'ecart : un Fx_RainLines JAUNE sur la tete de
;      chacun, un flash court et 80__SFX_bigHit04.wav. Le son est rejoue avant la
;      fin du precedent : les voix se superposent depuis l'US #846, il n'y a rien
;      a etaler ici.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies. L'effet lui-meme (retrait d'un etat
; negatif et d'un point d'ennui) est pose eleve par eleve a la MEME cadence par
; le pipeline de skills (etalement des effets non offensifs d'une bande, #844) :
; l'averse et la vague d'icones balayent donc la rangee dans le meme sens, a
; 500 ms d'intervalle.
;
; La direction du souffle est FIXE ($FX_DIR_UP_RIGHT, le dir 0 de l'US) : seul
; le point de depart suit l'orientation de James, pose devant lui.

;--- Constantes -------------------------------------------------------------

; $g_aSpringCleaningSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; SpringCleaning_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $SPRING_CLEANING_FRAME_MS = 90

; La charge : $JAMES_ANIM_CHARGE en entier (5 frames), figee sur la derniere. Le
; step $TCS_ANIM_RANGE la joue de maniere BLOQUANTE, les 4 intervalles consomment
; donc 360 ms avant la suite.
Global Const $SPRING_CLEANING_CHARGE_FRAME_FIRST = 0
Global Const $SPRING_CLEANING_CHARGE_FRAME_LAST = 4
; Battement entre la derniere frame de la charge et la premiere averse : la pose
; finale doit se voir, sans rester tenue a vide.
Global Const $SPRING_CLEANING_POST_CHARGE_MS = 250

; Le souffle, lance en meme temps que la charge.
Global Const $SPRING_CLEANING_WIND_SFX = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SPRING_CLEANING_WIND_DIR = $FX_DIR_UP_RIGHT
; Point de depart du souffle, compte depuis l'ancre de TETE de James (celle que
; prennent tous les effets joues sur un personnage) : devant lui, dans le sens ou
; il regarde. airWave descend lui-meme son lot de $CFG_AIRWAVE_OFFSET_Y, il n'y a
; pas de correction de hauteur a ajouter ici.
Global Const $SPRING_CLEANING_WIND_OFFSET_X = 12
Global Const $SPRING_CLEANING_WIND_OFFSET_Y = 0

; L'averse : un lot par eleve, a la cadence des effets de bande (#844) pour
; tomber en phase avec la vague d'effets qui la suit.
Global Const $SPRING_CLEANING_RAIN_SFX = "assets/sounds/sfx/80__SFX_bigHit04.wav"
Global Const $SPRING_CLEANING_RAIN_TO_RAIN_MS = $BAND_EFFECT_TO_EFFECT_MS
; Le jaune de l'averse. Un emetteur ne prend pas un ARGB libre mais un INDEX de
; palette : $FX_COL_RAINDOTS est l'entree 0xFFFF00, le jaune pur demande. La
; couleur source de rainLines ($FX_COL_RAINLINES, orange) ne conviendrait pas.
Global Const $SPRING_CLEANING_RAIN_COLOR = $FX_COL_RAINDOTS
; Le flash qui ponctue chaque averse : plein ecran, bien plus court que les
; 1700 ms du portage pour ne pas noyer la rangee -- il doit claquer entre deux
; eleves, pas rester allume. Sous $CFG_FLASHBANG_MIN_FPS (20 fps) le voile est
; purement et simplement saute par Tween_FlashBang, garde-fou fidele au source :
; l'averse et le son restent, la sequence se degrade sans se casser.
Global Const $SPRING_CLEANING_FLASH_ALPHA = 0.5
Global Const $SPRING_CLEANING_FLASH_MS = 200

;--- Etat -------------------------------------------------------------------

; La file des eleves arroses (ordre geometrique, gauche -> droite), le rang du
; prochain a recevoir son averse et l'horloge depuis la precedente.
Global $g_aSpringCleaningStudents[0]
Global $g_iSpringCleaningNextIndex = 0
Global $g_fSpringCleaningRainMs = 0

;--- Cinematique de James ---------------------------------------------------

Func SpringCleaning_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aSpringCleaningSkillIds) - 1
        If Int($g_aSpringCleaningSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func SpringCleaning_BuildCutscene($bFlipX)
    Local $aSteps[12][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SpringCleaning_OnWind", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE, $SPRING_CLEANING_CHARGE_FRAME_FIRST, _
                    $SPRING_CLEANING_CHARGE_FRAME_LAST, $SPRING_CLEANING_FRAME_MS, _
                    $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $SPRING_CLEANING_POST_CHARGE_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SpringCleaning_OnRain", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SpringCleaning_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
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

; Le souffle, lance avec la premiere frame de la charge.
Func SpringCleaning_OnWind($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($SPRING_CLEANING_WIND_SFX)
    SpringCleaning_PlayWind()
EndFunc

; L'averse : la file est armee sur la rangee visee, le premier eleve est arrose
; tout de suite.
Func SpringCleaning_OnRain($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SpringCleaning_StartRain($g_iSkillCastSkillId, $g_iSkillCastArg1)
EndFunc

; Le souffle part devant James, a hauteur de son ancre de tete. Son offset X est
; compte dans le sens ou il regarde ; sa DIRECTION, elle, ne bouge pas. Couleur
; laissee a la SOURCE de l'effet, comme partout ailleurs.
Func SpringCleaning_PlayWind()
    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return

    Local $iWindX = $SPRING_CLEANING_WIND_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iWindX = -$iWindX

    Gfx_PlayAtWorld($TCS_GFX_AIRWAVE, $iHeadX + $iWindX, $iHeadY + $SPRING_CLEANING_WIND_OFFSET_Y, _
            $SPRING_CLEANING_WIND_DIR)
EndFunc

;--- Averse sur la rangee ---------------------------------------------------

Func SpringCleaning_IsActive()
    Return (UBound($g_aSpringCleaningStudents) > 0)
EndFunc

; Step WAIT_CALL : vrai quand le dernier eleve de la rangee a recu son averse.
; C'est ce qui separe les deux moities de la sequence -- les Fx d'abord, puis
; $ATTACK_FX_TO_LOSS_MS plus tard l'application de l'effet. On n'attend pas que
; les traits aient fini de tomber : un lot de rainLines vit bien plus longtemps
; que la cadence, les averses se chevauchent, c'est voulu.
Func SpringCleaning_AreFxDone()
    Return Not SpringCleaning_IsActive()
EndFunc

; Arme la file. Le skill vise une RANGEE : elle rejoue la resolution du pipeline
; d'effets depuis la meme ancre, dans le meme ordre geometrique -- l'averse
; balaye donc exactement les eleves qui recevront l'effet, et dans le meme sens.
; Sans cible resolvable rien n'est joue -- l'effet, lui, reste applique.
Func SpringCleaning_StartRain($iSkillId, $iAnchorStudent)
    SpringCleaning_Reset()
    If Not Scene_IsSchool() Then Return

    Local $aTargets[0]
    If Not Skills_ResolveSelectedTargets($iSkillId, $iAnchorStudent, $aTargets) Then Return
    If Not Skills_FilterFavoriteSleepingTargets($iSkillId, $aTargets) Then Return
    Skills_OrderSequencedTargets($iSkillId, $iAnchorStudent, $aTargets)
    If UBound($aTargets) = 0 Then Return

    $g_aSpringCleaningStudents = $aTargets
    $g_iSpringCleaningNextIndex = 0
    $g_fSpringCleaningRainMs = 0
    ; Le premier eleve tout de suite : la cadence separe les averses ENTRE elles,
    ; elle ne retarde pas la premiere.
    SpringCleaning_PlayRainOnNext()
EndFunc

Func SpringCleaning_Update()
    If Not SpringCleaning_IsActive() Then Return
    If Not Scene_IsSchool() Then
        SpringCleaning_Reset()
        Return
    EndIf

    $g_fSpringCleaningRainMs += $g_tEngine[$ENGINE_DELTA_MS]
    ; Boucle et non simple test : a tres bas framerate, une frame peut couvrir
    ; plusieurs cadences -- la rangee finit alors de se vider sans prendre une
    ; frame de plus par eleve.
    While SpringCleaning_IsActive() And $g_fSpringCleaningRainMs >= $SPRING_CLEANING_RAIN_TO_RAIN_MS
        $g_fSpringCleaningRainMs -= $SPRING_CLEANING_RAIN_TO_RAIN_MS
        SpringCleaning_PlayRainOnNext()
    WEnd
EndFunc

; Arrose l'eleve suivant de la file, et solde la file quand c'etait le dernier.
; La file ne porte que des eleves actifs (le pipeline de skills les a deja
; filtres) : le test n'est qu'un filet pour un eleve devenu invalide entre
; l'armement et son tour, qui laisse alors un trou dans la vague.
Func SpringCleaning_PlayRainOnNext()
    Local $iStudent = Int($g_aSpringCleaningStudents[$g_iSpringCleaningNextIndex])
    $g_iSpringCleaningNextIndex += 1

    If $iStudent >= 0 And $iStudent < UBound($g_aStudents) And State_IsStudentActive($iStudent) Then
        ; rainLines attend la TETE de l'eleve, l'ancre par defaut d'un effet pose
        ; sur un eleve : aucun offset a regler.
        Gfx_PlayAtStudent($TCS_GFX_RAIN_LINES, $iStudent, 0, 0, 0, $SPRING_CLEANING_RAIN_COLOR)
        ; Le flash accompagne l'averse, pas l'inverse : il est plus court que la
        ; cadence, le voile precedent est donc toujours eteint quand le suivant
        ; arrive -- le garde-fou « un flash faible n'ecrase pas un flash fort en
        ; cours » de Tween_FlashBang ne se declenche jamais ici.
        Gfx_PlayScreen($TCS_GFX_FLASH_BANG, -1, $SPRING_CLEANING_FLASH_ALPHA, $SPRING_CLEANING_FLASH_MS)
        Sound_PlaySfx($SPRING_CLEANING_RAIN_SFX)
    EndIf

    If $g_iSpringCleaningNextIndex >= UBound($g_aSpringCleaningStudents) Then SpringCleaning_Reset()
EndFunc

; Sequence finie ou soldee en cours de route. L'averse est purement visuelle et
; ne touche pas les eleves : il n'y a rien a leur rendre, seulement la file a
; vider.
Func SpringCleaning_Reset()
    ReDim $g_aSpringCleaningStudents[0]
    $g_iSpringCleaningNextIndex = 0
    $g_fSpringCleaningRainMs = 0
EndFunc

; Nouveau cours : la file vise l'ancienne classe, on la jette sans jouer.
Func SpringCleaning_ResetForNewCourse()
    SpringCleaning_Reset()
EndFunc

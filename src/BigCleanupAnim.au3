#include-once

; Mise en scene du skill « Grand nettoyage » (id $g_aBigCleanupSkillIds, US #850).
; Dixieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840) et
; « Debout là-dedans ! » (#842), dont ce module reprend la structure : une
; cinematique branchee sur le pipeline SkillCast d'un cote, une machine a etats
; avancee par frame de l'autre.
;
; James souffle un coup de vent sur la colonne, puis l'averse lave les eleves :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers la colonne visee.
;
;   2. Il charge : $JAMES_ANIM_CHARGE en entier (5 frames, figee sur la
;      derniere), et AU MEME INSTANT un Fx_AirWave devant lui plus
;      45__SFX_windShort.wav. La bande de veste au vent souffle pendant toute la
;      pose sans que ce module ne l'arme : le rendu la joue sur toute
;      $JAMES_ANIM_CHARGE (US #848). La pose est tenue jusqu'a
;      $BIG_CLEANUP_CHARGE_HOLD_MS depuis le DEBUT de la charge.
;
;   3. L'averse tombe eleve par eleve, du 1er rang au dernier,
;      $BAND_EFFECT_TO_EFFECT_MS d'ecart : un Fx_RainLines sur la tete de chacun
;      et 80__SFX_bigHit04.wav. Le son est rejoue avant la fin du precedent : les
;      voix se superposent depuis l'US #846, il n'y a rien a etaler ici.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies. L'effet lui-meme (retrait d'un etat
; negatif et d'un point d'ennui) est pose eleve par eleve a la MEME cadence par
; le pipeline de skills (etalement des effets non offensifs d'une bande, #844,
; etendu au ciblage colonne par cette US) : l'averse et la vague d'icones
; balayent donc la colonne dans le meme sens, a 500 ms d'intervalle.
;
; La direction du souffle est FIXE ($FX_DIR_UP_RIGHT, le dir 0 de l'US) : seul
; le point de depart suit l'orientation de James, pose devant lui.

;--- Constantes -------------------------------------------------------------

; $g_aBigCleanupSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; BigCleanup_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $BIG_CLEANUP_FRAME_MS = 90

; La charge : $JAMES_ANIM_CHARGE en entier (5 frames), figee sur la derniere.
Global Const $BIG_CLEANUP_CHARGE_FRAME_FIRST = 0
Global Const $BIG_CLEANUP_CHARGE_FRAME_LAST = 4
; Temps total de la charge, compte depuis son DEBUT : les frames d'animation sont
; deja consommees par le step $TCS_ANIM_RANGE, on n'attend ensuite que le reste
; (cf. BigCleanup_BuildCutscene). C'est ce temps qui dit quand l'averse tombe.
; Il est court : le souffle est un effet bref, la pose ne doit pas rester tenue a
; vide entre lui et la premiere averse. Les 4 frames d'animation en occupent deja
; 360 ms, il ne reste donc qu'un souffle de battement apres la pose finale.
Global Const $BIG_CLEANUP_CHARGE_HOLD_MS = 500

; Le souffle, lance en meme temps que la charge.
Global Const $BIG_CLEANUP_WIND_SFX = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $BIG_CLEANUP_WIND_DIR = $FX_DIR_UP_RIGHT
; Point de depart du souffle, compte depuis l'ancre de TETE de James (celle que
; prennent tous les effets joues sur un personnage) : devant lui, dans le sens ou
; il regarde. airWave descend lui-meme son lot de $CFG_AIRWAVE_OFFSET_Y, il n'y a
; pas de correction de hauteur a ajouter ici.
Global Const $BIG_CLEANUP_WIND_OFFSET_X = 12
Global Const $BIG_CLEANUP_WIND_OFFSET_Y = 0

; L'averse : un lot par eleve, a la cadence des effets de bande (#844) pour
; tomber en phase avec la vague d'effets qui la suit.
Global Const $BIG_CLEANUP_RAIN_SFX = "assets/sounds/sfx/80__SFX_bigHit04.wav"
Global Const $BIG_CLEANUP_RAIN_TO_RAIN_MS = $BAND_EFFECT_TO_EFFECT_MS

;--- Etat -------------------------------------------------------------------

; La file des eleves arroses (ordre geometrique, 1er rang -> dernier), le rang du
; prochain a recevoir son averse et l'horloge depuis la precedente.
Global $g_aBigCleanupStudents[0]
Global $g_iBigCleanupNextIndex = 0
Global $g_fBigCleanupRainMs = 0

;--- Cinematique de James ---------------------------------------------------

Func BigCleanup_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aBigCleanupSkillIds) - 1
        If Int($g_aBigCleanupSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func BigCleanup_BuildCutscene($bFlipX)
    ; Le step d'animation tient deja les frames de la charge : on ne fait patienter
    ; James que du reste, pour que l'averse parte bien
    ; $BIG_CLEANUP_CHARGE_HOLD_MS apres le DEBUT de la charge.
    Local $iChargeAnimMs = ($BIG_CLEANUP_CHARGE_FRAME_LAST - $BIG_CLEANUP_CHARGE_FRAME_FIRST) _
            * $BIG_CLEANUP_FRAME_MS
    Local $iChargeWaitMs = $BIG_CLEANUP_CHARGE_HOLD_MS - $iChargeAnimMs
    If $iChargeWaitMs < 0 Then $iChargeWaitMs = 0

    Local $aSteps[12][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "BigCleanup_OnWind", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE, $BIG_CLEANUP_CHARGE_FRAME_FIRST, _
                    $BIG_CLEANUP_CHARGE_FRAME_LAST, $BIG_CLEANUP_FRAME_MS, _
                    $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "BigCleanup_OnRain", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "BigCleanup_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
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
Func BigCleanup_OnWind($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($BIG_CLEANUP_WIND_SFX)
    BigCleanup_PlayWind()
EndFunc

; L'averse : la file est armee sur la colonne visee, le premier eleve est arrose
; tout de suite.
Func BigCleanup_OnRain($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    BigCleanup_StartRain($g_iSkillCastSkillId, $g_iSkillCastArg1)
EndFunc

; Le souffle part devant James, a hauteur de son ancre de tete. Son offset X est
; compte dans le sens ou il regarde ; sa DIRECTION, elle, ne bouge pas. Couleur
; laissee a la SOURCE de l'effet, comme partout ailleurs.
Func BigCleanup_PlayWind()
    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return

    Local $iWindX = $BIG_CLEANUP_WIND_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iWindX = -$iWindX

    Gfx_PlayAtWorld($TCS_GFX_AIRWAVE, $iHeadX + $iWindX, $iHeadY + $BIG_CLEANUP_WIND_OFFSET_Y, _
            $BIG_CLEANUP_WIND_DIR)
EndFunc

;--- Averse sur la colonne --------------------------------------------------

Func BigCleanup_IsActive()
    Return (UBound($g_aBigCleanupStudents) > 0)
EndFunc

; Step WAIT_CALL : vrai quand le dernier eleve de la colonne a recu son averse.
; C'est ce qui separe les deux moities de la sequence -- les Fx d'abord, puis
; $ATTACK_FX_TO_LOSS_MS plus tard l'application de l'effet. On n'attend pas que
; les traits aient fini de tomber : un lot de rainLines vit bien plus longtemps
; que la cadence, les averses se chevauchent, c'est voulu.
Func BigCleanup_AreFxDone()
    Return Not BigCleanup_IsActive()
EndFunc

; Arme la file. Le skill vise une COLONNE : elle rejoue la resolution du pipeline
; d'effets depuis la meme ancre (le 1er rang de la colonne cliquee), dans le meme
; ordre geometrique -- l'averse balaye donc exactement les eleves qui recevront
; l'effet, et dans le meme sens.
; Sans cible resolvable rien n'est joue -- l'effet, lui, reste applique.
Func BigCleanup_StartRain($iSkillId, $iAnchorStudent)
    BigCleanup_Reset()
    If Not Scene_IsSchool() Then Return

    Local $aTargets[0]
    If Not Skills_ResolveSelectedTargets($iSkillId, $iAnchorStudent, $aTargets) Then Return
    If Not Skills_FilterFavoriteSleepingTargets($iSkillId, $aTargets) Then Return
    Skills_OrderSequencedTargets($iSkillId, $iAnchorStudent, $aTargets)
    If UBound($aTargets) = 0 Then Return

    $g_aBigCleanupStudents = $aTargets
    $g_iBigCleanupNextIndex = 0
    $g_fBigCleanupRainMs = 0
    ; Le premier eleve tout de suite : la cadence separe les averses ENTRE elles,
    ; elle ne retarde pas la premiere.
    BigCleanup_PlayRainOnNext()
EndFunc

Func BigCleanup_Update()
    If Not BigCleanup_IsActive() Then Return
    If Not Scene_IsSchool() Then
        BigCleanup_Reset()
        Return
    EndIf

    $g_fBigCleanupRainMs += $g_tEngine[$ENGINE_DELTA_MS]
    ; Boucle et non simple test : a tres bas framerate, une frame peut couvrir
    ; plusieurs cadences -- la colonne finit alors de se vider sans prendre une
    ; frame de plus par eleve.
    While BigCleanup_IsActive() And $g_fBigCleanupRainMs >= $BIG_CLEANUP_RAIN_TO_RAIN_MS
        $g_fBigCleanupRainMs -= $BIG_CLEANUP_RAIN_TO_RAIN_MS
        BigCleanup_PlayRainOnNext()
    WEnd
EndFunc

; Arrose l'eleve suivant de la file, et solde la file quand c'etait le dernier.
; La file ne porte que des eleves actifs (le pipeline de skills les a deja
; filtres) : le test n'est qu'un filet pour un eleve devenu invalide entre
; l'armement et son tour, qui laisse alors un trou dans la vague.
Func BigCleanup_PlayRainOnNext()
    Local $iStudent = Int($g_aBigCleanupStudents[$g_iBigCleanupNextIndex])
    $g_iBigCleanupNextIndex += 1

    If $iStudent >= 0 And $iStudent < UBound($g_aStudents) And State_IsStudentActive($iStudent) Then
        ; rainLines attend la TETE de l'eleve, l'ancre par defaut d'un effet pose
        ; sur un eleve : aucun offset a regler. Couleur laissee a la SOURCE.
        Gfx_PlayAtStudent($TCS_GFX_RAIN_LINES, $iStudent)
        Sound_PlaySfx($BIG_CLEANUP_RAIN_SFX)
    EndIf

    If $g_iBigCleanupNextIndex >= UBound($g_aBigCleanupStudents) Then BigCleanup_Reset()
EndFunc

; Sequence finie ou soldee en cours de route. L'averse est purement visuelle et
; ne touche pas les eleves : il n'y a rien a leur rendre, seulement la file a
; vider.
Func BigCleanup_Reset()
    ReDim $g_aBigCleanupStudents[0]
    $g_iBigCleanupNextIndex = 0
    $g_fBigCleanupRainMs = 0
EndFunc

; Nouveau cours : la file vise l'ancienne classe, on la jette sans jouer.
Func BigCleanup_ResetForNewCourse()
    BigCleanup_Reset()
EndFunc

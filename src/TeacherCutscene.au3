#include-once

; Moteur de cinematiques scriptees pour le prof.
; Une cinematique est un tableau 2D dont chaque ligne est un step.
; col 0 = type ($TCS_*), col 1..5 = parametres specifiques au type.
;
; Resolveur : fonction de signature
;     Func MyResolver($iArg1, $iArg2)
; retourne un tableau Nx2 [x, y] (au moins 1 point) ou un tableau vide.
; Pour MOVE_RESOLVED seul le dernier point est utilise.
; Pour MOVE_PATH tous les points sont parcourus en sequence.

Global Enum _
        $TCS_END = 0, _
        $TCS_WAIT, _
        $TCS_FACE, _
        $TCS_ANIM, _
        $TCS_MOVE_TO, _
        $TCS_MOVE_REL, _
        $TCS_MOVE_RESOLVED, _
        $TCS_MOVE_PATH, _
        $TCS_FLOAT_TEXT, _
        $TCS_BURST, _
        $TCS_HP_DELTA, _
        $TCS_SAY, _
        $TCS_SPLASH_SCREEN, _
        $TCS_CHARACTER_SHAKE, _
        $TCS_SCREEN_SHAKE, _
        $TCS_FADE, _
        $TCS_TELEPORT, _
        $TCS_CALL, _
        $TCS_SET_FLAG, _
        $TCS_MOVE_NODE, _
        $TCS_BURST_AT, _
        $TCS_SHOCKWAVE, _
        $TCS_HOP, _
        $TCS_SPRITE_OVERRIDE, _
        $TCS_SCENE_FADE, _
        $TCS_CAMERA_JUMP, _
        $TCS_CAMERA_TRAVEL, _
        $TCS_JUMP_NODE, _
        $TCS_ANIM_ONCE, _
        $TCS_OVERLAY, _
        $TCS_TAP_TEXT, _
        $TCS_SOUND, _
        $TCS_ANIM_RANGE, _
        $TCS_ANIM_LOOP, _
        $TCS_WAIT_CALL, _
        $TCS_ANIM_FRAME, _
        $TCS_PULL

; Modes de lecture du step $TCS_ANIM_RANGE (col 5) :
;   FORWARD = joue start_frame -> end_frame une fois puis fige sur end_frame
;   LOOP    = boucle start_frame -> end_frame pendant duration_ms (col 6)
;   REVERSE = joue end_frame -> start_frame (a l'envers) puis fige sur start_frame
Global Enum _
        $TCS_ANIM_RANGE_FORWARD = 0, _
        $TCS_ANIM_RANGE_LOOP, _
        $TCS_ANIM_RANGE_REVERSE

Global Enum _
        $TCS_FADE_OUT = 0, _
        $TCS_FADE_IN

; Actions du step $TCS_SOUND (col 1) :
;   SFX           = joue un effet ponctuel (chemin relatif en col 2)
;   MUSIC_PAUSE   = met en pause la musique d'ambiance
;   MUSIC_RESUME  = reprend la musique d'ambiance
Global Enum _
        $TCS_SOUND_SFX = 0, _
        $TCS_SOUND_MUSIC_PAUSE, _
        $TCS_SOUND_MUSIC_RESUME

; Position du calque overlay ($TCS_OVERLAY) par rapport au HUD.
Global Enum _
        $TCS_OVERLAY_UNDER_HUD = 0, _
        $TCS_OVERLAY_OVER_HUD

Global Enum _
        $TCS_BURST_ANCHOR_HEAD = 0, _
        $TCS_BURST_ANCHOR_FEET, _
        $TCS_BURST_ANCHOR_POINT, _
        $TCS_BURST_ANCHOR_NODE

Global Enum _
        $TCS_SHOCKWAVE_AT_PROF = 0, _
        $TCS_SHOCKWAVE_AT_POINT, _
        $TCS_SHOCKWAVE_AT_NODE

; Habillage de la bulle de James : BubbleStyleRules.au3, dessin SpeechBubble.au3.
Global Const $TCS_SPLASH_DEFAULT_COLOR = 0xFFD64C42
Global Const $TCS_SPLASH_OUTLINE_COLOR = $COLOR_BLACK
Global Const $TCS_SPLASH_FONT_SIZE = 3    ; niveau de font ($FONT_LARGE+1 ~= 48px)
Global Const $TCS_SPLASH_OUTLINE_THICKNESS = 4

; Bord d'entree du splash : NONE = comportement historique (centre, pas de
; slide), sinon le texte glisse depuis le bord choisi.
Global Enum _
        $TCS_SPLASH_EDGE_NONE = 0, _
        $TCS_SPLASH_EDGE_LEFT, _
        $TCS_SPLASH_EDGE_RIGHT, _
        $TCS_SPLASH_EDGE_TOP, _
        $TCS_SPLASH_EDGE_BOTTOM

; Mode du splash quand un bord d'entree est defini :
; CENTER = slide jusqu'au centre puis sortie en fondu en repartant vers le
;          bord d'origine ; EDGE = s'arrete pres du bord puis fondu sur place.
Global Enum _
        $TCS_SPLASH_MODE_CENTER = 0, _
        $TCS_SPLASH_MODE_EDGE

Global Const $TCS_SPLASH_SLIDE_IN_MS = 100
Global Const $TCS_SPLASH_FADE_OUT_MS = 1000
Global Const $TCS_SPLASH_EDGE_MARGIN_PX = 20
; En MODE_CENTER, sortie : le texte continue de quelques pixels dans la
; meme direction que le slide-in initial (pas de retour vers le bord) tout
; en s'estompant.
Global Const $TCS_SPLASH_FADE_OUT_DRIFT_PX = 10

; 8 colonnes : type ($TCS_*) + 6 parametres historiques, plus une 7e colonne
; de parametre ajoutee pour $TCS_TAP_TEXT (texte/couleur/node/dx/dy/repet/scatter).
; Les litteraux de cinematique existants (qui ne remplissent que 6 ou 7 elements)
; restent valides : AutoIt complete les colonnes manquantes par "".
Global Const $TCS_COLS = 8
; Constantes du texte "tap" flottant ($TCS_TAP_TEXT) : voir main.au3
; ($TCS_TAP_TEXT_LIFE_MS / RISE_PX / FONT_SIZE / STAGGER_MS), declarees la-bas
; car referencees par le rendu (RenderTeacher.au3) inclus avant ce fichier.

Global $g_aTeacherCutsceneSteps[0][$TCS_COLS]
Global $g_iTeacherCutsceneStepCount = 0
Global $g_iTeacherCutsceneIndex = -1
Global $g_hTeacherCutsceneStepTimer = 0
Global $g_bTeacherCutsceneStepEntered = False
Global $g_sTeacherCutsceneCallback = ""

; True pendant TeacherCutscene_SkipToEnd (fermeture du jeu) : signale aux
; callbacks de fin qu'aucune UI ne peut etre presentee (cf. SkillChoice_Open).
Global $g_bTeacherCutsceneSkipToEnd = False

; Etat des overlays actifs (SAY / SPLASH_SCREEN).
Global $g_sTeacherCutsceneSayText = ""
; Bulle a GAUCHE de James, pointeur sur son bord droit (Iso.ambiant(str, left)
; de l'original) : les phrases de cours au tableau (issue #1179).
Global $g_bTeacherCutsceneSayLeft = False
Global $g_hTeacherCutsceneSayTimer = 0
Global $g_iTeacherCutsceneSayDurationMs = 0
; Temps pendant lequel la bouche de James remue pour la replique en cours
; (0,8 image par caractere, issue #1291). 0 : il ne parle pas.
Global $g_fTeacherCutsceneTalkMs = 0
; Habillage de la bulle SAY courante : 0 = couleurs par defaut ($TCS_SAY_*).
; Un step SAY peut imposer un fond (col 4) et une couleur de texte (col 5),
; cf. l'annonce d'objet de collection (US #745).
Global $g_iTeacherCutsceneSayBgColor = 0
; Type de la bulle ($BUBBLE_KIND_*) : say, ambiant (au tableau) ou event (bulle
; muette ou d'evenement). Le tampon distingue deux repliques successives
; identiques (SpeechBubble_Submit).
Global $g_iTeacherCutsceneSayKind = $BUBBLE_KIND_SAY
Global $g_iTeacherCutsceneSayStamp = 0
; Bulle muette (col 6 = $TCS_SAY_SILENT) : indication pour le joueur, James ne
; prononce rien, sa bouche reste donc immobile.
Global $g_bTeacherCutsceneSaySilent = False
Global $g_sTeacherCutsceneSplashText = ""
Global $g_iTeacherCutsceneSplashColor = $TCS_SPLASH_DEFAULT_COLOR
Global $g_iTeacherCutsceneSplashOutlineColor = $TCS_SPLASH_OUTLINE_COLOR
Global $g_hTeacherCutsceneSplashTimer = 0
Global $g_iTeacherCutsceneSplashDurationMs = 0
Global $g_iTeacherCutsceneSplashEdge = $TCS_SPLASH_EDGE_NONE
Global $g_iTeacherCutsceneSplashMode = $TCS_SPLASH_MODE_CENTER

; Override du frame_ms de l'animation James pendant la cutscene.
; 0 = pas d'override (timing par defaut de Teacher_UpdateAnimationFrame).
Global $g_iTeacherCutsceneAnimFrameMs = 0

; Pour le step MOVE_* en cours : True = Teacher_MoveTowardTarget force
; WALK_FACE / WALK_BACK comme d'habitude ; False = on conserve l'animation
; en cours (definie par le dernier step ANIM par exemple). Default True
; pour preserver le comportement par defaut de la marche.
Global $g_bTeacherCutsceneMoveUsesWalkAnim = True

; Multiplicateur de vitesse appliquee a Teacher_MoveTowardTarget pendant le
; step MOVE_* en cours. 1.0 = vitesse normale, 2.0 = 2x plus rapide, etc.
Global $g_fTeacherCutsceneMoveSpeedMult = 1.0

; Etat des shakes actifs (CHARACTER / SCREEN). Le tremblement est aleatoire
; dans la plage [-delta, +delta] sur chaque axe, applique chaque frame.
Global $g_iTeacherCutsceneCharShakeDeltaX = 0
Global $g_iTeacherCutsceneCharShakeDeltaY = 0
Global $g_hTeacherCutsceneCharShakeTimer = 0
Global $g_iTeacherCutsceneCharShakeDurationMs = 0
Global $g_iTeacherCutsceneScreenShakeDeltaX = 0
Global $g_iTeacherCutsceneScreenShakeDeltaY = 0
Global $g_hTeacherCutsceneScreenShakeTimer = 0
Global $g_iTeacherCutsceneScreenShakeDurationMs = 0
; Retard avant le debut du tremblement (le « 200 >> shake() » de l'original).
Global $g_iTeacherCutsceneScreenShakeDelayMs = 0
; Tirage courant du tremblement : l'image Flash (30 i/s) qu'il couvre et ses
; ecarts, gardes jusqu'a l'image suivante (issue #1502).
Global $g_iTeacherCutsceneScreenShakeSample = -1
Global $g_iTeacherCutsceneScreenShakeSampleX = 0
Global $g_iTeacherCutsceneScreenShakeSampleY = 0

; Etat du fade du personnage en cours. Persiste entre les steps : un
; FADE_OUT laisse James invisible jusqu'au prochain FADE_IN ou Stop.
; $g_fTeacherCutsceneCharAlpha 1.0 = pleinement visible, 0.0 = invisible.
Global $g_fTeacherCutsceneCharAlpha = 1.0
Global $g_iTeacherCutsceneFadeDirection = $TCS_FADE_OUT
Global $g_iTeacherCutsceneFadeDurationMs = 0
Global $g_hTeacherCutsceneFadeTimer = 0
; Fondu de James lance hors step (TeacherCutscene_StartCharFade) : il court
; pendant les steps suivants (TeacherCutscene_UpdateAsyncOverlays).
Global $g_hTeacherCutsceneCharFadeTimer = 0
Global $g_iTeacherCutsceneCharFadeMs = 0
Global $g_fTeacherCutsceneCharFadeFrom = 1.0
Global $g_fTeacherCutsceneCharFadeTo = 1.0

; Etat du HOP en cours (saut sur place vertical, courbe sin). Le offset
; Y applique au sprite varie de 0 a -height puis revient a 0 sur la duree.
Global $g_iTeacherCutsceneHopHeight = 0
Global $g_iTeacherCutsceneHopDurationMs = 0
Global $g_hTeacherCutsceneHopTimer = 0

; Override du sprite James : asset_id non zero remplace le rendu spritesheet
; par l'asset donne (centre sur la position du sprite). Un offset XY optionnel
; peut etre porte par le step. Persiste jusqu'au prochain TCS_SPRITE_OVERRIDE
; 0 ou Stop.
Global $g_iTeacherCutsceneSpriteOverrideAsset = 0
Global $g_iTeacherCutsceneSpriteOverrideOffsetX = 0
Global $g_iTeacherCutsceneSpriteOverrideOffsetY = 0

; Frame d'animation figee : quand True, Teacher_UpdateAnimationFrame ne fait
; plus avancer le frame courant. Utilise par TCS_JUMP_NODE (fige sur le frame
; courant pendant le saut) et TCS_ANIM_ONCE (pilote le frame manuellement).
Global $g_bTeacherCutsceneAnimFrozen = False

; Frame joue a l'iteration precedente d'un step $TCS_ANIM_LOOP : sert a ne semer
; le tap-text (ex. "Bip") qu'une seule fois par ENTREE dans la frame declencheuse.
Global $g_iTeacherCutsceneAnimLoopPrevFrame = -1
; Nombre de tap-texts deja semes par le step $TCS_ANIM_LOOP courant : sert au
; decalage horizontal cyclique (n%3)*5px pour eviter la superposition parfaite.
Global $g_iTeacherCutsceneAnimLoopTapCount = 0

; Etat du saut parabolique (TCS_JUMP_NODE) en cours : depart, cible (node
; resolu en coord monde), duree et hauteur d'arc.
Global $g_iTeacherCutsceneJumpStartX = 0
Global $g_iTeacherCutsceneJumpStartY = 0
Global $g_iTeacherCutsceneJumpTargetX = 0
Global $g_iTeacherCutsceneJumpTargetY = 0
; Hors classe (US #1165) : point ou James glisse une fois arrive sur la case
; d'un repere (le pull de l'original sur un meuble).
Global $g_bTeacherCutsceneGlidePending = False
Global $g_fTeacherCutsceneGlideX = 0
Global $g_fTeacherCutsceneGlideY = 0
Global $g_iTeacherCutsceneJumpDurationMs = 0
Global $g_iTeacherCutsceneJumpArc = 0
Global $g_hTeacherCutsceneJumpTimer = 0

; Glisse en cours d'un step $TCS_PULL (le t.pull de l'original, issue #1348) :
; depart, cible et duree. Elle court pendant les steps suivants.
Global $g_bTeacherCutscenePullActive = False
Global $g_fTeacherCutscenePullFromX = 0
Global $g_fTeacherCutscenePullFromY = 0
Global $g_fTeacherCutscenePullToX = 0
Global $g_fTeacherCutscenePullToY = 0
Global $g_iTeacherCutscenePullDurationMs = 0
Global $g_iTeacherCutscenePullSceneType = -1
Global $g_hTeacherCutscenePullTimer = 0

; Etat du fade de scene complet (overlay opaque par dessus la game view).
; Persiste entre les steps : OUT laisse l'overlay opaque jusqu'au prochain IN.
; Alpha 1.0 = overlay totalement opaque, 0.0 = transparent (invisible).
Global $g_fTeacherCutsceneSceneFadeAlpha = 0.0
Global $g_iTeacherCutsceneSceneFadeColor = 0x000000
Global $g_iTeacherCutsceneSceneFadeDirection = $TCS_FADE_OUT
Global $g_iTeacherCutsceneSceneFadeDurationMs = 0
Global $g_hTeacherCutsceneSceneFadeTimer = 0

; Etat du calque overlay ($TCS_OVERLAY) : couche de couleur semi-opaque
; dessinee soit sous le HUD ($TCS_OVERLAY_UNDER_HUD), soit au dessus
; ($TCS_OVERLAY_OVER_HUD). Persiste entre les steps comme le scene fade :
; sert notamment a "eteindre la lumiere" pendant la cinematique du coucher.
; Alpha cible 0.0..1.0 ; pendant un fondu on interpole de Start vers Target.
Global $g_iTeacherCutsceneOverlayPosition = $TCS_OVERLAY_UNDER_HUD
Global $g_iTeacherCutsceneOverlayColor = 0x000000
Global $g_fTeacherCutsceneOverlayAlpha = 0.0
Global $g_fTeacherCutsceneOverlayAlphaStart = 0.0
Global $g_fTeacherCutsceneOverlayAlphaTarget = 0.0
Global $g_iTeacherCutsceneOverlayDurationMs = 0
Global $g_hTeacherCutsceneOverlayTimer = 0

; Fondu enchaine de l'original (fx.crossFade(col, fade, gap) : un voile plein
; ecran monte a 1 en $fade ms, tient, et redescend a 0 en $fade ms a partir de
; $gap + $fade ms). Joue par le verbe $SKS_CROSSFADE des partitions (« Anecdote
; captivante », « Documentaire »). Dessine sous le HUD par-dessus la scene, en
; melange normal : la couche d'effets du moteur de particules est additive, un
; voile noir y serait invisible (issue #1175 : il y sortait blanc).
Global $g_iTeacherCutsceneCrossFadeColor = 0x000000
Global $g_iTeacherCutsceneCrossFadeMs = 0
Global $g_iTeacherCutsceneCrossFadeGapMs = 0
Global $g_hTeacherCutsceneCrossFadeTimer = 0

Func TeacherCutscene_IsActive()
    Return ($g_iTeacherCutsceneIndex >= 0)
EndFunc

; Vrai si la cinematique en cours est celle qui se terminera par $sCallbackName.
Func TeacherCutscene_IsRunningWithCallback($sCallbackName)
    Return TeacherCutscene_IsActive() And ($g_sTeacherCutsceneCallback == $sCallbackName)
EndFunc

; Vrai quand une bulle SAY est affichee. Couvre les SAY synchrones comme async,
; la bulle etant portee par $g_sTeacherCutsceneSayText jusqu'a son expiration.
Func TeacherCutscene_IsSaying()
    Return ($g_sTeacherCutsceneSayText <> "")
EndFunc

; Vrai quand James PRONONCE la replique affichee : declenche l'animation de
; bouche (issue #549). Une bulle muette ($TCS_SAY_SILENT) ou d'evenement affiche
; une indication au joueur sans que James parle. Sa bouche ne remue pas tant que
; la bulle est la, mais 0,8 image par caractere (cd "talking" de l'original,
; issue #1291) : elle se referme avant que la bulle ne parte.
Func TeacherCutscene_IsSayingAloud()
    If Not TeacherCutscene_IsSaying() Or $g_bTeacherCutsceneSaySilent Then Return False
    ; Bulle posee sans horloge : pas de duree a compter, il parle.
    If $g_hTeacherCutsceneSayTimer = 0 Then Return ($g_fTeacherCutsceneTalkMs > 0)
    Return BubbleRules_IsTalking(TimerDiff($g_hTeacherCutsceneSayTimer), $g_fTeacherCutsceneTalkMs)
EndFunc

; Affiche une bulle SAY sans passer par un script de cutscene : permet a une
; replique d'etre jouee depuis un step CALL de la cinematique en cours (issue
; #684), la ou TeacherCutscene_Start ecraserait la cutscene active.
; $bEvent : bulle d'evenement (t.event de l'original), pas une parole.
; $bLeft : bulle a gauche de James (TeacherBoardSay).
; Sans duree donnee, celle de l'original pour ce type de bulle (issue #1291) :
; event, ambiant (la bulle a gauche est celle de teacher.ambiant) ou say.
Func TeacherCutscene_ShowSayBubble($sLine, $iDurationMs, $bEvent = False, $bLeft = False)
    If $sLine = "" Then Return
    If $iDurationMs <= 0 Then
        If $bEvent Then
            $iDurationMs = BubbleRules_EventMs($sLine)
        ElseIf $bLeft Then
            $iDurationMs = BubbleRules_AmbiantMs($sLine)
        Else
            $iDurationMs = TeacherCutscene_SayDurationMs($sLine)
        EndIf
    EndIf
    ; Habillage par defaut : une bulle posee hors script ne doit pas heriter des
    ; couleurs d'un step SAY precedent.
    $g_iTeacherCutsceneSayBgColor = 0
    $g_bTeacherCutsceneSaySilent = False
    TeacherCutscene_SetSayText($sLine, Not $bEvent)
    $g_bTeacherCutsceneSayLeft = $bLeft
    If $bEvent Then
        $g_iTeacherCutsceneSayKind = $BUBBLE_KIND_EVENT
    ElseIf $bLeft Then
        $g_iTeacherCutsceneSayKind = $BUBBLE_KIND_AMBIANT
    EndIf
    $g_iTeacherCutsceneSayDurationMs = $iDurationMs
    $g_hTeacherCutsceneSayTimer = TimerInit()
EndFunc

; Seul point qui pose le texte de la bulle de James. Une parole ($bSpoken) passe
; par le chapeau porte : sous le casque du templier, elle devient un
; marmonnement (issue #1154). Une bulle d'evenement ou muette n'est pas une
; parole : elle reste lisible, comme t.event dans l'original. La duree de la
; bulle se compte sur la replique d'origine : la deformation garde ses mots.
Func TeacherCutscene_SetSayText($sLine, $bSpoken)
    If $bSpoken Then $sLine = TeacherSpeech_ForHat($sLine, $g_sSelectedHat, "TeacherCutscene_PickMumble")
    $g_sTeacherCutsceneSayText = $sLine
    ; La bouche compte sur le texte affiche (str = distortSpeech(str) avant le
    ; cd "talking" de l'original).
    $g_fTeacherCutsceneTalkMs = $bSpoken ? BubbleRules_TalkMs($sLine) : 0
    $g_bTeacherCutsceneSayLeft = False
    $g_iTeacherCutsceneSayKind = $BUBBLE_KIND_SAY
    $g_iTeacherCutsceneSayStamp = SpeechBubble_NewStamp()
EndFunc

; Marmonnement qui remplace un mot sous le casque du templier.
Func TeacherCutscene_PickMumble($bLong)
    Return L10n_Random(TeacherSpeech_MumbleGroup($bLong))
EndFunc

Func TeacherCutscene_Start(ByRef $aSteps, $sCallbackName = "")
    TeacherCutscene_Stop()
    Local $iCount = UBound($aSteps)
    If $iCount <= 0 Then Return
    If UBound($aSteps, 2) < $TCS_COLS Then Return

    Local $aLocal[$iCount][$TCS_COLS]
    For $i = 0 To $iCount - 1
        For $j = 0 To $TCS_COLS - 1
            $aLocal[$i][$j] = $aSteps[$i][$j]
        Next
    Next
    $g_aTeacherCutsceneSteps = $aLocal
    $g_iTeacherCutsceneStepCount = $iCount
    $g_iTeacherCutsceneIndex = 0
    $g_bTeacherCutsceneStepEntered = False
    $g_sTeacherCutsceneCallback = $sCallbackName
    $g_hTeacherCutsceneStepTimer = TimerInit()
EndFunc

Func TeacherCutscene_Stop()
    ; Une glisse encore en route est soldee : James ne reste pas a mi-chemin.
    TeacherCutscene_FinishPull()
    $g_iTeacherCutsceneIndex = -1
    $g_iTeacherCutsceneStepCount = 0
    $g_bTeacherCutsceneStepEntered = False
    $g_sTeacherCutsceneCallback = ""
    $g_sTeacherCutsceneSayText = ""
    $g_hTeacherCutsceneSayTimer = 0
    $g_iTeacherCutsceneSayDurationMs = 0
    $g_iTeacherCutsceneSayBgColor = 0
    $g_iTeacherCutsceneSayKind = $BUBBLE_KIND_SAY
    $g_bTeacherCutsceneSaySilent = False
    $g_sTeacherCutsceneSplashText = ""
    $g_hTeacherCutsceneSplashTimer = 0
    $g_iTeacherCutsceneSplashDurationMs = 0
    $g_iTeacherCutsceneAnimFrameMs = 0
    $g_bTeacherCutsceneMoveUsesWalkAnim = True
    $g_fTeacherCutsceneMoveSpeedMult = 1.0
    $g_hTeacherCutsceneCharShakeTimer = 0
    $g_iTeacherCutsceneCharShakeDurationMs = 0
    $g_hTeacherCutsceneScreenShakeTimer = 0
    $g_iTeacherCutsceneScreenShakeDurationMs = 0
    $g_fTeacherCutsceneCharAlpha = 1.0
    $g_hTeacherCutsceneCharFadeTimer = 0
    $g_hTeacherCutsceneFadeTimer = 0
    $g_iTeacherCutsceneFadeDurationMs = 0
    $g_iTeacherCutsceneHopHeight = 0
    $g_iTeacherCutsceneHopDurationMs = 0
    $g_hTeacherCutsceneHopTimer = 0
    $g_iTeacherCutsceneSpriteOverrideAsset = 0
    $g_iTeacherCutsceneSpriteOverrideOffsetX = 0
    $g_iTeacherCutsceneSpriteOverrideOffsetY = 0
    $g_bTeacherCutsceneAnimFrozen = False
    $g_iTeacherCutsceneAnimLoopPrevFrame = -1
    $g_iTeacherCutsceneAnimLoopTapCount = 0
    $g_iTeacherCutsceneJumpDurationMs = 0
    $g_hTeacherCutsceneJumpTimer = 0
    ; Calque overlay : reset complet au stop d'une cutscene (contrairement au
    ; scene fade, on ne veut pas qu'un assombrissement persiste sur la scene
    ; suivante). Une cutscene qui veut conserver le calque doit le re-poser.
    $g_iTeacherCutsceneOverlayPosition = $TCS_OVERLAY_UNDER_HUD
    $g_iTeacherCutsceneOverlayColor = 0x000000
    $g_fTeacherCutsceneOverlayAlpha = 0.0
    $g_fTeacherCutsceneOverlayAlphaStart = 0.0
    $g_fTeacherCutsceneOverlayAlphaTarget = 0.0
    $g_iTeacherCutsceneOverlayDurationMs = 0
    $g_hTeacherCutsceneOverlayTimer = 0
    ; $g_fTeacherCutsceneSceneFadeAlpha N'EST PAS reset ici : il persiste entre
    ; cutscenes pour permettre une fade out -> transition de scene -> fade in
    ; orchestree sur deux cutscenes successives sans cut brusque entre les deux.
    $g_hTeacherCutsceneSceneFadeTimer = 0
    $g_iTeacherCutsceneSceneFadeDurationMs = 0
    ScenePath_ClearCurrentPath()
    NavClass_TeacherCancel()
EndFunc

; Renvoie True si un shake de personnage est actif et fournit l'offset
; (decalage X/Y aleatoire) a appliquer au rendu du sprite.
Func TeacherCutscene_GetCharShakeOffset(ByRef $iOffsetX, ByRef $iOffsetY)
    $iOffsetX = 0
    $iOffsetY = 0
    If $g_hTeacherCutsceneCharShakeTimer = 0 Then Return False
    If TimerDiff($g_hTeacherCutsceneCharShakeTimer) >= $g_iTeacherCutsceneCharShakeDurationMs Then Return False
    If $g_iTeacherCutsceneCharShakeDeltaX > 0 Then
        $iOffsetX = Random(-$g_iTeacherCutsceneCharShakeDeltaX, $g_iTeacherCutsceneCharShakeDeltaX, 1)
    EndIf
    If $g_iTeacherCutsceneCharShakeDeltaY > 0 Then
        $iOffsetY = Random(-$g_iTeacherCutsceneCharShakeDeltaY, $g_iTeacherCutsceneCharShakeDeltaY, 1)
    EndIf
    Return True
EndFunc

; Renvoie l'alpha (0.0..1.0) a appliquer au sprite de James pendant un
; fade actif. Renvoie 1.0 si aucun fade en cours.
Func TeacherCutscene_GetCharAlpha()
    Return $g_fTeacherCutsceneCharAlpha
EndFunc

; fl_visible de l'original (Iso.setVisible) : James apparait ou disparait en
; fondu lineaire de $iMs, sans retenir la cinematique. $iMs <= 0 : d'un coup.
Func TeacherCutscene_StartCharFade($bVisible, $iMs)
    Local $fTo = ($bVisible ? 1.0 : 0.0)
    If $iMs <= 0 Then
        $g_fTeacherCutsceneCharAlpha = $fTo
        $g_hTeacherCutsceneCharFadeTimer = 0
        Return
    EndIf
    $g_fTeacherCutsceneCharFadeFrom = $g_fTeacherCutsceneCharAlpha
    $g_fTeacherCutsceneCharFadeTo = $fTo
    $g_iTeacherCutsceneCharFadeMs = $iMs
    $g_hTeacherCutsceneCharFadeTimer = TimerInit()
EndFunc

; Renvoie l'offset Y du HOP en cours (negatif = vers le haut). Courbe sin(pi * t/duration)
; * height : 0 a t=0, -height a mi-parcours, 0 a la fin. Renvoie 0 si pas de hop actif.
Func TeacherCutscene_GetHopOffsetY()
    If $g_hTeacherCutsceneHopTimer = 0 Then Return 0
    If $g_iTeacherCutsceneHopDurationMs <= 0 Then Return 0
    Local $iElapsed = TimerDiff($g_hTeacherCutsceneHopTimer)
    If $iElapsed >= $g_iTeacherCutsceneHopDurationMs Then Return 0
    Local $fT = $iElapsed / $g_iTeacherCutsceneHopDurationMs
    Return -Round(Sin(3.14159265 * $fT) * $g_iTeacherCutsceneHopHeight)
EndFunc

; Renvoie l'asset_id qui remplace le sprite James, ou 0 si pas d'override.
Func TeacherCutscene_GetSpriteOverrideAsset()
    Return $g_iTeacherCutsceneSpriteOverrideAsset
EndFunc

; Renvoie l'offset XY a appliquer au sprite override de James.
Func TeacherCutscene_GetSpriteOverrideOffset(ByRef $iOffsetX, ByRef $iOffsetY)
    $iOffsetX = $g_iTeacherCutsceneSpriteOverrideOffsetX
    $iOffsetY = $g_iTeacherCutsceneSpriteOverrideOffsetY
EndFunc

; Renvoie True + (alpha 0..1, color RGB) si un fade de scene est actif (alpha > 0),
; permettant au rendu d'appliquer un overlay opaque sur la game view.
Func TeacherCutscene_GetSceneFadeOverlay(ByRef $fAlpha, ByRef $iColor)
    $fAlpha = $g_fTeacherCutsceneSceneFadeAlpha
    $iColor = $g_iTeacherCutsceneSceneFadeColor
    Return ($fAlpha > 0.0)
EndFunc

; Renvoie True + (alpha 0..1, color RGB) si le calque overlay ($TCS_OVERLAY)
; est actif (alpha > 0) ET correspond a la position demandee (sous/sur HUD).
Func TeacherCutscene_GetOverlay($iPosition, ByRef $fAlpha, ByRef $iColor)
    $fAlpha = $g_fTeacherCutsceneOverlayAlpha
    $iColor = $g_iTeacherCutsceneOverlayColor
    Return ($fAlpha > 0.0 And $g_iTeacherCutsceneOverlayPosition = $iPosition)
EndFunc

; --- Resorption d'un fade de scene orphelin ---------------------------------
; Le fade de scene persiste volontairement apres TeacherCutscene_Stop : les
; enchainements legitimes le reprennent dans la MEME frame (callback de fin ->
; changement de scene -> cutscene suivante qui le re-force), ou le laissent
; pose derriere un ecran plein ecran qui ne dessine pas la game view (choix de
; skill apres le coucher). Mais si plus personne ne le pilote alors que le jeu
; tourne (bilan de fin de cours, cutscene stoppee par l'editeur...), il
; resterait affiche pour toujours : apres une courte grace, il se resorbe seul
; en fondu. Toute reprise (nouvelle cutscene, ForceSceneFadeOverlay) rearme la
; grace.
Global Const $TCS_SCENE_FADE_ORPHAN_GRACE_MS = 250
Global Const $TCS_SCENE_FADE_ORPHAN_RESORB_MS = 800
Global $g_hTeacherCutsceneSceneFadeOrphanTimer = 0
Global $g_fTeacherCutsceneSceneFadeOrphanStartAlpha = 0.0

; Force explicitement l'overlay de fade de scene. Utilise pour demarrer une
; nouvelle cutscene de fade in sur une scene fraichement chargee sans flash.
Func TeacherCutscene_ForceSceneFadeOverlay($fAlpha, $iColor)
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf
    $g_fTeacherCutsceneSceneFadeAlpha = $fAlpha
    $g_iTeacherCutsceneSceneFadeColor = Int($iColor)
    ; Pose explicite : on repart d'une grace neuve avant toute resorption.
    $g_hTeacherCutsceneSceneFadeOrphanTimer = 0
EndFunc

; Appele chaque frame par Game_Update, quelle que soit la scene / l'ecran.
Func TeacherCutscene_UpdateOrphanSceneFade()
    If TeacherCutscene_IsActive() Or $g_fTeacherCutsceneSceneFadeAlpha <= 0.0 Then
        ; Une cutscene pilote le fade, ou il n'y a rien a resorber.
        $g_hTeacherCutsceneSceneFadeOrphanTimer = 0
        Return
    EndIf

    ; Animations coupees (US #1075) : pas de grace ni de fondu. Les reprises
    ; legitimes ont lieu dans la frame meme ou la cinematique s'est arretee : a
    ; celle-ci, une nouvelle cinematique tournerait deja.
    If Anim_IsDisabled() Then
        $g_fTeacherCutsceneSceneFadeAlpha = 0.0
        Return
    EndIf

    If $g_hTeacherCutsceneSceneFadeOrphanTimer = 0 Then
        $g_hTeacherCutsceneSceneFadeOrphanTimer = TimerInit()
        $g_fTeacherCutsceneSceneFadeOrphanStartAlpha = $g_fTeacherCutsceneSceneFadeAlpha
        Return
    EndIf

    Local $fElapsed = TimerDiff($g_hTeacherCutsceneSceneFadeOrphanTimer) - $TCS_SCENE_FADE_ORPHAN_GRACE_MS
    If $fElapsed <= 0 Then Return
    Local $fRatio = $fElapsed / $TCS_SCENE_FADE_ORPHAN_RESORB_MS
    If $fRatio >= 1 Then
        $g_fTeacherCutsceneSceneFadeAlpha = 0.0
        $g_hTeacherCutsceneSceneFadeOrphanTimer = 0
    Else
        $g_fTeacherCutsceneSceneFadeAlpha = $g_fTeacherCutsceneSceneFadeOrphanStartAlpha * (1.0 - $fRatio)
    EndIf
EndFunc

; Lit la col 4 d'un step MOVE_* et configure le multiplicateur de vitesse.
; col = 0 (defaut) -> 1.0x, col = N (>0) -> Nx.
Func TeacherCutscene_ApplyMoveSpeed($iIdx)
    Local $fMult = Number($g_aTeacherCutsceneSteps[$iIdx][4])
    If $fMult <= 0 Then $fMult = 1.0
    $g_fTeacherCutsceneMoveSpeedMult = $fMult
EndFunc

; Renvoie le multiplicateur de vitesse a appliquer pendant un step MOVE_*.
Func TeacherCutscene_GetMoveSpeedMult()
    Return $g_fTeacherCutsceneMoveSpeedMult
EndFunc

; Arme un shake d'ecran (step $TCS_SCREEN_SHAKE, verbe $SKS_SHAKE, porte de
; l'arrivee en classe...). Forme unique, celle de l'original (issue #1183) :
; Manager.shake() = tween TShakeBoth, cf. SkillScoreUnits_ShakeBothOffset.
; $iDelayMs : le tremblement ne commence qu'apres ce retard.
Func TeacherCutscene_StartScreenShake($iDeltaX, $iDeltaY, $iDurationMs, $iDelayMs = 0)
    ; Manager.shake : `if( !Const.LOWQ || fps<25 )` (issue #1297).
    If Not QualityRules_ScreenShakeAllowed(Quality_IsLow(), Quality_GetFps()) Then Return
    $g_iTeacherCutsceneScreenShakeDeltaX = $iDeltaX
    $g_iTeacherCutsceneScreenShakeDeltaY = $iDeltaY
    $g_iTeacherCutsceneScreenShakeDurationMs = $iDurationMs
    $g_iTeacherCutsceneScreenShakeDelayMs = ($iDelayMs > 0) ? $iDelayMs : 0
    $g_hTeacherCutsceneScreenShakeTimer = TimerInit()
    $g_iTeacherCutsceneScreenShakeSample = -1
EndFunc

; Renvoie True si un shake d'ecran est actif et fournit l'offset : un ecart tire
; a chaque image du SWF (30 i/s, quelle que soit la cadence du rendu, issue
; #1502), dans les deux sens, sous l'enveloppe TShakeBoth (part de la moitie,
; culmine vers le milieu, retombe a 0 a l'echeance).
Func TeacherCutscene_GetScreenShakeOffset(ByRef $iOffsetX, ByRef $iOffsetY)
    $iOffsetX = 0
    $iOffsetY = 0
    If $g_hTeacherCutsceneScreenShakeTimer = 0 Then Return False
    Local $iElapsed = TimerDiff($g_hTeacherCutsceneScreenShakeTimer) - $g_iTeacherCutsceneScreenShakeDelayMs
    If $iElapsed < 0 Then Return False
    If $iElapsed >= $g_iTeacherCutsceneScreenShakeDurationMs Then Return False

    Local $iSample = CameraRules_ShakeSampleIndex($iElapsed)
    If $iSample <> $g_iTeacherCutsceneScreenShakeSample Then
        $g_iTeacherCutsceneScreenShakeSample = $iSample
        $g_iTeacherCutsceneScreenShakeSampleX = 0
        $g_iTeacherCutsceneScreenShakeSampleY = 0
        Local $fT = CameraRules_ShakeSampleMs($iSample) / $g_iTeacherCutsceneScreenShakeDurationMs
        If $g_iTeacherCutsceneScreenShakeDeltaX > 0 Then
            $g_iTeacherCutsceneScreenShakeSampleX = SkillScoreUnits_ShakeBothOffset($g_iTeacherCutsceneScreenShakeDeltaX, $fT, Random(), Random(0, 1, 1))
        EndIf
        If $g_iTeacherCutsceneScreenShakeDeltaY > 0 Then
            $g_iTeacherCutsceneScreenShakeSampleY = SkillScoreUnits_ShakeBothOffset($g_iTeacherCutsceneScreenShakeDeltaY, $fT, Random(), Random(0, 1, 1))
        EndIf
    EndIf
    $iOffsetX = $g_iTeacherCutsceneScreenShakeSampleX
    $iOffsetY = $g_iTeacherCutsceneScreenShakeSampleY
    Return True
EndFunc

; Expire les overlays async (SAY / SPLASH_SCREEN) independamment du step
; en cours. Permet a une popup async de survivre pendant qu'un autre step
; (MOVE, WAIT, ...) est joue, et de disparaitre au bout de sa duree.
Func TeacherCutscene_UpdateAsyncOverlays()
    ; Fondu de James lance par TeacherCutscene_StartCharFade.
    If $g_hTeacherCutsceneCharFadeTimer <> 0 Then
        Local $fCharFadeRatio = TimerDiff($g_hTeacherCutsceneCharFadeTimer) / $g_iTeacherCutsceneCharFadeMs
        If $fCharFadeRatio >= 1 Then
            $g_fTeacherCutsceneCharAlpha = $g_fTeacherCutsceneCharFadeTo
            $g_hTeacherCutsceneCharFadeTimer = 0
        Else
            $g_fTeacherCutsceneCharAlpha = SceneScoreRules_VisibilityAlpha($g_fTeacherCutsceneCharFadeFrom, _
                    $g_fTeacherCutsceneCharFadeTo, $fCharFadeRatio)
        EndIf
    EndIf
    If $g_sTeacherCutsceneSayText <> "" And $g_hTeacherCutsceneSayTimer <> 0 Then
        If TimerDiff($g_hTeacherCutsceneSayTimer) >= $g_iTeacherCutsceneSayDurationMs Then
            $g_sTeacherCutsceneSayText = ""
            $g_hTeacherCutsceneSayTimer = 0
        EndIf
    EndIf
    If $g_sTeacherCutsceneSplashText <> "" And $g_hTeacherCutsceneSplashTimer <> 0 Then
        If TimerDiff($g_hTeacherCutsceneSplashTimer) >= $g_iTeacherCutsceneSplashDurationMs Then
            $g_sTeacherCutsceneSplashText = ""
            $g_hTeacherCutsceneSplashTimer = 0
        EndIf
    EndIf
    ; Fondu du calque overlay ($TCS_OVERLAY) : interpole ici, chaque frame de
    ; la cutscene, pour qu'un fondu async continue pendant les steps suivants.
    ; Le step sync se contente d'attendre la fin (timer remis a 0 a l'arrivee).
    If $g_hTeacherCutsceneOverlayTimer <> 0 Then
        If $g_iTeacherCutsceneOverlayDurationMs <= 0 Then
            $g_fTeacherCutsceneOverlayAlpha = $g_fTeacherCutsceneOverlayAlphaTarget
            $g_hTeacherCutsceneOverlayTimer = 0
        Else
            Local $fOverlayRatio = TimerDiff($g_hTeacherCutsceneOverlayTimer) / $g_iTeacherCutsceneOverlayDurationMs
            If $fOverlayRatio >= 1 Then
                $g_fTeacherCutsceneOverlayAlpha = $g_fTeacherCutsceneOverlayAlphaTarget
                $g_hTeacherCutsceneOverlayTimer = 0
            Else
                $g_fTeacherCutsceneOverlayAlpha = $g_fTeacherCutsceneOverlayAlphaStart + ($g_fTeacherCutsceneOverlayAlphaTarget - $g_fTeacherCutsceneOverlayAlphaStart) * $fOverlayRatio
            EndIf
        EndIf
    EndIf
EndFunc

; Step $TCS_PULL (issue #1348) : le t.pull(dx, dy, ms) de l'original. James
; glisse, sans marcher et sans changer de pose, vers le point d'arret d'un repere
; decale de (dx, dy) CASES, en ms millisecondes sur la courbe TBurnIn
; (Iso.pull : tmp_xr / tmp_yr). Comme dans l'original la glisse ne retient pas la
; cinematique : les steps suivants (pose, attente, son) se deroulent pendant
; qu'elle court, et un nouveau PULL la remplace la ou elle en est.
;   col1 = scene_type, col2 = repere, col3 = dx, col4 = dy, col5 = ms (0 = pose).
; Le decalage est compte depuis le point d'arret du repere, pas depuis la
; position courante : pull(0, 0) ramene James sur sa case.
Func TeacherCutscene_StartPull($iIdx, $bInstant = False)
    Local $fBaseX = $g_tScene[$SCENE_PROF_X], $fBaseY = $g_tScene[$SCENE_PROF_Y]
    TeacherCutscene_ResolveSpotStand(Int($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]), $fBaseX, $fBaseY)
    Local $fDx = Number($g_aTeacherCutsceneSteps[$iIdx][3])
    Local $fDy = Number($g_aTeacherCutsceneSteps[$iIdx][4])
    Local $iMs = Int($g_aTeacherCutsceneSteps[$iIdx][5])
    $g_fTeacherCutscenePullFromX = $g_tScene[$SCENE_PROF_X]
    $g_fTeacherCutscenePullFromY = $g_tScene[$SCENE_PROF_Y]
    $g_fTeacherCutscenePullToX = $fBaseX + SkillScoreUnits_CaseToWorldX($fDx, $fDy)
    $g_fTeacherCutscenePullToY = $fBaseY + SkillScoreUnits_CaseToWorldY($fDx, $fDy)
    $g_iTeacherCutscenePullDurationMs = $iMs
    $g_iTeacherCutscenePullSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    $g_hTeacherCutscenePullTimer = TimerInit()
    $g_bTeacherCutscenePullActive = True
    If $bInstant Or $iMs <= 0 Then TeacherCutscene_FinishPull()
EndFunc

; Pose James sur la cible de la glisse en cours. Une glisse d'une autre piece
; (cinematique arretee par un changement de scene) est seulement oubliee : sa
; cible n'a plus de sens la ou James vient d'etre pose.
Func TeacherCutscene_FinishPull()
    If Not $g_bTeacherCutscenePullActive Then Return
    $g_bTeacherCutscenePullActive = False
    $g_hTeacherCutscenePullTimer = 0
    If $g_iTeacherCutscenePullSceneType <> Int($g_tScene[$SCENE_ACTIVE_TYPE]) Then Return
    $g_tScene[$SCENE_PROF_X] = Round($g_fTeacherCutscenePullToX)
    $g_tScene[$SCENE_PROF_Y] = Round($g_fTeacherCutscenePullToY)
EndFunc

; Une image de la glisse en cours.
Func TeacherCutscene_UpdatePull()
    If Not $g_bTeacherCutscenePullActive Then Return
    Local $fElapsed = TimerDiff($g_hTeacherCutscenePullTimer)
    If $fElapsed >= $g_iTeacherCutscenePullDurationMs Then
        TeacherCutscene_FinishPull()
        Return
    EndIf
    Local $fP = SkillScoreUnits_BurnIn($fElapsed / $g_iTeacherCutscenePullDurationMs)
    $g_tScene[$SCENE_PROF_X] = Round($g_fTeacherCutscenePullFromX + ($g_fTeacherCutscenePullToX - $g_fTeacherCutscenePullFromX) * $fP)
    $g_tScene[$SCENE_PROF_Y] = Round($g_fTeacherCutscenePullFromY + ($g_fTeacherCutscenePullToY - $g_fTeacherCutscenePullFromY) * $fP)
EndFunc

Func TeacherCutscene_Update()
    TeacherCutscene_UpdateAsyncOverlays()
    TeacherCutscene_UpdatePull()
    ; L'animation avance a chaque frame de la cutscene, meme pendant les
    ; steps qui ne touchent pas a James (WAIT, SAY async, BURST, etc.).
    Teacher_UpdateAnimationFrame()
    If $g_iTeacherCutsceneIndex < 0 Then Return False

    ; Drain les steps instantanes dans la meme frame, jusqu'a tomber sur un step
    ; qui consomme du temps (ou la fin).
    Local $iSafety = 64
    While $iSafety > 0
        $iSafety -= 1

        If $g_iTeacherCutsceneIndex >= $g_iTeacherCutsceneStepCount Then
            TeacherCutscene_FinishAndCallback()
            Return True
        EndIf

        Local $iIdx = $g_iTeacherCutsceneIndex
        Local $iType = Int($g_aTeacherCutsceneSteps[$iIdx][0])

        If $iType = $TCS_END Then
            TeacherCutscene_FinishAndCallback()
            Return True
        EndIf

        ; Animations coupees (US #1075) : le step est solde a son etat final sans
        ; etre joue -- y compris celui deja entame au moment de la coupure.
        Local $bDone = False
        If Anim_IsDisabled() Then
            $bDone = TeacherCutscene_PlayStepInstant($iIdx, $iType, $g_bTeacherCutsceneStepEntered)
        EndIf

        If Not $bDone Then
            If Not $g_bTeacherCutsceneStepEntered Then
                TeacherCutscene_EnterStep($iIdx, $iType)
                $g_bTeacherCutsceneStepEntered = True
                $g_hTeacherCutsceneStepTimer = TimerInit()
            EndIf

            $bDone = TeacherCutscene_TickStep($iIdx, $iType)
            If Not $bDone And $iType = $TCS_WAIT_CALL Then
                $bDone = TeacherCutscene_FastForwardWait($iIdx, $iType)
            EndIf
            If Not $bDone Then
                Return True
            EndIf
        EndIf

        ; Regle generale : arrive au bout d'un deplacement, James S'ARRETE.
        TeacherCutscene_StopWalkOnArrival($iIdx, $iType)

        $g_iTeacherCutsceneIndex += 1
        $g_bTeacherCutsceneStepEntered = False
    WEnd
    Return True
EndFunc

; REGLE GENERALE des cinematiques : au bout d'un step de deplacement, James
; s'arrete. Le suivi de chemin laisse l'anim de marche en place
; ($JAMES_ANIM_WALK_*) et celle-ci continue de defiler tant que rien ne la
; remplace : sans ce passage en STAND, James pietine sur place pendant tous les
; steps qui suivent (WAIT, CALL, WAIT_CALL...). Les mises en scene qui enchainent
; sur un geste ($TCS_ANIM_*) l'ecrasent des la frame suivante -- pour elles rien
; ne change ; celles qui n'en jouent aucun (« Debout là-dedans ! »,
; « Reflechis un peu ! ») cessent de patiner.
;
; Un cas laisse tel quel : le step de deplacement a demande a GARDER l'animation
; courante (col 5, $g_bTeacherCutsceneMoveUsesWalkAnim a False) : l'animation en
; cours n'est alors pas de nous, on n'y touche pas.
; James en pyjama chez lui s'arrete sur la pose « standPij » de l'original
; (#1141), pas sur $JAMES_ANIM_*_STAND qui le rhabillerait (issue #1156 : il
; pietinait au pied du lit avant de se coucher).
; Le saut ($TCS_JUMP_NODE) n'est pas concerne : il pilote son propre frame, fige.
;
; Deplacements ENCHAINES (un trajet decoupe en plusieurs steps) : on ne s'arrete
; pas entre deux, sans quoi Teacher_SetAnimation remettrait la boucle de pas a
; zero a chaque jonction -- James marcherait en saccades.
Func TeacherCutscene_StopWalkOnArrival($iIdx, $iType)
    Switch $iType
        Case $TCS_MOVE_TO, $TCS_MOVE_REL, $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH, $TCS_MOVE_NODE
            If Not $g_bTeacherCutsceneMoveUsesWalkAnim Then Return
            If TeacherCutscene_IsMoveStep($iIdx + 1) Then Return
            If Not Teacher_IsWalkAnimation($g_tScene[$SCENE_PROF_ANIM]) Then Return

            Local $bBack = $g_tScene[$SCENE_PROF_FACING_BACK]
            If $g_bHomePyjama And Scene_IsHome() Then
                Teacher_SetAnimation($bBack ? $JAMES_ANIM_BACK_STAND_PIJ : $JAMES_ANIM_FRONT_STAND_PIJ)
            Else
                Teacher_SetAnimation($bBack ? $JAMES_ANIM_BACK_STAND : $JAMES_ANIM_FRONT_STAND)
            EndIf
    EndSwitch
EndFunc

; True si le step d'indice donne est un deplacement au sol (le saut n'en est pas
; un : il pose sa propre animation). Un indice hors bornes -- la fin de la
; cinematique -- repond False.
Func TeacherCutscene_IsMoveStep($iIdx)
    If $iIdx < 0 Or $iIdx >= $g_iTeacherCutsceneStepCount Then Return False

    Switch Int($g_aTeacherCutsceneSteps[$iIdx][0])
        Case $TCS_MOVE_TO, $TCS_MOVE_REL, $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH, $TCS_MOVE_NODE
            Return True
    EndSwitch
    Return False
EndFunc

Func TeacherCutscene_FinishAndCallback()
    Local $sCallback = $g_sTeacherCutsceneCallback
    TeacherCutscene_Stop()
    If $sCallback <> "" Then
        Call($sCallback)
    EndIf
EndFunc

Func TeacherCutscene_IsSkippingToEnd()
    Return $g_bTeacherCutsceneSkipToEnd
EndFunc

; Avance rapide de la cinematique en cours jusqu'a son etat final : execute les
; steps restants porteurs d'etat gameplay (CALL / SET_FLAG / HP_DELTA /
; TELEPORT), avance James sur sa position finale (steps MOVE_* / JUMP_NODE),
; puis appelle le callback de fin. Les steps purement visuels ou temporels
; (WAIT, ANIM, FADE, SAY, SOUND, ...) sont sautes. Utilise a la fermeture du
; jeu (issue #571) pour que la sauvegarde capture l'etat post-cinematique et
; non un etat intermediaire. La boucle externe est bornee : un callback de fin
; peut enchainer une autre cinematique (ex. transition pyjama apres le repos),
; qui est alors fast-forwardee a son tour.
Func TeacherCutscene_SkipToEnd()
    $g_bTeacherCutsceneSkipToEnd = True
    Local $iGuard = 8
    While TeacherCutscene_IsActive() And $iGuard > 0
        $iGuard -= 1
        Local $iIdx = $g_iTeacherCutsceneIndex
        While $iIdx < $g_iTeacherCutsceneStepCount
            Local $iType = Int($g_aTeacherCutsceneSteps[$iIdx][0])
            If $iType = $TCS_END Then ExitLoop
            ; Le step courant deja entre a deja applique son effet instantane
            ; (EnterStep) : on ne le rejoue pas. Un deplacement en cours, lui,
            ; n'a pas termine son effet (la position finale de James).
            Local $bEntered = ($iIdx = $g_iTeacherCutsceneIndex And $g_bTeacherCutsceneStepEntered)
            Switch $iType
                Case $TCS_CALL, $TCS_SET_FLAG, $TCS_HP_DELTA, $TCS_TELEPORT
                    If Not $bEntered Then TeacherCutscene_EnterStep($iIdx, $iType)

                Case $TCS_MOVE_TO, $TCS_MOVE_REL, $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH, $TCS_MOVE_NODE, $TCS_JUMP_NODE
                    TeacherCutscene_FinishPull()
                    TeacherCutscene_ApplySkipMoveTarget($iIdx, $iType, $bEntered)

                Case $TCS_PULL
                    ; La glisse est posee sur sa cible.
                    TeacherCutscene_StartPull($iIdx, True)
            EndSwitch
            $iIdx += 1
        WEnd
        ; Effets gameplay etales dans le temps demarres par un CALL (file de
        ; notes de la correction de copies) : appliques integralement AVANT le
        ; callback de fin, qui peut en dependre (verification de l'objectif de
        ; mission dans Room_OnCorrectEnd).
        Teacher_FlushCorrectCopiesGrades()
        TeacherCutscene_FinishAndCallback()
    WEnd
    $g_bTeacherCutsceneSkipToEnd = False
EndFunc

; Positionne James sur la cible finale d'un step de deplacement pendant le
; fast-forward. Step courant deja entre : la cible resolue est deja disponible
; (dernier point du chemin courant, ou cible du saut) ; steps suivants :
; resolution par type, MOVE_REL etant relatif a la position deja fast-forwardee.
Func TeacherCutscene_ApplySkipMoveTarget($iIdx, $iType, $bEntered)
    ; En classe (US #1160), la cible est une case de la grille : James y est pose
    ; a sa position dans la case, comme le turbo de l'original.
    If Scene_IsSchool() And $iType <> $TCS_JUMP_NODE Then
        Local $iCellX = 0, $iCellY = 0
        If $bEntered Then
            NavClass_GetTeacherTarget($iCellX, $iCellY)
            NavClass_TeacherPlaceCell($iCellX, $iCellY)
        ElseIf TeacherCutscene_ResolveSchoolMoveCell($iIdx, $iType, $iCellX, $iCellY) Then
            NavClass_TeacherPlaceCell($iCellX, $iCellY)
        EndIf
        Return
    EndIf
    ; Hors classe (US #1165) : la case du repere, puis son point de glisse.
    Local $iRoomScene = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    If NavRoom_HasGrid($iRoomScene) And $iType = $TCS_MOVE_NODE Then
        Local $iRoomX = 0, $iRoomY = 0
        Local $iRoomSpot = Int($g_aTeacherCutsceneSteps[$iIdx][2])
        $g_bTeacherCutsceneGlidePending = False
        ScenePath_ClearCurrentPath()
        If Not NavRoom_SpotCell($iRoomScene, $iRoomSpot, $iRoomX, $iRoomY) Then Return
        NavClass_TeacherPlaceCell($iRoomX, $iRoomY)
        Local $fGlideX = 0, $fGlideY = 0
        If NavRoom_SpotGlide($iRoomScene, $iRoomSpot, $fGlideX, $fGlideY) Then
            $g_tScene[$SCENE_PROF_X] = $fGlideX
            $g_tScene[$SCENE_PROF_Y] = $fGlideY
        EndIf
        Return
    EndIf

    Local $iTargetX = Int($g_tScene[$SCENE_PROF_X])
    Local $iTargetY = Int($g_tScene[$SCENE_PROF_Y])

    If $bEntered Then
        If $iType = $TCS_JUMP_NODE Then
            $iTargetX = $g_iTeacherCutsceneJumpTargetX
            $iTargetY = $g_iTeacherCutsceneJumpTargetY
        ElseIf $g_iSceneMovePathCount > 0 Then
            $iTargetX = Int($g_aSceneMovePath[$g_iSceneMovePathCount - 1][0])
            $iTargetY = Int($g_aSceneMovePath[$g_iSceneMovePathCount - 1][1])
        EndIf
    Else
        Switch $iType
            Case $TCS_MOVE_TO
                $iTargetX = Int($g_aTeacherCutsceneSteps[$iIdx][1])
                $iTargetY = Int($g_aTeacherCutsceneSteps[$iIdx][2])

            Case $TCS_MOVE_REL
                $iTargetX += Int($g_aTeacherCutsceneSteps[$iIdx][1])
                $iTargetY += Int($g_aTeacherCutsceneSteps[$iIdx][2])

            Case $TCS_MOVE_NODE, $TCS_JUMP_NODE
                Local $fNodeX = 0, $fNodeY = 0
                If TeacherCutscene_ResolveSpotWorld(Int($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]), $fNodeX, $fNodeY) Then
                    $iTargetX = Int($fNodeX)
                    $iTargetY = Int($fNodeY)
                EndIf

            Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
                Local $aPath = TeacherCutscene_InvokeResolver($iIdx)
                If IsArray($aPath) And UBound($aPath) > 0 Then
                    $iTargetX = Int($aPath[UBound($aPath) - 1][0])
                    $iTargetY = Int($aPath[UBound($aPath) - 1][1])
                EndIf
        EndSwitch
    EndIf

    $g_tScene[$SCENE_PROF_X] = $iTargetX
    $g_tScene[$SCENE_PROF_Y] = $iTargetY
EndFunc

; Animations coupees (US #1075) : solde le step a son etat final SANS le jouer.
; Rend True si le step est fini, False s'il doit se derouler normalement : les
; steps deja instantanes (FACE, CALL, SET_FLAG, HP_DELTA, TELEPORT, CAMERA_JUMP,
; ANIM_FRAME, pilotage de la musique...) et WAIT_CALL, dont l'attente est gardee
; -- certaines attendent le joueur (choix de la main levee, billet de retard).
; Contrairement au fast-forward de fermeture (TeacherCutscene_SkipToEnd), le
; drapeau $g_bTeacherCutsceneSkipToEnd n'est PAS leve : le jeu continue, les
; ecrans ouverts en fin de cinematique (choix de competence...) doivent s'ouvrir.
; $bEntered : le step etait deja entame quand les animations ont ete coupees.
Func TeacherCutscene_PlayStepInstant($iIdx, $iType, $bEntered)
    Switch $iType
        Case $TCS_WAIT, $TCS_CHARACTER_SHAKE, $TCS_SCREEN_SHAKE, $TCS_HOP, _
                $TCS_BURST, $TCS_BURST_AT, $TCS_SHOCKWAVE, $TCS_TAP_TEXT
            ; Pure duree ou pur effet : rien a garder.
            Return True

        Case $TCS_SAY
            ; Les repliques de James sont coupees avec le reste.
            If $bEntered Then
                $g_sTeacherCutsceneSayText = ""
                $g_hTeacherCutsceneSayTimer = 0
            EndIf
            Return True

        Case $TCS_SPLASH_SCREEN
            Return True

        Case $TCS_SOUND
            ; Les SFX accompagnent des gestes qui ne sont plus joues : ils
            ; partiraient tous dans la meme frame. Le pilotage de la musique, lui,
            ; est un etat et se deroule normalement.
            Return (Int($g_aTeacherCutsceneSteps[$iIdx][1]) = $TCS_SOUND_SFX)

        Case $TCS_MOVE_TO, $TCS_MOVE_REL, $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH, $TCS_MOVE_NODE, $TCS_JUMP_NODE
            ; James est pose sur sa cible, comme au fast-forward de fermeture.
            TeacherCutscene_FinishPull()
            TeacherCutscene_ApplySkipMoveTarget($iIdx, $iType, $bEntered)
            ScenePath_ClearCurrentPath()
            Return True

        Case $TCS_PULL
            ; La glisse est posee sur sa cible (deja entamee : elle y est soldee).
            If $bEntered Then
                TeacherCutscene_FinishPull()
            Else
                TeacherCutscene_StartPull($iIdx, True)
            EndIf
            Return True

        Case $TCS_ANIM
            ; La pose est prise, sans attendre la fin de son defilement.
            If Not $bEntered Then TeacherCutscene_EnterStep($iIdx, $iType)
            Return True

        Case $TCS_ANIM_ONCE, $TCS_ANIM_RANGE, $TCS_ANIM_LOOP
            ; La pose est prise sur la frame ou le step l'aurait laissee.
            If Not $bEntered Then TeacherCutscene_EnterStep($iIdx, $iType)
            $g_tScene[$SCENE_PROF_FRAME] = TeacherCutscene_GetFinalFrame($iIdx, $iType)
            Return True

        Case $TCS_FADE
            If Not $bEntered Then $g_iTeacherCutsceneFadeDirection = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            $g_fTeacherCutsceneCharAlpha = (($g_iTeacherCutsceneFadeDirection = $TCS_FADE_IN) ? 1.0 : 0.0)
            $g_hTeacherCutsceneFadeTimer = 0
            Return True

        Case $TCS_SCENE_FADE
            If Not $bEntered Then
                $g_iTeacherCutsceneSceneFadeDirection = Int($g_aTeacherCutsceneSteps[$iIdx][1])
                $g_iTeacherCutsceneSceneFadeColor = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            EndIf
            $g_fTeacherCutsceneSceneFadeAlpha = (($g_iTeacherCutsceneSceneFadeDirection = $TCS_FADE_IN) ? 0.0 : 1.0)
            $g_hTeacherCutsceneSceneFadeTimer = 0
            $g_iTeacherCutsceneSceneFadeDurationMs = 0
            Return True

        Case $TCS_OVERLAY
            If Not $bEntered Then TeacherCutscene_EnterStep($iIdx, $iType)
            $g_fTeacherCutsceneOverlayAlpha = $g_fTeacherCutsceneOverlayAlphaTarget
            $g_hTeacherCutsceneOverlayTimer = 0
            Return True

        Case $TCS_CAMERA_TRAVEL
            ; Le travelling devient un saut sur sa cible (il remplace aussi un
            ; travelling deja en route).
            Room_CutsceneCameraJump(Int($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]))
            Return True
    EndSwitch
    Return False
EndFunc

; Frame sur laquelle un step d'animation pilote ($TCS_ANIM_ONCE / _RANGE / _LOOP)
; laisse James a sa fin, cf. TeacherCutscene_TickStep.
Func TeacherCutscene_GetFinalFrame($iIdx, $iType)
    Switch $iType
        Case $TCS_ANIM_ONCE
            ; Durees de l'original (frame_ms nul, #1141) : la derniere etape de sa
            ; sequence ; sinon la derniere colonne.
            If Int($g_aTeacherCutsceneSteps[$iIdx][3]) <= 0 Then Return JamesClip_GetLastColumn(Int($g_aTeacherCutsceneSteps[$iIdx][1]))
            Local $iCount = Teacher_GetAnimationFrameCount(Int($g_aTeacherCutsceneSteps[$iIdx][1]))
            If $iCount < 1 Then $iCount = 1
            Return $iCount - 1

        Case $TCS_ANIM_RANGE
            ; En REVERSE la plage se termine sur sa premiere frame ; une boucle
            ; n'a pas de fin naturelle, elle reste sur la sienne.
            Local $iMode = Int($g_aTeacherCutsceneSteps[$iIdx][5])
            If $iMode = $TCS_ANIM_RANGE_FORWARD Then Return Int($g_aTeacherCutsceneSteps[$iIdx][3])
            Return Int($g_aTeacherCutsceneSteps[$iIdx][2])

        Case $TCS_ANIM_LOOP
            Return Int($g_aTeacherCutsceneSteps[$iIdx][3])
    EndSwitch
    Return Int($g_tScene[$SCENE_PROF_FRAME])
EndFunc

; WAIT_CALL avec les animations coupees (US #1075) : les mises en scene dont la
; condition attend la fin sont avancees en accelere, la condition retestee a
; chaque pas. Rend False -- l'attente se poursuit alors en temps reel -- quand
; plus rien ne peut avancer ainsi : condition portee par le joueur, une
; animation gardee (perte de vie) ou une horloge murale. Animations actives,
; Anim_StepStaging rend False d'emblee.
Func TeacherCutscene_FastForwardWait($iIdx, $iType)
    While Anim_StepStaging()
        If TeacherCutscene_TickStep($iIdx, $iType) Then Return True
    WEnd
    Return False
EndFunc

Func TeacherCutscene_EnterStep($iIdx, $iType)
    Switch $iType
        Case $TCS_FACE
            $g_tScene[$SCENE_PROF_FACING_BACK] = (Int($g_aTeacherCutsceneSteps[$iIdx][1]) <> 0)
            $g_tScene[$SCENE_PROF_FLIP_X] = (Int($g_aTeacherCutsceneSteps[$iIdx][2]) <> 0)

        Case $TCS_ANIM
            Local $iAnim = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iFrame = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iFrameMs = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            $g_bTeacherCutsceneAnimFrozen = False
            Teacher_SetAnimation($iAnim)
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame
            $g_iTeacherCutsceneAnimFrameMs = $iFrameMs
            ; Le clip repart du debut meme s'il etait deja pose : frame_ms nul,
            ; il se joue avec les durees de l'original (#1141).
            $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
            $g_tScene[$SCENE_PROF_FLIP_X] = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) <> 0)

        Case $TCS_ANIM_ONCE
            ; Joue une animation une seule fois (start_frame -> dernier frame) au
            ; rythme frame_ms, sans boucler, et fige sur le dernier frame. Le
            ; frame est pilote manuellement dans TickStep (frozen = True pour que
            ; Teacher_UpdateAnimationFrame ne reboucle pas par-dessus).
            ; frame_ms nul (#1141) : la sequence de l'original, avec ses durees.
            ; col1 = anim, col2 = start_frame, col3 = frame_ms, col5 = flip_x.
            Local $iAnimOnce = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Teacher_SetAnimation($iAnimOnce)
            $g_tScene[$SCENE_PROF_FRAME] = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_tScene[$SCENE_PROF_FLIP_X] = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) <> 0)
            $g_iTeacherCutsceneAnimFrameMs = 0
            $g_bTeacherCutsceneAnimFrozen = True

        Case $TCS_ANIM_FRAME
            ; Affiche UNE frame statique d'une animation (aucune animation) : le
            ; frame est fige (frozen = True), Teacher_UpdateAnimationFrame ne le
            ; fait pas avancer. Instantane. Un step de mouvement/anim ulterieur
            ; (MOVE_NODE, ANIM...) remet frozen a False et relance l'animation.
            ; col1 = anim, col2 = frame, col5 = flip_x.
            Local $iAnimFrame = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Teacher_SetAnimation($iAnimFrame)
            $g_tScene[$SCENE_PROF_FRAME] = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_tScene[$SCENE_PROF_FLIP_X] = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) <> 0)
            $g_iTeacherCutsceneAnimFrameMs = 0
            $g_bTeacherCutsceneAnimFrozen = True

        Case $TCS_ANIM_RANGE
            ; Joue une sous-plage de frames [start_frame, end_frame] selon un mode
            ; (FORWARD / LOOP / REVERSE). Le frame est pilote manuellement dans
            ; TickStep (frozen = True pour que Teacher_UpdateAnimationFrame ne
            ; reboucle pas sur l'anim entiere par-dessus).
            ; col1 = anim, col2 = start_frame, col3 = end_frame, col4 = frame_ms,
            ; col5 = mode, col6 = duration_ms (LOOP), col7 = flip_x.
            Local $iRangeAnim = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iRangeStart = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iRangeEnd = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            Local $iRangeMode = Int($g_aTeacherCutsceneSteps[$iIdx][5])
            Teacher_SetAnimation($iRangeAnim)
            ; En REVERSE on part du dernier frame de la plage, sinon du premier.
            If $iRangeMode = $TCS_ANIM_RANGE_REVERSE Then
                $g_tScene[$SCENE_PROF_FRAME] = $iRangeEnd
            Else
                $g_tScene[$SCENE_PROF_FRAME] = $iRangeStart
            EndIf
            $g_tScene[$SCENE_PROF_FLIP_X] = (Int($g_aTeacherCutsceneSteps[$iIdx][7]) <> 0)
            $g_iTeacherCutsceneAnimFrameMs = 0
            $g_bTeacherCutsceneAnimFrozen = True

        Case $TCS_ANIM_LOOP
            ; Joue la sous-plage [start_frame, end_frame] en boucle un nombre
            ; FIXE de fois (col5), puis avance. Au DEBUT de chaque iteration
            ; (entree dans start_frame) : seme un tap-text (col6, ex. "Bip") a la
            ; tete de James et joue un SFX (col7). Frame pilote manuellement dans
            ; TickStep (frozen).
            ; col1 = anim, col2 = start_frame, col3 = end_frame, col4 = frame_ms,
            ; col5 = nb_boucles, col6 = tap_text ("" = aucun), col7 = sfx ("" = aucun).
            Teacher_SetAnimation(Int($g_aTeacherCutsceneSteps[$iIdx][1]))
            $g_tScene[$SCENE_PROF_FRAME] = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_iTeacherCutsceneAnimFrameMs = 0
            $g_bTeacherCutsceneAnimFrozen = True
            $g_iTeacherCutsceneAnimLoopPrevFrame = -1
            $g_iTeacherCutsceneAnimLoopTapCount = 0

        Case $TCS_JUMP_NODE
            ; Saut parabolique : deplace James de sa position actuelle vers un
            ; node (resolu en coord monde) en suivant une parabole (montee puis
            ; descente) de hauteur arc_px, sur duration_ms. L'animation courante
            ; est conservee et figee sur son frame (frozen) le temps du saut.
            ; col1 = scene_type, col2 = node_id, col3 = duration_ms, col4 = arc_px.
            $g_bTeacherCutsceneMoveUsesWalkAnim = False
            $g_bTeacherCutsceneAnimFrozen = True
            ScenePath_ClearCurrentPath()
            Local $iJumpScene = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iJumpNode = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_iTeacherCutsceneJumpStartX = Int($g_tScene[$SCENE_PROF_X])
            $g_iTeacherCutsceneJumpStartY = Int($g_tScene[$SCENE_PROF_Y])
            Local $fJumpX = $g_iTeacherCutsceneJumpStartX, $fJumpY = $g_iTeacherCutsceneJumpStartY
            TeacherCutscene_ResolveSpotWorld($iJumpScene, $iJumpNode, $fJumpX, $fJumpY)
            $g_iTeacherCutsceneJumpTargetX = Int($fJumpX)
            $g_iTeacherCutsceneJumpTargetY = Int($fJumpY)
            $g_iTeacherCutsceneJumpDurationMs = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            $g_iTeacherCutsceneJumpArc = Int($g_aTeacherCutsceneSteps[$iIdx][4])
            $g_hTeacherCutsceneJumpTimer = TimerInit()

        Case $TCS_PULL
            ; Glisse de l'original (t.pull), cf. TeacherCutscene_StartPull.
            ; Instantane : la glisse court pendant les steps suivants.
            TeacherCutscene_StartPull($iIdx)

        Case $TCS_MOVE_TO
            ; col 5 = keep_anim : 0 (defaut) -> walk forcee, 1 -> conserve l'anim courante.
            $g_bTeacherCutsceneMoveUsesWalkAnim = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) = 0)
            $g_bTeacherCutsceneAnimFrozen = False
            $g_iTeacherCutsceneAnimFrameMs = 0
            TeacherCutscene_ApplyMoveSpeed($iIdx)
            ScenePath_ClearCurrentPath()
            If TeacherCutscene_BeginGridMove($iIdx, $iType) Then Return
            ScenePath_AddCurrentPathPoint(Int($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]))

        Case $TCS_MOVE_REL
            $g_bTeacherCutsceneMoveUsesWalkAnim = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) = 0)
            $g_bTeacherCutsceneAnimFrozen = False
            $g_iTeacherCutsceneAnimFrameMs = 0
            TeacherCutscene_ApplyMoveSpeed($iIdx)
            If TeacherCutscene_BeginGridMove($iIdx, $iType) Then
                ScenePath_ClearCurrentPath()
                Return
            EndIf
            Local $iTargetX = Int($g_tScene[$SCENE_PROF_X]) + Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iTargetY = Int($g_tScene[$SCENE_PROF_Y]) + Int($g_aTeacherCutsceneSteps[$iIdx][2])
            ScenePath_ClearCurrentPath()
            ScenePath_AddCurrentPathPoint($iTargetX, $iTargetY)

        Case $TCS_MOVE_RESOLVED
            $g_bTeacherCutsceneMoveUsesWalkAnim = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) = 0)
            $g_bTeacherCutsceneAnimFrozen = False
            $g_iTeacherCutsceneAnimFrameMs = 0
            TeacherCutscene_ApplyMoveSpeed($iIdx)
            ScenePath_ClearCurrentPath()
            If TeacherCutscene_BeginGridMove($iIdx, $iType) Then Return
            Local $aPath = TeacherCutscene_InvokeResolver($iIdx)
            If IsArray($aPath) Then
                Local $iCount = UBound($aPath)
                If $iCount > 0 Then
                    ScenePath_AddCurrentPathPoint(Int($aPath[$iCount - 1][0]), Int($aPath[$iCount - 1][1]))
                EndIf
            EndIf

        Case $TCS_MOVE_PATH
            $g_bTeacherCutsceneMoveUsesWalkAnim = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) = 0)
            $g_bTeacherCutsceneAnimFrozen = False
            $g_iTeacherCutsceneAnimFrameMs = 0
            TeacherCutscene_ApplyMoveSpeed($iIdx)
            ScenePath_ClearCurrentPath()
            If TeacherCutscene_BeginGridMove($iIdx, $iType) Then Return
            Local $aPath = TeacherCutscene_InvokeResolver($iIdx)
            If IsArray($aPath) Then
                For $iPt = 0 To UBound($aPath) - 1
                    ScenePath_AddCurrentPathPoint(Int($aPath[$iPt][0]), Int($aPath[$iPt][1]))
                Next
            EndIf

        Case $TCS_FLOAT_TEXT
            ; Colonne 3 = couleur de bordure (0 => bordure auto par defaut).
            Local $iFloatOutline = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            If $iFloatOutline = 0 Then $iFloatOutline = -1
            Teacher_ShowFloatingText(String($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]), $iFloatOutline)

        Case $TCS_BURST
            Local $iAnchor = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iRgb = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iX = 0
            Local $iY = 0
            If TeacherCutscene_GetAnchorScreenPoint($iAnchor, $iX, $iY) Then
                If $iRgb = 0 Then
                    Particles_SpawnBurst($iX, $iY)
                Else
                    Particles_SpawnBurst($iX, $iY, $iRgb)
                EndIf
            EndIf

        Case $TCS_HP_DELTA
            Scene_AdjustProfHp(Int($g_aTeacherCutsceneSteps[$iIdx][1]))

        Case $TCS_SAY
            ; col 4 = couleur de fond (0 = defaut), col 6 = bulle muette
            ; ($TCS_SAY_SILENT) : t.event, une indication et non une parole. Le
            ; texte prend la couleur de l'original (BubbleStyle_TextRgb).
            $g_bTeacherCutsceneSaySilent = (Int($g_aTeacherCutsceneSteps[$iIdx][6]) <> 0)
            TeacherCutscene_SetSayText(String($g_aTeacherCutsceneSteps[$iIdx][1]), Not $g_bTeacherCutsceneSaySilent)
            If $g_bTeacherCutsceneSaySilent Then $g_iTeacherCutsceneSayKind = $BUBBLE_KIND_EVENT
            $g_iTeacherCutsceneSayDurationMs = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_iTeacherCutsceneSayBgColor = Int($g_aTeacherCutsceneSteps[$iIdx][4])
            $g_hTeacherCutsceneSayTimer = TimerInit()

        Case $TCS_SPLASH_SCREEN
            TeacherCutscene_ShowSplash(String($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]), _
                    Int($g_aTeacherCutsceneSteps[$iIdx][3]), Int($g_aTeacherCutsceneSteps[$iIdx][4]), _
                    Int($g_aTeacherCutsceneSteps[$iIdx][5]), Int($g_aTeacherCutsceneSteps[$iIdx][6]))

        Case $TCS_CHARACTER_SHAKE
            $g_iTeacherCutsceneCharShakeDeltaX = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            $g_iTeacherCutsceneCharShakeDeltaY = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_iTeacherCutsceneCharShakeDurationMs = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            $g_hTeacherCutsceneCharShakeTimer = TimerInit()

        Case $TCS_SCREEN_SHAKE
            ; col 1/2 = amplitude x/y, col 3 = duree, col 4 = attente synchrone
            ; (TeacherCutscene_UpdateStep), col 5 = retard avant le tremblement.
            TeacherCutscene_StartScreenShake(Int($g_aTeacherCutsceneSteps[$iIdx][1]), _
                    Int($g_aTeacherCutsceneSteps[$iIdx][2]), Int($g_aTeacherCutsceneSteps[$iIdx][3]), _
                    Int($g_aTeacherCutsceneSteps[$iIdx][5]))

        Case $TCS_FADE
            $g_iTeacherCutsceneFadeDirection = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            $g_iTeacherCutsceneFadeDurationMs = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_hTeacherCutsceneFadeTimer = TimerInit()
            ; alpha de depart du sprite (1=visible, 0=invisible) selon la direction.
            If $g_iTeacherCutsceneFadeDirection = $TCS_FADE_IN Then
                $g_fTeacherCutsceneCharAlpha = 0.0
            Else
                $g_fTeacherCutsceneCharAlpha = 1.0
            EndIf

        Case $TCS_TELEPORT
            ; Replace James a la position monde donnee, sans deplacement progressif.
            $g_tScene[$SCENE_PROF_X] = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            $g_tScene[$SCENE_PROF_Y] = Int($g_aTeacherCutsceneSteps[$iIdx][2])

        Case $TCS_CALL
            ; Appel d'une fonction nommee avec 4 arguments depuis les colonnes
            ; 2..5. La fonction cible doit accepter exactement 4 arguments
            ; (typiquement avec defauts a 0). Permet de declencher des effets
            ; gameplay (bonus de note, ajustement de tour, etc.) depuis une
            ; cinematique. Effet instantane : le step se termine immediatement.
            TeacherCutscene_InvokeCall($iIdx)

        Case $TCS_SET_FLAG
            ; Positionne un flag global par nom. Voir TeacherCutscene_SetFlag
            ; pour la table des flags reconnus. Effet instantane.
            TeacherCutscene_SetFlag(String($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]))

        Case $TCS_MOVE_NODE
            ; Comme MOVE_TO mais cible un repere de la grille de la salle.
            ; col 1 = scene_type ($SCENE_TYPE_SCHOOL/STAFF_ROOM/HOME, doit etre
            ; explicite : 0 = SCHOOL n'est pas un fallback)
            ; col 2 = repere : $NAV_SPOT_* en classe (US #1160), $NAV_STAFF_SPOT_*
            ; et $NAV_HOME_SPOT_* hors classe (US #1165).
            ; col 4 = speed_mult, col 5 = keep_anim (idem MOVE_TO).
            $g_bTeacherCutsceneMoveUsesWalkAnim = (Int($g_aTeacherCutsceneSteps[$iIdx][5]) = 0)
            $g_bTeacherCutsceneAnimFrozen = False
            $g_iTeacherCutsceneAnimFrameMs = 0
            TeacherCutscene_ApplyMoveSpeed($iIdx)
            ScenePath_ClearCurrentPath()
            TeacherCutscene_BeginGridMove($iIdx, $iType)

        Case $TCS_BURST_AT
            ; Burst de particules a une position resolue (HEAD/FEET/POINT/NODE).
            Local $iAnchor = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iRgb = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iX = 0
            Local $iY = 0
            If TeacherCutscene_GetBurstAtScreenPoint($iAnchor, Int($g_aTeacherCutsceneSteps[$iIdx][3]), Int($g_aTeacherCutsceneSteps[$iIdx][4]), $iX, $iY) Then
                If $iRgb = 0 Then
                    Particles_SpawnBurst($iX, $iY)
                Else
                    Particles_SpawnBurst($iX, $iY, $iRgb)
                EndIf
            EndIf

        Case $TCS_SHOCKWAVE
            ; Onde de choc circulaire au sol (style PILL ground wave). col 1
            ; selectionne la position : PROF (sous les pieds de James), POINT
            ; (col 2,3 = world x,y), NODE (col 2 = scene_type, col 3 = node_id).
            Local $iAnchor = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iWorldX = 0
            Local $iWorldY = 0
            If TeacherCutscene_GetShockwaveWorldPoint($iAnchor, Int($g_aTeacherCutsceneSteps[$iIdx][2]), Int($g_aTeacherCutsceneSteps[$iIdx][3]), $iWorldX, $iWorldY) Then
                Shockwaves_SpawnPillGroundWave($iWorldX, $iWorldY)
            EndIf

        Case $TCS_HOP
            ; Saut sur place vertical (offset Y deterministe en sin sur la duree).
            ; col 1 = height_px, col 2 = duration_ms, col 3 = sync.
            $g_iTeacherCutsceneHopHeight = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            $g_iTeacherCutsceneHopDurationMs = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_hTeacherCutsceneHopTimer = TimerInit()

        Case $TCS_SPRITE_OVERRIDE
            ; Remplace le rendu spritesheet de James par un asset statique.
            ; col 1 = asset_id (0 pour retablir le rendu normal)
            ; col 2 = offset_x, col 3 = offset_y. Persistant.
            $g_iTeacherCutsceneSpriteOverrideAsset = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            If $g_iTeacherCutsceneSpriteOverrideAsset = 0 Then
                $g_iTeacherCutsceneSpriteOverrideOffsetX = 0
                $g_iTeacherCutsceneSpriteOverrideOffsetY = 0
            Else
                $g_iTeacherCutsceneSpriteOverrideOffsetX = Int($g_aTeacherCutsceneSteps[$iIdx][2])
                $g_iTeacherCutsceneSpriteOverrideOffsetY = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            EndIf

        Case $TCS_SCENE_FADE
            ; Fade de la game view entiere vers (ou depuis) une couleur opaque.
            ; col 1 = direction (FADE_OUT/IN), col 2 = duration_ms, col 3 = color RGB.
            $g_iTeacherCutsceneSceneFadeDirection = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            $g_iTeacherCutsceneSceneFadeDurationMs = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            $g_iTeacherCutsceneSceneFadeColor = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            $g_hTeacherCutsceneSceneFadeTimer = TimerInit()
            ; alpha de depart selon la direction.
            If $g_iTeacherCutsceneSceneFadeDirection = $TCS_FADE_IN Then
                $g_fTeacherCutsceneSceneFadeAlpha = 1.0
            Else
                $g_fTeacherCutsceneSceneFadeAlpha = 0.0
            EndIf

        Case $TCS_CAMERA_JUMP
            ; col 1 = camera_x, col 2 = camera_y.
            Room_CutsceneCameraJump(Int($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]))

        Case $TCS_CAMERA_TRAVEL
            ; col 1 = camera_x, col 2 = camera_y, col 3 = duration_ms, col 4 = sync.
            Room_CutsceneCameraTravel(Int($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]), Int($g_aTeacherCutsceneSteps[$iIdx][3]))

        Case $TCS_OVERLAY
            ; Calque de couleur semi-opaque par dessus la scene.
            ; col 1 = position (UNDER_HUD/OVER_HUD), col 2 = alpha cible en %
            ; (0..100), col 3 = couleur RGB, col 4 = duree du fondu en ms
            ; (0 = instantane), col 5 = async (1 = le step se termine tout de
            ; suite, le fondu continue pendant les steps suivants).
            ; Persistant jusqu'au prochain TCS_OVERLAY ou la
            ; fin de la cutscene. Poser alpha 0 pour rallumer / effacer.
            $g_iTeacherCutsceneOverlayPosition = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            $g_iTeacherCutsceneOverlayColor = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            Local $fOverlayTarget = Int($g_aTeacherCutsceneSteps[$iIdx][2]) / 100.0
            If $fOverlayTarget < 0.0 Then $fOverlayTarget = 0.0
            If $fOverlayTarget > 1.0 Then $fOverlayTarget = 1.0
            $g_iTeacherCutsceneOverlayDurationMs = Int($g_aTeacherCutsceneSteps[$iIdx][4])
            $g_fTeacherCutsceneOverlayAlphaStart = $g_fTeacherCutsceneOverlayAlpha
            $g_fTeacherCutsceneOverlayAlphaTarget = $fOverlayTarget
            If $g_iTeacherCutsceneOverlayDurationMs <= 0 Then
                ; Instantane : on saute directement a la cible.
                $g_fTeacherCutsceneOverlayAlpha = $fOverlayTarget
                $g_hTeacherCutsceneOverlayTimer = 0
            Else
                $g_hTeacherCutsceneOverlayTimer = TimerInit()
            EndIf

        Case $TCS_TAP_TEXT
            ; Texte "tap" flottant epure : part d'un node (de la scene active)
            ; + offset, monte et s'estompe. Plusieurs exemplaires sont semes
            ; a partir du point, decales a droite de 0, 1, 2 pas selon leur rang
            ; (TapScatter_OffsetX, issue #1121). Instantane.
            ; col1 = texte, col2 = rgb (0 = blanc), col3 = node,
            ; col4 = offset_x, col5 = offset_y, col6 = repetitions,
            ; col7 = pas de l'eparpillement horizontal (px).
            Local $sTapText = String($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iTapRgb = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iTapNode = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            Local $iTapDx = Int($g_aTeacherCutsceneSteps[$iIdx][4])
            Local $iTapDy = Int($g_aTeacherCutsceneSteps[$iIdx][5])
            Local $iTapRepeat = Int($g_aTeacherCutsceneSteps[$iIdx][6])
            Local $iTapScatter = Int($g_aTeacherCutsceneSteps[$iIdx][7])
            Teacher_SpawnTapTextBurst($iTapNode, $iTapDx, $iTapDy, $sTapText, $iTapRgb, $iTapRepeat, $iTapScatter)

        Case $TCS_SOUND
            ; Pilotage du son depuis une cinematique. Instantane (retombe sur
            ; Case Else dans TickStep). col 1 = action ($TCS_SOUND_*),
            ; col 2 = chemin relatif du SFX (pour l'action SFX uniquement),
            ; col 3 = son volume, le « play(0.3) » de l'original (0 = plein volume,
            ; issue #1343), col 4 = son retard en ms (le « N >> »).
            Local $iSoundAction = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Switch $iSoundAction
                Case $TCS_SOUND_MUSIC_PAUSE
                    Sound_PauseMusic()
                Case $TCS_SOUND_MUSIC_RESUME
                    Sound_ResumeMusic()
                Case Else ; $TCS_SOUND_SFX
                    Local $sSfxPath = String($g_aTeacherCutsceneSteps[$iIdx][2])
                    Local $fSfxVolume = Number($g_aTeacherCutsceneSteps[$iIdx][3])
                    If $fSfxVolume <= 0 Then $fSfxVolume = 1
                    If $sSfxPath <> "" Then
                        Sound_PlaySfxAfter($sSfxPath, Int($g_aTeacherCutsceneSteps[$iIdx][4]), $fSfxVolume)
                    EndIf
            EndSwitch
    EndSwitch
EndFunc

Func TeacherCutscene_TickStep($iIdx, $iType)
    Switch $iType
        Case $TCS_WAIT
            Local $iDuration = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            If $iDuration <= 0 Then Return True
            Return (TimerDiff($g_hTeacherCutsceneStepTimer) >= $iDuration)

        Case $TCS_ANIM
            Local $bSync = (Int($g_aTeacherCutsceneSteps[$iIdx][4]) <> 0)
            If Not $bSync Then Return True
            Local $iAnim = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iStartFrame = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iFrameMs = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            ; Durees de l'original (#1141) : un passage complet de la sequence.
            If $iFrameMs <= 0 Then Return (TimerDiff($g_hTeacherCutsceneStepTimer) >= JamesClip_GetDurationMs($iAnim))
            Local $iFrameCount = Teacher_GetAnimationFrameCount($iAnim)
            If $iFrameCount < 1 Then $iFrameCount = 1
            Local $iRemainingFrames = $iFrameCount - $iStartFrame
            If $iRemainingFrames < 1 Then $iRemainingFrames = 1
            Return (TimerDiff($g_hTeacherCutsceneStepTimer) >= ($iRemainingFrames * $iFrameMs))

        Case $TCS_MOVE_TO, $TCS_MOVE_REL, $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH, $TCS_MOVE_NODE
            If Scene_IsSchool() Then Return NavClass_TeacherUpdate()
            ; Hors classe (US #1165) : la grille jusqu'a la case du repere, puis
            ; la glisse en ligne droite sur le meuble.
            If NavClass_TeacherIsMoving() Then
                If Not NavClass_TeacherUpdate() Then Return False
            EndIf
            If $g_bTeacherCutsceneGlidePending Then
                $g_bTeacherCutsceneGlidePending = False
                ScenePath_ClearCurrentPath()
                ScenePath_AddCurrentPathPoint($g_fTeacherCutsceneGlideX, $g_fTeacherCutsceneGlideY)
            EndIf
            If $g_iSceneMovePathCount = 0 Then Return True
            Return Teacher_FollowSceneMovePath()

        Case $TCS_JUMP_NODE
            Local $iJumpDur = $g_iTeacherCutsceneJumpDurationMs
            Local $fJumpT = 1.0
            If $iJumpDur > 0 Then
                $fJumpT = TimerDiff($g_hTeacherCutsceneJumpTimer) / $iJumpDur
            EndIf
            If $fJumpT < 0 Then $fJumpT = 0
            If $fJumpT > 1 Then $fJumpT = 1
            ; Position au sol interpolee + arc parabolique (pic a t=0.5).
            Local $fBaseX = $g_iTeacherCutsceneJumpStartX + ($g_iTeacherCutsceneJumpTargetX - $g_iTeacherCutsceneJumpStartX) * $fJumpT
            Local $fBaseY = $g_iTeacherCutsceneJumpStartY + ($g_iTeacherCutsceneJumpTargetY - $g_iTeacherCutsceneJumpStartY) * $fJumpT
            Local $fArc = $g_iTeacherCutsceneJumpArc * 4 * $fJumpT * (1 - $fJumpT)
            $g_tScene[$SCENE_PROF_X] = Int($fBaseX)
            $g_tScene[$SCENE_PROF_Y] = Int($fBaseY - $fArc)
            Return ($fJumpT >= 1)

        Case $TCS_ANIM_ONCE
            Local $iOnceAnim = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iOnceStart = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iOnceFrameMs = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            If $iOnceFrameMs <= 0 Then
                ; Sequence et durees de l'original (#1141), un seul passage.
                Local $iOnceElapsed = Int(TimerDiff($g_hTeacherCutsceneStepTimer))
                $g_tScene[$SCENE_PROF_FRAME] = JamesClip_GetColumnAtMs($iOnceAnim, $iOnceElapsed)
                If $iOnceElapsed < JamesClip_GetDurationMs($iOnceAnim) Then Return False
                $g_tScene[$SCENE_PROF_FRAME] = JamesClip_GetLastColumn($iOnceAnim)
                Return True
            EndIf
            Local $iOnceCount = Teacher_GetAnimationFrameCount($iOnceAnim)
            If $iOnceCount < 1 Then $iOnceCount = 1
            Local $iOnceLast = $iOnceCount - 1
            Local $iOnceFrame = $iOnceStart + Int(TimerDiff($g_hTeacherCutsceneStepTimer) / $iOnceFrameMs)
            If $iOnceFrame >= $iOnceLast Then
                $g_tScene[$SCENE_PROF_FRAME] = $iOnceLast
                Return True
            EndIf
            $g_tScene[$SCENE_PROF_FRAME] = $iOnceFrame
            Return False

        Case $TCS_ANIM_RANGE
            Local $iRangeStart = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iRangeEnd = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            Local $iRangeFrameMs = Int($g_aTeacherCutsceneSteps[$iIdx][4])
            If $iRangeFrameMs <= 0 Then $iRangeFrameMs = 120
            Local $iRangeMode = Int($g_aTeacherCutsceneSteps[$iIdx][5])
            Local $iRangeSpan = $iRangeEnd - $iRangeStart
            If $iRangeSpan < 0 Then $iRangeSpan = 0
            Local $iRangeElapsedFrames = Int(TimerDiff($g_hTeacherCutsceneStepTimer) / $iRangeFrameMs)
            Switch $iRangeMode
                Case $TCS_ANIM_RANGE_REVERSE
                    Local $iRevFrame = $iRangeEnd - $iRangeElapsedFrames
                    If $iRevFrame <= $iRangeStart Then
                        $g_tScene[$SCENE_PROF_FRAME] = $iRangeStart
                        Return True
                    EndIf
                    $g_tScene[$SCENE_PROF_FRAME] = $iRevFrame
                    Return False

                Case $TCS_ANIM_RANGE_LOOP
                    Local $iRangeDuration = Int($g_aTeacherCutsceneSteps[$iIdx][6])
                    Local $iLoopLen = $iRangeSpan + 1
                    $g_tScene[$SCENE_PROF_FRAME] = $iRangeStart + Mod($iRangeElapsedFrames, $iLoopLen)
                    If $iRangeDuration <= 0 Then Return True
                    Return (TimerDiff($g_hTeacherCutsceneStepTimer) >= $iRangeDuration)

                Case Else ; $TCS_ANIM_RANGE_FORWARD
                    Local $iFwdFrame = $iRangeStart + $iRangeElapsedFrames
                    If $iFwdFrame >= $iRangeEnd Then
                        $g_tScene[$SCENE_PROF_FRAME] = $iRangeEnd
                        Return True
                    EndIf
                    $g_tScene[$SCENE_PROF_FRAME] = $iFwdFrame
                    Return False
            EndSwitch

        Case $TCS_ANIM_LOOP
            Local $iLoopStart = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iLoopEnd = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            Local $iLoopFrameMs = Int($g_aTeacherCutsceneSteps[$iIdx][4])
            If $iLoopFrameMs <= 0 Then $iLoopFrameMs = 120
            Local $iLoopCount = Int($g_aTeacherCutsceneSteps[$iIdx][5])
            If $iLoopCount < 1 Then $iLoopCount = 1
            Local $sLoopTap = String($g_aTeacherCutsceneSteps[$iIdx][6])
            Local $sLoopSfx = String($g_aTeacherCutsceneSteps[$iIdx][7])
            Local $iLoopLen = $iLoopEnd - $iLoopStart
            If $iLoopLen < 0 Then $iLoopLen = 0
            $iLoopLen += 1
            Local $iLoopElapsed = Int(TimerDiff($g_hTeacherCutsceneStepTimer) / $iLoopFrameMs)
            ; Fin apres nb_boucles iterations completes de la plage.
            If $iLoopElapsed >= $iLoopCount * $iLoopLen Then
                $g_tScene[$SCENE_PROF_FRAME] = $iLoopEnd
                $g_iTeacherCutsceneAnimLoopPrevFrame = -1
                Return True
            EndIf
            Local $iLoopFrame = $iLoopStart + Mod($iLoopElapsed, $iLoopLen)
            ; Au DEBUT de chaque iteration (entree dans start_frame) : tap-text + SFX.
            If $iLoopFrame = $iLoopStart And $iLoopFrame <> $g_iTeacherCutsceneAnimLoopPrevFrame Then
                If $sLoopTap <> "" Then
                    Local $iLoopTapX = 0, $iLoopTapY = 0
                    If TeacherCutscene_GetAnchorScreenPoint($TCS_BURST_ANCHOR_HEAD, $iLoopTapX, $iLoopTapY) Then
                        ; Decalage horizontal cyclique (n%3)*5px : plusieurs tap-texts
                        ; peuvent coexister (rythme rapide) sans se superposer parfaitement.
                        $iLoopTapX += Render_ScaledOffset(Mod($g_iTeacherCutsceneAnimLoopTapCount, 3) * 5)
                        Teacher_SpawnTapText($iLoopTapX, $iLoopTapY, $sLoopTap, 0xFFFFFF)
                        $g_iTeacherCutsceneAnimLoopTapCount += 1
                    EndIf
                EndIf
                If $sLoopSfx <> "" Then Sound_PlaySfx($sLoopSfx)
            EndIf
            $g_tScene[$SCENE_PROF_FRAME] = $iLoopFrame
            $g_iTeacherCutsceneAnimLoopPrevFrame = $iLoopFrame
            Return False

        Case $TCS_SAY
            Local $bAsync = (Int($g_aTeacherCutsceneSteps[$iIdx][3]) <> 0)
            If $bAsync Then
                ; Le step termine immediatement ; la popup expire seule via
                ; TeacherCutscene_UpdateAsyncOverlays. Si une autre SAY est
                ; jouee apres, elle remplace celle en cours.
                Return True
            EndIf
            Local $iDuration = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            If $iDuration <= 0 Then
                $g_sTeacherCutsceneSayText = ""
                $g_hTeacherCutsceneSayTimer = 0
                Return True
            EndIf
            If TimerDiff($g_hTeacherCutsceneStepTimer) >= $iDuration Then
                $g_sTeacherCutsceneSayText = ""
                $g_hTeacherCutsceneSayTimer = 0
                Return True
            EndIf
            Return False

        Case $TCS_SPLASH_SCREEN
            ; Splash toujours async : la cutscene avance immediatement, l'overlay
            ; est gere par TeacherCutscene_TickOverlays (duree + sortie en fondu).
            Return True

        Case $TCS_CHARACTER_SHAKE, $TCS_SCREEN_SHAKE
            Local $bSync = (Int($g_aTeacherCutsceneSteps[$iIdx][4]) <> 0)
            If Not $bSync Then Return True
            Local $iDuration = Int($g_aTeacherCutsceneSteps[$iIdx][3])
            If $iDuration <= 0 Then Return True
            Return (TimerDiff($g_hTeacherCutsceneStepTimer) >= $iDuration)

        Case $TCS_FADE
            Local $iDuration = $g_iTeacherCutsceneFadeDurationMs
            If $iDuration <= 0 Then
                ; Pas de duree : applique la valeur finale du sprite immediatement.
                If $g_iTeacherCutsceneFadeDirection = $TCS_FADE_IN Then
                    $g_fTeacherCutsceneCharAlpha = 1.0
                Else
                    $g_fTeacherCutsceneCharAlpha = 0.0
                EndIf
                Return True
            EndIf
            Local $iElapsed = TimerDiff($g_hTeacherCutsceneStepTimer)
            Local $fRatio = $iElapsed / $iDuration
            If $fRatio >= 1 Then
                If $g_iTeacherCutsceneFadeDirection = $TCS_FADE_IN Then
                    $g_fTeacherCutsceneCharAlpha = 1.0
                Else
                    $g_fTeacherCutsceneCharAlpha = 0.0
                EndIf
                Return True
            EndIf
            If $g_iTeacherCutsceneFadeDirection = $TCS_FADE_IN Then
                $g_fTeacherCutsceneCharAlpha = $fRatio
            Else
                $g_fTeacherCutsceneCharAlpha = 1.0 - $fRatio
            EndIf
            Return False

        Case $TCS_HOP
            Local $bSync = (Int($g_aTeacherCutsceneSteps[$iIdx][3]) <> 0)
            If Not $bSync Then Return True
            Local $iDuration = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            If $iDuration <= 0 Then Return True
            Return (TimerDiff($g_hTeacherCutsceneStepTimer) >= $iDuration)

        Case $TCS_SCENE_FADE
            Local $iDuration = $g_iTeacherCutsceneSceneFadeDurationMs
            If $iDuration <= 0 Then
                ; Pas de duree : applique la valeur finale immediatement.
                If $g_iTeacherCutsceneSceneFadeDirection = $TCS_FADE_IN Then
                    $g_fTeacherCutsceneSceneFadeAlpha = 0.0
                Else
                    $g_fTeacherCutsceneSceneFadeAlpha = 1.0
                EndIf
                Return True
            EndIf
            Local $iElapsed = TimerDiff($g_hTeacherCutsceneStepTimer)
            Local $fRatio = $iElapsed / $iDuration
            If $fRatio >= 1 Then
                If $g_iTeacherCutsceneSceneFadeDirection = $TCS_FADE_IN Then
                    $g_fTeacherCutsceneSceneFadeAlpha = 0.0
                Else
                    $g_fTeacherCutsceneSceneFadeAlpha = 1.0
                EndIf
                Return True
            EndIf
            ; fx.fadeOut / fadeIn : tween en TEase (issue #1493).
            $fRatio = SceneFadeRules_Ease($fRatio)
            If $g_iTeacherCutsceneSceneFadeDirection = $TCS_FADE_IN Then
                $g_fTeacherCutsceneSceneFadeAlpha = 1.0 - $fRatio
            Else
                $g_fTeacherCutsceneSceneFadeAlpha = $fRatio
            EndIf
            Return False

        Case $TCS_CAMERA_JUMP
            Return True

        Case $TCS_CAMERA_TRAVEL
            Local $bSync = (Int($g_aTeacherCutsceneSteps[$iIdx][4]) <> 0)
            If Not $bSync Then Return True
            If Not Room_HasCutsceneCameraOverride() Then Return True
            Return Not Room_IsCutsceneCameraTravelRunning()

        Case $TCS_OVERLAY
            ; L'interpolation de l'alpha vit dans TeacherCutscene_UpdateAsyncOverlays
            ; (elle continue pendant les steps suivants). En async (col 5) le step
            ; se termine immediatement ; en sync il attend la fin du fondu
            ; (timer remis a 0 a l'arrivee sur la cible).
            If Int($g_aTeacherCutsceneSteps[$iIdx][5]) <> 0 Then Return True
            Return ($g_hTeacherCutsceneOverlayTimer = 0)

        Case $TCS_WAIT_CALL
            ; Attend qu'une fonction nommee (col 1, sans argument) retourne vrai.
            ; col 2 = timeout de securite en ms (0 = illimite) : borne l'attente
            ; si la condition ne se realise jamais (etat de jeu inattendu).
            Local $sWaitFn = String($g_aTeacherCutsceneSteps[$iIdx][1])
            If $sWaitFn = "" Then Return True
            Local $iWaitTimeoutMs = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            If $iWaitTimeoutMs > 0 And TimerDiff($g_hTeacherCutsceneStepTimer) >= $iWaitTimeoutMs Then Return True
            Local $vWaitResult = Call($sWaitFn)
            If @error Then Return True
            Return ($vWaitResult = True)

        Case Else
            ; FACE / ANIM / FLOAT_TEXT / BURST / HP_DELTA / SPRITE_OVERRIDE : instantanes.
            Return True
    EndSwitch
EndFunc

; Deplacement de James en classe (US #1160) : tout step MOVE_* vise une case de
; la grille de navigation, rejointe par l'A* et le deplacement case a case
; (NavClass). Les points monde (MOVE_TO, MOVE_REL, resolveurs) sont ramenes a
; leur case ; d'un resolveur, seul le dernier point compte : le chemin, c'est
; l'A* qui le trace.
; Hors classe (US #1165), les reperes (MOVE_NODE) passent par la grille de la
; piece, suivis de leur glisse sur le meuble ; les points monde des autres steps
; glissent en ligne droite, comme les pull de l'original. Rend False quand le
; step n'utilise pas la grille.
Func TeacherCutscene_BeginGridMove($iIdx, $iType)
    $g_bTeacherCutsceneGlidePending = False
    ; Une glisse ($TCS_PULL) encore en route est soldee avant de marcher.
    TeacherCutscene_FinishPull()
    If Not Scene_IsSchool() Then Return TeacherCutscene_BeginRoomMove($iIdx, $iType)
    Local $iX = 0, $iY = 0
    If Not TeacherCutscene_ResolveSchoolMoveCell($iIdx, $iType, $iX, $iY) Then
        NavClass_TeacherCancel()
        Return True
    EndIf
    ; Le multiplicateur du step (un resolveur peut l'avoir pose), puis la
    ; fatigue (Teacher.goto : tmpSpeedMul *= 0.7).
    Local $fMul = TeacherCutscene_GetMoveSpeedMult() * TeacherTired_GetWalkSpeedMult()
    NavClass_TeacherGotoCell($iX, $iY, $fMul)
    Return True
EndFunc

; MOVE_NODE hors classe : la case du repere par la grille, et sa glisse.
Func TeacherCutscene_BeginRoomMove($iIdx, $iType)
    Local $iSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    If $iType <> $TCS_MOVE_NODE Or Not NavRoom_HasGrid($iSceneType) Then Return False
    Local $iSpot = Int($g_aTeacherCutsceneSteps[$iIdx][2])
    Local $iX = 0, $iY = 0
    If Not NavRoom_SpotCell($iSceneType, $iSpot, $iX, $iY) Then
        NavClass_TeacherCancel()
        Return True
    EndIf
    $g_bTeacherCutsceneGlidePending = NavRoom_SpotGlide($iSceneType, $iSpot, $g_fTeacherCutsceneGlideX, $g_fTeacherCutsceneGlideY)
    Local $fMul = TeacherCutscene_GetMoveSpeedMult() * TeacherTired_GetWalkSpeedMult()
    NavClass_TeacherGotoCell($iX, $iY, $fMul)
    Return True
EndFunc

; Point monde d'un repere (cible d'un saut, ancrage d'un effet) : $NAV_SPOT_* en
; classe, reperes de NavRoom.au3 hors classe.
Func TeacherCutscene_ResolveSpotWorld($iSceneType, $iSpot, ByRef $fX, ByRef $fY)
    If Int($iSceneType) = $SCENE_TYPE_SCHOOL Then Return NavClass_SpotFeet(Int($iSpot), $fX, $fY)
    Return NavRoom_SpotWorld(Int($iSceneType), Int($iSpot), $fX, $fY)
EndFunc

; Point d'arret de James sur la case d'un repere (sa position dans la case
; comprise), sans le point de glisse du meuble : la base d'un $TCS_PULL.
Func TeacherCutscene_ResolveSpotStand($iSceneType, $iSpot, ByRef $fX, ByRef $fY)
    If Int($iSceneType) = $SCENE_TYPE_SCHOOL Then Return NavClass_SpotFeet(Int($iSpot), $fX, $fY)
    Local $iCellX = 0, $iCellY = 0
    If Not NavRoom_SpotCell(Int($iSceneType), Int($iSpot), $iCellX, $iCellY) Then Return False
    NavClass_TeacherCellFeet($iCellX, $iCellY, $fX, $fY)
    Return True
EndFunc

; Case visee par un step de deplacement en classe. False : rien a viser (resolveur
; vide), James reste ou il est.
Func TeacherCutscene_ResolveSchoolMoveCell($iIdx, $iType, ByRef $iX, ByRef $iY)
    Switch $iType
        Case $TCS_MOVE_TO
            NavClass_FeetToCell(Number($g_aTeacherCutsceneSteps[$iIdx][1]), Number($g_aTeacherCutsceneSteps[$iIdx][2]), $iX, $iY)
            Return True

        Case $TCS_MOVE_REL
            NavClass_FeetToCell($g_tScene[$SCENE_PROF_X] + Number($g_aTeacherCutsceneSteps[$iIdx][1]), _
                    $g_tScene[$SCENE_PROF_Y] + Number($g_aTeacherCutsceneSteps[$iIdx][2]), $iX, $iY)
            Return True

        Case $TCS_MOVE_NODE
            Return NavClass_SpotCell(Int($g_aTeacherCutsceneSteps[$iIdx][2]), $iX, $iY)

        Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            Local $aPath = TeacherCutscene_InvokeResolver($iIdx)
            If Not IsArray($aPath) Then Return False
            If UBound($aPath) = 0 Then Return False
            NavClass_FeetToCell(Number($aPath[UBound($aPath) - 1][0]), Number($aPath[UBound($aPath) - 1][1]), $iX, $iY)
            Return True
    EndSwitch
    Return False
EndFunc

Func TeacherCutscene_InvokeResolver($iIdx)
    Local $sFn = String($g_aTeacherCutsceneSteps[$iIdx][1])
    If $sFn = "" Then
        Local $aEmpty[0][2]
        Return $aEmpty
    EndIf
    Local $iArg1 = Int($g_aTeacherCutsceneSteps[$iIdx][2])
    Local $iArg2 = Int($g_aTeacherCutsceneSteps[$iIdx][3])
    Local $vResult = Call($sFn, $iArg1, $iArg2)
    If @error Or Not IsArray($vResult) Then
        Local $aEmpty[0][2]
        Return $aEmpty
    EndIf
    Return $vResult
EndFunc

; Duree d'affichage (ms) d'un segment de dialogue selon sa longueur :
; (nombre de mots / 3) secondes, avec un minimum de 1 seconde. Utilise pour
; les repliques contenant "|" (plusieurs dialogues enchaines, cf issue #547).
Func TeacherCutscene_SayDurationMs($sText)
    Return BubbleRules_SayMs($sText)
EndFunc

; Bulle de James (SpeechBubble_DrawAll). Fond par defaut : speechColor de
; Teacher (say) ; un fond impose garde sa couleur, une bulle d'evenement la
; borne (BubbleStyle_BgRgb). Au lit, headY passe de 6 a -4 (Manager.hx l. 1283).
Func TeacherCutscene_SubmitSayBubble()
    If $g_sTeacherCutsceneSayText = "" Then Return
    Local $fX = 0, $fY = 0
    Teacher_GetIsoWorldPoint($fX, $fY)
    Local $iBg = -1
    If $g_iTeacherCutsceneSayBgColor <> 0 Then $iBg = BitAND($g_iTeacherCutsceneSayBgColor, 0xFFFFFF)
    Local $iHeadY = Teacher_IsDrawnSickInBed() ? $BUBBLE_HEAD_Y_TEACHER_IN_BED : $BUBBLE_HEAD_Y_TEACHER
    SpeechBubble_Submit("teacher", $g_iTeacherCutsceneSayStamp, $g_iTeacherCutsceneSayKind, $g_sTeacherCutsceneSayText, _
            $BUBBLE_SPEECH_TEACHER_RGB, $iBg, $g_bTeacherCutsceneSayLeft, Scene_IsSchool(), _
            Render_WorldToScreenX($fX), Render_WorldToScreenY($fY), $iHeadY)
EndFunc

; Lance le fondu enchaine (fx.crossFade). $iRgb : couleur RGB du voile.
Func TeacherCutscene_StartCrossFade($iRgb, $iFadeMs, $iGapMs)
    $g_iTeacherCutsceneCrossFadeColor = BitAND(Int($iRgb), 0x00FFFFFF)
    $g_iTeacherCutsceneCrossFadeMs = Int($iFadeMs)
    $g_iTeacherCutsceneCrossFadeGapMs = Int($iGapMs)
    $g_hTeacherCutsceneCrossFadeTimer = TimerInit()
EndFunc

; Opacite courante du fondu enchaine (0 quand il est fini ou absent).
Func TeacherCutscene_GetCrossFadeAlpha()
    If $g_hTeacherCutsceneCrossFadeTimer = 0 Then Return 0.0
    Local $fFade = $g_iTeacherCutsceneCrossFadeMs
    If $fFade < 1 Then $fFade = 1
    Local $fT = TimerDiff($g_hTeacherCutsceneCrossFadeTimer)
    Local $fBackAt = $g_iTeacherCutsceneCrossFadeGapMs + $fFade
    ; Deux tweens en TEase (Fx.crossFade, issue #1493).
    If $fT < $fFade Then Return SceneFadeRules_Ease($fT / $fFade)
    If $fT < $fBackAt Then Return 1.0
    If $fT < $fBackAt + $fFade Then Return 1.0 - SceneFadeRules_Ease(($fT - $fBackAt) / $fFade)
    $g_hTeacherCutsceneCrossFadeTimer = 0
    Return 0.0
EndFunc

; Remplit toute la zone logique (game view + HUD) d'un calque de couleur
; semi-opaque. $fAlpha 0..1, $iColor RGB. No-op si alpha <= 0.
Func TeacherCutscene_FillLogicalOverlay($hGraphics, $fAlpha, $iColor)
    Local $iAlphaByte = Int($fAlpha * 255)
    If $iAlphaByte > 255 Then $iAlphaByte = 255
    If $iAlphaByte <= 0 Then Return
    Local $iArgb = BitOR(BitShift($iAlphaByte, -24), BitAND($iColor, 0x00FFFFFF))
    Local $hBrush = _GDIPlus_BrushCreateSolid($iArgb)
    If $hBrush = 0 Then Return
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

; Dessine le calque overlay ($TCS_OVERLAY) marque "sous le HUD". A appeler
; AVANT le rendu du HUD pour que celui-ci reste lisible par dessus
; l'assombrissement de la scene (ex. extinction de la lumiere).
Func TeacherCutscene_DrawUnderHudOverlays($hGraphics)
    If $hGraphics = 0 Then Return
    Local $fAlpha = 0.0
    Local $iColor = 0
    If TeacherCutscene_GetOverlay($TCS_OVERLAY_UNDER_HUD, $fAlpha, $iColor) Then
        TeacherCutscene_FillLogicalOverlay($hGraphics, $fAlpha, $iColor)
    EndIf
EndFunc

; Fondu enchaine (fx.crossFade) : ajoute en DP_INTERF dans l'original, il couvre
; la scene, ses bulles ET l'interface (issue #1309).
Func TeacherCutscene_DrawCrossFade($hGraphics)
    If $hGraphics = 0 Then Return
    Local $fCrossFade = TeacherCutscene_GetCrossFadeAlpha()
    If $fCrossFade > 0 Then TeacherCutscene_FillLogicalOverlay($hGraphics, $fCrossFade, $g_iTeacherCutsceneCrossFadeColor)
EndFunc

; Dessine l'overlay SPLASH_SCREEN (gros texte centre sans fond). A appeler en
; fin de pipeline de rendu, par dessus le HUD. La bulle de James, elle, passe
; sous le HUD avec les autres (TeacherCutscene_SubmitSayBubble).
Func TeacherCutscene_DrawOverlays($hGraphics)
    If $hGraphics = 0 Then Return

    ; Overlay de fade scene-wide (couvre la totalite de la zone logique :
    ; game view + HUD). Dessine en premier pour que SAY/SPLASH/editeurs
    ; restent au-dessus si jamais ils sont actifs en parallele.
    Local $fSceneFadeAlpha = 0.0
    Local $iSceneFadeColor = 0
    If TeacherCutscene_GetSceneFadeOverlay($fSceneFadeAlpha, $iSceneFadeColor) Then
        TeacherCutscene_FillLogicalOverlay($hGraphics, $fSceneFadeAlpha, $iSceneFadeColor)
    EndIf

    ; Calque overlay marque "sur le HUD" : assombrit aussi le HUD.
    Local $fOverlayAlpha = 0.0
    Local $iOverlayColor = 0
    If TeacherCutscene_GetOverlay($TCS_OVERLAY_OVER_HUD, $fOverlayAlpha, $iOverlayColor) Then
        TeacherCutscene_FillLogicalOverlay($hGraphics, $fOverlayAlpha, $iOverlayColor)
    EndIf

    If $g_sTeacherCutsceneSplashText <> "" Then
        TeacherCutscene_DrawSplashScreen($hGraphics, $g_sTeacherCutsceneSplashText, $g_iTeacherCutsceneSplashColor, $g_iTeacherCutsceneSplashOutlineColor)
    EndIf
EndFunc

; Arme le splash plein ecran (texte + contour), toujours asynchrone : il
; s'efface seul au bout de $iDurationMs (TeacherCutscene_UpdateAsyncOverlays).
; Appele par le step $TCS_SPLASH_SCREEN et par le verbe $SKS_SPLASH des
; partitions (bandeaux de fin de cours et de crise de nerfs, issue #1175).
; Couleurs a 0 = celles par defaut du splash.
Func TeacherCutscene_ShowSplash($sText, $iDurationMs, $iColor = 0, $iOutline = 0, $iEdge = $TCS_SPLASH_EDGE_NONE, $iMode = $TCS_SPLASH_MODE_CENTER)
    $g_sTeacherCutsceneSplashText = String($sText)
    $g_iTeacherCutsceneSplashDurationMs = Int($iDurationMs)
    $g_hTeacherCutsceneSplashTimer = TimerInit()
    If Int($iColor) = 0 Then $iColor = $TCS_SPLASH_DEFAULT_COLOR
    $g_iTeacherCutsceneSplashColor = Int($iColor)
    If Int($iOutline) = 0 Then $iOutline = $TCS_SPLASH_OUTLINE_COLOR
    $g_iTeacherCutsceneSplashOutlineColor = Int($iOutline)
    $g_iTeacherCutsceneSplashEdge = Int($iEdge)
    $g_iTeacherCutsceneSplashMode = Int($iMode)
EndFunc

Func TeacherCutscene_DrawSplashScreen($hGraphics, $sText, $iColor, $iOutlineColor)
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iSize = $TCS_SPLASH_FONT_SIZE

    Local $iTextWidth = 0
    Local $iTextHeight = Render_NormalizeFontSize($iSize)
    Local $aMeasure = Render_MeasureSmallText($hGraphics, $sText, $iSize)
    If IsArray($aMeasure) Then
        $iTextWidth = Int($aMeasure[0])
        $iTextHeight = Int($aMeasure[1])
    EndIf
    If $iTextWidth <= 0 Then $iTextWidth = StringLen($sText) * Int($iTextHeight / 2)

    Local $iCenterX = Int(($iLogicalW - $iTextWidth) / 2)
    Local $iCenterY = Int(($iLogicalH - $iTextHeight) / 2) - Int($iTextHeight / 4)

    Local $iEdge = $g_iTeacherCutsceneSplashEdge
    Local $iMode = $g_iTeacherCutsceneSplashMode

    Local $iX = $iCenterX
    Local $iY = $iCenterY
    Local $fAlpha = 1.0

    If $iEdge <> $TCS_SPLASH_EDGE_NONE Then
        ; Position "cible" stable selon le mode (centre vs colle au bord).
        Local $iTargetX = $iCenterX
        Local $iTargetY = $iCenterY
        If $iMode = $TCS_SPLASH_MODE_EDGE Then
            Switch $iEdge
                Case $TCS_SPLASH_EDGE_LEFT
                    $iTargetX = $TCS_SPLASH_EDGE_MARGIN_PX
                Case $TCS_SPLASH_EDGE_RIGHT
                    $iTargetX = $iLogicalW - $iTextWidth - $TCS_SPLASH_EDGE_MARGIN_PX
                Case $TCS_SPLASH_EDGE_TOP
                    $iTargetY = $TCS_SPLASH_EDGE_MARGIN_PX
                Case $TCS_SPLASH_EDGE_BOTTOM
                    $iTargetY = $iLogicalH - $iTextHeight - $TCS_SPLASH_EDGE_MARGIN_PX
            EndSwitch
        EndIf

        ; Position "hors-ecran" cote bord d'origine (point de depart slide-in et
        ; point de fuite sortie en MODE_CENTER).
        Local $iOffX = $iTargetX
        Local $iOffY = $iTargetY
        Switch $iEdge
            Case $TCS_SPLASH_EDGE_LEFT
                $iOffX = -$iTextWidth
            Case $TCS_SPLASH_EDGE_RIGHT
                $iOffX = $iLogicalW
            Case $TCS_SPLASH_EDGE_TOP
                $iOffY = -$iTextHeight
            Case $TCS_SPLASH_EDGE_BOTTOM
                $iOffY = $iLogicalH
        EndSwitch

        Local $iElapsed = 0
        If $g_hTeacherCutsceneSplashTimer <> 0 Then
            $iElapsed = Int(TimerDiff($g_hTeacherCutsceneSplashTimer))
        EndIf
        Local $iDuration = $g_iTeacherCutsceneSplashDurationMs
        Local $iSlideIn = $TCS_SPLASH_SLIDE_IN_MS
        Local $iFadeOut = $TCS_SPLASH_FADE_OUT_MS
        ; Garde-fou : si la duree est trop courte pour contenir IN+OUT, on
        ; reduit proportionnellement.
        If $iSlideIn + $iFadeOut > $iDuration And $iDuration > 0 Then
            Local $fScale = $iDuration / ($iSlideIn + $iFadeOut)
            $iSlideIn = Int($iSlideIn * $fScale)
            $iFadeOut = Int($iFadeOut * $fScale)
        EndIf
        Local $iFadeStart = $iDuration - $iFadeOut

        If $iElapsed < $iSlideIn Then
            ; Phase IN : interpolation hors-ecran -> cible, alpha plein.
            Local $fT = 1.0
            If $iSlideIn > 0 Then $fT = $iElapsed / $iSlideIn
            If $fT < 0 Then $fT = 0
            If $fT > 1 Then $fT = 1
            $iX = Int($iOffX + ($iTargetX - $iOffX) * $fT)
            $iY = Int($iOffY + ($iTargetY - $iOffY) * $fT)
            $fAlpha = 1.0
        ElseIf $iElapsed < $iFadeStart Then
            ; Phase HOLD : cible stable, alpha plein.
            $iX = $iTargetX
            $iY = $iTargetY
            $fAlpha = 1.0
        Else
            ; Phase OUT : alpha 1 -> 0 ; en MODE_CENTER on derive de quelques
            ; pixels dans le sens du mouvement initial (continuation, pas
            ; retour vers le bord), en MODE_EDGE on reste en place.
            Local $fT = 1.0
            If $iFadeOut > 0 Then $fT = ($iElapsed - $iFadeStart) / $iFadeOut
            If $fT < 0 Then $fT = 0
            If $fT > 1 Then $fT = 1
            If $iMode = $TCS_SPLASH_MODE_CENTER Then
                Local $iDriftX = 0
                Local $iDriftY = 0
                Switch $iEdge
                    Case $TCS_SPLASH_EDGE_LEFT
                        $iDriftX = $TCS_SPLASH_FADE_OUT_DRIFT_PX
                    Case $TCS_SPLASH_EDGE_RIGHT
                        $iDriftX = -$TCS_SPLASH_FADE_OUT_DRIFT_PX
                    Case $TCS_SPLASH_EDGE_TOP
                        $iDriftY = $TCS_SPLASH_FADE_OUT_DRIFT_PX
                    Case $TCS_SPLASH_EDGE_BOTTOM
                        $iDriftY = -$TCS_SPLASH_FADE_OUT_DRIFT_PX
                EndSwitch
                $iX = Int($iTargetX + $iDriftX * $fT)
                $iY = Int($iTargetY + $iDriftY * $fT)
            Else
                $iX = $iTargetX
                $iY = $iTargetY
            EndIf
            $fAlpha = 1.0 - $fT
            If $fAlpha < 0 Then $fAlpha = 0
        EndIf
    EndIf

    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iOutlineColor, $fAlpha, $TCS_SPLASH_OUTLINE_THICKNESS)
EndFunc

Func TeacherCutscene_GetAnchorScreenPoint($iAnchor, ByRef $iX, ByRef $iY)
    Switch $iAnchor
        Case $TCS_BURST_ANCHOR_HEAD
            Return Teacher_GetHeadAnchorScreenPoint($iX, $iY)

        Case $TCS_BURST_ANCHOR_FEET
            $iX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
            $iY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
            Return True
    EndSwitch
    Return False
EndFunc

; Resout la position ecran d'un BURST_AT en fonction du mode d'ancrage.
; HEAD/FEET reprennent l'ancrage de James ; POINT prend (col3,col4) en
; coordonnees monde ; NODE prend (col3=scene_type, col4=node_id) dans le
; graphe ScenePath.
Func TeacherCutscene_GetBurstAtScreenPoint($iAnchor, $iCol3, $iCol4, ByRef $iX, ByRef $iY)
    Switch $iAnchor
        Case $TCS_BURST_ANCHOR_HEAD
            Return Teacher_GetHeadAnchorScreenPoint($iX, $iY)

        Case $TCS_BURST_ANCHOR_FEET
            $iX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
            $iY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
            Return True

        Case $TCS_BURST_ANCHOR_POINT
            $iX = Render_WorldToScreenX($iCol3)
            $iY = Render_WorldToScreenY($iCol4)
            Return True

        Case $TCS_BURST_ANCHOR_NODE
            Local $fSpotX = 0, $fSpotY = 0
            If Not TeacherCutscene_ResolveSpotWorld($iCol3, $iCol4, $fSpotX, $fSpotY) Then Return False
            $iX = Render_WorldToScreenX($fSpotX)
            $iY = Render_WorldToScreenY($fSpotY)
            Return True
    EndSwitch
    Return False
EndFunc

; Resout la position monde d'un SHOCKWAVE en fonction du mode d'ancrage.
; PROF prend la position courante de James, POINT prend (col2,col3),
; NODE prend (col2=scene_type, col3=node_id).
Func TeacherCutscene_GetShockwaveWorldPoint($iAnchor, $iCol2, $iCol3, ByRef $iX, ByRef $iY)
    Switch $iAnchor
        Case $TCS_SHOCKWAVE_AT_PROF
            $iX = $g_tScene[$SCENE_PROF_X]
            $iY = $g_tScene[$SCENE_PROF_Y]
            Return True

        Case $TCS_SHOCKWAVE_AT_POINT
            $iX = $iCol2
            $iY = $iCol3
            Return True

        Case $TCS_SHOCKWAVE_AT_NODE
            Local $fWaveX = 0, $fWaveY = 0
            If Not TeacherCutscene_ResolveSpotWorld($iCol2, $iCol3, $fWaveX, $fWaveY) Then Return False
            $iX = Int($fWaveX)
            $iY = Int($fWaveY)
            Return True
    EndSwitch
    Return False
EndFunc

; Appelle la fonction nommee dans la col 1 avec les 4 arguments des cols 2..5.
; La fonction cible peut accepter de 0 a 4 arguments : on essaie d'abord avec
; les 4 puis on degrade si AutoIt rapporte "trop d'arguments" (@extended=2).
Func TeacherCutscene_InvokeCall($iIdx)
    Local $sFn = String($g_aTeacherCutsceneSteps[$iIdx][1])
    If $sFn = "" Then Return
    Local $v1 = $g_aTeacherCutsceneSteps[$iIdx][2]
    Local $v2 = $g_aTeacherCutsceneSteps[$iIdx][3]
    Local $v3 = $g_aTeacherCutsceneSteps[$iIdx][4]
    Local $v4 = $g_aTeacherCutsceneSteps[$iIdx][5]
    Call($sFn, $v1, $v2, $v3, $v4)
    If Not (@error And @extended = 2) Then Return
    Call($sFn, $v1, $v2, $v3)
    If Not (@error And @extended = 2) Then Return
    Call($sFn, $v1, $v2)
    If Not (@error And @extended = 2) Then Return
    Call($sFn, $v1)
    If Not (@error And @extended = 2) Then Return
    Call($sFn)
EndFunc

; Positionne un flag global identifie par son nom logique. Centralise les
; flags accessibles depuis une cinematique sans exposer les variables
; globales au moteur.
;
; Tremblements d'ecran de la cinematique d'arrivee en classe, ceux de l'original
; (Manager.hx, arrivee newDay, issue #1183) : shake(pow, ms).
; Ouverture de la porte : shake(1, 300) juste avant openDoor().
Global Const $SCHOOL_DOOR_OPEN_SHAKE_POW = 1
Global Const $SCHOOL_DOOR_OPEN_SHAKE_MS = 300
; Fermeture sans violence : closeDoor() joue shake(0.3, 300) (aussi utilise par
; SceneScore_CbDoor).
Global Const $SCHOOL_DOOR_CLOSE_SHAKE_POW = 0.3
Global Const $SCHOOL_DOOR_CLOSE_SHAKE_MS = 300
; Bonjour des eleves : shake(2, 300).
Global Const $SCHOOL_HELLO_SHAKE_POW = 2
Global Const $SCHOOL_HELLO_SHAKE_MS = 300
; « Fight » : 200 >> shake(0.6, 500), 200 ms apres le grand texte
; ($ARRIVAL_FIGHT_DELAY_MS, School_ArrivalScoreFight).
Global Const $SCHOOL_FIGHT_SHAKE_POW = 0.6
Global Const $SCHOOL_FIGHT_SHAKE_MS = 500

Func TeacherCutscene_SetFlag($sFlag, $iValue)
    Local $bValue = ($iValue <> 0)
    Switch $sFlag
        Case "prof_resting"
            $g_tScene[$SCENE_PROF_RESTING] = $bValue
            If $bValue Then
                $g_tScene[$SCENE_PROF_REST_TIMER] = TimerInit()
            Else
                $g_tScene[$SCENE_PROF_REST_TIMER] = 0
            EndIf
        Case "staff_room_door_open"
            ; La porte est cuite dans le decor statique (issue #565) : sur
            ; changement reel, rebuild pour rendre l'etat visible (issue #607).
            If $bValue <> $g_bStaffRoomDoorOpen Then
                TeacherCutscene_PlayDoorSfx($bValue)
                $g_bStaffRoomDoorOpen = $bValue
                Render_RebuildStaticScene()
            EndIf
        Case "school_intro_door_open"
            If $bValue <> $g_bSchoolIntroDoorOpen Then
                TeacherCutscene_PlayDoorSfx($bValue)
                ; Tremblement d'ecran de l'original : shake(1, 300) a l'ouverture,
                ; celui de closeDoor() (shake(0.3, 300)) a la fermeture (#1183).
                If $bValue Then
                    TeacherCutscene_StartScreenShake(0, SkillScoreUnits_ShakePx($SCHOOL_DOOR_OPEN_SHAKE_POW), $SCHOOL_DOOR_OPEN_SHAKE_MS)
                Else
                    TeacherCutscene_StartScreenShake(0, SkillScoreUnits_ShakePx($SCHOOL_DOOR_CLOSE_SHAKE_POW), $SCHOOL_DOOR_CLOSE_SHAKE_MS)
                EndIf
            EndIf
            $g_bSchoolIntroDoorOpen = $bValue
            Render_RefreshClassroomDoor()
        Case "staff_room_go_to_class_used"
            $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = $bValue
        Case "home_pyjama"
            $g_bHomePyjama = $bValue
    EndSwitch
EndFunc

; Joue le SFX correspondant a une transition d'etat de porte pilotee par
; cinematique : ouverture -> 65__SFX_doorOpen, fermeture -> 39__SFX_doorClose.
; Centralise ici (appele depuis TeacherCutscene_SetFlag sur changement reel du
; flag) pour garantir le son a CHAQUE ouverture/fermeture de porte, sans avoir a
; ajouter un step SFX explicite dans chaque cinematique.
; Volumes de l'original (issue #1342) : openDoor joue doorOpen a 1, closeDoor
; joue doorClose a 0.5 (Manager.hx l. 2847 et 2859).
Func TeacherCutscene_PlayDoorSfx($bOpen)
    If $bOpen Then
        Sound_PlaySfx($SCHOOL_DOOR_OPEN_SFX)
    Else
        Sound_PlaySfxEx($SCHOOL_DOOR_CLOSE_SFX, $SCS_VOL_DOOR_CLOSE)
    EndIf
EndFunc

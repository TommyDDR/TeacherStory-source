#include-once

; ============================================================================
; Coupure des animations (US #1075) : touche de debug A
; ----------------------------------------------------------------------------
; Bascule en memoire, jamais sauvegardee, comme les autres touches de debug
; (B, P, K, M...). Animations coupees, tout ce qui bouge est solde sur-le-champ,
; SAUF ce qui informe le joueur de ce qui vient de se passer :
;   - les pertes de vie (icones de perte, trainee du HUD, variations de PV) ;
;   - la bulle du nom d'attaque d'un eleve ;
;   (les gains de note et d'XP des eleves vaincus sont des retours de jeu depuis
;   l'issue #1137 : avances en accelere comme les mises en scene) ;
;   - la file sequencee (250 ms d'ecart entre deux eleves) ;
;   - les animations d'idle (tetes, decor, jauge, aura...).
;
; Deux mecanismes, choisis pour ne RIEN changer au gameplay :
;
;   1. Les cinematiques de James jouent en mode instantane
;      (TeacherCutscene_PlayStepInstant) : les steps qui prennent du temps sont
;      soldes a leur etat final, les steps porteurs d'etat (CALL, SET_FLAG,
;      HP_DELTA...) jouent normalement, et les attentes WAIT_CALL sont gardees --
;      certaines attendent le joueur (choix de la main levee, billet de retard).
;
;   2. Les mises en scene pilotees par le delta de frame (modules *Anim.au3,
;      marche des eleves, deplacement de table, livreur...) ne sont pas jetees
;      par leur Reset : elles sont AVANCEES EN ACCELERE (Anim_StepStaging), leurs
;      Update tournant en boucle avec un delta force, sons et effets coupes. Elles
;      deroulent donc exactement leur automate, effets differes compris -- l'etat
;      Chouchou pose en fin de « Choisir un chouchou », la liste des eleves
;      reveilles par la « Sonnerie », que son Reset viderait avant l'effet.
;
; Ce qui attend une horloge murale (TimerDiff) ou une animation gardee (perte de
; vie) n'avance pas en accelere : l'attente se fait en temps reel, comme avant.
; ============================================================================

; Pas de l'avance acceleree : la borne haute d'Engine_GetMoveDeltaSeconds, pour
; que les marcheurs avancent d'autant que les automates a chaque pas.
Global Const $ANIM_FF_STEP_MS = 50

; Budget de pas par frame (10 s simulees). Il ne sert que quand une mise en scene
; reste occupee sans pouvoir avancer en accelere (cf. en-tete) : il borne alors
; le cout de chaque frame d'attente.
Global Const $ANIM_FF_MAX_STEPS_PER_FRAME = 200

Global $g_bAnimDisabled = False
; Vrai pendant un pas d'avance acceleree : Gfx_Play* et Sound_PlaySfx ne jouent
; rien, sans quoi tous les effets et les sons d'une mise en scene partiraient
; dans la meme frame.
Global $g_bAnimMuted = False
Global $g_iAnimFfFrameId = -1
Global $g_iAnimFfStepsLeft = 0

Func Anim_IsDisabled()
    Return $g_bAnimDisabled
EndFunc

Func Anim_IsMuted()
    Return $g_bAnimMuted
EndFunc

Func Anim_Toggle()
    $g_bAnimDisabled = Not $g_bAnimDisabled
    ConsoleWrite("[Anim] animations " & ($g_bAnimDisabled ? "desactivees" : "activees") & @CRLF)
    Anim_ResetStreetActors()
EndFunc

; Acteurs de rue : coupes avec les animations, leurs Update ne tournent plus
; (cf. Game_Update). Rearmes a CHAQUE bascule : a la coupure pour faire
; disparaitre celui qui traversait, au retour parce que leurs cadences de spawn
; sont des horloges murales (TimerInit) qui ont couru pendant la coupure -- sans
; quoi ils reapparaitraient tous a la meme frame (cf. StreetActor_ResetAll).
Func Anim_ResetStreetActors()
    ; StreetActor_ResetAll rearme aussi le dirlo du couloir (issue #1177).
    StreetActor_ResetAll()
    Bus_ResetForCourse()
EndFunc

; Appelee chaque frame en fin de Game_Update, apres tout ce qui peut demarrer une
; mise en scene : rien de ce qui a ete lance dans la frame n'est donc rendu.
Func Anim_Update()
    If Not $g_bAnimDisabled Then Return

    ; Mise en scene d'une attaque d'eleve : soldee sur-le-champ, ses effets
    ; appliques. La bulle du nom d'attaque, posee avant elle, reste affichee.
    If StudentAttackAnim_IsActive() Then StudentAttackAnim_SkipToEnd()

    While Anim_StepStaging()
    WEnd
EndFunc

; Avance d'un pas ($ANIM_FF_STEP_MS) les mises en scene encore occupees, dans
; l'ordre de Game_Update. Seuls les systemes occupes sont avances : un automate
; qui en attend un autre (« Au tableau ! » attend la marche de l'eleve) avance
; avec lui. Rend False quand il n'y a plus rien a avancer, ou quand le budget de
; la frame est epuise. Sert aussi aux attentes WAIT_CALL des cinematiques
; (TeacherCutscene_FastForwardWait).
Func Anim_StepStaging()
    If Not $g_bAnimDisabled Then Return False

    If $g_iAnimFfFrameId <> $g_iEngineFrameId Then
        $g_iAnimFfFrameId = $g_iEngineFrameId
        $g_iAnimFfStepsLeft = $ANIM_FF_MAX_STEPS_PER_FRAME
    EndIf
    If $g_iAnimFfStepsLeft <= 0 Then Return False

    Local $bSchool = Scene_IsSchool()
    Local $bSummon = ForeignAssistant_IsSummonVfxActive()
    Local $bSkillAnims = Not SkillAnim_AreAllIdle()
    ; Le livreur marche aussi hors classe (issue #1211).
    Local $bLivreur = Livreur_IsMoving()
    Local $bWalks = $bSchool And StudentWalk_IsBusy()
    Local $bMoveTable = $bSchool And MoveTableAnim_IsActive()
    Local $bLate = $bSchool And LateStudent_IsEntranceWalking()
    ; L'infirmiere (issue #1151) : ses pull et sa bulle, au rythme de sa partition.
    Local $bMedic = HomeMedic_IsBusy()
    If Not ($bSummon Or $bSkillAnims Or $bLivreur Or $bWalks Or $bMoveTable Or $bLate Or $bMedic) Then Return False

    $g_iAnimFfStepsLeft -= 1
    Local $fRealDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    $g_tEngine[$ENGINE_DELTA_MS] = $ANIM_FF_STEP_MS
    $g_bAnimMuted = True

    If $bSummon Then ForeignAssistant_Update()
    If $bLivreur Then Livreur_Update()
    If $bSkillAnims Then SkillAnim_UpdateAlways()
    If $bWalks Then StudentWalk_Update()
    If $bMoveTable Then MoveTableAnim_Update()
    If $bSkillAnims And $bSchool Then SkillAnim_UpdateSchool()
    If $bLate Then LateStudent_Update()
    If $bMedic Then HomeMedic_Tick($ANIM_FF_STEP_MS)

    $g_bAnimMuted = False
    $g_tEngine[$ENGINE_DELTA_MS] = $fRealDeltaMs
    Return True
EndFunc

#include-once

; ============================================================================
; Voile d'arrivee (issue #1493)
; ----------------------------------------------------------------------------
; Le « masque de chargement » de l'original (Manager.hx l. 467-483) : chaque entree
; dans une scene -- classe, salle des profs, maison, arret maladie, partie chargee --
; se decouvre en 1500 ms. Il part avec la cinematique d'arrivee sans la retenir.
;
; Pose en DP_INTERF avant la creation du HUD, il couvre la scene et ses bulles, pas
; le HUD. Les voiles de sortie (fx.fadeOut), ajoutes plus tard, couvrent tout : ce
; sont les $TCS_SCENE_FADE des cinematiques.
; ============================================================================

Global $g_bSceneArrivalFade = False
Global $g_fSceneArrivalFadeMs = 0

; Entree dans une scene : le voile de sortie s'efface, celui d'arrivee le remplace
; dans la meme image.
Func SceneArrivalFade_Start()
    TeacherCutscene_ForceSceneFadeOverlay(0, $SCS_SHADOW_RGB)
    $g_fSceneArrivalFadeMs = 0
    ; Animations coupees (US #1075) : pas de voile.
    $g_bSceneArrivalFade = Not Anim_IsDisabled()
    ; Le travelling d'arrivee part avec le voile (issue #1502).
    CameraScroll_BeginSceneArrival()
EndFunc

Func SceneArrivalFade_Stop()
    $g_bSceneArrivalFade = False
EndFunc

; Chaque image (Game_Update). Derriere un ecran qui masque la zone de jeu, le voile
; attend : il se leve quand la scene se montre.
Func SceneArrivalFade_Update()
    If Not $g_bSceneArrivalFade Then Return
    If Anim_IsDisabled() Then
        SceneArrivalFade_Stop()
        Return
    EndIf
    If SceneArrivalFade_IsSceneHidden() Then Return
    $g_fSceneArrivalFadeMs += SceneFadeRules_Step($g_tEngine[$ENGINE_DELTA_MS])
    If SceneFadeRules_IsArrivalOver($g_fSceneArrivalFadeMs) Then SceneArrivalFade_Stop()
EndFunc

; Vrai tant qu'un ecran masque la zone de jeu : le voile et le travelling
; d'arrivee (CameraScroll_Update) l'attendent.
Func SceneArrivalFade_IsSceneHidden()
    Return (Game_IsMusicBlocked() Or Celebration_IsActive() Or ScreenNav_GetCurrent() <> $SCREEN_NAV_GAME)
EndFunc

; Sous le HUD, par-dessus la scene et ses bulles.
Func SceneArrivalFade_Draw($hGraphics)
    If Not $g_bSceneArrivalFade Or $hGraphics = 0 Then Return
    TeacherCutscene_FillLogicalOverlay($hGraphics, SceneFadeRules_ArrivalAlpha($g_fSceneArrivalFadeMs), $SCS_SHADOW_RGB)
EndFunc

#include-once
#include <GDIPlus.au3>

; ============================================================================
; Sprite "bonjour" a l'arrivee en classe (issue #652)
; ----------------------------------------------------------------------------
; Quand James dit T_GoodMorning (School_BuildArrivalCutscene), affiche le
; sprite localise "bonjour-<LANG>.png" (ASSET_GOOD_MORNING, choisi selon la
; langue active a main.au3) centre a l'ecran : maintien 1 s puis fondu 500 ms.
; Meme patron que CourseArrivalBanner.au3 (timer seul, calcul au Draw).
; ============================================================================

Global Const $GOOD_MORNING_SPLASH_HOLD_MS = 1000
Global Const $GOOD_MORNING_SPLASH_FADE_MS = 500

Global $g_hGoodMorningSplashTimer = 0 ; TimerInit() de l'anim, 0 = inactif

Func GoodMorningSplash_Trigger($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Animations coupees (US #1075) : pas de sprite « bonjour ».
    If Anim_IsDisabled() Then Return
    $g_hGoodMorningSplashTimer = TimerInit()
EndFunc

Func GoodMorningSplash_Draw($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_hGoodMorningSplashTimer = 0 Then Return
    If $g_aAssets[$ASSET_GOOD_MORNING] = 0 Then Return

    Local $iElapsed = TimerDiff($g_hGoodMorningSplashTimer)
    Local $iTotalMs = $GOOD_MORNING_SPLASH_HOLD_MS + $GOOD_MORNING_SPLASH_FADE_MS
    If $iElapsed >= $iTotalMs Then
        $g_hGoodMorningSplashTimer = 0
        Return
    EndIf

    Local $fAlpha = 1.0
    If $iElapsed >= $GOOD_MORNING_SPLASH_HOLD_MS Then
        $fAlpha = 1.0 - (($iElapsed - $GOOD_MORNING_SPLASH_HOLD_MS) / $GOOD_MORNING_SPLASH_FADE_MS)
    EndIf

    ; Sprite en resolution native : rendu a l'echelle du monde ($WORLD_RENDER_SCALE),
    ; comme tous les autres assets (cf. Render_DrawAssetScreenToGraphics).
    Local $iWidth = Render_GetAssetWidth($ASSET_GOOD_MORNING) * $WORLD_RENDER_SCALE
    Local $iHeight = Render_GetAssetHeight($ASSET_GOOD_MORNING) * $WORLD_RENDER_SCALE
    ; Centre horizontalement, mais verticalement dans le 1er quart d'ecran
    ; (partie haute) plutot que sur toute la hauteur.
    Local $iQuarterHeight = Int($GAME_VIEW_HEIGHT / 2)
    Local $iX = Int(($GAME_VIEW_WIDTH - $iWidth) / 2)
    Local $iY = Int(($iQuarterHeight - $iHeight) / 2)
    Render_DrawImageWithAlphaToGraphics($hGraphics, $g_aAssets[$ASSET_GOOD_MORNING], $iX, $iY, $iWidth, $iHeight, $fAlpha)
EndFunc

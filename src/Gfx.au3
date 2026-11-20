#include-once
#include "gfx/ParticleEngine.au3"
#include "GfxCompositeRules.au3"

; =============================================================================
;  Gfx.au3 (US #787)
;  Façade de jeu du moteur de particules `src/gfx/` (portage AutoIt/GDI+ des
;  effets du SWF d'origine, 86 émetteurs `Fx_*`).
;
;  Le moteur n'a pas de fenêtre à lui : il s'arrête à son backbuffer, une couche
;  aux dimensions EXACTES de la game view. C'est ce module qui l'anime et qui
;  compose cette couche dans la zone de jeu.
;
;  CYCLE PAR FRAME
;      Gfx_Frame()      avance la simulation (au repos : ne fait rien du tout)
;      Gfx_Composite()  compose la couche dans le buffer logique
;
;  Le moteur simule à $CFG_SIM_RATE (30 Hz, la cadence du SWF) alors que le jeu
;  tourne à $GAME_TARGET_FPS : hors pas de simulation `Engine_Frame` ne
;  reconstruit rien et la couche déjà calculée est recomposée telle quelle. La
;  chaîne de flou ne tourne donc jamais plus de 30 fois par seconde.
;
;  ESPACE DE COORDONNÉES
;  La couche est à la résolution du MONDE (game view / $WORLD_RENDER_SCALE) et
;  n'est agrandie qu'à la composition : un effet est donc du pixel art au même
;  pas que le décor. Les coordonnées passées aux `Gfx_Play*` sont en UNITÉS
;  MONDE relatives à la caméra, pas en pixels écran — `Gfx_WorldToLayerX/Y` fait
;  la conversion depuis une position monde, et c'est la forme à préférer.
;
;  Z-ORDER
;  La composition a lieu APRÈS le blit de la game view, dans le buffer logique :
;  les effets passent par-dessus la scène ET le HUD. C'est le plan DP_INTERF du
;  SWF, celui de la majorité de ses effets. Un effet qui devrait passer SOUS le
;  HUD demanderait de composer dans la game view elle-même, qui est un bitmap
;  GDI+ sans HDC — ce n'est pas ce que fait ce module.
; =============================================================================

; --- Noms des effets ---------------------------------------------------------
; Le nom est la clé publique du moteur : `Gfx_Play($TCS_GFX_EXPLOSION, x, y)`.
; Il vaut la chaîne elle-même et non un entier, pour qu'un appel reste lisible
; dans une trace et qu'un effet inconnu échoue franchement (cf. Gfx_Dispatch).
;
; Trois familles, qui n'ont pas la même signature d'appel :
;   - la grande majorité : un point, via Gfx_Play / Gfx_PlayAtWorld ;
;   - les effets à DEUX points (éclair, projectiles) : Gfx_PlayFromTo ;
;   - les effets ancrés sur l'ÉCRAN (voiles, bannière, ambiance) : Gfx_PlayScreen.
Global Const $TCS_GFX_EXPLOSION      = "explosion"
Global Const $TCS_GFX_AIRWAVE        = "airWave"
Global Const $TCS_GFX_EARTHWAVE      = "earthAirWave"
Global Const $TCS_GFX_CRY            = "cry"
Global Const $TCS_GFX_SPARKS         = "sparks"
Global Const $TCS_GFX_GODLIGHT       = "godLight"
Global Const $TCS_GFX_ILLUMINATE     = "illuminate"
Global Const $TCS_GFX_OBJECT_SHINE   = "objectShine"
Global Const $TCS_GFX_SHINE          = "shine"
Global Const $TCS_GFX_SHINE_MC       = "shineMC"
Global Const $TCS_GFX_COLUMN         = "column"
Global Const $TCS_GFX_BUFF           = "buff"
Global Const $TCS_GFX_SURPRISE       = "surprise"
Global Const $TCS_GFX_RISING_DOTS    = "risingDots"
Global Const $TCS_GFX_RAIN_LINES     = "rainLines"
Global Const $TCS_GFX_SCOOTER_SMOKE  = "scooterSmoke"
Global Const $TCS_GFX_DUST_GROUND    = "dustGround"
Global Const $TCS_GFX_CHARGE         = "charge"
Global Const $TCS_GFX_CHARGE_GROUND  = "chargeGround"
Global Const $TCS_GFX_CLOUD          = "cloud"
Global Const $TCS_GFX_BOMB_PARTS     = "bombParts"
Global Const $TCS_GFX_FURN_COLOR     = "changeFurnColor"
Global Const $TCS_GFX_HIGHLIGHT_SEAT = "highlightSeat"
Global Const $TCS_GFX_STREET_SNOW    = "streetSnow"
Global Const $TCS_GFX_GRADE          = "grade"
Global Const $TCS_GFX_XP             = "xp"
Global Const $TCS_GFX_WORD_EVENT     = "wordEvent"
Global Const $TCS_GFX_WORD           = "word"
Global Const $TCS_GFX_SYMBOLS        = "symbols"
Global Const $TCS_GFX_WORDS          = "words"
Global Const $TCS_GFX_ATTENTION      = "attention"
Global Const $TCS_GFX_WATER_SHINE    = "waterShine"
Global Const $TCS_GFX_DIVINE_DOOR    = "divineDoor"
Global Const $TCS_GFX_SACRED_HALO    = "sacredHalo"
Global Const $TCS_GFX_NOTES          = "notes"
Global Const $TCS_GFX_DONE           = "done"
Global Const $TCS_GFX_ORB            = "orb"
Global Const $TCS_GFX_SAND           = "sand"
Global Const $TCS_GFX_BUBBLES        = "bubbles"
Global Const $TCS_GFX_ROW            = "row"
Global Const $TCS_GFX_MULTI_HITS     = "multiHits"
Global Const $TCS_GFX_BLINK_MC       = "blinkMC"
Global Const $TCS_GFX_TEINT          = "teint"
Global Const $TCS_GFX_BLINK          = "blink"
Global Const $TCS_GFX_RAIN_DOTS      = "rainDots"
Global Const $TCS_GFX_MOVE_FEEDBACK  = "moveFeedBack"
Global Const $TCS_GFX_SMOKE_NOVA     = "smokeNova"
Global Const $TCS_GFX_DOTS_EXPLOSION = "dotsExplosion"
Global Const $TCS_GFX_SMALL_EXPLOSION = "smallExplosion"
Global Const $TCS_GFX_PSY_ATTACK     = "psyAttack"
Global Const $TCS_GFX_PSY_TEACHER    = "psyAttackTeacher"
Global Const $TCS_GFX_PAPERS         = "papers"
Global Const $TCS_GFX_ITEM_RAIN      = "itemRain"
Global Const $TCS_GFX_PALM_LIGHT     = "palmLight"
Global Const $TCS_GFX_CHARGE_BALL    = "chargeBall"
Global Const $TCS_GFX_SLICES         = "slices"
Global Const $TCS_GFX_BOMB           = "bomb"
Global Const $TCS_GFX_AIRWAVE_VERT   = "airWaveVertical"
Global Const $TCS_GFX_SMOKE_BOMB     = "smokeBomb"
Global Const $TCS_GFX_SMOKE          = "smoke"
Global Const $TCS_GFX_GROUND_SMOKE   = "groundSmoke"
Global Const $TCS_GFX_NOVA           = "nova"
Global Const $TCS_GFX_HIT            = "hit"
Global Const $TCS_GFX_DUST_CEIL      = "dustCeil"
Global Const $TCS_GFX_HELLO          = "hello"
Global Const $TCS_GFX_PLASMA         = "plasmaLightning"

; Effets à DEUX points : lanceur -> cible (Gfx_PlayFromTo).
Global Const $TCS_GFX_LIGHTNING      = "lightning"
Global Const $TCS_GFX_PAPER          = "paper"
Global Const $TCS_GFX_PROJ_HOMING    = "projHoming"
Global Const $TCS_GFX_PROJ_LINES     = "projLines"
Global Const $TCS_GFX_PROJ_DOTS      = "projDots"
Global Const $TCS_GFX_PROJ_LAUNCH    = "projLaunch"
Global Const $TCS_GFX_PROJ_OBJECT    = "projObject"

; Effets ancrés sur l'ÉCRAN, sans position (Gfx_PlayScreen).
Global Const $TCS_GFX_LEAVES         = "leaves"
Global Const $TCS_GFX_BACK_SNOW      = "backSnow"
Global Const $TCS_GFX_BIG_TEXT       = "bigText"
Global Const $TCS_GFX_FLASH_BANG     = "flashBang"
Global Const $TCS_GFX_FADE_IN        = "fadeIn"
Global Const $TCS_GFX_FADE_OUT       = "fadeOut"
Global Const $TCS_GFX_CROSS_FADE     = "crossFade"
Global Const $TCS_GFX_FLOATING_OBJ   = "floatingObject"

; --- État --------------------------------------------------------------------
Global $g_bGfxReady = False
; Horloge propre au module : le moteur veut un delta en millisecondes, et
; $ENGINE_DELTA_MS est celui de la boucle de jeu, pas celui de deux appels
; consécutifs à Gfx_Frame (les écrans plein écran sortent tôt de Render_Frame).
Global $g_hGfxFrameTimer = 0
; Proc machine d'addition saturante (cf. Gfx_Composite / Gfx_EnsureAddProc).
Global $g_pGfxAddProc = 0
; Proc machine de SOUSTRACTION saturante de la couche sombre (cf. Gfx_EnsureSubProc).
Global $g_pGfxSubProc = 0
; Bits de la DIB du jeu, lus une fois : Render_CreateTargets ne la recrée pas.
Global $g_pGfxTargetBits = 0
Global $g_iGfxTargetStride = 0
Global $g_iGfxTargetWidth = 0
Global $g_iGfxTargetHeight = 0
Global $g_bGfxTargetTopDown = False
; Camera suivie (issue #1179) : les coordonnees de couche sont relatives a la
; camera. $g_iGfxPartCam* = camera dans le repere de laquelle sont les effets
; vivants ; $g_iGfxLayerCam* = celle de la derniere image de la couche.
Global $g_bGfxCamKnown = False
Global $g_iGfxPartCamX = 0
Global $g_iGfxPartCamY = 0
Global $g_iGfxLayerCamX = 0
Global $g_iGfxLayerCamY = 0

; =============================================================================
;  CYCLE DE VIE
; =============================================================================

; À appeler une fois, après _GDIPlus_Startup et la création des cibles de rendu.
; Charge la planche de sprites et les polices privées du SWF : c'est la partie
; coûteuse, elle est donc faite pendant l'écran de chargement et non à la volée
; sur le premier effet (un hoquet en plein cours serait pire qu'un boot long).
Func Gfx_Startup()
    If $g_bGfxReady Then
        Return
    EndIf

    Utils_Startup()
    Engine_Startup()
    $g_hGfxFrameTimer = TimerInit()
    $g_bGfxReady = True

    ; Registre de disposers du jeu (issue #489) : aucune ligne à ajouter dans
    ; Game_Shutdown. Gfx_Shutdown est idempotent, comme tous les disposers.
    Render_RegisterDisposer("Gfx_Shutdown")
EndFunc

Func Gfx_Shutdown()
    If Not $g_bGfxReady Then
        Return
    EndIf

    $g_bGfxReady = False
    If $g_pGfxAddProc <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_pGfxAddProc, "ulong_ptr", 0, "dword", 0x4000)
        $g_pGfxAddProc = 0
    EndIf
    If $g_pGfxSubProc <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_pGfxSubProc, "ulong_ptr", 0, "dword", 0x4000)
        $g_pGfxSubProc = 0
    EndIf
    $g_pGfxTargetBits = 0
    Engine_Shutdown()      ; déroule le registre de disposers PROPRE au moteur
    Utils_Shutdown()
EndFunc

; Vide les trois pools. À appeler sur tout changement de scène : un effet en vol
; ne doit pas réapparaître par-dessus la scène suivante.
Func Gfx_Clear()
    If Not $g_bGfxReady Then
        Return
    EndIf

    Engine_Reset()
EndFunc

; True quand plus rien ne vit : ni particule, ni projectile, ni voile.
Func Gfx_IsIdle()
    Return (Not $g_bGfxReady) Or Engine_IsIdle()
EndFunc

; =============================================================================
;  FRAME
; =============================================================================

; Avance la simulation. Au repos elle ne coûte qu'un test de compteur : ni
; effacement, ni chaîne de flou, ni batch. À appeler à chaque frame de jeu, y
; compris derrière un écran plein écran — sinon les effets en vol se figeraient
; au lieu de finir leur vie pendant que le joueur est ailleurs.
Func Gfx_Frame()
    If Not $g_bGfxReady Then
        Return
    EndIf

    Local $fDeltaMs = TimerDiff($g_hGfxFrameTimer)
    $g_hGfxFrameTimer = TimerInit()

    Gfx_FollowCamera()
    If Engine_IsIdle() Then
        Return
    EndIf

    ; True = la couche vient d'être reconstruite. Il faut alors vider la file
    ; GDI+ avant de la relire en GDI pur, puis l'agrandir dans le calque de
    ; sortie. Hors pas de simulation la couche n'a pas bougé : le calque porte
    ; encore son image, ni l'un ni l'autre n'a lieu d'être refait.
    Local $bRebuilt = Engine_Frame($fDeltaMs)
    If $bRebuilt Then
        $g_iGfxLayerCamX = $g_iGfxPartCamX
        $g_iGfxLayerCamY = $g_iGfxPartCamY
        Renderer_FlushBack()
        Renderer_ScaleBackToView()
        Layer_FlushGraphicsGdi()
    EndIf
EndFunc

; Les effets sont FIXES DANS LE MONDE (issue #1179) : quand la camera bouge,
; particules et projectiles vivants sont decales d'autant dans la couche, a
; chaque image (les effets semes ensuite le sont dans le repere de la camera
; courante, cf. Gfx_WorldToLayerX). Les voiles et textes de la brique tween
; restent ancres a l'ecran, comme les particules emises pour le HUD entre
; Engine_BeginScreenAnchored et Engine_EndScreenAnchored (issue #1303) :
; Particle_ShiftAll les saute, et Gfx_Composite pose leur zone sans decalage.
Func Gfx_FollowCamera()
    Local $iCamX = Render_GetSnappedCameraX()
    Local $iCamY = Render_GetSnappedCameraY()
    If $g_bGfxCamKnown And ($iCamX <> $g_iGfxPartCamX Or $iCamY <> $g_iGfxPartCamY) Then
        Local $iDx = $g_iGfxPartCamX - $iCamX
        Local $iDy = $g_iGfxPartCamY - $iCamY
        Particle_ShiftAll($iDx, $iDy)
        Projectile_ShiftAll($iDx, $iDy)
    EndIf
    $g_iGfxPartCamX = $iCamX
    $g_iGfxPartCamY = $iCamY
    If Not $g_bGfxCamKnown Or Engine_IsIdle() Then
        ; Couche vide : rien a rattraper a la composition.
        $g_iGfxLayerCamX = $iCamX
        $g_iGfxLayerCamY = $iCamY
    EndIf
    $g_bGfxCamKnown = True
EndFunc

; Compose la couche d'effets dans le buffer logique, à la position de la game
; view. À appeler après RenderOutGameUi_DrawGameView().
;
; OPÉRATEUR DE COMPOSITION : addition saturante, sans code machine
; L'effet doit s'AJOUTER au décor (le BlendMode.ADD du SWF) — un effet ne peut
; qu'éclaircir ce qu'il recouvre. Deux essais ont échoué avant celui-ci :
;
;   - `BitBlt SRCPAINT` est un OU BIT À BIT, pas une addition : dès que le décor
;     et l'effet portent un bit en commun la somme est perdue (0x3F OU 0x3F =
;     0x3F là où l'addition donne 0x7E), et le résultat dérive en teinte.
;   - un SourceOver avec `alpha = luminance` est une INTERPOLATION vers la source :
;     là où le halo est plus sombre que le décor, il l'assombrit. D'où l'ombre
;     visible autour des particules sur un fond clair.
;
;   - un SourceOver PRÉMULTIPLIÉ d'alpha nul vaut `dst = src + dst`, l'addition
;     recherchée — mais le rastériseur de GDI+ court-circuite les pixels d'alpha
;     nul : plus rien ne s'affichait.
;
; GDI n'a pas d'addition saturante et son AlphaBlend ne fait que du SourceOver :
; l'opération n'existe dans aucune des deux API. Elle est donc faite à la main,
; par un petit proc machine qui parcourt les deux DIB et applique `PADDUSB`
; (addition non signée saturante, octet par octet, 16 octets par tour de boucle).
; C'est exactement `min(255, dst + src)` sur chaque composante, donc le
; BlendMode.ADD du SWF, et un effet ne peut plus qu'éclaircir.
;
; SEULE EXCEPTION, LE NOIR (US #1051) : les particules de $FX_COL_ATTACK_BLACK
; sont tracées dans la couche SOMBRE du moteur, soustraite juste après par le
; proc jumeau `PSUBUSB` (cf. Gfx_EnsureSubProc).
;
; Le proc travaille en 1:1 : l'agrandissement de $WORLD_RENDER_SCALE est fait
; avant lui, une fois par pas de simulation, par Renderer_ScaleBackToView.
Func Gfx_Composite()
    If Not $g_bGfxReady Or Engine_IsIdle() Then
        Return
    EndIf
    If Not Gfx_EnsureAddProc() Or Not Gfx_EnsureTargetBits() Then
        Return
    EndIf

    Local $pSrc = Renderer_GetScaledBits()
    If $pSrc = 0 Then
        Return
    EndIf

    ; La cible vient d'être peinte en GDI+ : sa file doit partir avant qu'on ne
    ; touche ses bits à la main.
    If $g_tEngine[$ENGINE_LOGICAL_GFX] <> 0 Then
        Layer_FlushGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    EndIf

    Local $iSrcW = Renderer_GetScaledWidth()
    Local $iSrcH = Renderer_GetScaledHeight()
    ; La couche n'est redessinee qu'a chaque pas de simulation (30 Hz) : entre deux
    ; pas, la camera a pu bouger. La couche est alors posee decalee d'autant, pour
    ; que les effets restent fixes dans le monde (issue #1179). Pas pendant un
    ; voile tween, ancre a l'ecran : il laisserait une bande a nu.
    Local $iOffX = 0, $iOffY = 0
    If Tween_GetCount() = 0 Then
        $iOffX = Int(($g_iGfxLayerCamX - Render_GetSnappedCameraX()) * $WORLD_RENDER_SCALE)
        $iOffY = Int(($g_iGfxLayerCamY - Render_GetSnappedCameraY()) * $WORLD_RENDER_SCALE)
    EndIf
    ; Les particules du HUD sont ancrees a l'ecran (issue #1303) mais cuites dans la
    ; meme couche : quand elle est decalee, leur zone est composee a part, sans
    ; decalage (decoupage dans GfxCompositeRules.au3). Le proc avance de 16 octets
    ; par tour : toute largeur est un multiple de 4 pixels, sans quoi une ligne
    ; deborderait sur la suivante.
    Local $bAnchored = False
    Local $fAncLeft = 0, $fAncTop = 0, $fAncRight = 0, $fAncBottom = 0
    If $iOffX <> 0 Or $iOffY <> 0 Then
        $bAnchored = Engine_GetScreenAnchoredBounds($fAncLeft, $fAncTop, $fAncRight, $fAncBottom)
    EndIf
    ; Un rectangle a composer : coin dans la couche, taille, coin dans le buffer.
    Local $iSrcX = 0, $iSrcY = 0, $iW = $iSrcW, $iH = $iSrcH
    Local $iX = $g_tEngine[$ENGINE_GAME_VIEW_X] + $iOffX
    Local $iY = $g_tEngine[$ENGINE_GAME_VIEW_Y] + $iOffY
    Local $iRects = 1
    If $bAnchored Then
        Local $aRects[$GCR_MAX_RECTS][$GCR_FIELDS]
        $iRects = GfxCompositeRules_Split($aRects, $iSrcW, $iSrcH, _
                $g_tEngine[$ENGINE_GAME_VIEW_X], $g_tEngine[$ENGINE_GAME_VIEW_Y], $iOffX, $iOffY, _
                $g_iGfxTargetWidth, $g_iGfxTargetHeight, True, _
                Floor($fAncLeft * $WORLD_RENDER_SCALE), Floor($fAncTop * $WORLD_RENDER_SCALE), _
                Ceiling($fAncRight * $WORLD_RENDER_SCALE), Ceiling($fAncBottom * $WORLD_RENDER_SCALE))
    Else
        ; LE CHEMIN DE CHAQUE IMAGE : la couche entiere, d'un seul tenant. Son
        ; rognage est ecrit ici plutot que demande au module -- un appel et un
        ; tableau de plus se payaient a chaque image (0,03 ms mesure), pour un
        ; rectangle. C'est le calcul de GfxCompositeRules_Split sans ancrage.
        If $iX < 0 Then
            $iSrcX = -$iX
            $iW += $iX
            $iX = 0
        EndIf
        If $iY < 0 Then
            $iSrcY = -$iY
            $iH += $iY
            $iY = 0
        EndIf
        If ($iX + $iW) > $g_iGfxTargetWidth Then $iW = $g_iGfxTargetWidth - $iX
        If ($iY + $iH) > $g_iGfxTargetHeight Then $iH = $g_iGfxTargetHeight - $iY
        $iW -= Mod($iW, $GCR_WIDTH_STEP)
        If $iW <= 0 Or $iH <= 0 Then
            Return
        EndIf
    EndIf

    ; La couche SOMBRE (US #1051), soustraite APRES l'addition : l'ombre recouvre la
    ; scene ET les effets clairs qui passent dessous. Memes rectangles, memes pas, meme
    ; destination - seule l'operation change. 0 quand aucun cercle sombre n'est trace.
    Local $pDark = Renderer_GetDarkScaledBits()
    If $pDark <> 0 And Not Gfx_EnsureSubProc() Then $pDark = 0

    ; La DIB du jeu est BOTTOM-UP (_WinAPI_CreateDIB pose un biHeight positif) :
    ; sa première ligne d'image est la dernière en mémoire, et on la descend avec
    ; un pas NÉGATIF. Le calque du moteur, lui, est top-down.
    Local $iDstStride = $g_iGfxTargetStride
    If Not $g_bGfxTargetTopDown Then $iDstStride = -$iDstStride

    Local $iSrcOffset, $pDst
    For $i = 0 To $iRects - 1
        If $bAnchored Then
            $iSrcX = $aRects[$i][$GCR_SRC_X]
            $iSrcY = $aRects[$i][$GCR_SRC_Y]
            $iW = $aRects[$i][$GCR_W]
            $iH = $aRects[$i][$GCR_H]
            $iX = $aRects[$i][$GCR_DST_X]
            $iY = $aRects[$i][$GCR_DST_Y]
        EndIf
        $iSrcOffset = ($iSrcY * $iSrcW + $iSrcX) * 4
        If $g_bGfxTargetTopDown Then
            $pDst = $g_pGfxTargetBits + $iY * $g_iGfxTargetStride + $iX * 4
        Else
            $pDst = $g_pGfxTargetBits + ($g_iGfxTargetHeight - 1 - $iY) * $g_iGfxTargetStride + $iX * 4
        EndIf

        DllCallAddress("none", $g_pGfxAddProc, _
                "ptr", $pDst, "ptr", $pSrc + $iSrcOffset, _
                "int", $iH, "int", $iW * 4, _
                "int", $iDstStride, "int", $iSrcW * 4)

        If $pDark <> 0 Then
            DllCallAddress("none", $g_pGfxSubProc, _
                    "ptr", $pDst, "ptr", $pDark + $iSrcOffset, _
                    "int", $iH, "int", $iW * 4, _
                    "int", $iDstStride, "int", $iSrcW * 4)
        EndIf
    Next
EndFunc

; Proc machine d'addition saturante, monté une fois (patron VirtualAlloc +
; DllCallAddress de Render_GetGlowApplyProc).
;
;   GfxAdd(ptr pDst, ptr pSrc, int rows, int rowBytes, int dstStride, int srcStride)
;
; Une boucle de lignes ; dans chaque ligne, `PADDUSB` traite 16 octets par tour.
; Les deux pas sont SIGNÉS : un pas négatif descend une DIB bottom-up. $rowBytes
; doit être un multiple de 16 — c'est le cas ($GAME_VIEW_WIDTH * 4 = 2720).
;
; Le code est vérifié hors du jeu (deux tailles de mot, pas positif et négatif,
; saturation 200+100 = 255) avant d'être branché : une erreur d'encodage ici ne
; se manifesterait pas par un pixel faux mais par un plantage.
Func Gfx_EnsureAddProc()
    If $g_pGfxAddProc <> 0 Then
        Return True
    EndIf

    Local $bProc
    If @AutoItX64 Then
        $bProc = Binary("0x554889e556574889cf4889d64c6355304c635d384585c0742a31c04439c87318f30f6f0406f30f6f0c07660fdcc1f30f7f040783c010ebe34c01d74c01de41ffc8ebd15f5e5dc3")
    Else
        $bProc = Binary("0x5589e55356578b7d088b750c8b5d108b4d1485db742731c039c87318f30f6f0406f30f6f0c07660fdcc1f30f7f040783c010ebe4037d1803751c4bebd55f5e5b5dc21800")
    EndIf

    Local $iLength = BinaryLen($bProc)
    Local $aProc = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLength, _
            "dword", 0x1000, "dword", 0x0040)
    If @error Or Not IsArray($aProc) Or $aProc[0] = 0 Then
        Return False
    EndIf

    Local $tProc = DllStructCreate("byte[" & $iLength & "]", $aProc[0])
    DllStructSetData($tProc, 1, $bProc)
    $g_pGfxAddProc = $aProc[0]
    Return True
EndFunc

; Proc machine de SOUSTRACTION saturante, pour la couche sombre (US #1051). Même
; signature et même boucle que GfxAdd ci-dessus :
;
;   GfxSub(ptr pDst, ptr pSrc, int rows, int rowBytes, int dstStride, int srcStride)
;
; Deux différences, et seulement deux :
;   - `PSUBUSB` à la place de `PADDUSB` : dst = max(0, dst - src) sur chaque
;     composante, l'ombre ne peut qu'assombrir ;
;   - l'octet ALPHA de la source est masqué avant (`PAND` avec 0x00FFFFFF, construit
;     une fois par `PCMPEQD` + `PSRLD 8`). L'addition ne pouvait que saturer l'alpha
;     du buffer à 255, la soustraction le viderait : on ne touche qu'aux couleurs.
;
; Vérifié hors du jeu comme GfxAdd, en 32 et en 64 bits : valeurs choisies à la
; main (saturation à 0, alpha conservé), trois grilles à pas positif et négatif,
; zéro ligne. Le même test passé avec `PADDUSB` échoue, il discrimine donc bien.
Func Gfx_EnsureSubProc()
    If $g_pGfxSubProc <> 0 Then
        Return True
    EndIf

    Local $bProc
    If @AutoItX64 Then
        $bProc = Binary("0x554889e556574889cf4889d64c6355304c635d38660f76d2660f72d2084585c0742e31c04439c8731cf30f6f0406f30f6f0c07660fdbc2660fd8c8f30f7f0c0783c010ebdf4c01d74c01de41ffc8ebcd5f5e5dc3")
    Else
        $bProc = Binary("0x5589e55356578b7d088b750c8b5d108b4d14660f76d2660f72d20885db742b31c039c8731cf30f6f0406f30f6f0c07660fdbc2660fd8c8f30f7f0c0783c010ebe0037d1803751c4bebd15f5e5b5dc21800")
    EndIf

    Local $iLength = BinaryLen($bProc)
    Local $aProc = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLength, _
            "dword", 0x1000, "dword", 0x0040)
    If @error Or Not IsArray($aProc) Or $aProc[0] = 0 Then
        Return False
    EndIf

    Local $tProc = DllStructCreate("byte[" & $iLength & "]", $aProc[0])
    DllStructSetData($tProc, 1, $bProc)
    $g_pGfxSubProc = $aProc[0]
    Return True
EndFunc

; Adresse, pas de ligne et orientation de la DIB du buffer logique. GetObject sur
; une section DIB renseigne bmBits (l'adresse des pixels) et bmWidthBytes (le pas),
; et le biHeight de son en-tête donne l'orientation : négatif = top-down.
; Buffer logique refait (fenetre redimensionnee, issue #1338) : l'adresse et les
; dimensions retenues sont relues au prochain composite.
Func Gfx_InvalidateTargetBits()
    $g_pGfxTargetBits = 0
EndFunc

Func Gfx_EnsureTargetBits()
    If $g_pGfxTargetBits <> 0 Then
        Return True
    EndIf

    Local $hBitmap = $g_tEngine[$ENGINE_LOGICAL_BITMAP]
    If $hBitmap = 0 Then
        Return False
    EndIf

    Local $tDib = DllStructCreate( _
            "long bmType;long bmWidth;long bmHeight;long bmWidthBytes;ushort bmPlanes;ushort bmBitsPixel;ptr bmBits;" & _
            "dword biSize;long biWidth;long biHeight;ushort biPlanes;ushort biBitCount;dword biCompression;" & _
            "dword biSizeImage;long biXPelsPerMeter;long biYPelsPerMeter;dword biClrUsed;dword biClrImportant;" & _
            "dword dsBitfields[3];ptr dshSection;dword dsOffset")
    Local $aRet = DllCall("gdi32.dll", "int", "GetObjectW", "handle", $hBitmap, _
            "int", DllStructGetSize($tDib), "struct*", $tDib)
    If @error Or Not IsArray($aRet) Or $aRet[0] = 0 Then
        Return False
    EndIf
    If DllStructGetData($tDib, "bmBitsPixel") <> 32 Or DllStructGetData($tDib, "bmBits") = 0 Then
        Return False
    EndIf

    $g_pGfxTargetBits = DllStructGetData($tDib, "bmBits")
    $g_iGfxTargetStride = DllStructGetData($tDib, "bmWidthBytes")
    $g_iGfxTargetWidth = DllStructGetData($tDib, "bmWidth")
    $g_iGfxTargetHeight = DllStructGetData($tDib, "bmHeight")
    $g_bGfxTargetTopDown = (DllStructGetData($tDib, "biHeight") < 0)
    Return True
EndFunc

; =============================================================================
;  DÉCLENCHEMENT
; =============================================================================

; Position monde -> coordonnées de couche : la couche est à la résolution du
; monde, il n'y a donc que la caméra à retirer. Même arrondi signé que
; `Render_WorldToScreenX/Y`, dont ces deux fonctions sont exactement le résultat
; divisé par $WORLD_RENDER_SCALE.
Func Gfx_WorldToLayerX($iWorldX)
    Return $iWorldX - Render_GetSnappedCameraX()
EndFunc

Func Gfx_WorldToLayerY($iWorldY)
    Return $iWorldY - Render_GetSnappedCameraY()
EndFunc

; Un effet à UN point, en coordonnées de COUCHE (unités monde relatives à la
; caméra, cf. Gfx_WorldToLayerX/Y — et non en pixels écran).
; $iParam ne sert qu'aux deux émetteurs qui en prennent un : la diagonale
; isométrique de `airWave` ($FX_DIR_*) et le sens de la flèche d'`attention`
; (1 = montante). $iColor = -1 laisse l'effet jouer SA couleur source, la seule
; fidèle au SWF ; un index de palette explicite la force.
Func Gfx_Play($sName, $iX, $iY, $iParam = 0, $iColor = -1)
    If Not $g_bGfxReady Then
        Return False
    EndIf
    ; Mise en scene avancee en accelere, animations coupees (US #1075).
    If Anim_IsMuted() Then
        Return False
    EndIf

    Return Gfx_Dispatch($sName, $iX, $iY, $iParam, $iColor)
EndFunc

; Le même, en coordonnées MONDE : c'est la forme à préférer pour tout ce qui est
; ancré à la scène, elle suit la caméra.
Func Gfx_PlayAtWorld($sName, $iWorldX, $iWorldY, $iParam = 0, $iColor = -1)
    Return Gfx_Play($sName, Gfx_WorldToLayerX($iWorldX), Gfx_WorldToLayerY($iWorldY), _
            $iParam, $iColor)
EndFunc

; Correction de hauteur commune à TOUS les effets posés sur un élève (US #796).
; Le composite d'un élève du jeu est plus haut que l'iso du SWF d'origine : le
; haut du composite tombe donc au-dessus de la tête, et un émetteur qui parle de
; « tête » éclate un peu trop haut. L'écart avait été absorbé une première fois
; DANS l'émetteur slices (+5 sur $CFG_SLICES_OFFSET_Y, US #785), au prix d'un
; écart au source ; il vit désormais ici, une fois pour toutes les cibles élève —
; les émetteurs restent des transcriptions littérales, et un nouvel effet posé
; sur un élève est bien calé sans rien avoir à régler.
Global Const $GFX_STUDENT_ANCHOR_OFFSET_X = -2
Global Const $GFX_STUDENT_ANCHOR_OFFSET_Y = 8

; Point où atterrit un effet posé sur cet élève, en coordonnées MONDE : l'ancre
; horizontalement centrée sur son composite, à hauteur de tête une fois la
; correction ci-dessus appliquée. False quand l'index ne désigne aucun élève.
;
; C'est la forme à prendre pour tout ce qui doit SURVIVRE À LA FRAME : un sprite
; en vol garde son départ et son arrivée plusieurs centaines de ms (US #1009), et
; un point de couche se périme au premier mouvement de caméra.
Func Gfx_GetStudentAnchorWorldPoint($iStudent, ByRef $iWorldX, ByRef $iWorldY)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    $iWorldX = $g_aStudents[$iStudent][$STUDENT_WORLD_X] _
            + $STUDENT_COMPOSITE_LEFT + $GFX_STUDENT_ANCHOR_OFFSET_X + Int($STUDENT_COMPOSITE_WIDTH / 2)
    $iWorldY = $g_aStudents[$iStudent][$STUDENT_WORLD_Y] _
            + $STUDENT_COMPOSITE_TOP + $GFX_STUDENT_ANCHOR_OFFSET_Y
    Return True
EndFunc

; Le même en coordonnées de COUCHE, la forme qu'attendent les émetteurs. Exposé
; pour les appelants qui ont besoin du point lui-même (câbler l'arrivée d'un
; projectile, mesurer une distance) plutôt que d'y jouer un effet.
Func Gfx_GetStudentAnchorPoint($iStudent, ByRef $iLayerX, ByRef $iLayerY)
    Local $iWorldX = 0
    Local $iWorldY = 0
    If Not Gfx_GetStudentAnchorWorldPoint($iStudent, $iWorldX, $iWorldY) Then
        Return False
    EndIf

    $iLayerX = Gfx_WorldToLayerX($iWorldX)
    $iLayerY = Gfx_WorldToLayerY($iWorldY)
    Return True
EndFunc

; Un effet posé sur un élève. L'ancre est celle de Gfx_GetStudentAnchorPoint :
; sa TÊTE, horizontalement centrée — c'est celle des bulles et des popups de
; scène, et celle qu'attendent les émetteurs qui en parlent (cry, sparks, notes,
; multiHits, rainLines...). Attention aux deux espaces de coordonnées de la
; classe : les PIEDS d'un acteur sont ~33 unités plus bas. Les offsets sont eux
; aussi en unités monde, et s'ajoutent à la correction par défaut.
Func Gfx_PlayAtStudent($sName, $iStudent, $iOffsetX = 0, $iOffsetY = 0, $iParam = 0, $iColor = -1)
    Local $iAnchorX = 0
    Local $iAnchorY = 0
    If Not Gfx_GetStudentAnchorPoint($iStudent, $iAnchorX, $iAnchorY) Then
        Return False
    EndIf

    Return Gfx_Play($sName, $iAnchorX + $iOffsetX, $iAnchorY + $iOffsetY, $iParam, $iColor)
EndFunc

; « fx.sparks » (Fx.hx:338) sur un élève : la gerbe d'étincelles de sa copie
; (Student.hx l. 957, fx.sparks(this, -3, 11, n, 0xE9E7DC), issue #1284). Le
; décalage et la couleur sont les défauts de l'émetteur ; seul le nombre
; d'étincelles se passe, ce que Gfx_Dispatch ne sait pas porter.
Func Gfx_PlaySparksAtStudent($iStudent, $iCount)
    If Not $g_bGfxReady Then
        Return False
    EndIf
    If Anim_IsMuted() Then
        Return False
    EndIf
    Local $iAnchorX = 0
    Local $iAnchorY = 0
    If Not Gfx_GetStudentAnchorPoint($iStudent, $iAnchorX, $iAnchorY) Then
        Return False
    EndIf
    Fx_Sparks($iAnchorX, $iAnchorY, -1, $iCount)
    Return True
EndFunc

; « fx.symbols » (Fx.hx:245) : une volée de textes qui montent au-dessus d'un
; personnage, en coordonnées MONDE de sa tête. Le seul émetteur porté qui prend une
; CHAÎNE : il ne passe donc pas par Gfx_Dispatch, dont la signature n'en porte pas.
; Les arguments sont ceux du source, dans l'ordre du portage (Fx_Symbols).
; Issue #1175 : la volée s'affiche en « tap » (Teacher_SpawnTapTextAtWorld), fine
; et nette, au lieu des textes de la couche d'effets ; $bSlow n'a plus d'effet,
; le tap a sa propre cadence.
Func Gfx_PlaySymbolsAtWorld($iWorldX, $iWorldY, $sText, $iCount, $bSlow = False, $iDx = 0, $iDy = 0, $iColor = -1)
    #forceref $bSlow
    ; Mise en scene avancee en accelere, animations coupees (US #1075).
    If Anim_IsMuted() Then
        Return False
    EndIf
    If $sText = "" Or $iCount <= 0 Then
        Return False
    EndIf

    Local $iRgb = Gfx_ResolveTextRgb($iColor, $FX_COL_SYMBOLS)
    For $i = 0 To $iCount - 1
        Teacher_SpawnTapTextAtWorld($iWorldX, $iWorldY, $sText, $iRgb, $i, $iDx, $iDy)
    Next
    Return True
EndFunc

; Couleur RGB d'un texte d'effet joue en « tap » : l'index de palette demande, ou
; la couleur source de l'effet ($PAL_SOURCE) ; blanc si le moteur n'est pas pret.
Func Gfx_ResolveTextRgb($iColor, $iFxColor)
    If Not $g_bGfxReady Then Return 0xFFFFFF
    Return Engine_ResolveRgb($iColor, $iFxColor)
EndFunc

; Point où atterrit un effet visant James, en coordonnées de COUCHE : sa TÊTE,
; l'ancre que prennent tous les émetteurs posés sur lui. Jumelle de
; Gfx_GetStudentAnchorPoint, et pour la même raison : les attaques à projectile
; (US #1009) ont besoin du POINT pour viser et pour mesurer une distance, pas
; d'y jouer un effet. Toujours True -- James est toujours quelque part.
Func Gfx_GetTeacherAnchorPoint(ByRef $iLayerX, ByRef $iLayerY)
    Local $iHeadX = 0
    Local $iHeadY = 0
    Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY)
    $iLayerX = Gfx_WorldToLayerX($iHeadX)
    $iLayerY = Gfx_WorldToLayerY($iHeadY)
    Return True
EndFunc

; Ancre SOL d'une place, comptée depuis son ancre SPRITE (celle que rend
; `Scene_GetSeatAnchor`, dans le même repère que $STUDENT_WORLD_X/Y) : le centre
; horizontal du composite, et le bas de ses pieds — attention aux deux espaces
; de coordonnées de la classe (convertis par NavClass.au3), les pieds tombent
; ~21 unités sous l'ancre.
Global Const $GFX_SEAT_FLOOR_OFFSET_X = $STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2)
Global Const $GFX_SEAT_FLOOR_OFFSET_Y = $STUDENT_COMPOSITE_TOP + $STUDENT_COMPOSITE_HEIGHT

; Un effet posé au SOL d'une PLACE, occupée ou non — c'est ce qui le distingue de
; `Gfx_PlayAtStudent`, ancré sur la TÊTE d'un élève et donc inutilisable sur une
; place vide ou que son occupant vient de quitter. False si aucune table n'occupe
; cette case.
Func Gfx_PlayAtSeat($sName, $iRow, $iCol, $iParam = 0, $iColor = -1)
    Local $iSeatX = 0
    Local $iSeatY = 0
    If Not Scene_GetSeatAnchor($iRow, $iCol, $iSeatX, $iSeatY) Then
        Return False
    EndIf

    Return Gfx_PlayAtWorld($sName, $iSeatX + $GFX_SEAT_FLOOR_OFFSET_X, _
            $iSeatY + $GFX_SEAT_FLOOR_OFFSET_Y, $iParam, $iColor)
EndFunc

; Les effets à DEUX points : le lanceur et sa cible, en coordonnées de couche.
; Retourne l'indice du projectile émis pour les lancers qui en rendent un
; (projObject, projLaunch), -1 sinon : c'est ce qui permet à l'appelant de
; câbler un impact sur son arrivée (Projectile_SetEnd).
;
; Les quatre paramètres qui suivent la couleur ne sont lus que par projObject, le
; seul émetteur dont la vitesse, la courbure et les dimensions de la boîte sont
; des ARGUMENTS du source (les autres les tirent au hasard ou les câblent). À -1,
; chacun garde le défaut de Fx_ProjObject.
;
; LE SENTINELLE EST -1, PAS 0 (US #1009) : une courbure de 0 est une trajectoire
; TENDUE, une valeur qu'une mise en scène demande nommément (le lance-pierre et
; l'élastique). Tant que le défaut valait 0 et que le test était `<= 0`, elle
; était impossible à passer -- la cloche de démo revenait à la place.
;
; $iParam est le paramètre libre des émetteurs qui prennent un compte plutôt
; qu'une boîte : projDots y lit son nombre de points (0 = l'éventail complet du
; source). Même régime que $iParam de Gfx_Play pour slices et chargeBall.
Func Gfx_PlayFromTo($sName, $iFromX, $iFromY, $iToX, $iToY, $iColor = -1, _
        $fSpeed = -1, $fCurve = -1, $iBoxW = -1, $iBoxH = -1, $iParam = 0)
    If Not $g_bGfxReady Then
        Return -1
    EndIf
    ; Mise en scene avancee en accelere, animations coupees (US #1075).
    If Anim_IsMuted() Then
        Return -1
    EndIf

    Switch $sName
        Case $TCS_GFX_LIGHTNING
            Fx_Lightning($iFromX, $iFromY, $iToX, $iToY, $iColor)
        Case $TCS_GFX_PAPER
            Fx_Paper($iFromX, $iFromY, $iToX, $iToY, $iColor)
        Case $TCS_GFX_PROJ_HOMING
            Fx_ProjHoming($iFromX, $iFromY, $iToX, $iToY, $iColor)
        Case $TCS_GFX_PROJ_LINES
            Fx_ProjLines($iFromX, $iFromY, $iToX, $iToY, $iColor)
        Case $TCS_GFX_PROJ_DOTS
            Fx_ProjDots($iFromX, $iFromY, $iToX, $iToY, $iColor, _
                    ($iParam > 0 ? $iParam : $CFG_PROJDOTS_COUNT))
        Case $TCS_GFX_PROJ_LAUNCH
            Return Fx_ProjLaunch($iFromX, $iFromY, $iToX, $iToY, $iColor)
        Case $TCS_GFX_PROJ_OBJECT
            If $fSpeed < 0 Then $fSpeed = $CFG_PROJOBJECT_DEMO_SPEED
            If $fCurve < 0 Then $fCurve = $CFG_PROJOBJECT_DEMO_CURVE
            If $iBoxW < 0 Then $iBoxW = $CFG_PROJOBJECT_DEMO_W
            If $iBoxH < 0 Then $iBoxH = $CFG_PROJOBJECT_DEMO_H
            Return Fx_ProjObject($iFromX, $iFromY, $iToX, $iToY, $iColor, $fSpeed, $fCurve, $iBoxW, $iBoxH)
        Case Else
            Return -1
    EndSwitch

    Return -1
EndFunc

; Les effets ancrés sur l'ÉCRAN : leur source ne prend aucune position, ils
; sèment sur toute la surface de la couche (ambiance) ou la recouvrent (voiles).
;
; Les deux derniers paramètres ne sont lus que par les voiles dont l'opacité et
; la durée sont des ARGUMENTS du source (flashBang) ; à 0, chacun garde le défaut
; de l'émetteur — même convention que les paramètres de queue de Gfx_PlayFromTo.
Func Gfx_PlayScreen($sName, $iColor = -1, $fAlpha = 0, $fDurationMs = 0)
    If Not $g_bGfxReady Then
        Return False
    EndIf
    ; Mise en scene avancee en accelere, animations coupees (US #1075).
    If Anim_IsMuted() Then
        Return False
    EndIf

    Switch $sName
        Case $TCS_GFX_LEAVES
            Fx_Leaves($iColor)
        Case $TCS_GFX_BACK_SNOW
            Fx_BackSnow($iColor)
        Case $TCS_GFX_BIG_TEXT
            Fx_BigText()
        Case $TCS_GFX_FLASH_BANG
            If $fAlpha <= 0 Then $fAlpha = $CFG_FLASHBANG_DEMO_ALPHA
            If $fDurationMs <= 0 Then $fDurationMs = $CFG_FLASHBANG_DEMO_MS
            Fx_FlashBang($fAlpha, $fDurationMs)
        Case $TCS_GFX_FADE_IN
            Fx_FadeIn()
        Case $TCS_GFX_FADE_OUT
            Fx_FadeOut()
        Case $TCS_GFX_CROSS_FADE
            Fx_CrossFade()
        Case $TCS_GFX_FLOATING_OBJ
            Fx_FloatingObject()
        Case Else
            Return False
    EndSwitch

    Return True
EndFunc

; Table nom -> émetteur. Les décalages d'ancrage propres à chaque effet (la tête
; pour cry ou notes, les pieds pour objectShine et papers, l'arête du meuble pour
; changeFurnColor...) sont DANS les émetteurs : le point passé ici est celui que
; le site d'appel du SWF leur donnait, rien de plus.
;
; La couleur est le 3e paramètre de la GRANDE MAJORITÉ des émetteurs, mais pas
; de tous : six d'entre eux (notes, multiHits, blinkMC, blink, papers, slices)
; portent d'abord un COMPTE, hérité de leur signature Haxe. Ceux-là reçoivent
; leur compte par défaut explicitement, sans quoi ils prenaient le -1 de la
; couleur pour un nombre de particules et ne semaient rien du tout.
Func Gfx_Dispatch($sName, $iX, $iY, $iParam, $iColor)
    Switch $sName
        Case $TCS_GFX_EXPLOSION
            Engine_Explode($iX, $iY, $iColor)
        Case $TCS_GFX_AIRWAVE
            Fx_AirWave($iX, $iY, $iParam, $iColor)
        Case $TCS_GFX_EARTHWAVE
            Fx_EarthAirWave($iX, $iY, $iColor)
        Case $TCS_GFX_CRY
            Fx_Cry($iX, $iY, $iColor)
        Case $TCS_GFX_SPARKS
            Fx_Sparks($iX, $iY, $iColor)
        Case $TCS_GFX_GODLIGHT
            Fx_GodLight($iX, $iY, $iColor)
        Case $TCS_GFX_ILLUMINATE
            Fx_Illuminate($iX, $iY, $iColor)
        Case $TCS_GFX_OBJECT_SHINE
            Fx_ObjectShine($iX, $iY, $iColor)
        Case $TCS_GFX_SHINE
            Fx_Shine($iX, $iY, $iColor)
        Case $TCS_GFX_SHINE_MC
            Fx_ShineMC($iX, $iY, $iColor)
        Case $TCS_GFX_COLUMN
            ; Le nombre de cases parcourues par la vague vient de l'appelant (il
            ; depend de la longueur visee), d'ou le parametre ; a defaut, la
            ; valeur de demo du portage.
            Fx_Column($iX, $iY, $iColor, ($iParam > 0 ? $iParam : $CFG_COLUMN_CELLS))
        Case $TCS_GFX_BUFF
            Fx_Buff($iX, $iY, $iColor)
        Case $TCS_GFX_SURPRISE
            Fx_Surprise($iX, $iY, $iColor)
        Case $TCS_GFX_RISING_DOTS
            Fx_RisingDots($iX, $iY, $iColor)
        Case $TCS_GFX_RAIN_LINES
            Fx_RainLines($iX, $iY, $iColor)
        Case $TCS_GFX_SCOOTER_SMOKE
            Fx_ScooterSmoke($iX, $iY, $iColor)
        Case $TCS_GFX_DUST_GROUND
            Fx_DustGround($iX, $iY, $iColor)
        Case $TCS_GFX_CHARGE
            Fx_Charge($iX, $iY, $iColor)
        Case $TCS_GFX_CHARGE_GROUND
            Fx_ChargeGround($iX, $iY, $iColor)
        Case $TCS_GFX_CLOUD
            Fx_Cloud($iX, $iY, $iColor)
        Case $TCS_GFX_BOMB_PARTS
            Fx_BombParts($iX, $iY, $iColor)
        Case $TCS_GFX_FURN_COLOR
            Fx_ChangeFurnColor($iX, $iY, $iColor)
        Case $TCS_GFX_HIGHLIGHT_SEAT
            Fx_HighlightSeat($iX, $iY, $iColor)
        Case $TCS_GFX_STREET_SNOW
            Fx_StreetSnow($iX, $iY, $iColor)
        Case $TCS_GFX_GRADE
            Fx_Grade($iX, $iY)
        Case $TCS_GFX_XP
            Fx_Xp($iX, $iY)
        Case $TCS_GFX_WORD_EVENT
            Fx_WordEvent($iX, $iY, $iColor)
        Case $TCS_GFX_WORD
            Fx_Word($iX, $iY, $iColor)
        Case $TCS_GFX_SYMBOLS
            Fx_Symbols($iX, $iY, $iColor)
        Case $TCS_GFX_WORDS
            Fx_Words($iX, $iY, $iColor)
        Case $TCS_GFX_ATTENTION
            Fx_Attention($iX, $iY, ($iParam <> 0), $iColor)
        Case $TCS_GFX_WATER_SHINE
            Fx_WaterShine($iX, $iY, $iColor)
        Case $TCS_GFX_DIVINE_DOOR
            Fx_DivineDoor($iX, $iY, $iColor)
        Case $TCS_GFX_SACRED_HALO
            Fx_SacredHalo($iX, $iY, $iColor)
        Case $TCS_GFX_NOTES
            Fx_Notes($iX, $iY, $CFG_NOTES_COUNT, $CFG_NOTES_SPEED, $iColor)
        Case $TCS_GFX_DONE
            Fx_Done($iX, $iY, $iColor)
        Case $TCS_GFX_ORB
            Fx_Orb($iX, $iY)
        Case $TCS_GFX_SAND
            Fx_Sand($iX, $iY, $iColor)
        Case $TCS_GFX_BUBBLES
            ; 3e parametre = decalage horizontal, PAS la couleur : celle-ci est
            ; le 5e (US #818). Passee en 3e, elle decalait la gerbe de bulles de
            ; la valeur de l'index de palette (-1 par defaut) et n'etait jamais lue.
            Fx_Bubbles($iX, $iY, 0, 1, $iColor)
        Case $TCS_GFX_ROW
            Fx_Row($iX, $iY, $iColor)
        Case $TCS_GFX_MULTI_HITS
            Fx_MultiHits($iX, $iY, $CFG_MULTIHITS_COUNT, $iColor)
        Case $TCS_GFX_BLINK_MC
            Fx_BlinkMC($iX, $iY, $CFG_BLINKMC_COUNT, $iColor)
        Case $TCS_GFX_TEINT
            Fx_Teint($iX, $iY, $iColor)
        Case $TCS_GFX_BLINK
            Fx_Blink($iX, $iY, $CFG_BLINK_COUNT, $iColor)
        Case $TCS_GFX_RAIN_DOTS
            Fx_RainDots($iX, $iY, $iColor)
        Case $TCS_GFX_MOVE_FEEDBACK
            Fx_MoveFeedBack($iX, $iY, $iColor)
        Case $TCS_GFX_SMOKE_NOVA
            ; smokeNova est le seul emetteur porte dont un BOOLEEN inverse tout le
            ; mouvement : shrink a False ouvre une onde depuis le point, a True les
            ; memes disques naissent sur un cercle de 100 px et CONVERGENT. Les deux
            ; sens servent en jeu (« Demotivation », US #1010) et $iParam etait libre
            ; ici, comme il l'est pour slices et chargeBall. Le defaut du source
            ; ($CFG_SMOKENOVA_DEMO_SHRINK) est False : un 0 le rend tel quel.
            Fx_SmokeNova($iX, $iY, $iColor, 1, ($iParam > 0))
        Case $TCS_GFX_DOTS_EXPLOSION
            Fx_DotsExplosion($iX, $iY, $iColor)
        Case $TCS_GFX_SMALL_EXPLOSION
            Fx_SmallExplosion($iX, $iY, $iColor)
        Case $TCS_GFX_PSY_ATTACK
            Fx_PsyAttack($iX, $iY, $iColor)
        Case $TCS_GFX_PSY_TEACHER
            Fx_PsyAttackTeacher($iX, $iY, $iColor)
        Case $TCS_GFX_PAPERS
            Fx_Papers($iX, $iY) ; pas de parametre de couleur : il n'en lit pas
        Case $TCS_GFX_ITEM_RAIN
            Fx_ItemRain($iX, $iY, $iColor)
        Case $TCS_GFX_PALM_LIGHT
            Fx_PalmLight($iX, $iY, $iColor)
        Case $TCS_GFX_CHARGE_BALL
            ; chargeBall est une charge qu'on TIENT : sa duree (en frames de
            ; simulation) vient de l'appelant, d'ou le parametre. Elle passait
            ; avant par le 3e argument, qui est justement celui des frames : la
            ; couleur y atterrissait et l'effet durait autant de frames que la
            ; valeur de sa teinte (US #800).
            Fx_ChargeBall($iX, $iY, ($iParam > 0 ? $iParam : $CFG_CHARGEBALL_DEMO_FRAMES), $iColor)
        Case $TCS_GFX_SLICES
            ; Le nombre d'entailles vient de l'appelant quand il en impose un
            ; (« Un peu de sérieux ! » n'en veut qu'UNE, US #916) ; a 0, l'eventail
            ; complet du source. Meme regime que chargeBall ci-dessus.
            Fx_Slices($iX, $iY, ($iParam > 0 ? $iParam : $CFG_SLICES_COUNT), $iColor)
        Case $TCS_GFX_BOMB
            Fx_Bomb($iX, $iY)
        Case $TCS_GFX_AIRWAVE_VERT
            Fx_AirWaveVertical($iX, $iY, $iColor)
        Case $TCS_GFX_SMOKE_BOMB
            Fx_SmokeBomb($iX, $iY, $iColor)
        Case $TCS_GFX_SMOKE
            Fx_Smoke($iX, $iY, $iColor)
        Case $TCS_GFX_GROUND_SMOKE
            Fx_GroundSmoke($iX, $iY, $iColor)
        Case $TCS_GFX_NOVA
            Fx_Nova($iX, $iY, $iColor)
        Case $TCS_GFX_HIT
            Fx_Hit($iX, $iY, $iColor)
        Case $TCS_GFX_DUST_CEIL
            Fx_DustCeil($iX, $iY, $iColor)
        Case $TCS_GFX_HELLO
            Fx_Hello($iX, $iY, Gfx_HelloLang(), $iColor)
        Case $TCS_GFX_PLASMA
            Fx_PlasmaLightning($iX, $iY, $iColor)
        Case Else
            Return False
    EndSwitch

    Return True
EndFunc

; « Bonjour » est un effet de TEXTE : il porte sa propre langue, pas une clé i18n
; (le mot est dessiné par le moteur, pas par le rendu de texte du jeu). On la
; dérive donc de la locale courante, avec le défaut du moteur en repli.
Func Gfx_HelloLang()
    Switch StringLower(L10n_Locale())
        Case "fr"
            Return $CFG_HELLO_LANG_FR
        Case "es"
            Return $CFG_HELLO_LANG_ES
        Case "en"
            Return $CFG_HELLO_LANG_EN
    EndSwitch

    Return $CFG_HELLO_LANG_DEFAULT
EndFunc

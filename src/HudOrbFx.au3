#include-once

; Bouillonnement de la jauge de self-control (US #944).
;
; La jauge est une ORBE : hudLife.png est un disque de 46x46 dessine en
; remplissage par le bas (cf. Render_DrawHudLifeToGraphics), et hudOver.png pose
; le reflet « verre » par-dessus. L'emetteur Fx_Orb du moteur de particules est
; exactement l'effet de cette orbe dans le SWF d'origine : des bulles qui montent
; jusqu'a la surface, des gouttes posees SUR la ligne du liquide, et de la fumee
; quand l'orbe est basse. Il n'etait jusqu'ici joue que par la demo clavier.
;
; ANCRAGE : Fx_Orb prend le CENTRE de l'orbe, pas la ligne du liquide. Il calcule
; lui-meme la surface a partir de son 3e parametre (`cy + 21 - 42 * fill`) : il
; suffit donc de lui passer le centre et le remplissage pour que les particules
; naissent sur la ligne haute de la jauge, a toute hauteur de liquide.
;
; REPERE : la couche du moteur est a la resolution du monde et se compose a
; l'origine de la game view. Comme $HUD_LOGICAL_SCALE et $WORLD_RENDER_SCALE
; valent tous les deux 2, une unite de couche vaut un pixel DESIGN du HUD -- mais
; l'ancre est quand meme derivee des deux echelles, pour rester juste si l'une
; d'elles change.
;
; Z-ORDER : Gfx_Composite compose la couche d'effets par-dessus TOUTE la game
; view, HUD compris (plan DP_INTERF du SWF) -- donc par-dessus hudOver, alors que
; l'US demande les particules ENTRE hudLife et hudOver. Le moteur n'ayant qu'une
; couche et qu'un composite, l'ordre est retabli localement : apres le composite,
; HudOrbFx_DrawOverlay re-blitte le sous-rect de hudOver qui couvre l'orbe. Le
; compteur de PV tombe DANS ce rect (design (30, 53.5)) : il fait partie du meme
; patch, sinon le re-blit l'effacerait. Les deux sont pre-composes une fois pour
; toutes dans un bitmap en cache, cf. le pave PATCH plus bas.
;
; CADENCE : une emission par pas de simulation (30 Hz), la cadence a laquelle le
; SWF appelait l'effet -- reglable par $HUD_ORB_FX_PERIOD_MS. Consequence de ce
; bouillonnement permanent, quelle que soit la cadence retenue : tant qu'une
; scene a HUD est affichee, le moteur n'est plus jamais idle et son composite
; tourne a chaque frame au lieu de ne rien faire au repos.

Global Const $HUD_ORB_DESIGN_X = 6       ; ancre de hudLife, en pixels design du HUD
Global Const $HUD_ORB_DESIGN_Y = 28
Global Const $HUD_ORB_DESIGN_SIZE = 46   ; hudLife.png est carree : 46x46

; CADENCE D'EMISSION. Reglee sur le pas de simulation, la cadence a laquelle le
; SWF appelait l'effet : c'est le bouillonnement le plus dense. La monter espace
; les bulles et les gouttes (200 ms = un bouillonnement discret) -- ne pas
; toucher $CFG_SIM_STEP_MS pour ca, il pilote tout le moteur de particules.
Global Const $HUD_ORB_FX_PERIOD_MS = 500

; Horloge propre au module (patron de Gfx.au3) : le pas d'emission se compte en
; temps reel et non en frames, la boucle de jeu tournant bien plus vite que la
; simulation. Montee paresseusement -- pas d'appel de fonction a la racine d'un
; module.
Global $g_hHudOrbFxTimer = 0

; PATCH DE RECOUVREMENT EN CACHE (issue #946). Le reflet de verre et le compteur
; de PV sont pre-composes dans un bitmap a la taille ecran de l'orbe, et
; HudOrbFx_DrawOverlay n'a plus qu'a le blitter tel quel. Sans ce cache, le
; compteur etait redessine pixel par pixel a CHAQUE frame : neuf passes par
; chiffre (huit de bordure, une de coeur), chacune reconstruisant la table de
; glyphes et emettant un _GDIPlus_GraphicsFillRect par pixel allume -- environ
; 600 appels GDI+ par frame, la cause du 220 -> 100 fps.
;
; La composition est la MEME qu'avant : un SourceOver sur bitmap premultiplie est
; associatif, pre-composer hudOver et le compteur puis poser le tout donne
; exactement le pixel que donnaient les deux traces successifs.
Global $g_hHudOrbOverlayBitmap = 0
Global $g_hHudOrbOverlayGraphics = 0
; Cle du cache : la CHAINE que dessine le compteur, seule chose qui varie dans ce
; rect (hudOver est fixe). La chaine et non Int() : c'est exactement ce que lit
; Render_DrawHudLifeCounterToGraphics, donc aucune valeur de PV ne peut partager
; une cle avec un rendu different. "" = pas encore construit.
Global $g_sHudOrbOverlayKey = ""

; Vrai quand la jauge est effectivement a l'ecran. Les ecrans plein ecran
; « Chez soi » et « Grandes vacances » sortent de Game_Update avant l'appel a
; HudOrbFx_Update, mais les trois autres recouvrent le HUD sans que la boucle ne
; s'arrete : sans cette garde, l'orbe continuerait de bouillonner derriere eux et
; le pool se remplirait pour rien.
Func HudOrbFx_IsActive()
    If Not (Scene_IsSchool() Or Scene_IsRestRoom()) Then
        Return False
    EndIf
    If SkillChoice_IsActive() Or MissionEnd_IsActive() Or Mission_ShouldChooseOffer() Then
        Return False
    EndIf
    Return ($g_tScene[$SCENE_PROF_HP_MAX] > 0)
EndFunc

; Centre de l'orbe en coordonnees de COUCHE (unites monde). La jauge est fixee a
; l'ecran : ce n'est pas une position monde, elle ne passe donc pas par
; Gfx_WorldToLayerX/Y.
Func HudOrbFx_GetLayerCenterX()
    Return $HUD_ORB_DESIGN_X + ($HUD_ORB_DESIGN_SIZE / 2)
EndFunc

Func HudOrbFx_GetLayerCenterY()
    Local $iTopScreen = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaledOffset($HUD_ORB_DESIGN_Y)
    Return ($iTopScreen / $WORLD_RENDER_SCALE) + ($HUD_ORB_DESIGN_SIZE / 2)
EndFunc

; Ligne de liquide, en coordonnees de couche, pour un remplissage donne (0..1).
; C'est la formule que Fx_Orb applique en interne a son 3e parametre
; (`cy + 21 - 42 * fill`, cf. $CFG_ORB_SURFACE_Y / $CFG_ORB_MASK_HEIGHT) : tout
; effet qui vise la surface la partage, pour rester colle aux bulles quelle que
; soit la hauteur du liquide. L'offset de +2 des gouttes n'en fait pas partie,
; il est propre a leur lot.
Func HudOrbFx_GetLayerSurfaceY($fFill)
    Return HudOrbFx_GetLayerCenterY() + $CFG_ORB_SURFACE_Y - ($CFG_ORB_MASK_HEIGHT * $fFill)
EndFunc

Func HudOrbFx_Update()
    If Not $g_bGfxReady Or Not HudOrbFx_IsActive() Then
        Return
    EndIf

    If $g_hHudOrbFxTimer = 0 Then
        $g_hHudOrbFxTimer = TimerInit()
    ElseIf TimerDiff($g_hHudOrbFxTimer) < $HUD_ORB_FX_PERIOD_MS Then
        Return
    EndIf
    $g_hHudOrbFxTimer = TimerInit()

    ; La valeur ANIMEE, celle que dessine la jauge : le bouillonnement suit la
    ; descente du liquide au lieu de sauter d'un coup a la nouvelle hauteur.
    Local $fFill = $g_fHudDisplayedHp / $g_tScene[$SCENE_PROF_HP_MAX]
    If $fFill < 0 Then
        $fFill = 0
    ElseIf $fFill > 1 Then
        $fFill = 1
    EndIf

    Fx_Orb(HudOrbFx_GetLayerCenterX(), HudOrbFx_GetLayerCenterY(), $fFill)
EndFunc

; A appeler APRES Gfx_Composite, dans le repere du buffer logique : re-pose le
; reflet de verre par-dessus les particules, puis le compteur de PV qu'il vient
; de recouvrir. No-op quand le moteur est au repos -- il n'y a alors rien a
; recouvrir, et le HUD en cache est deja correct.
;
; Chemin PAR FRAME : un seul blit 1:1 du patch en cache, rien d'autre. Tout le
; dessin est dans HudOrbFx_EnsureOverlayCache, qui ne tourne qu'au changement de
; PV (issue #946).
Func HudOrbFx_DrawOverlay($hGraphics)
    If Gfx_IsIdle() Or Not HudOrbFx_IsActive() Then
        Return
    EndIf
    If Not HudOrbFx_EnsureOverlayCache() Then
        Return
    EndIf

    Local $iDestX = $g_tEngine[$ENGINE_GAME_VIEW_X] + Render_HudScaled($HUD_ORB_DESIGN_X)
    Local $iDestY = $g_tEngine[$ENGINE_GAME_VIEW_Y] + $g_tEngine[$ENGINE_HUD_TOP] _
            + Render_HudScaledOffset($HUD_ORB_DESIGN_Y)
    _GDIPlus_GraphicsDrawImage($hGraphics, $g_hHudOrbOverlayBitmap, $iDestX, $iDestY)
EndFunc

; Construit (ou reutilise) le patch. False quand il n'y a rien a poser : asset
; absent, ou creation GDI+ en echec.
Func HudOrbFx_EnsureOverlayCache()
    If $g_aAssets[$ASSET_HUD_OVER] = 0 Then
        Return False
    EndIf

    Local $sKey = String($g_tScene[$SCENE_PROF_HP])
    If $g_hHudOrbOverlayBitmap <> 0 And $sKey = $g_sHudOrbOverlayKey Then
        Return True
    EndIf

    Local $iSize = Render_HudScaled($HUD_ORB_DESIGN_SIZE)
    If $g_hHudOrbOverlayBitmap = 0 Then
        $g_hHudOrbOverlayBitmap = _GDIPlus_BitmapCreateFromScan0($iSize, $iSize, $GDIP_PXF32PARGB)
        If $g_hHudOrbOverlayBitmap = 0 Then
            Return False
        EndIf
        $g_hHudOrbOverlayGraphics = _GDIPlus_ImageGetGraphicsContext($g_hHudOrbOverlayBitmap)
        If $g_hHudOrbOverlayGraphics = 0 Then
            _GDIPlus_BitmapDispose($g_hHudOrbOverlayBitmap)
            $g_hHudOrbOverlayBitmap = 0
            Return False
        EndIf
        ; Memes modes que le cache du HUD (cf. Render_CreateHudCache) : plus
        ; proche voisin et pas d'antialiasing, c'est du pixel art agrandi.
        _GDIPlus_GraphicsSetInterpolationMode($g_hHudOrbOverlayGraphics, 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_hHudOrbOverlayGraphics, 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_hHudOrbOverlayGraphics, 0)
        _GDIPlus_GraphicsSetTextRenderingHint($g_hHudOrbOverlayGraphics, $TEXT_RENDER_HINT)
        ; Registre de disposers du jeu (issue #489) : aucune ligne a ajouter dans
        ; Game_Shutdown.
        Render_RegisterDisposer("HudOrbFx_DisposeOverlayCache")
    EndIf

    _GDIPlus_GraphicsClear($g_hHudOrbOverlayGraphics, 0x00000000)

    ; hudOver.png est a la taille design du HUD : le rect source est celui de
    ; l'orbe, tel quel. La destination est le patch entier.
    _GDIPlus_GraphicsDrawImageRectRect($g_hHudOrbOverlayGraphics, $g_aAssets[$ASSET_HUD_OVER], _
            $HUD_ORB_DESIGN_X, $HUD_ORB_DESIGN_Y, $HUD_ORB_DESIGN_SIZE, $HUD_ORB_DESIGN_SIZE, _
            0, 0, $iSize, $iSize)

    ; Le compteur est place en coordonnees du HUD : les origines NEGATIVES le
    ; ramenent dans le repere du patch, dont le coin haut-gauche est l'ancre de
    ; l'orbe.
    Render_DrawHudLifeCounterToGraphics($g_hHudOrbOverlayGraphics, _
            -Render_HudScaled($HUD_ORB_DESIGN_X), -Render_HudScaledOffset($HUD_ORB_DESIGN_Y))

    $g_sHudOrbOverlayKey = $sKey
    Return True
EndFunc

Func HudOrbFx_DisposeOverlayCache()
    If $g_hHudOrbOverlayGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hHudOrbOverlayGraphics)
        $g_hHudOrbOverlayGraphics = 0
    EndIf
    If $g_hHudOrbOverlayBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hHudOrbOverlayBitmap)
        $g_hHudOrbOverlayBitmap = 0
    EndIf
    $g_sHudOrbOverlayKey = ""
EndFunc

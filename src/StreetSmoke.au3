#include-once
#include <GDIPlus.au3>

; ============================================================================
; StreetSmoke.au3 -- Emetteurs de fumee d'echappement des vehicules de la rue
; (issue #980).
;
; Le motard d'ambiance (Moto.au3, issue #676) et le scooter de James
; (JamesScooter.au3, issue #701) portaient chacun les memes sept fonctions
; d'emetteur, verbatim a trois constantes pres. Elles sont ici mutualisees :
; seuls la teinte, la cadence d'emission et le point d'emission distinguent
; encore les deux vehicules.
;
; La moitie « texture » etait deja partagee dans RenderEffects.au3
; (Smoke_PaintPuffTexture) ; c'est la moitie « emetteur » qui manquait.
;
; Les nuages sont independants de $g_aParticles (moteur de particules partage)
; et de l'etat du vehicule : une bouffee deja creee continue de vivre et de
; s'estomper meme apres le depart du vehicule. Positions stockees en MONDE,
; converties a l'ecran au dessin pour suivre la camera.
; ============================================================================

; --- Emetteurs ---------------------------------------------------------------
Global Enum _
        $STREET_SMOKE_MOTO = 0, _
        $STREET_SMOKE_JAMES_SCOOTER, _
        $STREET_SMOKE_EMITTER_COUNT

; --- Reglages communs aux deux emetteurs -------------------------------------
Global Const $STREET_SMOKE_TEXTURE_SIZE = 48
Global Const $STREET_SMOKE_TEXTURE_COUNT = 3
Global Const $STREET_SMOKE_PUFF_SIZE = 15   ; rayon de base (px monde)
Global Const $STREET_SMOKE_LIFE_MS = 1250
Global Const $STREET_SMOKE_RISE_PX = 3      ; montee en ease-in sur toute la vie

; Bruit aleatoire applique independamment a chaque axe a chaque bouffee, pour
; que la trainee ne soit pas parfaitement rectiligne.
Global Const $STREET_SMOKE_EMIT_JITTER_PX = 3

; --- Reglages propres a chaque emetteur --------------------------------------
; La moto crache une trainee dense et sombre ; le scooter de James, une fumee
; gris clair plus espacee.
Global Enum _
        $STREET_SMOKE_CFG_COLOR_RGB = 0, _
        $STREET_SMOKE_CFG_COLOR_VARIATION, _
        $STREET_SMOKE_CFG_EMIT_MIN_MS, _
        $STREET_SMOKE_CFG_EMIT_MAX_MS, _
        $STREET_SMOKE_CFG_COLS

Global Const $STREET_SMOKE_CONFIG[$STREET_SMOKE_EMITTER_COUNT][$STREET_SMOKE_CFG_COLS] = [ _
        [0x252525, 3, 25, 100], _
        [0xD0D0D0, 3, 100, 150] _
    ]

; --- Etat runtime (rien de persiste) -----------------------------------------
; Une entree par emetteur (cf. $STREET_SMOKE_EMITTER_COUNT).
Global $g_ahStreetSmokeEmitTimer[$STREET_SMOKE_EMITTER_COUNT] = [0, 0]
Global $g_aiStreetSmokeEmitDelayMs[$STREET_SMOKE_EMITTER_COUNT] = [0, 0]

; Textures pre-cuites, une bande par emetteur, et nombre reellement construit
; (une creation de bitmap peut echouer).
Global $g_ahStreetSmokeBitmaps[$STREET_SMOKE_EMITTER_COUNT][$STREET_SMOKE_TEXTURE_COUNT]
Global $g_aiStreetSmokeTextureCount[$STREET_SMOKE_EMITTER_COUNT] = [0, 0]

; Bouffees actives de TOUS les emetteurs dans un seul tableau : une seule passe
; de vieillissement et de compaction par frame. Le dessin filtre par emetteur
; pour preserver l'ordre de couche de chaque vehicule.
Global Enum _
        $STREET_SMOKE_PUFF_X = 0, _
        $STREET_SMOKE_PUFF_Y, _
        $STREET_SMOKE_PUFF_AGE_MS, _
        $STREET_SMOKE_PUFF_VARIANT, _
        $STREET_SMOKE_PUFF_EMITTER, _
        $STREET_SMOKE_PUFF_COLS

Global $g_aStreetSmokePuffs[0][$STREET_SMOKE_PUFF_COLS]

; ============================================================================
; Emission
; ============================================================================

; Tire le delai avant la prochaine bouffee de cet emetteur.
Func StreetSmoke_ArmNextEmit($iEmitter)
    $g_ahStreetSmokeEmitTimer[$iEmitter] = TimerInit()
    $g_aiStreetSmokeEmitDelayMs[$iEmitter] = Random($STREET_SMOKE_CONFIG[$iEmitter][$STREET_SMOKE_CFG_EMIT_MIN_MS], _
            $STREET_SMOKE_CONFIG[$iEmitter][$STREET_SMOKE_CFG_EMIT_MAX_MS], 1)
EndFunc

; Emet une bouffee si le delai est ecoule. ($fBaseX, $fBaseY) = position de
; reference du vehicule sur l'axe, ($iOffsetX, $iOffsetY) = point d'emission
; (arriere du vehicule), propre a chaque vehicule.
Func StreetSmoke_EmitIfDue($iEmitter, $fBaseX, $fBaseY, $iOffsetX, $iOffsetY)
    ; iso.Bike : `if( running && !Const.LOWQ ) fx.scooterSmoke(...)` (issue #1297).
    ; Le scooter de James, lui, fume dans les deux qualites (Manager.hx l. 1106).
    If $iEmitter = $STREET_SMOKE_MOTO And Quality_IsLow() Then Return
    If $g_ahStreetSmokeEmitTimer[$iEmitter] = 0 Then
        StreetSmoke_ArmNextEmit($iEmitter)
        Return
    EndIf
    If TimerDiff($g_ahStreetSmokeEmitTimer[$iEmitter]) < $g_aiStreetSmokeEmitDelayMs[$iEmitter] Then
        Return
    EndIf
    StreetSmoke_ArmNextEmit($iEmitter)

    Local $iJitterX = Random(-$STREET_SMOKE_EMIT_JITTER_PX, $STREET_SMOKE_EMIT_JITTER_PX, 1)
    Local $iJitterY = Random(-$STREET_SMOKE_EMIT_JITTER_PX, $STREET_SMOKE_EMIT_JITTER_PX, 1)
    StreetSmoke_SpawnPuff($iEmitter, $fBaseX + $iOffsetX + $iJitterX, $fBaseY + $iOffsetY + $iJitterY)
EndFunc

Func StreetSmoke_SpawnPuff($iEmitter, $fWorldX, $fWorldY)
    StreetSmoke_EnsureBitmaps($iEmitter)
    Local $iBase = UBound($g_aStreetSmokePuffs)
    ReDim $g_aStreetSmokePuffs[$iBase + 1][$STREET_SMOKE_PUFF_COLS]
    $g_aStreetSmokePuffs[$iBase][$STREET_SMOKE_PUFF_X] = $fWorldX
    $g_aStreetSmokePuffs[$iBase][$STREET_SMOKE_PUFF_Y] = $fWorldY
    $g_aStreetSmokePuffs[$iBase][$STREET_SMOKE_PUFF_AGE_MS] = 0
    $g_aStreetSmokePuffs[$iBase][$STREET_SMOKE_PUFF_VARIANT] = Random(0, $STREET_SMOKE_TEXTURE_COUNT - 1, 1)
    $g_aStreetSmokePuffs[$iBase][$STREET_SMOKE_PUFF_EMITTER] = $iEmitter
EndFunc

; Retire les nuages d'un emetteur (remise au repos du vehicule) et desarme sa
; cadence : le prochain depart la rearmera.
Func StreetSmoke_Clear($iEmitter)
    $g_ahStreetSmokeEmitTimer[$iEmitter] = 0
    Local $iCount = UBound($g_aStreetSmokePuffs)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        If $g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_EMITTER] = $iEmitter Then
            ContinueLoop
        EndIf
        If $iWrite <> $i Then
            For $j = 0 To $STREET_SMOKE_PUFF_COLS - 1
                $g_aStreetSmokePuffs[$iWrite][$j] = $g_aStreetSmokePuffs[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aStreetSmokePuffs[$iWrite][$STREET_SMOKE_PUFF_COLS]
EndFunc

; Vieillit les nuages de tous les emetteurs et retire ceux arrives en fin de
; vie. Appelee UNE SEULE FOIS par frame depuis Game_Update, en dehors des
; automates des vehicules : un nuage deja cree continue de vivre meme si son
; vehicule est reparti ou masque.
Func StreetSmoke_UpdateAll()
    Local $iCount = UBound($g_aStreetSmokePuffs)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fAge = $g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_AGE_MS] + $fDt
        If $fAge >= $STREET_SMOKE_LIFE_MS Then
            ContinueLoop
        EndIf
        $g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_AGE_MS] = $fAge
        If $iWrite <> $i Then
            For $j = 0 To $STREET_SMOKE_PUFF_COLS - 1
                $g_aStreetSmokePuffs[$iWrite][$j] = $g_aStreetSmokePuffs[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aStreetSmokePuffs[$iWrite][$STREET_SMOKE_PUFF_COLS]
EndFunc

; ============================================================================
; Textures
; ============================================================================

; Construit une fois pour toutes les textures d'un emetteur, en reutilisant le
; peintre de bouffees generique (cf. Smoke_PaintPuffTexture, RenderEffects.au3).
Func StreetSmoke_EnsureBitmaps($iEmitter)
    If $g_aiStreetSmokeTextureCount[$iEmitter] > 0 Then Return
    Local $iSize = $STREET_SMOKE_TEXTURE_SIZE
    Local $iTint = $STREET_SMOKE_CONFIG[$iEmitter][$STREET_SMOKE_CFG_COLOR_RGB]
    Local $iVariation = $STREET_SMOKE_CONFIG[$iEmitter][$STREET_SMOKE_CFG_COLOR_VARIATION]
    Local $iBuilt = 0
    For $iVar = 0 To $STREET_SMOKE_TEXTURE_COUNT - 1
        Local $hGfx = 0
        Local $hBmp = Render_CreateOffscreenBitmap($iSize, $iSize, $hGfx)
        If $hBmp = 0 Then ContinueLoop
        Render_ConfigureSmoothGraphics($hGfx)
        Smoke_PaintPuffTexture($hGfx, $iSize, Particles_VarySmokeTint($iTint, $iVariation))
        _GDIPlus_GraphicsDispose($hGfx)
        $g_ahStreetSmokeBitmaps[$iEmitter][$iBuilt] = $hBmp
        $iBuilt += 1
    Next
    If $iBuilt = 0 Then Return
    $g_aiStreetSmokeTextureCount[$iEmitter] = $iBuilt
    Render_RegisterDisposer("StreetSmoke_DisposeBitmaps")
EndFunc

; Disposer unique : libere les bandes de TOUS les emetteurs.
Func StreetSmoke_DisposeBitmaps()
    For $iEmitter = 0 To $STREET_SMOKE_EMITTER_COUNT - 1
        For $i = 0 To $STREET_SMOKE_TEXTURE_COUNT - 1
            If $g_ahStreetSmokeBitmaps[$iEmitter][$i] <> 0 Then
                _GDIPlus_BitmapDispose($g_ahStreetSmokeBitmaps[$iEmitter][$i])
                $g_ahStreetSmokeBitmaps[$iEmitter][$i] = 0
            EndIf
        Next
        $g_aiStreetSmokeTextureCount[$iEmitter] = 0
    Next
EndFunc

; ============================================================================
; Rendu
; ============================================================================

; Dessine les nuages actifs d'un emetteur (positions MONDE -> ecran ici pour
; suivre la camera). Chaque vehicule appelle cette fonction a sa place dans sa
; propre couche de dessin.
Func StreetSmoke_DrawToGraphics($hGraphics, $iEmitter)
    Local $iTexCount = $g_aiStreetSmokeTextureCount[$iEmitter]
    If $iTexCount = 0 Then
        Return
    EndIf

    Local $iBaseSize = Render_ScaledOffset($STREET_SMOKE_PUFF_SIZE)
    If $iBaseSize < 2 Then $iBaseSize = 2

    For $i = 0 To UBound($g_aStreetSmokePuffs) - 1
        If $g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_EMITTER] <> $iEmitter Then
            ContinueLoop
        EndIf

        Local $fT = $g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_AGE_MS] / $STREET_SMOKE_LIFE_MS
        If $fT < 0 Then
            $fT = 0
        ElseIf $fT > 1 Then
            $fT = 1
        EndIf
        Local $fEaseIn = $fT * $fT

        Local $fWorldY = $g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_Y] - ($STREET_SMOKE_RISE_PX * $fEaseIn)
        Local $iScreenX = Render_WorldToScreenX($g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_X])
        Local $iScreenY = Render_WorldToScreenY($fWorldY)

        Local $fVis = 1 - $fEaseIn
        If $fVis <= 0 Then
            ContinueLoop
        EndIf

        Local $iVariant = Mod($g_aStreetSmokePuffs[$i][$STREET_SMOKE_PUFF_VARIANT], $iTexCount)
        Local $hBmp = $g_ahStreetSmokeBitmaps[$iEmitter][$iVariant]
        Local $iDstX = $iScreenX - Int($iBaseSize / 2)
        Local $iDstY = $iScreenY - Int($iBaseSize / 2)

        ; Chemin rapide a pleine opacite : pas de matrice de couleur, qui coute
        ; environ 0,2 ms par draw (issue #565).
        If $fVis >= 0.995 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBmp, $iDstX, $iDstY, $iBaseSize, $iBaseSize)
        Else
            ; Handle partage (issue #737), ne pas disposer.
            Local $hAttr = Render_ApplyFadeImageAttributes($fVis)
            If $hAttr <> 0 Then
                _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBmp, 0, 0, $STREET_SMOKE_TEXTURE_SIZE, $STREET_SMOKE_TEXTURE_SIZE, $iDstX, $iDstY, $iBaseSize, $iBaseSize, $hAttr)
            Else
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBmp, $iDstX, $iDstY, $iBaseSize, $iBaseSize)
            EndIf
        EndIf
    Next
EndFunc

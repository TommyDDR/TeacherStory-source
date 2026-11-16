#include-once

; Assistant etranger (issue #686) : acteur immobile pose sur le node
; SCHOOL_PATH_NODE_FOREIN_ASSISTANT, avec ses propres sprites
; (assets/images/assistants_etrangers). Chaque image contient 2 frames cote a
; cote : idle (0) et tete legerement tournee a droite (1).
;
; Cycle d'idle : toutes les 15 a 25 s, la tete tourne pendant 1 s puis revient.
;
; Invocation (skill « Assistant étranger », mis en scene par SkillCast) :
;   1. 20 traits blancs apparaissent en cercle a 40 px du centre du node, leur
;      apparition etalee sur 1000 ms, avec le SFX powerUp ;
;   2. chaque trait converge vers le centre puis disparait ;
;   3. a l'arrivee du dernier : 15 nuages de fumee repartis dans une ellipse de
;      10 px de large / 20 px de haut, SFX explosion, et l'assistant apparait
;      instantanement derriere les nuages (les particules sont dessinees apres
;      le monde, donc devant lui).
;
; Le variant tire au sort est persiste (colonnes foreign_assistant_* de la table
; teacher) pour etre restaure au rechargement de la partie.
;
; Tailles en px MONDE, mises a l'echelle au rendu via Render_ScaledOffset/Size.

;--- Constantes -------------------------------------------------------------

Global Const $FOREIGN_ASSISTANT_VARIANT_COUNT = 3

; Idle : tour de tete periodique.
Global Const $FOREIGN_ASSISTANT_HEAD_TURN_MIN_MS = 15000
Global Const $FOREIGN_ASSISTANT_HEAD_TURN_MAX_MS = 25000
Global Const $FOREIGN_ASSISTANT_HEAD_TURN_HOLD_MS = 1000

; Traits d'invocation (memes proportions que les traits de gain d'XP).
Global Const $FOREIGN_ASSISTANT_TRAIT_COUNT = 20
Global Const $FOREIGN_ASSISTANT_TRAIT_SPAWN_RADIUS = 40   ; px monde
Global Const $FOREIGN_ASSISTANT_TRAIT_SPAWN_SPREAD_MS = 1000
Global Const $FOREIGN_ASSISTANT_TRAIT_TRAVEL_MS = 700
Global Const $FOREIGN_ASSISTANT_TRAIT_LEN_MIN = 1         ; px monde
Global Const $FOREIGN_ASSISTANT_TRAIT_LEN_MAX = 7         ; px monde
Global Const $FOREIGN_ASSISTANT_TRAIT_WIDTH = 1           ; px monde
Global Const $FOREIGN_ASSISTANT_TRAIT_GLOW = 1            ; px monde, halo de part et d'autre
Global Const $FOREIGN_ASSISTANT_TRAIT_GLOW_ALPHA = 0.3    ; halo semi-transparent
Global Const $FOREIGN_ASSISTANT_TRAIT_FADE_IN_RATIO = 0.2 ; apparition en fondu sur le debut du vol
Global Const $FOREIGN_ASSISTANT_TRAIT_RGB = 0xFFFFFF

; Nuages de fumee de l'apparition : repartis dans une ellipse centree sur le
; buste de l'assistant.
Global Const $FOREIGN_ASSISTANT_SMOKE_COUNT = 15
Global Const $FOREIGN_ASSISTANT_SMOKE_ELLIPSE_WIDTH = 10  ; px monde
Global Const $FOREIGN_ASSISTANT_SMOKE_ELLIPSE_HEIGHT = 20 ; px monde

Global Const $FOREIGN_ASSISTANT_TRAIT_SFX = "assets/sounds/sfx/86__SFX_powerUp05.wav"
Global Const $FOREIGN_ASSISTANT_SMOKE_SFX = "assets/sounds/sfx/24__SFX_explosion01.wav"

; Defaite : au KO, la fumee (identique a l'apparition) masque la disparition de
; l'assistant, puis des etincelles rouges surgissent aussitot a l'emplacement de
; sa tete, avec la trajectoire des etincelles bleues d'un jet d'eponge
; (Particles_SpawnBurst).
Global Const $FOREIGN_ASSISTANT_DEFEAT_SPARK_DELAY_MS = 0
Global Const $FOREIGN_ASSISTANT_DEFEAT_SPARK_COLOR = 0xA0FF5050

;--- Etat -------------------------------------------------------------------

; Frame affichee : 0 = idle, 1 = tete tournee.
Global $g_iForeignAssistantFrame = 0
; Temps restant avant le prochain tour de tete (ms). 0 = a (re)tirer.
Global $g_fForeignAssistantNextTurnMs = 0
; Temps restant de maintien de la tete tournee (ms). 0 = idle.
Global $g_fForeignAssistantTurnHoldMs = 0

; Invocation en cours : ms ecoulees depuis le depart des traits (-1 = inactive).
Global $g_fForeignAssistantSummonMs = -1
; Duree totale de la sequence = apparition du dernier trait + son temps de vol.
Global $g_fForeignAssistantSummonTotalMs = 0
; Assistant a reveler a la fin de la sequence.
Global $g_iForeignAssistantPendingVariant = -1
Global $g_iForeignAssistantPendingHp = 0
Global $g_bForeignAssistantPendingReplacing = False
; Traits en vol : [angle, delai d'apparition (ms), longueur (px monde)].
Global $g_aForeignAssistantTraits[0][3]

; Defaite en cours : ms ecoulees depuis le KO (-1 = inactive), + position monde
; de la tete capturee au moment du KO (le variant est efface juste apres).
Global $g_fForeignAssistantDefeatSparkMs = -1
Global $g_fForeignAssistantDefeatHeadWorldX = 0
Global $g_fForeignAssistantDefeatHeadWorldY = 0

;--- Assets -----------------------------------------------------------------

Func ForeignAssistant_GetAssetByVariant($iVariant)
    Local $aAssets[$FOREIGN_ASSISTANT_VARIANT_COUNT] = [$ASSET_FOREIGN_ASSIST_EASTWOOD, $ASSET_FOREIGN_ASSIST_GENERAL, $ASSET_FOREIGN_ASSIST_SAMURAI]
    If $iVariant < 0 Or $iVariant >= UBound($aAssets) Then
        Return -1
    EndIf
    Return $aAssets[$iVariant]
EndFunc

; Asset courant de l'assistant present en classe (-1 si aucun / asset absent).
Func ForeignAssistant_GetCurrentAsset()
    Local $iAsset = ForeignAssistant_GetAssetByVariant(Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT]))
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Then
        Return -1
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return -1
    EndIf
    Return $iAsset
EndFunc

; Dimensions d'UNE frame (l'image contient 2 frames cote a cote).
Func ForeignAssistant_GetFrameSize($iAsset, ByRef $iFrameWidth, ByRef $iFrameHeight)
    $iFrameWidth = 0
    $iFrameHeight = 0
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Then
        Return False
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf
    Local $iImageWidth = _GDIPlus_ImageGetWidth($g_aAssets[$iAsset])
    Local $iImageHeight = _GDIPlus_ImageGetHeight($g_aAssets[$iAsset])
    If $iImageWidth <= 1 Or $iImageHeight <= 0 Then
        Return False
    EndIf
    $iFrameWidth = Int($iImageWidth / 2)
    $iFrameHeight = $iImageHeight
    Return ($iFrameWidth > 0)
EndFunc

;--- Position ---------------------------------------------------------------

Func ForeignAssistant_GetWorldX()
    Return ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FOREIN_ASSISTANT)
EndFunc

Func ForeignAssistant_GetWorldY()
    Return ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FOREIN_ASSISTANT)
EndFunc

; Cle de profondeur : meme convention que James (pieds + 4).
Func ForeignAssistant_GetDepthY()
    Return ForeignAssistant_GetWorldY() + 4
EndFunc

; Origine ecran du sprite : centre horizontalement sur le node, pieds sur le node.
Func ForeignAssistant_ComputeSpriteOrigin($iAsset, ByRef $iDstX, ByRef $iDstY, ByRef $iDstWidth, ByRef $iDstHeight)
    $iDstX = 0
    $iDstY = 0
    $iDstWidth = 0
    $iDstHeight = 0

    Local $iFrameWidth = 0, $iFrameHeight = 0
    If Not ForeignAssistant_GetFrameSize($iAsset, $iFrameWidth, $iFrameHeight) Then
        Return False
    EndIf

    $iDstWidth = Render_ScaledSize($iFrameWidth)
    $iDstHeight = Render_ScaledSize($iFrameHeight)
    $iDstX = Render_WorldToScreenX(ForeignAssistant_GetWorldX()) - Int($iDstWidth / 2)
    $iDstY = Render_WorldToScreenY(ForeignAssistant_GetWorldY()) - $iDstHeight
    Return True
EndFunc

; Point d'ancrage ecran (haut-centre) : origine des textes flottants « -X »
; semes quand l'assistant absorbe des degats. Garde uniquement sur la validite
; de l'asset (et non ForeignAssistant_IsVisible) afin qu'un coup fatal, qui
; amene les HP a 0 avant le reset, puisse encore semer son texte.
Func Teacher_GetForeignAssistantAnchorScreenPoint(ByRef $iX, ByRef $iY)
    Local $iAsset = ForeignAssistant_GetCurrentAsset()
    Local $iDstX = 0, $iDstY = 0, $iDstWidth = 0, $iDstHeight = 0
    If Not ForeignAssistant_ComputeSpriteOrigin($iAsset, $iDstX, $iDstY, $iDstWidth, $iDstHeight) Then
        Return False
    EndIf

    $iX = $iDstX + Int($iDstWidth / 2) - Render_ScaledOffset(8)
    $iY = $iDstY - Render_ScaledOffset(8)
    Return True
EndFunc

;--- Cycle d'idle -----------------------------------------------------------

Func ForeignAssistant_IsVisible()
    Return (Scene_IsSchool() And Scene_HasForeignAssistant() And ForeignAssistant_GetCurrentAsset() >= 0)
EndFunc

; Remet l'assistant en idle : appele par Scene_ResetForeignAssistant (KO, sortie
; de cours) et a chaque nouvelle apparition.
Func ForeignAssistant_ResetIdle()
    $g_iForeignAssistantFrame = 0
    $g_fForeignAssistantTurnHoldMs = 0
    $g_fForeignAssistantNextTurnMs = Random($FOREIGN_ASSISTANT_HEAD_TURN_MIN_MS, $FOREIGN_ASSISTANT_HEAD_TURN_MAX_MS, 1)
EndFunc

Func ForeignAssistant_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $fDeltaMs <= 0 Then
        Return
    EndIf

    ForeignAssistant_UpdateSummon($fDeltaMs)
    ForeignAssistant_UpdateDefeat($fDeltaMs)

    If Not ForeignAssistant_IsVisible() Then
        Return
    EndIf

    ; Etat non arme (partie chargee, invocation restauree) : premier tirage ici.
    If $g_fForeignAssistantNextTurnMs <= 0 And $g_fForeignAssistantTurnHoldMs <= 0 Then
        ForeignAssistant_ResetIdle()
        Return
    EndIf

    If $g_fForeignAssistantTurnHoldMs > 0 Then
        $g_fForeignAssistantTurnHoldMs -= $fDeltaMs
        If $g_fForeignAssistantTurnHoldMs <= 0 Then
            $g_fForeignAssistantTurnHoldMs = 0
            $g_iForeignAssistantFrame = 0
            $g_fForeignAssistantNextTurnMs = Random($FOREIGN_ASSISTANT_HEAD_TURN_MIN_MS, $FOREIGN_ASSISTANT_HEAD_TURN_MAX_MS, 1)
        EndIf
        Return
    EndIf

    $g_fForeignAssistantNextTurnMs -= $fDeltaMs
    If $g_fForeignAssistantNextTurnMs <= 0 Then
        $g_fForeignAssistantNextTurnMs = 0
        $g_iForeignAssistantFrame = 1
        $g_fForeignAssistantTurnHoldMs = $FOREIGN_ASSISTANT_HEAD_TURN_HOLD_MS
    EndIf
EndFunc

;--- Invocation -------------------------------------------------------------

Func ForeignAssistant_IsSummonVfxActive()
    Return ($g_fForeignAssistantSummonMs >= 0)
EndFunc

; Arme la sequence d'invocation : les traits partent immediatement, l'assistant
; ($iVariant / $iHpMax) n'apparait qu'a l'arrivee du dernier trait.
Func ForeignAssistant_StartSummon($iVariant, $iHpMax, $bReplacing)
    $g_iForeignAssistantPendingVariant = Int($iVariant)
    $g_iForeignAssistantPendingHp = Int($iHpMax)
    $g_bForeignAssistantPendingReplacing = $bReplacing
    $g_fForeignAssistantSummonMs = 0

    Local $iCount = $FOREIGN_ASSISTANT_TRAIT_COUNT
    ReDim $g_aForeignAssistantTraits[$iCount][3]
    Local $fLastSpawnMs = 0
    For $i = 0 To $iCount - 1
        ; Position ET instant d'apparition tires au hasard : les traits surgissent
        ; en desordre sur le cercle, sans cadence reguliere.
        $g_aForeignAssistantTraits[$i][0] = Random(0, 6.28318530718)
        Local $fSpawnMs = Random(0, $FOREIGN_ASSISTANT_TRAIT_SPAWN_SPREAD_MS)
        If $fSpawnMs > $fLastSpawnMs Then
            $fLastSpawnMs = $fSpawnMs
        EndIf
        $g_aForeignAssistantTraits[$i][1] = $fSpawnMs
        $g_aForeignAssistantTraits[$i][2] = Random($FOREIGN_ASSISTANT_TRAIT_LEN_MIN, $FOREIGN_ASSISTANT_TRAIT_LEN_MAX)
    Next
    ; L'assistant apparait a l'arrivee au centre du DERNIER trait parti.
    $g_fForeignAssistantSummonTotalMs = $fLastSpawnMs + $FOREIGN_ASSISTANT_TRAIT_TRAVEL_MS

    Sound_PlaySfx($FOREIGN_ASSISTANT_TRAIT_SFX)
EndFunc

Func ForeignAssistant_CancelSummon()
    $g_fForeignAssistantSummonMs = -1
    $g_fForeignAssistantSummonTotalMs = 0
    $g_iForeignAssistantPendingVariant = -1
    $g_iForeignAssistantPendingHp = 0
    $g_bForeignAssistantPendingReplacing = False
    Local $aEmpty[0][3]
    $g_aForeignAssistantTraits = $aEmpty
EndFunc

Func ForeignAssistant_UpdateSummon($fDeltaMs)
    If Not ForeignAssistant_IsSummonVfxActive() Then
        Return
    EndIf

    ; Changement de scene en cours de sequence : on solde sans reveler.
    If Not Scene_IsSchool() Then
        ForeignAssistant_CancelSummon()
        Return
    EndIf

    $g_fForeignAssistantSummonMs += $fDeltaMs
    If $g_fForeignAssistantSummonMs < $g_fForeignAssistantSummonTotalMs Then
        Return
    EndIf

    ForeignAssistant_Reveal()
EndFunc

; Arrivee du dernier trait : fumee + apparition instantanee de l'assistant.
Func ForeignAssistant_Reveal()
    Local $iVariant = Int($g_iForeignAssistantPendingVariant)
    Local $iHpMax = Int($g_iForeignAssistantPendingHp)
    Local $bReplacing = $g_bForeignAssistantPendingReplacing
    ForeignAssistant_CancelSummon()

    If $iVariant < 0 Or $iHpMax <= 0 Then
        Return
    EndIf

    $g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT] = $iVariant
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = $iHpMax
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] = $iHpMax
    ForeignAssistant_ResetIdle()
    ForeignAssistant_SpawnSmoke()

    If $bReplacing Then
        Teacher_ShowFloatingText("RELEVE", $FOREIGN_ASSISTANT_SUMMON_TEXT_COLOR)
    Else
        Teacher_ShowFloatingText("ASSISTANT", $FOREIGN_ASSISTANT_SUMMON_TEXT_COLOR)
    EndIf
EndFunc

; Nuages de fumee de l'apparition : meme systeme que la fumee du passage en
; pyjama ($PARTICLE_TYPE_SMOKE + textures pre-cuites), mais repartis dans une
; ellipse couvrant le buste de l'assistant et avec le SFX d'explosion.
Func ForeignAssistant_SpawnSmoke()
    Local $iCount = $FOREIGN_ASSISTANT_SMOKE_COUNT
    If $iCount < 1 Then Return

    Local $iAsset = ForeignAssistant_GetCurrentAsset()
    Local $iDstX = 0, $iDstY = 0, $iDstWidth = 0, $iDstHeight = 0
    If Not ForeignAssistant_ComputeSpriteOrigin($iAsset, $iDstX, $iDstY, $iDstWidth, $iDstHeight) Then
        Return
    EndIf
    Local $iCenterX = $iDstX + Int($iDstWidth / 2)
    Local $iCenterY = $iDstY + Int($iDstHeight / 2)

    Sound_PlaySfx($FOREIGN_ASSISTANT_SMOKE_SFX)
    Smoke_EnsurePuffBitmaps()

    Local $iBase = UBound($g_aParticles)
    ReDim $g_aParticles[$iBase + $iCount][13]

    Local $fLifeMinS = $JAMES_PYJAMA_SMOKE_LIFE_MIN_MS / 1000
    Local $fLifeRangeS = ($JAMES_PYJAMA_SMOKE_LIFE_MAX_MS - $JAMES_PYJAMA_SMOKE_LIFE_MIN_MS) / 1000
    Local $iSpeedMin = Render_ScaledOffset($JAMES_PYJAMA_SMOKE_SPEED_MIN)
    Local $iSpeedRange = Render_ScaledOffset($JAMES_PYJAMA_SMOKE_SPEED_MAX - $JAMES_PYJAMA_SMOKE_SPEED_MIN)
    Local $iBaseSize = Render_ScaledOffset($JAMES_PYJAMA_SMOKE_SIZE)
    If $iBaseSize < 2 Then $iBaseSize = 2
    Local $fRadiusX = Render_ScaledOffset($FOREIGN_ASSISTANT_SMOKE_ELLIPSE_WIDTH) / 2
    Local $fRadiusY = Render_ScaledOffset($FOREIGN_ASSISTANT_SMOKE_ELLIPSE_HEIGHT) / 2

    For $i = 0 To $iCount - 1
        ; Point uniforme dans l'ellipse (racine sur le rayon = pas d'entassement
        ; au centre), direction d'ecartement = celle du point tire.
        Local $fAngle = Random(0, 6.28318530718)
        Local $fUnit = Sqrt(Random(0, 1))
        Local $fDirX = Cos($fAngle)
        Local $fDirY = Sin($fAngle)
        Local $fSpeed = $iSpeedMin + Random(0, $iSpeedRange)
        Local $fLife = $fLifeMinS + Random(0, $fLifeRangeS)

        $g_aParticles[$iBase + $i][0] = $iCenterX + ($fDirX * $fUnit * $fRadiusX)
        $g_aParticles[$iBase + $i][1] = $iCenterY + ($fDirY * $fUnit * $fRadiusY)
        $g_aParticles[$iBase + $i][2] = $fDirX * $fSpeed
        $g_aParticles[$iBase + $i][3] = $fDirY * $fSpeed
        $g_aParticles[$iBase + $i][4] = $fLife
        $g_aParticles[$iBase + $i][5] = $fLife
        $g_aParticles[$iBase + $i][6] = $iBaseSize + Render_ScaledOffset(Random(-1, 2, 1))
        $g_aParticles[$iBase + $i][7] = Particles_VarySmokeTint($COLOR_SMOKE_TINT_RGB, $JAMES_PYJAMA_SMOKE_COLOR_VARIATION)
        $g_aParticles[$iBase + $i][8] = Random(0, 6.28318530718)
        $g_aParticles[$iBase + $i][9] = $PARTICLE_TYPE_SMOKE
        $g_aParticles[$iBase + $i][10] = 0
        $g_aParticles[$iBase + $i][11] = 0
        $g_aParticles[$iBase + $i][12] = 0
    Next
EndFunc

;--- Defaite ----------------------------------------------------------------

; KO de l'assistant : nuages de fumee identiques a l'apparition (l'assistant est
; masque juste apres, par Scene_ResetForeignAssistant) puis, une fois la fumee
; dissipee, etincelles rouges a la tete. A appeler AVANT le reset (SpawnSmoke lit
; le variant courant, et on capture ici la position tete pour l'apres-reset).
Func ForeignAssistant_PlayDefeat()
    Local $iAsset = ForeignAssistant_GetCurrentAsset()
    Local $iFrameWidth = 0, $iFrameHeight = 0
    If ForeignAssistant_GetFrameSize($iAsset, $iFrameWidth, $iFrameHeight) Then
        ; Tete = haut du sprite (pieds sur le node, sprite haut de $iFrameHeight).
        $g_fForeignAssistantDefeatHeadWorldX = ForeignAssistant_GetWorldX()
        $g_fForeignAssistantDefeatHeadWorldY = ForeignAssistant_GetWorldY() - $iFrameHeight
        $g_fForeignAssistantDefeatSparkMs = 0
    EndIf
    ForeignAssistant_SpawnSmoke()
EndFunc

Func ForeignAssistant_UpdateDefeat($fDeltaMs)
    If $g_fForeignAssistantDefeatSparkMs < 0 Then
        Return
    EndIf
    ; Changement de scene avant l'echeance : on abandonne les etincelles.
    If Not Scene_IsSchool() Then
        $g_fForeignAssistantDefeatSparkMs = -1
        Return
    EndIf

    $g_fForeignAssistantDefeatSparkMs += $fDeltaMs
    If $g_fForeignAssistantDefeatSparkMs < $FOREIGN_ASSISTANT_DEFEAT_SPARK_DELAY_MS Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($g_fForeignAssistantDefeatHeadWorldX)
    Local $iScreenY = Render_WorldToScreenY($g_fForeignAssistantDefeatHeadWorldY)
    Particles_SpawnBurst($iScreenX, $iScreenY, $FOREIGN_ASSISTANT_DEFEAT_SPARK_COLOR)
    $g_fForeignAssistantDefeatSparkMs = -1
EndFunc

;--- Rendu ------------------------------------------------------------------

; Acteur trie en profondeur avec James / les eleves marcheurs (RenderStudents).
; Offsets de l'ombre generique de l'assistant etranger (issue #690), par rapport
; a son point de pieds (WorldX/Y = centre horizontal, sol vertical).
Global Const $FOREIGN_ASSISTANT_OMBRE_OFFSET_X = 0
Global Const $FOREIGN_ASSISTANT_OMBRE_OFFSET_Y = 0

Func ForeignAssistant_Draw()
    If Not ForeignAssistant_IsVisible() Then
        Return
    EndIf

    Local $iAsset = ForeignAssistant_GetCurrentAsset()
    Local $iFrameWidth = 0, $iFrameHeight = 0
    If Not ForeignAssistant_GetFrameSize($iAsset, $iFrameWidth, $iFrameHeight) Then
        Return
    EndIf
    Local $iDstX = 0, $iDstY = 0, $iDstWidth = 0, $iDstHeight = 0
    If Not ForeignAssistant_ComputeSpriteOrigin($iAsset, $iDstX, $iDstY, $iDstWidth, $iDstHeight) Then
        Return
    EndIf

    ; Ombre au sol (issue #690), sous les pieds de l'assistant.
    Render_DrawCharacterShadow($g_tEngine[$ENGINE_LOGICAL_GFX], _
            Render_WorldToScreenX(ForeignAssistant_GetWorldX()) + Render_ScaledOffset($FOREIGN_ASSISTANT_OMBRE_OFFSET_X), _
            Render_WorldToScreenY(ForeignAssistant_GetWorldY()) + Render_ScaledOffset($FOREIGN_ASSISTANT_OMBRE_OFFSET_Y))

    Local $iFrame = $g_iForeignAssistantFrame
    If $iFrame < 0 Or $iFrame > 1 Then
        $iFrame = 0
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], _
            $iFrame * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, _
            $iDstX, $iDstY, $iDstWidth, $iDstHeight)
EndFunc

; Traits d'invocation : dessines apres le monde (comme les traits de gain d'XP),
; coeur opaque + halo semi-transparent.
Func ForeignAssistant_DrawSummonVfx()
    If Not ForeignAssistant_IsSummonVfxActive() Then
        Return
    EndIf
    Local $iCount = UBound($g_aForeignAssistantTraits)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iCenterX = Render_WorldToScreenX(ForeignAssistant_GetWorldX())
    Local $iCenterY = Render_WorldToScreenY(ForeignAssistant_GetWorldY())
    ; Traits centres sur le buste de l'assistant a venir, pas sur ses pieds.
    Local $iAsset = ForeignAssistant_GetAssetByVariant(Int($g_iForeignAssistantPendingVariant))
    Local $iFrameWidth = 0, $iFrameHeight = 0
    If ForeignAssistant_GetFrameSize($iAsset, $iFrameWidth, $iFrameHeight) Then
        $iCenterY -= Int(Render_ScaledSize($iFrameHeight) / 2)
    EndIf

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iRgb = $FOREIGN_ASSISTANT_TRAIT_RGB
    Local $iGlowWidth = Render_ScaledSize($FOREIGN_ASSISTANT_TRAIT_WIDTH + ($FOREIGN_ASSISTANT_TRAIT_GLOW * 2))
    Local $iCoreWidth = Render_ScaledSize($FOREIGN_ASSISTANT_TRAIT_WIDTH)

    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_fForeignAssistantSummonMs - $g_aForeignAssistantTraits[$i][1]
        If $fElapsed < 0 Or $fElapsed >= $FOREIGN_ASSISTANT_TRAIT_TRAVEL_MS Then
            ContinueLoop
        EndIf

        Local $fRatio = $fElapsed / $FOREIGN_ASSISTANT_TRAIT_TRAVEL_MS
        Local $fEased = 1 - ((1 - $fRatio) * (1 - $fRatio))   ; ease-out quadratique
        Local $fRadiusWorld = $FOREIGN_ASSISTANT_TRAIT_SPAWN_RADIUS * (1 - $fEased)
        Local $fAlpha = 1
        If $fRatio < $FOREIGN_ASSISTANT_TRAIT_FADE_IN_RATIO Then
            $fAlpha = $fRatio / $FOREIGN_ASSISTANT_TRAIT_FADE_IN_RATIO
        EndIf

        Local $fAngle = $g_aForeignAssistantTraits[$i][0]
        Local $fDirX = Cos($fAngle)
        Local $fDirY = Sin($fAngle)
        Local $fRadiusScreen = $fRadiusWorld * $WORLD_RENDER_SCALE
        Local $fPosX = $iCenterX + ($fDirX * $fRadiusScreen)
        Local $fPosY = $iCenterY + ($fDirY * $fRadiusScreen)
        Local $fHalfLen = ($g_aForeignAssistantTraits[$i][2] * $WORLD_RENDER_SCALE) / 2
        Local $iX1 = Int($fPosX - ($fDirX * $fHalfLen))
        Local $iY1 = Int($fPosY - ($fDirY * $fHalfLen))
        Local $iX2 = Int($fPosX + ($fDirX * $fHalfLen))
        Local $iY2 = Int($fPosY + ($fDirY * $fHalfLen))

        Local $hGlowPen = _GDIPlus_PenCreate(BitOR(BitShift(Int(255 * $fAlpha * $FOREIGN_ASSISTANT_TRAIT_GLOW_ALPHA), -24), $iRgb), $iGlowWidth)
        _GDIPlus_GraphicsDrawLine($hGfx, $iX1, $iY1, $iX2, $iY2, $hGlowPen)
        _GDIPlus_PenDispose($hGlowPen)

        Local $hCorePen = _GDIPlus_PenCreate(BitOR(BitShift(Int(255 * $fAlpha), -24), $iRgb), $iCoreWidth)
        _GDIPlus_GraphicsDrawLine($hGfx, $iX1, $iY1, $iX2, $iY2, $hCorePen)
        _GDIPlus_PenDispose($hCorePen)
    Next
EndFunc

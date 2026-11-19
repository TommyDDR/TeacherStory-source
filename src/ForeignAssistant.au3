#include-once

; Assistant etranger (issue #686) : acteur immobile pose sur le node
; NAV_SPOT_FOREIGN_ASSISTANT, avec ses propres sprites
; (assets/images/assistants_etrangers). Chaque image contient 2 frames cote a
; cote : idle (0) et tete legerement tournee a droite (1).
;
; Cycle d'idle : toutes les 15 a 25 s, la tete tourne pendant 1 s puis revient.
;
; Invocation, coups recus et defaite : mis en scene comme dans l'original
; (Manager.hx l. 7485 et l. 5039, issue #1138) par des partitions
; (SceneScoreBook_ForeignAssistant*). Ce module ne garde que l'acteur : son
; apparition, que la partition d'invocation declenche (ForeignAssistant_Reveal),
; son saut (assistant.jump), et sa silhouette maintenue apres le KO jusqu'a ce
; que la partition de defaite la fasse disparaitre (assistant.destroy).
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

; Filet de l'invocation : l'assistant apparait de lui-meme si la partition qui
; devait le reveler n'a pas joue (cinematique soldee a la fermeture du jeu).
Global Const $FOREIGN_ASSISTANT_REVEAL_TIMEOUT_MS = 4000

;--- Etat -------------------------------------------------------------------

; Frame affichee : 0 = idle, 1 = tete tournee.
Global $g_iForeignAssistantFrame = 0
; Temps restant avant le prochain tour de tete (ms). 0 = a (re)tirer.
Global $g_fForeignAssistantNextTurnMs = 0
; Temps restant de maintien de la tete tournee (ms). 0 = idle.
Global $g_fForeignAssistantTurnHoldMs = 0

; Invocation en attente de sa revelation : ms ecoulees (-1 = aucune), et
; l'assistant a reveler.
Global $g_fForeignAssistantSummonMs = -1
Global $g_iForeignAssistantPendingVariant = -1
Global $g_iForeignAssistantPendingHp = 0

; Silhouette d'un assistant vaincu, tenue jusqu'a sa disparition dans la partition
; de defaite (-1 = aucune).
Global $g_iForeignAssistantGhostVariant = -1
; Dernier assistant vaincu : sa place sert encore aux effets de sa disparition.
Global $g_iForeignAssistantLastVariant = -1

; Saut (assistant.jump) : horloge, duree et hauteur.
Global $g_fForeignAssistantHopMs = 0
Global $g_iForeignAssistantHopDur = 0
Global $g_fForeignAssistantHopPeak = 0

;--- Assets -----------------------------------------------------------------

Func ForeignAssistant_GetAssetByVariant($iVariant)
    Local $aAssets[$FOREIGN_ASSISTANT_VARIANT_COUNT] = [$ASSET_FOREIGN_ASSIST_EASTWOOD, $ASSET_FOREIGN_ASSIST_GENERAL, $ASSET_FOREIGN_ASSIST_SAMURAI]
    If $iVariant < 0 Or $iVariant >= UBound($aAssets) Then
        Return -1
    EndIf
    Return $aAssets[$iVariant]
EndFunc

; Variant montre : l'assistant present, ou la silhouette d'un assistant vaincu
; dont la partition de defaite n'a pas encore joue la disparition.
Func ForeignAssistant_GetDisplayVariant()
    If Scene_HasForeignAssistant() Then Return Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT])
    Return $g_iForeignAssistantGhostVariant
EndFunc

; Asset courant de l'assistant montre en classe (-1 si aucun / asset absent).
Func ForeignAssistant_GetCurrentAsset()
    Local $iAsset = ForeignAssistant_GetAssetByVariant(ForeignAssistant_GetDisplayVariant())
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
    Return NavClass_SpotFeetX($NAV_SPOT_FOREIGN_ASSISTANT)
EndFunc

Func ForeignAssistant_GetWorldY()
    Return NavClass_SpotFeetY($NAV_SPOT_FOREIGN_ASSISTANT)
EndFunc

; Cle de profondeur : meme convention que James (pieds + 4).
Func ForeignAssistant_GetDepthY()
    Return ForeignAssistant_GetWorldY() + 4
EndFunc

; Hauteur du saut en cours, en unites monde (negative : vers le haut).
Func ForeignAssistant_GetHopOffsetY()
    If $g_iForeignAssistantHopDur <= 0 Or $g_fForeignAssistantHopMs >= $g_iForeignAssistantHopDur Then Return 0
    Return SkillHop_OffsetY($g_fForeignAssistantHopMs / $g_iForeignAssistantHopDur, $g_fForeignAssistantHopPeak, 1)
EndFunc

; Pieds montres de l'assistant (en l'air pendant un saut) et hauteur de son
; sprite, en coordonnees monde : le point d'ou partent ses effets (issue #1138).
; Un assistant invoque mais pas encore revele a deja sa place : la charge de son
; invocation converge sur lui.
Func ForeignAssistant_GetDisplayFeet(ByRef $iX, ByRef $iY, ByRef $iHeight)
    ; Un assistant qui vient de disparaitre aussi : les effets que sa defaite
    ; pose apres son assistant.destroy() partent encore de sa place.
    Local $iAsset = ForeignAssistant_GetCurrentAsset()
    If $iAsset < 0 And ForeignAssistant_IsSummonVfxActive() Then
        $iAsset = ForeignAssistant_GetAssetByVariant($g_iForeignAssistantPendingVariant)
    EndIf
    If $iAsset < 0 Then $iAsset = ForeignAssistant_GetAssetByVariant($g_iForeignAssistantLastVariant)
    Local $iFrameWidth = 0, $iFrameHeight = 0
    If Not ForeignAssistant_GetFrameSize($iAsset, $iFrameWidth, $iFrameHeight) Then Return False
    $iX = ForeignAssistant_GetWorldX()
    $iY = ForeignAssistant_GetWorldY() + ForeignAssistant_GetHopOffsetY()
    $iHeight = $iFrameHeight
    Return True
EndFunc

; Origine ecran du sprite : centre horizontalement sur le node, pieds sur le node
; (souleves pendant un saut).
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
    $iDstY = Render_WorldToScreenY(ForeignAssistant_GetWorldY() + ForeignAssistant_GetHopOffsetY()) - $iDstHeight
    Return True
EndFunc

; Point d'ancrage ecran (haut-centre) : origine des textes flottants « -X »
; semes quand l'assistant absorbe des degats.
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
    Return (Scene_IsSchool() And ForeignAssistant_GetCurrentAsset() >= 0)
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
    If $g_fForeignAssistantHopMs < $g_iForeignAssistantHopDur Then $g_fForeignAssistantHopMs += $fDeltaMs
    ; Silhouette d'un vaincu : elle ne survit pas a la classe.
    If $g_iForeignAssistantGhostVariant >= 0 And Not Scene_IsSchool() Then ForeignAssistant_EndGhost()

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

; Vrai tant que l'assistant invoque attend sa revelation.
Func ForeignAssistant_IsSummonVfxActive()
    Return ($g_fForeignAssistantSummonMs >= 0)
EndFunc

; Arme l'invocation : l'assistant ($iVariant / $iHpMax) reste invisible jusqu'a
; ce que la partition le revele, apres sa charge lavande. Un assistant deja
; present reste en place jusque-la, puis est remplace.
Func ForeignAssistant_StartSummon($iVariant, $iHpMax)
    $g_iForeignAssistantPendingVariant = Int($iVariant)
    $g_iForeignAssistantPendingHp = Int($iHpMax)
    $g_fForeignAssistantSummonMs = 0
EndFunc

Func ForeignAssistant_CancelSummon()
    $g_fForeignAssistantSummonMs = -1
    $g_iForeignAssistantPendingVariant = -1
    $g_iForeignAssistantPendingHp = 0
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
    If $g_fForeignAssistantSummonMs < $FOREIGN_ASSISTANT_REVEAL_TIMEOUT_MS Then
        Return
    EndIf

    ForeignAssistant_Reveal()
EndFunc

; assistant.fl_visible = true : l'assistant invoque apparait (dans la fumee
; lavande de la partition).
Func ForeignAssistant_Reveal()
    Local $iVariant = Int($g_iForeignAssistantPendingVariant)
    Local $iHpMax = Int($g_iForeignAssistantPendingHp)
    ForeignAssistant_CancelSummon()

    If $iVariant < 0 Or $iHpMax <= 0 Then
        Return
    EndIf

    ForeignAssistant_EndGhost()
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT] = $iVariant
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = $iHpMax
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] = $iHpMax
    ForeignAssistant_ResetIdle()
EndFunc

;--- Saut et defaite --------------------------------------------------------

; assistant.jump(n) : la courbe du saut des eleves. Deja en l'air, il ne repart
; pas.
Func ForeignAssistant_StartJump($fPower)
    If $g_fForeignAssistantHopMs < $g_iForeignAssistantHopDur Then Return
    $g_iForeignAssistantHopDur = SkillScoreUnits_JumpMs($fPower)
    $g_fForeignAssistantHopPeak = SkillScoreUnits_JumpPeak($fPower)
    $g_fForeignAssistantHopMs = 0
EndFunc

; KO : l'assistant n'absorbe plus rien, mais reste montre jusqu'a ce que la
; partition de defaite le fasse disparaitre. A appeler AVANT le reset de la scene
; (qui efface le variant).
Func ForeignAssistant_BeginGhost()
    $g_iForeignAssistantGhostVariant = Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT])
    $g_iForeignAssistantLastVariant = $g_iForeignAssistantGhostVariant
EndFunc

; assistant.destroy().
Func ForeignAssistant_EndGhost()
    $g_iForeignAssistantGhostVariant = -1
    $g_fForeignAssistantHopMs = 0
    $g_iForeignAssistantHopDur = 0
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

    ForeignAssistant_DrawAt($g_tEngine[$ENGINE_LOGICAL_GFX], ForeignAssistant_GetCurrentAsset(), ForeignAssistant_GetWorldX(), _
            ForeignAssistant_GetWorldY(), ForeignAssistant_GetHopOffsetY(), $g_iForeignAssistantFrame)
EndFunc

; Assistant $iAsset, pieds en ($fFeetX, $fFeetY) monde, souleve de $fHopY : image
; $iFrame (0 au repos, 1 tete tournee). Partage par la classe et le bestiaire du
; forum (issue #1266).
Func ForeignAssistant_DrawAt($hGraphics, $iAsset, $fFeetX, $fFeetY, $fHopY, $iFrame)
    Local $iFrameWidth = 0, $iFrameHeight = 0
    If Not ForeignAssistant_GetFrameSize($iAsset, $iFrameWidth, $iFrameHeight) Then
        Return
    EndIf
    Local $iDstWidth = Render_ScaledSize($iFrameWidth)
    Local $iDstHeight = Render_ScaledSize($iFrameHeight)
    Local $iDstX = Render_WorldToScreenX($fFeetX) - Int($iDstWidth / 2)
    Local $iDstY = Render_WorldToScreenY($fFeetY + $fHopY) - $iDstHeight

    ; Ombre au sol (issue #690), sous les pieds de l'assistant.
    Render_DrawCharacterShadow($hGraphics, _
            Render_WorldToScreenX($fFeetX) + Render_ScaledOffset($FOREIGN_ASSISTANT_OMBRE_OFFSET_X), _
            Render_WorldToScreenY($fFeetY) + Render_ScaledOffset($FOREIGN_ASSISTANT_OMBRE_OFFSET_Y))

    If $iFrame < 0 Or $iFrame > 1 Then
        $iFrame = 0
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], _
            $iFrame * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, _
            $iDstX, $iDstY, $iDstWidth, $iDstHeight)
EndFunc

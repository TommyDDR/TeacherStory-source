#include-once
#include <GDIPlus.au3>

; ============================================================================
; Vieux.au3 -- Animation d'ambiance d'un vieux monsieur qui traverse la rue
; (issue #680).
;
; Meme principe que le passant et son chien (PassantDog.au3, issue #662), le
; skateboarder (Skater.au3, issue #664), le voleur (Voleur.au3, issue #666) et
; le motard (Moto.au3, issue #676) : traversee en ligne droite le long de
; l'axe isometrique de la rue, du haut-droite vers le bas-gauche, sans arret,
; jusqu'a sortir entierement du cadre. Cadence d'apparition aleatoire : se
; repete toute la duree du cours, tant qu'on est en scene ecole.
;
; Contrairement au passant (corps fixe + feuille de pieds animee), c'est ici
; le corps entier (jambes + sac qui se balance) qui est anime sur une feuille
; de 3 frames ; la tete est un sprite unique, statique, pose par-dessus.
;
; Toutes les constantes de position ci-dessous sont volontairement isolees
; pour etre recalibrees a l'oeil sans toucher a la logique.
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : propre ligne, decalee de celles du passant (253) et du skateboarder (260)
; pour eviter que les acteurs de rue se superposent systematiquement.
Global Const $VIEUX_LINE_OFFSET_X = 21
Global Const $VIEUX_LINE_OFFSET_Y = 267

; Axe isometrique de la rue (identique aux autres acteurs) : k > 0 = vers le
; haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $VIEUX_AXIS_DX = 2
Global Const $VIEUX_AXIS_DY = -1

Global Const $VIEUX_K_SPAWN = $STREET_ACTOR_K_SPAWN                      ; k de depart, hors champ haut-droite
Global Const $VIEUX_TRAVEL_K_DISTANCE = $STREET_ACTOR_TRAVEL_K_DISTANCE   ; distance parcourue avant sortie
Global Const $VIEUX_K_DESPAWN = $VIEUX_K_SPAWN - $VIEUX_TRAVEL_K_DISTANCE ; k de fin, hors champ bas-gauche
Global Const $VIEUX_SPEED_K = Speed_ToAxisK($SPEED_WALK_SLOW)  ; pas de vieux monsieur

; --- Offsets des sprites, relatifs a la position courante sur l'axe (coin de
; reference = coin haut-gauche du sprite du corps) ----------------------------
Global Const $VIEUX_BODY_OFFSET_X = 1
Global Const $VIEUX_BODY_OFFSET_Y = 1

Global Const $VIEUX_OMBRE_OFFSET_X = 0
Global Const $VIEUX_OMBRE_OFFSET_Y = 14

; Tete : posee au-dessus du corps, relative au meme coin de reference.
Global Const $VIEUX_TETE_OFFSET_X = 1
Global Const $VIEUX_TETE_OFFSET_Y = -10

; --- Corps : bande de 3 sprites 14x15 (jambes + sac qui se balance), jouee en
; boucle -----------------------------------------------------------------
Global Const $VIEUX_BODY_FRAME_W = 14
Global Const $VIEUX_BODY_FRAME_H = 15
Global Const $VIEUX_BODY_FRAME_COUNT = 3
; Cadence propre au personnage : volontairement hors des cadences partagees
; ($WALK_FRAME_DEFAULT_MS / $WALK_FRAME_FAST_MS), sa lenteur est un trait du
; vieux monsieur (issue #990).
Global Const $VIEUX_BODY_FRAME_MS = 220
Global Const $VIEUX_BODY_SHEET_PATH = "assets/images/anim_events/vieux/vieux-walk.png"

; --- Etat runtime (rien de persiste) -----------------------------------------
; Etat de traversee et cadence d'apparition : table partagee des acteurs de rue
; (cf. StreetActorCommon.au3). Seul le cycle de marche reste propre au module.
Global $g_iVieuxBodyFrame = 0
Global $g_hVieuxBodyTimer = 0
Global $g_hVieuxBodySheet = 0

; ============================================================================
; Feuille de sprite du corps (chargement lazy + liberation enregistree)
; ============================================================================

Func Vieux_GetBodySheet()
    Return StreetActor_GetLazySheet($g_hVieuxBodySheet, $VIEUX_BODY_SHEET_PATH, "Vieux_Dispose")
EndFunc

Func Vieux_Dispose()
    If $g_hVieuxBodySheet <> 0 Then
        _GDIPlus_ImageDispose($g_hVieuxBodySheet)
        $g_hVieuxBodySheet = 0
    EndIf
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func Vieux_ConfigureStreetActor()
    StreetActor_Configure($STREET_ACTOR_VIEUX, $VIEUX_LINE_OFFSET_X, $VIEUX_LINE_OFFSET_Y, _
            $VIEUX_AXIS_DX, $VIEUX_AXIS_DY, $VIEUX_K_SPAWN, $VIEUX_K_DESPAWN, _
            $VIEUX_SPEED_K, -1, 0, 0, 0, $STREET_ACTOR_GROUP_PEDESTRIAN)
EndFunc

; Au depart : cycle de marche repris a la premiere frame.
Func Vieux_OnSpawn()
    $g_iVieuxBodyFrame = 0
    $g_hVieuxBodyTimer = TimerInit()
EndFunc

; Force un passage immediat (touche X), si aucun vieux n'est deja en cours.
Func Vieux_TriggerManualPass()
    StreetActor_TriggerManualPass($STREET_ACTOR_VIEUX, "Vieux_OnSpawn")
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Vieux_Update()
    StreetActor_UpdateLifecycle($STREET_ACTOR_VIEUX, "Vieux_OnSpawn", "Vieux_UpdateBodyFrame")
EndFunc

Func Vieux_UpdateBodyFrame()
    StreetActor_TickFrame($g_hVieuxBodyTimer, $g_iVieuxBodyFrame, $VIEUX_BODY_FRAME_MS, $VIEUX_BODY_FRAME_COUNT)
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; les autres acteurs de rue)
; ============================================================================

Func Vieux_DrawToGraphics($hGraphics)
    If Not StreetActor_IsActive($STREET_ACTOR_VIEUX) Then
        Return
    EndIf

    Local $fBaseX = 0, $fBaseY = 0
    StreetActor_GetPosition($STREET_ACTOR_VIEUX, $fBaseX, $fBaseY)
    Vieux_DrawAt($hGraphics, $fBaseX, $fBaseY, $g_iVieuxBodyFrame)
EndFunc

; Vieux monsieur a la position de reference ($fBaseX, $fBaseY), image $iFrame de sa
; marche. Partage par la rue et le bestiaire du forum (issue #1266).
Func Vieux_DrawAt($hGraphics, $fBaseX, $fBaseY, $iFrame)
    ; Ombre au sol (reutilise l'ombre generique du passant : aucun sprite
    ; dedie fourni pour le vieux).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PASSANT_OMBRE, $fBaseX + $VIEUX_OMBRE_OFFSET_X, $fBaseY + $VIEUX_OMBRE_OFFSET_Y)

    ; Corps (cycle de marche), puis tete statique par-dessus.
    Vieux_DrawBody($hGraphics, $fBaseX + $VIEUX_BODY_OFFSET_X, $fBaseY + $VIEUX_BODY_OFFSET_Y, $iFrame)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_VIEUX_TETE, $fBaseX + $VIEUX_TETE_OFFSET_X, $fBaseY + $VIEUX_TETE_OFFSET_Y)
EndFunc

Func Vieux_DrawBody($hGraphics, $fWorldX, $fWorldY, $iFrame)
    StreetActor_DrawSheetCell($hGraphics, Vieux_GetBodySheet(), $iFrame, _
            $VIEUX_BODY_FRAME_W, $VIEUX_BODY_FRAME_H, $fWorldX, $fWorldY)
EndFunc

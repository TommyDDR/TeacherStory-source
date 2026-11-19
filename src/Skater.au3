#include-once

; ============================================================================
; Skater.au3 -- Animation d'ambiance d'un skateboarder passant dans la rue
; (issue #664).
;
; Meme principe que le passant et son chien (PassantDog.au3, issue #662) et le
; bus (Bus.au3, issue #309) : traversee en ligne droite le long de l'axe
; isometrique de la rue, du haut-droite vers le bas-gauche, sans arret,
; jusqu'a sortir entierement du cadre. Cadence d'apparition aleatoire, se
; repete toute la duree du cours, tant qu'on est en scene ecole.
;
; Contrairement au passant, c'est un sprite unique et fixe (pas de feuille de
; pieds a animer). L'ombre suit une trajectoire strictement lineaire (aucun
; a-coup) ; seul le corps, dessine par-dessus, saute occasionnellement d'1 px
; (petit a-coup de planche).
;
; Le cycle de vie (cadence d'apparition, traversee, sortie de champ) est porte
; par la table partagee des acteurs de rue (StreetActorCommon.au3, issue #980).
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : propre ligne, legerement decalee de celle du passant (meme trottoir, pas
; beaucoup de marge) pour eviter que les deux se superposent systematiquement.
; Recalculee sur la salle reellement affichee au lieu d'etre figee sur la
; salle 3.
Global Const $SKATER_LINE_OFFSET_X = 21
Global Const $SKATER_LINE_OFFSET_Y = 260

; Axe isometrique de la rue (identique au passant et au bus) : k > 0 = vers le
; haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $SKATER_AXIS_DX = 2
Global Const $SKATER_AXIS_DY = -1

Global Const $SKATER_K_SPAWN = $STREET_ACTOR_K_SPAWN                      ; k de depart, hors champ haut-droite
Global Const $SKATER_TRAVEL_K_DISTANCE = $STREET_ACTOR_TRAVEL_K_DISTANCE  ; distance parcourue avant sortie
Global Const $SKATER_K_DESPAWN = $SKATER_K_SPAWN - $SKATER_TRAVEL_K_DISTANCE ; k de fin, hors champ bas-gauche
Global Const $SKATER_SPEED_K = Speed_ToAxisK($SPEED_SKATE)  ; plus rapide que le passant a pied

; --- Offsets des sprites, relatifs a la position courante sur l'axe (a
; recalibrer a l'oeil) -------------------------------------------------------
Global Const $SKATER_BODY_OFFSET_X = 0
Global Const $SKATER_BODY_OFFSET_Y = 0

Global Const $SKATER_OMBRE_OFFSET_X = 0
Global Const $SKATER_OMBRE_OFFSET_Y = 19

; --- Saut occasionnel du corps (planche qui accroche un pave, issue #664) ---
; A intervalles aleatoires, le corps saute de SKATER_HOP_HEIGHT_PX pendant
; SKATER_HOP_DURATION_MS puis retombe -- l'ombre, elle, ne bouge jamais.
Global Const $SKATER_HOP_HEIGHT_PX = 1
Global Const $SKATER_HOP_DURATION_MS = 100
Global Const $SKATER_HOP_MIN_MS = 250
Global Const $SKATER_HOP_MAX_MS = 750

; --- Etat runtime (rien de persiste) -----------------------------------------
; Etat de traversee et cadence d'apparition : table partagee des acteurs de rue
; (cf. StreetActorCommon.au3). Seul le saut du corps reste propre au module.
Global $g_hSkaterHopTimer = 0
Global $g_iSkaterHopDelayMs = 0
Global $g_hSkaterHopActiveTimer = 0

; ============================================================================
; Cycle de vie (delegue a la table des acteurs de rue)
; ============================================================================

Func Skater_ConfigureStreetActor()
    StreetActor_Configure($STREET_ACTOR_SKATER, $SKATER_LINE_OFFSET_X, $SKATER_LINE_OFFSET_Y, _
            $SKATER_AXIS_DX, $SKATER_AXIS_DY, $SKATER_K_SPAWN, $SKATER_K_DESPAWN, _
            $SKATER_SPEED_K)
EndFunc

; Au depart : aucun saut en cours, on tire le delai du premier.
Func Skater_OnSpawn()
    $g_hSkaterHopActiveTimer = 0
    Skater_ArmNextHop()
EndFunc

; Force un passage immediat (touche K), si aucun skateboarder n'est deja en cours.
Func Skater_TriggerManualPass()
    StreetActor_TriggerManualPass($STREET_ACTOR_SKATER, "Skater_OnSpawn")
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Skater_Update()
    StreetActor_UpdateLifecycle($STREET_ACTOR_SKATER, "Skater_OnSpawn", "Skater_UpdateHop")
EndFunc

; Tire le delai avant le prochain saut du corps.
Func Skater_ArmNextHop()
    StreetActor_ArmTimer($g_hSkaterHopTimer, $g_iSkaterHopDelayMs, $SKATER_HOP_MIN_MS, $SKATER_HOP_MAX_MS)
EndFunc

Func Skater_UpdateHop()
    StreetActor_UpdateHop($g_hSkaterHopTimer, $g_iSkaterHopDelayMs, $g_hSkaterHopActiveTimer, _
            $SKATER_HOP_DURATION_MS, $SKATER_HOP_MIN_MS, $SKATER_HOP_MAX_MS)
EndFunc

; Decalage vertical courant du corps du fait du saut (0 si pas en cours de saut).
Func Skater_GetHopOffsetY()
    Return StreetActor_GetHopOffsetY($g_hSkaterHopActiveTimer, $SKATER_HOP_HEIGHT_PX)
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; le bus et le passant, avant les entites de la classe)
; ============================================================================

Func Skater_DrawToGraphics($hGraphics)
    If Not StreetActor_IsActive($STREET_ACTOR_SKATER) Then
        Return
    EndIf

    ; Position de reference strictement lineaire (aucun saut) : c'est elle qui
    ; porte l'ombre au sol.
    Local $fBaseX = 0, $fBaseY = 0
    StreetActor_GetPosition($STREET_ACTOR_SKATER, $fBaseX, $fBaseY)
    Skater_DrawAt($hGraphics, $fBaseX, $fBaseY, Skater_GetHopOffsetY())
EndFunc

; Skateur a la position de reference ($fBaseX, $fBaseY), souleve de $fHopOffsetY.
; Partage par la rue et le bestiaire du forum (issue #1266).
Func Skater_DrawAt($hGraphics, $fBaseX, $fBaseY, $fHopOffsetY)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKATER_OMBRE, $fBaseX + $SKATER_OMBRE_OFFSET_X, $fBaseY + $SKATER_OMBRE_OFFSET_Y)

    ; Corps : meme trajectoire + saut occasionnel d'1 px, dessine par-dessus l'ombre.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKATER, $fBaseX + $SKATER_BODY_OFFSET_X, $fBaseY + $SKATER_BODY_OFFSET_Y + $fHopOffsetY)
EndFunc

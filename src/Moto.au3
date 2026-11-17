#include-once
#include <GDIPlus.au3>

; ============================================================================
; Moto.au3 -- Animation d'ambiance d'un motard qui traverse la rue (issue #676).
;
; Meme principe que le skateboarder (Skater.au3, issue #664) et le voleur
; (Voleur.au3, issue #666) : traversee en ligne droite le long de l'axe
; isometrique de la rue, du haut-droite vers le bas-gauche, sans arret,
; jusqu'a sortir entierement du cadre. Cadence d'apparition aleatoire, se
; repete toute la duree du cours, tant qu'on est en scene ecole.
;
; Deux sprites : le corps (moto.png, feuille de 2 frames jouee comme le saut
; du skateboarder -- a la frame 2, le sprite est affiche 1px plus haut) et les
; roues (moto_roues.png, ombre incluse), qui suivent la meme trajectoire
; lineaire mais sans le saut. Pendant le trajet, la moto laisse une trainee de
; petits nuages de fumee sombres a l'arriere, qui restent sur place une fois
; crees (montee courte + fondu, cf. StreetSmoke.au3, emetteur partage avec le
; scooter de James).
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : meme offset que les autres evenements de rue, mais recalcule sur la salle
; reellement affichee au lieu d'etre fige sur la salle 3.
Global Const $MOTO_LINE_OFFSET_X = 21
Global Const $MOTO_LINE_OFFSET_Y = 261

; Axe isometrique de la rue (identique au skateboarder, au voleur et au bus) :
; k > 0 = vers le haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $MOTO_AXIS_DX = 2
Global Const $MOTO_AXIS_DY = -1

; Point de sortie calcule par rapport au point d'entree (distance de trajet),
; et non comme une constante independante. Distance de trajet propre a la
; moto (plus courte que les autres, cf. $STREET_ACTOR_TRAVEL_K_DISTANCE).
Global Const $MOTO_K_SPAWN = $STREET_ACTOR_K_SPAWN ; k de depart, hors champ haut-droite
Global Const $MOTO_TRAVEL_K_DISTANCE = 150 ; distance parcourue avant sortie
Global Const $MOTO_K_DESPAWN = $MOTO_K_SPAWN - $MOTO_TRAVEL_K_DISTANCE
; Bike.hx (US #1166) : 0.2 case par image, montee en vitesse 0.03.
Global Const $MOTO_SPEED_K = Speed_ToAxisK(StreetRules_CasesPerFrameToPxPerSec($STREET_MOTO_SPEED))

; --- Cadence d'apparition (comme Skater / Voleur) ----------------------------
Global Const $MOTO_SPAWN_MIN_MS = $STREET_MOTO_CADENCE_MIN_S * 1000
Global Const $MOTO_SPAWN_MAX_MS = $STREET_MOTO_CADENCE_MAX_S * 1000

; --- Offsets des sprites, relatifs a la position courante sur l'axe (a
; recalibrer a l'oeil) -------------------------------------------------------
Global Const $MOTO_BODY_OFFSET_X = 0
Global Const $MOTO_BODY_OFFSET_Y = 0

Global Const $MOTO_ROUES_OFFSET_X = -5
Global Const $MOTO_ROUES_OFFSET_Y = 10

; --- Corps : feuille de 2 sprites 42x44, jouee comme le saut du skateboarder -
Global Const $MOTO_BODY_FRAME_W = 42
Global Const $MOTO_BODY_FRAME_H = 44

; A la frame 2 (index 1), le sprite est affiche $MOTO_HOP_HEIGHT_PX plus haut.
; Meme cadence que le hop du skateboarder (Skater.au3, issue #664).
Global Const $MOTO_HOP_HEIGHT_PX = 1
Global Const $MOTO_HOP_DURATION_MS = 100
Global Const $MOTO_HOP_MIN_MS = 250
Global Const $MOTO_HOP_MAX_MS = 750

; --- Fumee d'echappement (emetteur partage avec le scooter de James, cf.
; StreetSmoke.au3 : teinte, cadence et duree de vie y sont reglees). Seul le
; point d'emission (arriere de la moto), relatif a la position courante sur
; l'axe, reste ici -- a recalibrer a l'oeil.
Global Const $MOTO_SMOKE_EMIT_OFFSET_X = 34
Global Const $MOTO_SMOKE_EMIT_OFFSET_Y = 20

; --- Etat runtime (rien de persiste) -----------------------------------------
; Etat de traversee, cadence d'apparition et emission de fumee : table partagee
; des acteurs de rue (cf. StreetActorCommon.au3). Seul le saut reste ici.
Global $g_hMotoHopTimer = 0
Global $g_iMotoHopDelayMs = 0
Global $g_hMotoHopActiveTimer = 0

; ============================================================================
; Cycle de vie (delegue a la table des acteurs de rue)
; ============================================================================

Func Moto_ConfigureStreetActor()
    StreetActor_Configure($STREET_ACTOR_MOTO, $MOTO_LINE_OFFSET_X, $MOTO_LINE_OFFSET_Y, _
            $MOTO_AXIS_DX, $MOTO_AXIS_DY, $MOTO_K_SPAWN, $MOTO_K_DESPAWN, _
            $MOTO_SPEED_K, $MOTO_SPAWN_MIN_MS, $MOTO_SPAWN_MAX_MS, _
            $STREET_SMOKE_MOTO, $MOTO_SMOKE_EMIT_OFFSET_X, $MOTO_SMOKE_EMIT_OFFSET_Y, _
            $STREET_VEHICLE_ACCEL)
EndFunc

; Force un passage immediat (touche M), si aucune moto n'est deja en cours.
Func Moto_TriggerManualPass()
    StreetActor_TriggerManualPass($STREET_ACTOR_MOTO, "Moto_OnSpawn")
EndFunc

; Position de reference strictement lineaire (aucun saut) sur l'axe, a la
; position courante de la moto : c'est elle qui porte les roues et sert de
; point de depart aux offsets du corps et de la fumee.
Func Moto_GetBasePosition(ByRef $fBaseX, ByRef $fBaseY)
    StreetActor_GetPosition($STREET_ACTOR_MOTO, $fBaseX, $fBaseY)
EndFunc

; Au depart : aucun saut en cours, delai du premier tire, et bruit de moteur.
Func Moto_OnSpawn()
    $g_hMotoHopActiveTimer = 0
    Moto_ArmNextHop()
    Sound_PlaySfx("assets/sounds/sfx/83__SFX_moto.wav")
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Moto_Update()
    StreetActor_UpdateLifecycle($STREET_ACTOR_MOTO, "Moto_OnSpawn", "Moto_UpdateHop", "Moto_CanSpawn")
EndFunc

; Bike.start : jamais en sciences ni avec Eddy, et pas pendant le bus.
Func Moto_CanSpawn()
    Return StreetRules_CanStartMoto(Bus_IsRunning(), (Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) = $STREET_SCIENCE_CLASSROOM), _
            CourseAssistant_IsActive($COURSE_ASSISTANT_EDDY))
EndFunc

; Tire le delai avant le prochain saut du corps (meme cadence que le hop du
; skateboarder).
Func Moto_ArmNextHop()
    StreetActor_ArmTimer($g_hMotoHopTimer, $g_iMotoHopDelayMs, $MOTO_HOP_MIN_MS, $MOTO_HOP_MAX_MS)
EndFunc

Func Moto_UpdateHop()
    StreetActor_UpdateHop($g_hMotoHopTimer, $g_iMotoHopDelayMs, $g_hMotoHopActiveTimer, _
            $MOTO_HOP_DURATION_MS, $MOTO_HOP_MIN_MS, $MOTO_HOP_MAX_MS)
EndFunc

; Frame de corps courante (0 ou 1) : frame 1 pendant le saut, sinon frame 0.
Func Moto_GetBodyFrame()
    If $g_hMotoHopActiveTimer = 0 Then
        Return 0
    EndIf
    Return 1
EndFunc

; Decalage vertical courant du corps du fait du saut (frame 2 = 1px plus haut).
Func Moto_GetHopOffsetY()
    Return StreetActor_GetHopOffsetY($g_hMotoHopActiveTimer, $MOTO_HOP_HEIGHT_PX)
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; le bus, le voleur et le skateboarder, avant les entites de la classe)
; ============================================================================

Func Moto_DrawToGraphics($hGraphics)
    If Not StreetActor_IsActive($STREET_ACTOR_MOTO) Then
        StreetSmoke_DrawToGraphics($hGraphics, $STREET_SMOKE_MOTO)
        Return
    EndIf

    Local $fBaseX = 0
    Local $fBaseY = 0
    Moto_GetBasePosition($fBaseX, $fBaseY)

    ; Roues (ombre incluse dans moto_roues.png) : trajectoire strictement
    ; lineaire, aucun saut.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MOTO_ROUES, $fBaseX + $MOTO_ROUES_OFFSET_X, $fBaseY + $MOTO_ROUES_OFFSET_Y)

    ; Corps : meme trajectoire + saut occasionnel d'1 px (frame 2), dessine
    ; par-dessus les roues.
    Moto_DrawBody($hGraphics, $fBaseX + $MOTO_BODY_OFFSET_X, $fBaseY + $MOTO_BODY_OFFSET_Y)

    StreetSmoke_DrawToGraphics($hGraphics, $STREET_SMOKE_MOTO)
EndFunc

Func Moto_DrawBody($hGraphics, $fWorldX, $fWorldY)
    ; Source = planche d'assets deja chargee (pas une feuille paresseuse).
    StreetActor_DrawSheetCell($hGraphics, $g_aAssets[$ASSET_MOTO], Moto_GetBodyFrame(), _
            $MOTO_BODY_FRAME_W, $MOTO_BODY_FRAME_H, $fWorldX, $fWorldY + Moto_GetHopOffsetY())
EndFunc

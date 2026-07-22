#include-once

; ============================================================================
; StreetActorCommon.au3 -- Utilitaires communs aux animations d'ambiance de la
; rue qui traversent en ligne droite le long de l'axe isometrique (passant,
; skateboarder, voleur, moto) : resolution de l'origine de la salle active et
; cadence de spawn/despawn partagees, factorisees depuis Moto.au3 (issue #678).
; ============================================================================

; --- Cadence de spawn/despawn -------------------------------------------------
; k de depart, hors champ haut-droite : identique pour les 4 animations.
Global Const $STREET_ACTOR_K_SPAWN = 220

; Distance de trajet (k parcourus avant sortie hors champ bas-gauche) commune
; au passant, au skateboarder et au voleur. La moto a sa propre distance, plus
; courte (cf. $MOTO_TRAVEL_K_DISTANCE, Moto.au3).
Global Const $STREET_ACTOR_TRAVEL_K_DISTANCE = 150

; Origine de la salle active (0 = salle 1, 1 = salle 2, 2 = salle 3), meme
; correspondance que Scene_GetActiveClassroomGridOrigin (Scene.au3).
Func StreetActor_GetActiveRoomOrigin(ByRef $iOriginX, ByRef $iOriginY)
    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            $iOriginX = $g_tScene[$SCENE_ROOM_2_X]
            $iOriginY = $g_tScene[$SCENE_ROOM_2_Y]
        Case 2
            $iOriginX = $g_tScene[$SCENE_ROOM_3_X]
            $iOriginY = $g_tScene[$SCENE_ROOM_3_Y]
        Case Else
            $iOriginX = $g_tScene[$SCENE_ROOM_1_X]
            $iOriginY = $g_tScene[$SCENE_ROOM_1_Y]
    EndSwitch
EndFunc

; Point d'entree (k = 0) sur l'axe, calcule par rapport a l'origine de la
; salle active et a l'offset de ligne propre a l'acteur appelant.
Func StreetActor_GetLineOrigin(ByRef $fLineX, ByRef $fLineY, $iOffsetX, $iOffsetY)
    Local $iRoomX = 0
    Local $iRoomY = 0
    StreetActor_GetActiveRoomOrigin($iRoomX, $iRoomY)
    $fLineX = Int($iRoomX) + $iOffsetX
    $fLineY = Int($iRoomY) + $iOffsetY
EndFunc

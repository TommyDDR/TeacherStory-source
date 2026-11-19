#include-once
#include <GDIPlus.au3>

; ============================================================================
; Voleur.au3 -- Animation d'ambiance d'un voleur qui traverse la rue en
; courant (issue #666).
;
; Meme principe que le passant et son chien (PassantDog.au3, issue #662) et le
; skateboarder (Skater.au3, issue #664) : meme trajectoire isometrique que le
; passant, du haut-droite vers le bas-gauche, sans arret, jusqu'a sortir
; entierement du cadre. Cadence d'apparition aleatoire, se repete toute la
; duree du cours, tant qu'on est en scene ecole.
;
; Corps et tete sont deux feuilles de 3 sprites jouees en boucle (la tete plus
; lentement que le corps). L'ombre suit une trajectoire strictement lineaire
; (aucun a-coup), alors que le corps (et la tete, solidaire) montent d'un
; rebond de course cale sur la frame du corps : 0px / 1px / 2px. Le sac,
; dessine derriere le voleur, suit ce meme rebond mais decale d'une frame de
; retard.
;
; Toutes les constantes de position ci-dessous sont volontairement isolees
; pour etre recalibrees a l'oeil sans toucher a la logique.
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : meme offset que le passant et son chien (PassantDog.au3), mais recalcule
; sur la salle reellement affichee au lieu d'etre fige sur la salle 3.
Global Const $VOLEUR_LINE_OFFSET_X = 21
Global Const $VOLEUR_LINE_OFFSET_Y = 265

; Axe isometrique de la rue (identique au passant, au skateboarder et au bus) :
; k > 0 = vers le haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $VOLEUR_AXIS_DX = 2
Global Const $VOLEUR_AXIS_DY = -1

Global Const $VOLEUR_K_SPAWN = $STREET_ACTOR_K_SPAWN                      ; k de depart, hors champ haut-droite
Global Const $VOLEUR_TRAVEL_K_DISTANCE = $STREET_ACTOR_TRAVEL_K_DISTANCE  ; distance parcourue avant sortie
Global Const $VOLEUR_K_DESPAWN = $VOLEUR_K_SPAWN - $VOLEUR_TRAVEL_K_DISTANCE ; k de fin, hors champ bas-gauche
Global Const $VOLEUR_SPEED_K = Speed_ToAxisK($SPEED_WALK_HURRIED)  ; il fuit

; --- Offsets des sprites, relatifs a la position courante sur l'axe (a
; recalibrer a l'oeil) -------------------------------------------------------
Global Const $VOLEUR_BODY_OFFSET_X = 0
Global Const $VOLEUR_BODY_OFFSET_Y = 2

Global Const $VOLEUR_HEAD_OFFSET_X = 2
Global Const $VOLEUR_HEAD_OFFSET_Y = -10

Global Const $VOLEUR_OMBRE_OFFSET_X = 3
Global Const $VOLEUR_OMBRE_OFFSET_Y = 15

Global Const $VOLEUR_SAC_OFFSET_X = 5
Global Const $VOLEUR_SAC_OFFSET_Y = -2

; --- Rebond de course --------------------------------------------------------
; Cale sur la frame du corps (0, 1, 2) : le voleur (corps + tete, solidaires)
; monte de VOLEUR_BOUNCE_STEP_PX par frame -- l'ombre, elle, ne bouge jamais.
; Le sac suit le meme rebond mais avec un retard d'une frame (frame precedente).
Global Const $VOLEUR_BOUNCE_STEP_PX = 1

; --- Corps : bande de 3 sprites 18x16, jouee en boucle -----------------------
Global Const $VOLEUR_BODY_FRAME_W = 18
Global Const $VOLEUR_BODY_FRAME_H = 16
Global Const $VOLEUR_BODY_FRAME_COUNT = 3
Global Const $VOLEUR_BODY_FRAME_MS = $WALK_FRAME_FAST_MS
Global Const $VOLEUR_BODY_SHEET_PATH = "assets/images/anim_events/voleur/voleur_corps.png"

; --- Tete : bande de 3 sprites 14x17, jouee en boucle, plus lentement --------
Global Const $VOLEUR_HEAD_FRAME_W = 14
Global Const $VOLEUR_HEAD_FRAME_H = 17
Global Const $VOLEUR_HEAD_FRAME_COUNT = 3
Global Const $VOLEUR_HEAD_FRAME_MS = 180
Global Const $VOLEUR_HEAD_SHEET_PATH = "assets/images/anim_events/voleur/voleur_tete.png"

; --- Etat runtime (rien de persiste) -----------------------------------------
; Etat de traversee et cadence d'apparition : table partagee des acteurs de rue
; (cf. StreetActorCommon.au3). Seuls les cycles corps/tete restent ici.
Global $g_iVoleurBodyFrame = 0
Global $g_hVoleurBodyTimer = 0
Global $g_hVoleurBodySheet = 0

Global $g_iVoleurHeadFrame = 0
Global $g_hVoleurHeadTimer = 0
Global $g_hVoleurHeadSheet = 0

; ============================================================================
; Feuilles de sprites (chargement lazy + liberation enregistree)
; ============================================================================

Func Voleur_GetBodySheet()
    Return StreetActor_GetLazySheet($g_hVoleurBodySheet, $VOLEUR_BODY_SHEET_PATH, "Voleur_Dispose")
EndFunc

Func Voleur_GetHeadSheet()
    Return StreetActor_GetLazySheet($g_hVoleurHeadSheet, $VOLEUR_HEAD_SHEET_PATH, "Voleur_Dispose")
EndFunc

Func Voleur_Dispose()
    If $g_hVoleurBodySheet <> 0 Then
        _GDIPlus_ImageDispose($g_hVoleurBodySheet)
        $g_hVoleurBodySheet = 0
    EndIf
    If $g_hVoleurHeadSheet <> 0 Then
        _GDIPlus_ImageDispose($g_hVoleurHeadSheet)
        $g_hVoleurHeadSheet = 0
    EndIf
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func Voleur_ConfigureStreetActor()
    StreetActor_Configure($STREET_ACTOR_VOLEUR, $VOLEUR_LINE_OFFSET_X, $VOLEUR_LINE_OFFSET_Y, _
            $VOLEUR_AXIS_DX, $VOLEUR_AXIS_DY, $VOLEUR_K_SPAWN, $VOLEUR_K_DESPAWN, _
            $VOLEUR_SPEED_K)
EndFunc

; Au depart : les deux cycles (corps et tete) repris a leur premiere frame.
Func Voleur_OnSpawn()
    $g_iVoleurBodyFrame = 0
    $g_hVoleurBodyTimer = TimerInit()

    $g_iVoleurHeadFrame = 0
    $g_hVoleurHeadTimer = TimerInit()
EndFunc

; Force un passage immediat (touche V), si aucun voleur n'est deja en cours.
Func Voleur_TriggerManualPass()
    StreetActor_TriggerManualPass($STREET_ACTOR_VOLEUR, "Voleur_OnSpawn")
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Voleur_Update()
    StreetActor_UpdateLifecycle($STREET_ACTOR_VOLEUR, "Voleur_OnSpawn", "Voleur_OnActive")
EndFunc

Func Voleur_OnActive()
    Voleur_UpdateBodyFrame()
    Voleur_UpdateHeadFrame()
EndFunc

Func Voleur_UpdateBodyFrame()
    StreetActor_TickFrame($g_hVoleurBodyTimer, $g_iVoleurBodyFrame, $VOLEUR_BODY_FRAME_MS, $VOLEUR_BODY_FRAME_COUNT)
EndFunc

Func Voleur_UpdateHeadFrame()
    StreetActor_TickFrame($g_hVoleurHeadTimer, $g_iVoleurHeadFrame, $VOLEUR_HEAD_FRAME_MS, $VOLEUR_HEAD_FRAME_COUNT)
EndFunc

; Rebond de course pour une frame de corps donnee (0px / 1px / 2px...).
Func Voleur_GetBounceOffsetYForFrame($iFrame)
    Return -($iFrame * $VOLEUR_BOUNCE_STEP_PX)
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; le bus, le passant et le skateboarder, avant les entites de la classe)
; ============================================================================

Func Voleur_DrawToGraphics($hGraphics)
    If Not StreetActor_IsActive($STREET_ACTOR_VOLEUR) Then
        Return
    EndIf

    ; Position de reference strictement lineaire (aucun rebond) : c'est elle
    ; qui porte l'ombre au sol.
    Local $fBaseX = 0, $fBaseY = 0
    StreetActor_GetPosition($STREET_ACTOR_VOLEUR, $fBaseX, $fBaseY)
    Voleur_DrawAt($hGraphics, $fBaseX, $fBaseY, $g_iVoleurBodyFrame, $g_iVoleurHeadFrame)
EndFunc

; Voleur a la position de reference ($fBaseX, $fBaseY) : images $iBodyFrame du
; corps et $iHeadFrame de la tete. Partage par la rue et le bestiaire du forum
; (issue #1266).
Func Voleur_DrawAt($hGraphics, $fBaseX, $fBaseY, $iBodyFrame, $iHeadFrame)
    Local $fBounceOffsetY = Voleur_GetBounceOffsetYForFrame($iBodyFrame)
    Local $iSacFrame = Mod($iBodyFrame - 1 + $VOLEUR_BODY_FRAME_COUNT, $VOLEUR_BODY_FRAME_COUNT)
    Local $fSacBounceOffsetY = Voleur_GetBounceOffsetYForFrame($iSacFrame)

    ; Ombre au sol : trajectoire fixe, aucun rebond.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_VOLEUR_OMBRE, $fBaseX + $VOLEUR_OMBRE_OFFSET_X, $fBaseY + $VOLEUR_OMBRE_OFFSET_Y)

    ; Sac, dessine derriere le voleur : meme rebond mais decale d'une frame.
    Voleur_DrawSac($hGraphics, $fBaseX + $VOLEUR_SAC_OFFSET_X, $fBaseY + $VOLEUR_SAC_OFFSET_Y + $fSacBounceOffsetY)

    ; Corps puis tete (solidaire du corps, meme rebond), par-dessus le sac.
    Voleur_DrawBody($hGraphics, $fBaseX + $VOLEUR_BODY_OFFSET_X, $fBaseY + $VOLEUR_BODY_OFFSET_Y + $fBounceOffsetY, $iBodyFrame)
    Voleur_DrawHead($hGraphics, $fBaseX + $VOLEUR_HEAD_OFFSET_X, $fBaseY + $VOLEUR_HEAD_OFFSET_Y + $fBounceOffsetY, $iHeadFrame)
EndFunc

Func Voleur_DrawSac($hGraphics, $fWorldX, $fWorldY)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_VOLEUR_SAC, $fWorldX, $fWorldY)
EndFunc

Func Voleur_DrawBody($hGraphics, $fWorldX, $fWorldY, $iFrame)
    StreetActor_DrawSheetCell($hGraphics, Voleur_GetBodySheet(), $iFrame, _
            $VOLEUR_BODY_FRAME_W, $VOLEUR_BODY_FRAME_H, $fWorldX, $fWorldY)
EndFunc

Func Voleur_DrawHead($hGraphics, $fWorldX, $fWorldY, $iFrame)
    StreetActor_DrawSheetCell($hGraphics, Voleur_GetHeadSheet(), $iFrame, _
            $VOLEUR_HEAD_FRAME_W, $VOLEUR_HEAD_FRAME_H, $fWorldX, $fWorldY)
EndFunc

#include-once

; ============================================================================
; Decor de Noel (issue #1200)
; ----------------------------------------------------------------------------
; Le mod de monde « xmas » de l'original (hasWorldMod, Manager.hx l. 3439),
; active par le serveur, l'est ici du 1er au 31 decembre d'apres la date du PC
; (LightRules_IsXmas). Touche de debug N : force allume / eteint.
;
; Sapins (lib.Sapin de gfx.fla, images 1 et 2 : assets/images/xmas) :
;   - sciences (0, 6), a la place des potions (l. 2154) ;
;   - maths (4, 9), a la place des papiers (l. 2193) ;
;   - histoire-geo (0, 6), en plus du decor (l. 2276) ;
;   - salle des profs (0, 6), image 2, a la place d'une pile de dossiers (l. 2388) ;
;   - maison (4, 3), qui bloque le passage (l. 2653).
; Chaque sapin est un addFurnMc(mc, "tree", dx) : son bitmap tombe en
; isoToScreenStatic(case) + (dx - 12, 29 - 42) (Sapin.xml : bitmap en (-12, -42),
; addFurnMc le descend de 29), soit, depuis les pieds d'un acteur pose sur la
; case (NavGrid_CaseToFeet, 24 plus bas), (dx - 12, -37). Les coins ci-dessous
; en sont tires, relatifs au coin de la salle :
;   - classe (0, 6), dx 13 : pieds (94.3, 60.85) -> (95, 24), descendu a
;     (95, 29) pour poser son pied sur le sol ;
;   - classe (4, 9) : pieds (108.3, 109.85) -> (96, 73) ;
;   - salle des profs (0, 6), dx 13 : pieds (67, 62.25) -> (68, 25) ;
;   - maison (4, 3) : pieds (96, 45) -> (84, 8).
;
; Neige :
;   - en classe, fx.streetSnow() une image sur trois (l. 8816), dans la rue ;
;   - en salle des profs, fx.backSnow() a la place des feuilles du plasma ; a la
;     maison, backSnow et 4 % d'eclairs (l. 8823 et 8833) -- OffClassAmbience.au3.
; ============================================================================

; Les coins des sapins ($XMAS_*_TREE_*) sont dans LightRules.au3 : la table du
; decor au sol (RenderWorld.au3, incluse avant ce module) en lit un.
; fx.streetSnow() : time % 3 == 0, a 30 images par seconde.
Global Const $XMAS_STREET_SNOW_MS = 100

; -1 : la date decide ; 0 / 1 : force par la touche N.
Global $g_iXmasForce = -1
; Etat applique au decor (les caches statiques le portent).
Global $g_bXmasApplied = False
Global $g_fXmasSnowMs = 0

Func Xmas_IsActive()
    Return LightRules_IsXmas(@MON, $g_iXmasForce)
EndFunc

; Evenement en cours pour les tirages d'objets de collection (#1272) : « xmas »
; tant que Noel est actif, aucun sinon.
Func Xmas_GetCurrentItemEvent()
    Return CollectionItemWeights_CurrentEvent(Xmas_IsActive())
EndFunc

; Bonus de Noel (issue #1390) : montant majore de 20 % tant que Noel est actif,
; inchange sinon (XmasBoostRules.au3).
Func Xmas_BoostGain($iAmount)
    Return XmasBoostRules_Apply($iAmount, Xmas_IsActive())
EndFunc

; Touche N : inverse l'etat du moment, puis le force.
Func Xmas_ToggleDebug()
    $g_iXmasForce = (Xmas_IsActive() ? 0 : 1)
    ConsoleWrite("[Xmas] decor de Noel " & (Xmas_IsActive() ? "active" : "desactive") & @CRLF)
    Xmas_Update()
EndFunc

; Chaque image (Game_Update) : le decor suit l'etat (date ou touche N), et la
; neige de la rue tombe en classe.
Func Xmas_Update()
    Local $bActive = Xmas_IsActive()
    If $bActive <> $g_bXmasApplied Then
        $g_bXmasApplied = $bActive
        ; Sapins cuits dans les plans statiques, cases bloquees.
        NavClass_Invalidate()
        Render_InvalidateAllCaches()
        Render_RebuildStaticScene()
    EndIf
    If Not $bActive Or Not Scene_IsSchool() Then Return
    $g_fXmasSnowMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fXmasSnowMs < $XMAS_STREET_SNOW_MS Then Return
    $g_fXmasSnowMs = Mod($g_fXmasSnowMs, $XMAS_STREET_SNOW_MS)
    ; isoToScreenStatic(RWID, 0) : la case d'entree, l'emetteur tire le reste.
    Local $fX = 0, $fY = 0
    LightLayers_ClassIsoToWorld($NAV_CLASS_RWID, 0, $fX, $fY)
    Gfx_PlayAtWorld($TCS_GFX_STREET_SNOW, $fX, $fY)
EndFunc

;--- Sapins ------------------------------------------------------------------

; Sapin pose contre le mur gauche, case (0, 6) : sciences et histoire-geo.
Func Xmas_DrawClassWallTree($hGraphics, $iRoomX, $iRoomY)
    If Not Xmas_IsActive() Then Return
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_XMAS_TREE_1, $iRoomX + $XMAS_CLASS_WALL_TREE_X, $iRoomY + $XMAS_CLASS_WALL_TREE_Y)
EndFunc

Func Xmas_DrawStaffRoomTree($hGraphics)
    If Not Xmas_IsActive() Then Return
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_XMAS_TREE_2, $STAFF_ROOM_RENDER_X + $XMAS_STAFF_TREE_X, $STAFF_ROOM_RENDER_Y + $XMAS_STAFF_TREE_Y)
EndFunc

; Sapin de la maison, trie contre James : $bFront = passe apres James.
Func Xmas_DrawHomeTree($hGraphics, $bFront)
    If $hGraphics = 0 Or Not Xmas_IsActive() Then Return
    Local $bTeacherBehind = ($g_tScene[$SCENE_PROF_Y] < $HOME_RENDER_Y + $XMAS_HOME_TREE_FEET_Y)
    If $bTeacherBehind <> $bFront Then Return
    Render_DrawAssetWorldPrescaledToGraphics($hGraphics, $ASSET_XMAS_TREE_1, $HOME_RENDER_X + $XMAS_HOME_TREE_X, $HOME_RENDER_Y + $XMAS_HOME_TREE_Y)
EndFunc

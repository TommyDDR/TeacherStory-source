#include-once
#include <GDIPlus.au3>

; ============================================================================
; StreetActorCommon.au3 -- Utilitaires communs aux animations d'ambiance de la
; rue qui traversent en ligne droite le long de l'axe isometrique (passant,
; skateboarder, voleur, vieux, moto, scooter de James) : resolution de
; l'origine de la salle active, cadence de spawn/despawn, chargement paresseux
; des feuilles de sprites, cycle d'animation et dessin d'une cellule.
; Factorise depuis Moto.au3 (issue #678) puis etoffe par l'issue #980.
; ============================================================================

; --- Cadence de spawn/despawn -------------------------------------------------
; k de depart, hors champ haut-droite : identique pour toutes les animations.
Global Const $STREET_ACTOR_K_SPAWN = 220

; Distance de trajet (k parcourus avant sortie hors champ bas-gauche) commune
; au passant, au skateboarder et au voleur. La moto a sa propre distance, plus
; courte (cf. $MOTO_TRAVEL_K_DISTANCE, Moto.au3).
Global Const $STREET_ACTOR_TRAVEL_K_DISTANCE = 150

; --- Table d'etat des acteurs a cycle de vie partage (issue #980) -------------
; Cinq acteurs seulement. Le scooter de James est HORS de cette table : son
; passage est unique, declenche par la cinematique d'intro de cours, sans timer
; de spawn ni rearmement. Le livreur aussi : automate a sept etats, pathing par
; noeuds, aucun rapport avec l'axe iso de la rue.
Global Enum _
        $STREET_ACTOR_PASSANT_DOG = 0, _
        $STREET_ACTOR_SKATER, _
        $STREET_ACTOR_VOLEUR, _
        $STREET_ACTOR_VIEUX, _
        $STREET_ACTOR_MOTO, _
        $STREET_ACTOR_COUNT

Global Enum _
        $STREET_ACTOR_STATE_HIDDEN = 0, _
        $STREET_ACTOR_STATE_ACTIVE

; Colonnes : configuration figee (posee une fois par StreetActor_Configure),
; puis etat runtime (rien de persiste).
Global Enum _
        $SA_LINE_OFFSET_X = 0, _
        $SA_LINE_OFFSET_Y, _
        $SA_AXIS_DX, _
        $SA_AXIS_DY, _
        $SA_K_SPAWN, _
        $SA_K_DESPAWN, _
        $SA_SPEED_K, _
        $SA_SPAWN_MIN_MS, _
        $SA_SPAWN_MAX_MS, _
        $SA_SMOKE_EMITTER, _
        $SA_SMOKE_OFFSET_X, _
        $SA_SMOKE_OFFSET_Y, _
        $SA_STATE, _
        $SA_K, _
        $SA_SPAWN_TIMER, _
        $SA_SPAWN_DELAY_MS, _
        $SA_ACCEL, _          ; montee en vitesse d'Iso (0 = aucune, US #1166)
        $SA_ACCEL_MUL, _
        $SA_FIRST_MIN_MS, _   ; cadence du premier passage du cours
        $SA_FIRST_MAX_MS, _
        $SA_GROUP, _          ; $STREET_ACTOR_GROUP_*
        $SA_COLS

; Pietons (Pedestrian.hx, US #1166) : un seul a la fois. Le passant au chien et
; le vieux sont les apparences d'un meme pieton : une cadence commune, une
; apparence et une vitesse tirees a chaque passage.
Global Const $STREET_ACTOR_GROUP_NONE = 0
Global Const $STREET_ACTOR_GROUP_PEDESTRIAN = 1
Global $g_hStreetPedestrianTimer = 0
Global $g_iStreetPedestrianDelayMs = 0
Global $g_iStreetPedestrianNext = -1

Global $g_aStreetActors[$STREET_ACTOR_COUNT][$SA_COLS]
Global $g_bStreetActorsConfigured = False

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

; Position de reference strictement lineaire (aucun saut ni rebond) a la
; position courante $fK sur l'axe : c'est elle qui porte l'ombre au sol et qui
; sert de point de depart a tous les offsets de sprite de l'acteur.
Func StreetActor_GetBasePosition(ByRef $fBaseX, ByRef $fBaseY, $fK, $iOffsetX, $iOffsetY, $iAxisDx, $iAxisDy)
    Local $fLineX = 0
    Local $fLineY = 0
    StreetActor_GetLineOrigin($fLineX, $fLineY, $iOffsetX, $iOffsetY)
    $fBaseX = $fLineX + ($fK * $iAxisDx)
    $fBaseY = $fLineY + ($fK * $iAxisDy)
EndFunc

; Arme un timer a delai aleatoire (cadence de spawn, prochain saut, prochaine
; bouffee de fumee...). Bornes egales = cadence fixe.
Func StreetActor_ArmTimer(ByRef $hTimer, ByRef $iDelayMs, $iMinMs, $iMaxMs)
    $hTimer = TimerInit()
    $iDelayMs = Random($iMinMs, $iMaxMs, 1)
EndFunc

; Fait avancer d'une frame un cycle d'animation en boucle. Le premier appel
; (timer non arme) se contente d'armer le timer, sans consommer de frame.
Func StreetActor_TickFrame(ByRef $hTimer, ByRef $iFrame, $iFrameMs, $iFrameCount)
    If $hTimer = 0 Then
        $hTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($hTimer) < $iFrameMs Then
        Return
    EndIf
    $hTimer = TimerInit()
    $iFrame = Mod($iFrame + 1, $iFrameCount)
EndFunc

; Chargement paresseux d'une feuille de sprites : le disposer n'est enregistre
; que si le chargement a reussi (Render_RegisterDisposer dedoublonne, deux
; feuilles d'un meme acteur peuvent donc partager le meme nom de disposer).
Func StreetActor_GetLazySheet(ByRef $hSheet, $sSheetPath, $sDisposerName)
    If $hSheet <> 0 Then
        Return $hSheet
    EndIf
    $hSheet = Render_LoadImage($sSheetPath)
    If $hSheet <> 0 Then
        Render_RegisterDisposer($sDisposerName)
    EndIf
    Return $hSheet
EndFunc

; --- Saut occasionnel du corps ------------------------------------------------
; Automate a deux temps partage par le skateboarder (planche qui accroche un
; pave), le motard et le scooter de James : on attend $iDelayMs, on leve le
; corps pendant $iDurationMs, puis on retire un nouveau delai. Bornes de delai
; egales = cadence fixe. L'ombre et les roues, elles, ne bougent jamais.
Func StreetActor_UpdateHop(ByRef $hHopTimer, ByRef $iHopDelayMs, ByRef $hHopActiveTimer, $iDurationMs, $iMinMs, $iMaxMs)
    If $hHopActiveTimer <> 0 Then
        If TimerDiff($hHopActiveTimer) >= $iDurationMs Then
            $hHopActiveTimer = 0
            StreetActor_ArmTimer($hHopTimer, $iHopDelayMs, $iMinMs, $iMaxMs)
        EndIf
        Return
    EndIf

    If $hHopTimer = 0 Then
        StreetActor_ArmTimer($hHopTimer, $iHopDelayMs, $iMinMs, $iMaxMs)
        Return
    EndIf
    If TimerDiff($hHopTimer) >= $iHopDelayMs Then
        $hHopActiveTimer = TimerInit()
    EndIf
EndFunc

; Decalage vertical courant du corps du fait du saut (0 si pas de saut en cours).
Func StreetActor_GetHopOffsetY($hHopActiveTimer, $iHeightPx)
    If $hHopActiveTimer = 0 Then
        Return 0
    EndIf
    Return -$iHeightPx
EndFunc

; Dessine la cellule $iFrame d'une bande horizontale de sprites de taille fixe,
; a une position MONDE (convertie a l'ecran ici pour suivre la camera).
Func StreetActor_DrawSheetCell($hGraphics, $hSheet, $iFrame, $iFrameW, $iFrameH, $fWorldX, $fWorldY)
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($fWorldX)
    Local $iScreenY = Render_WorldToScreenY($fWorldY)
    Local $iDstW = Render_ScaledSize($iFrameW)
    Local $iDstH = Render_ScaledSize($iFrameH)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $iFrame * $iFrameW, 0, _
            $iFrameW, $iFrameH, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc

; ============================================================================
; Cycle de vie partage (issue #980)
;
; Un acteur apparait hors champ haut-droite, avance le long de l'axe iso a
; vitesse constante, et disparait hors champ bas-gauche en rearmant sa cadence
; pour le passage suivant. Les modules gardent leurs fonctions publiques et
; branchent leurs specificites par des noms de fonctions (AutoIt n'a pas de
; closure) : $sOnSpawn au depart, $sOnActive a chaque frame de traversee.
; Chaine vide = aucun hook.
; ============================================================================

; Pose la configuration figee d'un acteur. Appelee depuis son propre module
; (X_ConfigureStreetActor), qui seul connait ses constantes : Au3Check est
; lineaire sur les variables, un module inclus avant l'acteur ne peut pas les
; citer. $iSmokeEmitter = -1 pour un acteur sans fumee. $fAccel : montee en
; vitesse par image de l'original (0 = pleine vitesse d'emblee) ; $iFirstMinMs /
; $iFirstMaxMs : cadence du premier passage (-1 = la cadence courante).
Func StreetActor_Configure($iActor, $iLineOffsetX, $iLineOffsetY, $iAxisDx, $iAxisDy, _
        $iKSpawn, $iKDespawn, $fSpeedK, $iSpawnMinMs, $iSpawnMaxMs, _
        $iSmokeEmitter = -1, $iSmokeOffsetX = 0, $iSmokeOffsetY = 0, _
        $fAccel = 0, $iFirstMinMs = -1, $iFirstMaxMs = -1, $iGroup = $STREET_ACTOR_GROUP_NONE)
    $g_aStreetActors[$iActor][$SA_LINE_OFFSET_X] = $iLineOffsetX
    $g_aStreetActors[$iActor][$SA_LINE_OFFSET_Y] = $iLineOffsetY
    $g_aStreetActors[$iActor][$SA_AXIS_DX] = $iAxisDx
    $g_aStreetActors[$iActor][$SA_AXIS_DY] = $iAxisDy
    $g_aStreetActors[$iActor][$SA_K_SPAWN] = $iKSpawn
    $g_aStreetActors[$iActor][$SA_K_DESPAWN] = $iKDespawn
    $g_aStreetActors[$iActor][$SA_SPEED_K] = $fSpeedK
    $g_aStreetActors[$iActor][$SA_SPAWN_MIN_MS] = $iSpawnMinMs
    $g_aStreetActors[$iActor][$SA_SPAWN_MAX_MS] = $iSpawnMaxMs
    $g_aStreetActors[$iActor][$SA_SMOKE_EMITTER] = $iSmokeEmitter
    $g_aStreetActors[$iActor][$SA_SMOKE_OFFSET_X] = $iSmokeOffsetX
    $g_aStreetActors[$iActor][$SA_SMOKE_OFFSET_Y] = $iSmokeOffsetY
    $g_aStreetActors[$iActor][$SA_STATE] = $STREET_ACTOR_STATE_HIDDEN
    $g_aStreetActors[$iActor][$SA_K] = $iKSpawn
    $g_aStreetActors[$iActor][$SA_SPAWN_TIMER] = 0
    $g_aStreetActors[$iActor][$SA_SPAWN_DELAY_MS] = 0
    $g_aStreetActors[$iActor][$SA_ACCEL] = $fAccel
    $g_aStreetActors[$iActor][$SA_ACCEL_MUL] = 1
    If $iFirstMinMs < 0 Then $iFirstMinMs = $iSpawnMinMs
    If $iFirstMaxMs < 0 Then $iFirstMaxMs = $iSpawnMaxMs
    $g_aStreetActors[$iActor][$SA_FIRST_MIN_MS] = $iFirstMinMs
    $g_aStreetActors[$iActor][$SA_FIRST_MAX_MS] = $iFirstMaxMs
    $g_aStreetActors[$iActor][$SA_GROUP] = $iGroup
EndFunc

; Configuration paresseuse, au premier usage : evite un point d'init a ne pas
; oublier au demarrage. Les appels de fonctions, eux, ignorent l'ordre de parse.
Func StreetActor_EnsureConfigured()
    If $g_bStreetActorsConfigured Then Return
    $g_bStreetActorsConfigured = True
    PassantDog_ConfigureStreetActor()
    Skater_ConfigureStreetActor()
    Voleur_ConfigureStreetActor()
    Vieux_ConfigureStreetActor()
    Moto_ConfigureStreetActor()
EndFunc

Func StreetActor_IsActive($iActor)
    Return ($g_aStreetActors[$iActor][$SA_STATE] = $STREET_ACTOR_STATE_ACTIVE)
EndFunc

; Le bus attend la fin du passage de la moto (Bus.start, US #1166).
Func StreetActor_IsMotoRunning()
    StreetActor_EnsureConfigured()
    Return StreetActor_IsActive($STREET_ACTOR_MOTO)
EndFunc

; Position de reference de l'acteur a sa position courante sur l'axe.
Func StreetActor_GetPosition($iActor, ByRef $fBaseX, ByRef $fBaseY)
    StreetActor_GetBasePosition($fBaseX, $fBaseY, $g_aStreetActors[$iActor][$SA_K], _
            $g_aStreetActors[$iActor][$SA_LINE_OFFSET_X], $g_aStreetActors[$iActor][$SA_LINE_OFFSET_Y], _
            $g_aStreetActors[$iActor][$SA_AXIS_DX], $g_aStreetActors[$iActor][$SA_AXIS_DY])
EndFunc

; $bFirst : premier passage du cours (sa propre cadence).
Func StreetActor_ArmSpawnTimer($iActor, $bFirst = False)
    Local $iMin = $g_aStreetActors[$iActor][($bFirst ? $SA_FIRST_MIN_MS : $SA_SPAWN_MIN_MS)]
    Local $iMax = $g_aStreetActors[$iActor][($bFirst ? $SA_FIRST_MAX_MS : $SA_SPAWN_MAX_MS)]
    $g_aStreetActors[$iActor][$SA_SPAWN_TIMER] = TimerInit()
    $g_aStreetActors[$iActor][$SA_SPAWN_DELAY_MS] = Random($iMin, $iMax, 1)
EndFunc

; Cadence commune des pietons : delai du prochain passage et apparence tiree
; parmi les acteurs du groupe.
Func StreetActor_ArmPedestrians($bFirst)
    $g_hStreetPedestrianTimer = TimerInit()
    If $bFirst Then
        $g_iStreetPedestrianDelayMs = StreetRules_DelayMs($STREET_PEDESTRIAN_FIRST_MIN_S, $STREET_PEDESTRIAN_FIRST_MAX_S, Random())
    Else
        $g_iStreetPedestrianDelayMs = StreetRules_DelayMs($STREET_PEDESTRIAN_NEXT_MIN_S, $STREET_PEDESTRIAN_NEXT_MAX_S, Random())
    EndIf
    Local $aMembers[$STREET_ACTOR_COUNT]
    Local $iCount = 0
    For $i = 0 To $STREET_ACTOR_COUNT - 1
        If $g_aStreetActors[$i][$SA_GROUP] <> $STREET_ACTOR_GROUP_PEDESTRIAN Then ContinueLoop
        $aMembers[$iCount] = $i
        $iCount += 1
    Next
    $g_iStreetPedestrianNext = -1
    If $iCount > 0 Then $g_iStreetPedestrianNext = $aMembers[StreetRules_PickPedestrian($iCount, Random())]
EndFunc

; Remise au repos : l'acteur disparait, ses nuages de fumee eventuels sont
; retires, et la cadence est rearmee pour le prochain passage en classe.
Func StreetActor_Reset($iActor)
    $g_aStreetActors[$iActor][$SA_STATE] = $STREET_ACTOR_STATE_HIDDEN
    If $g_aStreetActors[$iActor][$SA_SMOKE_EMITTER] >= 0 Then
        StreetSmoke_Clear($g_aStreetActors[$iActor][$SA_SMOKE_EMITTER])
    EndIf
    StreetActor_ArmSpawnTimer($iActor, True)
EndFunc

Func StreetActor_Spawn($iActor, $sOnSpawn = "")
    $g_aStreetActors[$iActor][$SA_STATE] = $STREET_ACTOR_STATE_ACTIVE
    $g_aStreetActors[$iActor][$SA_K] = $g_aStreetActors[$iActor][$SA_K_SPAWN]
    ; Depart arrete : l'acteur monte en vitesse (accel), sinon pleine vitesse.
    $g_aStreetActors[$iActor][$SA_ACCEL_MUL] = (($g_aStreetActors[$iActor][$SA_ACCEL] > 0) ? 0 : 1)
    If $sOnSpawn <> "" Then Call($sOnSpawn)
    If $g_aStreetActors[$iActor][$SA_SMOKE_EMITTER] >= 0 Then
        StreetSmoke_ArmNextEmit($g_aStreetActors[$iActor][$SA_SMOKE_EMITTER])
    EndIf
EndFunc

; Force un passage immediat (touches de debug), si l'acteur n'est pas deja en
; cours de traversee.
Func StreetActor_TriggerManualPass($iActor, $sOnSpawn = "")
    StreetActor_EnsureConfigured()
    If StreetActor_IsActive($iActor) Then
        Return
    EndIf
    StreetActor_Spawn($iActor, $sOnSpawn)
EndFunc

; Avance sur l'axe, emet la fumee a la nouvelle position, puis sort du champ.
Func StreetActor_Advance($iActor)
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    Local $fSpeedK = $g_aStreetActors[$iActor][$SA_SPEED_K]
    If $g_aStreetActors[$iActor][$SA_ACCEL] > 0 Then
        $g_aStreetActors[$iActor][$SA_ACCEL_MUL] = StreetRules_AccelMul($g_aStreetActors[$iActor][$SA_ACCEL_MUL], _
                $g_aStreetActors[$iActor][$SA_ACCEL], $fDt * $STREET_FPS / 1000)
        $fSpeedK *= $g_aStreetActors[$iActor][$SA_ACCEL_MUL]
    EndIf
    $g_aStreetActors[$iActor][$SA_K] -= $fSpeedK * $fDt

    Local $iEmitter = $g_aStreetActors[$iActor][$SA_SMOKE_EMITTER]
    If $iEmitter >= 0 Then
        Local $fBaseX = 0
        Local $fBaseY = 0
        StreetActor_GetPosition($iActor, $fBaseX, $fBaseY)
        StreetSmoke_EmitIfDue($iEmitter, $fBaseX, $fBaseY, _
                $g_aStreetActors[$iActor][$SA_SMOKE_OFFSET_X], $g_aStreetActors[$iActor][$SA_SMOKE_OFFSET_Y])
    EndIf

    If $g_aStreetActors[$iActor][$SA_K] <= $g_aStreetActors[$iActor][$SA_K_DESPAWN] Then
        $g_aStreetActors[$iActor][$SA_STATE] = $STREET_ACTOR_STATE_HIDDEN
        If $g_aStreetActors[$iActor][$SA_GROUP] = $STREET_ACTOR_GROUP_PEDESTRIAN Then
            StreetActor_ArmPedestrians(False)
        Else
            StreetActor_ArmSpawnTimer($iActor)
        EndIf
    EndIf
EndFunc

; Remet les cinq acteurs au repos et (re)arme leurs cadences. Appelee a chaque
; entree en classe (School_BeginCourseArrival, et chargement d'une save deja en
; classe), comme Bus_ResetForCourse pour le bus (issue #1021).
;
; Indispensable : les X_Update ne tournent QUE dans la scene ecole (cf. le bloc
; Scene_IsSchool de Game_Update), alors que les timers de spawn sont des
; horloges murales (TimerInit). Sans ce rearmement, une cadence armee au dernier
; despawn continue de courir pendant tout le off-class et se retrouve echue pour
; les cinq acteurs a la fois : ils spawnaient tous a la premiere frame en classe.
Func StreetActor_ResetAll()
    StreetActor_EnsureConfigured()
    For $iActor = 0 To $STREET_ACTOR_COUNT - 1
        StreetActor_Reset($iActor)
    Next
    StreetActor_ArmPedestrians(True)
EndFunc

; Les passants (pietons, skateur, voleur, moto, bus) attendent la fin de la
; cinematique d'arrivee en classe (issue #1175) : pendant l'entree, aucun ne
; part -- un bus ne croise donc jamais le scooter de James. A la fin de
; l'arrivee, leurs cadences sont rearmees a partir de cet instant (horloges
; murales, cf. StreetActor_ResetAll). Appelee une fois par frame en classe ;
; rend True quand les passants peuvent tourner.
Global $g_bStreetActorsHeld = False

Func StreetActor_UpdateArrivalHold()
    Local $bHold = School_IsArrivalCutsceneRunning()
    If $g_bStreetActorsHeld And Not $bHold Then
        Bus_ResetForCourse()
        StreetActor_ResetAll()
    EndIf
    $g_bStreetActorsHeld = $bHold
    Return Not $bHold
EndFunc

; Appelee chaque frame par le X_Update de chaque module (cf. Game_Update), donc
; uniquement en scene ecole : la remise au repos hors ecole n'a pas sa place ici,
; elle se fait a l'entree en classe (StreetActor_ResetAll).
; $sCanSpawn : garde du depart (la moto attend la fin du bus...), chaine vide =
; aucune ; l'acteur echu attend qu'elle le laisse partir.
Func StreetActor_UpdateLifecycle($iActor, $sOnSpawn = "", $sOnActive = "", $sCanSpawn = "")
    StreetActor_EnsureConfigured()

    Switch $g_aStreetActors[$iActor][$SA_STATE]
        Case $STREET_ACTOR_STATE_HIDDEN
            If $g_aStreetActors[$iActor][$SA_GROUP] = $STREET_ACTOR_GROUP_PEDESTRIAN Then
                StreetActor_UpdatePedestrian($iActor, $sOnSpawn)
            ElseIf $g_aStreetActors[$iActor][$SA_SPAWN_TIMER] = 0 Then
                StreetActor_ArmSpawnTimer($iActor, True)
            ElseIf TimerDiff($g_aStreetActors[$iActor][$SA_SPAWN_TIMER]) >= $g_aStreetActors[$iActor][$SA_SPAWN_DELAY_MS] Then
                If $sCanSpawn = "" Or Call($sCanSpawn) Then StreetActor_Spawn($iActor, $sOnSpawn)
            EndIf

        Case $STREET_ACTOR_STATE_ACTIVE
            StreetActor_Advance($iActor)
            If $sOnActive <> "" Then Call($sOnActive)
    EndSwitch
EndFunc

; Pieton au repos : il part quand la cadence commune est echue et que c'est son
; apparence qui a ete tiree, a une vitesse tiree pour ce passage.
Func StreetActor_UpdatePedestrian($iActor, $sOnSpawn)
    If $g_hStreetPedestrianTimer = 0 Then StreetActor_ArmPedestrians(True)
    If $iActor <> $g_iStreetPedestrianNext Then Return
    If TimerDiff($g_hStreetPedestrianTimer) < $g_iStreetPedestrianDelayMs Then Return
    $g_iStreetPedestrianNext = -1
    $g_aStreetActors[$iActor][$SA_SPEED_K] = Speed_ToAxisK(StreetRules_CasesPerFrameToPxPerSec(StreetRules_PedestrianSpeed(Random())))
    StreetActor_Spawn($iActor, $sOnSpawn)
EndFunc

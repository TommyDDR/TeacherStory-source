#include-once
#include <GDIPlus.au3>

; ============================================================================
; Livreur de packs d'objets (US #830)
; ----------------------------------------------------------------------------
; A la validation d'un pack dans la popup d'achat (BuyPopup_HandleClick), le
; budget est debite tout de suite et cette mise en scene remplace le credit
; immediat de la quantite :
;   James marche au repere ACT_SPOT, regarde a gauche, pointe du doigt en lancant
;   [T_Exclamation] (le ::word:: est le nom de l'objet achete), puis se met de
;   dos. Le livreur descend le couloir avec un colis (meme ligne de marche que
;   le prof d'ambiance, cf. CorridorProf), s'arrete a la porte, la porte
;   s'ouvre, il se teleporte en fondu dans la salle (comme James a l'arrivee
;   en cours), rejoint James et lui dit [m_deliverN] (N = grade en cours,
;   plafonne a 4). James pointe la 2e frame de BACK_FINGER_COOL, le colis disparait, le
;   livreur repart par le meme chemin (la porte se referme quand il la
;   franchit) et James range l'objet (POCKET) avant de regagner le tableau.
;
; La quantite achetee est creditee AU DEBUT de JAMES_ANIM_POCKET (step CALL
; Livreur_CbCreditItems), pas a la validation du pack.
;
; La timeline de James est une cinematique TeacherCutscene classique ; le
; livreur, lui, est un acteur autonome pilote par Livreur_Update, que la
; cinematique attend via un step WAIT_CALL. Il survit donc a la fin de la
; cinematique : James repart au tableau pendant que le livreur remonte le
; couloir.
;
; Feuille : assets/images/anim_events/livreur/livreur.png, cellules 26x37,
; orientee a DROITE (miroir horizontal pour aller a gauche), 6 lignes :
;   0 debout de face          1 marche de face
;   2 debout de dos           3 marche de dos
;   4 debout de face + colis  5 marche de face + colis
; La tete est un fichier separe pose par-dessus la cellule de corps
; (livreur-tete.png de face, livreur-teteback.png de dos) et les yeux fermes
; (livreur-yeux.png) sont poses sur la tete de face le temps d'un clignement.
; Le colis (coli.png) est un overlay : il disparait sans changer de feuille,
; le livreur repasse simplement sur ses lignes sans colis.
;
; Etat purement runtime (rien de persiste). Toutes les positions sont
; relatives a la salle de classe active : les nodes ScenePath de l'ecole sont
; deja stockes en relatif ($SCENE_ACTIVE_ROOM_X/Y ajoute a la lecture).
; ============================================================================

; --- Geometrie de la feuille -------------------------------------------------
Global Const $LIVREUR_FRAME_W = 26
Global Const $LIVREUR_FRAME_H = 37

; Lignes de la feuille (0-based).
Global Const $LIVREUR_ROW_STAND_FACE = 0
Global Const $LIVREUR_ROW_WALK_FACE = 1
Global Const $LIVREUR_ROW_STAND_BACK = 2
Global Const $LIVREUR_ROW_WALK_BACK = 3
Global Const $LIVREUR_ROW_STAND_FACE_PARCEL = 4
Global Const $LIVREUR_ROW_WALK_FACE_PARCEL = 5

; Nombre de frames d'une ligne de marche, et cadence.
Global Const $LIVREUR_WALK_FRAME_COUNT = 2
Global Const $LIVREUR_WALK_FRAME_MS = $WALK_FRAME_FAST_MS

; --- Composite tete / yeux / colis -------------------------------------------
; Offsets en px de cellule (coin haut-gauche de la cellule 26x37) : la tete est
; posee par-dessus le corps et suit sa direction, elle ne tourne jamais seule.
Global Const $LIVREUR_HEAD_OFFSET_X = 6
Global Const $LIVREUR_HEAD_OFFSET_Y = 11
Global Const $LIVREUR_HEAD_BACK_OFFSET_X = 6
Global Const $LIVREUR_HEAD_BACK_OFFSET_Y = 11
; Yeux fermes, poses sur la tete DE FACE uniquement (les yeux ouverts font
; deja partie de livreur-tete.png).
Global Const $LIVREUR_EYES_OFFSET_X = 4
Global Const $LIVREUR_EYES_OFFSET_Y = 6
Global Const $LIVREUR_BLINK_MIN_MS = 2000
Global Const $LIVREUR_BLINK_MAX_MS = 6000
Global Const $LIVREUR_BLINK_DURATION_MS = 120

; Colis tenu a deux mains devant lui (overlay, cf. plus haut).
Global Const $LIVREUR_PARCEL_OFFSET_X = 11
Global Const $LIVREUR_PARCEL_OFFSET_Y = 21

; --- Trajet dans le couloir ---------------------------------------------------
; Meme modele que le prof d'ambiance (CorridorProf) : une seule position
; scalaire k sur l'axe isometrique du couloir, origine k = 0 au repere DOOR_OUTSIDE
; resolu a chaque frame (aucune coord en dur, la ligne suit celle de James).
Global Const $LIVREUR_AXIS_DX = 2
Global Const $LIVREUR_AXIS_DY = -1

; k de depart : hors champ au-dela de la porte, il entre dans le cadre en
; marchant. k d'arret : devant la porte. Une case de la grille de la classe vaut
; 7 unites k le long du couloir (l'axe (2, -1) est l'axe y de l'original).
Global Const $LIVREUR_K_SPAWN = 50
Global Const $LIVREUR_K_DOOR = 0
Global Const $LIVREUR_K_PER_CASE = 7
; Au depart : l.gotoXY(l.cx, l.cy - 6), puis il disparait (US #1161).
Global Const $LIVREUR_K_OUT = $SMR_LIVREUR_CORRIDOR_OUT_CELLS * $LIVREUR_K_PER_CASE

; Vitesse le long de l'axe (unites k / ms). 1 unite k = sqrt(5) ~ 2,24 px monde.
; Celle du livreur de l'original (0.3 case par image, ~141 px monde / s).
Global Const $LIVREUR_SPEED_K = Speed_ToAxisK($NAV_SPEED_LIVREUR * $NAV_MOVER_FPS * $NAV_CASE_WORLD_LENGTH)

; Conversion espace pieds (nodes ScenePath, ligne du sol de James) -> espace
; ancre, comme les assistants. Cf. [[project_espaces_coordonnees_classe]].
Global Const $LIVREUR_FEET_TO_ANCHOR_X = -7
Global Const $LIVREUR_FEET_TO_ANCHOR_Y = -12

; --- Porte, fondu et deplacement en salle -------------------------------------
; Porte ouverte, puis apparition en fondu cote classe. La porte reste ouverte
; jusqu'a ce que le livreur la refranchisse au depart.
Global Const $LIVREUR_DOOR_OPEN_MS = 350
Global Const $LIVREUR_FADE_MS = 180

; Poste de remise, en espace pieds relatif au repere ACT_SPOT (ou James se tient).
Global Const $LIVREUR_JAMES_OFFSET_X = -20
Global Const $LIVREUR_JAMES_OFFSET_Y = -6

; --- Cinematique de James -----------------------------------------------------
Global Const $LIVREUR_FINGER_FRAME_MS = 90
; 2e frame de BACK_FINGER_COOL (0-based) tenue a la remise du colis.
Global Const $LIVREUR_FINGER_HOLD_FRAME = 1
Global Const $LIVREUR_SAY_MS = 1200
Global Const $LIVREUR_WAIT_AFTER_SAY_MS = 500
; Garde-fou du WAIT_CALL : si le livreur n'atteignait jamais James (etat de jeu
; inattendu), la cinematique reprend son cours au lieu de rester bloquee.
Global Const $LIVREUR_WAIT_TIMEOUT_MS = 30000

; Grade maximum ayant une replique dediee : au-dela, [m_deliver4] est utilisee.
Global Const $LIVREUR_MAX_DELIVER_GRADE = 4

; --- Automate ------------------------------------------------------------------
Global Enum _
        $LIVREUR_STATE_NONE = 0, _
        $LIVREUR_STATE_CORRIDOR_IN, _
        $LIVREUR_STATE_DOOR_WAIT, _
        $LIVREUR_STATE_FADE_IN, _
        $LIVREUR_STATE_WALK_IN, _
        $LIVREUR_STATE_DELIVER, _
        $LIVREUR_STATE_WALK_OUT, _
        $LIVREUR_STATE_FADE_OUT, _
        $LIVREUR_STATE_CORRIDOR_OUT

; --- Etat runtime (rien de persiste) -------------------------------------------
Global $g_iLivreurState = $LIVREUR_STATE_NONE
Global $g_fLivreurK = $LIVREUR_K_SPAWN     ; position sur l'axe du couloir
Global $g_fLivreurX = 0.0                  ; ancre monde (en salle)
Global $g_fLivreurY = 0.0
Global $g_fLivreurTargetX = 0.0            ; cible du deplacement en salle
Global $g_fLivreurTargetY = 0.0
; Mover de la grille de la classe (US #1160) qui porte la marche en salle.
Global $g_iLivreurMover = -1
Global $g_bLivreurHasParcel = True
Global $g_bLivreurFacingRight = True       ; feuille orientee a droite
Global $g_bLivreurFacingBack = False
Global $g_iLivreurWalkFrame = 0
Global $g_hLivreurWalkTimer = 0
Global $g_bLivreurWalking = False          ; a bouge sur la derniere frame
Global $g_hLivreurPhaseTimer = 0           ; porte / fondu en cours
Global $g_bLivreurDoorOpen = False
Global $g_hLivreurBlinkTimer = 0
Global $g_iLivreurBlinkDelayMs = 0
Global $g_bLivreurBlinking = False
Global $g_sLivreurSayText = ""
Global $g_hLivreurSayTimer = 0
Global $g_iLivreurSayMs = 0
; Achat en cours : slot HUD, quantite due, et credit deja applique ou non.
Global $g_iLivreurItemIndex = -1
Global $g_iLivreurItemQty = 0
Global $g_bLivreurItemsCredited = True
; Dimensions memoisees des petits assets poses par-dessus le corps
; (tete / tete de dos / yeux / colis) : [asset, largeur, hauteur].
Global $g_aLivreurAssetSizes[0][3]

; ============================================================================
; Feuilles de sprite : chargees avec les autres anim_events dans
; Render_LoadAssets (main.au3), liberees avec le reste de $g_aAssets.
; ============================================================================

Func Livreur_GetSheet()
    Return $g_aAssets[$ASSET_LIVREUR]
EndFunc

; ============================================================================
; Geometrie
; ============================================================================

Func Livreur_FeetToAnchor($fFeetX, $fFeetY, ByRef $fX, ByRef $fY)
    $fX = $fFeetX + $LIVREUR_FEET_TO_ANCHOR_X
    $fY = $fFeetY + $LIVREUR_FEET_TO_ANCHOR_Y
EndFunc

; Repere de la classe ($NAV_SPOT_*, US #1160) -> ancre monde.
Func Livreur_NodeToAnchor($iNodeId, ByRef $fX, ByRef $fY)
    Livreur_FeetToAnchor(NavClass_SpotFeetX($iNodeId), NavClass_SpotFeetY($iNodeId), $fX, $fY)
EndFunc

; Ancre monde du point d'apparition cote classe (repere EXIT).
Func Livreur_GetDoorAnchor(ByRef $fX, ByRef $fY)
    Livreur_NodeToAnchor($NAV_SPOT_EXIT, $fX, $fY)
EndFunc

; Ancre monde du poste de remise, a cote de James (repere ACT_SPOT + offsets).
Func Livreur_GetDeliverAnchor(ByRef $fX, ByRef $fY)
    Livreur_FeetToAnchor(NavClass_SpotFeetX($NAV_SPOT_ACT_SPOT) + $LIVREUR_JAMES_OFFSET_X, _
            NavClass_SpotFeetY($NAV_SPOT_ACT_SPOT) + $LIVREUR_JAMES_OFFSET_Y, $fX, $fY)
EndFunc

; Position monde correspondant a la position courante sur l'axe du couloir.
Func Livreur_GetCorridorAnchor(ByRef $fX, ByRef $fY)
    Local $fLineX = 0.0
    Local $fLineY = 0.0
    Livreur_NodeToAnchor($NAV_SPOT_DOOR_OUTSIDE, $fLineX, $fLineY)
    $fX = $fLineX + ($g_fLivreurK * $LIVREUR_AXIS_DX)
    $fY = $fLineY + ($g_fLivreurK * $LIVREUR_AXIS_DY)
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func Livreur_Reset()
    NavMover_Free($g_iLivreurMover)
    $g_iLivreurMover = -1
    $g_iLivreurState = $LIVREUR_STATE_NONE
    $g_fLivreurK = $LIVREUR_K_SPAWN
    $g_bLivreurHasParcel = True
    $g_bLivreurFacingRight = True
    $g_bLivreurFacingBack = False
    $g_iLivreurWalkFrame = 0
    $g_hLivreurWalkTimer = 0
    $g_bLivreurWalking = False
    $g_hLivreurPhaseTimer = 0
    $g_bLivreurBlinking = False
    $g_hLivreurBlinkTimer = 0
    $g_sLivreurSayText = ""
    $g_hLivreurSayTimer = 0
    Livreur_CloseDoor()
EndFunc

Func Livreur_IsActive()
    Return ($g_iLivreurState <> $LIVREUR_STATE_NONE)
EndFunc

; Vrai quand le livreur marche (couloir ou salle) : les seules phases pilotees
; par le delta de frame, donc les seules qui avancent en accelere quand les
; animations sont coupees (US #1075, Anim_StepStaging). L'attente a la porte et
; les fondus sont mesures a l'horloge murale.
Func Livreur_IsMoving()
    Switch $g_iLivreurState
        Case $LIVREUR_STATE_CORRIDOR_IN, $LIVREUR_STATE_WALK_IN, $LIVREUR_STATE_WALK_OUT, $LIVREUR_STATE_CORRIDOR_OUT
            Return True
    EndSwitch
    Return False
EndFunc

; Ouverture / fermeture de la porte de la salle. Le SFX et le petit tremblement
; d'ecran sont poses par TeacherCutscene_SetFlag sur changement reel du flag :
; rien a jouer ici.
Func Livreur_OpenDoor()
    If $g_bLivreurDoorOpen Then
        Return
    EndIf
    $g_bLivreurDoorOpen = True
    TeacherCutscene_SetFlag("school_intro_door_open", 1)
EndFunc

Func Livreur_CloseDoor()
    If Not $g_bLivreurDoorOpen Then
        Return
    EndIf
    $g_bLivreurDoorOpen = False
    TeacherCutscene_SetFlag("school_intro_door_open", 0)
EndFunc

; ============================================================================
; Declenchement (BuyPopup_HandleClick)
; ============================================================================

; Lance la livraison du pack valide. Retourne False si la mise en scene ne peut
; pas jouer (hors ecole, cinematique deja en cours, livraison deja en cours,
; quantite nulle) : l'appelant credite alors la quantite immediatement, comme
; avant cette US.
Func Livreur_TryStart($iItemIndex, $iQty, $iItemId)
    If Not Scene_IsSchool() Then Return False
    If Livreur_IsActive() Then Return False
    If TeacherCutscene_IsActive() Then Return False
    If Teacher_HasSpecialAnimation() Then Return False
    If Int($iQty) <= 0 Then Return False

    Livreur_Reset()
    $g_iLivreurItemIndex = Int($iItemIndex)
    $g_iLivreurItemQty = Int($iQty)
    $g_bLivreurItemsCredited = False

    ; La selection HUD est soldee des le clic (comme SkillCast) : elle resterait
    ; sinon surlignee pendant tout l'aller-retour de James.
    Hud_ClearSelection()

    Local $aSteps = Livreur_BuildSteps($iItemId)
    TeacherCutscene_Start($aSteps, "Livreur_OnCutsceneEnd")
    Return True
EndFunc

; Nom de l'objet achete, tel que l'attend le ::word:: de [T_Exclamation].
Func Livreur_GetItemName($iItemId)
    Return String(Items_GetValueById($iItemId, $ITEM_DEF_NAME, ""))
EndFunc

; Replique du livreur : groupe aleatoire m_deliverN, N = grade en cours plafonne
; a $LIVREUR_MAX_DELIVER_GRADE (grade 4 et plus -> m_deliver4).
Func Livreur_GetDeliverLine()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then
        $iGrade = 1
    ElseIf $iGrade > $LIVREUR_MAX_DELIVER_GRADE Then
        $iGrade = $LIVREUR_MAX_DELIVER_GRADE
    EndIf
    Return L10n_Random("m_deliver" & $iGrade)
EndFunc

; Cinematique de James. Le livreur est lance par le step CALL Livreur_CbBegin et
; avance seul : seul le WAIT_CALL synchronise les deux.
; Une fois le livreur arrive, la remise suit l'original (L_Bought en classe,
; Manager.hx l. 5333, issue #1138) : SceneScoreBook_LivreurDeliver.
Func Livreur_BuildSteps($iItemId)
    Local $sSayLine = L10n_Get("T_Exclamation", __L10n_P("word", Livreur_GetItemName($iItemId)))

    Local $aSteps[16][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_ACT_SPOT)
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/45__SFX_windShort.wav")
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM_RANGE, $JAMES_ANIM_BACK_FINGER_COOL, 0, $LIVREUR_FINGER_HOLD_FRAME, _
            $LIVREUR_FINGER_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SAY, $sSayLine, $LIVREUR_SAY_MS, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $LIVREUR_WAIT_AFTER_SAY_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Livreur_CbBegin")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "Livreur_HasReachedJames", $LIVREUR_WAIT_TIMEOUT_MS)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LivreurDeliver")
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

; Fin de la cinematique de James : le livreur, lui, continue son chemin de
; retour tout seul (Livreur_Update). Filet de securite sur le credit, au cas ou
; la cinematique aurait ete interrompue avant le step CALL.
Func Livreur_OnCutsceneEnd()
    SceneScore_End()
    Livreur_CreditItems()
    Teacher_StopSpecialAnimation()
EndFunc

; ============================================================================
; Wrappers TCS_CALL (le moteur passe toujours quatre arguments)
; ============================================================================

Func Livreur_CbBegin($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iLivreurState = $LIVREUR_STATE_CORRIDOR_IN
    $g_fLivreurK = $LIVREUR_K_SPAWN
    $g_bLivreurHasParcel = True
    $g_bLivreurFacingBack = False
    $g_bLivreurFacingRight = False
    $g_iLivreurWalkFrame = 0
    $g_hLivreurWalkTimer = TimerInit()
    $g_bLivreurWalking = True
    Livreur_ArmBlinkTimer()
    Livreur_GetCorridorAnchor($g_fLivreurX, $g_fLivreurY)
EndFunc

Func Livreur_CbSay($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Livreur_Say(Livreur_GetDeliverLine())
EndFunc

Func Livreur_CbDropParcel($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Le colis disparait : le livreur repasse tout seul sur ses lignes sans
    ; colis (Livreur_ResolveRow).
    $g_bLivreurHasParcel = False
EndFunc

Func Livreur_CbLeave($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iLivreurState <> $LIVREUR_STATE_DELIVER Then
        Return
    EndIf
    Livreur_GetDoorAnchor($g_fLivreurTargetX, $g_fLivreurTargetY)
    $g_iLivreurState = $LIVREUR_STATE_WALK_OUT
    Livreur_BeginRoomWalk()
EndFunc

Func Livreur_CbCreditItems($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Livreur_CreditItems()
EndFunc

; Credit effectif de la quantite achetee (au debut de JAMES_ANIM_POCKET).
; Idempotent : le filet de fin de cinematique peut le rappeler.
Func Livreur_CreditItems()
    If $g_bLivreurItemsCredited Then
        Return
    EndIf
    $g_bLivreurItemsCredited = True
    If $g_iLivreurItemIndex < 0 Or $g_iLivreurItemQty <= 0 Then
        Return
    EndIf
    Scene_SetProfItemCount($g_iLivreurItemIndex, Scene_GetProfItemCount($g_iLivreurItemIndex) + $g_iLivreurItemQty)
    $g_iLivreurItemIndex = -1
    $g_iLivreurItemQty = 0
EndFunc

; Step WAIT_CALL : le livreur est arrive a cote de James.
Func Livreur_HasReachedJames()
    Return ($g_iLivreurState = $LIVREUR_STATE_DELIVER)
EndFunc

; ============================================================================
; Bulle de replique
; ============================================================================

Func Livreur_Say($sText)
    $sText = String($sText)
    If $sText = "" Then
        Return
    EndIf
    $g_sLivreurSayText = $sText
    $g_hLivreurSayTimer = TimerInit()
    $g_iLivreurSayMs = TeacherCutscene_SayDurationMs($sText)
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Livreur_Update()
    If $g_iLivreurState = $LIVREUR_STATE_NONE Then
        Return
    EndIf
    ; Changement de scene en pleine livraison : on solde tout (rien de persiste)
    ; sans oublier de crediter l'objet paye.
    If Not Scene_IsSchool() Then
        Livreur_CreditItems()
        Livreur_Reset()
        Return
    EndIf

    Switch $g_iLivreurState
        Case $LIVREUR_STATE_CORRIDOR_IN
            Livreur_UpdateCorridor(-1)
        Case $LIVREUR_STATE_DOOR_WAIT
            Livreur_UpdateDoorWait()
        Case $LIVREUR_STATE_FADE_IN
            Livreur_UpdateFadeIn()
        Case $LIVREUR_STATE_WALK_IN, $LIVREUR_STATE_WALK_OUT
            Livreur_UpdateRoomWalk()
        Case $LIVREUR_STATE_DELIVER
            $g_bLivreurWalking = False
        Case $LIVREUR_STATE_FADE_OUT
            Livreur_UpdateFadeOut()
        Case $LIVREUR_STATE_CORRIDOR_OUT
            Livreur_UpdateCorridor(1)
    EndSwitch

    Livreur_UpdateWalkFrame()
    Livreur_UpdateBlink()
EndFunc

; Descente ($iDirection = -1) ou remontee ($iDirection = 1) du couloir. A
; l'aller, l'arrivee devant la porte l'ouvre ; au retour, la sortie du champ
; solde la livraison.
Func Livreur_UpdateCorridor($iDirection)
    Local $fStartX = $g_fLivreurX
    Local $fStartY = $g_fLivreurY

    $g_fLivreurK += $iDirection * $LIVREUR_SPEED_K * $g_tEngine[$ENGINE_DELTA_MS]
    If $iDirection < 0 And $g_fLivreurK <= $LIVREUR_K_DOOR Then
        $g_fLivreurK = $LIVREUR_K_DOOR
    ElseIf $iDirection > 0 And $g_fLivreurK >= $LIVREUR_K_OUT Then
        $g_fLivreurK = $LIVREUR_K_OUT
    EndIf
    Livreur_GetCorridorAnchor($g_fLivreurX, $g_fLivreurY)
    Livreur_ApplyMotion($g_fLivreurX - $fStartX, $g_fLivreurY - $fStartY)

    If $iDirection < 0 And $g_fLivreurK <= $LIVREUR_K_DOOR Then
        ; Devant la porte : elle s'ouvre, il patiente le temps du battant.
        $g_iLivreurState = $LIVREUR_STATE_DOOR_WAIT
        $g_bLivreurWalking = False
        $g_hLivreurPhaseTimer = TimerInit()
        Livreur_OpenDoor()
    ElseIf $iDirection > 0 And $g_fLivreurK >= $LIVREUR_K_OUT Then
        Livreur_Reset()
    EndIf
EndFunc

Func Livreur_UpdateDoorWait()
    If TimerDiff($g_hLivreurPhaseTimer) < $LIVREUR_DOOR_OPEN_MS Then
        Return
    EndIf
    ; Teleportation en fondu cote classe, comme James a l'arrivee en cours.
    Livreur_GetDoorAnchor($g_fLivreurX, $g_fLivreurY)
    $g_iLivreurState = $LIVREUR_STATE_FADE_IN
    $g_hLivreurPhaseTimer = TimerInit()
EndFunc

Func Livreur_UpdateFadeIn()
    If TimerDiff($g_hLivreurPhaseTimer) < $LIVREUR_FADE_MS Then
        Return
    EndIf
    Livreur_GetDeliverAnchor($g_fLivreurTargetX, $g_fLivreurTargetY)
    $g_iLivreurState = $LIVREUR_STATE_WALK_IN
    Livreur_BeginRoomWalk()
EndFunc

Func Livreur_UpdateFadeOut()
    If TimerDiff($g_hLivreurPhaseTimer) < $LIVREUR_FADE_MS Then
        Return
    EndIf
    ; Il refranchit la porte : elle se referme, et il remonte le couloir.
    Livreur_CloseDoor()
    $g_fLivreurK = $LIVREUR_K_DOOR
    Livreur_GetCorridorAnchor($g_fLivreurX, $g_fLivreurY)
    $g_iLivreurState = $LIVREUR_STATE_CORRIDOR_OUT
    $g_bLivreurWalking = True
EndFunc

; Deplacement en salle vers la cible courante (poste de remise a l'aller, porte
; au retour).
; Deplacement en salle vers la cible courante (poste de remise a l'aller, porte
; au retour), dans la grille de la classe (US #1160) : A* des acteurs (spf) et
; deplacement case a case a la vitesse du livreur de l'original (0.3).
Func Livreur_BeginRoomWalk()
    If Not NavMover_IsValid($g_iLivreurMover) Then
        $g_iLivreurMover = NavMover_Create($NAV_SPEED_LIVREUR, $NAV_MIN_SPEED_ISO)
    EndIf
    Local $fFromX = 0, $fFromY = 0
    NavClass_FeetToCase($g_fLivreurX - $LIVREUR_FEET_TO_ANCHOR_X, $g_fLivreurY - $LIVREUR_FEET_TO_ANCHOR_Y, $fFromX, $fFromY)
    ; A l'aller : la case a gauche de James, a x 0.6 ; au retour : la porte, a
    ; x 0.8 (US #1161).
    Local $iToX = 0, $iToY = 0
    Local $fMul = $SMR_LIVREUR_EXIT_MUL
    If $g_iLivreurState = $LIVREUR_STATE_WALK_IN Then
        Local $iTeacherX = 0, $iTeacherY = 0
        NavClass_GetTeacherCell($iTeacherX, $iTeacherY)
        SceneMoveRules_LivreurDeliverCell($iTeacherX, $iTeacherY, $iToX, $iToY)
        $fMul = $SMR_LIVREUR_DELIVER_MUL
    Else
        NavClass_SpotCell($NAV_SPOT_EXIT, $iToX, $iToY)
    EndIf
    NavClass_MoverGoto($g_iLivreurMover, $fFromX, $fFromY, $iToX, $iToY, $NAV_ACTOR_OTHER, $fMul)
    $g_bLivreurWalking = True
EndFunc

; Vitesse du livreur qui marche dans la salle (cases par image), 0 sinon : la
; poussiere au sol (US #1163).
Func Livreur_GetRoomWalkSpeed()
    If $g_iLivreurState <> $LIVREUR_STATE_WALK_IN And $g_iLivreurState <> $LIVREUR_STATE_WALK_OUT Then Return 0
    If Not NavMover_IsMoving($g_iLivreurMover) Then Return 0
    Return NavMover_GetCurrentSpeed($g_iLivreurMover)
EndFunc

; Point des pieds du livreur, en coordonnees monde.
Func Livreur_GetFeetWorld(ByRef $fX, ByRef $fY)
    $fX = $g_fLivreurX - $LIVREUR_FEET_TO_ANCHOR_X
    $fY = $g_fLivreurY - $LIVREUR_FEET_TO_ANCHOR_Y
EndFunc

Func Livreur_UpdateRoomWalk()
    Local $fStartX = $g_fLivreurX
    Local $fStartY = $g_fLivreurY
    If NavMover_IsMoving($g_iLivreurMover) Then
        NavMover_Update($g_iLivreurMover, NavClass_GetDeltaMs())
    EndIf
    Local $fX = 0, $fY = 0
    NavMover_GetPos($g_iLivreurMover, $fX, $fY)
    Local $fFeetX = 0, $fFeetY = 0
    NavClass_CaseToFeet($fX, $fY, $fFeetX, $fFeetY)
    $g_fLivreurX = $fFeetX + $LIVREUR_FEET_TO_ANCHOR_X
    $g_fLivreurY = $fFeetY + $LIVREUR_FEET_TO_ANCHOR_Y
    Livreur_ApplyMotion($g_fLivreurX - $fStartX, $g_fLivreurY - $fStartY)
    If Not NavMover_IsMoving($g_iLivreurMover) Then Livreur_OnRoomWalkArrived()
EndFunc

Func Livreur_OnRoomWalkArrived()
    $g_bLivreurWalking = False
    If $g_iLivreurState = $LIVREUR_STATE_WALK_IN Then
        ; Face a James pour la remise (il s'arrete a sa gauche).
        $g_bLivreurFacingBack = False
        $g_bLivreurFacingRight = ($g_fLivreurX <= $g_tScene[$SCENE_PROF_X])
        $g_iLivreurState = $LIVREUR_STATE_DELIVER
        Return
    EndIf
    $g_iLivreurState = $LIVREUR_STATE_FADE_OUT
    $g_hLivreurPhaseTimer = TimerInit()
EndFunc

; Oriente le sprite d'apres le deplacement de la frame : de dos seulement quand
; le mouvement remonte franchement l'ecran (meme regle que l'assistant de cours).
Func Livreur_ApplyMotion($fDx, $fDy)
    $g_bLivreurWalking = (Abs($fDx) > 0.001 Or Abs($fDy) > 0.001)
    If Not $g_bLivreurWalking Then
        Return
    EndIf
    If $fDy < -0.01 And Abs($fDy) >= Abs($fDx) * 0.5 Then
        $g_bLivreurFacingBack = True
    ElseIf $fDy > 0.01 Then
        $g_bLivreurFacingBack = False
    EndIf
    If $fDx > 0.01 Then
        $g_bLivreurFacingRight = True
    ElseIf $fDx < -0.01 Then
        $g_bLivreurFacingRight = False
    EndIf
EndFunc

Func Livreur_UpdateWalkFrame()
    If Not $g_bLivreurWalking Then
        $g_iLivreurWalkFrame = 0
        Return
    EndIf
    If $g_hLivreurWalkTimer = 0 Then
        $g_hLivreurWalkTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hLivreurWalkTimer) < $LIVREUR_WALK_FRAME_MS Then
        Return
    EndIf
    $g_hLivreurWalkTimer = TimerInit()
    $g_iLivreurWalkFrame = Mod($g_iLivreurWalkFrame + 1, $LIVREUR_WALK_FRAME_COUNT)
EndFunc

Func Livreur_ArmBlinkTimer()
    $g_hLivreurBlinkTimer = TimerInit()
    $g_iLivreurBlinkDelayMs = Random($LIVREUR_BLINK_MIN_MS, $LIVREUR_BLINK_MAX_MS, 1)
    $g_bLivreurBlinking = False
EndFunc

; Clignement occasionnel : les yeux fermes sont poses sur la tete de face le
; temps de $LIVREUR_BLINK_DURATION_MS, puis le delai est retire au hasard.
Func Livreur_UpdateBlink()
    If $g_hLivreurBlinkTimer = 0 Then
        Livreur_ArmBlinkTimer()
        Return
    EndIf
    If $g_bLivreurBlinking Then
        If TimerDiff($g_hLivreurBlinkTimer) >= $LIVREUR_BLINK_DURATION_MS Then
            Livreur_ArmBlinkTimer()
        EndIf
        Return
    EndIf
    If TimerDiff($g_hLivreurBlinkTimer) >= $g_iLivreurBlinkDelayMs Then
        $g_bLivreurBlinking = True
        $g_hLivreurBlinkTimer = TimerInit()
    EndIf
EndFunc

; ============================================================================
; Rendu
; ============================================================================

; Dans le couloir : dessine juste apres le decor, donc DERRIERE le mur de la
; salle de cours (celui qui porte la porte), quelle que soit la salle active.
Func Livreur_IsInCorridor()
    Switch $g_iLivreurState
        Case $LIVREUR_STATE_CORRIDOR_IN, $LIVREUR_STATE_DOOR_WAIT, $LIVREUR_STATE_CORRIDOR_OUT
            Return True
    EndSwitch
    Return False
EndFunc

; En salle : intercale dans le tri de profondeur de la classe.
Func Livreur_IsInRoom()
    Switch $g_iLivreurState
        Case $LIVREUR_STATE_FADE_IN, $LIVREUR_STATE_WALK_IN, $LIVREUR_STATE_DELIVER, _
                $LIVREUR_STATE_WALK_OUT, $LIVREUR_STATE_FADE_OUT
            Return True
    EndSwitch
    Return False
EndFunc

; Cle de profondeur : meme convention que les eleves en deplacement (#583).
Func Livreur_GetDepthY()
    Return $g_fLivreurY + $STUDENT_WALK_DEPTH_OFFSET
EndFunc

Func Livreur_GetWorldX()
    Return $g_fLivreurX
EndFunc

; Alpha courant : fondu d'apparition a la porte a l'aller, fondu de disparition
; au retour.
Func Livreur_GetAlpha()
    Local $fAlpha = 1.0
    If $g_iLivreurState = $LIVREUR_STATE_FADE_IN Then
        $fAlpha = TimerDiff($g_hLivreurPhaseTimer) / $LIVREUR_FADE_MS
    ElseIf $g_iLivreurState = $LIVREUR_STATE_FADE_OUT Then
        $fAlpha = 1.0 - (TimerDiff($g_hLivreurPhaseTimer) / $LIVREUR_FADE_MS)
    EndIf
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf
    Return $fAlpha
EndFunc

; Ligne de la feuille a dessiner : marche ou pose, de dos ou de face, avec ou
; sans colis (le colis n'existe qu'a l'aller, donc de face).
Func Livreur_ResolveRow()
    If $g_bLivreurHasParcel Then
        Return ($g_bLivreurWalking ? $LIVREUR_ROW_WALK_FACE_PARCEL : $LIVREUR_ROW_STAND_FACE_PARCEL)
    EndIf
    If $g_bLivreurFacingBack Then
        Return ($g_bLivreurWalking ? $LIVREUR_ROW_WALK_BACK : $LIVREUR_ROW_STAND_BACK)
    EndIf
    Return ($g_bLivreurWalking ? $LIVREUR_ROW_WALK_FACE : $LIVREUR_ROW_STAND_FACE)
EndFunc

Func Livreur_DrawCorridor($hGraphics)
    If $hGraphics = 0 Or Not Livreur_IsInCorridor() Then
        Return
    EndIf
    Livreur_DrawSprite($hGraphics, 1.0)
EndFunc

; Acteur de la passe triee en profondeur (Render_DrawDepthSortedClassroom).
Func Livreur_Draw()
    If Not Livreur_IsInRoom() Then
        Return
    EndIf
    Livreur_DrawSprite($g_tEngine[$ENGINE_LOGICAL_GFX], Livreur_GetAlpha())
EndFunc

; Composite complet a la position courante : ombre, corps, tete, yeux fermes
; (clignement, de face seulement) et colis. Le sprite est cale sur l'ancre comme
; le composite eleve : centre en ancre+7, bas du sprite en ancre+21.
Func Livreur_DrawSprite($hGraphics, $fAlpha)
    Local $hSheet = Livreur_GetSheet()
    If $hSheet = 0 Or $fAlpha <= 0.01 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($g_fLivreurX)
    Local $iScreenY = Render_WorldToScreenY($g_fLivreurY)
    Local $iDstX = $iScreenX + Render_ScaledOffset(7 - Int($LIVREUR_FRAME_W / 2))
    Local $iDstY = $iScreenY + Render_ScaledOffset(21 - $LIVREUR_FRAME_H)
    Local $iDstW = Render_ScaledSize($LIVREUR_FRAME_W)
    Local $iDstH = Render_ScaledSize($LIVREUR_FRAME_H)

    ; Ombre au sol, hors du miroir de flip (issue #690).
    Render_DrawCharacterShadow($hGraphics, $iScreenX + Render_ScaledOffset(7), _
            $iScreenY + Render_ScaledOffset(21), $fAlpha)

    ; Feuille orientee a DROITE : miroir horizontal pour regarder a gauche
    ; (autour du centre du sprite, patron des eleves #583).
    Local $bFlip = (Not $g_bLivreurFacingRight)
    Local $iMirrorTranslateX = ($iDstX * 2) + $iDstW
    If $bFlip Then
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    EndIf

    Local $iRow = Livreur_ResolveRow()
    Livreur_BlitFaded($hGraphics, $hSheet, $g_iLivreurWalkFrame * $LIVREUR_FRAME_W, $iRow * $LIVREUR_FRAME_H, _
            $LIVREUR_FRAME_W, $LIVREUR_FRAME_H, $iDstX, $iDstY, $iDstW, $iDstH, $fAlpha)

    ; Tete posee par-dessus le corps, orientee comme lui.
    Local $iHeadAsset = ($g_bLivreurFacingBack ? $ASSET_LIVREUR_TETE_BACK : $ASSET_LIVREUR_TETE)
    Local $iHeadOffsetX = ($g_bLivreurFacingBack ? $LIVREUR_HEAD_BACK_OFFSET_X : $LIVREUR_HEAD_OFFSET_X)
    Local $iHeadOffsetY = ($g_bLivreurFacingBack ? $LIVREUR_HEAD_BACK_OFFSET_Y : $LIVREUR_HEAD_OFFSET_Y)
    Livreur_BlitAssetFaded($hGraphics, $iHeadAsset, _
            $iDstX + Render_ScaledOffset($iHeadOffsetX), $iDstY + Render_ScaledOffset($iHeadOffsetY), $fAlpha)

    ; Yeux fermes pendant un clignement : uniquement sur la tete de face, les
    ; yeux ouverts faisant deja partie de la tete.
    If $g_bLivreurBlinking And Not $g_bLivreurFacingBack Then
        Livreur_BlitAssetFaded($hGraphics, $ASSET_LIVREUR_YEUX, _
                $iDstX + Render_ScaledOffset($LIVREUR_HEAD_OFFSET_X + $LIVREUR_EYES_OFFSET_X), _
                $iDstY + Render_ScaledOffset($LIVREUR_HEAD_OFFSET_Y + $LIVREUR_EYES_OFFSET_Y), $fAlpha)
    EndIf

    ; Colis tenu devant lui, tant qu'il ne l'a pas remis.
    If $g_bLivreurHasParcel Then
        Livreur_BlitAssetFaded($hGraphics, $ASSET_LIVREUR_COLI, _
                $iDstX + Render_ScaledOffset($LIVREUR_PARCEL_OFFSET_X), _
                $iDstY + Render_ScaledOffset($LIVREUR_PARCEL_OFFSET_Y), $fAlpha)
    EndIf

    If $bFlip Then
        ; Inverse du miroir plutot que ResetTransform (#703) : preserve un
        ; transform exterieur (shake de scene) au lieu de l'ecraser.
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
        _GDIPlus_GraphicsTranslateTransform($hGraphics, -$iMirrorTranslateX, 0)
    EndIf
EndFunc

; Blit d'une cellule de feuille avec l'alpha courant (handle d'attributs
; partage, issue #737 : ne pas le disposer).
Func Livreur_BlitFaded($hGraphics, $hImage, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, $iDstW, $iDstH, $fAlpha)
    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, $iDstW, $iDstH)
        Return
    EndIf
    Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
    If $hAttributes = 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, $iDstW, $iDstH)
        Return
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, $iDstW, $iDstH, $hAttributes)
EndFunc

; Blit d'un petit asset entier (tete, yeux, colis) a l'echelle du monde. Les
; dimensions sont mesurees une seule fois par asset : _GDIPlus_ImageGetWidth/
; Height sont deux DllCall, et ce blit tourne par frame pendant toute la
; livraison.
Func Livreur_BlitAssetFaded($hGraphics, $iAsset, $iDstX, $iDstY, $fAlpha)
    If $iAsset <= 0 Or $iAsset >= UBound($g_aAssets) Then
        Return
    EndIf
    Local $hImage = $g_aAssets[$iAsset]
    If $hImage = 0 Then
        Return
    EndIf

    Local $iW = 0
    Local $iH = 0
    If Not Livreur_GetAssetSize($iAsset, $hImage, $iW, $iH) Then
        Return
    EndIf
    Livreur_BlitFaded($hGraphics, $hImage, 0, 0, $iW, $iH, $iDstX, $iDstY, _
            Render_ScaledSize($iW), Render_ScaledSize($iH), $fAlpha)
EndFunc

; Dimensions memoisees d'un asset du livreur (tete, tete de dos, yeux, colis).
Func Livreur_GetAssetSize($iAsset, $hImage, ByRef $iW, ByRef $iH)
    For $i = 0 To UBound($g_aLivreurAssetSizes) - 1
        If Int($g_aLivreurAssetSizes[$i][0]) = $iAsset Then
            $iW = Int($g_aLivreurAssetSizes[$i][1])
            $iH = Int($g_aLivreurAssetSizes[$i][2])
            Return ($iW > 0 And $iH > 0)
        EndIf
    Next

    $iW = _GDIPlus_ImageGetWidth($hImage)
    $iH = _GDIPlus_ImageGetHeight($hImage)
    Local $iSlot = UBound($g_aLivreurAssetSizes)
    ReDim $g_aLivreurAssetSizes[$iSlot + 1][3]
    $g_aLivreurAssetSizes[$iSlot][0] = $iAsset
    $g_aLivreurAssetSizes[$iSlot][1] = $iW
    $g_aLivreurAssetSizes[$iSlot][2] = $iH
    Return ($iW > 0 And $iH > 0)
EndFunc

; Bulle de replique, hors tri de profondeur (couche des textes flottants), sur
; le meme patron que celle de l'assistant de cours.
Func Livreur_DrawOverlays($hGraphics)
    If $hGraphics = 0 Or $g_sLivreurSayText = "" Then
        Return
    EndIf
    If TimerDiff($g_hLivreurSayTimer) >= $g_iLivreurSayMs Then
        $g_sLivreurSayText = ""
        Return
    EndIf
    If Not Livreur_IsInRoom() Then
        Return
    EndIf

    Local $iAnchorX = Render_WorldToScreenX($g_fLivreurX) + Render_ScaledOffset(7)
    Local $iAnchorY = Render_WorldToScreenY($g_fLivreurY) + Render_ScaledOffset(21 - $LIVREUR_FRAME_H)
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY - 4, $g_sLivreurSayText, _
            $TCS_SAY_BG_COLOR, True, $TCS_SAY_BORDER_COLOR, True, $TCS_SAY_TEXT_COLOR, 2, $TCS_SAY_BELOW_EXTRA_Y)
EndFunc

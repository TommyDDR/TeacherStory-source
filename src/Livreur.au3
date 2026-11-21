#include-once
#include <GDIPlus.au3>

; ============================================================================
; Livreur de packs d'objets (US #830, hors classe depuis l'issue #1211)
; ----------------------------------------------------------------------------
; A la validation d'un pack dans la popup d'achat (BuyPopup_HandleClick), le
; budget est debite tout de suite et cette mise en scene remplace le credit
; immediat de la quantite. Elle suit l'original pas a pas :
;   - le geste d'achat de James, sur place (TAction.Buy, Manager.hx l. 6344,
;     partition SceneScoreBook_Buy) : il se tourne, pointe et lance
;     [T_Exclamation] (le ::word:: est le nom de l'objet achete) ;
;   - la livraison (L_Bought, l. 5301), selon le lieu :
;       classe : le livreur descend le couloir avec un colis (meme ligne de
;       marche que le prof d'ambiance, cf. CorridorProf), la porte s'ouvre, il
;       apparait en fondu dans la salle, rejoint la case a gauche de James et
;       repart par le meme chemin (SceneScoreBook_LivreurDeliver) ;
;       maison : James va en (EXIT.x + 2, EXIT.y), le livreur apparait sur la
;       porte et avance d'une case (SceneScoreBook_LivreurHome) ;
;       salle des profs : James va en (EXIT.x, EXIT.y + 2), la porte s'ouvre, le
;       livreur avance d'une case (SceneScoreBook_LivreurStaff).
;     Sa replique [m_deliverN] depend du niveau de James (LivreurRules.au3).
;
; La quantite achetee est creditee au _onBuy de l'original (step CALL
; Livreur_CbOnBuy) : l'icone de l'objet tourne alors et reste surlignee
; (HudItemHighlight.au3).
;
; La timeline de James est une cinematique TeacherCutscene classique ; le
; livreur, lui, est un acteur autonome pilote par Livreur_Update, que la
; cinematique attend via un step WAIT_CALL. En classe, James fait l'achat sur
; la case devant le tableau (ACT_SPOT, comme toute action du prof) et n'y
; retourne qu'une fois le livreur reparti, comme le cm unique de L_Bought
; (issue #1251).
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
; Etat purement runtime (rien de persiste). En classe, les positions sont
; relatives a la salle active ; hors classe, a la grille de la piece (NavRoom).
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
; Valeurs du clip lib.Livreur de gfx.fla (issue #1251) : par rapport au corps,
; la tete est 11 px au-dessus, decalee d'1 px vers l'arriere quand il porte le
; colis (« livreur stand C » : tete en -8, corps en -7) et d'1 px vers l'avant
; sans (« livreur stand » : tete en -6) ; de dos, 12 px au-dessus.
Global Const $LIVREUR_HEAD_OFFSET_X = 7
Global Const $LIVREUR_HEAD_OFFSET_Y = 10
Global Const $LIVREUR_HEAD_PARCEL_OFFSET_X = 5
Global Const $LIVREUR_HEAD_PARCEL_OFFSET_Y = 10
Global Const $LIVREUR_HEAD_BACK_OFFSET_X = 6
Global Const $LIVREUR_HEAD_BACK_OFFSET_Y = 9
; Yeux fermes, poses sur la tete DE FACE uniquement (les yeux ouverts font
; deja partie de livreur-tete.png) : « yeux clignes livreur » est a (+5, +7)
; de la tete dans les deux clips.
Global Const $LIVREUR_EYES_OFFSET_X = 5
Global Const $LIVREUR_EYES_OFFSET_Y = 7
Global Const $LIVREUR_BLINK_MIN_MS = 2000
Global Const $LIVREUR_BLINK_MAX_MS = 6000
Global Const $LIVREUR_BLINK_DURATION_MS = 120

; Colis tenu a deux mains devant lui (overlay, cf. plus haut) : 4 px devant et
; 2 px au-dessus du corps (coli.png en (-3, -17), corps en (-7, -15)).
Global Const $LIVREUR_PARCEL_OFFSET_X = 10
Global Const $LIVREUR_PARCEL_OFFSET_Y = 19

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
; ancre. Cf. [[project_espaces_coordonnees_classe]]. Calee sur l'original
; (issue #1251) : l'iso du livreur pose son clip 25 px sous son point (mc.y),
; celui de James 22 px ; rapporte au point des pieds de James, son corps tombe
; ici, 1 px plus a gauche et 2 px plus haut que l'ancien (-7, -12).
Global Const $LIVREUR_FEET_TO_ANCHOR_X = -8
Global Const $LIVREUR_FEET_TO_ANCHOR_Y = -14

; --- Porte, fondu et deplacement en salle -------------------------------------
; En classe (Manager.hx l. 5328, issue #1355), arrive devant la porte :
;     end; l.updateDir(1,0); 100; openDoor(); teacher.setDir(3); 100;
;     l.fl_visible = false; 300; l.setPos(Const.EXIT); l.fl_visible = true;
;     l.gotoXY(teacher.cx-1, teacher.cy, 0.6);
; et au depart, revenu sur la porte :
;     end; l.fl_visible = false; 200; l.setPos(Const.EXIT.x-2, Const.EXIT.y);
;     l.fl_visible = true; 100; closeDoor(); 100; l.gotoXY(l.cx, l.cy-6);
; fl_visible = fondu de 250 ms (Iso.applyVisibility) : il marche pendant qu'il
; apparait. Hors classe, il disparait sur la porte de la maison en 250 ms.
Global Const $LIVREUR_DOOR_OPEN_AT_MS = 100
Global Const $LIVREUR_DOOR_HIDE_AT_MS = 200
Global Const $LIVREUR_DOOR_ENTER_AT_MS = 500
Global Const $LIVREUR_EXIT_SHOW_AT_MS = 200
Global Const $LIVREUR_EXIT_CLOSE_AT_MS = 300
Global Const $LIVREUR_EXIT_LEAVE_AT_MS = 400
Global Const $LIVREUR_VISIBILITY_MS = 250

; --- Cinematique de James -----------------------------------------------------
; Garde-fou du WAIT_CALL : si le livreur n'atteignait jamais James (etat de jeu
; inattendu), la cinematique reprend son cours au lieu de rester bloquee.
Global Const $LIVREUR_WAIT_TIMEOUT_MS = 30000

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
        $LIVREUR_STATE_CORRIDOR_OUT, _
        $LIVREUR_STATE_AT_EXIT, _
        $LIVREUR_STATE_DOOR_OUT ; reparu dans le couloir, la porte se ferme

; --- Etat runtime (rien de persiste) -------------------------------------------
Global $g_iLivreurState = $LIVREUR_STATE_NONE
Global $g_fLivreurK = $LIVREUR_K_SPAWN     ; position sur l'axe du couloir
Global $g_fLivreurX = 0.0                  ; ancre monde (en salle)
Global $g_fLivreurY = 0.0
; Mover de la grille de la classe (US #1160) qui porte la marche en salle.
Global $g_iLivreurMover = -1
Global $g_bLivreurHasParcel = True
Global $g_bLivreurFacingRight = True       ; feuille orientee a droite
Global $g_bLivreurFacingBack = False
Global $g_iLivreurWalkFrame = 0
Global $g_hLivreurWalkTimer = 0
Global $g_bLivreurWalking = False          ; a bouge sur la derniere frame
Global $g_hLivreurPhaseTimer = 0           ; porte / fondu en cours
; Fondu fl_visible en cours : alpha de depart, cible, et son depart (0 : aucun).
Global $g_fLivreurAlphaFrom = 1.0
Global $g_fLivreurAlphaTo = 1.0
Global $g_hLivreurAlphaTimer = 0
Global $g_bLivreurDoorOpen = False
Global $g_hLivreurBlinkTimer = 0
Global $g_iLivreurBlinkDelayMs = 0
Global $g_bLivreurBlinking = False
Global $g_sLivreurSayText = ""
Global $g_hLivreurSayTimer = 0
Global $g_iLivreurSayMs = 0
; Achat en cours : slot HUD, objet, quantite due, et credit deja applique ou non.
Global $g_iLivreurItemIndex = -1
Global $g_iLivreurItemId = -1
Global $g_iLivreurItemQty = 0
Global $g_bLivreurItemsCredited = True
; Lieu de la livraison ($LIVREUR_PLACE_*) et scene ou elle a commence : un
; changement de scene en pleine livraison la solde.
Global $g_iLivreurPlace = $LIVREUR_PLACE_CLASS
Global $g_iLivreurSceneType = -1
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
    $g_fLivreurAlphaFrom = 1.0
    $g_fLivreurAlphaTo = 1.0
    $g_hLivreurAlphaTimer = 0
    $g_bLivreurBlinking = False
    $g_hLivreurBlinkTimer = 0
    $g_sLivreurSayText = ""
    $g_hLivreurSayTimer = 0
    Livreur_CloseDoor()
EndFunc

Func Livreur_IsActive()
    Return ($g_iLivreurState <> $LIVREUR_STATE_NONE)
EndFunc

; Le livreur est reparti (predicat de WAIT_CALL de la cinematique de James).
Func Livreur_IsGone()
    Return Not Livreur_IsActive()
EndFunc

; Livraison hors classe (maison, salle des profs).
Func Livreur_IsRoomMode()
    Return ($g_iLivreurPlace <> $LIVREUR_PLACE_CLASS)
EndFunc

; Lieu de l'achat pour la scene active, -1 si on ne peut pas y acheter.
Func Livreur_GetScenePlace()
    If Scene_IsSchool() Then Return $LIVREUR_PLACE_CLASS
    If Scene_IsHome() Then Return $LIVREUR_PLACE_HOME
    If Scene_IsStaffRoom() Then Return $LIVREUR_PLACE_STAFF
    Return -1
EndFunc

; Porte de la piece hors classe (Const.EXIT).
Func Livreur_GetRoomExitCell(ByRef $iX, ByRef $iY)
    If $g_iLivreurPlace = $LIVREUR_PLACE_HOME Then
        $iX = $NAV_HOME_EXIT_X
        $iY = $NAV_HOME_EXIT_Y
    Else
        $iX = $NAV_STAFF_EXIT_X
        $iY = $NAV_STAFF_EXIT_Y
    EndIf
EndFunc

; Case de remise du livreur hors classe.
Func Livreur_GetRoomDeliverCell(ByRef $iX, ByRef $iY)
    Local $iExitX = 0, $iExitY = 0
    Livreur_GetRoomExitCell($iExitX, $iExitY)
    Local $iTeacherX = 0, $iTeacherY = 0
    SceneMoveRules_LivreurRoomCells(($g_iLivreurPlace = $LIVREUR_PLACE_HOME), $iExitX, $iExitY, _
            $iTeacherX, $iTeacherY, $iX, $iY)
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
; pas jouer (hors des trois lieux, cinematique deja en cours, livraison deja en
; cours, quantite nulle) : l'appelant credite alors la quantite immediatement.
Func Livreur_TryStart($iItemIndex, $iQty, $iItemId)
    Local $iPlace = Livreur_GetScenePlace()
    If $iPlace < 0 Then Return False
    If Livreur_IsActive() Then Return False
    If TeacherCutscene_IsActive() Then Return False
    If Teacher_HasSpecialAnimation() Then Return False
    If Int($iQty) <= 0 Then Return False

    Livreur_Reset()
    $g_iLivreurPlace = $iPlace
    $g_iLivreurSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    $g_iLivreurItemIndex = Int($iItemIndex)
    $g_iLivreurItemId = Int($iItemId)
    $g_iLivreurItemQty = Int($iQty)
    $g_bLivreurItemsCredited = False

    ; La selection HUD est soldee des le clic (comme SkillCast) : elle resterait
    ; sinon surlignee pendant toute la livraison.
    Hud_ClearSelection()

    Local $aSteps = Livreur_BuildSteps($iPlace)
    TeacherCutscene_Start($aSteps, "Livreur_OnCutsceneEnd")
    Return True
EndFunc

; Nom de l'objet achete, tel que l'attend le ::word:: de [T_Exclamation].
Func Livreur_GetItemName($iItemId)
    Return String(Items_GetValueById($iItemId, $ITEM_DEF_NAME, ""))
EndFunc

; Replique du livreur : groupe aleatoire m_deliverN selon le niveau de James
; (iso/Livreur.sayDelivered).
Func Livreur_GetDeliverLine()
    Return L10n_Random(LivreurRules_DeliverGroup(Int($g_tScene[$SCENE_PROF_LEVEL])))
EndFunc

; Cinematique de James : le geste d'achat (TAction.Buy), puis la livraison du
; lieu (L_Bought). En classe, le livreur est lance par le step CALL
; Livreur_CbBegin et avance seul : seul le WAIT_CALL synchronise les deux. Hors
; classe, James gagne d'abord sa case (300; teacher.gotoXY(...) > end;) et la
; partition du lieu pilote le livreur.
Func Livreur_BuildSteps($iPlace)
    Local $iPyjama = ($iPlace = $LIVREUR_PLACE_HOME And $g_bHomePyjama) ? 1 : 0

    Local $aSteps[16][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    ; En classe, toute action du prof (sauf objet et Plus de choix) commence par
    ; teacher.goto(Const.ACT_SPOT) > end (L_TeacherAction, Manager.hx l. 4985) :
    ; James quitte le tableau pour la case devant, cote eleves (issue #1251).
    If $iPlace = $LIVREUR_PLACE_CLASS Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_ACT_SPOT)
    EndIf
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_Buy", $iPlace, $iPyjama)
    Switch $iPlace
        Case $LIVREUR_PLACE_HOME
            SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
            SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_LIVREUR)
            SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LivreurHome", $iPyjama)
        Case $LIVREUR_PLACE_STAFF
            SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
            SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_LIVREUR)
            SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LivreurStaff")
        Case Else
            SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Livreur_CbBegin")
            SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "Livreur_HasReachedJames", $LIVREUR_WAIT_TIMEOUT_MS)
            SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LivreurDeliver")
            ; Le cm de L_Bought deroule aussi le depart du livreur : James garde
            ; son regard (setDir(0)) jusqu'a ce que la porte se referme, puis
            ; onBeginTurn le renvoie ecrire au tableau (teacher.goto(BOARD)).
            SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "Livreur_IsGone", $LIVREUR_WAIT_TIMEOUT_MS)
            SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
    EndSwitch
    SceneScore_AddSettle($aSteps, $iRow)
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

; Hors classe (L_Bought Home / HQ) : l.setPos(Const.EXIT) puis
; l.gotoXY(case de remise) > end. Il apparait sur la porte, sans fondu.
Func Livreur_CbBeginRoom($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bLivreurHasParcel = True
    $g_bLivreurFacingBack = False
    $g_bLivreurFacingRight = False
    $g_iLivreurWalkFrame = 0
    $g_hLivreurWalkTimer = TimerInit()
    Livreur_ArmBlinkTimer()
    If Not NavMover_IsValid($g_iLivreurMover) Then
        $g_iLivreurMover = NavMover_Create($NAV_SPEED_LIVREUR, $NAV_MIN_SPEED_ISO)
    EndIf
    Local $iExitX = 0, $iExitY = 0
    Livreur_GetRoomExitCell($iExitX, $iExitY)
    NavMover_PlaceCell($g_iLivreurMover, $iExitX, $iExitY)
    Livreur_SyncFromMover()
    $g_iLivreurState = $LIVREUR_STATE_WALK_IN
    Livreur_BeginRoomWalk()
EndFunc

Func Livreur_CbSay($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Livreur_Say(Livreur_GetDeliverLine())
EndFunc

; Geste d'achat : t.say(Tx.T_Exclamation({_word:odata.name})).
Func Livreur_CbSayBuy($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Anim_IsMuted() Then Return
    Local $sLine = L10n_Get("T_Exclamation", __L10n_P("word", Livreur_GetItemName($g_iLivreurItemId)))
    If $sLine = "" Then Return
    TeacherCutscene_ShowSayBubble($sLine, TeacherCutscene_SayDurationMs($sLine))
EndFunc

Func Livreur_CbDropParcel($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Le colis disparait : le livreur repasse tout seul sur ses lignes sans
    ; colis (Livreur_ResolveRow).
    $g_bLivreurHasParcel = False
EndFunc

; l.ambiant(); l.goto(Const.EXIT) : la bulle s'efface et il repart.
Func Livreur_CbLeave($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iLivreurState <> $LIVREUR_STATE_DELIVER Then
        Return
    EndIf
    $g_sLivreurSayText = ""
    $g_iLivreurState = $LIVREUR_STATE_WALK_OUT
    Livreur_BeginRoomWalk()
EndFunc

; Hors classe, revenu sur la porte : l.fl_visible = false a la maison (fondu de
; 250 ms), l.destroy() direct en salle des profs.
Func Livreur_CbHide($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iLivreurState <> $LIVREUR_STATE_AT_EXIT Then
        Return
    EndIf
    If $g_iLivreurPlace = $LIVREUR_PLACE_HOME Then
        $g_iLivreurState = $LIVREUR_STATE_FADE_OUT
        $g_hLivreurPhaseTimer = TimerInit()
        Livreur_SetVisible(False)
        Return
    EndIf
    Livreur_Reset()
EndFunc

; _onBuy de l'original : la quantite arrive, l'icone de l'objet tourne et reste
; surlignee.
Func Livreur_CbOnBuy($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Livreur_CreditItems()
EndFunc

; Credit effectif de la quantite achetee (_onBuy). Idempotent : le filet de fin
; de cinematique peut le rappeler.
Func Livreur_CreditItems()
    If $g_bLivreurItemsCredited Then
        Return
    EndIf
    $g_bLivreurItemsCredited = True
    If $g_iLivreurItemIndex < 0 Or $g_iLivreurItemQty <= 0 Then
        Return
    EndIf
    Local $iIndex = $g_iLivreurItemIndex
    Scene_SetProfItemCount($iIndex, Scene_GetProfItemCount($iIndex) + $g_iLivreurItemQty)
    $g_iLivreurItemIndex = -1
    $g_iLivreurItemQty = 0
    ; mainBar.shuffleAnim(id); mainBar.getAction(id).setHighlight(true);
    HudItemHighlight_Set($iIndex)
    Local $aReels[1] = [$iIndex]
    SkillRoulette_StartSlots($HUD_SLOT_ITEM, $aReels)
EndFunc

; Step WAIT_CALL : le livreur est arrive a cote de James.
Func Livreur_HasReachedJames()
    Return ($g_iLivreurState = $LIVREUR_STATE_DELIVER)
EndFunc

; Hors classe : il est revenu sur la porte (ou a deja disparu).
Func Livreur_IsAtExit()
    Return ($g_iLivreurState = $LIVREUR_STATE_AT_EXIT Or $g_iLivreurState = $LIVREUR_STATE_NONE)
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
    ; l.sayDelivered() : une bulle d'ambiance (Iso.ambiant, issue #1291).
    $g_iLivreurSayMs = BubbleRules_AmbiantMs($sText)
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
    If Int($g_tScene[$SCENE_ACTIVE_TYPE]) <> $g_iLivreurSceneType Then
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
        Case $LIVREUR_STATE_DELIVER, $LIVREUR_STATE_AT_EXIT
            $g_bLivreurWalking = False
        Case $LIVREUR_STATE_FADE_OUT
            Livreur_UpdateFadeOut()
        Case $LIVREUR_STATE_DOOR_OUT
            Livreur_UpdateDoorOut()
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
        ; Devant la porte : il se tourne vers elle (updateDir(1,0)), elle
        ; s'ouvre 100 ms plus tard (Livreur_UpdateDoorWait).
        $g_iLivreurState = $LIVREUR_STATE_DOOR_WAIT
        $g_bLivreurWalking = False
        $g_bLivreurFacingBack = False
        $g_bLivreurFacingRight = True
        $g_hLivreurPhaseTimer = TimerInit()
    ElseIf $iDirection > 0 And $g_fLivreurK >= $LIVREUR_K_OUT Then
        Livreur_Reset()
    EndIf
EndFunc

; Devant la porte : 100 ms, elle s'ouvre ; 100 ms, il disparait ; 300 ms, il
; reparait sur la porte cote classe et marche aussitot vers James.
Func Livreur_UpdateDoorWait()
    Local $fMs = TimerDiff($g_hLivreurPhaseTimer)
    If $fMs >= $LIVREUR_DOOR_OPEN_AT_MS Then Livreur_OpenDoor()
    If $fMs >= $LIVREUR_DOOR_HIDE_AT_MS And $g_fLivreurAlphaTo > 0 Then Livreur_SetVisible(False)
    If $fMs < $LIVREUR_DOOR_ENTER_AT_MS Then Return
    Livreur_GetDoorAnchor($g_fLivreurX, $g_fLivreurY)
    Livreur_SetVisible(True)
    $g_iLivreurState = $LIVREUR_STATE_WALK_IN
    Livreur_BeginRoomWalk()
EndFunc

; Plus emprunte (l'apparition court pendant la marche) : par securite, il
; repart vers James.
Func Livreur_UpdateFadeIn()
    $g_iLivreurState = $LIVREUR_STATE_WALK_IN
    Livreur_BeginRoomWalk()
EndFunc

; Revenu sur la porte, il disparait. Hors classe, le fondu l'efface
; (l.destroy()) ; en classe, 200 ms plus tard, il reparait dans le couloir.
Func Livreur_UpdateFadeOut()
    If Livreur_IsRoomMode() Then
        If TimerDiff($g_hLivreurPhaseTimer) >= $LIVREUR_VISIBILITY_MS Then Livreur_Reset()
        Return
    EndIf
    If TimerDiff($g_hLivreurPhaseTimer) < $LIVREUR_EXIT_SHOW_AT_MS Then Return
    $g_fLivreurK = $LIVREUR_K_DOOR
    Livreur_GetCorridorAnchor($g_fLivreurX, $g_fLivreurY)
    Livreur_SetVisible(True)
    $g_iLivreurState = $LIVREUR_STATE_DOOR_OUT
    $g_bLivreurWalking = False
EndFunc

; Dans le couloir : 100 ms, la porte se referme ; 100 ms, il remonte le couloir.
Func Livreur_UpdateDoorOut()
    Local $fMs = TimerDiff($g_hLivreurPhaseTimer)
    If $fMs >= $LIVREUR_EXIT_CLOSE_AT_MS Then Livreur_CloseDoor()
    If $fMs < $LIVREUR_EXIT_LEAVE_AT_MS Then Return
    $g_iLivreurState = $LIVREUR_STATE_CORRIDOR_OUT
    $g_bLivreurWalking = True
EndFunc

; l.fl_visible = $bVisible : fondu de 250 ms depuis l'alpha courant (apparition
; en TEaseOut, disparition lineaire). Animations coupees : d'un coup.
Func Livreur_SetVisible($bVisible)
    $g_fLivreurAlphaFrom = Livreur_GetAlpha()
    $g_fLivreurAlphaTo = ($bVisible ? 1.0 : 0.0)
    $g_hLivreurAlphaTimer = TimerInit()
    If Anim_IsDisabled() Then
        $g_fLivreurAlphaFrom = $g_fLivreurAlphaTo
        $g_hLivreurAlphaTimer = 0
    EndIf
EndFunc

; Deplacement en salle vers la cible courante (poste de remise a l'aller, porte
; au retour), dans la grille de la classe (US #1160) : A* des acteurs (spf) et
; deplacement case a case a la vitesse du livreur de l'original (0.3).
Func Livreur_BeginRoomWalk()
    If Not NavMover_IsValid($g_iLivreurMover) Then
        $g_iLivreurMover = NavMover_Create($NAV_SPEED_LIVREUR, $NAV_MIN_SPEED_ISO)
    EndIf
    Local $fFromX = 0, $fFromY = 0
    NavClass_FeetToCase($g_fLivreurX - $LIVREUR_FEET_TO_ANCHOR_X, $g_fLivreurY - $LIVREUR_FEET_TO_ANCHOR_Y, $fFromX, $fFromY)
    ; En classe, a l'aller : la case a gauche de James, a x 0.6 ; au retour : la
    ; porte, a x 0.8 (US #1161). Hors classe : une case depuis la porte, puis
    ; retour, a vitesse normale (issue #1211).
    Local $iToX = 0, $iToY = 0
    Local $fMul = $SMR_LIVREUR_EXIT_MUL
    If Livreur_IsRoomMode() Then
        $fMul = 1.0
        If $g_iLivreurState = $LIVREUR_STATE_WALK_IN Then
            Livreur_GetRoomDeliverCell($iToX, $iToY)
        Else
            Livreur_GetRoomExitCell($iToX, $iToY)
        EndIf
    ElseIf $g_iLivreurState = $LIVREUR_STATE_WALK_IN Then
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
    Livreur_SyncFromMover()
    Livreur_ApplyMotion($g_fLivreurX - $fStartX, $g_fLivreurY - $fStartY)
    If Not NavMover_IsMoving($g_iLivreurMover) Then Livreur_OnRoomWalkArrived()
EndFunc

; Position du sprite d'apres celle du mover dans la grille de la salle active.
Func Livreur_SyncFromMover()
    Local $fX = 0, $fY = 0
    If Not NavMover_GetPos($g_iLivreurMover, $fX, $fY) Then Return
    Local $fFeetX = 0, $fFeetY = 0
    NavClass_CaseToFeet($fX, $fY, $fFeetX, $fFeetY)
    $g_fLivreurX = $fFeetX + $LIVREUR_FEET_TO_ANCHOR_X
    $g_fLivreurY = $fFeetY + $LIVREUR_FEET_TO_ANCHOR_Y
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
    ; Hors classe, il attend sur la porte que la partition le fasse disparaitre.
    If Livreur_IsRoomMode() Then
        $g_iLivreurState = $LIVREUR_STATE_AT_EXIT
        Return
    EndIf
    $g_iLivreurState = $LIVREUR_STATE_FADE_OUT
    $g_hLivreurPhaseTimer = TimerInit()
    Livreur_SetVisible(False)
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
    If Livreur_IsRoomMode() Then Return False
    Switch $g_iLivreurState
        Case $LIVREUR_STATE_CORRIDOR_IN, $LIVREUR_STATE_DOOR_WAIT, $LIVREUR_STATE_DOOR_OUT, $LIVREUR_STATE_CORRIDOR_OUT
            Return True
    EndSwitch
    Return False
EndFunc

; En salle : intercale dans le tri de profondeur de la classe.
Func Livreur_IsInRoom()
    Switch $g_iLivreurState
        Case $LIVREUR_STATE_FADE_IN, $LIVREUR_STATE_WALK_IN, $LIVREUR_STATE_DELIVER, _
                $LIVREUR_STATE_WALK_OUT, $LIVREUR_STATE_FADE_OUT, $LIVREUR_STATE_AT_EXIT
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

; Alpha courant : le fondu fl_visible en cours (Livreur_SetVisible).
Func Livreur_GetAlpha()
    If $g_hLivreurAlphaTimer = 0 Then Return $g_fLivreurAlphaTo
    Local $fT = TimerDiff($g_hLivreurAlphaTimer) / $LIVREUR_VISIBILITY_MS
    If $fT >= 1 Then
        $g_fLivreurAlphaFrom = $g_fLivreurAlphaTo
        $g_hLivreurAlphaTimer = 0
        Return $g_fLivreurAlphaTo
    EndIf
    Return SceneScoreRules_VisibilityAlpha($g_fLivreurAlphaFrom, $g_fLivreurAlphaTo, $fT)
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
    Livreur_DrawSprite($hGraphics, Livreur_GetAlpha())
EndFunc

; Acteur de la passe triee en profondeur (Render_DrawDepthSortedClassroom).
Func Livreur_Draw()
    If Livreur_IsRoomMode() Or Not Livreur_IsInRoom() Then
        Return
    EndIf
    Livreur_DrawSprite($g_tEngine[$ENGINE_LOGICAL_GFX], Livreur_GetAlpha())
EndFunc

; Hors classe : dessine avant James ($bFront = False) ou apres lui, selon que
; James le cache ou non (meme tri au sol que Peggy).
Func Livreur_DrawInRoom($hGraphics, $bFront)
    If $hGraphics = 0 Or Not Livreur_IsRoomMode() Or Not Livreur_IsInRoom() Then
        Return
    EndIf
    If Livreur_IsInFrontOfTeacher() <> $bFront Then Return
    Livreur_DrawSprite($hGraphics, Livreur_GetAlpha())
EndFunc

Func Livreur_IsInFrontOfTeacher()
    Render_EnsureTeacherSortCache()
    Local $fFeetX = 0, $fFeetY = 0
    Livreur_GetFeetWorld($fFeetX, $fFeetY)
    Return (Render_CompareGroundSegments( _
            $g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], _
            $fFeetX - 5, $fFeetY, $fFeetX + 7, $fFeetY) < 0)
EndFunc

; Composite complet a la position courante : ombre, corps, tete, yeux fermes
; (clignement, de face seulement) et colis. Le sprite est cale sur l'ancre comme
; le composite eleve : centre en ancre+7, bas du sprite en ancre+21.
Func Livreur_DrawSprite($hGraphics, $fAlpha)
    Livreur_DrawSpriteAt($hGraphics, $g_fLivreurX, $g_fLivreurY, Livreur_ResolveRow(), $g_iLivreurWalkFrame, _
            $g_bLivreurFacingBack, $g_bLivreurHasParcel, $g_bLivreurBlinking, Not $g_bLivreurFacingRight, $fAlpha)
EndFunc

; Composite du livreur a l'ancre monde ($fX, $fY) : ligne $iRow de la feuille,
; image $iFrame, de dos ou de face, avec ou sans colis, yeux fermes, regard a
; gauche ($bFlip). Partage par la livraison et le bestiaire du forum (#1266).
Func Livreur_DrawSpriteAt($hGraphics, $fX, $fY, $iRow, $iFrame, $bFacingBack, $bHasParcel, $bBlinking, $bFlip, $fAlpha)
    Local $hSheet = Livreur_GetSheet()
    If $hSheet = 0 Or $fAlpha <= 0.01 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($fX)
    Local $iScreenY = Render_WorldToScreenY($fY)
    Local $iDstX = $iScreenX + Render_ScaledOffset(7 - Int($LIVREUR_FRAME_W / 2))
    Local $iDstY = $iScreenY + Render_ScaledOffset(21 - $LIVREUR_FRAME_H)
    Local $iDstW = Render_ScaledSize($LIVREUR_FRAME_W)
    Local $iDstH = Render_ScaledSize($LIVREUR_FRAME_H)

    ; Ombre au sol, hors du miroir de flip (issue #690). Iso.setShadow la pose au
    ; meme point pour tous les acteurs (shadow.y = 22) : la meme place sous les
    ; pieds que celle de James (issue #1251).
    Render_DrawCharacterShadow($hGraphics, _
            $iScreenX + Render_ScaledOffset($JAMES_OMBRE_OFFSET_X - $LIVREUR_FEET_TO_ANCHOR_X), _
            $iScreenY + Render_ScaledOffset($JAMES_OMBRE_OFFSET_Y - $LIVREUR_FEET_TO_ANCHOR_Y), $fAlpha)

    ; Feuille orientee a DROITE : miroir horizontal pour regarder a gauche
    ; (autour du centre du sprite, patron des eleves #583).
    Local $iMirrorTranslateX = ($iDstX * 2) + $iDstW
    If $bFlip Then
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    EndIf

    Livreur_BlitFaded($hGraphics, $hSheet, $iFrame * $LIVREUR_FRAME_W, $iRow * $LIVREUR_FRAME_H, _
            $LIVREUR_FRAME_W, $LIVREUR_FRAME_H, $iDstX, $iDstY, $iDstW, $iDstH, $fAlpha)

    ; Tete posee par-dessus le corps, orientee comme lui.
    Local $iHeadAsset = ($bFacingBack ? $ASSET_LIVREUR_TETE_BACK : $ASSET_LIVREUR_TETE)
    Local $iHeadOffsetX = $LIVREUR_HEAD_OFFSET_X
    Local $iHeadOffsetY = $LIVREUR_HEAD_OFFSET_Y
    If $bFacingBack Then
        $iHeadOffsetX = $LIVREUR_HEAD_BACK_OFFSET_X
        $iHeadOffsetY = $LIVREUR_HEAD_BACK_OFFSET_Y
    ElseIf $bHasParcel Then
        $iHeadOffsetX = $LIVREUR_HEAD_PARCEL_OFFSET_X
        $iHeadOffsetY = $LIVREUR_HEAD_PARCEL_OFFSET_Y
    EndIf
    Livreur_BlitAssetFaded($hGraphics, $iHeadAsset, _
            $iDstX + Render_ScaledOffset($iHeadOffsetX), $iDstY + Render_ScaledOffset($iHeadOffsetY), $fAlpha)

    ; Yeux fermes pendant un clignement : uniquement sur la tete de face, les
    ; yeux ouverts faisant deja partie de la tete.
    If $bBlinking And Not $bFacingBack Then
        Livreur_BlitAssetFaded($hGraphics, $ASSET_LIVREUR_YEUX, _
                $iDstX + Render_ScaledOffset($iHeadOffsetX + $LIVREUR_EYES_OFFSET_X), _
                $iDstY + Render_ScaledOffset($iHeadOffsetY + $LIVREUR_EYES_OFFSET_Y), $fAlpha)
    EndIf

    ; Colis tenu devant lui, tant qu'il ne l'a pas remis.
    If $bHasParcel Then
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

; Bulle de replique (SpeechBubble_DrawAll) : l.ambiant(str), a gauche du
; livreur, au point de son sprite (pieds - 24), headY = 0.
Func Livreur_SubmitSayBubble()
    If $g_sLivreurSayText = "" Then Return
    If TimerDiff($g_hLivreurSayTimer) >= $g_iLivreurSayMs Then
        $g_sLivreurSayText = ""
        Return
    EndIf
    If Not Livreur_IsInRoom() Then Return
    Local $fFeetX = 0, $fFeetY = 0
    Livreur_GetFeetWorld($fFeetX, $fFeetY)
    SpeechBubble_Submit("livreur", $g_hLivreurSayTimer, $BUBBLE_KIND_AMBIANT, $g_sLivreurSayText, _
            $BUBBLE_SPEECH_DEFAULT_RGB, -1, True, Scene_IsSchool(), _
            Render_WorldToScreenX($fFeetX), Render_WorldToScreenY($fFeetY - $BUBBLE_SPRITE_ABOVE_FEET), $BUBBLE_HEAD_Y_DEFAULT)
EndFunc

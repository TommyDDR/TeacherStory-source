#include-once

; ============================================================================
; Eleve en retard (US #711)
; ----------------------------------------------------------------------------
; Au demarrage d'un cours, si au moins un eleve de la classe a acces a l'attaque
; "Baillement" (id 5) via son caractere (character_attacks), chaque eleve a 25 %
; de chances de commencer le cours EN RETARD. Un seul retardataire par cours.
;
; Un eleve en retard n'occupe aucune place (sa table de depart est liberee) et
; n'est ni dessine, ni ciblable, ni attaquant tant qu'il n'est pas entre : voir
; Student_IsLate / State_IsStudentActive (StateRuntime.au3). Son compteur
; $STUDENT_LATE_TURNS decremente a chaque tour ; a 0 il entre en cours. S'il ne
; reste plus aucun eleve ciblable avant la fin du decompte, il entre quand meme
; (forcage), pour que le cours reste jouable.
;
; L'entree en cours est une petite cinematique scriptee (TeacherCutscene) : 3
; "toc" au dessus de la porte, ouverture, James rejoint le repere ACT_SPOT et tape
; du pied, puis un billet de retard (assets/images/www/billet_retard.png) est
; affiche par dessus un voile sombre avec le nom de l'eleve et un motif tire au
; hasard dans le groupe aleatoire "m_retard".
; ============================================================================

Global Const $LATE_STUDENT_YAWN_ATTACK_ID = 5
Global Const $LATE_STUDENT_ROLL_PERCENT = 25
Global Const $LATE_STUDENT_MIN_TURNS = 1
Global Const $LATE_STUDENT_MAX_TURNS = 5

; Duree du fondu d'apparition de l'eleve a la porte. Il marche ensuite a sa
; vitesse propre, dans la grille de la classe (US #1160).
Global Const $LATE_STUDENT_FADEIN_MS = 150
; NIVEAU de police du billet (police "big" 1894_big.ttf) : comme partout dans le
; projet, la police "big" prend un niveau (pas des px) converti en taille par
; Render_NormalizeFontSize (6 * 2^(niveau-1) px), cf. Render_GetBigFont /
; Render_DrawBigTextOnGraphics. Niveau 1 = 6 px, 2 = 12 px, 3 = 24 px...
Global Const $LATE_STUDENT_NOTE_FONT_SIZE = 2
; Marge (px de design) entre le texte et le bord du billet, sur les 4 cotes.
Global Const $LATE_STUDENT_NOTE_SIDE_MARGIN_TOP = 10
; Marge (px de design) entre le texte et le bord du billet, sur les 4 cotes.
Global Const $LATE_STUDENT_NOTE_SIDE_MARGIN = 5
; Interligne additionnel (px de design) entre deux segments du billet.
Global Const $LATE_STUDENT_NOTE_LINE_GAP = 26

; Etat de la cinematique d'entree en cours : l'eleve/table en attente d'etre
; assis (pose par LateStudent_SeatArrivedCall) et le contenu du billet.
Global $g_iLateStudentPendingSeatStudent = -1
Global $g_iLateStudentPendingSeatTable = -1
Global $g_bLateStudentNoteVisible = False
Global $g_sLateStudentNoteText = ""
; Etat du bouton gauche a l'affichage du billet, pour ne retirer la note que sur
; un NOUVEAU clic (front descendant->montant), pas un clic deja enfonce.
Global $g_bLateNotePrevMouseDown = False

; Acteur d'entree (US #711) : l'eleve en retard dessine comme un marcheur (bas
; anime) le temps de la mise en scene, en dehors de la passe des eleves assis.
Global Enum _
        $LATE_ENTRANCE_NONE = 0, _
        $LATE_ENTRANCE_FADEIN, _
        $LATE_ENTRANCE_MOVING, _
        $LATE_ENTRANCE_HOLD
Global $g_iLateEntranceStudent = -1
Global $g_iLateEntrancePhase = $LATE_ENTRANCE_NONE
; Demarrage differe : arme par TriggerArrival, la cinematique ne demarre (depuis
; LateStudent_Update) qu'une fois toute autre cinematique terminee.
Global $g_bLateEntranceStartPending = False
Global $g_hLateEntranceFadeTimer = 0
Global $g_fLateEntranceAlpha = 1.0
Global $g_bLateEntranceFacingRight = True
; Mover de la grille qui porte l'acteur d'entree (NavMover.au3), et son temps de
; marche (animation « walk », US #1162).
Global $g_iLateEntranceMover = -1
Global $g_fLateEntranceWalkMs = 0
; Entree d'un eleve recu (issue #1187) : la branche « newbie » de
; L_StudentGoBack, au lieu du billet de retard. Emplacement de l'objectif bonus
; (pour l'expediteur) et cadeau (index HUD du consommable, -1 sans cadeau).
Global $g_bLateEntranceNewbie = False
Global $g_iLateEntranceSlot = -1
Global $g_iLateEntranceGift = -1

; --- Tirage au demarrage du cours -------------------------------------------

; Tire eventuellement UN eleve en retard. Appele apres le placement des eleves
; dans Scene_GenerateStudents. Seuls les eleves qui ont acces a l'attaque
; Baillement (character_attacks) peuvent etre en retard : on ne tire donc que
; parmi eux (25 % chacun, premier succes retenu).
Func LateStudent_RollAtBuild()
    ; Le tirage n'a lieu qu'au DEBUT DE LA MISSION (premier cours) : les cours
    ; suivants d'une meme mission ne re-tirent pas de retardataire. Hors mission
    ; active (exploration/debug), pas de retard non plus.
    If Not Mission_HasActive() Then Return
    If Int($g_tMission[$MISSION_COURSES_ELAPSED]) <> 0 Then Return

    Local $iCount = UBound($g_aStudents)
    If $iCount < 2 Then Return

    For $i = 0 To $iCount - 1
        ; Seuls les eleves ayant l'attaque Baillement sont eligibles.
        If Not StudentAttacks_CharacterHasAttack(Int($g_aStudents[$i][$STUDENT_CHARACTER_ID]), $LATE_STUDENT_YAWN_ATTACK_ID) Then ContinueLoop
        If Random(1, 100, 1) > $LATE_STUDENT_ROLL_PERCENT Then ContinueLoop
        LateStudent_MakeLate($i, Random($LATE_STUDENT_MIN_TURNS, $LATE_STUDENT_MAX_TURNS, 1))
        Return
    Next
EndFunc

; Remet a zero les etats retard/exclu de tous les eleves : appele au demarrage
; d'un nouveau cours (Student_ResetForNewCourse) pour qu'un retardataire non
; arrive ou un exclu du cours precedent ne fuient pas dans le cours suivant
; (l'exclu redevient disponible « au prochain cours »).
Func LateStudent_ResetForNewCourse()
    For $i = 0 To UBound($g_aStudents) - 1
        $g_aStudents[$i][$STUDENT_LATE_TURNS] = 0
        $g_aStudents[$i][$STUDENT_EXCLUDED] = 0
    Next
    ; Solde toute cinematique/attente d'entree residuelle du cours precedent.
    $g_bLateEntranceStartPending = False
    $g_bLateStudentNoteVisible = False
    $g_iLateStudentPendingSeatStudent = -1
    $g_iLateStudentPendingSeatTable = -1
    LateStudent_ClearNewbie()
    LateStudent_ClearEntranceActor()
EndFunc

; Vrai tant qu'une entree (retardataire ou eleve recu) est armee ou jouee : une
; seule a la fois, leurs etats sont partages.
Func LateStudent_IsEntranceBusy()
    Return ($g_bLateEntranceStartPending Or $g_iLateStudentPendingSeatStudent >= 0)
EndFunc

; L'eleve dont l'entree est armee ou jouee, -1 sinon.
Func LateStudent_GetPendingSeatStudent()
    Return $g_iLateStudentPendingSeatStudent
EndFunc

Func LateStudent_ClearNewbie()
    $g_bLateEntranceNewbie = False
    $g_iLateEntranceSlot = -1
    $g_iLateEntranceGift = -1
EndFunc

; Appele apres la mise a 0 des PV d'un eleve (Student_HandleDefeat) : si un
; retardataire attend et que plus aucun eleve n'est ciblable, il entre tout de
; suite (sans attendre le prochain tour), pour que la salle ne reste pas vide.
Func LateStudent_OnStudentDefeated()
    Local $iStudent = LateStudent_FindPending()
    If $iStudent < 0 Then Return
    If LateStudent_ShouldForceArrival($iStudent) Then
        LateStudent_TriggerArrival($iStudent)
    EndIf
EndFunc

; Sort l'eleve $iStudent de la classe : libere sa place (qui lui sera
; reattribuee a l'entree) et arme son compteur de tours de retard.
Func LateStudent_MakeLate($iStudent, $iTurns)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iTable = Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), Int($g_aStudents[$iStudent][$STUDENT_COL]))
    If $iTable >= 0 And Int($g_aTables[$iTable][$TABLE_OCCUPANT]) = $iStudent Then
        $g_aTables[$iTable][$TABLE_OCCUPANT] = -1
    EndIf

    $g_aStudents[$iStudent][$STUDENT_SEATED] = False
    $g_aStudents[$iStudent][$STUDENT_LATE_TURNS] = $iTurns
EndFunc

; Index de l'eleve en retard en attente (-1 s'il n'y en a pas). Recalcule a la
; volee pour rester coherent apres un chargement de partie.
Func LateStudent_FindPending()
    For $i = 0 To UBound($g_aStudents) - 1
        ; Un eleve recu qui attend dehors (issue #1187) est tenu « en retard » pour
        ; rester hors jeu, mais son entree est pilotee par BonusStudent_Update.
        If Student_IsLate($i) And Not BonusStudent_IsEntryPending($i) Then Return $i
    Next
    Return -1
EndFunc

; --- Decompte des tours et arrivee ------------------------------------------

; Appele une fois par tour ecoule (Scene_ProcessTurnAdvance).
Func LateStudent_OnTurnAdvance($iTurnCount)
    If $iTurnCount <= 0 Then Return
    Local $iStudent = LateStudent_FindPending()
    If $iStudent < 0 Then Return
    ; Une entree d'eleve recu est en cours (issue #1187) : le retardataire attend
    ; le tour suivant, les etats d'entree etant partages.
    If LateStudent_IsEntranceBusy() Then Return

    ; Forcage : plus aucun eleve ciblable en classe -> il entre tout de suite.
    If LateStudent_ShouldForceArrival($iStudent) Then
        LateStudent_TriggerArrival($iStudent)
        Return
    EndIf

    Local $iRemaining = Int($g_aStudents[$iStudent][$STUDENT_LATE_TURNS]) - $iTurnCount
    If $iRemaining <= 0 Then
        LateStudent_TriggerArrival($iStudent)
    Else
        $g_aStudents[$iStudent][$STUDENT_LATE_TURNS] = $iRemaining
    EndIf
EndFunc

; True s'il ne reste plus aucun eleve ciblable (hors le retardataire lui-meme) :
; tous battus, en status critique, en retard ou exclus (State_IsStudentActive
; couvre deja retard/exclu/battu).
Func LateStudent_ShouldForceArrival($iLate)
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iLate Then ContinueLoop
        If State_IsStudentActive($i) Then Return False
    Next
    Return True
EndFunc

; Fait entrer l'eleve en retard : reserve une place libre, efface son retard,
; prepare le billet et lance la cinematique d'entree. L'eleve sera reellement
; assis par LateStudent_SeatArrivedCall (apres l'ouverture de la porte).
Func LateStudent_TriggerArrival($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_aStudents[$iStudent][$STUDENT_LATE_TURNS] = 0

    ; Place libre pour l'accueillir (typiquement sa table de depart, liberee au
    ; tirage). S'il n'y en a plus, il reste debout sur sa table logique.
    Local $iTable = LateStudent_FindFreeTable()

    $g_iLateStudentPendingSeatStudent = $iStudent
    $g_iLateStudentPendingSeatTable = $iTable
    LateStudent_BuildNoteText($iStudent)

    ; Hors scene ecole : pas de mise en scene, l'eleve s'assoit directement.
    If Not Scene_IsSchool() Then
        LateStudent_SeatArrivedCall()
        Return
    EndIf

    ; En classe : on arme le demarrage differe. LateStudent_Update lancera la
    ; cinematique des qu'aucune autre cinematique n'est active (evite d'empiler
    ; deux cinematiques quand l'arrivee est declenchee pendant un cast de skill).
    $g_bLateEntranceStartPending = True
EndFunc

; Entree d'un eleve recu (issue #1187) : meme circuit que le retardataire, avec
; la mise en scene « nouvel eleve » de l'original. $iSlot : emplacement de son
; objectif bonus, $iGift : consommable offert (-1 sans cadeau).
Func LateStudent_TriggerNewbieArrival($iStudent, $iSlot, $iGift)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    $g_bLateEntranceNewbie = True
    $g_iLateEntranceSlot = Int($iSlot)
    $g_iLateEntranceGift = Int($iGift)
    LateStudent_TriggerArrival($iStudent)
EndFunc

Func LateStudent_FindFreeTable()
    Local $iTableCount = UBound($g_aTables)
    If $iTableCount <= 0 Then Return -1
    Local $aOccupied[$iTableCount]
    For $i = 0 To $iTableCount - 1
        $aOccupied[$i] = (Int($g_aTables[$i][$TABLE_OCCUPANT]) >= 0)
    Next
    Return Scene_FindRandomFreeTableIndex($aOccupied)
EndFunc

; Assoit reellement l'eleve en attente sur la place reservee. Signature a 4
; arguments pour etre appelable via TCS_CALL (colonnes 2..5 ignorees).
Func LateStudent_SeatArrivedCall($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = $g_iLateStudentPendingSeatStudent
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iTable = $g_iLateStudentPendingSeatTable
    If $iTable >= 0 And $iTable < UBound($g_aTables) Then
        $g_aStudents[$iStudent][$STUDENT_ROW] = $g_aTables[$iTable][$TABLE_ROW]
        $g_aStudents[$iStudent][$STUDENT_COL] = $g_aTables[$iTable][$TABLE_COL]
        $g_aTables[$iTable][$TABLE_OCCUPANT] = $iStudent
        $g_aStudents[$iStudent][$STUDENT_SEATED] = True
        Scene_ApplyStudentSeatWorldPosition($iStudent)
    Else
        ; Aucune place : il reste malgre tout "present" (assis sur sa table
        ; logique courante) pour redevenir ciblable.
        $g_aStudents[$iStudent][$STUDENT_SEATED] = True
        Scene_ApplyStudentSeatWorldPosition($iStudent)
    EndIf

    $g_iLateStudentPendingSeatStudent = -1
    $g_iLateStudentPendingSeatTable = -1
    ; Solde l'acteur d'entree bespoke (idempotent) : evite un double rendu si
    ; l'eleve n'a pas passe par la marche StudentWalk (cas sans place libre).
    LateStudent_ClearEntranceActor()
EndFunc

; --- Cinematique d'entree ----------------------------------------------------
; Choreographie (US #711), pilotee par TeacherCutscene pour James + un petit
; automate par frame (LateStudent_Update) pour l'eleve :
;   3 "toc" a la porte -> ouverture (sfx) -> l'eleve apparait en fondu a la
;   porte -> marche jusqu'a trois cases devant James -> James s'avance d'une case
;   et tape du pied -> billet de retard (voile + note) -> l'eleve marche
;   jusqu'a sa place et s'assoit -> James retourne au bureau.

; Deroule de l'original (L_StudentGoBack, retardataire, Manager.hx l. 5676,
; issue #1138) :
;     knock (0.6, a gauche) ; « toc » x3 ; 300 ; James se tourne ; 1000 ;
;     openDoor() > 300 ; l'eleve apparait ; 200 >> closeDoor() ;
;     s.gotoXY(t.cx, t.cy-3) > end ; teacher.setDir(0) ; 200 ;
;     teacher.gotoXY(t.cx, t.cy-1) > end ; TA_Wait ; 600 ;
;     note(s, tg.m_retard()) > end("message") ;
;     actionSelect ; « ... » croises ; TA_PointCool ; 300 ;
;     s.seatBack(0) > end ; teacher.goto(Const.BOARD) > end ; 500.
Func LateStudent_StartEntranceCutscene()
    If $g_bLateEntranceNewbie Then Return LateStudent_StartNewbieCutscene()
    Local $iStudent = $g_iLateStudentPendingSeatStudent
    Local $aSteps[32][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_StudentKnock", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginFadeIn")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsEntranceStepDone", 3000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginWalkToNode")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbDoor", 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsEntranceStepDone", 6000)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LateFaceStudent", 0, 0, $iStudent)
    ; teacher.gotoXY(teacher.cx, teacher.cy - 1) : il s'avance d'une case vers
    ; l'eleve (US #1161).
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_RESOLVED, "NavClass_ResolveTeacherCellOffset", 0, $SMR_LATE_TEACHER_DY)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LateWait", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_NoteShowCall")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsNoteDismissed", 0)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LateTalk", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginWalkToSeat")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsSeatWalkDone", 8000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_SeatArrivedCall")
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_TeacherRest", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 500)
    SceneScore_AddEnd($aSteps, $iRow)
    ; Le callback de fin assoit l'eleve (filet) et solde l'acteur d'entree.
    TeacherCutscene_Start($aSteps, "LateStudent_EndEntrance")
EndFunc

; Entree d'un eleve recu (issue #1187), branche « newbie » de L_StudentGoBack
; (Manager.hx l. 5733) :
;     knock ... openDoor() > 300 ; l'eleve apparait ; 200 >> closeDoor() ;
;     s.gotoXY(s.cx + 1, s.cy) ; end ;
;     s.event(NewStudentAnnounce, 0x697D1A) ; s.updateDir(1, 0) ;
;     fx.charge(s, 0xB0D12C) ; 1000 >> fx.blink(s, 0xCFFF9F, 8, 3000) ;
;     powerUp02 (1, -0.6) ; 1600 ;
;     s.gotoXY(t.cx, t.cy - 3) > end ; s.updateDir(-1, 0) ; s.setAnim(SA_Grin) ;
;     teacher.setDir(0) ; 200 ; teacher.gotoXY(t.cx, t.cy - 1) ; end ;
;     TA_Wait ; 600 ;
;     sans cadeau : message(NewStudent) > end("message") ; accueil de James ;
;     avec cadeau : message(NewStudentWithGift) > end("message") ; remise ;
;     s.say() ; s.seatBack(0) > end ; teacher.goto(Const.BOARD) > end ; 500.
Func LateStudent_StartNewbieCutscene()
    Local $iStudent = $g_iLateStudentPendingSeatStudent
    Local $aSteps[40][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_StudentKnock", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginFadeIn")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsEntranceStepDone", 3000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginWalkStepIn")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbDoor", 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsEntranceStepDone", 3000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_CbFaceRight")
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_NewbieAnnounce", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginWalkToNode")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsEntranceStepDone", 6000)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_NewbieFaceTeacher", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_RESOLVED, "NavClass_ResolveTeacherCellOffset", 0, $SMR_LATE_TEACHER_DY)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_LateWait", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "BonusStudent_CbShowArrivalMessage", $g_iLateEntranceSlot, $g_iLateEntranceGift)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "MessageOverlay_IsClosed", 0)
    If $g_iLateEntranceGift >= 0 Then
        SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_NewbieGift", $g_iLateEntranceGift, 0, $iStudent)
    Else
        SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_NewbieWelcome", 0, 0, $iStudent)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "BonusStudent_CbStudentSayClear")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginWalkToSeat")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsSeatWalkDone", 8000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_SeatArrivedCall")
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_TeacherRest", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 500)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "LateStudent_EndEntrance")
EndFunc

; s.gotoXY(s.cx + 1, s.cy) : l'eleve recu fait un pas dans la salle.
Func LateStudent_BeginWalkStepIn($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iLateEntranceStudent < 0 Then Return
    If Not NavMover_IsValid($g_iLateEntranceMover) Then
        $g_iLateEntranceMover = NavMover_Create(NavClass_GetStudentSpeed($g_iLateEntranceStudent), $NAV_MIN_SPEED_STUDENT)
    EndIf
    NavMover_SetFinalInCase($g_iLateEntranceMover, -1, -1)
    Local $fX = 0, $fY = 0
    NavClass_StudentAnchorToCase(Number($g_aStudents[$g_iLateEntranceStudent][$STUDENT_WORLD_X]), _
            Number($g_aStudents[$g_iLateEntranceStudent][$STUDENT_WORLD_Y]), $fX, $fY)
    Local $iX = Int(Floor($fX + 0.5)) + 1
    Local $iY = Int(Floor($fY + 0.5))
    NavClass_EnsureGrid()
    If NavGrid_IsBlocked($iX, $iY, $NAV_ACTOR_OTHER) Then
        ; Case prise : il reste sur le seuil.
        $g_iLateEntrancePhase = $LATE_ENTRANCE_HOLD
        Return
    EndIf
    NavClass_MoverGoto($g_iLateEntranceMover, $fX, $fY, $iX, $iY, $NAV_ACTOR_OTHER)
    $g_fLateEntranceWalkMs = 0
    LateStudent_StartMove()
EndFunc

; s.updateDir(1, 0) : l'eleve recu se tourne vers la classe pour l'annonce.
Func LateStudent_CbFaceRight($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bLateEntranceFacingRight = True
EndFunc

; Ancre d'eleve posee sur un repere de la classe ($NAV_SPOT_*).
Func LateStudent_SpotAnchor($iSpot, ByRef $fX, ByRef $fY)
    NavClass_SpotStudentAnchor($iSpot, $fX, $fY)
EndFunc

; Place l'acteur d'entree a la porte, invisible, et demarre le fondu.
Func LateStudent_BeginFadeIn($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = $g_iLateStudentPendingSeatStudent
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $fX = 0, $fY = 0
    LateStudent_SpotAnchor($NAV_SPOT_EXIT, $fX, $fY)
    $g_aStudents[$iStudent][$STUDENT_WORLD_X] = $fX
    $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $fY
    $g_aStudents[$iStudent][$STUDENT_SEATED] = False

    $g_iLateEntranceStudent = $iStudent
    $g_bLateEntranceFacingRight = True
    $g_fLateEntranceAlpha = 0.0
    $g_hLateEntranceFadeTimer = TimerInit()
    $g_iLateEntrancePhase = $LATE_ENTRANCE_FADEIN
EndFunc

Func LateStudent_BeginWalkToNode($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iLateEntranceStudent < 0 Then Return
    ; L'eleve avance dans la salle a sa vitesse propre (US #1161).
    If Not NavMover_IsValid($g_iLateEntranceMover) Then
        $g_iLateEntranceMover = NavMover_Create(NavClass_GetStudentSpeed($g_iLateEntranceStudent), $NAV_MIN_SPEED_STUDENT)
    EndIf
    NavMover_SetFinalInCase($g_iLateEntranceMover, -1, -1)
    Local $fX = 0, $fY = 0
    NavClass_StudentAnchorToCase(Number($g_aStudents[$g_iLateEntranceStudent][$STUDENT_WORLD_X]), _
            Number($g_aStudents[$g_iLateEntranceStudent][$STUDENT_WORLD_Y]), $fX, $fY)
    ; s.gotoXY(teacher.cx, teacher.cy - 3) : trois cases devant James.
    Local $iTeacherX = 0, $iTeacherY = 0
    NavClass_GetTeacherCell($iTeacherX, $iTeacherY)
    Local $iX = 0, $iY = 0
    SceneMoveRules_LateStudentCell($iTeacherX, $iTeacherY, $iX, $iY)
    ; Case prise par une table : il s'arrete devant elle, vers James.
    NavClass_EnsureGrid()
    While $iY < $iTeacherY And NavGrid_IsBlocked($iX, $iY, $NAV_ACTOR_OTHER)
        $iY += 1
    WEnd
    NavClass_MoverGoto($g_iLateEntranceMover, $fX, $fY, $iX, $iY, $NAV_ACTOR_OTHER)
    $g_fLateEntranceWalkMs = 0
    LateStudent_StartMove()
EndFunc

; Rejoint sa place via le patron de marche habituel (comme une sortie de cours,
; mais a l'envers : couloir de la colonne la plus proche, puis rangee, puis
; chaise) en confiant l'animation au systeme StudentWalk. On sort donc de
; l'acteur d'entree bespoke pour devenir un vrai marcheur.
Func LateStudent_BeginWalkToSeat($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = $g_iLateStudentPendingSeatStudent
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iTable = $g_iLateStudentPendingSeatTable
    If $iTable < 0 Or $iTable >= UBound($g_aTables) Then
        ; Pas de place : on s'arrete la, l'eleve sera assis par le filet de fin.
        $g_iLateEntrancePhase = $LATE_ENTRANCE_HOLD
        Return
    EndIf

    ; Reserve la place (row/col + occupant) puis lance la marche depuis la
    ; position visuelle courante ; l'eleve reste debout (SEATED = False) jusqu'a
    ; l'assise finale (LateStudent_SeatArrivedCall).
    $g_aStudents[$iStudent][$STUDENT_ROW] = $g_aTables[$iTable][$TABLE_ROW]
    $g_aStudents[$iStudent][$STUDENT_COL] = $g_aTables[$iTable][$TABLE_COL]
    $g_aTables[$iTable][$TABLE_OCCUPANT] = $iStudent
    $g_aStudents[$iStudent][$STUDENT_SEATED] = False

    ; Sort de l'acteur d'entree bespoke : StudentWalk prend le relais du rendu.
    LateStudent_ClearEntranceActor()

    ; s.seatBack(0) : il regagne sa place au plancher de sa vitesse (US #1161).
    If Not LateStudent_StartSeatWalk($iStudent, $SMR_SEAT_BACK_FLOOR_MUL) Then
        ; Echec du calcul de trajet : assise directe au tour suivant.
        LateStudent_SeatArrivedCall()
    EndIf
EndFunc

; Trajet d'entree vers la place, garanti "colonne libre d'abord, puis rangee"
; (l'eleve ne coupe jamais a travers une table) : contrairement a
; StudentWalk_Start, on emprunte TOUJOURS une allee libre, meme quand le depart
; et le siege sont dans la meme bande de rangees (sinon StudentWalk ferait une
; diagonale directe qui traverse la table). On reutilise les primitives de
; StudentWalk (squelette grille -> waypoints arrondis -> marcheur).
; Trajet d'entree vers la place : la marche de tout eleve vers son siege, dans
; la grille de la classe (s.seatBack()).
Func LateStudent_StartSeatWalk($iStudent, $fMul = 1.0)
    Return StudentWalk_Start($iStudent, $fMul)
EndFunc

Func LateStudent_StartMove()
    If $g_iLateEntranceStudent < 0 Then Return
    $g_fLateEntranceAlpha = 1.0
    $g_iLateEntrancePhase = $LATE_ENTRANCE_MOVING
EndFunc

; Renvoie True quand l'etape en cours (fondu ou marche bespoke) est terminee.
Func LateStudent_IsEntranceStepDone()
    Return ($g_iLateEntrancePhase = $LATE_ENTRANCE_HOLD)
EndFunc

; Renvoie True pendant la marche bespoke de l'entree. Le fondu, lui, n'en fait
; pas partie : il est mesure a l'horloge murale et n'avance pas en accelere
; (animations coupees, US #1075, Anim_StepStaging).
Func LateStudent_IsEntranceWalking()
    Return ($g_iLateEntranceStudent >= 0 And $g_iLateEntrancePhase = $LATE_ENTRANCE_MOVING)
EndFunc

; Renvoie True quand la marche vers la place (systeme StudentWalk) est finie.
Func LateStudent_IsSeatWalkDone()
    Local $iStudent = $g_iLateStudentPendingSeatStudent
    If $iStudent < 0 Then Return True
    Return (Not StudentWalk_IsWalking($iStudent))
EndFunc

; Automate par frame : deroule fondu puis deplacement vers la cible.
Func LateStudent_Update()
    ; Demarrage differe de la cinematique d'entree (voir TriggerArrival).
    If $g_bLateEntranceStartPending And Scene_IsSchool() And Not TeacherCutscene_IsActive() Then
        $g_bLateEntranceStartPending = False
        LateStudent_StartEntranceCutscene()
    EndIf

    If $g_iLateEntranceStudent < 0 Then Return
    Local $iStudent = $g_iLateEntranceStudent
    If $iStudent >= UBound($g_aStudents) Then
        LateStudent_ClearEntranceActor()
        Return
    EndIf

    Switch $g_iLateEntrancePhase
        Case $LATE_ENTRANCE_FADEIN
            Local $fT = TimerDiff($g_hLateEntranceFadeTimer) / $LATE_STUDENT_FADEIN_MS
            If $fT >= 1.0 Then
                $g_fLateEntranceAlpha = 1.0
                $g_iLateEntrancePhase = $LATE_ENTRANCE_HOLD
            Else
                $g_fLateEntranceAlpha = $fT
            EndIf

        Case $LATE_ENTRANCE_MOVING
            If NavMover_IsMoving($g_iLateEntranceMover) Then
                $g_fLateEntranceWalkMs += NavClass_GetDeltaMs()
                NavMover_Update($g_iLateEntranceMover, NavClass_GetDeltaMs())
                Local $iDx = 0, $iDy = 0
                NavMover_GetDir($g_iLateEntranceMover, $iDx, $iDy)
                If $iDx - $iDy <> 0 Then $g_bLateEntranceFacingRight = ($iDx - $iDy > 0)
            EndIf
            ; Position ecrite meme a l'arret (pose directe, animations coupees).
            Local $fX = 0, $fY = 0
            If NavMover_GetPos($g_iLateEntranceMover, $fX, $fY) Then
                Local $fAnchorX = 0, $fAnchorY = 0
                NavClass_CaseToStudentAnchor($fX, $fY, $fAnchorX, $fAnchorY)
                $g_aStudents[$iStudent][$STUDENT_WORLD_X] = $fAnchorX
                $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $fAnchorY
            EndIf
            If Not NavMover_IsMoving($g_iLateEntranceMover) Then
                ; Arrive devant James : il s'arrete et regarde a gauche
                ; (vers James / la classe) pendant l'affichage du billet.
                $g_bLateEntranceFacingRight = False
                $g_iLateEntrancePhase = $LATE_ENTRANCE_HOLD
            EndIf
    EndSwitch
EndFunc

; Fin de cinematique (callback TeacherCutscene) : assoit l'eleve et solde
; l'acteur d'entree.
Func LateStudent_EndEntrance()
    SceneScore_End()
    ; Filet : la porte ne reste pas ouverte si la cinematique a ete coupee.
    SceneScore_CbDoor(0, 0)
    LateStudent_SeatArrivedCall()
    LateStudent_ClearEntranceActor()
    ; Message d'arrivee d'un eleve recu laisse ouvert par une coupure.
    If $g_bLateEntranceNewbie Then MessageOverlay_Close()
    LateStudent_ClearNewbie()
EndFunc

Func LateStudent_ClearEntranceActor()
    NavMover_Free($g_iLateEntranceMover)
    $g_iLateEntranceMover = -1
    $g_iLateEntranceStudent = -1
    $g_iLateEntrancePhase = $LATE_ENTRANCE_NONE
    $g_fLateEntranceAlpha = 1.0
EndFunc

; --- Accessoires acteur d'entree (rendu) ------------------------------------

Func LateStudent_IsEntranceActor($iStudent)
    Return ($g_iLateEntranceStudent >= 0 And $iStudent = $g_iLateEntranceStudent)
EndFunc

; Vitesse de l'acteur d'entree a la derniere image (cases par image).
Func LateStudent_GetEntranceSpeed()
    Return NavMover_GetCurrentSpeed($g_iLateEntranceMover)
EndFunc

; Image (0..7) de l'animation « walk » de l'acteur d'entree, -1 a l'arret.
Func LateStudent_GetEntranceWalkStep($iStudent)
    If Not LateStudent_IsEntranceActor($iStudent) Then Return -1
    If $g_iLateEntrancePhase <> $LATE_ENTRANCE_MOVING Then Return -1
    If Not NavMover_IsMoving($g_iLateEntranceMover) Then Return -1
    Return WalkCadence_StudentStep($g_fLateEntranceWalkMs)
EndFunc

Func LateStudent_IsEntranceVisible()
    Return ($g_iLateEntranceStudent >= 0)
EndFunc

Func LateStudent_GetEntranceStudent()
    Return $g_iLateEntranceStudent
EndFunc

Func LateStudent_GetEntranceDepthY()
    If $g_iLateEntranceStudent < 0 Or $g_iLateEntranceStudent >= UBound($g_aStudents) Then Return 0
    Return $g_aStudents[$g_iLateEntranceStudent][$STUDENT_WORLD_Y] + $STUDENT_WALK_DEPTH_OFFSET
EndFunc

Func LateStudent_GetEntranceWorldX()
    If $g_iLateEntranceStudent < 0 Or $g_iLateEntranceStudent >= UBound($g_aStudents) Then Return 0
    Return $g_aStudents[$g_iLateEntranceStudent][$STUDENT_WORLD_X]
EndFunc

; Alpha/orientation consommes par Render_DrawWalkingStudent pour l'acteur d'entree.
Func LateStudent_GetEntranceAlpha()
    Return $g_fLateEntranceAlpha
EndFunc

Func LateStudent_IsEntranceFacingRight()
    Return $g_bLateEntranceFacingRight
EndFunc

Func LateStudent_NoteShowCall($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bLateStudentNoteVisible = True
    ; Amorce l'etat souris : un clic deja enfonce a l'apparition ne compte pas,
    ; il faut un nouvel appui pour retirer le billet.
    $g_bLateNotePrevMouseDown = (Input_IsKeyDown(0x01) <> 0)
EndFunc

Func LateStudent_NoteHideCall($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bLateStudentNoteVisible = False
EndFunc

; Attente d'un clic gauche pour retirer le billet et poursuivre la cinematique
; (WAIT_CALL, sans timeout). Retire la note sur le front montant du bouton.
Func LateStudent_IsNoteDismissed()
    Local $bDown = (Input_IsKeyDown(0x01) <> 0)
    Local $bPressEdge = ($bDown And Not $g_bLateNotePrevMouseDown)
    $g_bLateNotePrevMouseDown = $bDown
    If $bPressEdge Then
        LateStudent_NoteHideCall()
        Return True
    EndIf
    Return False
EndFunc

; Construit le texte du billet : template "LateNote" (avec ::name::) + motif
; tire au hasard dans le groupe aleatoire "m_retard".
Func LateStudent_BuildNoteText($iStudent)
    Local $sName = ""
    If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
        $sName = String($g_aStudents[$iStudent][$STUDENT_NAME])
    EndIf
    Local $sReason = L10n_Random("m_retard")

    Local $mParams[]
    $mParams["name"] = $sName
    $mParams["reason"] = $sReason
    $g_sLateStudentNoteText = L10n_Get("LateNote", $mParams)
EndFunc

; --- Rendu du billet (overlay, appele dans Render_DrawOverlays) --------------

Func LateStudent_DrawNoteOverlay($hGraphics)
    If Not $g_bLateStudentNoteVisible Then Return

    Local $iW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    ; Voile sombre plein ecran.
    Local $hScrim = _GDIPlus_BrushCreateSolid($COLOR_LATE_NOTE_SCRIM)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $iW, $iH, $hScrim)
    _GDIPlus_BrushDispose($hScrim)

    ; Billet centre.
    Local $iAsset = $g_aAssets[$ASSET_WWW_BILLET_RETARD]
    If $iAsset = 0 Then Return
    Local $iImgW = Render_ScaledSize(Render_GetAssetWidth($ASSET_WWW_BILLET_RETARD))
    Local $iImgH = Render_ScaledSize(Render_GetAssetHeight($ASSET_WWW_BILLET_RETARD))
    If $iImgW <= 0 Or $iImgH <= 0 Then Return
    Local $iImgX = Int(($iW - $iImgW) / 2)
    Local $iImgY = Int(($iH - $iImgH) / 2)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $iAsset, $iImgX, $iImgY, $iImgW, $iImgH)

    ; Texte du billet : un segment par "|", contenu dans l'image avec une marge
    ; de 5 px sur chaque cote, police manuscrite "big" (1894_big.ttf). Chaque
    ; segment est renvoye a la ligne pour tenir dans la largeur (le motif peut
    ; etre long).
    Local $iMarginTop = Render_ScaledSize($LATE_STUDENT_NOTE_SIDE_MARGIN_TOP)
    Local $iMargin = Render_ScaledSize($LATE_STUDENT_NOTE_SIDE_MARGIN)
    Local $aLines = StringSplit($g_sLateStudentNoteText, "|", 2)
    Local $iTextX = $iImgX + $iMargin
    Local $iTextY = $iImgY + $iMarginTop
    Local $iTextW = $iImgW - 2 * $iMargin
    If $iTextW < 1 Then $iTextW = 1
    LateStudent_DrawNoteLines($hGraphics, $aLines, $iTextX, $iTextY, $iTextW)
EndFunc

; Dessine les segments du billet avec la police "big" (1894_big.ttf), chacun
; renvoye a la ligne dans la largeur $iW (marges deja retranchees). La hauteur de
; chaque segment est mesuree (texte enroule) pour empiler les segments sans
; chevauchement.
Func LateStudent_DrawNoteLines($hGraphics, ByRef $aLines, $iX, $iY, $iW)
    If $g_hStringFormat = 0 Then Return
    Local $iLevel = $LATE_STUDENT_NOTE_FONT_SIZE
    ; Police "big" en cache (mecanisme du projet) : NE PAS la disposer.
    Local $hFont = Render_GetBigFont($iLevel)
    If $hFont = 0 Then Return
    Local $iGap = $LATE_STUDENT_NOTE_LINE_GAP
    Local $iFallbackH = Render_NormalizeFontSize($iLevel)

    Local $iCursorY = $iY
    For $i = 0 To UBound($aLines) - 1
        Local $sLine = $aLines[$i]
        ; Hauteur du segment une fois enroule dans la largeur du billet (le meme
        ; StringFormat partage que Render_DrawBigTextOnGraphics -> meme rendu).
        Local $iSegH = $iFallbackH
        Local $fW = 0, $fH = 0
        If Render_MeasureStringWH($hGraphics, ($sLine = "" ? " " : $sLine), $hFont, $g_hStringFormat, $iW, 4000, $fW, $fH) Then
            $iSegH = Int($fH + 0.5)
        EndIf

        Render_DrawBigTextOnGraphics($hGraphics, $sLine, $iX, $iCursorY, $iLevel, $COLOR_LATE_NOTE_TEXT, $iW, $iSegH + $iGap)
        $iCursorY += $iSegH + $iGap
    Next
EndFunc

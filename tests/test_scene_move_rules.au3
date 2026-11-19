#include-once
#include "..\src\SceneMoveRules.au3"
#include "..\src\NavGrid.au3"
#include "_assert.au3"

; Vitesses et enchainements des deplacements mis en scene en classe (US #1161) :
; multiplicateurs par mise en scene, cases visees, plancher, delais.

; Unites monde par seconde d'une vitesse en cases par image (30 images/s).
Func _Test_SmrPxPerSec($fCasesPerFrame)
    Return $fCasesPerFrame * 30 * $NAV_CASE_WORLD_LENGTH
EndFunc

Func Test_SceneMoveRules()
    _Test_Section("Deplacements mis en scene en classe (#1161)")

    ; --- James ---------------------------------------------------------------
    _eq($SMR_ARRIVAL_CORRIDOR_MUL, 1.2, "arrivee : couloir a x 1.2")
    _eq($SMR_ARRIVAL_AFTER_DOOR_MUL, 2, "arrivee : apres la porte a x 2")
    _eq($SMR_ARRIVAL_DESK_PULL_DY & "," & $SMR_ARRIVAL_DESK_PULL_MS, "-0.2,400", "arrivee : pull(0, -0.2, 400) au bureau")
    _eq($SMR_COURSE_END_EXIT_MUL, 0.6, "fin de cours : EXIT a x 0.6")
    _eq($SMR_COURSE_END_CORRIDOR_CELLS, 8, "fin de cours : couloir de 8 cases")
    _eq($SMR_DEFEAT_CORRIDOR_CELLS & "," & $SMR_DEFEAT_CORRIDOR_MUL, "5,1.5", "defaite : couloir de 5 cases a x 1.5")
    _eq(SceneMoveRules_TeacherMul($SMR_DEFEAT_CORRIDOR_MUL, True), 3, "... double en mode crazy")
    _eq(SceneMoveRules_TeacherMul($SMR_DEFEAT_EXIT_MUL, True), 2, "defaite : EXIT a x 1, double en mode crazy")
    _eq(SceneMoveRules_TeacherMul(1.2, False), 1.2, "hors crazy : le multiplicateur tel quel")
    _eq($SMR_TEACHER_GRAB_MUL, 1.5, "ramasser un objet : x 1.5")
    _eq($SMR_HARD_TEACH_MUL, 1.5, "hurler le cours : x 1.5")

    ; --- Retardataire --------------------------------------------------------
    Local $iX = 0, $iY = 0
    SceneMoveRules_LateStudentCell(6, 11, $iX, $iY)
    _eq($iX & "," & $iY, "6,8", "retardataire : (teacher.cx, teacher.cy - 3)")
    SceneMoveRules_LateTeacherCell(6, 11, $iX, $iY)
    _eq($iX & "," & $iY, "6,10", "James : (teacher.cx, teacher.cy - 1)")
    ; seatBack(0) : le plancher (0.13 case/image, ~61 unites/s), quelle que soit la
    ; vitesse propre de l'eleve.
    _eq(SceneMoveRules_FullSpeed(0.14, 0.13, $SMR_SEAT_BACK_FLOOR_MUL), 0.13, "seatBack(0) : eleve lent au plancher")
    _eq(SceneMoveRules_FullSpeed(0.23, 0.13, $SMR_SEAT_BACK_FLOOR_MUL), 0.13, "seatBack(0) : eleve rapide au plancher")
    _ok(Abs(_Test_SmrPxPerSec(0.13) - 61) < 0.5, "le plancher vaut ~61 unites/s")

    ; --- Eleves --------------------------------------------------------------
    _eq(SceneMoveRules_GoOutMul(False), 1.8, "sortie seule : x 1.8")
    _eq(SceneMoveRules_GoOutMul(True), 0.8, "sortie en pleurs : x 0.8")
    _ok(Abs(_Test_SmrPxPerSec(SceneMoveRules_FullSpeed(0.14, 0.13, 1.8)) - 118) < 1, "sortie seule : 118 unites/s pour l'eleve le plus lent")
    _ok(Abs(_Test_SmrPxPerSec(SceneMoveRules_FullSpeed(0.23, 0.13, 1.8)) - 194) < 1, "... 194 pour le plus rapide")
    ; Echange de place : goto(seat, 0.5) laisse tout eleve au plancher.
    _eq(SceneMoveRules_FullSpeed(0.23, 0.13, $SMR_SWAP_MUL), 0.13, "echange : au plancher meme le plus rapide")
    _eq($SMR_SWAP_NEXT_DELAY_MS, 200, "echange : le second part 200 ms apres le premier")
    _eq($SMR_BOARD_RETURN_DELAY_MS, 200, "retour du tableau : 200 ms")
    _eq($SMR_GRAB_ITEM_LOOK_MS & "," & $SMR_GRAB_ITEM_MUL, "500,1.5", "ramassage d'objet : 500 ms puis x 1.5")

    ; Assise a l'arrivee : s.pull(0, 0, Std.random(700)).
    _eq(SceneMoveRules_SitPullMs(0), 0, "assise : de 0 ms...")
    _eq(SceneMoveRules_SitPullMs(0.99999), 699, "... a 699 ms")
    _eq(SceneMoveRules_SitPullMs(1), 699, "... jamais 700")
    _eq(SceneMoveRules_SitPullMs(0.5), 350, "assise : au milieu, 350 ms")

    ; Glissement d'assise (issue #1295) : pull TBurnIn + recalage dans la case.
    ; Recalage d'Iso.update, une valeur par image de l'original : 0.5 -> 0.578,
    ; 0.656, 0.734, 0.812, puis saut a 0.95. Il reste donc a faire :
    Local $fFrameMs = 1000 / 30
    _eq(SceneMoveRules_SitRecalFrames(), 5, "recalage : cinq images de l'original")
    _eq(SceneMoveRules_SitRecalLeft(0), 0.45, "recalage : 0.45 case au depart")
    _ok(Abs(SceneMoveRules_SitRecalLeft($fFrameMs) - 0.372) < 0.0001, "recalage : image 1, reste 0.372")
    _ok(Abs(SceneMoveRules_SitRecalLeft(2 * $fFrameMs) - 0.294) < 0.0001, "recalage : image 2, reste 0.294")
    _ok(Abs(SceneMoveRules_SitRecalLeft(3 * $fFrameMs) - 0.216) < 0.0001, "recalage : image 3, reste 0.216")
    _ok(Abs(SceneMoveRules_SitRecalLeft(4 * $fFrameMs) - 0.138) < 0.0001, "recalage : image 4, reste 0.138")
    _eq(SceneMoveRules_SitRecalLeft(5 * $fFrameMs + 0.001), 0, "recalage : image 5, arrive (saut au but)")
    _ok(Abs(SceneMoveRules_SitRecalLeft(4.5 * $fFrameMs) - 0.069) < 0.0001, "recalage : entre les images 4 et 5, a mi-chemin du saut")
    _eq(SceneMoveRules_SitRecalLeft(1000), 0, "recalage : fini pour de bon")

    _eq(SceneMoveRules_SitPullLeft(0, 400), 1, "pull : entier au depart")
    _eq(SceneMoveRules_SitPullLeft(400, 400), 0, "pull : rendu a la fin")
    _eq(SceneMoveRules_SitPullLeft(200, 400), 0.125, "pull : TBurnIn, 1 - (1 - 0.5^3) a mi-duree")
    _eq(SceneMoveRules_SitPullLeft(0, 0), 0, "pull de 0 ms : rendu d'un coup")

    ; Decalage a l'ecran, en pixels de l'original. Au depart : la position de
    ; l'attente debout, (11, 3) pixels apres la place assise
    ; ($SCHOOL_ARRIVAL_STAND_OFFSET_X/Y) -- l'eleve ne saute pas en s'asseyant.
    Local $iDx = 0, $iDy = 0
    SceneMoveRules_SitSlideOffset(0, 400, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "11,3", "assise : part de la position debout")
    SceneMoveRules_SitSlideOffset(400, 400, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "0,0", "assise : finit a sa place")
    SceneMoveRules_SitSlideOffset(5000, 400, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "0,0", "assise : y reste")
    ; Pull de 0 ms : le pull disparait d'un coup, il ne reste que le recalage --
    ; (0, -0.45) case, soit 6.3 pixels a droite et 3.15 au-dessus.
    SceneMoveRules_SitSlideOffset(0, 0, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "7,-3", "pull de 0 ms : il ne reste que le recalage")
    ; Pas une ligne droite : a l'image 5 d'un pull long le recalage est fini, le
    ; pull a peine entame. Reste (0.6, 0.3) x (1 - t)^3 avec t = 5 / 21.
    SceneMoveRules_SitSlideOffset(5 * $fFrameMs + 0.001, 700, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "2,2", "pull de 700 ms, image 5 : recalage fini, pull en cours")
    ; Sur une ligne droite de (11, 3) a (0, 0), x = 2 irait avec y = 0 ou 1.
    _ok($iDy * 11 > $iDx * 3, "le glissement n'est pas une ligne droite")

    _ok(Not SceneMoveRules_SitSlideDone(399, 400), "assise : pas finie tant que le pull court")
    _ok(SceneMoveRules_SitSlideDone(400, 400), "assise : finie avec le pull quand il est le plus long")
    _ok(Not SceneMoveRules_SitSlideDone(100, 0), "pull de 0 ms : le recalage court encore a 100 ms")
    _ok(SceneMoveRules_SitSlideDone(5 * $fFrameMs + 0.001, 0), "pull de 0 ms : fini apres cinq images")

    ; --- Livreur -------------------------------------------------------------
    SceneMoveRules_LivreurDeliverCell(6, 10, $iX, $iY)
    _eq($iX & "," & $iY, "5,10", "livreur : la case a gauche de James")
    _eq($SMR_LIVREUR_DELIVER_MUL & "," & $SMR_LIVREUR_EXIT_MUL, "0.6,0.8", "livreur : x 0.6 a l'aller, x 0.8 au retour")
    _eq($SMR_LIVREUR_CORRIDOR_OUT_CELLS, 6, "livreur : couloir de 6 cases au depart")
    _ok(Abs(_Test_SmrPxPerSec(0.3) - 141) < 0.5, "livreur : 0.3 case/image ~ 141 unites/s")

    ; --- Livreur hors classe (#1211) -----------------------------------------
    Local $iLx = 0, $iLy = 0
    SceneMoveRules_LivreurRoomCells(True, 1, 4, $iX, $iY, $iLx, $iLy)
    _eq($iX & "," & $iY, "3,4", "maison : James en (EXIT.x + 2, EXIT.y)")
    _eq($iLx & "," & $iLy, "2,4", "maison : le livreur en (EXIT.x + 1, EXIT.y)")
    SceneMoveRules_LivreurRoomCells(False, 4, 1, $iX, $iY, $iLx, $iLy)
    _eq($iX & "," & $iY, "4,3", "salle des profs : James en (EXIT.x, EXIT.y + 2)")
    _eq($iLx & "," & $iLy, "4,2", "salle des profs : le livreur en (EXIT.x, EXIT.y + 1)")
EndFunc

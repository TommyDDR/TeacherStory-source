#include-once
#include "..\src\GamepadRules.au3"
#include "_assert.au3"

; Manette : regles pures (issue #1421).
;
; Contrat teste :
;
;   1. LES BOUTONS : XInput, Sony et HID generique donnent les memes boutons
;      abstraits (Croix / A valide, Rond / B annule, L1 R1 L2 R2...) ; le chapeau
;      POV allume une ou deux directions, rien au centre.
;   2. LES STICKS : normalisation, zone morte remise a l'echelle, direction de
;      l'axe dominant seulement.
;   3. LES CADENCES : repetition d'une direction maintenue (appui, delai,
;      periode) et crans de defilement du stick droit.
;   4. LA NAVIGATION : cible voisine dans une direction (alignee d'abord), cible
;      la plus proche, pages en boucle.

Func Test_GamepadRules()
    _Test_Section("Manette : regles pures (#1421)")

    ; --- 1. Boutons -----------------------------------------------------------
    _eq(GamepadRules_MapXInputButtons($PAD_XI_A, 0, 0), $PAD_BTN_CONFIRM, "XInput : A valide")
    _eq(GamepadRules_MapXInputButtons($PAD_XI_B, 0, 0), $PAD_BTN_CANCEL, "XInput : B annule")
    _eq(GamepadRules_MapXInputButtons($PAD_XI_Y, 0, 0), $PAD_BTN_DETAIL, "XInput : Y detail")
    _eq(GamepadRules_MapXInputButtons(BitOR($PAD_XI_LB, $PAD_XI_RB), 0, 0), BitOR($PAD_BTN_PAGE_PREV, $PAD_BTN_PAGE_NEXT), "XInput : LB RB pages")
    _eq(GamepadRules_MapXInputButtons(0, 255, 0), $PAD_BTN_SUB_PREV, "XInput : LT enfonce")
    _eq(GamepadRules_MapXInputButtons(0, $PAD_XI_TRIGGER_THRESHOLD, 0), 0, "XInput : LT au seuil, rien")
    _eq(GamepadRules_MapXInputButtons($PAD_XI_DPAD_LEFT, 0, 0), $PAD_BTN_LEFT, "XInput : croix gauche")

    _eq(GamepadRules_MapHidButtons($PAD_HID_CROSS, $PAD_POV_CENTERED), $PAD_BTN_CONFIRM, "Sony : Croix valide")
    _eq(GamepadRules_MapHidButtons($PAD_HID_CIRCLE, $PAD_POV_CENTERED), $PAD_BTN_CANCEL, "Sony : Rond annule")
    _eq(GamepadRules_MapHidButtons($PAD_HID_TRIANGLE, $PAD_POV_CENTERED), $PAD_BTN_DETAIL, "Sony : Triangle detail")
    _eq(GamepadRules_MapHidButtons($PAD_HID_SQUARE, $PAD_POV_CENTERED), $PAD_BTN_SECONDARY, "Sony : Carre raccourci")
    _eq(GamepadRules_MapHidButtons(BitOR($PAD_HID_L2, $PAD_HID_R2), $PAD_POV_CENTERED), BitOR($PAD_BTN_SUB_PREV, $PAD_BTN_SUB_NEXT), "Sony : L2 R2 sous-pages")
    _eq(GamepadRules_MapHidButtons($PAD_HID_OPTIONS, $PAD_POV_CENTERED), $PAD_BTN_START, "Sony : Options = Start")
    _eq(GamepadRules_MapHidButtons($PAD_HID_SHARE, $PAD_POV_CENTERED), $PAD_BTN_SELECT, "Sony : Share = Select")
    _eq(GamepadRules_MapHidButtons(0, 9000), $PAD_BTN_RIGHT, "Sony : chapeau a droite")

    _eq(GamepadRules_PovToMask($PAD_POV_CENTERED), 0, "POV centre : rien")
    _eq(GamepadRules_PovToMask(0), $PAD_BTN_UP, "POV 0 : haut")
    _eq(GamepadRules_PovToMask(18000), $PAD_BTN_DOWN, "POV 180 : bas")
    _eq(GamepadRules_PovToMask(27000), $PAD_BTN_LEFT, "POV 270 : gauche")
    _eq(GamepadRules_PovToMask(4500), BitOR($PAD_BTN_UP, $PAD_BTN_RIGHT), "POV 45 : haut et droite")
    _eq(GamepadRules_PovToMask(31500), BitOR($PAD_BTN_UP, $PAD_BTN_LEFT), "POV 315 : haut et gauche")

    _eq(GamepadRules_FamilyFromIds($PAD_VID_SONY, 0x05C4), $PAD_FAMILY_SONY, "DualShock 4 : Sony")
    _eq(GamepadRules_FamilyFromIds($PAD_VID_SONY, 0x0CE6), $PAD_FAMILY_SONY, "DualSense : Sony")
    _eq(GamepadRules_FamilyFromIds($PAD_VID_MICROSOFT, 0x02FF), $PAD_FAMILY_XINPUT, "Xbox : laissee a XInput")
    _eq(GamepadRules_FamilyFromIds(0x046D, 0xC216), $PAD_FAMILY_GENERIC, "autre fabricant : generique")

    ; --- 2. Sticks ------------------------------------------------------------
    _eq(GamepadRules_NormalizeAxis(0, 0, 65535), -1, "axe au minimum : -1")
    _eq(GamepadRules_NormalizeAxis(65535, 0, 65535), 1, "axe au maximum : 1")
    _ok(Abs(GamepadRules_NormalizeAxis(32767, 0, 65535)) < 0.001, "axe au milieu : 0")
    _eq(GamepadRules_NormalizeXInputThumb(-32768), -1, "stick XInput borne a -1")
    _eq(GamepadRules_ApplyDeadzone(0.2, 0.25), 0, "dans la zone morte : 0")
    _eq(GamepadRules_ApplyDeadzone(-1, 0.25), -1, "a fond : -1")
    _ok(Abs(GamepadRules_ApplyDeadzone(0.625, 0.25) - 0.5) < 0.001, "zone morte remise a l'echelle")
    _eq(GamepadRules_StickToDpadMask(0.3, 0.2), 0, "stick sous le seuil : aucune direction")
    _eq(GamepadRules_StickToDpadMask(0.9, -0.6), $PAD_BTN_RIGHT, "axe dominant horizontal")
    _eq(GamepadRules_StickToDpadMask(0.2, -0.8), $PAD_BTN_UP, "axe dominant vers le haut")
    _eq(GamepadRules_DpadMaskToDir(BitOR($PAD_BTN_UP, $PAD_BTN_RIGHT)), $PAD_DIR_UP, "diagonale de la croix : composante verticale")
    _eq(GamepadRules_DpadMaskToDir(0), $PAD_DIR_NONE, "croix relachee : aucune direction")

    ; --- 3. Cadences ----------------------------------------------------------
    Local $fHeld = -1
    _ok(GamepadRules_RepeatTick($fHeld, True, 16), "repetition : pas a l'appui")
    _ok(Not GamepadRules_RepeatTick($fHeld, True, 100), "repetition : rien avant le delai")
    _ok(GamepadRules_RepeatTick($fHeld, True, $PAD_REPEAT_DELAY_MS - 100), "repetition : pas au delai")
    _ok(Not GamepadRules_RepeatTick($fHeld, True, $PAD_REPEAT_PERIOD_MS / 2), "repetition : rien en milieu de periode")
    _ok(GamepadRules_RepeatTick($fHeld, True, $PAD_REPEAT_PERIOD_MS / 2), "repetition : pas a la periode")
    _ok(Not GamepadRules_RepeatTick($fHeld, False, 16), "relachee : rien")
    _eq($fHeld, -1, "relachee : etat remis")
    _ok(GamepadRules_RepeatTick($fHeld, True, 16), "nouvel appui : pas immediat")

    Local $fWait = -1
    _eq(GamepadRules_ScrollTick($fWait, -0.5, 16), 1, "stick droit vers le haut : cran vers le haut")
    _eq(GamepadRules_ScrollTick($fWait, -0.5, 16), 0, "cran suivant attendu")
    _eq(GamepadRules_ScrollTick($fWait, 0, 16), 0, "stick au repos : rien")
    _eq(GamepadRules_ScrollTick($fWait, 1, 16), -1, "stick vers le bas : cran vers le bas")
    _eq(GamepadRules_ScrollTick($fWait, 1, $PAD_SCROLL_PERIOD_FAST_MS), -1, "a fond : cran a la periode rapide")
    _ok(GamepadRules_ScrollPeriod(1) < GamepadRules_ScrollPeriod(0.2), "plus pousse, plus rapide")

    ; --- 4. Navigation --------------------------------------------------------
    ; Grille :   0 [0,0]   1 [40,0]   2 [80,0]
    ;            3 [0,40]  (vide)     4 [80,40]
    ;            5 [30,80] large de 60
    Local $aRects[6][4] = [[0, 0, 20, 20], [40, 0, 20, 20], [80, 0, 20, 20], [0, 40, 20, 20], [80, 40, 20, 20], [30, 80, 60, 20]]
    _eq(GamepadRules_FindNeighbor($aRects, 0, $PAD_DIR_RIGHT), 1, "droite : voisin de la meme ligne")
    _eq(GamepadRules_FindNeighbor($aRects, 1, $PAD_DIR_RIGHT), 2, "droite encore")
    _eq(GamepadRules_FindNeighbor($aRects, 2, $PAD_DIR_RIGHT), -1, "bord droit : aucune cible")
    _eq(GamepadRules_FindNeighbor($aRects, 0, $PAD_DIR_DOWN), 3, "bas : meme colonne d'abord")
    _eq(GamepadRules_FindNeighbor($aRects, 1, $PAD_DIR_DOWN), 5, "bas : la cible large qui recouvre la colonne")
    _eq(GamepadRules_FindNeighbor($aRects, 3, $PAD_DIR_RIGHT), 4, "droite : meme ligne malgre le trou")
    _eq(GamepadRules_FindNeighbor($aRects, 5, $PAD_DIR_UP), 4, "haut depuis la cible large : la plus proche alignee")
    _eq(GamepadRules_FindNeighbor($aRects, 0, $PAD_DIR_UP), -1, "bord haut : aucune cible")
    _eq(GamepadRules_FindNeighbor($aRects, 0, $PAD_DIR_RIGHT, 1), -1, "seules les premieres lignes comptent")
    _eq(GamepadRules_FindNeighbor($aRects, -1, $PAD_DIR_RIGHT), -1, "sans cible courante : -1")
    _eq(GamepadRules_FindNearest($aRects, 85, 45), 4, "la plus proche d'un point")
    _eq(GamepadRules_IntervalGap(0, 10, 20, 5), 10, "ecart entre intervalles disjoints")
    _eq(GamepadRules_IntervalGap(0, 10, 5, 10), 0, "intervalles qui se recouvrent : 0")

    ; Selecteur du bestiaire : "<" [0,40] et ">" [140,40] sur la meme ligne,
    ; onglet [40,10] proche juste au-dessus : la ligne l'emporte.
    Local $aSel[3][4] = [[0, 40, 20, 20], [140, 40, 20, 20], [40, 10, 60, 20]]
    _eq(GamepadRules_FindNeighbor($aSel, 0, $PAD_DIR_RIGHT), 1, "droite de < : > de la meme ligne")
    _eq(GamepadRules_FindNeighbor($aSel, 1, $PAD_DIR_LEFT), 0, "gauche de > : < de la meme ligne")
    _eq(GamepadRules_FindNeighbor($aSel, 0, $PAD_DIR_UP), 2, "haut : l'onglet")

    _eq(GamepadRules_CyclePage(3, 4, 1), 0, "page suivante en boucle")
    _eq(GamepadRules_CyclePage(0, 4, -1), 3, "page precedente en boucle")
    _eq(GamepadRules_CyclePage(1, 3, 1), 2, "page suivante")
EndFunc

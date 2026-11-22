#include-once

; ============================================================================
; Manette : regles pures (issue #1421)
; ----------------------------------------------------------------------------
; Tout ce qui se decide sans lire de peripherique ni d'etat du jeu :
;   - boutons physiques -> boutons abstraits ($PAD_BTN_*) pour chaque famille de
;     manette (XInput, Sony et HID generique) ;
;   - croix directionnelle (chapeau POV), sticks normalises, zone morte ;
;   - repetition automatique d'une direction maintenue, cadence du defilement ;
;   - navigation spatiale entre rectangles (cible voisine dans une direction).
;
; Les ecrans ne voient jamais un bouton physique : ils lisent les boutons
; abstraits de Gamepad.au3. Module sans dependance a l'etat du jeu, couvert par
; tests\test_gamepad_rules.au3.
; ============================================================================

; Boutons abstraits, en masque de bits.
;   CONFIRM   : Croix (PlayStation) / A (Xbox)      - valider, clic gauche
;   CANCEL    : Rond / B                            - annuler, retour
;   DETAIL    : Triangle / Y                        - detail, clic droit
;   SECONDARY : Carre / X                           - raccourci de l'ecran
;   PAGE_*    : L1 R1 / LB RB                       - page du bandeau
;   SUB_*     : L2 R2 / LT RT                       - sous-page, timeline
;   START     : Options / Start ; SELECT : Share (Create) / Back (View)
Global Enum Step *2 $PAD_BTN_CONFIRM = 1, $PAD_BTN_CANCEL, $PAD_BTN_DETAIL, $PAD_BTN_SECONDARY, _
        $PAD_BTN_PAGE_PREV, $PAD_BTN_PAGE_NEXT, $PAD_BTN_SUB_PREV, $PAD_BTN_SUB_NEXT, _
        $PAD_BTN_START, $PAD_BTN_SELECT, $PAD_BTN_UP, $PAD_BTN_DOWN, $PAD_BTN_LEFT, $PAD_BTN_RIGHT

Global Const $PAD_BTN_DPAD_MASK = BitOR($PAD_BTN_UP, $PAD_BTN_DOWN, $PAD_BTN_LEFT, $PAD_BTN_RIGHT)

; Directions de navigation.
Global Enum $PAD_DIR_NONE = 0, $PAD_DIR_UP, $PAD_DIR_DOWN, $PAD_DIR_LEFT, $PAD_DIR_RIGHT

; Familles de manette. SONY : DualShock 4 et DualSense lues en HID (winmm), sans
; Steam ni DS4Windows. GENERIC : toute autre manette HID, lue avec la disposition
; Sony (celle des manettes « DirectInput » courantes : 1 gauche, 2 bas, 3 droite,
; 4 haut, puis L1 R1 L2 R2, Select, Start).
Global Enum $PAD_FAMILY_NONE = 0, $PAD_FAMILY_XINPUT, $PAD_FAMILY_SONY, $PAD_FAMILY_GENERIC

Global Const $PAD_VID_SONY = 0x054C
Global Const $PAD_VID_MICROSOFT = 0x045E

; Boutons XInput (XINPUT_GAMEPAD.wButtons).
Global Const $PAD_XI_DPAD_UP = 0x0001
Global Const $PAD_XI_DPAD_DOWN = 0x0002
Global Const $PAD_XI_DPAD_LEFT = 0x0004
Global Const $PAD_XI_DPAD_RIGHT = 0x0008
Global Const $PAD_XI_START = 0x0010
Global Const $PAD_XI_BACK = 0x0020
Global Const $PAD_XI_LB = 0x0100
Global Const $PAD_XI_RB = 0x0200
Global Const $PAD_XI_A = 0x1000
Global Const $PAD_XI_B = 0x2000
Global Const $PAD_XI_X = 0x4000
Global Const $PAD_XI_Y = 0x8000
; Gachette XInput (0..255) vue comme appuyee au-dela de ce seuil
; (XINPUT_GAMEPAD_TRIGGER_THRESHOLD).
Global Const $PAD_XI_TRIGGER_THRESHOLD = 30

; Boutons HID de la disposition Sony / generique (bit 0 = bouton 1).
Global Const $PAD_HID_SQUARE = 0x0001
Global Const $PAD_HID_CROSS = 0x0002
Global Const $PAD_HID_CIRCLE = 0x0004
Global Const $PAD_HID_TRIANGLE = 0x0008
Global Const $PAD_HID_L1 = 0x0010
Global Const $PAD_HID_R1 = 0x0020
Global Const $PAD_HID_L2 = 0x0040
Global Const $PAD_HID_R2 = 0x0080
Global Const $PAD_HID_SHARE = 0x0100
Global Const $PAD_HID_OPTIONS = 0x0200

; Chapeau POV centre (JOY_POVCENTERED).
Global Const $PAD_POV_CENTERED = 0xFFFF

; Zone morte des sticks et seuil a partir duquel un stick vaut une direction.
Global Const $PAD_STICK_DEADZONE = 0.25
Global Const $PAD_STICK_DIR_THRESHOLD = 0.55

; Repetition d'une direction maintenue : premier pas a l'appui, deuxieme apres
; le delai, puis un pas par periode.
Global Const $PAD_REPEAT_DELAY_MS = 380
Global Const $PAD_REPEAT_PERIOD_MS = 120

; Defilement au stick droit : un cran de molette a l'entree dans la zone utile,
; puis un cran par periode, plus courte quand le stick est pousse a fond.
Global Const $PAD_SCROLL_PERIOD_SLOW_MS = 260
Global Const $PAD_SCROLL_PERIOD_FAST_MS = 60

; Navigation spatiale : poids de l'ecart sur l'axe secondaire. Une cible bien
; alignee mais un peu plus loin l'emporte sur une cible proche mais decalee.
Global Const $PAD_NAV_SECONDARY_WEIGHT = 3

; --- Boutons ------------------------------------------------------------------

; XInput : wButtons et gachettes (0..255) -> boutons abstraits.
Func GamepadRules_MapXInputButtons($iRaw, $iLeftTrigger, $iRightTrigger)
    Local $iMask = 0
    If BitAND($iRaw, $PAD_XI_A) Then $iMask = BitOR($iMask, $PAD_BTN_CONFIRM)
    If BitAND($iRaw, $PAD_XI_B) Then $iMask = BitOR($iMask, $PAD_BTN_CANCEL)
    If BitAND($iRaw, $PAD_XI_Y) Then $iMask = BitOR($iMask, $PAD_BTN_DETAIL)
    If BitAND($iRaw, $PAD_XI_X) Then $iMask = BitOR($iMask, $PAD_BTN_SECONDARY)
    If BitAND($iRaw, $PAD_XI_LB) Then $iMask = BitOR($iMask, $PAD_BTN_PAGE_PREV)
    If BitAND($iRaw, $PAD_XI_RB) Then $iMask = BitOR($iMask, $PAD_BTN_PAGE_NEXT)
    If BitAND($iRaw, $PAD_XI_START) Then $iMask = BitOR($iMask, $PAD_BTN_START)
    If BitAND($iRaw, $PAD_XI_BACK) Then $iMask = BitOR($iMask, $PAD_BTN_SELECT)
    If BitAND($iRaw, $PAD_XI_DPAD_UP) Then $iMask = BitOR($iMask, $PAD_BTN_UP)
    If BitAND($iRaw, $PAD_XI_DPAD_DOWN) Then $iMask = BitOR($iMask, $PAD_BTN_DOWN)
    If BitAND($iRaw, $PAD_XI_DPAD_LEFT) Then $iMask = BitOR($iMask, $PAD_BTN_LEFT)
    If BitAND($iRaw, $PAD_XI_DPAD_RIGHT) Then $iMask = BitOR($iMask, $PAD_BTN_RIGHT)
    If $iLeftTrigger > $PAD_XI_TRIGGER_THRESHOLD Then $iMask = BitOR($iMask, $PAD_BTN_SUB_PREV)
    If $iRightTrigger > $PAD_XI_TRIGGER_THRESHOLD Then $iMask = BitOR($iMask, $PAD_BTN_SUB_NEXT)
    Return $iMask
EndFunc

; HID (Sony ou generique) : masque des boutons (bit 0 = bouton 1) et chapeau POV
; -> boutons abstraits.
Func GamepadRules_MapHidButtons($iRaw, $iPov)
    Local $iMask = GamepadRules_PovToMask($iPov)
    If BitAND($iRaw, $PAD_HID_CROSS) Then $iMask = BitOR($iMask, $PAD_BTN_CONFIRM)
    If BitAND($iRaw, $PAD_HID_CIRCLE) Then $iMask = BitOR($iMask, $PAD_BTN_CANCEL)
    If BitAND($iRaw, $PAD_HID_TRIANGLE) Then $iMask = BitOR($iMask, $PAD_BTN_DETAIL)
    If BitAND($iRaw, $PAD_HID_SQUARE) Then $iMask = BitOR($iMask, $PAD_BTN_SECONDARY)
    If BitAND($iRaw, $PAD_HID_L1) Then $iMask = BitOR($iMask, $PAD_BTN_PAGE_PREV)
    If BitAND($iRaw, $PAD_HID_R1) Then $iMask = BitOR($iMask, $PAD_BTN_PAGE_NEXT)
    If BitAND($iRaw, $PAD_HID_L2) Then $iMask = BitOR($iMask, $PAD_BTN_SUB_PREV)
    If BitAND($iRaw, $PAD_HID_R2) Then $iMask = BitOR($iMask, $PAD_BTN_SUB_NEXT)
    If BitAND($iRaw, $PAD_HID_SHARE) Then $iMask = BitOR($iMask, $PAD_BTN_SELECT)
    If BitAND($iRaw, $PAD_HID_OPTIONS) Then $iMask = BitOR($iMask, $PAD_BTN_START)
    Return $iMask
EndFunc

; Chapeau POV en centiemes de degre (0 = haut, 9000 = droite, sens horaire ;
; $PAD_POV_CENTERED = relache) -> bits de la croix. Une diagonale allume deux
; directions.
Func GamepadRules_PovToMask($iPov)
    $iPov = Int($iPov)
    If $iPov < 0 Or $iPov >= 36000 Then Return 0
    Local $iMask = 0
    If $iPov > 27000 Or $iPov < 9000 Then $iMask = BitOR($iMask, $PAD_BTN_UP)
    If $iPov > 0 And $iPov < 18000 Then $iMask = BitOR($iMask, $PAD_BTN_RIGHT)
    If $iPov > 9000 And $iPov < 27000 Then $iMask = BitOR($iMask, $PAD_BTN_DOWN)
    If $iPov > 18000 Then $iMask = BitOR($iMask, $PAD_BTN_LEFT)
    Return $iMask
EndFunc

; Famille d'une manette HID d'apres son fabricant (VID) et son produit (PID).
; Microsoft : manette XInput, deja lue par XInput, jamais par winmm (sinon elle
; compterait deux fois).
Func GamepadRules_FamilyFromIds($iVid, $iPid)
    #forceref $iPid
    If $iVid = $PAD_VID_MICROSOFT Then Return $PAD_FAMILY_XINPUT
    If $iVid = $PAD_VID_SONY Then Return $PAD_FAMILY_SONY
    Return $PAD_FAMILY_GENERIC
EndFunc

; --- Sticks -------------------------------------------------------------------

; Axe brut dans [$iMin, $iMax] -> [-1, 1].
Func GamepadRules_NormalizeAxis($iValue, $iMin, $iMax)
    If $iMax <= $iMin Then Return 0
    Local $f = ((($iValue - $iMin) / ($iMax - $iMin)) * 2) - 1
    If $f < -1 Then Return -1
    If $f > 1 Then Return 1
    Return $f
EndFunc

; Stick XInput (-32768..32767, haut positif) -> [-1, 1].
Func GamepadRules_NormalizeXInputThumb($iValue)
    Local $f = $iValue / 32767
    If $f < -1 Then Return -1
    If $f > 1 Then Return 1
    Return $f
EndFunc

; Zone morte : 0 en dessous du seuil, puis remise a l'echelle sur [0, 1] pour ne
; pas sauter de 0 a la valeur du seuil en sortant de la zone.
Func GamepadRules_ApplyDeadzone($fValue, $fDeadzone = $PAD_STICK_DEADZONE)
    Local $fAbs = Abs($fValue)
    If $fAbs <= $fDeadzone Or $fDeadzone >= 1 Then Return 0
    Local $f = ($fAbs - $fDeadzone) / (1 - $fDeadzone)
    If $f > 1 Then $f = 1
    Return ($fValue < 0 ? -$f : $f)
EndFunc

; Stick (axe Y vers le bas positif) -> bit de la croix. Seul l'axe dominant
; compte : pas de diagonale, la navigation se fait case par case.
Func GamepadRules_StickToDpadMask($fX, $fY, $fThreshold = $PAD_STICK_DIR_THRESHOLD)
    Local $fAbsX = Abs($fX), $fAbsY = Abs($fY)
    If $fAbsX < $fThreshold And $fAbsY < $fThreshold Then Return 0
    If $fAbsX > $fAbsY Then Return ($fX < 0 ? $PAD_BTN_LEFT : $PAD_BTN_RIGHT)
    Return ($fY < 0 ? $PAD_BTN_UP : $PAD_BTN_DOWN)
EndFunc

; Bits de la croix -> une direction (la premiere dans l'ordre haut, bas, gauche,
; droite ; une diagonale de la croix vaut donc sa composante verticale).
Func GamepadRules_DpadMaskToDir($iMask)
    If BitAND($iMask, $PAD_BTN_UP) Then Return $PAD_DIR_UP
    If BitAND($iMask, $PAD_BTN_DOWN) Then Return $PAD_DIR_DOWN
    If BitAND($iMask, $PAD_BTN_LEFT) Then Return $PAD_DIR_LEFT
    If BitAND($iMask, $PAD_BTN_RIGHT) Then Return $PAD_DIR_RIGHT
    Return $PAD_DIR_NONE
EndFunc

; --- Cadences -----------------------------------------------------------------

; Repetition d'une direction maintenue. $fHeldMs : etat de l'appelant (-1 =
; relachee). Renvoie True quand un pas doit partir : a l'appui, apres le delai,
; puis a chaque periode.
Func GamepadRules_RepeatTick(ByRef $fHeldMs, $bDown, $fDeltaMs)
    If Not $bDown Then
        $fHeldMs = -1
        Return False
    EndIf
    If $fHeldMs < 0 Then
        $fHeldMs = 0
        Return True
    EndIf
    Local $fBefore = $fHeldMs
    $fHeldMs += $fDeltaMs
    If $fHeldMs < $PAD_REPEAT_DELAY_MS Then Return False
    If $fBefore < $PAD_REPEAT_DELAY_MS Then Return True
    ; Un pas par periode franchie depuis la fin du delai.
    Return (Int(($fHeldMs - $PAD_REPEAT_DELAY_MS) / $PAD_REPEAT_PERIOD_MS) <> Int(($fBefore - $PAD_REPEAT_DELAY_MS) / $PAD_REPEAT_PERIOD_MS))
EndFunc

; Defilement au stick droit. $fAxis : axe vertical apres zone morte (bas
; positif) ; $fWaitMs : etat de l'appelant (-1 = stick au repos). Renvoie le
; nombre signe de crans de molette a envoyer : +1 = vers le haut (stick pousse
; vers le haut), -1 = vers le bas, 0 = rien cette image.
Func GamepadRules_ScrollTick(ByRef $fWaitMs, $fAxis, $fDeltaMs)
    If $fAxis = 0 Then
        $fWaitMs = -1
        Return 0
    EndIf
    Local $iNotch = ($fAxis < 0 ? 1 : -1)
    If $fWaitMs < 0 Then
        $fWaitMs = GamepadRules_ScrollPeriod($fAxis)
        Return $iNotch
    EndIf
    $fWaitMs -= $fDeltaMs
    If $fWaitMs > 0 Then Return 0
    $fWaitMs += GamepadRules_ScrollPeriod($fAxis)
    If $fWaitMs < 0 Then $fWaitMs = 0
    Return $iNotch
EndFunc

; Periode entre deux crans pour un stick pousse de |$fAxis| (0..1).
Func GamepadRules_ScrollPeriod($fAxis)
    Local $fMag = Abs($fAxis)
    If $fMag > 1 Then $fMag = 1
    Return $PAD_SCROLL_PERIOD_SLOW_MS - (($PAD_SCROLL_PERIOD_SLOW_MS - $PAD_SCROLL_PERIOD_FAST_MS) * $fMag)
EndFunc

; Page suivante / precedente d'un cycle de $iCount pages, en bouclant.
Func GamepadRules_CyclePage($iCurrent, $iCount, $iDelta)
    If $iCount <= 0 Then Return 0
    Return Mod(Mod($iCurrent + $iDelta, $iCount) + $iCount, $iCount)
EndFunc

; --- Navigation spatiale ------------------------------------------------------

; Cible voisine de $iCurrent dans la direction $iDir. $aRects : une ligne par
; cible, colonnes 0..3 = x, y, largeur, hauteur ; seules les $iCount premieres
; lignes comptent (-1 = toutes). Renvoie l'indice de la cible retenue, -1 s'il
; n'y en a aucune dans cette direction.
;
; Une cible est dans la direction si son centre est au-dela du centre courant
; sur l'axe principal. Score = ecart sur l'axe principal + poids x ecart sur
; l'axe secondaire, ce dernier compte 0 quand les deux rectangles se recouvrent
; sur cet axe (meme ligne ou meme colonne). Une cible de la meme ligne (ou
; colonne) l'emporte toujours, meme lointaine : a droite de « < », on va sur
; « > » au bout de la ligne, pas sur un onglet proche juste au-dessus.
Func GamepadRules_FindNeighbor(ByRef $aRects, $iCurrent, $iDir, $iCount = -1)
    If $iCount < 0 Then $iCount = UBound($aRects)
    If $iCurrent < 0 Or $iCurrent >= $iCount Then Return -1
    Local $fCx = $aRects[$iCurrent][0] + ($aRects[$iCurrent][2] / 2)
    Local $fCy = $aRects[$iCurrent][1] + ($aRects[$iCurrent][3] / 2)
    Local $iBest = -1, $fBestScore = 0
    Local $iBestAligned = -1, $fBestAligned = 0
    For $i = 0 To $iCount - 1
        If $i = $iCurrent Then ContinueLoop
        Local $fX = $aRects[$i][0] + ($aRects[$i][2] / 2)
        Local $fY = $aRects[$i][1] + ($aRects[$i][3] / 2)
        Local $fPrimary = 0, $fSecondary = 0
        Switch $iDir
            Case $PAD_DIR_LEFT, $PAD_DIR_RIGHT
                $fPrimary = ($iDir = $PAD_DIR_RIGHT ? $fX - $fCx : $fCx - $fX)
                $fSecondary = GamepadRules_IntervalGap($aRects[$iCurrent][1], $aRects[$iCurrent][3], $aRects[$i][1], $aRects[$i][3])
            Case $PAD_DIR_UP, $PAD_DIR_DOWN
                $fPrimary = ($iDir = $PAD_DIR_DOWN ? $fY - $fCy : $fCy - $fY)
                $fSecondary = GamepadRules_IntervalGap($aRects[$iCurrent][0], $aRects[$iCurrent][2], $aRects[$i][0], $aRects[$i][2])
            Case Else
                Return -1
        EndSwitch
        If $fPrimary < 1 Then ContinueLoop
        If $fSecondary = 0 And ($iBestAligned < 0 Or $fPrimary < $fBestAligned) Then
            $iBestAligned = $i
            $fBestAligned = $fPrimary
        EndIf
        Local $fScore = $fPrimary + ($PAD_NAV_SECONDARY_WEIGHT * $fSecondary)
        If $iBest < 0 Or $fScore < $fBestScore Then
            $iBest = $i
            $fBestScore = $fScore
        EndIf
    Next
    If $iBestAligned >= 0 Then Return $iBestAligned
    Return $iBest
EndFunc

; Ecart entre deux intervalles [a, a + la) et [b, b + lb) : 0 s'ils se recouvrent.
Func GamepadRules_IntervalGap($fA, $fLenA, $fB, $fLenB)
    If $fB >= $fA + $fLenA Then Return $fB - ($fA + $fLenA)
    If $fA >= $fB + $fLenB Then Return $fA - ($fB + $fLenB)
    Return 0
EndFunc

; Cible dont le centre est le plus proche du point ($fPx, $fPy), parmi les
; $iCount premieres lignes (-1 = toutes). -1 sans cible.
Func GamepadRules_FindNearest(ByRef $aRects, $fPx, $fPy, $iCount = -1)
    If $iCount < 0 Then $iCount = UBound($aRects)
    Local $iBest = -1, $fBest = 0
    For $i = 0 To $iCount - 1
        Local $fDx = $aRects[$i][0] + ($aRects[$i][2] / 2) - $fPx
        Local $fDy = $aRects[$i][1] + ($aRects[$i][3] / 2) - $fPy
        Local $fDist = ($fDx * $fDx) + ($fDy * $fDy)
        If $iBest < 0 Or $fDist < $fBest Then
            $iBest = $i
            $fBest = $fDist
        EndIf
    Next
    Return $iBest
EndFunc

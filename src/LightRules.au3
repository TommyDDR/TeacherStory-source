#include-once
#include "HelperOfferRules.au3"

; Lumiere et cadrage de l'original (issue #1200) : ce qui se calcule sans le jeu
; (tests\test_light_rules.au3). Les calques eux-memes vivent dans
; LightLayers.au3 (cuisson), ClassLight.au3 (neons, obscurite, alentours,
; interrupteur), FocusVeil.au3 (voile troue) et CineBands.au3 (bandes cinema).
;
; Un pixel de l'original vaut une unite monde (SkillScoreUnits.au3). Un point
; d'ecran de l'original, Iso.isoToScreenStatic(cx, cy), se retrouve dans le monde
; $LIGHT_ISO_FROM_FEET_Y unites au-dessus des pieds d'un acteur pose sur cette
; case (Iso.getFeet : sprite.y + 24), eux-memes donnes par NavGrid_CaseToFeet.

Global Const $LIGHT_ISO_FROM_FEET_Y = -24
; Le losange du sol d'une case commence 15 px sous son point isoToScreenStatic
; (case « collision » de tiles.png : le losange occupe les lignes 15 a 30).
Global Const $LIGHT_TILE_TOP_Y = 15

; Const.SHADOW_COLOR et Const.WHITE_MASK.
Global Const $LIGHT_SHADOW_RGB = 0x281C3C
Global Const $LIGHT_WHITE_MASK_RGB = 0xF1EAE0

;--- Lumiere de la classe (Manager.hx l. 1873, 1896, 2075, 2893) ---------------

; updateLight : lum = 0.9 - 0.2 par fenetre fermee + 0.8 si les neons sont
; allumes, bornee a [0, 1] ; darkness.alpha = 1 - lum.
Global Const $LIGHT_LUM_BASE = 0.9
Global Const $LIGHT_LUM_PER_CLOSED_WINDOW = 0.2
Global Const $LIGHT_LUM_NEON = 0.8
; Obscurite : losange de la salle en SHADOW_COLOR a 65 %, flou (64, 32), fusion
; « hardlight ». Alentours : WHITE_MASK a 35 % autour du meme losange, meme flou.
Global Const $LIGHT_DARKNESS_FILL_ALPHA = 0.65
Global Const $LIGHT_SURROUND_FILL_ALPHA = 0.35
Global Const $LIGHT_ROOM_BLUR_X = 64
Global Const $LIGHT_ROOM_BLUR_Y = 32
; Les quatre coins du losange sont descendus de dy = 10.
Global Const $LIGHT_ROOM_POLY_DY = 10
; Rectangle des alentours : drawRect(-200, -100, buffer.width + 600,
; buffer.height + 500), le buffer faisant 340 x 175.
Global Const $LIGHT_SURROUND_RECT_X = -200
Global Const $LIGHT_SURROUND_RECT_Y = -100
Global Const $LIGHT_SURROUND_RECT_W = 940
Global Const $LIGHT_SURROUND_RECT_H = 675

; Neons : quatre taches « light » (tiles.png, 64 x 32, ancrees en haut au centre)
; autour du centre de la salle, agrandies 1.3 fois, d'opacite tiree entre 0.2 et
; 0.3 selon le jour, floutees (32, 16) et posees en « overlay ».
Global Const $LIGHT_NEON_COUNT = 4
Global Const $LIGHT_NEON_OFFSETS[4][2] = [[0, -30], [0, 30], [-60, 0], [60, 0]]
Global Const $LIGHT_NEON_SCALE = 1.3
Global Const $LIGHT_NEON_ALPHA_MIN = 0.2
Global Const $LIGHT_NEON_ALPHA_MAX = 0.3
Global Const $LIGHT_NEON_BLUR_X = 32
Global Const $LIGHT_NEON_BLUR_Y = 16
; Case « light » de tiles.png : tiles.slice("light", 0, 14 * 16, 16 * 4, 16 * 2).
Global Const $LIGHT_NEON_TILE_X = 0
Global Const $LIGHT_NEON_TILE_Y = 224
Global Const $LIGHT_NEON_TILE_W = 64
Global Const $LIGHT_NEON_TILE_H = 32

; Couleur moyenne du sol des trois salles (bg_classroom1..3.png), pour caler les
; neons. Meme mesure que $DECOR_WINDOW_FLOOR_LUM, canal par canal.
Global Const $LIGHT_CLASS_FLOOR_RGB[3] = [0x713A17, 0xC9884B, 0x4E899C]

; Interrupteur : Iso(0, 8), setClick(1, 13, 6, Tx.LightSwitch) -- un carre de
; demi-cote 6 autour du point (1, 13) du sprite. SBANK.click().play(0.6).
Global Const $LIGHT_SWITCH_CX = 0
Global Const $LIGHT_SWITCH_CY = 8
Global Const $LIGHT_SWITCH_CLICK_DX = 1
Global Const $LIGHT_SWITCH_CLICK_DY = 13
Global Const $LIGHT_SWITCH_CLICK_RADIUS = 6
Global Const $LIGHT_SWITCH_SFX_VOLUME = 0.6
; James sorti, les neons s'eteignent puis « 300; » (ring, l. 4732).
Global Const $LIGHT_EXIT_SWITCH_WAIT_MS = 300

;--- Focus (setFocus, l. 1651 et 1835) -----------------------------------------

; Voile SHADOW_COLOR a 28 % sur toute la scene ; trou : disque de rayon 65
; aplati de moitie, flou 8 ; trou des tables : parallelogramme parti de
; isoToScreenStatic(1, DESK.y), de cotes h = 14 x 8 (vers les y decroissants) et
; w = 14 x RWID (vers les x croissants), flou 8.
Global Const $LIGHT_FOCUS_VEIL_ALPHA = 0.28
Global Const $LIGHT_FOCUS_HOLE_RADIUS = 65
Global Const $LIGHT_FOCUS_HOLE_SCALE_Y = 0.5
Global Const $LIGHT_FOCUS_BLUR = 8
Global Const $LIGHT_FOCUS_FADE_MS = 350
Global Const $LIGHT_FOCUS_MOVE_MS = 500
Global Const $LIGHT_FOCUS_ISO_HOLE_CX = 1
Global Const $LIGHT_FOCUS_ISO_HOLE_CELLS_Y = 8
; Fin d'une action de James : « 400; setFocus(true); ».
Global Const $LIGHT_FOCUS_CLASS_DELAY_MS = 400

;--- Bandes cinema (setCine, l. 335 et 581) ------------------------------------

; Deux bandes 0x1C151A de 15 px, lisere blanc a 20 %, ombre portee
; DropShadowFilter(4, +-90, 0x0, 0.6, 0, 8). Entree : alpha 0 -> 0.8 en 500 ms ;
; sortie : glissement hors de l'ecran en 1 s.
Global Const $LIGHT_CINE_HEIGHT = 15
; Hauteur du buffer de l'original (new Buffer(340, 175, ...)) : la bande du bas
; s'y adosse.
Global Const $LIGHT_CINE_BUFFER_HEIGHT = 175
Global Const $LIGHT_CINE_RGB = 0x1C151A
Global Const $LIGHT_CINE_LINE_ALPHA = 0.2
Global Const $LIGHT_CINE_SHADOW_DIST = 4
Global Const $LIGHT_CINE_SHADOW_ALPHA = 0.6
Global Const $LIGHT_CINE_SHADOW_BLUR = 8
Global Const $LIGHT_CINE_ALPHA = 0.8
Global Const $LIGHT_CINE_IN_MS = 500
Global Const $LIGHT_CINE_OUT_MS = 1000
; Les actions se debloquent parfois le temps d'une frame entre deux mises en
; scene enchainees : bandes et voile ne partent qu'apres ce delai sans blocage.
Global Const $LIGHT_UNLOCK_DEBOUNCE_MS = 120

;--- Flou -----------------------------------------------------------------------

; Un BlurFilter de Flash (qualite 1) est un flou-boite de largeur blurX. Le flou
; de GDI+ (_GDIPlus_EffectCreateBlur) s'etale sur +- son rayon avec un profil en
; cloche : un rayon de 0.6 x blurX donne la meme largeur de transition (mesuree
; de 10 % a 90 % sur un bord franc).
Global Const $LIGHT_GDI_BLUR_PER_FLASH = 0.6

Func LightRules_GdiBlurRadius($fFlashBlur)
    Return $fFlashBlur * $LIGHT_GDI_BLUR_PER_FLASH
EndFunc

;--- Luminosite -------------------------------------------------------------------

; updateLight : luminosite de la salle, bornee a [0, 1].
Func LightRules_Luminosity($iClosedWindows, $bNeon)
    Local $fLum = $LIGHT_LUM_BASE - $LIGHT_LUM_PER_CLOSED_WINDOW * Int($iClosedWindows)
    If $bNeon Then $fLum += $LIGHT_LUM_NEON
    If $fLum < 0 Then Return 0
    If $fLum > 1 Then Return 1
    Return $fLum
EndFunc

; darkness.alpha = 1 - lum.
Func LightRules_DarknessAlpha($iClosedWindows, $bNeon)
    Return 1 - LightRules_Luminosity($iClosedWindows, $bNeon)
EndFunc

; Opacite d'un neon : dayRand.range(0.2, 0.3). $fRoll01 dans [0, 1].
Func LightRules_NeonAlpha($fRoll01)
    If $fRoll01 < 0 Then $fRoll01 = 0
    If $fRoll01 > 1 Then $fRoll01 = 1
    Return $LIGHT_NEON_ALPHA_MIN + ($LIGHT_NEON_ALPHA_MAX - $LIGHT_NEON_ALPHA_MIN) * $fRoll01
EndFunc

;--- Modes de fusion ---------------------------------------------------------------

; Fusion « hardlight » d'un canal : la couleur du calque $fLayer sur le fond
; $fBase (0..1). Calque sombre : multiplication ; clair : ecran.
Func LightRules_HardlightChannel($fBase, $fLayer)
    If $fLayer <= 0.5 Then Return 2 * $fBase * $fLayer
    Return 1 - 2 * (1 - $fBase) * (1 - $fLayer)
EndFunc

; GDI+ n'a pas de mode hardlight. Un calque SOMBRE (tous canaux <= 0.5) d'alpha
; $fAlpha multiplie chaque canal du fond par 1 - alpha x (1 - 2c) ; un melange
; normal de couleur K et d'alpha a' donne fond x (1 - a') + K x a'. Les deux
; coincident, pour un fond de luminance $fLum, avec :
;     a' = alpha x (1 - 2 x cmin)            (le canal le plus assombri)
;     K  = lum x (1 - (1 - 2c) / (1 - 2 cmin))   par canal
; K ne depend pas de l'alpha : un seul calque cuit sert a toutes les opacites.
; Rend l'alpha equivalent et, par reference, la couleur K (0xRRGGBB).
Func LightRules_HardlightDarkEquivalent($iRgb, $fAlpha, $fLum, ByRef $iOutRgb)
    Local $aC[3] = [BitAND(BitShift($iRgb, 16), 0xFF) / 255, BitAND(BitShift($iRgb, 8), 0xFF) / 255, BitAND($iRgb, 0xFF) / 255]
    Local $fMin = $aC[0]
    For $i = 1 To 2
        If $aC[$i] < $fMin Then $fMin = $aC[$i]
    Next
    Local $fSpan = 1 - 2 * $fMin
    $iOutRgb = 0
    If $fSpan <= 0 Then Return 0
    For $i = 0 To 2
        Local $fK = $fLum * (1 - (1 - 2 * $aC[$i]) / $fSpan)
        If $fK < 0 Then $fK = 0
        If $fK > 1 Then $fK = 1
        $iOutRgb = BitOR(BitShift($iOutRgb, -8), Int($fK * 255 + 0.5))
    Next
    Return $fAlpha * $fSpan
EndFunc

; Fusion « overlay » d'un calque BLANC d'alpha a sur un fond b, canal par canal :
; overlay(b, 1) vaut 2b sous 0.5, 1 au-dessus, puis le melange donne
; b + a x (overlay(b, 1) - b). Un melange normal de couleur K et d'alpha a donne
; b + a x (K - b) : il coincide exactement, sur le fond de reference, avec
; K = overlay(b, 1). L'overlay garde la teinte du fond (il l'eclaircit sans la
; delaver) : la couleur equivalente est celle du fond, saturee.
; Rend K (0xRRGGBB) pour le fond $iBaseRgb ; l'alpha reste celui du calque.
Func LightRules_OverlayWhiteEquivalentRgb($iBaseRgb)
    Local $iOut = 0
    For $iShift = 16 To 0 Step -8
        Local $iC = BitAND(BitShift($iBaseRgb, $iShift), 0xFF) * 2
        If $iC > 255 Then $iC = 255
        $iOut = BitOR(BitShift($iOut, -8), $iC)
    Next
    Return $iOut
EndFunc

; Couleur d'un calque blanc en overlay sur le sol de la salle $iRoom (0..2) :
; neons et lumiere des fenetres. Gris moyen hors des trois salles.
Func LightRules_ClassFloorOverlayRgb($iRoom)
    If $iRoom < 0 Or $iRoom >= UBound($LIGHT_CLASS_FLOOR_RGB) Then Return LightRules_OverlayWhiteEquivalentRgb(0x808080)
    Return LightRules_OverlayWhiteEquivalentRgb($LIGHT_CLASS_FLOOR_RGB[$iRoom])
EndFunc

;--- Interpolations ------------------------------------------------------------------

; Progression (0..1) d'une interpolation de $fDurationMs commencee depuis
; $fElapsedMs ; la courbe (Tween_Interpolate) est appliquee par l'appelant.
Func LightRules_Progress($fElapsedMs, $fDurationMs)
    If $fDurationMs <= 0 Then Return 1
    Local $fT = $fElapsedMs / $fDurationMs
    If $fT < 0 Then Return 0
    If $fT > 1 Then Return 1
    Return $fT
EndFunc

Func LightRules_Lerp($fFrom, $fTo, $fT)
    Return $fFrom + ($fTo - $fFrom) * $fT
EndFunc

;--- Rectangles des calques (issue #1296) --------------------------------------------
; Rectangles [x0, y0, x1, y1], bords x1 et y1 exclus.

; Vrai si le rectangle (x0, y0, x1, y1) tient dans $aRect.
Func LightRules_RectInside($fX0, $fY0, $fX1, $fY1, ByRef $aRect)
    Return ($fX0 >= $aRect[0] And $fY0 >= $aRect[1] And $fX1 <= $aRect[2] And $fY1 <= $aRect[3])
EndFunc

; Vrai si les deux rectangles ont une aire commune.
Func LightRules_RectsOverlap(ByRef $aA, ByRef $aB)
    Return ($aA[0] < $aB[2] And $aB[0] < $aA[2] And $aA[1] < $aB[3] And $aB[1] < $aA[3])
EndFunc

; Tuiles de cote $iTile, calees sur l'origine du monde, qui touchent
; l'intersection de $aA et $aB (supposee non vide) : indices de $iX0 a $iX1 et
; de $iY0 a $iY1, bornes comprises.
Func LightRules_SurroundTileRange(ByRef $aA, ByRef $aB, $iTile, ByRef $iX0, ByRef $iY0, ByRef $iX1, ByRef $iY1)
    Local $fX0 = ($aA[0] > $aB[0] ? $aA[0] : $aB[0])
    Local $fY0 = ($aA[1] > $aB[1] ? $aA[1] : $aB[1])
    Local $fX1 = ($aA[2] < $aB[2] ? $aA[2] : $aB[2])
    Local $fY1 = ($aA[3] < $aB[3] ? $aA[3] : $aB[3])
    $iX0 = Floor($fX0 / $iTile)
    $iY0 = Floor($fY0 / $iTile)
    ; Bord exclu : une intersection qui s'arrete pile sur une tuile ne la prend pas.
    $iX1 = Ceiling($fX1 / $iTile) - 1
    $iY1 = Ceiling($fY1 / $iTile) - 1
EndFunc

; Boite entiere (x0, y0, x1, y1) qui contient le rectangle ($fX, $fY, $fW,
; $fH), elargie de $iPad et bornee a [0, $iMaxW] x [0, $iMaxH]. Rend False si
; elle est vide.
Func LightRules_PixelBox($fX, $fY, $fW, $fH, $iPad, $iMaxW, $iMaxH, ByRef $aBox)
    Local $iX0 = Floor($fX) - $iPad
    Local $iY0 = Floor($fY) - $iPad
    Local $iX1 = Ceiling($fX + $fW) + $iPad
    Local $iY1 = Ceiling($fY + $fH) + $iPad
    If $iX0 < 0 Then $iX0 = 0
    If $iY0 < 0 Then $iY0 = 0
    If $iX1 > $iMaxW Then $iX1 = $iMaxW
    If $iY1 > $iMaxH Then $iY1 = $iMaxH
    If $iX1 <= $iX0 Or $iY1 <= $iY0 Then Return False
    Local $aOut[4] = [$iX0, $iY0, $iX1, $iY1]
    $aBox = $aOut
    Return True
EndFunc

; Reunion de deux boites entieres ; $bHasA / $bHasB : la boite existe.
Func LightRules_UnionBox($bHasA, ByRef $aA, $bHasB, ByRef $aB, ByRef $aOut)
    If Not $bHasA And Not $bHasB Then Return False
    If Not $bHasA Then
        $aOut = $aB
        Return True
    EndIf
    If Not $bHasB Then
        $aOut = $aA
        Return True
    EndIf
    Local $aU[4] = [($aA[0] < $aB[0] ? $aA[0] : $aB[0]), ($aA[1] < $aB[1] ? $aA[1] : $aB[1]), _
            ($aA[2] > $aB[2] ? $aA[2] : $aB[2]), ($aA[3] > $aB[3] ? $aA[3] : $aB[3])]
    $aOut = $aU
    Return True
EndFunc

;--- Decor de Noel (hasWorldMod("xmas"), l. 3439) ------------------------------------

; Le mod de monde « xmas » etait active par le serveur ; ici, du 1er au 31
; decembre d'apres la date du PC. $iForce : -1 = la date decide, 0 = force eteint,
; 1 = force allume (touche de debug N).
; Coins des sapins, relatifs au coin de leur salle (derivation dans
; XmasDecor.au3).
Global Const $XMAS_CLASS_WALL_TREE_X = 95
; Classe (0, 6) : 5 plus bas que la grille, son pied tombait sur la ligne du mur
; au lieu du sol (les potions qu'il remplace posent le leur 10 plus bas).
Global Const $XMAS_CLASS_WALL_TREE_Y = 29
Global Const $XMAS_CLASS_FLOOR_TREE_X = 96
Global Const $XMAS_CLASS_FLOOR_TREE_Y = 73
Global Const $XMAS_STAFF_TREE_X = 68
Global Const $XMAS_STAFF_TREE_Y = 25
Global Const $XMAS_HOME_TREE_X = 84
Global Const $XMAS_HOME_TREE_Y = 8
; Case du sapin de la maison (collides = true).
Global Const $XMAS_HOME_TREE_CX = 4
Global Const $XMAS_HOME_TREE_CY = 3
; Pieds d'un acteur sur la case du sapin de la maison, relatifs au coin : le
; sapin passe devant James quand James est plus haut (derriere lui).
Global Const $XMAS_HOME_TREE_FEET_Y = 45

Func LightRules_IsXmas($iMonth, $iForce = -1)
    If Int($iForce) = 0 Then Return False
    If Int($iForce) = 1 Then Return True
    Return (Int($iMonth) = 12)
EndFunc

;--- Eddy ou Peggy en salle des profs (l. 2358) ----------------------------------------

Global Enum $STAFF_RESIDENT_NONE = 0, $STAFF_RESIDENT_EDDY, $STAFF_RESIDENT_PEGGY

;     if( rseed.random(100)<50 && !helperAvailable(Helper.Eddy) ) new iso.Eddy();
;     else if( rseed.random(100)<50 && !helperAvailable(Helper.Peggy) ) new iso.Peggy();
; Au plus un des deux, celui qui n'est pas propose comme assistant ; le second
; tirage n'a lieu que si Eddy n'est pas venu. $iRoll1 et $iRoll2 dans [0, 100[.
Func LightRules_StaffRoomResident($iRoll1, $iRoll2, $bEddyOffered, $bPeggyOffered)
    If Int($iRoll1) < 50 And Not $bEddyOffered Then Return $STAFF_RESIDENT_EDDY
    If Int($iRoll2) < 50 And Not $bPeggyOffered Then Return $STAFF_RESIDENT_PEGGY
    Return $STAFF_RESIDENT_NONE
EndFunc

;--- Place de Peggy en salle des profs (iso/Peggy.hx) -----------------------------

;     var pos = [{cx:5, cy:5, f:false}, {cx:2, cy:7, f:true}, {cx:1, cy:2, f:true},
;                {cx:5, cy:7, f:false}, {cx:5, cy:9, f:false}];
;     var pt = pos[rseed.random(pos.length)];
;     if( flip ) setStandPoint(0,1); else setStandPoint(1,0);
; Cinq places, tirees a l'arrivee. « f » retourne Peggy et deplace le point d'arret
; de James : devant elle (0, 1) au lieu d'a sa droite (1, 0).
Global Const $STAFF_PEGGY_POS_COUNT = 5

; Place $iIndex (repliee sur 0..4). Case de Peggy et sens.
Func LightRules_PeggyPos($iIndex, ByRef $iCx, ByRef $iCy, ByRef $bFlip)
    Local $aPos[$STAFF_PEGGY_POS_COUNT][3] = [[5, 5, 0], [2, 7, 1], [1, 2, 1], [5, 7, 0], [5, 9, 0]]
    Local $i = Mod(Int($iIndex), $STAFF_PEGGY_POS_COUNT)
    If $i < 0 Then $i += $STAFF_PEGGY_POS_COUNT
    $iCx = $aPos[$i][0]
    $iCy = $aPos[$i][1]
    $bFlip = ($aPos[$i][2] = 1)
EndFunc

;--- Graine du cours (issue #1313) -------------------------------------------------

;     var rseed = new mt.Rand(0); rseed.initSeed(cinit._solverInit._seed);  (Manager)
;     var rseed = new mt.Rand(0); rseed.initSeed(man.cinit._solverInit._seed); (Peggy)
; Les deux tirages sortent de la graine du cours, fournie par le serveur. Graine
; de remplacement : la mission et le nombre de cours joues. Elle ne bouge pas
; quand on recharge la partie et change d'un inter-cours au suivant.
Func LightRules_StaffRoomSeed($iMissionId, $iCoursesElapsed)
    Return (Int($iMissionId) * 1000) + Int($iCoursesElapsed)
EndFunc

; Tirages de l'arrivee pour la graine $iSeed : les deux jets d'Eddy et de Peggy
; (0..99, LightRules_StaffRoomResident) et la place de Peggy (0..4). Comme dans
; l'original, la place repart d'un generateur neuf initialise sur la meme graine.
Func LightRules_StaffRoomDraws($iSeed, ByRef $iRoll1, ByRef $iRoll2, ByRef $iPeggyPos)
    Local $iState = HelperOfferRules_RandInit($iSeed)
    $iRoll1 = HelperOfferRules_RandNext($iState, 100)
    $iRoll2 = HelperOfferRules_RandNext($iState, 100)
    Local $iPeggyState = HelperOfferRules_RandInit($iSeed)
    $iPeggyPos = HelperOfferRules_RandNext($iPeggyState, $STAFF_PEGGY_POS_COUNT)
EndFunc

; Point d'arret de James pour une place : sa case, et le pas qui le tourne vers
; Peggy une fois arrive (getStandDir).
Func LightRules_PeggyStand($iIndex, ByRef $iStandX, ByRef $iStandY, ByRef $iFaceDx, ByRef $iFaceDy)
    Local $iCx = 0, $iCy = 0, $bFlip = False
    LightRules_PeggyPos($iIndex, $iCx, $iCy, $bFlip)
    If $bFlip Then
        $iStandX = $iCx
        $iStandY = $iCy + 1
    Else
        $iStandX = $iCx + 1
        $iStandY = $iCy
    EndIf
    $iFaceDx = $iCx - $iStandX
    $iFaceDy = $iCy - $iStandY
EndFunc

; Peggy est-elle dessinee retournee ? Au repos elle l'est aux places sans « f »
; (mc.scaleX = flip ? 1 : -1), et elle se tourne quand elle parle a James
; (update : mc.scaleX = flip ? -1 : 1).
Func LightRules_PeggyMirrored($bFlip, $bTalking)
    Return (($bFlip ? True : False) = ($bTalking ? True : False))
EndFunc

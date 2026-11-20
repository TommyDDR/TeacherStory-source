#include-once

; Ambiance hors classe de l'original (issue #1177) : ce qui se calcule sans le
; jeu. Couleurs du fond « plasma », octaves du bruit qui le parcourt, cadences
; des evenements de fond, vague de l'arret maladie. Le rendu vit dans
; OffClassAmbience.au3 (tests : tests\test_off_class_ambience.au3).

; Scenes qui ont un fond plasma (Manager.hx setPlasma).
Global Enum $AMB_SCENE_NONE = 0, $AMB_SCENE_HOME, $AMB_SCENE_HOME_SICK, $AMB_SCENE_STAFF_ROOM

; setPlasma(c1, c2) : degrade vertical de c1 (haut) a c2 (bas).
Global Const $AMB_PLASMA_HOME_TOP = 0x793555
Global Const $AMB_PLASMA_HOME_BOTTOM = 0x201C37
Global Const $AMB_PLASMA_SICK_TOP = 0x283216
Global Const $AMB_PLASMA_SICK_BOTTOM = 0x445B39
Global Const $AMB_PLASMA_STAFF_TOP = 0x2E284F
Global Const $AMB_PLASMA_STAFF_BOTTOM = 0x3E4695

; plasma.bitmapData.perlinNoise(24, 12, 3, ..., fractal, gris, offsets) toutes
; les 2 images, a 1/3 de la resolution du buffer, pose en OVERLAY a 0.5. Sur un
; fond sombre (b < 0.5), cela donne b x (0.5 + n) : chaque canal est multiplie,
; la teinte est conservee. Bruit fractal de Flash (feTurbulence) :
; n = 0.5 + 0.5 x somme(p_i / 2^i), p_i bruit de gradient d'octave i. Trois
; octaves, les deux premieres glissent (offsets en pixels du plasma par image) :
Global Const $AMB_PLASMA_REFRESH_MS = 67
Global Const $AMB_PLASMA_PX_WORLD = 3           ; un pixel du plasma = 3 pixels du buffer
Global Const $AMB_PLASMA_BASE_X = 24            ; longueur d'onde de la 1re octave
Global Const $AMB_PLASMA_BASE_Y = 12
Global Const $AMB_PLASMA_SPEED = 0.9            ; le « s » du site d'appel
Global Const $AMB_PLASMA_OCTAVES = 3
Global Const $AMB_PLASMA_OCT_DX[3] = [0.1, -0.2, 0]
Global Const $AMB_PLASMA_OCT_DY[3] = [0.05, -0.15, 0]

; Evenements de fond (Manager.hx l. 8854) : toutes les 32 x 10 images, un objet
; perdu flotte (salle des profs, et maison en arret maladie).
Global Const $AMB_FLOAT_EVENT_MS = 10667
; Salle des profs (l. 8823) : feuilles toutes les 2 images, eclair dans 4 % des cas.
Global Const $AMB_LIGHTNING_CHANCE = 0.04

; Arret maladie a la maison (l. 8878) : DisplacementMapFilter vertical d'echelle
; cos(time x 0.12) x 1.5, l'image servant de carte (decalage <= 0.75 px buffer),
; seulement a 25 i/s et plus.
Global Const $AMB_WAVE_MIN_FPS = 25
Global Const $AMB_WAVE_FREQ = 0.12
Global Const $AMB_WAVE_SCALE = 1.5
Global Const $AMB_WAVE_LEVELS = 3
Global Const $AMB_WAVE_PERIOD = 64
Global Const $AMB_WAVE_BAND = 2
; Teacher.update en arret maladie : agonie toutes les 10 a 25 s (8 s apres un clic
; sur un objet), bulles toutes les 1 a 3 s.
Global Const $AMB_AGONY_MIN_MS = 10000
Global Const $AMB_AGONY_MAX_MS = 25000
Global Const $AMB_AGONY_AFTER_CLICK_MS = 8000
Global Const $AMB_BUBBLES_MIN_MS = 1000
Global Const $AMB_BUBBLES_MAX_MS = 3000

; Feuilles de la salle des profs et neige de Noel (issue #1298) : une colonne par
; tableau a une dimension, a capacite fixe, et le nombre de feuilles vivantes.
; Les ~165 feuilles du regime etabli naissent et meurent par dizaines chaque
; seconde : un tableau a deux dimensions redimensionne a chaque naissance et a
; chaque mort recopiait toute la population. Ici, une naissance ecrit a la fin,
; les mortes sont retirees par un seul tassement par pas, qui garde l'ordre des
; survivantes (donc l'ordre de dessin). La capacite double si elle est atteinte
; (jamais en jeu : le regime plafonne vers 340 feuilles).
Global Const $AMB_LEAVES_INITIAL_CAP = 512
; Nombre de paliers d'alpha du dessin : alpha arrondi au 1/16 (17 paliers, 0
; compris, qui ne dessine rien).
Global Const $AMB_LEAF_ALPHA_STEPS = 16
; Sous cet alpha, une feuille n'est pas dessinee.
Global Const $AMB_LEAF_ALPHA_MIN = 0.02
Global $g_iAmbLeafCount = 0
Global $g_afAmbLeafX[$AMB_LEAVES_INITIAL_CAP]       ; position
Global $g_afAmbLeafY[$AMB_LEAVES_INITIAL_CAP]
Global $g_afAmbLeafDx[$AMB_LEAVES_INITIAL_CAP]      ; vitesse
Global $g_afAmbLeafDy[$AMB_LEAVES_INITIAL_CAP]
Global $g_afAmbLeafGx[$AMB_LEAVES_INITIAL_CAP]      ; poussee par image
Global $g_afAmbLeafGy[$AMB_LEAVES_INITIAL_CAP]
Global $g_afAmbLeafFill[$AMB_LEAVES_INITIAL_CAP]    ; alpha du remplissage
Global $g_afAmbLeafAlpha[$AMB_LEAVES_INITIAL_CAP]   ; alpha (fondus d'entree et de sortie)
Global $g_afAmbLeafDa[$AMB_LEAVES_INITIAL_CAP]      ; pas du fondu d'entree
Global $g_afAmbLeafDelay[$AMB_LEAVES_INITIAL_CAP]   ; images avant de bouger
Global $g_afAmbLeafLife[$AMB_LEAVES_INITIAL_CAP]    ; images de vie restantes
Global $g_afAmbLeafSize[$AMB_LEAVES_INITIAL_CAP]    ; cote du carre (unites monde)

; Plus aucune feuille (changement de scene).
Func AmbLeaves_Reset()
    $g_iAmbLeafCount = 0
EndFunc

Func AmbLeaves_Count()
    Return $g_iAmbLeafCount
EndFunc

Func AmbLeaves_Capacity()
    Return UBound($g_afAmbLeafX)
EndFunc

; Une feuille de plus, a la fin (dessinee par-dessus les autres). Vitesse nulle.
Func AmbLeaves_Push($fX, $fY, $fGx, $fGy, $fFill, $fAlpha, $fDa, $fDelay, $fLife, $fSize)
    If $g_iAmbLeafCount >= UBound($g_afAmbLeafX) Then AmbLeaves_Grow(2 * UBound($g_afAmbLeafX))
    Local $i = $g_iAmbLeafCount
    $g_afAmbLeafX[$i] = $fX
    $g_afAmbLeafY[$i] = $fY
    $g_afAmbLeafDx[$i] = 0
    $g_afAmbLeafDy[$i] = 0
    $g_afAmbLeafGx[$i] = $fGx
    $g_afAmbLeafGy[$i] = $fGy
    $g_afAmbLeafFill[$i] = $fFill
    $g_afAmbLeafAlpha[$i] = $fAlpha
    $g_afAmbLeafDa[$i] = $fDa
    $g_afAmbLeafDelay[$i] = $fDelay
    $g_afAmbLeafLife[$i] = $fLife
    $g_afAmbLeafSize[$i] = $fSize
    $g_iAmbLeafCount = $i + 1
EndFunc

Func AmbLeaves_Grow($iCapacity)
    If $iCapacity <= UBound($g_afAmbLeafX) Then Return
    ReDim $g_afAmbLeafX[$iCapacity], $g_afAmbLeafY[$iCapacity], $g_afAmbLeafDx[$iCapacity], $g_afAmbLeafDy[$iCapacity]
    ReDim $g_afAmbLeafGx[$iCapacity], $g_afAmbLeafGy[$iCapacity], $g_afAmbLeafFill[$iCapacity], $g_afAmbLeafAlpha[$iCapacity]
    ReDim $g_afAmbLeafDa[$iCapacity], $g_afAmbLeafDelay[$iCapacity], $g_afAmbLeafLife[$iCapacity], $g_afAmbLeafSize[$iCapacity]
EndFunc

; Un pas de 1/30 s (Particle.update de l'original). Une feuille en attente ne
; fait que decompter son delai. Les autres : vitesse = (vitesse + poussee) x
; friction, position += vitesse ; tant qu'il reste de la vie, fondu d'entree
; plafonne a 1, puis fondu de sortie de 0.1 par image. Morte quand l'alpha est
; tombe a 0 apres la fin de vie. Les memes operations, dans le meme ordre, que
; l'ancien tableau a deux dimensions : resultat identique au bit pres.
Func AmbLeaves_Step($fFriction)
    Local $iW = 0
    For $i = 0 To $g_iAmbLeafCount - 1
        If $g_afAmbLeafDelay[$i] > 0 Then
            $g_afAmbLeafDelay[$i] -= 1
        Else
            Local $fDx = ($g_afAmbLeafDx[$i] + $g_afAmbLeafGx[$i]) * $fFriction
            Local $fDy = ($g_afAmbLeafDy[$i] + $g_afAmbLeafGy[$i]) * $fFriction
            $g_afAmbLeafDx[$i] = $fDx
            $g_afAmbLeafDy[$i] = $fDy
            $g_afAmbLeafX[$i] += $fDx
            $g_afAmbLeafY[$i] += $fDy
            Local $fLife = $g_afAmbLeafLife[$i] - 1
            $g_afAmbLeafLife[$i] = $fLife
            Local $fAlpha = $g_afAmbLeafAlpha[$i]
            If $fLife > 0 Then
                $fAlpha += $g_afAmbLeafDa[$i]
                If $fAlpha > 1 Then $fAlpha = 1
            Else
                $fAlpha -= 0.1
            EndIf
            $g_afAmbLeafAlpha[$i] = $fAlpha
            ; Morte : non recopiee, sa place revient a la suivante.
            If $fAlpha <= 0 And $fLife <= 0 Then ContinueLoop
        EndIf
        If $iW <> $i Then
            $g_afAmbLeafX[$iW] = $g_afAmbLeafX[$i]
            $g_afAmbLeafY[$iW] = $g_afAmbLeafY[$i]
            $g_afAmbLeafDx[$iW] = $g_afAmbLeafDx[$i]
            $g_afAmbLeafDy[$iW] = $g_afAmbLeafDy[$i]
            $g_afAmbLeafGx[$iW] = $g_afAmbLeafGx[$i]
            $g_afAmbLeafGy[$iW] = $g_afAmbLeafGy[$i]
            $g_afAmbLeafFill[$iW] = $g_afAmbLeafFill[$i]
            $g_afAmbLeafAlpha[$iW] = $g_afAmbLeafAlpha[$i]
            $g_afAmbLeafDa[$iW] = $g_afAmbLeafDa[$i]
            $g_afAmbLeafDelay[$iW] = $g_afAmbLeafDelay[$i]
            $g_afAmbLeafLife[$iW] = $g_afAmbLeafLife[$i]
            $g_afAmbLeafSize[$iW] = $g_afAmbLeafSize[$i]
        EndIf
        $iW += 1
    Next
    $g_iAmbLeafCount = $iW
EndFunc

; Palier d'alpha du dessin d'une feuille, 0..$AMB_LEAF_ALPHA_STEPS : alpha x
; alpha du remplissage, arrondi au 1/16. 0 = rien a dessiner (en attente, alpha
; sous le seuil, ou arrondi a 0 : un remplissage d'alpha nul ne change aucun
; pixel).
Func AmbLeaves_AlphaLevel($i)
    If $g_afAmbLeafDelay[$i] > 0 Then Return 0
    Local $fA = $g_afAmbLeafAlpha[$i] * $g_afAmbLeafFill[$i]
    If $fA <= $AMB_LEAF_ALPHA_MIN Then Return 0
    Local $iLevel = Round($fA * $AMB_LEAF_ALPHA_STEPS)
    If $iLevel > $AMB_LEAF_ALPHA_STEPS Then Return $AMB_LEAF_ALPHA_STEPS
    Return $iLevel
EndFunc

; Feuilles rangees par palier d'alpha pour un dessin par lots (issue #1298) : un
; seul remplissage de rectangles par palier au lieu d'un par feuille. Remplit
; $aiLevel[i] (palier de la feuille i, 0 = pas dessinee) et $aiStart[k] (rang du
; premier rectangle du palier k dans la liste rangee ; $aiStart[k + 1] -
; $aiStart[k] rectangles). Paliers croissants, et dans un palier l'ordre des
; feuilles. Ordre de dessin change donc : la ou deux points se recouvrent, le
; melange peut differer de +-1/255.
Func AmbLeaves_BucketLevels(ByRef $aiLevel, ByRef $aiStart)
    Local $iCount = $g_iAmbLeafCount
    ReDim $aiLevel[$iCount]
    Local $aiNew[$AMB_LEAF_ALPHA_STEPS + 2]
    For $k = 0 To $AMB_LEAF_ALPHA_STEPS + 1
        $aiNew[$k] = 0
    Next
    ; AmbLeaves_AlphaLevel en ligne : un appel de fonction par feuille pesait
    ; ~2 us d'interpreteur, 30 fois par seconde.
    For $i = 0 To $iCount - 1
        Local $iLevel = 0
        If $g_afAmbLeafDelay[$i] <= 0 Then
            Local $fA = $g_afAmbLeafAlpha[$i] * $g_afAmbLeafFill[$i]
            If $fA > $AMB_LEAF_ALPHA_MIN Then
                $iLevel = Round($fA * $AMB_LEAF_ALPHA_STEPS)
                If $iLevel > $AMB_LEAF_ALPHA_STEPS Then $iLevel = $AMB_LEAF_ALPHA_STEPS
            EndIf
        EndIf
        $aiLevel[$i] = $iLevel
        If $iLevel > 0 Then $aiNew[$iLevel + 1] += 1
    Next
    For $k = 1 To $AMB_LEAF_ALPHA_STEPS + 1
        $aiNew[$k] += $aiNew[$k - 1]
    Next
    $aiStart = $aiNew
EndFunc

; Deux entiers de 32 bits ecrits en un seul entier de 64 bits (petit-boutiste :
; $iLow d'abord, $iHigh ensuite), pour remplir les GpRect en deux ecritures au
; lieu de quatre. $iLow negatif : son complement a deux sur 32 bits.
Global Const $AMB_LEAF_PACK_HIGH = 4294967296       ; 2^32
Global Const $AMB_LEAF_PACK_SQUARE = 4294967297     ; c x (2^32 + 1) = (c, c)
Func AmbLeaves_PackPair($iLow, $iHigh)
    If $iLow < 0 Then $iLow += $AMB_LEAF_PACK_HIGH
    Return $iHigh * $AMB_LEAF_PACK_HIGH + $iLow
EndFunc

; Alpha (0..255) d'un palier : le meme arrondi que l'ancien dessin.
Func AmbLeaves_LevelAlpha($iLevel)
    Local $iA = Int($iLevel * 255 / $AMB_LEAF_ALPHA_STEPS)
    If $iA > 255 Then Return 255
    Return $iA
EndFunc

; Scene d'ambiance : $bHome / $bSick / $bStaffRoom -> $AMB_SCENE_*.
Func AmbienceRules_Scene($bHome, $bSick, $bStaffRoom)
    If $bStaffRoom Then Return $AMB_SCENE_STAFF_ROOM
    If $bHome Then Return ($bSick ? $AMB_SCENE_HOME_SICK : $AMB_SCENE_HOME)
    Return $AMB_SCENE_NONE
EndFunc

; Couleurs (RGB) du degrade d'une scene.
Func AmbienceRules_PlasmaColors($iScene, ByRef $iTop, ByRef $iBottom)
    Switch $iScene
        Case $AMB_SCENE_HOME_SICK
            $iTop = $AMB_PLASMA_SICK_TOP
            $iBottom = $AMB_PLASMA_SICK_BOTTOM
        Case $AMB_SCENE_STAFF_ROOM
            $iTop = $AMB_PLASMA_STAFF_TOP
            $iBottom = $AMB_PLASMA_STAFF_BOTTOM
        Case Else
            $iTop = $AMB_PLASMA_HOME_TOP
            $iBottom = $AMB_PLASMA_HOME_BOTTOM
    EndSwitch
EndFunc

; Poids d'une octave du bruit fractal de Flash : 1, 1/2, 1/4 (non normalises,
; la somme est ramenee dans [0, 1] par le 0.5 de n).
Func AmbienceRules_OctaveWeight($iOctave)
    Return 1 / (2 ^ $iOctave)
EndFunc

; Ecart au gris d'une octave : d = w(n - 0.5), n etant la valeur de la tuile de
; l'octave dans [0, 1] (n = 0.5 + 0.5 p). Le plasma vaut b x produit(1 + d_i).
Func AmbienceRules_OctaveDelta($fN, $fWeight)
    Return $fWeight * ($fN - 0.5)
EndFunc

; Decalage du motif d'une octave apres $fMs, en pixels du plasma : le motif
; glisse a l'oppose de l'offset de l'original.
Func AmbienceRules_OctaveShift($iOctave, $fMs, $bY)
    Local $fFrames = $fMs * 30 / 1000
    If $bY Then Return -$AMB_PLASMA_SPEED * $AMB_PLASMA_OCT_DY[$iOctave] * $fFrames
    Return -$AMB_PLASMA_SPEED * $AMB_PLASMA_OCT_DX[$iOctave] * $fFrames
EndFunc

; GDI+ n'a pas de melange multiplicatif. Un voile blanc pour eclaircir ajoute la
; meme quantite aux trois canaux et delave la teinte (issue #1262). Le plasma
; n'utilise donc que des voiles noirs, sur un degrade eclairci d'avance :
; degrade b x K, K = produit(1 + dmax_i), puis par octave un noir d'alpha
; a = 1 - (1 + d) / (1 + dmax). Resultat : b x produit(1 + d_i), teinte intacte.
Func AmbienceRules_VeilAlpha($fDelta, $fDeltaMax)
    Local $fA = 1 - (1 + $fDelta) / (1 + $fDeltaMax)
    If $fA < 0 Then Return 0
    If $fA > 1 Then Return 1
    Return $fA
EndFunc

; Bruit de gradient (Perlin) periodique en ($fX, $fY), coordonnees en mailles du
; reseau de $iL x $iL : gradients unitaires ($aGx, $aGy indexes [x][y]), raccord
; quintique 6t^5 - 15t^4 + 10t^3. Nul aux noeuds, dans ~[-0.7, 0.7].
Func AmbienceRules_GradientNoise(ByRef $aGx, ByRef $aGy, $iL, $fX, $fY)
    Local $iX0 = Floor($fX), $iY0 = Floor($fY)
    Local $fTx = $fX - $iX0, $fTy = $fY - $iY0
    Local $iXa = Mod(Mod($iX0, $iL) + $iL, $iL), $iYa = Mod(Mod($iY0, $iL) + $iL, $iL)
    Local $iXb = Mod($iXa + 1, $iL), $iYb = Mod($iYa + 1, $iL)
    Local $f00 = $aGx[$iXa][$iYa] * $fTx + $aGy[$iXa][$iYa] * $fTy
    Local $f10 = $aGx[$iXb][$iYa] * ($fTx - 1) + $aGy[$iXb][$iYa] * $fTy
    Local $f01 = $aGx[$iXa][$iYb] * $fTx + $aGy[$iXa][$iYb] * ($fTy - 1)
    Local $f11 = $aGx[$iXb][$iYb] * ($fTx - 1) + $aGy[$iXb][$iYb] * ($fTy - 1)
    Local $fU = $fTx * $fTx * $fTx * ($fTx * ($fTx * 6 - 15) + 10)
    Local $fV = $fTy * $fTy * $fTy * ($fTy * ($fTy * 6 - 15) + 10)
    Local $fTop = $f00 + ($f10 - $f00) * $fU
    Local $fBot = $f01 + ($f11 - $f01) * $fU
    Return $fTop + ($fBot - $fTop) * $fV
EndFunc

; Eclair diffus (fx.plasmaLightning) : halo blanc d'alpha a pose en OVERLAY, soit
; b x (1 + a) sur ce fond sombre, teinte gardee (issue #1262). Equivalent en
; melange normal : la couleur 2b a l'alpha a. b = le degrade de la scene a la
; hauteur $fT (0 en haut, 1 en bas) du halo.
Func AmbienceRules_HaloTint($iTop, $iBottom, $fT)
    If $fT < 0 Then $fT = 0
    If $fT > 1 Then $fT = 1
    Local $iOut = 0
    For $iShift = 0 To 16 Step 8
        Local $iA = BitAND(BitShift($iTop, $iShift), 0xFF)
        Local $iB = BitAND(BitShift($iBottom, $iShift), 0xFF)
        $iOut = BitOR($iOut, BitShift(Round($iA + ($iB - $iA) * $fT), -$iShift))
    Next
    Return AmbienceRules_ScaleColor($iOut, 2)
EndFunc

; Couleur RGB multipliee par $fK, canal par canal, bornee a 255.
Func AmbienceRules_ScaleColor($iRgb, $fK)
    Local $iOut = 0
    For $iShift = 0 To 16 Step 8
        Local $iC = Round(BitAND(BitShift($iRgb, $iShift), 0xFF) * $fK)
        If $iC > 255 Then $iC = 255
        If $iC < 0 Then $iC = 0
        $iOut = BitOR($iOut, BitShift($iC, -$iShift))
    Next
    Return $iOut
EndFunc

; Vague de l'arret maladie (issue #1179) : les colonnes sont reparties en
; $AMB_WAVE_LEVELS niveaux par une sinusoide de $AMB_WAVE_PERIOD pixels logiques ;
; niveau -N..N, 0 = immobile.
Func AmbienceRules_WaveLevel($iX)
    Local $fS = Sin(2 * 3.14159265 * $iX / $AMB_WAVE_PERIOD)
    Return Round($fS * $AMB_WAVE_LEVELS)
EndFunc

; Decalage vertical (pixels logiques, non arrondi : la vue est redessinee avec
; interpolation) des colonnes de niveau $iLevel a l'image $fFrame (continue).
; Niveau extreme = 0.75 px buffer, l'amplitude de l'original.
Func AmbienceRules_WaveShift($iLevel, $fFrame, $iScale)
    If $iLevel = 0 Then Return 0
    Local $fWorld = 0.5 * $AMB_WAVE_SCALE * Cos($fFrame * $AMB_WAVE_FREQ)
    Return $iLevel / $AMB_WAVE_LEVELS * $fWorld * $iScale
EndFunc

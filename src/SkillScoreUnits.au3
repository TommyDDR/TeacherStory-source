#include-once

; Conversions des unites de l'original vers celles du jeu, pour les partitions
; de skill de James (SkillScore.au3, issue #1133).
;
; POURQUOI UN MODULE A PART : SkillScore.au3 joue des sons, des effets et touche
; aux eleves, il n'est pas incluable depuis tests\. Les quatre conversions
; ci-dessous, elles, ne dependent de rien -- meme parti pris que SkillHopCurve.au3
; et StudentAnimTimeline.au3 --, et ce sont elles qui portent la fidelite : une
; erreur de signe ou d'echelle ici decale TOUTES les partitions.
;
; Le repere : un pixel de l'original (buffer non agrandi) vaut une unite monde du
; jeu ($WORLD_RENDER_SCALE = 2, comme l'UPSCALE de l'original). Une case iso fait
; 14 x 7 (Iso.isoToScreenStatic) : x = (cx - cy) * 14, y = (cx + cy) * 7, et la
; salle du jeu a le meme pas ($SCENE_COLUMN_STEP_X/Y = 14/7).

; Cadence de simulation de l'original (swf-header 680:390:30).
Global Const $SKS_UNITS_ORIG_FPS = 30

; Demi-largeur et demi-hauteur d'une case iso, en pixels de l'original.
Global Const $SKS_UNITS_CASE_HALF_W = 14
Global Const $SKS_UNITS_CASE_HALF_H = 7

; Iso.jump(d) : altitude de depart et gravite par image (Iso.hx, update).
Global Const $SKS_UNITS_JUMP_START = 0.1
Global Const $SKS_UNITS_JUMP_GRAVITY = 0.7
; Garde-fou de la simulation : un saut ne dure jamais plus que ce nombre d'images.
Global Const $SKS_UNITS_JUMP_MAX_FRAMES = 300

; Manager.shake(pow, d) : tween de buffer.render.y vers y + 5 * pow.
Global Const $SKS_UNITS_SHAKE_PX_PER_POW = 5

; La salle de classe de l'original (Manager.updateConstants, Class) : 12 x 12
; cases. L'axe x de l'original est celui de nos COLONNES (la porte est en x = 1,
; cote colonnes basses), l'axe y celui de nos RANGEES a rebours et a demi-pas : une
; case en y vaut un demi-pas de rangee ($SCENE_GRID_STEP = 28 x -14, deux cases
; iso), et y grandit vers le tableau (BOARD.y = RHEI - 1) quand nos rangees
; grandissent vers le fond.
Global Const $SKS_UNITS_ORIG_RWID = 12
Global Const $SKS_UNITS_ORIG_RHEI = 12
; Recalage des deux grilles (US #1160), mesure sur un calque des trois salles :
; la porte, l'estrade (x 3..8, y 9..11), le bureau (5, 9), le globe (10, 10), le
; decor et les sieges des tables tombent sur les cases de l'original quand la
; case x = 0 est en colonne -2 et la case y = 0 en rangee 3.225 (un eleve assis
; est alors en (0.5, 0.95) de sa case, comme Student.getInCasePos). Le premier
; recalage (#1133) centrait les 12 cases sur le sol et tombait une case trop
; loin du tableau : le mobilier n'est pas centre sur le sol de la salle.
Global Const $SKS_UNITS_ORIG_X0_COL = -2.0
Global Const $SKS_UNITS_ORIG_Y0_ROW = 3.225
Global Const $SKS_UNITS_ORIG_Y_TO_ROW = 0.5

; Projection de la salle de l'original (Iso.isoToScreenStatic) : la case (cx, cy)
; tombe a l'ecran en (CENTER_X + (cx - cy) * 14, CENTER_Y + (cx + cy) * 7).
Global Const $SKS_UNITS_ORIG_CENTER_X = 185
Global Const $SKS_UNITS_ORIG_CENTER_Y = 30

; Point d'ecran de l'original -> position en cases de la salle (inverse
; d'isoToScreenStatic, au sol), pour les effets poses en coordonnees d'ecran
; absolues (fx.dustCeil(200, 100, 200) de la crise de nerfs, issue #1175).
Func SkillScoreUnits_OrigScreenToCase($fScreenX, $fScreenY, ByRef $fX, ByRef $fY)
    Local $fDiff = ($fScreenX - $SKS_UNITS_ORIG_CENTER_X) / ($SKS_UNITS_CASE_HALF_W)
    Local $fSum = ($fScreenY - $SKS_UNITS_ORIG_CENTER_Y) / ($SKS_UNITS_CASE_HALF_H)
    $fX = ($fSum + $fDiff) / 2
    $fY = ($fSum - $fDiff) / 2
EndFunc

; Decalage MONDE d'un Iso.pull(dx, dy), exprime en cases.
Func SkillScoreUnits_CaseToWorldX($fDx, $fDy)
    Return ($fDx - $fDy) * $SKS_UNITS_CASE_HALF_W
EndFunc

Func SkillScoreUnits_CaseToWorldY($fDx, $fDy)
    Return ($fDx + $fDy) * $SKS_UNITS_CASE_HALF_H
EndFunc

; Case x de la salle de l'original vers une colonne (fractionnaire) de la grille.
Func SkillScoreUnits_OrigXToCol($fX)
    Return $SKS_UNITS_ORIG_X0_COL + $fX
EndFunc

; Case y de la salle de l'original vers une rangee (fractionnaire) de la grille.
Func SkillScoreUnits_OrigYToRow($fY)
    Return $SKS_UNITS_ORIG_Y0_ROW - ($fY * $SKS_UNITS_ORIG_Y_TO_ROW)
EndFunc

; Iso.jump(d), simule image par image comme dans l'original :
;     dh = d ; ch = 0.1
;     a chaque image : si ch > 0 alors dh -= 0.7 ; ch += dh ; si ch <= 0 alors fin
; Rend la hauteur maximale atteinte (pixels de l'original = unites monde), et le
; nombre d'images du saut en sortie ByRef.
Func SkillScoreUnits_SimulateJump($fPower, ByRef $iFrames)
    Local $fCh = $SKS_UNITS_JUMP_START
    Local $fDh = $fPower
    Local $fPeak = 0
    $iFrames = 0
    If $fPower <= 0 Then Return 0

    While $iFrames < $SKS_UNITS_JUMP_MAX_FRAMES
        If $fCh > 0 Then $fDh -= $SKS_UNITS_JUMP_GRAVITY
        $fCh += $fDh
        $iFrames += 1
        If $fCh <= 0 Then ExitLoop
        If $fCh > $fPeak Then $fPeak = $fCh
    WEnd
    Return $fPeak
EndFunc

; Hauteur du saut jump(d), en unites monde.
Func SkillScoreUnits_JumpPeak($fPower)
    Local $iFrames = 0
    Return SkillScoreUnits_SimulateJump($fPower, $iFrames)
EndFunc

; Duree du saut jump(d), en ms.
Func SkillScoreUnits_JumpMs($fPower)
    Local $iFrames = 0
    SkillScoreUnits_SimulateJump($fPower, $iFrames)
    Return Int($iFrames * 1000 / $SKS_UNITS_ORIG_FPS)
EndFunc

; Amplitude, en pixels logiques, d'un shake(pow, d) de l'original. Le rendu agrandi
; de l'original et la vue logique du jeu sont tous deux a deux pixels par unite.
Func SkillScoreUnits_ShakePx($fPow)
    Local $f = $fPow * $SKS_UNITS_SHAKE_PX_PER_POW
    If $f <= 0 Then Return 0
    Local $i = Int($f + 0.5)
    If $i < 1 Then $i = 1
    Return $i
EndFunc

; Courbe TBurnIn du tween de l'original (pull) : bezier(0, 1, 1, 1), soit
; 1 - (1 - t)^3. Depart rapide, arrivee en douceur.
Func SkillScoreUnits_BurnIn($fT)
    If $fT <= 0 Then Return 0
    If $fT >= 1 Then Return 1
    Local $fU = 1 - $fT
    Return 1 - $fU * $fU * $fU
EndFunc

; Courbe de Bezier cubique des tweens de l'original (mt.deepnight.Tweenie) : les
; quatre points de controle, de 0 a 1.
Func SkillScoreUnits_Bezier($fT, $fP0, $fP1, $fP2, $fP3)
    If $fT <= 0 Then Return $fP0
    If $fT >= 1 Then Return $fP3
    Local $fU = 1 - $fT
    Return $fU * $fU * $fU * $fP0 + 3 * $fU * $fU * $fT * $fP1 + 3 * $fU * $fT * $fT * $fP2 + $fT * $fT * $fT * $fP3
EndFunc

; Enveloppe du tween TShakeBoth (Manager.shake) : bezier(0.5, 1.22, 1.25, 0).
; Part de la moitie de l'amplitude, culmine a ~1 vers t = 0.45, retombe a 0 a
; l'echeance (retour exact a la position d'origine, issue #1183).
Func SkillScoreUnits_ShakeBothEnvelope($fT)
    Return SkillScoreUnits_Bezier($fT, 0.5, 1.22, 1.25, 0)
EndFunc

; Ecart d'une image de TShakeBoth (Tweenie.update) : from + random() x courbe(t)
; x dist x (random(2) x 2 - 1). $fRand dans [0, 1[ et $iSignBit (0 ou 1) sont
; tires par l'appelant ; rendu en pixels entiers.
Func SkillScoreUnits_ShakeBothOffset($iAmplitude, $fT, $fRand, $iSignBit)
    Local $iPx = Round($fRand * SkillScoreUnits_ShakeBothEnvelope($fT) * $iAmplitude)
    If $iSignBit = 0 Then Return -$iPx
    Return $iPx
EndFunc

; TEaseOut : bezier(0, 0.5, 1, 1). Depart franc, arrivee douce (fx.teint).
Func SkillScoreUnits_EaseOut($fT)
    Return SkillScoreUnits_Bezier($fT, 0, 0.5, 1, 1)
EndFunc

; TEaseIn : bezier(0, 0, 0.5, 1). Depart lent (le shakeX d'« Odeur deplaisante »).
Func SkillScoreUnits_EaseIn($fT)
    Return SkillScoreUnits_Bezier($fT, 0, 0, 0.5, 1)
EndFunc

; fx.teint(iso, col, ratio, duration) : part de la couleur melee au sprite a
; l'instant $fT (0..1) -- ratio x sin(t x 3.14), t suivant le TEaseOut du tween.
Func SkillScoreUnits_TeintFactor($fRatio, $fT)
    If $fT <= 0 Or $fT >= 1 Then Return 0
    Local $f = $fRatio * Sin(SkillScoreUnits_EaseOut($fT) * 3.14)
    If $f < 0 Then Return 0
    Return $f
EndFunc

; Instant (0..1) ou la teinte culmine : sin(EaseOut(t) x 3.14) est maximal quand
; EaseOut(t) = 0.5. Les eleves n'ont qu'une teinte de tete en deux temps, montee
; puis descente ; c'est la part de la duree a donner a la montee.
Func SkillScoreUnits_TeintPeakT()
    Local $fLo = 0, $fHi = 1
    For $i = 1 To 30
        Local $fMid = ($fLo + $fHi) / 2
        If SkillScoreUnits_EaseOut($fMid) < 0.5 Then
            $fLo = $fMid
        Else
            $fHi = $fMid
        EndIf
    Next
    Return ($fLo + $fHi) / 2
EndFunc

; Color.lighten / Color.darken de l'original, par canal : vers le blanc ou vers le
; noir de la part $fRatio (pop() : texte eclairci de 0.4, contour assombri de 0.5).
Func SkillScoreUnits_Lighten($iRgb, $fRatio)
    Local $iOut = 0
    For $iShift = 16 To 0 Step -8
        Local $iC = BitAND(BitShift($iRgb, $iShift), 0xFF)
        $iC = Int($iC + (255 - $iC) * $fRatio + 0.5)
        If $iC > 255 Then $iC = 255
        $iOut = BitOR(BitShift($iOut, -8), $iC)
    Next
    Return $iOut
EndFunc

Func SkillScoreUnits_Darken($iRgb, $fRatio)
    Local $iOut = 0
    For $iShift = 16 To 0 Step -8
        Local $iC = BitAND(BitShift($iRgb, $iShift), 0xFF)
        $iC = Int($iC * (1 - $fRatio) + 0.5)
        If $iC < 0 Then $iC = 0
        $iOut = BitOR(BitShift($iOut, -8), $iC)
    Next
    Return $iOut
EndFunc

; Altitude d'un projectile en cloche a la progression $fP (0..1) : le
; « sin(progress x 3.14) x h » des onUpdate de l'original (petard, projObject).
Func SkillScoreUnits_ArcLift($fP, $fHeight)
    If $fP <= 0 Or $fP >= 1 Then Return 0
    Return Sin($fP * 3.14) * $fHeight
EndFunc

; Direction de l'original (0..3, Teacher.setDir) vers la vue et le miroir du jeu.
; L'original montre le clip de DOS pour 0 et 3, de FACE pour 1 et 2, et retourne le
; sprite (scaleX = -1) pour 0 et 1. James y regarde vers +x en dir 1 (en bas a
; droite), +y en dir 2 (en bas a gauche), -x en dir 3 (en haut a gauche) et -y en
; dir 0 (en haut a droite) : Iso.getStandDir, Fx.getDirs.
;
; La feuille du jeu est le MIROIR du clip de l'original, de face comme de dos
; (tools/james_sheet/report.txt : « Calage FRONT_STAND ... miroir=True », « Calage
; BACK_STAND ... miroir=True ») : sans miroir elle montre ce que l'original
; affiche retourne, donc dir 0 et dir 1 ; retournee, dir 3 et dir 2 (issue #1350).
;   dir 0 : dos, sans miroir      dir 3 : dos, miroir
;   dir 1 : face, sans miroir     dir 2 : face, miroir
; C'est aussi le sens de la marche (NavClass_TeacherUpdate, Iso.updateDir) : un
; pas vers la droite de l'ecran -- +x ou -y -- se fait sans miroir.
Func SkillScoreUnits_DirIsBack($iDir)
    Return ($iDir = 0 Or $iDir = 3)
EndFunc

Func SkillScoreUnits_DirIsFlipped($iDir)
    Return ($iDir = 2 Or $iDir = 3)
EndFunc

; L'inverse : la direction de l'original que montre James dans le jeu.
Func SkillScoreUnits_DirFromView($bBack, $bFlip)
    If $bBack Then Return ($bFlip ? 3 : 0)
    Return ($bFlip ? 2 : 1)
EndFunc

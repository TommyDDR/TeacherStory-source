#include-once
#include "..\src\gfx\OrbGeom.au3"
#include "_assert.au3"

; Confinement des particules de l'orbe de self-control au disque (issue #1004).
;
; Le debordement n'etait jusqu'ici retenu par rien : le source ne testait la distance
; qu'a la NAISSANCE, et sur le seul centre de la particule. Il ne se voyait pas tant
; qu'un patch de hudOver etait re-blitte par-dessus l'orbe apres le composite -- son
; pourtour opaque faisait masque. Le patch supprime (il posait le verre deux fois et
; passait devant les overlays plein ecran), bulles et fumee sortaient a l'ecran.
;
; Les deux fonctions testees ici sont ce qui les retient. Elles vivent dans OrbGeom.au3
; et non dans l'emetteur : le moteur gfx ne s'inclut pas hors du jeu (Utils.au3 lit des
; globals de main.au3), alors que ce module-la ne depend de rien.
;
;   Fx_OrbTopY          le toit du disque a une abscisse donnee -- la limite qui
;                       descend a mesure qu'on s'ecarte du centre, celle qu'ignorait le
;                       portage et par laquelle les bulles sortaient DE COTE ;
;   Fx_OrbFramesToRise  le nombre de frames avant de l'atteindre, vitesse et
;                       acceleration comprises, pour en faire une borne de VIE.
;
; La derniere section rejoue l'integration du moteur (dy += gy PUIS y += dy, cf.
; Particle_Step) : c'est elle qui verifie le contrat qui compte -- au terme des frames
; annoncees, la particule n'a pas franchi la limite.

Func Test_OrbConfine()
    _Test_Section("Confinement de l'orbe (#1004)")

    ; --- Le toit du disque ---------------------------------------------------
    ; Au centre, le sommet ; au bord, l'ordonnee du centre ; entre les deux, le
    ; cercle. C'est ce profil qui manquait : le portage ne connaissait que le
    ; sommet, donc laissait sortir tout ce qui montait ailleurs qu'au milieu.
    _eq(Fx_OrbTopY(0, 100, 21), 79, "toit au centre = cy - rayon")
    _eq(Fx_OrbTopY(21, 100, 21), 100, "toit au bord = cy")
    _eq(Fx_OrbTopY(-21, 100, 21), 100, "toit au bord, cote gauche")
    _eq(Round(Fx_OrbTopY(12, 100, 20), 4), Round(100 - Sqrt(400 - 144), 4), "toit a mi-chemin")
    _eq(Fx_OrbTopY(12, 100, 20), Fx_OrbTopY(-12, 100, 20), "profil symetrique")

    ; Hors du disque il n'y a plus de hauteur a parcourir : l'ordonnee du centre,
    ; et non une racine negative.
    _eq(Fx_OrbTopY(30, 100, 21), 100, "hors du disque = cy (pas de racine negative)")

    ; --- Frames avant la limite ----------------------------------------------
    ; Rien a parcourir : la particule est deja a la limite (ou au-dessus).
    _eq(Fx_OrbFramesToRise(0, -1, 0), 0, "montee nulle = 0 frame")
    _eq(Fx_OrbFramesToRise(-5, -1, 0), 0, "deja au-dessus de la limite = 0 frame")

    ; Ni vitesse ni acceleration ascendantes : la particule ne sortira jamais, et
    ; sa vie ne doit surtout pas etre plafonnee (-1, et non 0 qui la tuerait).
    _eq(Fx_OrbFramesToRise(10, 0, 0), -1, "immobile : aucune sortie a prevoir")
    _eq(Fx_OrbFramesToRise(10, 1, 0), -1, "qui descend : aucune sortie a prevoir")

    ; Mouvement lineaire (les bulles : gy = 0, frictY = 1). C'est le calcul que
    ; faisait deja le plafond, a l'identique.
    _eq(Fx_OrbFramesToRise(10, -2, 0), 5, "lineaire : 10 px a 2 px/frame = 5 frames")
    _eq(Fx_OrbFramesToRise(3, -0.5, 0), 6, "lineaire : 3 px a 0,5 px/frame = 6 frames")

    ; Mouvement accelere (gouttes et fumee : dy = 0, gy < 0). Plus l'acceleration
    ; est forte, plus la limite arrive tot.
    _ok(Fx_OrbFramesToRise(10, 0, -0.04) < Fx_OrbFramesToRise(10, 0, -0.02), "gy plus fort = limite plus tot")
    _ok(Fx_OrbFramesToRise(10, 0, -0.02) > 0, "accelere : une duree finie")

    ; --- Le contrat, rejoue sur l'integration du moteur ----------------------
    ; Particle_Step fait dy += gy PUIS y += dy : la particule monte d'une
    ; demi-frame d'avance sur la solution continue. La borne doit en tenir compte,
    ; sinon elle laisse sortir -- c'est tout l'objet du demi-pas de la formule.
    Local $aCases[6][3] = [ _
            [10, 0, -0.02], _
            [10, 0, -0.04], _
            [5, 0, -0.015], _
            [18, 0, -0.01], _
            [12, -0.25, -0.02], _
            [7, -0.1, 0]]
    Local $fRise, $fDy, $fGy, $fFrames, $fY, $fD, $iSteps
    For $i = 0 To UBound($aCases) - 1
        $fRise = $aCases[$i][0]
        $fDy = $aCases[$i][1]
        $fGy = $aCases[$i][2]
        $fFrames = Fx_OrbFramesToRise($fRise, $fDy, $fGy)

        ; Integration a pas entiers, exactement comme le moteur.
        $fY = 0
        $fD = $fDy
        $iSteps = Int($fFrames)
        For $n = 1 To $iSteps
            $fD += $fGy
            $fY += $fD
        Next
        ; $fY est negatif : la particule est montee. Elle ne doit pas avoir
        ; depasse la limite avant la derniere frame annoncee. La tolerance est
        ; celle du flottant : la formule est EXACTE pour cette integration, et
        ; certains cas (le 4 : 24 frames pile) tombent juste sur la limite.
        _ok(-$fY <= $fRise + 0.000001, "cas " & $i & " : pas de sortie avant la fin de la vie annoncee")

        ; ... et la borne ne doit pas etre grossierement pessimiste non plus :
        ; une frame de plus suffit a atteindre la limite.
        $fD += $fGy
        $fY += $fD
        _ok(-$fY >= $fRise * 0.9, "cas " & $i & " : borne serree (la frame suivante y est)")
    Next
EndFunc

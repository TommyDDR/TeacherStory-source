#include-once
#include "..\src\CelebrationRules.au3"
#include "_assert.au3"

; Fete de toutes les competences : regles pures (issue #1367).
;
; Contrat teste :
;
;   1. LES PNJ : onze, les huit assistants, Einstein, le directeur et
;      l'infirmiere ; cles de repliques par PNJ.
;   2. LE CERCLE : premier PNJ devant James, tous a distance du centre, cercle
;      complet et symetrique ; la moitie droite regarde a gauche (#1384).
;   3. LE CALENDRIER : repliques a la suite, chacune visible un moment, fete qui
;      finit apres la derniere.
;   4. LES TIRAGES : bouche qui change a chaque pas, « Séleste » confiee a un
;      PNJ valide, replique dans 1..4.

Func Test_CelebrationRules()
    _Test_Section("Fete de toutes les competences (#1367)")

    ; --- 1. PNJ -----------------------------------------------------------------
    _eq(CelebrationRules_NpcCount(), 11, "onze PNJ dans le cercle")
    _eq(CelebrationRules_NpcKey(0), "AssistDwayne", "premier PNJ : Dwayne")
    _eq(CelebrationRules_NpcKey(8), "Einstein", "Einstein dans le cercle")
    _eq(CelebrationRules_NpcKey(9), "CorridorProf", "le directeur dans le cercle")
    _eq(CelebrationRules_NpcKey(10), "Medic", "l'infirmiere dans le cercle")
    _eq(CelebrationRules_NpcKey(11), "", "hors liste : cle vide")
    _eq(CelebrationRules_LineKey(3, 2), "Celebration_AssistNuke_2", "cle de replique")

    ; --- 2. Cercle --------------------------------------------------------------
    Local $fDx = 0, $fDy = 0
    CelebrationRules_GetCircleOffset(0, 11, $fDx, $fDy)
    _eq(Round($fDx), 0, "premier PNJ face a James : centre en x")
    _eq(Round($fDy), $CELEB_CIRCLE_RY, "premier PNJ devant James (en bas)")
    Local $bOnEllipse = True
    Local $fSumX = 0
    For $i = 0 To 10
        CelebrationRules_GetCircleOffset($i, 11, $fDx, $fDy)
        Local $fNorm = ($fDx / $CELEB_CIRCLE_RX) ^ 2 + ($fDy / $CELEB_CIRCLE_RY) ^ 2
        If Abs($fNorm - 1) > 0.0001 Then $bOnEllipse = False
        $fSumX += $fDx
    Next
    _ok($bOnEllipse, "tous les PNJ sur l'ellipse")
    _ok(Abs($fSumX) < 0.001, "cercle symetrique : decalages x equilibres")
    ; Moitie droite : regarde a gauche (issue #1384).
    Local $iRight = 0
    For $i = 0 To 10
        CelebrationRules_GetCircleOffset($i, 11, $fDx, $fDy)
        If CelebrationRules_IsOnRightHalf($fDx) Then $iRight += 1
    Next
    _eq($iRight, 5, "cinq PNJ sur la moitie droite")
    CelebrationRules_GetCircleOffset(0, 11, $fDx, $fDy)
    _ok(Not CelebrationRules_IsOnRightHalf($fDx), "PNJ devant James : pas retourne")
    _ok(CelebrationRules_IsOnRightHalf($CELEB_CIRCLE_RX), "bord droit : retourne")
    _ok(Not CelebrationRules_IsOnRightHalf(-$CELEB_CIRCLE_RX), "bord gauche : pas retourne")

    ; --- 3. Calendrier ----------------------------------------------------------
    _eq(CelebrationRules_GetLineStartMs(0), $CELEB_FIRST_LINE_MS, "premiere replique apres l'entree")
    _eq(CelebrationRules_GetLineStartMs(1) - CelebrationRules_GetLineStartMs(0), $CELEB_LINE_GAP_MS, "repliques espacees")
    _ok(Not CelebrationRules_IsSpeaking($CELEB_FIRST_LINE_MS - 1, 0), "personne ne parle avant la premiere replique")
    _ok(CelebrationRules_IsSpeaking($CELEB_FIRST_LINE_MS, 0), "le premier PNJ parle a son tour")
    _ok(Not CelebrationRules_IsSpeaking($CELEB_FIRST_LINE_MS + $CELEB_LINE_SHOW_MS, 0), "sa bulle part apres sa duree")
    _eq(CelebrationRules_GetDurationMs(11), CelebrationRules_GetLastLineEndMs(11) + $CELEB_END_PAD_MS, "fete finie apres la derniere replique")
    _ok(CelebrationRules_GetLastLineEndMs(11) > CelebrationRules_GetLineStartMs(10), "derniere replique visible")

    ; --- 4. Tirages -------------------------------------------------------------
    Local $bMouthOk = True
    For $n = 0 To 10
        Local $iPrev = CelebrationRules_GetMouthFrame(0, $n, 4)
        For $t = $CELEB_MOUTH_STEP_MS To 3000 Step $CELEB_MOUTH_STEP_MS
            Local $iFrame = CelebrationRules_GetMouthFrame($t, $n, 4)
            If $iFrame < 0 Or $iFrame > 3 Or $iFrame = $iPrev Then $bMouthOk = False
            $iPrev = $iFrame
        Next
    Next
    _ok($bMouthOk, "bouche : une image valide, jamais deux fois la meme de suite")
    _eq(CelebrationRules_GetMouthFrame($CELEB_MOUTH_STEP_MS - 1, 2, 4), CelebrationRules_GetMouthFrame(0, 2, 4), "bouche : meme image pendant un pas")
    _eq(CelebrationRules_GetMouthFrame(500, 3, 1), 0, "bouche a une image : toujours la premiere")
    _eq(CelebrationRules_PickSelesteSpeaker(11, 0), 0, "Seleste : tirage bas, premier PNJ")
    _eq(CelebrationRules_PickSelesteSpeaker(11, 0.9999), 10, "Seleste : tirage haut, dernier PNJ")
    _eq(CelebrationRules_PickSelesteSpeaker(0, 0.5), -1, "Seleste : personne sans PNJ")
    _eq(CelebrationRules_PickLine(0), 1, "replique : tirage bas")
    _eq(CelebrationRules_PickLine(0.9999), $CELEB_LINES_PER_NPC, "replique : tirage haut")
EndFunc

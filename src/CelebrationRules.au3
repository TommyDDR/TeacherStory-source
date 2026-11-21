#include-once

; ============================================================================
; Fete de toutes les competences : regles pures (issue #1367)
; ----------------------------------------------------------------------------
; Quand James possede toutes les competences deblocables, une fete se joue dans
; une salle de classe dont les tables sont poussees au fond : les PNJ en cercle autour de lui le
; felicitent chacun leur tour, des feux d'artifice eclatent au-dessus. Ce module
; ne dessine rien : liste des PNJ, cercle, calendrier des repliques, sauts et
; duree (tests\test_celebration_rules.au3). Le rendu : Celebration.au3.
; ============================================================================

; PNJ du cercle, dans l'ordre ou ils prennent la parole. Cle = celle du bestiaire
; (BestiaryRules.au3), qui sait les dessiner ; repliques = cles i18n
; « Celebration_<cle>_<n> », n de 1 a $CELEB_LINES_PER_NPC.
Global Const $CELEB_NPCS[11] = ["AssistDwayne", "AssistEddy", "AssistMuzot", "AssistNuke", "AssistPeggy", _
        "AssistSherlock", "AssistTippex", "AssistTizoc", "Einstein", "CorridorProf", "Medic"]
Global Const $CELEB_LINES_PER_NPC = 4

; Cercle autour de James, en unites monde (ellipse isometrique).
Global Const $CELEB_CIRCLE_RX = 62
Global Const $CELEB_CIRCLE_RY = 31

; Calendrier, en ms depuis le debut de la fete.
Global Const $CELEB_FIRST_LINE_MS = 900
Global Const $CELEB_LINE_GAP_MS = 2200
Global Const $CELEB_LINE_SHOW_MS = 3000
Global Const $CELEB_END_PAD_MS = 1200
; Le clic ne coupe la fete qu'apres ce delai : un clic de la page d'avant ne
; doit pas la sauter.
Global Const $CELEB_SKIP_AFTER_MS = 1500

; Feux d'artifice : un tir toutes les MIN..MAX ms, jusqu'a la derniere replique.
Global Const $CELEB_FIREWORK_GAP_MIN_MS = 300
Global Const $CELEB_FIREWORK_GAP_MAX_MS = 700

; Bouche de celui qui parle : une autre image toutes les 110 ms, comme le
; cd.set("mouth", Std.random(2)+3) de l'original (3 a 4 images a 30 i/s).
Global Const $CELEB_MOUTH_STEP_MS = 110

Func CelebrationRules_NpcCount()
    Return UBound($CELEB_NPCS)
EndFunc

Func CelebrationRules_NpcKey($iNpc)
    If $iNpc < 0 Or $iNpc >= UBound($CELEB_NPCS) Then Return ""
    Return $CELEB_NPCS[$iNpc]
EndFunc

; Cle i18n de la replique $iLine (1..$CELEB_LINES_PER_NPC) du PNJ $iNpc.
Func CelebrationRules_LineKey($iNpc, $iLine)
    Return "Celebration_" & CelebrationRules_NpcKey($iNpc) & "_" & Int($iLine)
EndFunc

; Place du PNJ $iNpc sur le cercle : decalage monde depuis James. Le premier est
; devant James (en bas), les suivants tournent ; le cercle est complet.
Func CelebrationRules_GetCircleOffset($iNpc, $iCount, ByRef $fDx, ByRef $fDy)
    If $iCount < 1 Then $iCount = 1
    Local $fAngle = (3.14159265358979 / 2) + ((2 * 3.14159265358979 * $iNpc) / $iCount)
    $fDx = $CELEB_CIRCLE_RX * Cos($fAngle)
    $fDy = $CELEB_CIRCLE_RY * Sin($fAngle)
EndFunc

; Le PNJ au decalage horizontal $fDx est-il sur la moitie droite du cercle ? Il
; regarde alors a gauche, vers James (issue #1384). Celui de l'axe (devant
; James, cos a peu pres nul) garde son sens.
Func CelebrationRules_IsOnRightHalf($fDx)
    Return ($fDx > 0.5)
EndFunc

; Debut de la replique du PNJ $iNpc.
Func CelebrationRules_GetLineStartMs($iNpc)
    Return $CELEB_FIRST_LINE_MS + ($iNpc * $CELEB_LINE_GAP_MS)
EndFunc

; Le PNJ $iNpc parle-t-il a l'instant $fMs ?
Func CelebrationRules_IsSpeaking($fMs, $iNpc)
    Local $iStart = CelebrationRules_GetLineStartMs($iNpc)
    Return ($fMs >= $iStart And $fMs < $iStart + $CELEB_LINE_SHOW_MS)
EndFunc

; Fin de la derniere replique.
Func CelebrationRules_GetLastLineEndMs($iCount)
    If $iCount < 1 Then Return 0
    Return CelebrationRules_GetLineStartMs($iCount - 1) + $CELEB_LINE_SHOW_MS
EndFunc

; Duree totale de la fete.
Func CelebrationRules_GetDurationMs($iCount)
    Return CelebrationRules_GetLastLineEndMs($iCount) + $CELEB_END_PAD_MS
EndFunc

; Image de bouche du PNJ $iNpc a l'instant $fMs, parmi $iFrameCount : a chaque
; pas, un saut pseudo-aleatoire de 1 a $iFrameCount - 1 images, donc jamais deux
; fois la meme de suite ; la suite differe d'un PNJ a l'autre.
Func CelebrationRules_GetMouthFrame($fMs, $iNpc, $iFrameCount)
    If $iFrameCount < 2 Then Return 0
    Local $iStep = Int($fMs / $CELEB_MOUTH_STEP_MS)
    If $iStep < 0 Then $iStep = 0
    Local $iFrame = Mod($iNpc, $iFrameCount)
    For $k = 1 To $iStep
        $iFrame = Mod($iFrame + 1 + Mod(($k * 7) + ($iNpc * 3), $iFrameCount - 1), $iFrameCount)
    Next
    Return $iFrame
EndFunc

; PNJ qui dit « Séleste nous manque... » : n'importe lequel, tire par $fRoll dans
; [0, 1).
Func CelebrationRules_PickSelesteSpeaker($iCount, $fRoll)
    If $iCount < 1 Then Return -1
    Local $i = Int(Number($fRoll) * $iCount)
    If $i < 0 Then $i = 0
    If $i >= $iCount Then $i = $iCount - 1
    Return $i
EndFunc

; Replique tiree pour un PNJ : 1..$CELEB_LINES_PER_NPC selon $fRoll dans [0, 1).
Func CelebrationRules_PickLine($fRoll)
    Local $i = 1 + Int(Number($fRoll) * $CELEB_LINES_PER_NPC)
    If $i < 1 Then $i = 1
    If $i > $CELEB_LINES_PER_NPC Then $i = $CELEB_LINES_PER_NPC
    Return $i
EndFunc

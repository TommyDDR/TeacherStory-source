#include-once

; ============================================================================
; Fete de toutes les competences : regles pures (issue #1367)
; ----------------------------------------------------------------------------
; Quand James possede toutes les competences deblocables, une fete se joue dans
; une salle de classe videe de ses tables : les PNJ en cercle autour de lui le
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
Global Const $CELEB_LINE_GAP_MS = 1100
Global Const $CELEB_LINE_SHOW_MS = 2600
Global Const $CELEB_END_PAD_MS = 1200
; Le clic ne coupe la fete qu'apres ce delai : un clic de la page d'avant ne
; doit pas la sauter.
Global Const $CELEB_SKIP_AFTER_MS = 1500

; Feux d'artifice : un tir toutes les MIN..MAX ms, jusqu'a la derniere replique.
Global Const $CELEB_FIREWORK_GAP_MIN_MS = 300
Global Const $CELEB_FIREWORK_GAP_MAX_MS = 700

; Sauts de joie : hauteur (unites monde) et periode d'un saut.
Global Const $CELEB_HOP_HEIGHT = 5
Global Const $CELEB_HOP_PERIOD_MS = 520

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

; Hauteur de saut a l'instant $fMs, decalee par PNJ pour que tous ne sautent pas
; ensemble ; James ($iNpc = -1) saute aussi. Toujours >= 0.
Func CelebrationRules_GetHop($fMs, $iNpc)
    Local $fPhase = ($fMs + (($iNpc + 1) * 137)) / $CELEB_HOP_PERIOD_MS
    Return $CELEB_HOP_HEIGHT * Abs(Sin(3.14159265358979 * $fPhase))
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

#include-once

; Formule d'XP des missions (issue #1069).
;
;   XP = Arrondi10( 10 x N x K_note x K_difficulte ), bornee entre 40 et 120
;
;   - N : eleves concernes par l'objectif (toute la classe pour "aucun
;     redoublant" ou quand l'effectif requis couvre la classe, sinon l'effectif
;     requis) ;
;   - K_note : note a atteindre. 10 -> 1,0 ; 12 -> 1,3 ; 14 -> 1,8 ; 16 -> 2,5,
;     cale sur les points de note a gagner en moyenne par eleve concerne ;
;   - K_difficulte : difficulte de la classe (hostilite moyenne des caracteres).
;     1 -> 1,0 ; 2 -> 1,2 ; 3 -> 1,4 ; 4 -> 1,6.
;
; Ni le niveau ni le grade de James n'interviennent : une meme mission rapporte
; la meme XP au niveau 1 comme au niveau 40. Le niveau n'agit que sur le tirage
; des offres (taille de classe, caracteres debloques).
;
; Les coefficients sont exprimes en dixiemes pour que tout le calcul reste
; entier (cf. MissionXp_Compute).
;
; Module sans dependance a l'etat du jeu, pour etre couvert depuis tests\
; (meme forme que SkillHopCurve.au3 et SequencedQueue.au3).

Global Const $MISSION_XP_MIN = 40
Global Const $MISSION_XP_MAX = 120
Global Const $MISSION_XP_PER_STUDENT = 10

; Nombre d'eleves concernes par l'objectif. Meme regle que
; Mission_IsObjectiveReached : un effectif requis de -1 ou couvrant toute la
; classe vise toute la classe.
Func MissionXp_GetConcernedStudentCount($iRequired, $iStudentCount)
    $iRequired = Int($iRequired)
    $iStudentCount = Int($iStudentCount)
    If $iStudentCount < 0 Then
        $iStudentCount = 0
    EndIf
    If $iRequired < 0 Or $iRequired >= $iStudentCount Then
        Return $iStudentCount
    EndIf
    Return $iRequired
EndFunc

; K_note en dixiemes. Memes paliers que Mission_Normalize (10, 12, 14, 16).
Func MissionXp_GetGradeCoef($iMinGrade)
    $iMinGrade = Int($iMinGrade)
    If $iMinGrade <= 10 Then Return 10
    If $iMinGrade <= 12 Then Return 13
    If $iMinGrade <= 14 Then Return 18
    Return 25
EndFunc

; K_difficulte en dixiemes, difficulte bornee a 1..4 comme Mission_GetDifficulty.
Func MissionXp_GetDifficultyCoef($iDifficulty)
    $iDifficulty = Int($iDifficulty)
    If $iDifficulty < 1 Then $iDifficulty = 1
    If $iDifficulty > 4 Then $iDifficulty = 4
    Return 10 + (($iDifficulty - 1) * 2)
EndFunc

Func MissionXp_Compute($iConcernedStudents, $iMinGrade, $iDifficulty)
    Local $iConcerned = Int($iConcernedStudents)
    If $iConcerned < 0 Then
        $iConcerned = 0
    EndIf

    ; XP x 100 (les deux coefficients sont en dixiemes). L'arrondi a la dizaine
    ; la plus proche se fait sur cet entier : en flottant, 10 x 5 x 1,3 peut
    ; valoir 64,999... et tomber a 60 au lieu de 70.
    Local $iXpTimes100 = $MISSION_XP_PER_STUDENT * $iConcerned * MissionXp_GetGradeCoef($iMinGrade) * MissionXp_GetDifficultyCoef($iDifficulty)
    Local $iXp = Int(($iXpTimes100 + 500) / 1000) * 10

    If $iXp < $MISSION_XP_MIN Then Return $MISSION_XP_MIN
    If $iXp > $MISSION_XP_MAX Then Return $MISSION_XP_MAX
    Return $iXp
EndFunc

; XP versee quand l'objectif est atteint apres le nombre de cours prevu (heures
; sup) : exactement la moitie, sans arrondi a la dizaine (50 -> 25). L'XP d'une
; mission etant un multiple de 10, la moitie reste entiere.
Func MissionXp_GetOvertimeReward($iXp)
    Local $iValue = Int($iXp)
    If $iValue <= 0 Then
        Return 0
    EndIf
    Return Int($iValue / 2)
EndFunc

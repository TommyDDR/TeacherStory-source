#include-once

; ============================================================================
; Regles du classement (issue #1264)
; ----------------------------------------------------------------------------
; Le classement de l'original etait une page web (_urlRanking) : rien a reprendre,
; regles definies avec l'US.
;
;   - Professeur du mois. A chaque mission validee, James marque l'XP qu'elle lui
;     rapporte (pleine dans les temps, moitie en heures sup) ; chaque collegue
;     marque l'XP pleine de la mission x un facteur tire dans son profil. Une
;     periode (« mois ») dure $RANKING_PERIOD_MISSIONS missions : le premier gagne
;     un titre, James touche $RANKING_REWARD_PER_GRADE x son grade s'il l'est, puis
;     les scores repartent de zero.
;   - Profil d'un collegue (reference `ranking_teachers`, facteurs en %) :
;     tirage uniforme entre min et max, decales de `trend` par periode close et
;     bornes a [floor, ceil] ; jackpot_pct % de chances de multiplier le facteur
;     par jackpot_mult %.
;   - Records personnels : maximum ou minimum selon le record ; la serie de
;     missions finies dans les temps retombe a zero aux heures sup.
;   - Tableau d'honneur : les $RANKING_HONOR_SIZE meilleures notes, puis les
;     $RANKING_HONOR_SIZE pires parmi les autres eleves.
;
; Module sans dependance a l'etat du jeu, couvert par tests\test_ranking_rules.au3.
; ============================================================================

Global Const $RANKING_PERIOD_MISSIONS = 3
Global Const $RANKING_REWARD_PER_GRADE = 20
Global Const $RANKING_HONOR_SIZE = 10

; Records personnels (cles de save.records).
Global Const $RANKING_RECORD_MISSIONS_DONE = "missions_done"
Global Const $RANKING_RECORD_BEST_CLASS_AVERAGE = "best_class_average"
Global Const $RANKING_RECORD_SHORTEST_MISSION = "shortest_mission"
Global Const $RANKING_RECORD_IN_TIME_STREAK = "in_time_streak"
Global Const $RANKING_RECORD_MAX_ASLEEP = "max_asleep"
Global Const $RANKING_RECORD_MAX_BEATEN = "max_beaten"

; Le record $sKey se bat-il par le bas (plus petit = meilleur) ?
Func RankingRules_IsLowerBetter($sKey)
    Return ($sKey = $RANKING_RECORD_SHORTEST_MISSION)
EndFunc

; $fNew bat-il le record $fOld ($bHasOld = False : aucun record encore) ?
Func RankingRules_IsRecordBeaten($sKey, $fNew, $fOld, $bHasOld)
    If Not $bHasOld Then Return True
    If RankingRules_IsLowerBetter($sKey) Then Return (Number($fNew) < Number($fOld))
    Return (Number($fNew) > Number($fOld))
EndFunc

; Serie de missions finies dans les temps apres une mission de plus.
Func RankingRules_NextInTimeStreak($iStreak, $bInTime)
    If Not $bInTime Then Return 0
    Return Int($iStreak) + 1
EndFunc

; La periode est-elle close apres $iMissionsInPeriod missions ?
Func RankingRules_IsPeriodComplete($iMissionsInPeriod)
    Return (Int($iMissionsInPeriod) >= $RANKING_PERIOD_MISSIONS)
EndFunc

; Budget gagne par James quand il est professeur du mois.
Func RankingRules_GetMonthReward($iGrade)
    Local $iValue = Int($iGrade)
    If $iValue < 1 Then $iValue = 1
    Return $RANKING_REWARD_PER_GRADE * $iValue
EndFunc

; Bornes du facteur (en %) d'un collegue pendant la periode $iPeriod (0 = la
; premiere). $iLo <= $iHi en sortie.
Func RankingRules_GetFactorRange($iMin, $iMax, $iTrend, $iFloor, $iCeil, $iPeriod, ByRef $iLo, ByRef $iHi)
    Local $iShift = Int($iTrend) * Int($iPeriod)
    $iLo = __RankingRules_Clamp(Int($iMin) + $iShift, $iFloor, $iCeil)
    $iHi = __RankingRules_Clamp(Int($iMax) + $iShift, $iFloor, $iCeil)
    If $iLo > $iHi Then
        Local $iTmp = $iLo
        $iLo = $iHi
        $iHi = $iTmp
    EndIf
EndFunc

; Gain de James pour une mission validee : l'XP qu'elle lui rapporte
; ($iMissionXp), bornee a celle qu'il a vraiment recue ($iCreditedXp, -1 si
; inconnue) : au niveau maximum du grade, la jauge pleine ne recoit plus rien et
; James ne marque plus de points, comme dans l'original (« Une fois votre jauge
; d'experience pleine, [...] vous ne gagnerez plus de points pour le classement »,
; issue #1365). XP recue inconnue (partie rechargee entre le credit et la
; validation) : 0 si la jauge est pleine au niveau maximum, sinon l'XP de mission.
Func RankingRules_GetJamesGain($iMissionXp, $iCreditedXp, $bXpBarFullAtCap)
    Local $iGain = Int($iMissionXp)
    If Int($iCreditedXp) >= 0 Then
        If Int($iCreditedXp) < $iGain Then $iGain = Int($iCreditedXp)
    ElseIf $bXpBarFullAtCap Then
        $iGain = 0
    EndIf
    If $iGain < 0 Then Return 0
    Return $iGain
EndFunc

; Gain d'un collegue pour une mission d'XP pleine $iRefXp. $fRoll dans [0, 1)
; tire le facteur entre $iLo et $iHi (inclus) ; $iJackpotRoll dans [0, 100)
; declenche le jackpot s'il est sous $iJackpotPct. Arrondi a l'entier le plus
; proche.
Func RankingRules_ComputeGain($iRefXp, $iLo, $iHi, $iJackpotPct, $iJackpotMult, $fRoll, $iJackpotRoll)
    Local $iFactor = Int($iLo) + Int(Number($fRoll) * (Int($iHi) - Int($iLo) + 1))
    If $iFactor > Int($iHi) Then $iFactor = Int($iHi)
    If Int($iJackpotPct) > 0 And Int($iJackpotRoll) < Int($iJackpotPct) Then
        $iFactor = Int(($iFactor * Int($iJackpotMult) + 50) / 100)
    EndIf
    Local $iGain = Int((Int($iRefXp) * $iFactor + 50) / 100)
    If $iGain < 0 Then Return 0
    Return $iGain
EndFunc

; Ordre d'affichage : score decroissant, puis titres decroissants, puis ordre de
; reference croissant (James = 0, donc devant a egalite). Renvoie les index.
Func RankingRules_SortByScore(ByRef $aScores, ByRef $aTitles, ByRef $aOrder)
    Local $iCount = UBound($aScores)
    Local $aIdx[$iCount]
    For $i = 0 To $iCount - 1
        $aIdx[$i] = $i
    Next
    ; Tri par insertion : une demi-douzaine de professeurs.
    For $i = 1 To $iCount - 1
        Local $iCur = $aIdx[$i]
        Local $j = $i - 1
        While $j >= 0
            If Not __RankingRules_IsAhead($iCur, $aIdx[$j], $aScores, $aTitles, $aOrder) Then ExitLoop
            $aIdx[$j + 1] = $aIdx[$j]
            $j -= 1
        WEnd
        $aIdx[$j + 1] = $iCur
    Next
    Return $aIdx
EndFunc

; Vainqueur d'une periode : le meilleur score, departage par l'ordre de
; reference (les titres n'entrent pas en jeu). -1 si personne.
Func RankingRules_GetWinnerIndex(ByRef $aScores, ByRef $aOrder)
    Local $iBest = -1
    For $i = 0 To UBound($aScores) - 1
        If $iBest < 0 Then
            $iBest = $i
        ElseIf Int($aScores[$i]) > Int($aScores[$iBest]) Then
            $iBest = $i
        ElseIf Int($aScores[$i]) = Int($aScores[$iBest]) And Int($aOrder[$i]) < Int($aOrder[$iBest]) Then
            $iBest = $i
        EndIf
    Next
    Return $iBest
EndFunc

; Moyenne d'un tableau de notes (0 si vide).
Func RankingRules_Average(ByRef $aGrades)
    Local $iCount = UBound($aGrades)
    If $iCount < 1 Then Return 0
    Local $fSum = 0
    For $i = 0 To $iCount - 1
        $fSum += Number($aGrades[$i])
    Next
    Return $fSum / $iCount
EndFunc

; Tableau d'honneur. $aGrades / $aIds : eleves candidats (paralleles). En sortie,
; $aBest = index des $iSize meilleures notes (decroissantes, a egalite le plus
; ancien id d'abord) et $aWorst = index des $iSize pires notes parmi les autres
; (croissantes, meme departage) : un eleve n'est jamais dans les deux listes.
Func RankingRules_SelectHonorRoll(ByRef $aGrades, ByRef $aIds, $iSize, ByRef $aBest, ByRef $aWorst)
    Local $iCount = UBound($aGrades)
    Local $aDesc = __RankingRules_SortGrades($aGrades, $aIds, False)
    Local $iBestCount = $iSize
    If $iBestCount > $iCount Then $iBestCount = $iCount
    If $iBestCount < 0 Then $iBestCount = 0
    Local $aB[$iBestCount]
    Local $mTaken[]
    For $i = 0 To $iBestCount - 1
        $aB[$i] = $aDesc[$i]
        $mTaken[String($aDesc[$i])] = True
    Next

    Local $aAsc = __RankingRules_SortGrades($aGrades, $aIds, True)
    Local $aW[0]
    For $i = 0 To $iCount - 1
        If UBound($aW) >= $iSize Then ExitLoop
        If MapExists($mTaken, String($aAsc[$i])) Then ContinueLoop
        ReDim $aW[UBound($aW) + 1]
        $aW[UBound($aW) - 1] = $aAsc[$i]
    Next
    $aBest = $aB
    $aWorst = $aW
EndFunc

; Note affichee : entiere sans decimale (« 12 »), sinon une decimale a la
; francaise (« 12,5 »).
Func RankingRules_FormatGrade($fGrade)
    Local $fRounded = Round(Number($fGrade), 1)
    If $fRounded = Int($fRounded) Then Return String(Int($fRounded))
    Return StringReplace(StringFormat("%.1f", $fRounded), ".", ",")
EndFunc

;--- Interne ------------------------------------------------------------------

Func __RankingRules_Clamp($iValue, $iMin, $iMax)
    If $iValue < Int($iMin) Then Return Int($iMin)
    If $iValue > Int($iMax) Then Return Int($iMax)
    Return $iValue
EndFunc

; $iA passe-t-il devant $iB dans l'ordre d'affichage ?
Func __RankingRules_IsAhead($iA, $iB, ByRef $aScores, ByRef $aTitles, ByRef $aOrder)
    If Int($aScores[$iA]) <> Int($aScores[$iB]) Then Return (Int($aScores[$iA]) > Int($aScores[$iB]))
    If Int($aTitles[$iA]) <> Int($aTitles[$iB]) Then Return (Int($aTitles[$iA]) > Int($aTitles[$iB]))
    Return (Int($aOrder[$iA]) < Int($aOrder[$iB]))
EndFunc

; Index tries par note (croissante si $bAsc), a egalite par id croissant.
Func __RankingRules_SortGrades(ByRef $aGrades, ByRef $aIds, $bAsc)
    Local $iCount = UBound($aGrades)
    Local $aIdx[$iCount]
    For $i = 0 To $iCount - 1
        $aIdx[$i] = $i
    Next
    For $i = 1 To $iCount - 1
        Local $iCur = $aIdx[$i]
        Local $j = $i - 1
        While $j >= 0
            Local $iPrev = $aIdx[$j]
            Local $fCur = Number($aGrades[$iCur])
            Local $fPrev = Number($aGrades[$iPrev])
            Local $bAhead
            If $fCur <> $fPrev Then
                $bAhead = ($bAsc ? ($fCur < $fPrev) : ($fCur > $fPrev))
            Else
                $bAhead = (Int($aIds[$iCur]) < Int($aIds[$iPrev]))
            EndIf
            If Not $bAhead Then ExitLoop
            $aIdx[$j + 1] = $iPrev
            $j -= 1
        WEnd
        $aIdx[$j + 1] = $iCur
    Next
    Return $aIdx
EndFunc

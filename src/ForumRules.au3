#include-once

; ============================================================================
; Regles du forum de l'ecole (issue #1265)
; ----------------------------------------------------------------------------
; Les forums de l'original etaient ceux du site (Twinoid) : rien a reprendre,
; regles definies avec l'US.
;
;   - Les evenements de partie (mission finie, niveau gagne, objet debloque,
;     record battu, place gagnee au classement, professeur du mois) sont notes
;     pendant la mission. A la validation de la mission, UN SEUL fil nait :
;     l'evenement est tire au poids parmi les notes (reference `forum_events`),
;     puis le modele parmi ceux de l'evenement (reference `forum_templates`), en
;     evitant les $FORUM_RECENT_TEMPLATES derniers modeles utilises.
;   - Un evenement durable (niveau, objet debloque, record) qui n'est pas tire
;     reste note pour les missions suivantes (issue #1319) ; les autres (mission,
;     place, fin de mois) ne valent que pour leur mission.
;   - Le forum garde les $FORUM_MAX_THREADS fils les plus recents.
;   - Les fils « Astuces » (reference `forum_tips`) se debloquent a un niveau et
;     a un nombre de missions validees.
;   - Les valeurs d'un fil (noms, classe, note...) sont resolues a sa creation et
;     sauvegardees sous forme serialisee : le fil ne change plus ensuite.
;
; Module sans dependance a l'etat du jeu, couvert par tests\test_forum_rules.au3.
; ============================================================================

Global Const $FORUM_MAX_THREADS = 30
Global Const $FORUM_RECENT_TEMPLATES = 3

; Evenements (colonne `event` des references forum_events et forum_templates).
Global Const $FORUM_EVENT_MISSION_DONE = "mission_done"
Global Const $FORUM_EVENT_MISSION_LATE = "mission_late"
Global Const $FORUM_EVENT_LEVEL_UP = "level_up"
Global Const $FORUM_EVENT_ITEM_UNLOCKED = "item_unlocked"
Global Const $FORUM_EVENT_RECORD_BEATEN = "record_beaten"
Global Const $FORUM_EVENT_RANKING_PLACE = "ranking_place"
Global Const $FORUM_EVENT_MONTH_WON = "month_won"
Global Const $FORUM_EVENT_MONTH_LOST = "month_lost"

; Cle d'evenement de la place gagnee : premier du mois, ou simple remontee.
Global Const $FORUM_PLACE_KEY_FIRST = "first"
Global Const $FORUM_PLACE_KEY_UP = "up"

; Separateurs de la serialisation des valeurs d'un fil (jamais saisis au clavier).
Global Const $FORUM_PARAM_PAIR_SEP = Chr(30)
Global Const $FORUM_PARAM_KV_SEP = Chr(31)

; Un evenement note mais pas tire reste-t-il note pour la mission suivante ?
; Seuls les evenements durables : un niveau, un objet ou un record ne se perime
; pas, une place ou une fin de mois si (issue #1319).
Func ForumRules_IsEventKeptPending($sEvent)
    Switch $sEvent
        Case $FORUM_EVENT_LEVEL_UP, $FORUM_EVENT_ITEM_UNLOCKED, $FORUM_EVENT_RECORD_BEATEN
            Return True
    EndSwitch
    Return False
EndFunc

; Index tire au poids dans $aWeights ($fRoll dans [0, 1[). -1 si aucun poids
; positif. Un poids nul ou negatif n'est jamais tire.
Func ForumRules_PickWeighted(ByRef $aWeights, $fRoll)
    Local $iTotal = 0
    For $i = 0 To UBound($aWeights) - 1
        If Int($aWeights[$i]) > 0 Then $iTotal += Int($aWeights[$i])
    Next
    If $iTotal <= 0 Then Return -1
    Local $fTarget = Number($fRoll) * $iTotal
    Local $iAcc = 0, $iLast = -1
    For $i = 0 To UBound($aWeights) - 1
        If Int($aWeights[$i]) <= 0 Then ContinueLoop
        $iAcc += Int($aWeights[$i])
        $iLast = $i
        If $fTarget < $iAcc Then Return $i
    Next
    Return $iLast
EndFunc

; Modele tire uniformement parmi $aIds, en ecartant ceux de $aRecent tant qu'il
; en reste un autre. -1 si $aIds est vide.
Func ForumRules_PickTemplate(ByRef $aIds, ByRef $aRecent, $fRoll)
    Local $iCount = UBound($aIds)
    If $iCount = 0 Then Return -1
    Local $aFresh[$iCount], $iFresh = 0
    For $i = 0 To $iCount - 1
        If Not __ForumRules_Contains($aRecent, $aIds[$i]) Then
            $aFresh[$iFresh] = $aIds[$i]
            $iFresh += 1
        EndIf
    Next
    If $iFresh = 0 Then Return Int($aIds[__ForumRules_RollIndex($fRoll, $iCount)])
    Return Int($aFresh[__ForumRules_RollIndex($fRoll, $iFresh)])
EndFunc

; Un modele convient-il a l'evenement ? Cle vide du modele : tout evenement de
; ce type ; sinon la cle doit etre celle de l'evenement (record bat, place...).
Func ForumRules_TemplateMatches($sTemplateEvent, $sTemplateKey, $sEvent, $sKey)
    If $sTemplateEvent <> $sEvent Then Return False
    If $sTemplateKey = "" Then Return True
    Return ($sTemplateKey = $sKey)
EndFunc

; Cle de la place gagnee au classement : premier, ou simple remontee.
Func ForumRules_GetPlaceKey($iPlace)
    Return ((Int($iPlace) = 1) ? $FORUM_PLACE_KEY_FIRST : $FORUM_PLACE_KEY_UP)
EndFunc

; La place de James merite-t-elle un fil ? Seulement s'il gagne au moins une
; place (1 = premier).
Func ForumRules_IsPlaceGained($iBefore, $iAfter)
    Return (Int($iAfter) < Int($iBefore))
EndFunc

; Astuce debloquee au niveau $iLevel apres $iMissions missions validees ?
Func ForumRules_IsTipUnlocked($iMinLevel, $iMinMissions, $iLevel, $iMissions)
    Return (Int($iLevel) >= Int($iMinLevel) And Int($iMissions) >= Int($iMinMissions))
EndFunc

; Nombre de fils a supprimer (les plus anciens) pour tenir sous $iMax.
Func ForumRules_GetPruneCount($iCount, $iMax)
    If Int($iCount) <= Int($iMax) Then Return 0
    Return Int($iCount) - Int($iMax)
EndFunc

; Valeurs d'un fil -> texte sauvegarde (cles triees : serialisation stable).
Func ForumRules_SerializeParams(ByRef $mParams)
    Local $aKeys = MapKeys($mParams)
    __ForumRules_SortStrings($aKeys)
    Local $sOut = ""
    For $i = 0 To UBound($aKeys) - 1
        Local $sValue = StringReplace(StringReplace(String($mParams[$aKeys[$i]]), $FORUM_PARAM_PAIR_SEP, " "), $FORUM_PARAM_KV_SEP, " ")
        $sOut &= ($i > 0 ? $FORUM_PARAM_PAIR_SEP : "") & $aKeys[$i] & $FORUM_PARAM_KV_SEP & $sValue
    Next
    Return $sOut
EndFunc

; Texte sauvegarde -> valeurs (paires mal formees ignorees).
Func ForumRules_ParseParams($sText)
    Local $mOut[]
    If String($sText) = "" Then Return $mOut
    Local $aPairs = StringSplit($sText, $FORUM_PARAM_PAIR_SEP, 1 + 2)
    For $i = 0 To UBound($aPairs) - 1
        Local $iSep = StringInStr($aPairs[$i], $FORUM_PARAM_KV_SEP, 1)
        If $iSep < 2 Then ContinueLoop
        $mOut[StringLeft($aPairs[$i], $iSep - 1)] = StringMid($aPairs[$i], $iSep + 1)
    Next
    Return $mOut
EndFunc

;--- Interne ------------------------------------------------------------------

Func __ForumRules_Contains(ByRef $aValues, $vValue)
    For $i = 0 To UBound($aValues) - 1
        If Int($aValues[$i]) = Int($vValue) Then Return True
    Next
    Return False
EndFunc

; Index dans [0, $iCount - 1] pour un tirage $fRoll dans [0, 1[.
Func __ForumRules_RollIndex($fRoll, $iCount)
    Local $iIndex = Int(Number($fRoll) * $iCount)
    If $iIndex < 0 Then $iIndex = 0
    If $iIndex > $iCount - 1 Then $iIndex = $iCount - 1
    Return $iIndex
EndFunc

; Tri par insertion (quelques cles par fil).
Func __ForumRules_SortStrings(ByRef $aValues)
    For $i = 1 To UBound($aValues) - 1
        Local $sValue = $aValues[$i]
        Local $j = $i - 1
        While $j >= 0
            If StringCompare($aValues[$j], $sValue, 1) <= 0 Then ExitLoop
            $aValues[$j + 1] = $aValues[$j]
            $j -= 1
        WEnd
        $aValues[$j + 1] = $sValue
    Next
EndFunc

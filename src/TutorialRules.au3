#include-once

; ============================================================================
; Tutoriel de l'original : file et memoire des bulles (issue #1204)
; ----------------------------------------------------------------------------
; Portage de la logique de docs/client/src/Tutorial.hx, sans rendu ni jeu
; (tests/test_tutorial_rules.au3). Tutorial.au3 la branche sur le jeu.
;
;   - showOnce / __run : une bulle deja vue ne revient jamais (`checks`). Une
;     bulle demandee pendant la pause, ou pendant qu'une autre est affichee, va
;     en fin de file ; sinon elle s'affiche et devient vue.
;   - startQueuing : pause, posee a l'envoi d'une action.
;   - flushQueue : leve la pause et passe a la suivante (next).
;   - next (un clic) : retire la bulle affichee en gardant le voile, sort UNE
;     bulle de la file et la rejoue par __run. Si rien ne s'affiche (file vide,
;     bulle deja vue entre-temps, pause), le tutoriel se ferme ; le reste de la
;     file attend le prochain flushQueue.
;   - hide : retire la bulle et le voile.
;
; La cle d'une bulle est le nom de son texte (USE_VAR_NAMES_AS_ID = true) : la
; cle i18n ("Tuto_Swap2"), parametres exclus. Chaque bulle porte son ancrage
; (type et quatre valeurs), que Tutorial.au3 interprete.
; ============================================================================

Global Enum $TUT_Q_KEY = 0, _
        $TUT_Q_PARAM, _
        $TUT_Q_ANCHOR, _
        $TUT_Q_A1, _
        $TUT_Q_A2, _
        $TUT_Q_A3, _
        $TUT_Q_A4, _
        $TUT_Q_COLS

Global $g_mTutorialSeen[]
Global $g_aTutorialQueue[0][$TUT_Q_COLS]
Global $g_aTutorialCurrent[$TUT_Q_COLS]
Global $g_bTutorialVisible = False
Global $g_bTutorialPaused = False
; Voile present (mask != null de l'original) : une bulle qui en suit une autre
; reprend son opacite au lieu de repartir de zero.
Global $g_bTutorialMaskOn = False
Global $g_bTutorialMaskContinued = False
; Numero de la bulle affichee, incremente a chaque affichage : le rendu y lit
; qu'il doit reconstruire sa boite et relancer ses animations.
Global $g_iTutorialSerial = 0
; Cles devenues vues depuis la derniere lecture (a ecrire dans la sauvegarde).
Global $g_aTutorialNewlySeen[0]

; Nouvelle partie ou chargement : rien de vu, rien en file, rien d'affiche.
Func TutorialRules_Reset()
    Local $mEmpty[]
    $g_mTutorialSeen = $mEmpty
    TutorialRules_ClearQueue()
    TutorialRules_Hide()
    $g_bTutorialPaused = False
    ReDim $g_aTutorialNewlySeen[0]
EndFunc

; loadState : les cles deja vues de la sauvegarde.
Func TutorialRules_LoadSeen(ByRef $aKeys)
    Local $mSeen[]
    For $i = 0 To UBound($aKeys) - 1
        If String($aKeys[$i]) <> "" Then $mSeen[String($aKeys[$i])] = True
    Next
    $g_mTutorialSeen = $mSeen
EndFunc

; saveState : les cles vues (ordre indifferent).
Func TutorialRules_GetSeen()
    Return MapKeys($g_mTutorialSeen)
EndFunc

; hasShown.
Func TutorialRules_HasSeen($sKey)
    Return MapExists($g_mTutorialSeen, String($sKey))
EndFunc

; showOnce : True si la bulle s'affiche tout de suite.
Func TutorialRules_Request($sKey, $sParam = "", $iAnchor = 0, $v1 = 0, $v2 = 0, $v3 = 0, $v4 = 0)
    $sKey = String($sKey)
    If $sKey = "" Or TutorialRules_HasSeen($sKey) Then Return False
    If $g_bTutorialPaused Or $g_bTutorialVisible Then
        Local $iRow = UBound($g_aTutorialQueue)
        ReDim $g_aTutorialQueue[$iRow + 1][$TUT_Q_COLS]
        $g_aTutorialQueue[$iRow][$TUT_Q_KEY] = $sKey
        $g_aTutorialQueue[$iRow][$TUT_Q_PARAM] = String($sParam)
        $g_aTutorialQueue[$iRow][$TUT_Q_ANCHOR] = Int($iAnchor)
        $g_aTutorialQueue[$iRow][$TUT_Q_A1] = $v1
        $g_aTutorialQueue[$iRow][$TUT_Q_A2] = $v2
        $g_aTutorialQueue[$iRow][$TUT_Q_A3] = $v3
        $g_aTutorialQueue[$iRow][$TUT_Q_A4] = $v4
        Return False
    EndIf

    $g_mTutorialSeen[$sKey] = True
    Local $iNew = UBound($g_aTutorialNewlySeen)
    ReDim $g_aTutorialNewlySeen[$iNew + 1]
    $g_aTutorialNewlySeen[$iNew] = $sKey

    $g_aTutorialCurrent[$TUT_Q_KEY] = $sKey
    $g_aTutorialCurrent[$TUT_Q_PARAM] = String($sParam)
    $g_aTutorialCurrent[$TUT_Q_ANCHOR] = Int($iAnchor)
    $g_aTutorialCurrent[$TUT_Q_A1] = $v1
    $g_aTutorialCurrent[$TUT_Q_A2] = $v2
    $g_aTutorialCurrent[$TUT_Q_A3] = $v3
    $g_aTutorialCurrent[$TUT_Q_A4] = $v4
    $g_bTutorialVisible = True
    $g_bTutorialMaskContinued = $g_bTutorialMaskOn
    $g_bTutorialMaskOn = True
    $g_iTutorialSerial += 1
    Return True
EndFunc

Func TutorialRules_StartQueuing()
    $g_bTutorialPaused = True
EndFunc

Func TutorialRules_Flush()
    $g_bTutorialPaused = False
    TutorialRules_Next()
EndFunc

; next() : appele par un clic et par flushQueue.
Func TutorialRules_Next()
    If UBound($g_aTutorialQueue) = 0 Then
        TutorialRules_Hide()
        Return
    EndIf

    ; La bulle affichee part, le voile reste.
    $g_bTutorialVisible = False
    Local $aRow[$TUT_Q_COLS]
    For $c = 0 To $TUT_Q_COLS - 1
        $aRow[$c] = $g_aTutorialQueue[0][$c]
    Next
    Local $iLast = UBound($g_aTutorialQueue) - 1
    For $r = 0 To $iLast - 1
        For $c = 0 To $TUT_Q_COLS - 1
            $g_aTutorialQueue[$r][$c] = $g_aTutorialQueue[$r + 1][$c]
        Next
    Next
    ReDim $g_aTutorialQueue[$iLast][$TUT_Q_COLS]
    TutorialRules_Request($aRow[$TUT_Q_KEY], $aRow[$TUT_Q_PARAM], $aRow[$TUT_Q_ANCHOR], _
            $aRow[$TUT_Q_A1], $aRow[$TUT_Q_A2], $aRow[$TUT_Q_A3], $aRow[$TUT_Q_A4])
    If Not $g_bTutorialVisible Then TutorialRules_Hide()
EndFunc

Func TutorialRules_Hide()
    $g_bTutorialVisible = False
    $g_bTutorialMaskOn = False
EndFunc

; Changement de scene : la page de l'original etait rechargee, sa file perdue.
; Les bulles en file n'etaient pas encore vues : elles reviendront.
Func TutorialRules_ClearQueue()
    ReDim $g_aTutorialQueue[0][$TUT_Q_COLS]
EndFunc

Func TutorialRules_QueueLength()
    Return UBound($g_aTutorialQueue)
EndFunc

Func TutorialRules_IsVisible()
    Return $g_bTutorialVisible
EndFunc

Func TutorialRules_IsPaused()
    Return $g_bTutorialPaused
EndFunc

; Voile de la bulle affichee repris de la precedente.
Func TutorialRules_IsMaskContinued()
    Return $g_bTutorialMaskContinued
EndFunc

Func TutorialRules_GetSerial()
    Return $g_iTutorialSerial
EndFunc

; Colonne $iCol ($TUT_Q_*) de la bulle affichee.
Func TutorialRules_GetCurrent($iCol)
    If $iCol < 0 Or $iCol >= $TUT_Q_COLS Then Return ""
    Return $g_aTutorialCurrent[$iCol]
EndFunc

; Cles devenues vues depuis le dernier appel ; vide la liste.
Func TutorialRules_TakeNewlySeen()
    Local $aOut = $g_aTutorialNewlySeen
    ReDim $g_aTutorialNewlySeen[0]
    Return $aOut
EndFunc

; Interpolation TEase de Tweenie (bezier 0, 0, 1, 1) : 3t^2 - 2t^3, bornee.
Func TutorialRules_Ease($fT)
    If $fT <= 0 Then Return 0
    If $fT >= 1 Then Return 1
    Return $fT * $fT * (3 - 2 * $fT)
EndFunc

; Position de la boite (aplatie, marge de filtre comprise) d'une bulle a zone,
; Tutorial.message : au-dessus de la zone, dessous si elle sort par le haut,
; bornee horizontalement a l'ecran. $bCircle : cercle (x, y, rayon $fW) ou
; rectangle (x, y, $fW, $fH).
Func TutorialRules_PlaceBox($bCircle, $fX, $fY, $fW, $fH, $iBoxW, $iBoxH, $iScreenW, ByRef $iBoxX, ByRef $iBoxY)
    If $bCircle Then
        $iBoxX = Int($fX - $iBoxW * 0.5)
        $iBoxY = Int($fY - $iBoxH - $fW - 5)
        If $iBoxY <= 0 Then $iBoxY = Int($fY + $fW + 5)
    Else
        $iBoxX = Int($fX + $fW * 0.5 - $iBoxW * 0.5)
        $iBoxY = Int($fY - $iBoxH - 5)
        If $iBoxY <= 0 Then $iBoxY = Int($fY + $fH + 5)
    EndIf
    If $iBoxX > $iScreenW - $iBoxW Then $iBoxX = $iScreenW - $iBoxW
    If $iBoxX < 0 Then $iBoxX = 0
EndFunc

; Colonne d'un rang la plus proche de son milieu ((colonnes - 1) / 2), parmi
; $aCols. Egalite : la premiere de la liste. -1 : liste vide. Sert au cercle des
; bulles du changement de place (Tuto_Swap2 a Tuto_Swap4).
Func TutorialRules_ClosestToRowMiddle($aCols, $iColumns)
    Local $fMiddle = ($iColumns - 1) / 2
    Local $iBest = -1, $fBestDist = 0
    For $i = 0 To UBound($aCols) - 1
        Local $fDist = Abs(Number($aCols[$i]) - $fMiddle)
        If $iBest < 0 Or $fDist < $fBestDist Then
            $iBest = $i
            $fBestDist = $fDist
        EndIf
    Next
    Return $iBest
EndFunc

; Texte de l'original : le « _ » colle devant une icone ({life2}, {boredom}) ou
; sa parenthese est une espace (« BETISE_({life2}) » -> « BETISE ({life2}) »).
Func TutorialRules_ExpandIconMarkers($sText)
    Return StringRegExpReplace(String($sText), "_(?=[({])", " ")
EndFunc

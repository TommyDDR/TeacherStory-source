#include-once
#include "JamesClipsData.au3"

; Clips de James reconstruits depuis le .fla de l'original (issue #1141).
;
; Les donnees (JamesClipsData.au3) sont GENEREES par tools\build_james_sheet.au3 :
; une rangee de assets/images/james/james.png par clip ($JAMES_ANIM_<VUE>_<LIBELLE>),
; une colonne par image distincte. Un clip se lit par sa SEQUENCE d'etapes
; (colonne, duree en ms) tiree de la timeline de l'original a 30 images/s, selon
; son mode de fin :
;   $JAMES_CLIP_MODE_LOOP       boucle sur toute la sequence ;
;   $JAMES_CLIP_MODE_ONCE       joue une fois et reste sur la derniere etape
;                               (stop() de l'original) ;
;   $JAMES_CLIP_MODE_LOOP_FROM  joue l'intro puis boucle a partir de l'etape de
;                               reprise (gotoAndPlay("loop") de l'original).
;
; Le module ne depend que des donnees : testable sans le jeu (tests\test_james_clips.au3).
; Les sequences sont decodees a la premiere lecture, jamais a l'inclusion.

Global Enum _
        $JAMES_CLIP_DEF_LABEL = 0, _
        $JAMES_CLIP_DEF_VIEW, _
        $JAMES_CLIP_DEF_COLUMNS, _
        $JAMES_CLIP_DEF_MODE, _
        $JAMES_CLIP_DEF_LOOP_STEP, _
        $JAMES_CLIP_DEF_STEPS

Global Enum _
        $JAMES_ANCHOR_CLIP = 0, _
        $JAMES_ANCHOR_COLUMN, _
        $JAMES_ANCHOR_HAT_SHOW, _
        $JAMES_ANCHOR_HAT_A, _
        $JAMES_ANCHOR_HAT_B, _
        $JAMES_ANCHOR_HAT_C, _
        $JAMES_ANCHOR_HAT_D, _
        $JAMES_ANCHOR_HAT_TX, _
        $JAMES_ANCHOR_HAT_TY, _
        $JAMES_ANCHOR_MOUTH_SHOW, _
        $JAMES_ANCHOR_MOUTH_A, _
        $JAMES_ANCHOR_MOUTH_TX, _
        $JAMES_ANCHOR_MOUTH_TY

Global $g_bJamesClipsReady = False
; Par clip : tableau [n][2] (colonne, duree ms) des etapes.
Global $g_aJamesClipSteps[$JAMES_CLIP_COUNT]
; Par clip : duree totale de la sequence et debut (ms) de l'etape de reprise.
Global $g_aJamesClipTotalMs[$JAMES_CLIP_COUNT]
Global $g_aJamesClipLoopStartMs[$JAMES_CLIP_COUNT]
; Par clip : 1re ligne de $g_aJamesClipAnchors (les lignes d'un clip sont
; contigues et rangees par colonne).
Global $g_aJamesClipAnchorFirst[$JAMES_CLIP_COUNT]

Func JamesClips_EnsureReady()
    If $g_bJamesClipsReady Then Return
    For $iClip = 0 To $JAMES_CLIP_COUNT - 1
        Local $aParts = StringSplit($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_STEPS], ",", 2)
        Local $aSteps[UBound($aParts)][2]
        Local $iTotal = 0, $iLoopStart = 0
        Local $iLoopStep = Int($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_LOOP_STEP])
        For $s = 0 To UBound($aParts) - 1
            Local $aPair = StringSplit($aParts[$s], ":", 2)
            $aSteps[$s][0] = Int($aPair[0])
            $aSteps[$s][1] = (UBound($aPair) > 1) ? Int($aPair[1]) : 0
            If $s = $iLoopStep Then $iLoopStart = $iTotal
            $iTotal += $aSteps[$s][1]
        Next
        $g_aJamesClipSteps[$iClip] = $aSteps
        $g_aJamesClipTotalMs[$iClip] = $iTotal
        $g_aJamesClipLoopStartMs[$iClip] = $iLoopStart
        $g_aJamesClipAnchorFirst[$iClip] = -1
    Next
    For $r = UBound($g_aJamesClipAnchors) - 1 To 0 Step -1
        $g_aJamesClipAnchorFirst[Int($g_aJamesClipAnchors[$r][$JAMES_ANCHOR_CLIP])] = $r
    Next
    $g_bJamesClipsReady = True
EndFunc

Func JamesClip_IsValid($iClip)
    Return IsNumber($iClip) And $iClip >= 0 And $iClip < $JAMES_CLIP_COUNT
EndFunc

; Nombre d'images distinctes (colonnes) du clip ; 1 pour un clip inconnu.
Func JamesClip_GetColumnCount($iClip)
    If Not JamesClip_IsValid($iClip) Then Return 1
    Return Int($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_COLUMNS])
EndFunc

Func JamesClip_GetLabel($iClip)
    If Not JamesClip_IsValid($iClip) Then Return ""
    Return $g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_LABEL]
EndFunc

; True si le clip montre James de dos.
Func JamesClip_IsBack($iClip)
    If Not JamesClip_IsValid($iClip) Then Return False
    Return ($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_VIEW] = "back")
EndFunc

Func JamesClip_GetMode($iClip)
    If Not JamesClip_IsValid($iClip) Then Return $JAMES_CLIP_MODE_LOOP
    Return Int($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_MODE])
EndFunc

Func JamesClip_GetStepCount($iClip)
    If Not JamesClip_IsValid($iClip) Then Return 1
    JamesClips_EnsureReady()
    Return UBound($g_aJamesClipSteps[$iClip])
EndFunc

Func JamesClip_GetStepColumn($iClip, $iStep)
    If Not JamesClip_IsValid($iClip) Then Return 0
    JamesClips_EnsureReady()
    Local $aSteps = $g_aJamesClipSteps[$iClip]
    If $iStep < 0 Or $iStep >= UBound($aSteps) Then Return 0
    Return $aSteps[$iStep][0]
EndFunc

Func JamesClip_GetStepMs($iClip, $iStep)
    If Not JamesClip_IsValid($iClip) Then Return 0
    JamesClips_EnsureReady()
    Local $aSteps = $g_aJamesClipSteps[$iClip]
    If $iStep < 0 Or $iStep >= UBound($aSteps) Then Return 0
    Return $aSteps[$iStep][1]
EndFunc

; Duree d'un passage complet de la sequence (intro comprise), en ms.
Func JamesClip_GetDurationMs($iClip)
    If Not JamesClip_IsValid($iClip) Then Return 0
    JamesClips_EnsureReady()
    Return $g_aJamesClipTotalMs[$iClip]
EndFunc

; Colonne de la derniere etape (pose sur laquelle reste un clip joue une fois).
Func JamesClip_GetLastColumn($iClip)
    Return JamesClip_GetStepColumn($iClip, JamesClip_GetStepCount($iClip) - 1)
EndFunc

; Etape affichee $iElapsedMs apres le debut du clip, selon son mode de fin.
Func JamesClip_GetStepAtMs($iClip, $iElapsedMs)
    If Not JamesClip_IsValid($iClip) Then Return 0
    JamesClips_EnsureReady()
    Local $aSteps = $g_aJamesClipSteps[$iClip]
    Local $iCount = UBound($aSteps)
    Local $iTotal = $g_aJamesClipTotalMs[$iClip]
    If $iCount <= 1 Or $iTotal <= 0 Then Return 0
    If $iElapsedMs < 0 Then $iElapsedMs = 0

    Local $iT = $iElapsedMs
    If $iT >= $iTotal Then
        Switch Int($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_MODE])
            Case $JAMES_CLIP_MODE_ONCE
                Return $iCount - 1
            Case $JAMES_CLIP_MODE_LOOP_FROM
                Local $iLoopStart = $g_aJamesClipLoopStartMs[$iClip]
                Local $iLoopLen = $iTotal - $iLoopStart
                If $iLoopLen <= 0 Then Return $iCount - 1
                $iT = $iLoopStart + Mod($iT - $iTotal, $iLoopLen)
            Case Else
                $iT = Mod($iT, $iTotal)
        EndSwitch
    EndIf

    Local $iAcc = 0
    For $s = 0 To $iCount - 1
        $iAcc += $aSteps[$s][1]
        If $iT < $iAcc Then Return $s
    Next
    Return $iCount - 1
EndFunc

; Colonne affichee $iElapsedMs apres le debut du clip (durees de l'original).
Func JamesClip_GetColumnAtMs($iClip, $iElapsedMs)
    Return JamesClip_GetStepColumn($iClip, JamesClip_GetStepAtMs($iClip, $iElapsedMs))
EndFunc

; True quand un clip joue une fois est arrive sur sa derniere etape.
Func JamesClip_IsFinishedAtMs($iClip, $iElapsedMs)
    If JamesClip_GetMode($iClip) <> $JAMES_CLIP_MODE_ONCE Then Return False
    Return ($iElapsedMs >= JamesClip_GetDurationMs($iClip) - JamesClip_GetStepMs($iClip, JamesClip_GetStepCount($iClip) - 1))
EndFunc

Func __JamesClip_AnchorRow($iClip, $iCol)
    If Not JamesClip_IsValid($iClip) Then Return -1
    JamesClips_EnsureReady()
    Local $iFirst = $g_aJamesClipAnchorFirst[$iClip]
    If $iFirst < 0 Then Return -1
    Local $iRow = $iFirst + $iCol
    If $iCol < 0 Or $iRow >= UBound($g_aJamesClipAnchors) Then Return -1
    If Int($g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_CLIP]) <> $iClip Then Return -1
    Return $iRow
EndFunc

; Ancre du chapeau (calque « _hat » de l'original) d'une colonne : matrice
; [a, b, c, d, tx, ty] en pixels du cadre logique de James, avant le miroir de
; direction. False si la pose ne porte pas de chapeau.
Func JamesClip_GetHatAnchor($iClip, $iCol, ByRef $aM)
    Local $iRow = __JamesClip_AnchorRow($iClip, $iCol)
    If $iRow < 0 Then Return False
    If Not $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_HAT_SHOW] Then Return False
    Local $a[6] = [$g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_HAT_A], $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_HAT_B], _
            $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_HAT_C], $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_HAT_D], _
            $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_HAT_TX], $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_HAT_TY]]
    $aM = $a
    Return True
EndFunc

; Ancre de la bouche (symbole « james bouche ») d'une colonne : sens ($fA = -1
; si retournee) et origine, en pixels du cadre logique avant le miroir de
; direction. False si la pose n'a pas de bouche animable.
Func JamesClip_GetMouthAnchor($iClip, $iCol, ByRef $fA, ByRef $fTx, ByRef $fTy)
    Local $iRow = __JamesClip_AnchorRow($iClip, $iCol)
    If $iRow < 0 Then Return False
    If Not $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_MOUTH_SHOW] Then Return False
    $fA = $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_MOUTH_A]
    $fTx = $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_MOUTH_TX]
    $fTy = $g_aJamesClipAnchors[$iRow][$JAMES_ANCHOR_MOUTH_TY]
    Return True
EndFunc

; Placement du bitmap d'un chapeau dans le symbole « hats » (face) ou « hats
; back » (dos) de l'original : sens et origine. False si la cle est inconnue.
Func JamesClip_GetHatPlacement($sKey, $bBack, ByRef $fA, ByRef $fTx, ByRef $fTy)
    For $i = 0 To UBound($g_aJamesHatPlacements) - 1
        If $g_aJamesHatPlacements[$i][0] = $sKey Then
            Local $iBase = $bBack ? 4 : 1
            $fA = $g_aJamesHatPlacements[$i][$iBase]
            $fTx = $g_aJamesHatPlacements[$i][$iBase + 1]
            $fTy = $g_aJamesHatPlacements[$i][$iBase + 2]
            Return True
        EndIf
    Next
    Return False
EndFunc

; Origine du bitmap de bouche parlante $iMouth (0..3 : james-bouche-1..4) dans
; le symbole « james bouche ».
Func JamesClip_GetMouthPlacement($iMouth, ByRef $fTx, ByRef $fTy)
    If $iMouth < 0 Or $iMouth >= UBound($g_aJamesMouthPlacements) Then Return False
    $fTx = $g_aJamesMouthPlacements[$iMouth][0]
    $fTy = $g_aJamesMouthPlacements[$iMouth][1]
    Return True
EndFunc

; Suffixe de la constante $JAMES_ANIM_* d'un clip ("FRONT_FINGER_COOL",
; "GAME_BUY_COFFEE"), tel que l'outil de generation le derive : vue puis libelle
; de l'original en majuscules, ou nom de la rangee propre au jeu.
Func JamesClip_GetConstName($iClip)
    If Not JamesClip_IsValid($iClip) Then Return ""
    Local $sLabel = $g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_LABEL]
    If StringLeft($sLabel, 5) = "GAME_" Then Return $sLabel
    Return StringUpper($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_VIEW] & "_" & _
            StringRegExpReplace($sLabel, "([a-z])([A-Z])", "$1_$2"))
EndFunc

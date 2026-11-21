#include-once
#include "..\src\MedicClipsData.au3"
#include "..\src\HomeMedicRules.au3"
#include "_assert.au3"

; Visite de l'infirmiere en arret maladie (issue #1151).
;
; Trois choses sont verifiees ici :
;
;   1. LES POSES GENEREES (MedicClipsData.au3) : chaque pose a ses etapes, chaque
;      etape tombe dans une colonne de la pose, et la feuille a la taille annoncee.
;   2. LES CHOIX PURS (HomeMedicRules.au3) : lecture des poses, bouche qui parle,
;      durees des bulles, ecarts des pull.
;   3. LE CABLAGE, en lisant src\ : partition et rappels appeles par CHAINE, que
;      la compilation ne verifie pas ; boucle sick.wav coupee au reveil ; image
;      fixe de James malade remplacee par le clip.

Func _Test_MedicReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

Func _Test_MedicSheetSize(ByRef $iW, ByRef $iH)
    Local $hFile = FileOpen(@ScriptDir & "\..\assets\images\anim_events\infirmiere\infirmiere.png", 16)
    If $hFile = -1 Then Return False
    Local $bHead = FileRead($hFile, 24)
    FileClose($hFile)
    $iW = Dec(Hex(BinaryMid($bHead, 17, 4)))
    $iH = Dec(Hex(BinaryMid($bHead, 21, 4)))
    Return True
EndFunc

Func Test_HomeMedic()
    _Test_Section("Visite de l'infirmiere en arret maladie (#1151)")

    ; --- 1. Poses generees -----------------------------------------------------
    _eq($MEDIC_CLIP_COUNT, 5, "cinq poses : stand, walk, temp, temp2, case")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_STAND][0], "stand", "pose stand")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_WALK][0], "walk", "pose walk")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_TEMP][0], "temp", "pose temp")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_TEMP2][0], "temp2", "pose temp2")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_CASE][0], "case", "pose case")
    Local $iMaxCells = 0
    For $i = 0 To $MEDIC_CLIP_COUNT - 1
        Local $aSteps = HomeMedicRules_ParseSteps($g_aMedicClipDefs[$i][4])
        _ok(UBound($aSteps) >= 1, $g_aMedicClipDefs[$i][0] & " : au moins une etape")
        For $s = 0 To UBound($aSteps) - 1
            _ok($aSteps[$s][0] >= 0 And $aSteps[$s][0] < $g_aMedicClipDefs[$i][1], $g_aMedicClipDefs[$i][0] & " : etape " & $s & " dans la pose")
            _ok($aSteps[$s][1] > 0, $g_aMedicClipDefs[$i][0] & " : etape " & $s & " de duree positive")
        Next
        Local $iCells = $g_aMedicClipDefs[$i][1] * ($g_aMedicClipDefs[$i][3] = 1 ? $MEDIC_MOUTH_FRAME_COUNT : 1)
        If $iCells > $iMaxCells Then $iMaxCells = $iCells
    Next
    Local $iW = 0, $iH = 0
    _ok(_Test_MedicSheetSize($iW, $iH), "la feuille de l'infirmiere existe")
    _eq($iW, $iMaxCells * $MEDIC_CELL_WIDTH, "largeur de la feuille")
    _eq($iH, $MEDIC_CLIP_COUNT * $MEDIC_CELL_HEIGHT, "hauteur de la feuille")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_TEMP][2], $MEDIC_CLIP_MODE_ONCE, "temp se joue une fois (stop())")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_WALK][2], $MEDIC_CLIP_MODE_LOOP, "walk boucle")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_WALK][3], 0, "walk sans bouche (de dos)")
    _eq($g_aMedicClipDefs[$MEDIC_ANIM_TEMP][3], 1, "temp porte la bouche")

    ; --- 2. Choix purs -----------------------------------------------------------
    Local $aLoop = HomeMedicRules_ParseSteps("0:100,1:100")
    _eq(HomeMedicRules_ColumnAt($aLoop, True, 0), 0, "boucle : premiere colonne au depart")
    _eq(HomeMedicRules_ColumnAt($aLoop, True, 150), 1, "boucle : seconde colonne a 150 ms")
    _eq(HomeMedicRules_ColumnAt($aLoop, True, 250), 0, "boucle : reprise au debut a 250 ms")
    Local $aOnce = HomeMedicRules_ParseSteps("0:167,1:133,2:333,3:34")
    _eq(HomeMedicRules_ColumnAt($aOnce, False, 170), 1, "lecture unique : deuxieme colonne a 170 ms")
    _eq(HomeMedicRules_ColumnAt($aOnce, False, 5000), 3, "lecture unique : figee sur la derniere colonne")
    _eq(HomeMedicRules_CellIndex(3, True, 2, 5), 17, "case = colonne x 5 + bouche")
    _eq(HomeMedicRules_CellIndex(1, False, 2, 5), 1, "sans bouche : case = colonne")

    _eq(HomeMedicRules_TalkMs("abc"), 80, "talking : 3 caracteres x 0.8 image a 30 i/s = 80 ms")
    _eq(HomeMedicRules_BubbleMs("..."), 1020, "bulle : 900 + 3 x 40 ms")
    _eq(Round(HomeMedicRules_MouthDelayMs(0), 3), 100, "bouche : 3 images au plus tot")
    _eq(Round(HomeMedicRules_MouthDelayMs(0.9999), 3), Round(400 / 3, 3), "bouche : 4 images au plus tard")
    Local $bAlwaysOther = True, $bInRange = True
    Local $mSeen[]
    For $iLast = 0 To 4
        For $k = 0 To 20
            Local $iNext = HomeMedicRules_NextMouthFrame($iLast, 5, $k / 21)
            If $iNext = $iLast Then $bAlwaysOther = False
            If $iNext < 0 Or $iNext > 4 Then $bInRange = False
            $mSeen[String($iNext)] = 1
        Next
    Next
    _ok($bAlwaysOther, "la bouche ne reprend jamais la meme image")
    _ok($bInRange, "la bouche reste dans ses 5 images")
    _eq(UBound(MapKeys($mSeen)), 5, "les 5 images de bouche sont tirees")

    _eq(HomeMedicRules_PullAt(0.2, 0.4, 500, 0), 0.2, "pull : depart a la valeur courante")
    _eq(HomeMedicRules_PullAt(0.2, 0.4, 500, 500), 0.4, "pull : arrivee a la cible")
    _ok(HomeMedicRules_PullAt(0, 1, 1000, 500) > 0.5, "pull : TBurnIn, plus de la moitie a mi-course")
    ; Meme case, pull(0.2, -0.4) contre pull(0.62, -0.1) : (-0.42, -0.3) cases.
    _eq(Round(HomeMedicRules_OffsetFromJamesX($MEDIC_START_PULL_X, $MEDIC_START_PULL_Y), 2), -1.68, "infirmiere : 1.68 a gauche de James")
    _eq(Round(HomeMedicRules_OffsetFromJamesY($MEDIC_START_PULL_X, $MEDIC_START_PULL_Y), 2), -5.04, "infirmiere : 5.04 au-dessus de James")
    _eq($MEDIC_VOL_STUDENT_ATTACK, 0.3, "studentAttack a 0.3")
    _eq($MEDIC_VOL_HAND_UP, 0.5, "handUp01 a 0.5")
    _eq($MEDIC_VOL_DROP, 0.3, "drop02 a 0.3")
    _eq($MEDIC_VOL_DOOR_CLOSE, 0.5, "doorClose a 0.5")
    _ok(FileExists(@ScriptDir & "\..\" & $MEDIC_SICK_LOOP), "la boucle sick.wav existe")

    ; --- 3. Cablage ----------------------------------------------------------------
    Local $sAll = ""
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\src\*.au3")
    If $hSearch <> -1 Then
        While 1
            Local $sFile = FileFindNextFile($hSearch)
            If @error Then ExitLoop
            $sAll &= FileRead(@ScriptDir & "\..\src\" & $sFile) & @LF
        WEnd
        FileClose($hSearch)
    EndIf
    Local $sBook = _Test_MedicReadSrc("SceneScoreBook.au3")
    Local $aCalls = StringRegExp($sBook, '"(HomeMedic_Cb\w+|SceneScore_Cb\w+)"', 3)
    Local $bAllDefined = IsArray($aCalls)
    If IsArray($aCalls) Then
        For $i = 0 To UBound($aCalls) - 1
            If StringInStr($sAll, "Func " & $aCalls[$i] & "(", 1) = 0 Then
                $bAllDefined = False
                _ok(False, "rappel " & $aCalls[$i] & " defini")
            EndIf
        Next
    EndIf
    _ok($bAllDefined, "chaque rappel de la partition est defini")
    _ok(StringInStr($sAll, "Func SceneScoreBook_MedicVisit(", 1) > 0, "la partition de la visite existe")
    _ok(StringInStr(_Test_MedicReadSrc("HomeMedic.au3"), '"SceneScoreBook_MedicVisit"', 1) > 0, "la visite joue sa partition")
    _ok(StringInStr(_Test_MedicReadSrc("SceneScoreBook.au3"), '"HomeMedic_CbStopSickLoop"', 1) > 0, "le reveil coupe la boucle sick.wav")
    _ok(StringInStr(_Test_MedicReadSrc("main.au3"), "james-malade.png") = 0, "l'image fixe de James malade n'est plus chargee")
    _ok(StringInStr($sAll, "$JAMES_ANIM_FRONT_MALADE_THERMO", 1) > 0, "James alite porte son thermometre")
EndFunc

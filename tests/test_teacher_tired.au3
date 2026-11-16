#include-once
#include "..\src\TeacherTiredRules.au3"
#include "_assert.au3"

; Tests de l'etat « fatigue » de James (issue #1153, Teacher.setTired de
; l'original).
;
; Contrat teste :
;
;   1. LE SEUIL. Apres un changement de self-control, James est fatigue
;      strictement sous la moitie du maximum (15/30 : en forme ; 14/30 : fatigue).
;   2. L'ARRIVEE. Fatigue a la maison, en forme dans toute autre scene.
;   3. LA MARCHE. Fatigue, il marche a 0,7 ; en crise de nerfs la fatigue ne
;      compte plus.
;   4. LA FEUILLE. Feuilles fatiguees suffixees « _fatigue ».
;   5. LE BRANCHEMENT. TeacherTired_Set est le seul ecrivain de l'etat ; il suit
;      les arrivees de scene, le self-control, l'arret maladie volontaire et le
;      reveil, et choisit la feuille et la vitesse de marche de James.

; Corps d'une fonction d'un fichier de src\.
Func _Test_TeacherTiredFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Fonctions de src\*.au3 qui affectent $g_bTeacherTired (hors declaration),
; separees par des virgules.
Func _Test_TeacherTiredWriters()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then Return ""

    Local $sWriters = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop

        Local $sFunc = ""
        Local $aLines = StringSplit(StringReplace(FileRead($sDir & $sFile), @CRLF, @LF), @LF, 2)
        For $i = 0 To UBound($aLines) - 1
            Local $sLine = StringStripWS($aLines[$i], 1)
            If StringLeft($sLine, 1) = ";" Then ContinueLoop
            Local $aFunc = StringRegExp($sLine, "^Func\s+(\w+)\(", 1)
            If IsArray($aFunc) Then $sFunc = $aFunc[0]
            If StringRegExp($sLine, "^Global\s") Then ContinueLoop
            If StringRegExp($sLine, '\$g_bTeacherTired\s*=(?!=)') Then
                $sWriters &= ($sWriters = "" ? "" : ",") & $sFile & ":" & $sFunc
            EndIf
        Next
    WEnd
    FileClose($hSearch)
    Return $sWriters
EndFunc

Func Test_TeacherTired()
    _Test_Section("TeacherTired")

    ; --- Seuil -------------------------------------------------------------
    _eq(TeacherTiredRules_FromSelfControl(30, 30), False, "seuil : self-control plein -> en forme")
    _eq(TeacherTiredRules_FromSelfControl(15, 30), False, "seuil : pile la moitie (15/30) -> en forme")
    _eq(TeacherTiredRules_FromSelfControl(14, 30), True, "seuil : 14/30 -> fatigue")
    _eq(TeacherTiredRules_FromSelfControl(0, 30), True, "seuil : self-control vide -> fatigue")
    _eq(TeacherTiredRules_FromSelfControl(15, 31), True, "seuil : max impair, 15 < 15,5 -> fatigue")
    _eq(TeacherTiredRules_FromSelfControl(16, 31), False, "seuil : max impair, 16 -> en forme")

    ; --- Arrivee dans une scene ----------------------------------------------
    _eq(TeacherTiredRules_OnSceneEnter($SCENE_TYPE_HOME), True, "arrivee : maison -> fatigue")
    _eq(TeacherTiredRules_OnSceneEnter($SCENE_TYPE_SCHOOL), False, "arrivee : classe -> en forme")
    _eq(TeacherTiredRules_OnSceneEnter($SCENE_TYPE_STAFF_ROOM), False, "arrivee : salle des profs -> en forme")

    ; --- Marche ----------------------------------------------------------------
    _eq(TeacherTiredRules_WalkSpeedMult(False, False), 1, "marche : en forme -> x1")
    _eq(TeacherTiredRules_WalkSpeedMult(True, False), 0.7, "marche : fatigue -> x0,7")
    _eq(TeacherTiredRules_WalkSpeedMult(True, True), 1, "marche : crise de nerfs, la fatigue ne compte plus")
    _eq(TeacherTiredRules_WalkSpeedMult(False, True), 1, "marche : crise de nerfs en forme -> x1")

    ; --- Feuille ---------------------------------------------------------------
    _eq(TeacherTiredRules_SheetSuffix(False), "", "feuille : en forme -> sans suffixe")
    _eq(TeacherTiredRules_SheetSuffix(True), "_fatigue", "feuille : fatigue -> _fatigue")
    _ok(FileExists(@ScriptDir & "\..\assets\images\james\james_fatigue.png"), "feuille : james_fatigue.png presente")

    ; --- Branchement (lecture du code) ----------------------------------------
    _eq(_Test_TeacherTiredWriters(), "TeacherTired.au3:TeacherTired_Set", "un seul ecrivain de l'etat : TeacherTired_Set")
    _ok(StringInStr(_Test_TeacherTiredFuncBody("Scene.au3", "Scene_SetActiveScene"), "TeacherTired_OnSceneEnter($iSceneType)") > 0, _
            "branchement : arrivee dans une scene")
    _ok(StringInStr(_Test_TeacherTiredFuncBody("main.au3", "Game_FinalizeLoadedState"), "TeacherTired_OnSceneEnter(") > 0, _
            "branchement : partie chargee")
    _ok(StringInStr(_Test_TeacherTiredFuncBody("Scene.au3", "Scene_AdjustProfHp"), "TeacherTired_OnSelfControlChanged()") > 0, _
            "branchement : changement de self-control")
    _ok(StringInStr(_Test_TeacherTiredFuncBody("SceneScoreBook.au3", "SceneScoreBook_GoToIll"), '"TeacherTired_CbSet", 1') > 0, _
            "branchement : arret maladie volontaire -> fatigue")
    _ok(StringInStr(_Test_TeacherTiredFuncBody("RoomCutscenes.au3", "SickLeave_BuildGetUpCutscene"), '"TeacherTired_CbSet", 0') > 0, _
            "branchement : reveil de l'arret maladie -> en forme")
    _ok(StringInStr(_Test_TeacherTiredFuncBody("HatsModel.au3", "Hats_SyncBodySheet"), "TeacherTired_IsTired()") > 0, _
            "branchement : feuille de James selon la fatigue")
    _ok(StringInStr(_Test_TeacherTiredFuncBody("TeacherLogic.au3", "Teacher_MoveTowardTarget"), "TeacherTired_GetWalkSpeedMult()") > 0, _
            "branchement : vitesse de marche selon la fatigue")
EndFunc

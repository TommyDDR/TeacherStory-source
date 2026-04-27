#include-once

; Moteur de cinematiques scriptees pour le prof.
; Une cinematique est un tableau 2D dont chaque ligne est un step.
; col 0 = type ($TCS_*), col 1..5 = parametres specifiques au type.
;
; Resolveur : fonction de signature
;     Func MyResolver($iArg1, $iArg2)
; retourne un tableau Nx2 [x, y] (au moins 1 point) ou un tableau vide.
; Pour MOVE_RESOLVED seul le dernier point est utilise.
; Pour MOVE_PATH tous les points sont parcourus en sequence.

Global Const $TCS_END           = 0
Global Const $TCS_WAIT          = 1
Global Const $TCS_FACE          = 2
Global Const $TCS_ANIM          = 3
Global Const $TCS_MOVE_TO       = 4
Global Const $TCS_MOVE_REL      = 5
Global Const $TCS_MOVE_RESOLVED = 6
Global Const $TCS_MOVE_PATH     = 7
Global Const $TCS_FLOAT_TEXT    = 8
Global Const $TCS_BURST         = 9
Global Const $TCS_HP_DELTA      = 10

Global Const $TCS_BURST_ANCHOR_HEAD = 0
Global Const $TCS_BURST_ANCHOR_FEET = 1

Global Const $TCS_COLS = 6

Global $g_aTeacherCutsceneSteps[0][$TCS_COLS]
Global $g_iTeacherCutsceneStepCount = 0
Global $g_iTeacherCutsceneIndex = -1
Global $g_hTeacherCutsceneStepTimer = 0
Global $g_bTeacherCutsceneStepEntered = False
Global $g_sTeacherCutsceneCallback = ""

Func TeacherCutscene_IsActive()
    Return ($g_iTeacherCutsceneIndex >= 0)
EndFunc

Func TeacherCutscene_Start(ByRef $aSteps, $sCallbackName = "")
    TeacherCutscene_Stop()
    Local $iCount = UBound($aSteps)
    If $iCount <= 0 Then Return
    If UBound($aSteps, 2) < $TCS_COLS Then Return

    Local $aLocal[$iCount][$TCS_COLS]
    For $i = 0 To $iCount - 1
        For $j = 0 To $TCS_COLS - 1
            $aLocal[$i][$j] = $aSteps[$i][$j]
        Next
    Next
    $g_aTeacherCutsceneSteps = $aLocal
    $g_iTeacherCutsceneStepCount = $iCount
    $g_iTeacherCutsceneIndex = 0
    $g_bTeacherCutsceneStepEntered = False
    $g_sTeacherCutsceneCallback = $sCallbackName
    $g_hTeacherCutsceneStepTimer = TimerInit()
EndFunc

Func TeacherCutscene_Stop()
    $g_iTeacherCutsceneIndex = -1
    $g_iTeacherCutsceneStepCount = 0
    $g_bTeacherCutsceneStepEntered = False
    $g_sTeacherCutsceneCallback = ""
    ScenePath_ClearCurrentPath()
EndFunc

Func TeacherCutscene_Update()
    If $g_iTeacherCutsceneIndex < 0 Then Return False

    ; Drain les steps instantanes dans la meme frame, jusqu'a tomber sur un step
    ; qui consomme du temps (ou la fin).
    Local $iSafety = 64
    While $iSafety > 0
        $iSafety -= 1

        If $g_iTeacherCutsceneIndex >= $g_iTeacherCutsceneStepCount Then
            TeacherCutscene_FinishAndCallback()
            Return True
        EndIf

        Local $iIdx = $g_iTeacherCutsceneIndex
        Local $iType = Int($g_aTeacherCutsceneSteps[$iIdx][0])

        If $iType = $TCS_END Then
            TeacherCutscene_FinishAndCallback()
            Return True
        EndIf

        If Not $g_bTeacherCutsceneStepEntered Then
            TeacherCutscene_EnterStep($iIdx, $iType)
            $g_bTeacherCutsceneStepEntered = True
            $g_hTeacherCutsceneStepTimer = TimerInit()
        EndIf

        Local $bDone = TeacherCutscene_TickStep($iIdx, $iType)
        If Not $bDone Then
            Return True
        EndIf

        $g_iTeacherCutsceneIndex += 1
        $g_bTeacherCutsceneStepEntered = False
    WEnd
    Return True
EndFunc

Func TeacherCutscene_FinishAndCallback()
    Local $sCallback = $g_sTeacherCutsceneCallback
    TeacherCutscene_Stop()
    If $sCallback <> "" Then
        Call($sCallback)
    EndIf
EndFunc

Func TeacherCutscene_EnterStep($iIdx, $iType)
    Switch $iType
        Case $TCS_FACE
            $g_tScene[$SCENE_PROF_FACING_BACK] = (Int($g_aTeacherCutsceneSteps[$iIdx][1]) <> 0)
            $g_tScene[$SCENE_PROF_FLIP_X] = (Int($g_aTeacherCutsceneSteps[$iIdx][2]) <> 0)

        Case $TCS_ANIM
            Local $iAnim = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iFrame = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Teacher_SetAnimation($iAnim)
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame

        Case $TCS_MOVE_TO
            ScenePath_ClearCurrentPath()
            ScenePath_AddCurrentPathPoint(Int($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]))

        Case $TCS_MOVE_REL
            Local $iTargetX = Int($g_tScene[$SCENE_PROF_X]) + Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iTargetY = Int($g_tScene[$SCENE_PROF_Y]) + Int($g_aTeacherCutsceneSteps[$iIdx][2])
            ScenePath_ClearCurrentPath()
            ScenePath_AddCurrentPathPoint($iTargetX, $iTargetY)

        Case $TCS_MOVE_RESOLVED
            Local $aPath = TeacherCutscene_InvokeResolver($iIdx)
            ScenePath_ClearCurrentPath()
            If IsArray($aPath) Then
                Local $iCount = UBound($aPath)
                If $iCount > 0 Then
                    ScenePath_AddCurrentPathPoint(Int($aPath[$iCount - 1][0]), Int($aPath[$iCount - 1][1]))
                EndIf
            EndIf

        Case $TCS_MOVE_PATH
            Local $aPath = TeacherCutscene_InvokeResolver($iIdx)
            ScenePath_ClearCurrentPath()
            If IsArray($aPath) Then
                For $iPt = 0 To UBound($aPath) - 1
                    ScenePath_AddCurrentPathPoint(Int($aPath[$iPt][0]), Int($aPath[$iPt][1]))
                Next
            EndIf

        Case $TCS_FLOAT_TEXT
            Teacher_ShowFloatingText(String($g_aTeacherCutsceneSteps[$iIdx][1]), Int($g_aTeacherCutsceneSteps[$iIdx][2]))

        Case $TCS_BURST
            Local $iAnchor = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            Local $iRgb = Int($g_aTeacherCutsceneSteps[$iIdx][2])
            Local $iX = 0
            Local $iY = 0
            If TeacherCutscene_GetAnchorScreenPoint($iAnchor, $iX, $iY) Then
                If $iRgb = 0 Then
                    Particles_SpawnBurst($iX, $iY)
                Else
                    Particles_SpawnBurst($iX, $iY, $iRgb)
                EndIf
            EndIf

        Case $TCS_HP_DELTA
            Scene_AdjustProfHp(Int($g_aTeacherCutsceneSteps[$iIdx][1]))
    EndSwitch
EndFunc

Func TeacherCutscene_TickStep($iIdx, $iType)
    Switch $iType
        Case $TCS_WAIT
            Local $iDuration = Int($g_aTeacherCutsceneSteps[$iIdx][1])
            If $iDuration <= 0 Then Return True
            Return (TimerDiff($g_hTeacherCutsceneStepTimer) >= $iDuration)

        Case $TCS_MOVE_TO, $TCS_MOVE_REL, $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            If $g_iSceneMovePathCount = 0 Then Return True
            Return Teacher_FollowSceneMovePath()

        Case Else
            ; FACE / ANIM / FLOAT_TEXT / BURST / HP_DELTA : effets instantanes.
            Return True
    EndSwitch
EndFunc

Func TeacherCutscene_InvokeResolver($iIdx)
    Local $sFn = String($g_aTeacherCutsceneSteps[$iIdx][1])
    If $sFn = "" Then
        Local $aEmpty[0][2]
        Return $aEmpty
    EndIf
    Local $iArg1 = Int($g_aTeacherCutsceneSteps[$iIdx][2])
    Local $iArg2 = Int($g_aTeacherCutsceneSteps[$iIdx][3])
    Local $vResult = Call($sFn, $iArg1, $iArg2)
    If @error Or Not IsArray($vResult) Then
        Local $aEmpty[0][2]
        Return $aEmpty
    EndIf
    Return $vResult
EndFunc

Func TeacherCutscene_GetAnchorScreenPoint($iAnchor, ByRef $iX, ByRef $iY)
    Switch $iAnchor
        Case $TCS_BURST_ANCHOR_HEAD
            Return Teacher_GetHpChangeScreenPoint($iX, $iY)

        Case $TCS_BURST_ANCHOR_FEET
            $iX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
            $iY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
            Return True
    EndSwitch
    Return False
EndFunc

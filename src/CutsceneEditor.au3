#include-once

; Editeur de cinematique en jeu (F7).
; Permet de construire un tableau g_aTeacherCutsceneSteps en placant des points
; a la souris, en choisissant des animations avec preview live, et d'exporter
; le code AutoIt prêt a coller dans une fonction.
;
; Pour precharger une cinematique a l'ouverture, remplir
; $g_aCutsceneEditorPreloadSteps avant d'activer l'editeur.

;--- Constantes -------------------------------------------------------------

Global Enum _
        $CE_MODE_NAVIGATE = 0, _
        $CE_MODE_PLACE_POINT, _
        $CE_MODE_PICK_ANIM, _
        $CE_MODE_EDIT_TEXT, _
        $CE_MODE_EDIT_NUMBER, _
        $CE_MODE_PREVIEW

Global Enum _
        $CE_CUTSCENE_LABEL = 0, _
        $CE_CUTSCENE_BUILDER_FN, _
        $CE_CUTSCENE_ARG1, _
        $CE_CUTSCENE_ARG2, _
        $CE_CUTSCENE_ARG3, _
        $CE_CUTSCENE_ARG4, _
        $CE_CUTSCENE_COLS

; Modes d'edition par slot.
Global Enum _
        $CE_EDIT_NONE = 0, _
        $CE_EDIT_NUMBER, _
        $CE_EDIT_TEXT, _
        $CE_EDIT_PICK_ANIM, _
        $CE_EDIT_PLACE_POINT, _
        $CE_EDIT_TOGGLE

; Couleurs / layout / saisie : voir EditorCommon.au3 ($EDITOR_BG_COLOR, etc.).
Global Const $CE_EXPORT_PATH  = "cache/cutscene_export.au3"

;--- Etat persistant --------------------------------------------------------

; Cinematique de precharge : modifiable dans le code pour partir d'une base.
Global $g_aCutsceneEditorPreloadSteps[0][$TCS_COLS]

Local $aSteps[24][$TCS_COLS] = [ _
    [$TCS_SAY, "Mais vous allez vous CALMER !!!", 1000, 1, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_BACK, 0, 100, 0, 0], _
    [$TCS_MOVE_TO, 151, 428, 0, 2, 1], _
    [$TCS_ANIM, $JAMES_ANIM_CHARGE, 0, 150, 1, 0], _
    [$TCS_SAY, "...BORDEL !!", 1500, 1, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX, 0, 1000, 1, 1], _
    [$TCS_SAY, "RAAAAAAAAaaaah !!", 2000, 1, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_BAD, 0, 100, 0, 0], _
    [$TCS_CHARACTER_SHAKE, 1, 0, 2000, 0, 0], _
    [$TCS_SCREEN_SHAKE, 0, 2, 2000, 1, 0], _
    [$TCS_SPLASH_SCREEN, "Craquage nerveux !", 6000, 0xFFFF1A00, 0xFF6E0B02, $TCS_SPLASH_EDGE_NONE, $TCS_SPLASH_MODE_CENTER], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_BACK, 0, 0, 0, 0], _
    [$TCS_MOVE_TO, 96, 408, 0, 2, 1], _
    [$TCS_MOVE_TO, 93, 386, 0, 2, 1], _
    [$TCS_ANIM, $JAMES_ANIM_STAND_BACK, 0, 0, 0, 1], _
    [$TCS_FADE, 0, 500, 0, 0, 0], _
    [$TCS_TELEPORT, 74, 357, 0, 0, 0], _
    [$TCS_FADE, 1, 0, 0, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_FACE, 0, 0, 0, 1], _
    [$TCS_MOVE_REL, -44, 22, 0, 2, 1], _
    [$TCS_TELEPORT, 168, 529, 0, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_BACK, 0, 0, 0, 0], _
    [$TCS_MOVE_REL, 240, -120, 0, 2, 1], _
    [$TCS_END, 0, 0, 0, 0, 0] _
]

$g_aCutsceneEditorPreloadSteps = $aSteps

; Cinematique en cours d'edition.
Global $g_aCutsceneEditorSteps[0][$TCS_COLS]

Global $g_bCutsceneEditorEnabled = False
Global $g_bCutsceneEditorHelpVisible = True
Global $g_iCutsceneEditorSelected = -1
Global $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
Global $g_sCutsceneEditorTextTarget = ""    ; "text" / "fn"
Global $g_iCutsceneEditorNumberCol = 0       ; 1..5 colonne du step ciblee
Global $g_iCutsceneEditorAnimPreview = -1
Global $g_sCutsceneEditorStatus = ""          ; message court (ex. "exporte")
Global $g_iCutsceneEditorParamSlot = 0        ; slot du parametre selectionne dans le step courant
Global $g_aCutsceneEditorSceneLibrary[0][$CE_CUTSCENE_COLS]
Global $g_iCutsceneEditorSceneLibraryIndex = -1

; Edge detection clavier (etat texte/nombre/Esc partage via EditorCommon).
Global $g_bCEKeyF7Down = False
Global $g_bCEKeyHDown = False
Global $g_bCEKeyUpDown = False
Global $g_bCEKeyDownDown = False
Global $g_bCEKeyInsertDown = False
Global $g_bCEKeyDeleteDown = False
Global $g_bCEKeyTabDown = False
Global $g_bCEKeySpaceDown = False
Global $g_bCEKeyExportDown = False
Global $g_bCEKeyPlusDown = False
Global $g_bCEKeyMouseLeftDown = False
Global $g_bCEKeyLeftDown = False
Global $g_bCEKeyRightDown = False

;--- Cycle de vie -----------------------------------------------------------

Func CutsceneEditor_IsActive()
    Return $g_bCutsceneEditorEnabled
EndFunc

Func CutsceneEditor_CanActivate()
    If MissionEnd_IsActive() Then Return False
    If Not (Scene_IsSchool() Or Scene_IsStaffRoom() Or Scene_IsHome()) Then Return False
    Return True
EndFunc

Func CutsceneEditor_Toggle()
    If $g_bCutsceneEditorEnabled Then
        CutsceneEditor_Close()
        Return
    EndIf
    If Not CutsceneEditor_CanActivate() Then Return
    CutsceneEditor_Open()
EndFunc

Func CutsceneEditor_Open()
    $g_bCutsceneEditorEnabled = True
    $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
    EditorCommon_BeginTextEdit("")
    EditorCommon_BeginNumberEdit(0, False)
    $g_iCutsceneEditorAnimPreview = -1
    $g_sCutsceneEditorStatus = ""
    CutsceneEditor_RebuildSceneLibrary()
    If UBound($g_aCutsceneEditorSceneLibrary) > 0 Then
        CutsceneEditor_LoadSceneLibraryEntry(0)
    Else
        CutsceneEditor_ApplySteps($g_aCutsceneEditorPreloadSteps)
        If UBound($g_aCutsceneEditorSteps) = 0 Then
            $g_sCutsceneEditorStatus = "aucune cinematique pour cette scene"
        EndIf
    EndIf
EndFunc

Func CutsceneEditor_Close()
    $g_bCutsceneEditorEnabled = False
    If TeacherCutscene_IsActive() Then TeacherCutscene_Stop()
EndFunc

;--- Manipulation de la liste des steps -------------------------------------

Func CutsceneEditor_StepCount()
    Return UBound($g_aCutsceneEditorSteps)
EndFunc

Func CutsceneEditor_ApplySteps(ByRef $aSteps)
    Local $iCount = UBound($aSteps)
    If $iCount <= 0 Then
        ReDim $g_aCutsceneEditorSteps[0][$TCS_COLS]
        $g_iCutsceneEditorSelected = -1
        $g_iCutsceneEditorParamSlot = 0
        Return
    EndIf

    ReDim $g_aCutsceneEditorSteps[$iCount][$TCS_COLS]
    ReDim $g_aCutsceneEditorPreloadSteps[$iCount][$TCS_COLS]
    For $i = 0 To $iCount - 1
        For $j = 0 To $TCS_COLS - 1
            $g_aCutsceneEditorSteps[$i][$j] = $aSteps[$i][$j]
            $g_aCutsceneEditorPreloadSteps[$i][$j] = $aSteps[$i][$j]
        Next
    Next
    $g_iCutsceneEditorSelected = 0
    $g_iCutsceneEditorParamSlot = 0
EndFunc

Func CutsceneEditor_RegisterSceneCutscene($sLabel, $sBuilderFn, $vArg1 = 0, $vArg2 = 0, $vArg3 = 0, $vArg4 = 0)
    Local $iCount = UBound($g_aCutsceneEditorSceneLibrary)
    ReDim $g_aCutsceneEditorSceneLibrary[$iCount + 1][$CE_CUTSCENE_COLS]
    $g_aCutsceneEditorSceneLibrary[$iCount][$CE_CUTSCENE_LABEL] = $sLabel
    $g_aCutsceneEditorSceneLibrary[$iCount][$CE_CUTSCENE_BUILDER_FN] = $sBuilderFn
    $g_aCutsceneEditorSceneLibrary[$iCount][$CE_CUTSCENE_ARG1] = $vArg1
    $g_aCutsceneEditorSceneLibrary[$iCount][$CE_CUTSCENE_ARG2] = $vArg2
    $g_aCutsceneEditorSceneLibrary[$iCount][$CE_CUTSCENE_ARG3] = $vArg3
    $g_aCutsceneEditorSceneLibrary[$iCount][$CE_CUTSCENE_ARG4] = $vArg4
EndFunc

Func CutsceneEditor_RebuildSceneLibrary()
    ReDim $g_aCutsceneEditorSceneLibrary[0][$CE_CUTSCENE_COLS]
    $g_iCutsceneEditorSceneLibraryIndex = -1

    Switch $g_tScene[$SCENE_ACTIVE_TYPE]
        Case $SCENE_TYPE_STAFF_ROOM
            CutsceneEditor_RegisterSceneCutscene("staff rest", "Room_BuildRestCutscene", $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_COUCH, $STAFF_ROOM_PATH_NODE_REST_EXIT)
            CutsceneEditor_RegisterSceneCutscene("staff correct", "Room_BuildCorrectCutscene", $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT)
            CutsceneEditor_RegisterSceneCutscene("staff share", "Room_BuildShareExperienceCutscene", $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $STAFF_ROOM_PATH_NODE_COMPUTER)
            CutsceneEditor_RegisterSceneCutscene("staff go class", "StaffRoom_BuildGoToClassCutscene")

        Case $SCENE_TYPE_HOME
            CutsceneEditor_RegisterSceneCutscene("home rest", "Room_BuildRestCutscene", $SCENE_TYPE_HOME, $HOME_PATH_NODE_REST_COUCH, $HOME_PATH_NODE_REST_EXIT)
            CutsceneEditor_RegisterSceneCutscene("home correct", "Room_BuildCorrectCutscene", $SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT)
            CutsceneEditor_RegisterSceneCutscene("home share", "Room_BuildShareExperienceCutscene", $SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_COMPUTER)
            CutsceneEditor_RegisterSceneCutscene("home go bed", "Home_BuildGoToBedCutscene")

        Case $SCENE_TYPE_SCHOOL
            CutsceneEditor_RegisterSceneCutscene("school arrival", "School_BuildArrivalCutscene")
    EndSwitch
EndFunc

Func CutsceneEditor_LoadSceneLibraryEntry($iIndex)
    Local $iCount = UBound($g_aCutsceneEditorSceneLibrary)
    If $iCount <= 0 Then
        ReDim $g_aCutsceneEditorSteps[0][$TCS_COLS]
        $g_iCutsceneEditorSelected = -1
        $g_iCutsceneEditorParamSlot = 0
        $g_iCutsceneEditorSceneLibraryIndex = -1
        $g_sCutsceneEditorStatus = "aucune cinematique pour cette scene"
        Return False
    EndIf

    While $iIndex < 0
        $iIndex += $iCount
    WEnd
    If $iIndex >= $iCount Then
        $iIndex = Mod($iIndex, $iCount)
    EndIf

    Local $sBuilderFn = String($g_aCutsceneEditorSceneLibrary[$iIndex][$CE_CUTSCENE_BUILDER_FN])
    Local $vSteps = Call($sBuilderFn, _
            $g_aCutsceneEditorSceneLibrary[$iIndex][$CE_CUTSCENE_ARG1], _
            $g_aCutsceneEditorSceneLibrary[$iIndex][$CE_CUTSCENE_ARG2], _
            $g_aCutsceneEditorSceneLibrary[$iIndex][$CE_CUTSCENE_ARG3], _
            $g_aCutsceneEditorSceneLibrary[$iIndex][$CE_CUTSCENE_ARG4])
    If @error Or Not IsArray($vSteps) Then
        $g_sCutsceneEditorStatus = "chargement impossible : " & $sBuilderFn
        Return False
    EndIf

    $g_iCutsceneEditorSceneLibraryIndex = $iIndex
    CutsceneEditor_ApplySteps($vSteps)
    $g_sCutsceneEditorStatus = "[" & ($iIndex + 1) & "/" & $iCount & "] " & String($g_aCutsceneEditorSceneLibrary[$iIndex][$CE_CUTSCENE_LABEL])
    Return True
EndFunc

Func CutsceneEditor_CycleSceneLibrary($iDelta)
    If UBound($g_aCutsceneEditorSceneLibrary) <= 0 Then
        $g_sCutsceneEditorStatus = "aucune cinematique pour cette scene"
        Return
    EndIf
    If $g_iCutsceneEditorSceneLibraryIndex < 0 Then
        CutsceneEditor_LoadSceneLibraryEntry(0)
        Return
    EndIf
    CutsceneEditor_LoadSceneLibraryEntry($g_iCutsceneEditorSceneLibraryIndex + $iDelta)
EndFunc

Func CutsceneEditor_AppendStep($iType)
    Local $iOld = UBound($g_aCutsceneEditorSteps)
    ReDim $g_aCutsceneEditorSteps[$iOld + 1][$TCS_COLS]
    For $j = 0 To $TCS_COLS - 1
        $g_aCutsceneEditorSteps[$iOld][$j] = 0
    Next
    $g_aCutsceneEditorSteps[$iOld][0] = $iType
    Return $iOld
EndFunc

Func CutsceneEditor_InsertStepAfter($iIndex, $iType)
    Local $iCount = UBound($g_aCutsceneEditorSteps)
    Local $iInsertAt = $iIndex + 1
    If $iInsertAt < 0 Then $iInsertAt = 0
    If $iInsertAt > $iCount Then $iInsertAt = $iCount

    Local $aNew[$iCount + 1][$TCS_COLS]
    For $i = 0 To $iInsertAt - 1
        For $j = 0 To $TCS_COLS - 1
            $aNew[$i][$j] = $g_aCutsceneEditorSteps[$i][$j]
        Next
    Next
    For $j = 0 To $TCS_COLS - 1
        $aNew[$iInsertAt][$j] = 0
    Next
    $aNew[$iInsertAt][0] = $iType
    For $i = $iInsertAt To $iCount - 1
        For $j = 0 To $TCS_COLS - 1
            $aNew[$i + 1][$j] = $g_aCutsceneEditorSteps[$i][$j]
        Next
    Next
    $g_aCutsceneEditorSteps = $aNew
    Return $iInsertAt
EndFunc

Func CutsceneEditor_RemoveStep($iIndex)
    Local $iCount = UBound($g_aCutsceneEditorSteps)
    If $iIndex < 0 Or $iIndex >= $iCount Then Return
    If $iCount <= 1 Then
        ReDim $g_aCutsceneEditorSteps[0][$TCS_COLS]
        Return
    EndIf
    Local $aNew[$iCount - 1][$TCS_COLS]
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        If $i = $iIndex Then ContinueLoop
        For $j = 0 To $TCS_COLS - 1
            $aNew[$iWrite][$j] = $g_aCutsceneEditorSteps[$i][$j]
        Next
        $iWrite += 1
    Next
    $g_aCutsceneEditorSteps = $aNew
EndFunc

; Cycle parmi les types disponibles dans l'editeur (incl. END qui termine).
Func CutsceneEditor_CycleStepType($iIndex, $iDelta = 1)
    If $iIndex < 0 Or $iIndex >= UBound($g_aCutsceneEditorSteps) Then Return
    Local $aTypes[34] = [$TCS_WAIT, $TCS_FACE, $TCS_ANIM, $TCS_ANIM_ONCE, $TCS_ANIM_FRAME, $TCS_MOVE_TO, $TCS_MOVE_REL, _
            $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH, $TCS_MOVE_NODE, $TCS_JUMP_NODE, $TCS_TELEPORT, _
            $TCS_FLOAT_TEXT, $TCS_TAP_TEXT, $TCS_SAY, $TCS_SPLASH_SCREEN, $TCS_CHARACTER_SHAKE, _
            $TCS_SCREEN_SHAKE, $TCS_FADE, $TCS_BURST, $TCS_BURST_AT, $TCS_SHOCKWAVE, _
            $TCS_HOP, $TCS_SPRITE_OVERRIDE, $TCS_BEHIND_SPRITE, $TCS_SCENE_FADE, $TCS_OVERLAY, $TCS_CAMERA_JUMP, $TCS_CAMERA_TRAVEL, _
            $TCS_HP_DELTA, $TCS_CALL, $TCS_SET_FLAG, $TCS_SOUND, $TCS_END]
    Local $iCurrent = Int($g_aCutsceneEditorSteps[$iIndex][0])
    Local $iIdx = 0
    For $i = 0 To UBound($aTypes) - 1
        If $aTypes[$i] = $iCurrent Then
            $iIdx = $i
            ExitLoop
        EndIf
    Next
    $iIdx = Mod($iIdx + $iDelta + UBound($aTypes), UBound($aTypes))
    Local $iNewType = $aTypes[$iIdx]
    For $j = 1 To $TCS_COLS - 1
        $g_aCutsceneEditorSteps[$iIndex][$j] = 0
    Next
    $g_aCutsceneEditorSteps[$iIndex][0] = $iNewType
EndFunc

;--- Animations selectionnables --------------------------------------------

; Liste ordonnee des anims (anim_id, nom lisible) pour le picker.
Func CutsceneEditor_GetAnimChoices(ByRef $aOut)
    Local $aChoices[38][2] = [ _
            [$JAMES_ANIM_SPARK,            "SPARK"], _
            [$JAMES_ANIM_BAD,              "BAD"], _
            [$JAMES_ANIM_SIT_BED,          "SIT_BED"], _
            [$JAMES_ANIM_DRINK_GLASS,      "DRINK_GLASS"], _
            [$JAMES_ANIM_CROSS_ARMS,       "CROSS_ARMS"], _
            [$JAMES_ANIM_TIE,              "TIE"], _
            [$JAMES_ANIM_WRITE,            "WRITE"], _
            [$JAMES_ANIM_TAPE_PIED_FACE,   "TAPE_PIED_FACE"], _
            [$JAMES_ANIM_FINGER_FACE,      "FINGER_FACE"], _
            [$JAMES_ANIM_FURAX,            "FURAX"], _
            [$JAMES_ANIM_FURAX_RUN_BACK,   "FURAX_RUN_BACK"], _
            [$JAMES_ANIM_FURAX_RUN_FACE,   "FURAX_RUN_FACE"], _
            [$JAMES_ANIM_THROW,            "THROW"], _
            [$JAMES_ANIM_COMPUTER,         "COMPUTER"], _
            [$JAMES_ANIM_POCKET,           "POCKET"], _
            [$JAMES_ANIM_RAMASSE,          "RAMASSE"], _
            [$JAMES_ANIM_BACKBOARD,        "BACKBOARD"], _
            [$JAMES_ANIM_TALK,             "TALK"], _
            [$JAMES_ANIM_TAPE_PIED_BACK,   "TAPE_PIED_BACK"], _
            [$JAMES_ANIM_PHONE,            "PHONE"], _
            [$JAMES_ANIM_HANGUP,           "HANGUP"], _
            [$JAMES_ANIM_TWINOID,          "TWINOID"], _
            [$JAMES_ANIM_WALK_BACK,        "WALK_BACK"], _
            [$JAMES_ANIM_DRINK_BOTTLE,     "DRINK_BOTTLE"], _
            [$JAMES_ANIM_CHARGE_BACK,      "CHARGE_BACK"], _
            [$JAMES_ANIM_FINGER,           "FINGER"], _
            [$JAMES_ANIM_FUSIL,            "FUSIL"], _
            [$JAMES_ANIM_DRINK_JERRICAN,   "DRINK_JERRICAN"], _
            [$JAMES_ANIM_WAKEUP,           "WAKEUP"], _
            [$JAMES_ANIM_STAND_FACE,       "STAND_FACE"], _
            [$JAMES_ANIM_STAND_BACK,       "STAND_BACK"], _
            [$JAMES_ANIM_PIJAMA_WALK_FACE, "PIJAMA_WALK_FACE"], _
            [$JAMES_ANIM_PIJAMA_WALK_BACK, "PIJAMA_WALK_BACK"], _
            [$JAMES_ANIM_RELAX,            "RELAX"], _
            [$JAMES_ANIM_SHOOT,            "SHOOT"], _
            [$JAMES_ANIM_WALK_FACE,        "WALK_FACE"], _
            [$JAMES_ANIM_CHARGE,           "CHARGE"], _
            [$JAMES_ANIM_BUY_COFFE,        "BUY_COFFE"] _
    ]
    $aOut = $aChoices
EndFunc

Func CutsceneEditor_FindAnimChoiceIndex($iAnim)
    Local $aChoices
    CutsceneEditor_GetAnimChoices($aChoices)
    For $i = 0 To UBound($aChoices) - 1
        If Int($aChoices[$i][0]) = $iAnim Then Return $i
    Next
    Return -1
EndFunc

Func CutsceneEditor_GetAnimName($iAnim)
    Local $iIdx = CutsceneEditor_FindAnimChoiceIndex($iAnim)
    If $iIdx < 0 Then Return "anim#" & $iAnim
    Local $aChoices
    CutsceneEditor_GetAnimChoices($aChoices)
    Return String($aChoices[$iIdx][1])
EndFunc

;--- Etiquettes et resumes des steps ---------------------------------------

Func CutsceneEditor_GetTypeName($iType)
    Switch $iType
        Case $TCS_END           ; Return "END"
            Return "END"
        Case $TCS_WAIT
            Return "WAIT"
        Case $TCS_FACE
            Return "FACE"
        Case $TCS_ANIM
            Return "ANIM"
        Case $TCS_ANIM_ONCE
            Return "ANIM_ONCE"
        Case $TCS_ANIM_FRAME
            Return "ANIM_FRAME"
        Case $TCS_MOVE_TO
            Return "MOVE_TO"
        Case $TCS_MOVE_REL
            Return "MOVE_REL"
        Case $TCS_MOVE_RESOLVED
            Return "MOVE_RESOLVED"
        Case $TCS_MOVE_PATH
            Return "MOVE_PATH"
        Case $TCS_TELEPORT
            Return "TELEPORT"
        Case $TCS_FLOAT_TEXT
            Return "FLOAT_TEXT"
        Case $TCS_TAP_TEXT
            Return "TAP_TEXT"
        Case $TCS_SAY
            Return "SAY"
        Case $TCS_SPLASH_SCREEN
            Return "SPLASH_SCREEN"
        Case $TCS_CHARACTER_SHAKE
            Return "CHARACTER_SHAKE"
        Case $TCS_SCREEN_SHAKE
            Return "SCREEN_SHAKE"
        Case $TCS_FADE
            Return "FADE"
        Case $TCS_BURST
            Return "BURST"
        Case $TCS_HP_DELTA
            Return "HP_DELTA"
        Case $TCS_CALL
            Return "CALL"
        Case $TCS_SET_FLAG
            Return "SET_FLAG"
        Case $TCS_MOVE_NODE
            Return "MOVE_NODE"
        Case $TCS_JUMP_NODE
            Return "JUMP_NODE"
        Case $TCS_BEHIND_SPRITE
            Return "BEHIND_SPRITE"
        Case $TCS_BURST_AT
            Return "BURST_AT"
        Case $TCS_SHOCKWAVE
            Return "SHOCKWAVE"
        Case $TCS_HOP
            Return "HOP"
        Case $TCS_SPRITE_OVERRIDE
            Return "SPRITE_OVERRIDE"
        Case $TCS_SCENE_FADE
            Return "SCENE_FADE"
        Case $TCS_OVERLAY
            Return "OVERLAY"
        Case $TCS_CAMERA_JUMP
            Return "CAMERA_JUMP"
        Case $TCS_CAMERA_TRAVEL
            Return "CAMERA_TRAVEL"
        Case $TCS_SOUND
            Return "SOUND"
    EndSwitch
    Return "?"
EndFunc

; Renvoie le nombre de slots de parametre editables pour un type donne.
Func CutsceneEditor_GetParamSlotCount($iType)
    Switch $iType
        Case $TCS_END
            Return 0
        Case $TCS_WAIT, $TCS_HP_DELTA
            Return 1
        Case $TCS_FACE
            Return 2
        Case $TCS_ANIM
            Return 5
        Case $TCS_ANIM_ONCE
            Return 4   ; "anim" + "frame" + "frame_ms" + "flip"
        Case $TCS_MOVE_TO, $TCS_MOVE_REL
            Return 3   ; "point" + "keep_anim" + "speed"
        Case $TCS_CAMERA_JUMP
            Return 1   ; "point" (camera_x + camera_y)
        Case $TCS_CAMERA_TRAVEL
            Return 3   ; "point" + "ms" + "sync"
        Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            Return 5   ; "fn" + "arg1" + "arg2" + "keep_anim" + "speed"
        Case $TCS_TELEPORT
            Return 1   ; "point" (x+y via PLACE_POINT)
        Case $TCS_FLOAT_TEXT
            Return 3   ; "text" + "rgb" + "outline"
        Case $TCS_TAP_TEXT
            Return 7   ; "text" + "rgb" + "node" + "dx" + "dy" + "repeat" + "scatter"
        Case $TCS_SAY
            Return 3
        Case $TCS_SPLASH_SCREEN
            Return 6
        Case $TCS_CHARACTER_SHAKE, $TCS_SCREEN_SHAKE
            Return 4
        Case $TCS_FADE
            Return 2
        Case $TCS_BURST
            Return 2
        Case $TCS_CALL
            Return 5   ; "fn" + 4 args numeriques
        Case $TCS_SET_FLAG
            Return 2   ; "flag" + valeur
        Case $TCS_MOVE_NODE
            Return 4   ; "scene" + "node" + "speed" + "keep_anim"
        Case $TCS_JUMP_NODE
            Return 4   ; "scene" + "node" + "ms" + "arc"
        Case $TCS_BURST_AT
            Return 4   ; "anchor" + "rgb" + "x_or_scene" + "y_or_node"
        Case $TCS_SHOCKWAVE
            Return 3   ; "anchor" + "x_or_scene" + "y_or_node"
        Case $TCS_HOP
            Return 3   ; "height" + "ms" + "sync"
        Case $TCS_SPRITE_OVERRIDE, $TCS_BEHIND_SPRITE
            Return 3   ; "asset" + "offset_x" + "offset_y"
        Case $TCS_SCENE_FADE
            Return 3   ; "direction" + "ms" + "rgb"
        Case $TCS_OVERLAY
            Return 4   ; "position" + "alpha%" + "rgb" + "ms"
        Case $TCS_SOUND
            Return 2   ; "action" (0=sfx/1=pause/2=resume) + "sfx" (chemin)
    EndSwitch
    Return 0
EndFunc

; Renvoie le nom + le mode d'edition + la colonne primaire d'un slot donne.
; Slot 0 = premier parametre du step. Les modifications de TOGGLE sont
; appliquees directement sur la colonne ; les autres modes ouvrent une saisie.
Func CutsceneEditor_GetParamSlot($iType, $iSlot, ByRef $sName, ByRef $iMode, ByRef $iCol)
    $sName = ""
    $iMode = $CE_EDIT_NONE
    $iCol = -1

    Switch $iType
        Case $TCS_WAIT
            If $iSlot = 0 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            EndIf
        Case $TCS_HP_DELTA
            If $iSlot = 0 Then
                $sName = "delta"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            EndIf
        Case $TCS_FACE
            If $iSlot = 0 Then
                $sName = "back"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "flip"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 2
            EndIf
        Case $TCS_ANIM
            If $iSlot = 0 Then
                $sName = "anim"
                $iMode = $CE_EDIT_PICK_ANIM
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "frame"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "frame_ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "sync"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 4
            ElseIf $iSlot = 4 Then
                $sName = "flip"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 5
            EndIf
        Case $TCS_ANIM_ONCE
            If $iSlot = 0 Then
                $sName = "anim"
                $iMode = $CE_EDIT_PICK_ANIM
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "frame"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "frame_ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "flip"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 5
            EndIf
        Case $TCS_MOVE_TO, $TCS_MOVE_REL
            If $iSlot = 0 Then
                $sName = "point"
                $iMode = $CE_EDIT_PLACE_POINT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "keep_anim"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 5
            ElseIf $iSlot = 2 Then
                $sName = "speed"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            EndIf
        Case $TCS_CAMERA_JUMP
            If $iSlot = 0 Then
                $sName = "point"
                $iMode = $CE_EDIT_PLACE_POINT
                $iCol = 1
            EndIf
        Case $TCS_CAMERA_TRAVEL
            If $iSlot = 0 Then
                $sName = "point"
                $iMode = $CE_EDIT_PLACE_POINT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 2 Then
                $sName = "sync"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 4
            EndIf
        Case $TCS_TELEPORT
            If $iSlot = 0 Then
                $sName = "point"
                $iMode = $CE_EDIT_PLACE_POINT
                $iCol = 1
            EndIf
        Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            If $iSlot = 0 Then
                $sName = "fn"
                $iMode = $CE_EDIT_TEXT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "arg1"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "arg2"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "keep_anim"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 5
            ElseIf $iSlot = 4 Then
                $sName = "speed"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            EndIf
        Case $TCS_FLOAT_TEXT
            If $iSlot = 0 Then
                $sName = "text"
                $iMode = $CE_EDIT_TEXT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "rgb"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "outline"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            EndIf
        Case $TCS_TAP_TEXT
            If $iSlot = 0 Then
                $sName = "text"
                $iMode = $CE_EDIT_TEXT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "rgb"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "node"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "dx"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            ElseIf $iSlot = 4 Then
                $sName = "dy"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 5
            ElseIf $iSlot = 5 Then
                $sName = "repeat"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 6
            ElseIf $iSlot = 6 Then
                $sName = "scatter"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 7
            EndIf
        Case $TCS_SAY
            If $iSlot = 0 Then
                $sName = "text"
                $iMode = $CE_EDIT_TEXT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "async"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 3
            EndIf
        Case $TCS_SPLASH_SCREEN
            If $iSlot = 0 Then
                $sName = "text"
                $iMode = $CE_EDIT_TEXT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "rgb"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "outline"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            ElseIf $iSlot = 4 Then
                $sName = "edge"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 5
            ElseIf $iSlot = 5 Then
                $sName = "mode"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 6
            EndIf
        Case $TCS_CHARACTER_SHAKE, $TCS_SCREEN_SHAKE
            If $iSlot = 0 Then
                $sName = "delta_x"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "delta_y"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "sync"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 4
            EndIf
        Case $TCS_FADE
            If $iSlot = 0 Then
                $sName = "direction"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            EndIf
        Case $TCS_BURST
            If $iSlot = 0 Then
                $sName = "anchor"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "rgb"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            EndIf
        Case $TCS_CALL
            If $iSlot = 0 Then
                $sName = "fn"
                $iMode = $CE_EDIT_TEXT
                $iCol = 1
            ElseIf $iSlot >= 1 And $iSlot <= 4 Then
                $sName = "arg" & $iSlot
                $iMode = $CE_EDIT_NUMBER
                $iCol = $iSlot + 1
            EndIf
        Case $TCS_SET_FLAG
            If $iSlot = 0 Then
                $sName = "flag"
                $iMode = $CE_EDIT_TEXT
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "value"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 2
            EndIf
        Case $TCS_MOVE_NODE
            If $iSlot = 0 Then
                $sName = "scene"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "node"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "speed"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            ElseIf $iSlot = 3 Then
                $sName = "keep_anim"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 5
            EndIf
        Case $TCS_JUMP_NODE
            If $iSlot = 0 Then
                $sName = "scene"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "node"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "arc"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            EndIf
        Case $TCS_BURST_AT
            If $iSlot = 0 Then
                $sName = "anchor"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "rgb"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "x_or_scene"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "y_or_node"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            EndIf
        Case $TCS_SHOCKWAVE
            If $iSlot = 0 Then
                $sName = "anchor"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "x_or_scene"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "y_or_node"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            EndIf
        Case $TCS_HOP
            If $iSlot = 0 Then
                $sName = "height"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "sync"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 3
            EndIf
        Case $TCS_SPRITE_OVERRIDE, $TCS_BEHIND_SPRITE
            If $iSlot = 0 Then
                $sName = "asset"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "offset_x"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "offset_y"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            EndIf
        Case $TCS_SCENE_FADE
            If $iSlot = 0 Then
                $sName = "direction"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "rgb"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            EndIf
        Case $TCS_OVERLAY
            If $iSlot = 0 Then
                $sName = "position"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "alpha%"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 2
            ElseIf $iSlot = 2 Then
                $sName = "rgb"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 3
            ElseIf $iSlot = 3 Then
                $sName = "ms"
                $iMode = $CE_EDIT_NUMBER
                $iCol = 4
            EndIf
        Case $TCS_SOUND
            If $iSlot = 0 Then
                $sName = "action" ; 0=sfx 1=pause 2=resume
                $iMode = $CE_EDIT_NUMBER
                $iCol = 1
            ElseIf $iSlot = 1 Then
                $sName = "sfx"
                $iMode = $CE_EDIT_TEXT
                $iCol = 2
            EndIf
    EndSwitch
EndFunc

Func CutsceneEditor_ClampParamSlot()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Or $iSel >= UBound($g_aCutsceneEditorSteps) Then
        $g_iCutsceneEditorParamSlot = 0
        Return
    EndIf
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
    Local $iCount = CutsceneEditor_GetParamSlotCount($iType)
    If $iCount <= 0 Then
        $g_iCutsceneEditorParamSlot = 0
        Return
    EndIf
    If $g_iCutsceneEditorParamSlot < 0 Then $g_iCutsceneEditorParamSlot = 0
    If $g_iCutsceneEditorParamSlot >= $iCount Then $g_iCutsceneEditorParamSlot = $iCount - 1
EndFunc

Func CutsceneEditor_GetStepSummary($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aCutsceneEditorSteps) Then Return ""
    Local $iType = Int($g_aCutsceneEditorSteps[$iIndex][0])
    Local $sName = CutsceneEditor_GetTypeName($iType)
    Switch $iType
        Case $TCS_WAIT
            Return $sName & " " & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "ms"
        Case $TCS_FACE
            Return $sName & " back=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " flip=" & Int($g_aCutsceneEditorSteps[$iIndex][2])
        Case $TCS_ANIM
            Local $sFrameMs = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][3]) > 0 Then
                $sFrameMs = " " & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "ms/frame"
            EndIf
            Local $sSync = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][4]) <> 0 Then $sSync = " sync"
            Local $sFlip = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][5]) <> 0 Then $sFlip = " flip"
            Return $sName & " " & CutsceneEditor_GetAnimName(Int($g_aCutsceneEditorSteps[$iIndex][1])) & " f" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & $sFrameMs & $sSync & $sFlip
        Case $TCS_ANIM_ONCE
            Local $sOnceFlip = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][5]) <> 0 Then $sOnceFlip = " flip"
            Return $sName & " " & CutsceneEditor_GetAnimName(Int($g_aCutsceneEditorSteps[$iIndex][1])) & " f" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & " " & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "ms/frame" & $sOnceFlip
        Case $TCS_MOVE_TO
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ")"
        Case $TCS_MOVE_REL
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ")"
        Case $TCS_CAMERA_JUMP
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ")"
        Case $TCS_CAMERA_TRAVEL
            Local $sSync = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][4]) <> 0 Then $sSync = " sync"
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ") " & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "ms" & $sSync
        Case $TCS_TELEPORT
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ")"
        Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            Local $sFn = String($g_aCutsceneEditorSteps[$iIndex][1])
            If $sFn = "" Then $sFn = "<fn>"
            Return $sName & " " & $sFn & "(" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][3]) & ")"
        Case $TCS_FLOAT_TEXT
            Local $sText = String($g_aCutsceneEditorSteps[$iIndex][1])
            Return $sName & " '" & $sText & "'"
        Case $TCS_TAP_TEXT
            Local $sText = String($g_aCutsceneEditorSteps[$iIndex][1])
            Return $sName & " '" & $sText & "' n" & Int($g_aCutsceneEditorSteps[$iIndex][3]) & " x" & Int($g_aCutsceneEditorSteps[$iIndex][6]) & " sc" & Int($g_aCutsceneEditorSteps[$iIndex][7])
        Case $TCS_SAY
            Local $sText = String($g_aCutsceneEditorSteps[$iIndex][1])
            Local $sSuffix = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][3]) <> 0 Then $sSuffix = " async"
            Return $sName & " '" & $sText & "' " & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "ms" & $sSuffix
        Case $TCS_SPLASH_SCREEN
            Local $sText = String($g_aCutsceneEditorSteps[$iIndex][1])
            Local $sEdge = CutsceneEditor_FormatSplashEdge(Int($g_aCutsceneEditorSteps[$iIndex][5]))
            Local $sMode = CutsceneEditor_FormatSplashMode(Int($g_aCutsceneEditorSteps[$iIndex][6]))
            Local $sExtra = ""
            If $sEdge <> "NONE" Then $sExtra = " " & $sEdge & "/" & $sMode
            Return $sName & " '" & $sText & "' " & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "ms" & $sExtra
        Case $TCS_CHARACTER_SHAKE, $TCS_SCREEN_SHAKE
            Local $sSync = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][4]) <> 0 Then $sSync = " sync"
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ") " & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "ms" & $sSync
        Case $TCS_FADE
            Local $sDir = "out"
            If Int($g_aCutsceneEditorSteps[$iIndex][1]) <> 0 Then $sDir = "in"
            Return $sName & " " & $sDir & " " & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "ms"
        Case $TCS_BURST
            Return $sName & " a=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " 0x" & Hex(Int($g_aCutsceneEditorSteps[$iIndex][2]), 6)
        Case $TCS_HP_DELTA
            Return $sName & " " & Int($g_aCutsceneEditorSteps[$iIndex][1])
        Case $TCS_CALL
            Local $sFn = String($g_aCutsceneEditorSteps[$iIndex][1])
            If $sFn = "" Then $sFn = "<fn>"
            Return $sName & " " & $sFn & "(" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][4]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][5]) & ")"
        Case $TCS_SET_FLAG
            Local $sFlag = String($g_aCutsceneEditorSteps[$iIndex][1])
            If $sFlag = "" Then $sFlag = "<flag>"
            Return $sName & " " & $sFlag & "=" & Int($g_aCutsceneEditorSteps[$iIndex][2])
        Case $TCS_MOVE_NODE
            Return $sName & " s=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " n=" & Int($g_aCutsceneEditorSteps[$iIndex][2])
        Case $TCS_JUMP_NODE
            Return $sName & " s=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " n=" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & " " & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "ms arc=" & Int($g_aCutsceneEditorSteps[$iIndex][4])
        Case $TCS_BURST_AT
            Return $sName & " a=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " 0x" & Hex(Int($g_aCutsceneEditorSteps[$iIndex][2]), 6) & " (" & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][4]) & ")"
        Case $TCS_SHOCKWAVE
            Return $sName & " a=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " (" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][3]) & ")"
        Case $TCS_HOP
            Local $sSync = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][3]) <> 0 Then $sSync = " sync"
            Return $sName & " h=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " " & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "ms" & $sSync
        Case $TCS_SPRITE_OVERRIDE, $TCS_BEHIND_SPRITE
            Local $iAsset = Int($g_aCutsceneEditorSteps[$iIndex][1])
            If $iAsset = 0 Then Return $sName & " (clear)"
            Return $sName & " #" & $iAsset & " (" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][3]) & ")"
        Case $TCS_SCENE_FADE
            Local $sDir = "out"
            If Int($g_aCutsceneEditorSteps[$iIndex][1]) <> 0 Then $sDir = "in"
            Return $sName & " " & $sDir & " " & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "ms 0x" & Hex(Int($g_aCutsceneEditorSteps[$iIndex][3]), 6)
        Case $TCS_OVERLAY
            Local $sPos = "sous HUD"
            If Int($g_aCutsceneEditorSteps[$iIndex][1]) <> 0 Then $sPos = "sur HUD"
            Return $sName & " " & $sPos & " a=" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "% 0x" & Hex(Int($g_aCutsceneEditorSteps[$iIndex][3]), 6) & " " & Int($g_aCutsceneEditorSteps[$iIndex][4]) & "ms"
        Case $TCS_SOUND
            Local $iSoundAction = Int($g_aCutsceneEditorSteps[$iIndex][1])
            If $iSoundAction = $TCS_SOUND_MUSIC_PAUSE Then Return $sName & " music pause"
            If $iSoundAction = $TCS_SOUND_MUSIC_RESUME Then Return $sName & " music resume"
            Return $sName & " sfx '" & String($g_aCutsceneEditorSteps[$iIndex][2]) & "'"
    EndSwitch
    Return $sName
EndFunc

Func CutsceneEditor_GetModeName()
    Switch $g_iCutsceneEditorMode
        Case $CE_MODE_NAVIGATE
            Return "NAVIGATE"
        Case $CE_MODE_PLACE_POINT
            Return "PLACE POINT"
        Case $CE_MODE_PICK_ANIM
            Return "PICK ANIM #" & $g_iCutsceneEditorAnimPreview
        Case $CE_MODE_EDIT_TEXT
            Return "EDIT TEXT"
        Case $CE_MODE_EDIT_NUMBER
            Return "EDIT NUM #" & $g_iCutsceneEditorNumberCol
        Case $CE_MODE_PREVIEW
            Return "PREVIEW"
    EndSwitch
    Return ""
EndFunc

;--- Preview ---------------------------------------------------------------

Func CutsceneEditor_StartPreview()
    If UBound($g_aCutsceneEditorSteps) = 0 Then Return
    $g_iCutsceneEditorMode = $CE_MODE_PREVIEW
    TeacherCutscene_Start($g_aCutsceneEditorSteps, "CutsceneEditor_OnPreviewEnd")
EndFunc

Func CutsceneEditor_OnPreviewEnd()
    If $g_bCutsceneEditorEnabled Then
        $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
    EndIf
EndFunc

;--- Export ----------------------------------------------------------------

Func CutsceneEditor_FormatTypeConst($iType)
    Switch $iType
        Case $TCS_END
            Return "$TCS_END"
        Case $TCS_WAIT
            Return "$TCS_WAIT"
        Case $TCS_FACE
            Return "$TCS_FACE"
        Case $TCS_ANIM
            Return "$TCS_ANIM"
        Case $TCS_ANIM_ONCE
            Return "$TCS_ANIM_ONCE"
        Case $TCS_MOVE_TO
            Return "$TCS_MOVE_TO"
        Case $TCS_MOVE_REL
            Return "$TCS_MOVE_REL"
        Case $TCS_MOVE_RESOLVED
            Return "$TCS_MOVE_RESOLVED"
        Case $TCS_MOVE_PATH
            Return "$TCS_MOVE_PATH"
        Case $TCS_TELEPORT
            Return "$TCS_TELEPORT"
        Case $TCS_FLOAT_TEXT
            Return "$TCS_FLOAT_TEXT"
        Case $TCS_TAP_TEXT
            Return "$TCS_TAP_TEXT"
        Case $TCS_SAY
            Return "$TCS_SAY"
        Case $TCS_SPLASH_SCREEN
            Return "$TCS_SPLASH_SCREEN"
        Case $TCS_CHARACTER_SHAKE
            Return "$TCS_CHARACTER_SHAKE"
        Case $TCS_SCREEN_SHAKE
            Return "$TCS_SCREEN_SHAKE"
        Case $TCS_FADE
            Return "$TCS_FADE"
        Case $TCS_BURST
            Return "$TCS_BURST"
        Case $TCS_HP_DELTA
            Return "$TCS_HP_DELTA"
        Case $TCS_CALL
            Return "$TCS_CALL"
        Case $TCS_SET_FLAG
            Return "$TCS_SET_FLAG"
        Case $TCS_MOVE_NODE
            Return "$TCS_MOVE_NODE"
        Case $TCS_JUMP_NODE
            Return "$TCS_JUMP_NODE"
        Case $TCS_BEHIND_SPRITE
            Return "$TCS_BEHIND_SPRITE"
        Case $TCS_BURST_AT
            Return "$TCS_BURST_AT"
        Case $TCS_SHOCKWAVE
            Return "$TCS_SHOCKWAVE"
        Case $TCS_HOP
            Return "$TCS_HOP"
        Case $TCS_SPRITE_OVERRIDE
            Return "$TCS_SPRITE_OVERRIDE"
        Case $TCS_SCENE_FADE
            Return "$TCS_SCENE_FADE"
        Case $TCS_OVERLAY
            Return "$TCS_OVERLAY"
        Case $TCS_CAMERA_JUMP
            Return "$TCS_CAMERA_JUMP"
        Case $TCS_CAMERA_TRAVEL
            Return "$TCS_CAMERA_TRAVEL"
    EndSwitch
    Return String($iType)
EndFunc

Func CutsceneEditor_FormatAnimConst($iAnim)
    Local $iIdx = CutsceneEditor_FindAnimChoiceIndex($iAnim)
    If $iIdx < 0 Then Return String($iAnim)
    Local $aChoices
    CutsceneEditor_GetAnimChoices($aChoices)
    Return "$JAMES_ANIM_" & String($aChoices[$iIdx][1])
EndFunc

Func CutsceneEditor_FormatStringLiteral($sText)
    Local $sEscaped = StringReplace($sText, '"', '""')
    Return '"' & $sEscaped & '"'
EndFunc

Func CutsceneEditor_FormatSplashEdge($iEdge)
    Switch $iEdge
        Case $TCS_SPLASH_EDGE_LEFT
            Return "LEFT"
        Case $TCS_SPLASH_EDGE_RIGHT
            Return "RIGHT"
        Case $TCS_SPLASH_EDGE_TOP
            Return "TOP"
        Case $TCS_SPLASH_EDGE_BOTTOM
            Return "BOTTOM"
    EndSwitch
    Return "NONE"
EndFunc

Func CutsceneEditor_FormatSplashMode($iMode)
    If $iMode = $TCS_SPLASH_MODE_EDGE Then Return "EDGE"
    Return "CENTER"
EndFunc

Func CutsceneEditor_FormatSplashEdgeConst($iEdge)
    Switch $iEdge
        Case $TCS_SPLASH_EDGE_LEFT
            Return "$TCS_SPLASH_EDGE_LEFT"
        Case $TCS_SPLASH_EDGE_RIGHT
            Return "$TCS_SPLASH_EDGE_RIGHT"
        Case $TCS_SPLASH_EDGE_TOP
            Return "$TCS_SPLASH_EDGE_TOP"
        Case $TCS_SPLASH_EDGE_BOTTOM
            Return "$TCS_SPLASH_EDGE_BOTTOM"
    EndSwitch
    Return "$TCS_SPLASH_EDGE_NONE"
EndFunc

Func CutsceneEditor_FormatSplashModeConst($iMode)
    If $iMode = $TCS_SPLASH_MODE_EDGE Then Return "$TCS_SPLASH_MODE_EDGE"
    Return "$TCS_SPLASH_MODE_CENTER"
EndFunc

Func CutsceneEditor_FormatColumnValue($iIndex, $iCol)
    Local $iType = Int($g_aCutsceneEditorSteps[$iIndex][0])
    Local $vRaw = $g_aCutsceneEditorSteps[$iIndex][$iCol]

    Switch $iType
        Case $TCS_ANIM
            If $iCol = 1 Then Return CutsceneEditor_FormatAnimConst(Int($vRaw))
        Case $TCS_FLOAT_TEXT
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
            If $iCol = 2 Then Return "0x" & Hex(Int($vRaw), 8)
            If $iCol = 3 Then Return "0x" & Hex(Int($vRaw), 8)
        Case $TCS_TAP_TEXT
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
            If $iCol = 2 Then Return "0x" & Hex(Int($vRaw), 6)
        Case $TCS_SAY
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
        Case $TCS_SPLASH_SCREEN
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
            If $iCol = 3 Then Return "0x" & Hex(Int($vRaw), 8)
            If $iCol = 4 Then Return "0x" & Hex(Int($vRaw), 8)
            If $iCol = 5 Then Return CutsceneEditor_FormatSplashEdgeConst(Int($vRaw))
            If $iCol = 6 Then Return CutsceneEditor_FormatSplashModeConst(Int($vRaw))
        Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
        Case $TCS_BURST
            If $iCol = 2 Then Return "0x" & Hex(Int($vRaw), 8)
        Case $TCS_BURST_AT
            If $iCol = 2 Then Return "0x" & Hex(Int($vRaw), 8)
        Case $TCS_CALL
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
        Case $TCS_SET_FLAG
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
        Case $TCS_SCENE_FADE
            If $iCol = 3 Then Return "0x" & Hex(Int($vRaw), 6)
    EndSwitch
    Return String(Int($vRaw))
EndFunc

Func CutsceneEditor_BuildExportString()
    Local $iCount = UBound($g_aCutsceneEditorSteps)
    If $iCount = 0 Then Return ""

    Local $sOut = "Local $aSteps[" & $iCount & "][$TCS_COLS] = [ _" & @CRLF
    For $i = 0 To $iCount - 1
        Local $sLine = "    ["
        $sLine &= CutsceneEditor_FormatTypeConst(Int($g_aCutsceneEditorSteps[$i][0]))
        For $j = 1 To $TCS_COLS - 1
            $sLine &= ", " & CutsceneEditor_FormatColumnValue($i, $j)
        Next
        $sLine &= "]"
        If $i < $iCount - 1 Then
            $sLine &= ", _"
        Else
            $sLine &= " _"
        EndIf
        $sOut &= $sLine & @CRLF
    Next
    $sOut &= "]" & @CRLF
    Return $sOut
EndFunc

Func CutsceneEditor_DoExport()
    Local $sOut = CutsceneEditor_BuildExportString()
    If $sOut = "" Then
        $g_sCutsceneEditorStatus = "rien a exporter"
        Return
    EndIf

    ClipPut($sOut)

    Local $hFile = FileOpen($CE_EXPORT_PATH, 2 + 8)  ; ecrasement + cree dir
    If $hFile <> -1 Then
        FileWrite($hFile, $sOut)
        FileClose($hFile)
        $g_sCutsceneEditorStatus = "exporte (clip + " & $CE_EXPORT_PATH & ")"
    Else
        $g_sCutsceneEditorStatus = "exporte (clip seulement)"
    EndIf
EndFunc

;--- Saisie texte / nombre -------------------------------------------------

Func CutsceneEditor_BeginEditText($sTarget)
    $g_iCutsceneEditorMode = $CE_MODE_EDIT_TEXT
    $g_sCutsceneEditorTextTarget = $sTarget
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Then
        EditorCommon_BeginTextEdit("")
        Return
    EndIf
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
    Local $iCol = 1
    If $sTarget = "text" And $iType = $TCS_FLOAT_TEXT Then $iCol = 1
    If $sTarget = "fn" And ($iType = $TCS_MOVE_RESOLVED Or $iType = $TCS_MOVE_PATH) Then $iCol = 1
    EditorCommon_BeginTextEdit(String($g_aCutsceneEditorSteps[$iSel][$iCol]))
EndFunc

Func CutsceneEditor_CommitEditText()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel >= 0 Then
        $g_aCutsceneEditorSteps[$iSel][1] = EditorCommon_GetTextBuffer()
    EndIf
    EditorCommon_BeginTextEdit("")
    $g_sCutsceneEditorTextTarget = ""
    $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
EndFunc

Func CutsceneEditor_BeginEditNumber($iCol, $bHex = False)
    $g_iCutsceneEditorMode = $CE_MODE_EDIT_NUMBER
    $g_iCutsceneEditorNumberCol = $iCol

    Local $iInitial = 0
    If $bHex Then
        Local $iSel = $g_iCutsceneEditorSelected
        If $iSel >= 0 Then $iInitial = Int($g_aCutsceneEditorSteps[$iSel][$iCol])
    EndIf
    EditorCommon_BeginNumberEdit($iInitial, $bHex)
EndFunc

Func CutsceneEditor_CommitEditNumber()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel >= 0 And $g_iCutsceneEditorNumberCol >= 1 Then
        $g_aCutsceneEditorSteps[$iSel][$g_iCutsceneEditorNumberCol] = EditorCommon_GetNumberValue()
    EndIf
    EditorCommon_BeginNumberEdit(0, False)
    $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
EndFunc

;--- Anim picker -----------------------------------------------------------

Func CutsceneEditor_BeginPickAnim()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Then Return
    If Int($g_aCutsceneEditorSteps[$iSel][0]) <> $TCS_ANIM Then Return

    $g_iCutsceneEditorMode = $CE_MODE_PICK_ANIM
    Local $iIdx = CutsceneEditor_FindAnimChoiceIndex(Int($g_aCutsceneEditorSteps[$iSel][1]))
    If $iIdx < 0 Then $iIdx = 0
    $g_iCutsceneEditorAnimPreview = $iIdx
    CutsceneEditor_ApplyAnimPreview()
EndFunc

Func CutsceneEditor_CycleAnimPreview($iDelta)
    Local $aChoices
    CutsceneEditor_GetAnimChoices($aChoices)
    Local $iN = UBound($aChoices)
    If $iN = 0 Then Return
    $g_iCutsceneEditorAnimPreview = Mod($g_iCutsceneEditorAnimPreview + $iDelta + $iN, $iN)
    CutsceneEditor_ApplyAnimPreview()
EndFunc

Func CutsceneEditor_ApplyAnimPreview()
    If $g_iCutsceneEditorAnimPreview < 0 Then Return
    Local $aChoices
    CutsceneEditor_GetAnimChoices($aChoices)
    Local $iN = UBound($aChoices)
    If $iN = 0 Or $g_iCutsceneEditorAnimPreview >= $iN Then Return
    Local $iAnim = Int($aChoices[$g_iCutsceneEditorAnimPreview][0])
    Teacher_SetAnimation($iAnim)
EndFunc

Func CutsceneEditor_CommitPickAnim()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel >= 0 And $g_iCutsceneEditorAnimPreview >= 0 Then
        Local $aChoices
        CutsceneEditor_GetAnimChoices($aChoices)
        $g_aCutsceneEditorSteps[$iSel][1] = Int($aChoices[$g_iCutsceneEditorAnimPreview][0])
    EndIf
    $g_iCutsceneEditorAnimPreview = -1
    $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
EndFunc

;--- Place point souris ----------------------------------------------------

Func CutsceneEditor_BeginPlacePoint()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Then Return
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
    If $iType <> $TCS_MOVE_TO And $iType <> $TCS_MOVE_REL And $iType <> $TCS_TELEPORT Then Return
    $g_iCutsceneEditorMode = $CE_MODE_PLACE_POINT

    ; Warp souris a la position courante du point pour eviter de traverser
    ; l'ecran a la main quand on veut juste l'ajuster.
    Local $iWX = 0
    Local $iWY = 0
    Switch $iType
        Case $TCS_MOVE_TO, $TCS_TELEPORT, $TCS_CAMERA_JUMP, $TCS_CAMERA_TRAVEL
            $iWX = Int($g_aCutsceneEditorSteps[$iSel][1])
            $iWY = Int($g_aCutsceneEditorSteps[$iSel][2])
        Case $TCS_MOVE_REL
            $iWX = Int($g_tScene[$SCENE_PROF_X]) + Int($g_aCutsceneEditorSteps[$iSel][1])
            $iWY = Int($g_tScene[$SCENE_PROF_Y]) + Int($g_aCutsceneEditorSteps[$iSel][2])
    EndSwitch
    If $iWX <> 0 Or $iWY <> 0 Then
        EditorCommon_WarpCursorToWorldPoint($iWX, $iWY)
    EndIf
EndFunc

Func CutsceneEditor_CommitPlacePoint($iWorldX, $iWorldY)
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Then Return
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
    Switch $iType
        Case $TCS_MOVE_TO, $TCS_TELEPORT, $TCS_CAMERA_JUMP, $TCS_CAMERA_TRAVEL
            $g_aCutsceneEditorSteps[$iSel][1] = $iWorldX
            $g_aCutsceneEditorSteps[$iSel][2] = $iWorldY
        Case $TCS_MOVE_REL
            $g_aCutsceneEditorSteps[$iSel][1] = $iWorldX - Int($g_tScene[$SCENE_PROF_X])
            $g_aCutsceneEditorSteps[$iSel][2] = $iWorldY - Int($g_tScene[$SCENE_PROF_Y])
    EndSwitch
    $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
EndFunc

;--- Cycles divers ---------------------------------------------------------

Func CutsceneEditor_CycleFace($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aCutsceneEditorSteps) Then Return
    If Int($g_aCutsceneEditorSteps[$iIndex][0]) <> $TCS_FACE Then Return
    Local $iCombo = (Int($g_aCutsceneEditorSteps[$iIndex][1]) * 2) + Int($g_aCutsceneEditorSteps[$iIndex][2])
    $iCombo = Mod($iCombo + 1, 4)
    Local $iFaceBack = 0
    Local $iFlipX = 0
    If BitAND($iCombo, 2) <> 0 Then $iFaceBack = 1
    If BitAND($iCombo, 1) <> 0 Then $iFlipX = 1
    $g_aCutsceneEditorSteps[$iIndex][1] = $iFaceBack
    $g_aCutsceneEditorSteps[$iIndex][2] = $iFlipX
EndFunc

Func CutsceneEditor_CycleBurstAnchor($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aCutsceneEditorSteps) Then Return
    If Int($g_aCutsceneEditorSteps[$iIndex][0]) <> $TCS_BURST Then Return
    $g_aCutsceneEditorSteps[$iIndex][1] = Mod(Int($g_aCutsceneEditorSteps[$iIndex][1]) + 1, 2)
EndFunc

; Lance l'edition du parametre courant selon son mode.
Func CutsceneEditor_BeginEditCurrentParam()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Or $iSel >= UBound($g_aCutsceneEditorSteps) Then Return
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])

    Local $sName = ""
    Local $iMode = $CE_EDIT_NONE
    Local $iCol = -1
    CutsceneEditor_GetParamSlot($iType, $g_iCutsceneEditorParamSlot, $sName, $iMode, $iCol)

    Switch $iMode
        Case $CE_EDIT_NUMBER
            CutsceneEditor_BeginEditNumber($iCol, ($sName = "rgb" Or $sName = "outline"))
        Case $CE_EDIT_TEXT
            ; Differencie le sens "fn" / "text" pour l'affichage de saisie.
            If $iType = $TCS_FLOAT_TEXT Or $iType = $TCS_TAP_TEXT Or $iType = $TCS_SAY Or $iType = $TCS_SPLASH_SCREEN Then
                CutsceneEditor_BeginEditText("text")
            Else
                CutsceneEditor_BeginEditText("fn")
            EndIf
        Case $CE_EDIT_PICK_ANIM
            CutsceneEditor_BeginPickAnim()
        Case $CE_EDIT_PLACE_POINT
            CutsceneEditor_BeginPlacePoint()
        Case $CE_EDIT_TOGGLE
            ; Toggle direct (cycle 0/1, sauf cas particuliers : FACE 4 etats,
            ; BURST_AT anchor 4 etats, SHOCKWAVE anchor 3 etats).
            If $iType = $TCS_FACE Then
                CutsceneEditor_CycleFace($iSel)
            ElseIf $iType = $TCS_BURST_AT And $iCol = 1 Then
                $g_aCutsceneEditorSteps[$iSel][$iCol] = Mod(Int($g_aCutsceneEditorSteps[$iSel][$iCol]) + 1, 4)
            ElseIf $iType = $TCS_SHOCKWAVE And $iCol = 1 Then
                $g_aCutsceneEditorSteps[$iSel][$iCol] = Mod(Int($g_aCutsceneEditorSteps[$iSel][$iCol]) + 1, 3)
            ElseIf $iType = $TCS_SPLASH_SCREEN And $iCol = 5 Then
                ; edge : NONE / LEFT / RIGHT / TOP / BOTTOM (5 etats)
                $g_aCutsceneEditorSteps[$iSel][$iCol] = Mod(Int($g_aCutsceneEditorSteps[$iSel][$iCol]) + 1, 5)
            Else
                $g_aCutsceneEditorSteps[$iSel][$iCol] = Mod(Int($g_aCutsceneEditorSteps[$iSel][$iCol]) + 1, 2)
            EndIf
    EndSwitch
EndFunc

;--- Input keyboard --------------------------------------------------------

Func CutsceneEditor_HandleKeyboard()
    Local $bF7 = Input_IsKeyDown(0x76)
    Local $bF7Edge = ($bF7 And Not $g_bCEKeyF7Down)
    $g_bCEKeyF7Down = $bF7
    If $bF7Edge Then
        CutsceneEditor_Toggle()
        Return $g_bCutsceneEditorEnabled
    EndIf

    If Not $g_bCutsceneEditorEnabled Then Return False

    Local $bH = Input_IsKeyDown(0x48)
    If $bH And Not $g_bCEKeyHDown Then
        $g_bCutsceneEditorHelpVisible = Not $g_bCutsceneEditorHelpVisible
    EndIf
    $g_bCEKeyHDown = $bH

    ; Touche d'annulation : ² (VK_OEM_8 sur AZERTY FR, au-dessus de Tab).
    Local $bEscEdge = EditorCommon_DetectEscEdge()

    Local $iStatus = $EDITOR_INPUT_IN_PROGRESS
    Switch $g_iCutsceneEditorMode
        Case $CE_MODE_EDIT_TEXT
            $iStatus = EditorCommon_HandleTextInput($bEscEdge)
            If $iStatus = $EDITOR_INPUT_COMMITTED Then
                CutsceneEditor_CommitEditText()
            ElseIf $iStatus = $EDITOR_INPUT_CANCELLED Then
                $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
            EndIf
            Return True
        Case $CE_MODE_EDIT_NUMBER
            $iStatus = EditorCommon_HandleNumberInput($bEscEdge)
            If $iStatus = $EDITOR_INPUT_COMMITTED Then
                CutsceneEditor_CommitEditNumber()
            ElseIf $iStatus = $EDITOR_INPUT_CANCELLED Then
                $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
            EndIf
            Return True
        Case $CE_MODE_PICK_ANIM
            CutsceneEditor_HandlePickAnimInput($bEscEdge)
            Return True
        Case $CE_MODE_PREVIEW
            If $bEscEdge Then
                TeacherCutscene_Stop()
                $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
            EndIf
            Return True
    EndSwitch

    ; Mode NAVIGATE ou PLACE_POINT
    If $bEscEdge And $g_iCutsceneEditorMode = $CE_MODE_PLACE_POINT Then
        $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
    EndIf

    Local $iCount = UBound($g_aCutsceneEditorSteps)

    Local $bUp = Input_IsKeyDown(0x26)
    If $bUp And Not $g_bCEKeyUpDown And $iCount > 0 Then
        $g_iCutsceneEditorSelected -= 1
        If $g_iCutsceneEditorSelected < 0 Then $g_iCutsceneEditorSelected = $iCount - 1
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyUpDown = $bUp

    Local $bDown = Input_IsKeyDown(0x28)
    If $bDown And Not $g_bCEKeyDownDown And $iCount > 0 Then
        $g_iCutsceneEditorSelected += 1
        If $g_iCutsceneEditorSelected >= $iCount Then $g_iCutsceneEditorSelected = 0
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyDownDown = $bDown

    Local $bLeft = Input_IsKeyDown(0x25)
    If $bLeft And Not $g_bCEKeyLeftDown And $g_iCutsceneEditorSelected >= 0 Then
        $g_iCutsceneEditorParamSlot -= 1
        CutsceneEditor_ClampParamSlot()
    EndIf
    $g_bCEKeyLeftDown = $bLeft

    Local $bRight = Input_IsKeyDown(0x27)
    If $bRight And Not $g_bCEKeyRightDown And $g_iCutsceneEditorSelected >= 0 Then
        $g_iCutsceneEditorParamSlot += 1
        CutsceneEditor_ClampParamSlot()
    EndIf
    $g_bCEKeyRightDown = $bRight

    Local $bIns = Input_IsKeyDown(0x2D)
    If $bIns And Not $g_bCEKeyInsertDown Then
        Local $iNew = CutsceneEditor_InsertStepAfter($g_iCutsceneEditorSelected, $TCS_WAIT)
        $g_iCutsceneEditorSelected = $iNew
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyInsertDown = $bIns

    Local $bDel = Input_IsKeyDown(0x2E)
    If $bDel And Not $g_bCEKeyDeleteDown And $g_iCutsceneEditorSelected >= 0 Then
        CutsceneEditor_RemoveStep($g_iCutsceneEditorSelected)
        Local $iNewCount = UBound($g_aCutsceneEditorSteps)
        If $g_iCutsceneEditorSelected >= $iNewCount Then
            $g_iCutsceneEditorSelected = $iNewCount - 1
        EndIf
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyDeleteDown = $bDel

    Local $bTab = Input_IsKeyDown(0x09)
    If $bTab And Not $g_bCEKeyTabDown And $g_iCutsceneEditorSelected >= 0 Then
        CutsceneEditor_CycleStepType($g_iCutsceneEditorSelected, 1)
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyTabDown = $bTab

    Local $bEnter = Input_IsKeyDown(0x0D)
    If $bEnter And Not $g_bEditorKeyEnterDown And $g_iCutsceneEditorSelected >= 0 Then
        CutsceneEditor_BeginEditCurrentParam()
    EndIf
    $g_bEditorKeyEnterDown = $bEnter

    Local $bSpace = Input_IsKeyDown(0x20)
    If $bSpace And Not $g_bCEKeySpaceDown Then
        CutsceneEditor_StartPreview()
    EndIf
    $g_bCEKeySpaceDown = $bSpace

    Local $bPlus = Input_IsKeyDown(0x6B) Or Input_IsKeyDown(0xBB)
    If $bPlus And Not $g_bCEKeyPlusDown Then
        CutsceneEditor_CycleSceneLibrary(1)
    EndIf
    $g_bCEKeyPlusDown = $bPlus

    Local $bMin = Input_IsKeyDown(0x6D) Or Input_IsKeyDown(0xBD)
    If $bMin And Not $g_bEditorKeyMinusDown Then
        CutsceneEditor_CycleSceneLibrary(-1)
    EndIf
    $g_bEditorKeyMinusDown = $bMin

    Local $bF8 = Input_IsKeyDown(0x77)
    If $bF8 And Not $g_bCEKeyExportDown Then
        CutsceneEditor_DoExport()
    EndIf
    $g_bCEKeyExportDown = $bF8

    Return True
EndFunc

Func CutsceneEditor_HandlePickAnimInput($bEscEdge)
    If $bEscEdge Then
        $g_iCutsceneEditorAnimPreview = -1
        $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
        Return
    EndIf

    Local $bEnter = Input_IsKeyDown(0x0D)
    If $bEnter And Not $g_bEditorKeyEnterDown Then
        CutsceneEditor_CommitPickAnim()
        $g_bEditorKeyEnterDown = $bEnter
        Return
    EndIf
    $g_bEditorKeyEnterDown = $bEnter

    Local $bPlus = Input_IsKeyDown(0x6B) Or Input_IsKeyDown(0xBB)
    If $bPlus And Not $g_bCEKeyPlusDown Then
        CutsceneEditor_CycleAnimPreview(1)
    EndIf
    $g_bCEKeyPlusDown = $bPlus

    Local $bMin = Input_IsKeyDown(0x6D) Or Input_IsKeyDown(0xBD)
    If $bMin And Not $g_bEditorKeyMinusDown Then
        CutsceneEditor_CycleAnimPreview(-1)
    EndIf
    $g_bEditorKeyMinusDown = $bMin
EndFunc

;--- Input mouse -----------------------------------------------------------

Func CutsceneEditor_HandleMouse()
    If Not $g_bCutsceneEditorEnabled Then Return False

    ; Met a jour la position souris (Input_Handle a court-circuite son propre update).
    EditorCommon_UpdateMousePosition()

    Local $bLeft = Input_IsKeyDown(0x01)
    Local $bEdge = ($bLeft And Not $g_bCEKeyMouseLeftDown)
    $g_bCEKeyMouseLeftDown = $bLeft

    If Not $bEdge Then Return ($g_iCutsceneEditorMode = $CE_MODE_PLACE_POINT)

    If $g_iCutsceneEditorMode = $CE_MODE_PLACE_POINT Then
        Local $iWX = Render_ScreenToWorldX($g_tEngine[$ENGINE_MOUSE_X])
        Local $iWY = Render_ScreenToWorldY($g_tEngine[$ENGINE_MOUSE_Y])
        CutsceneEditor_CommitPlacePoint($iWX, $iWY)
        Return True
    EndIf

    ; Clic sur la liste des steps : selectionner la ligne survolee.
    Local $iMx = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMy = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iListX = $EDITOR_PANEL_PAD
    Local $iListY = $EDITOR_PANEL_PAD
    Local $iListW = $EDITOR_PANEL_LEFT_W
    Local $iListBottom = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $EDITOR_PANEL_BOTTOM_H - $EDITOR_PANEL_PAD
    If $iMx >= $iListX And $iMx < $iListX + $iListW And $iMy >= $iListY And $iMy < $iListBottom Then
        Local $iLine = Int(($iMy - $iListY - 12) / $EDITOR_LIST_LINE_H)
        If $iLine >= 0 And $iLine < UBound($g_aCutsceneEditorSteps) Then
            $g_iCutsceneEditorSelected = $iLine
        EndIf
    EndIf
    Return True
EndFunc

;--- Render overlay --------------------------------------------------------

Func CutsceneEditor_Render($hGraphics)
    If Not $g_bCutsceneEditorEnabled Or $hGraphics = 0 Then Return
    If $g_iCutsceneEditorMode = $CE_MODE_PREVIEW Then
        ; Pendant la preview, overlay minimal pour ne pas masquer la scene.
        CutsceneEditor_DrawBadge($hGraphics)
        Return
    EndIf
    If $g_iCutsceneEditorMode = $CE_MODE_PLACE_POINT Then
        ; Place point : on cache les panneaux de l'editeur pour laisser
        ; voir la scene en entier. Seuls le marqueur de point existant,
        ; le crosshair et le badge restent.
        CutsceneEditor_DrawWorldMarkers($hGraphics)
        CutsceneEditor_DrawBadge($hGraphics)
        CutsceneEditor_DrawCrosshairIfPlacing($hGraphics)
        Return
    EndIf

    CutsceneEditor_DrawWorldMarkers($hGraphics)
    CutsceneEditor_DrawListPanel($hGraphics)
    CutsceneEditor_DrawEditorPanel($hGraphics)
    If $g_bCutsceneEditorHelpVisible Then
        CutsceneEditor_DrawHelpPanel($hGraphics)
    EndIf
    CutsceneEditor_DrawBadge($hGraphics)
    CutsceneEditor_DrawCrosshairIfPlacing($hGraphics)
EndFunc

Func CutsceneEditor_DrawListPanel($hGraphics)
    Local $iX = $EDITOR_PANEL_PAD
    Local $iY = $EDITOR_PANEL_PAD
    Local $iW = $EDITOR_PANEL_LEFT_W
    Local $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $EDITOR_PANEL_BOTTOM_H - ($EDITOR_PANEL_PAD * 2)

    EditorCommon_FillRect($hGraphics, $iX, $iY, $iW, $iH, $EDITOR_BG_COLOR)
    EditorCommon_DrawText($hGraphics, "STEPS (" & UBound($g_aCutsceneEditorSteps) & ")", $iX + 4, $iY + 2)

    Local $iLineY = $iY + 14
    Local $iCount = UBound($g_aCutsceneEditorSteps)
    For $i = 0 To $iCount - 1
        If $iLineY + $EDITOR_LIST_LINE_H > $iY + $iH Then ExitLoop
        If $i = $g_iCutsceneEditorSelected Then
            EditorCommon_FillRect($hGraphics, $iX + 1, $iLineY + 3, $iW - 2, $EDITOR_LIST_LINE_H, $EDITOR_HIGHLIGHT_COLOR)
        EndIf
        Local $sLine = "[" & $i & "] " & CutsceneEditor_GetStepSummary($i)
        EditorCommon_DrawText($hGraphics, $sLine, $iX + 3, $iLineY)
        $iLineY += $EDITOR_LIST_LINE_H
    Next
EndFunc

Func CutsceneEditor_DrawEditorPanel($hGraphics)
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iX = $EDITOR_PANEL_PAD
    Local $iY = $iLogicalH - $EDITOR_PANEL_BOTTOM_H - $EDITOR_PANEL_PAD
    Local $iW = $iLogicalW - ($EDITOR_PANEL_PAD * 2)
    Local $iH = $EDITOR_PANEL_BOTTOM_H

    EditorCommon_FillRect($hGraphics, $iX, $iY, $iW, $iH, $EDITOR_BG_COLOR)

    Local $iSel = $g_iCutsceneEditorSelected
    Local $iCount = UBound($g_aCutsceneEditorSteps)
    Local $sHeader = "step " & $iSel+1 & "/" & $iCount
    If $iSel < 0 Or $iSel >= $iCount Then
        $sHeader = "aucun step (Insert pour ajouter)"
    EndIf
    EditorCommon_DrawText($hGraphics, $sHeader, $iX + 4, $iY + 2)

    If $iSel >= 0 And $iSel < $iCount Then
        Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
        EditorCommon_DrawText($hGraphics, "type : " & CutsceneEditor_GetTypeName($iType) & " (Tab pour cycler)", $iX + 4, $iY + 14)

        ; Liste horizontale des slots de parametres avec highlight du courant.
        Local $iSlotCount = CutsceneEditor_GetParamSlotCount($iType)
        Local $iSlotX = $iX + 4
        Local $iSlotY = $iY + 28
        For $iSlot = 0 To $iSlotCount - 1
            Local $sName = ""
            Local $iMode = $CE_EDIT_NONE
            Local $iCol = -1
            CutsceneEditor_GetParamSlot($iType, $iSlot, $sName, $iMode, $iCol)

            Local $sValue = ""
            If $iMode = $CE_EDIT_PLACE_POINT Then
                $sValue = "(" & Int($g_aCutsceneEditorSteps[$iSel][1]) & "," & Int($g_aCutsceneEditorSteps[$iSel][2]) & ")"
            ElseIf $iCol >= 1 Then
                $sValue = CutsceneEditor_FormatColumnValue($iSel, $iCol)
            EndIf
            Local $sLabel = $sName & "=" & $sValue
            Local $aMeasure = Render_MeasureSmallText($hGraphics, $sLabel, 1)
            Local $iLabelW = 80
            If IsArray($aMeasure) Then $iLabelW = Int($aMeasure[0]) + 6

            If $iSlot = $g_iCutsceneEditorParamSlot Then
                EditorCommon_FillRect($hGraphics, $iSlotX - 2, $iSlotY + 3, $iLabelW, 13, $EDITOR_HIGHLIGHT_COLOR)
            EndIf
            EditorCommon_DrawText($hGraphics, $sLabel, $iSlotX, $iSlotY)
            $iSlotX += $iLabelW + 6
        Next
    EndIf

    If $g_iCutsceneEditorMode = $CE_MODE_EDIT_TEXT Then
        EditorCommon_DrawText($hGraphics, "saisie [" & $g_sCutsceneEditorTextTarget & "] : " & EditorCommon_GetTextBuffer() & "_", $iX + 4, $iY + 42, $EDITOR_BADGE_COLOR)
        EditorCommon_DrawText($hGraphics, "Enter valide, ² annule, Backspace efface", $iX + 4, $iY + 54, $EDITOR_TEXT_DIM_COLOR)
    ElseIf $g_iCutsceneEditorMode = $CE_MODE_EDIT_NUMBER Then
        Local $sLabel = "saisie [col " & $g_iCutsceneEditorNumberCol & "]"
        If EditorCommon_GetNumberIsHex() Then $sLabel &= " (hex)"
        EditorCommon_DrawText($hGraphics, $sLabel & " : " & EditorCommon_GetNumberDisplay() & "_", $iX + 4, $iY + 42, $EDITOR_BADGE_COLOR)
        If EditorCommon_GetNumberIsHex() Then
            EditorCommon_DrawText($hGraphics, "Enter valide, ² annule, 0-9 / a-f / x autorises", $iX + 4, $iY + 54, $EDITOR_TEXT_DIM_COLOR)
        Else
            EditorCommon_DrawText($hGraphics, "Enter valide, ² annule, - inverse signe", $iX + 4, $iY + 54, $EDITOR_TEXT_DIM_COLOR)
        EndIf
    ElseIf $g_iCutsceneEditorMode = $CE_MODE_PICK_ANIM Then
        Local $aChoices
        CutsceneEditor_GetAnimChoices($aChoices)
        If $g_iCutsceneEditorAnimPreview >= 0 And $g_iCutsceneEditorAnimPreview < UBound($aChoices) Then
            EditorCommon_DrawText($hGraphics, "anim : " & String($aChoices[$g_iCutsceneEditorAnimPreview][1]) & " (#" & Int($aChoices[$g_iCutsceneEditorAnimPreview][0]) & ")", $iX + 4, $iY + 42, $EDITOR_BADGE_COLOR)
        EndIf
        EditorCommon_DrawText($hGraphics, "+/- cycle, Enter valide, ² annule", $iX + 4, $iY + 54, $EDITOR_TEXT_DIM_COLOR)
    ElseIf $g_iCutsceneEditorMode = $CE_MODE_PLACE_POINT Then
        EditorCommon_DrawText($hGraphics, "clic dans la scene pour poser le point", $iX + 4, $iY + 42, $EDITOR_BADGE_COLOR)
    Else
        If $g_sCutsceneEditorStatus <> "" Then
            EditorCommon_DrawText($hGraphics, $g_sCutsceneEditorStatus, $iX + 4, $iY + 54, $EDITOR_BADGE_COLOR)
        EndIf
    EndIf
EndFunc

Func CutsceneEditor_DrawHelpPanel($hGraphics)
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iX = $iLogicalW - $EDITOR_PANEL_RIGHT_W - $EDITOR_PANEL_PAD
    Local $iY = $EDITOR_PANEL_PAD
    Local $iW = $EDITOR_PANEL_RIGHT_W

    Local $aRows[13][2] = [ _
            ["F7",          "toggle editeur"], _
            ["H",           "toggle aide"], _
            ["Up/Down",     "selection step"], _
            ["Left/Right",  "selection param"], _
            ["Enter",       "editer / cycler"], _
            ["Insert",      "ajouter step"], _
            ["Suppr",       "retirer step"], _
            ["Tab",         "cycler type"], _
            ["Espace",      "preview"], _
            ["+ / -",       "charger autre cine scene"], _
            ["²",           "annuler mode"], _
            ["F8",          "export Au3"], _
            ["",            "Saisie : 0-9, A-Z, Bksp, -"] _
    ]

    Local $iH = 30 + ($EDITOR_HELP_LINE_H * UBound($aRows))
    EditorCommon_FillRect($hGraphics, $iX, $iY, $iW, $iH, $EDITOR_BG_COLOR)

    Local $iLineY = $iY + 4
    EditorCommon_DrawText($hGraphics, "AIDE (H)", $iX + 4, $iLineY)
    $iLineY += 14

    Local $iLeftX = $iX + 4
    Local $iRightEdge = $iX + $iW - 4

    For $i = 0 To UBound($aRows) - 1
        Local $sKey = $aRows[$i][0]
        Local $sDesc = $aRows[$i][1]

        If $sKey <> "" Then
            EditorCommon_DrawText($hGraphics, $sKey, $iLeftX, $iLineY, $EDITOR_TEXT_DIM_COLOR)
        EndIf

        If $sDesc <> "" Then
            Local $iDescW = 0
            Local $aMeasure = Render_MeasureSmallText($hGraphics, $sDesc, 1)
            If IsArray($aMeasure) Then
                $iDescW = Int($aMeasure[0])
            EndIf
            EditorCommon_DrawText($hGraphics, $sDesc, $iRightEdge - $iDescW, $iLineY, $EDITOR_TEXT_DIM_COLOR)
        EndIf

        $iLineY += $EDITOR_HELP_LINE_H
    Next
EndFunc

Func CutsceneEditor_DrawBadge($hGraphics)
    EditorCommon_DrawBadge($hGraphics, "[F7 EDITOR " & CutsceneEditor_GetModeName() & "]")
EndFunc

Func CutsceneEditor_DrawCrosshairIfPlacing($hGraphics)
    If $g_iCutsceneEditorMode <> $CE_MODE_PLACE_POINT Then Return
    EditorCommon_DrawCrosshair($hGraphics)
EndFunc

Func CutsceneEditor_DrawWorldMarkers($hGraphics)
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Or $iSel >= UBound($g_aCutsceneEditorSteps) Then Return
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
    If $iType <> $TCS_MOVE_TO And $iType <> $TCS_MOVE_REL And $iType <> $TCS_TELEPORT Then Return

    Local $iWX = 0
    Local $iWY = 0
    Switch $iType
        Case $TCS_MOVE_TO, $TCS_TELEPORT
            $iWX = Int($g_aCutsceneEditorSteps[$iSel][1])
            $iWY = Int($g_aCutsceneEditorSteps[$iSel][2])
        Case $TCS_MOVE_REL
            $iWX = Int($g_tScene[$SCENE_PROF_X]) + Int($g_aCutsceneEditorSteps[$iSel][1])
            $iWY = Int($g_tScene[$SCENE_PROF_Y]) + Int($g_aCutsceneEditorSteps[$iSel][2])
    EndSwitch

    Local $iSx = Render_WorldToScreenX($iWX)
    Local $iSy = Render_WorldToScreenY($iWY)

    Local $hBrush = _GDIPlus_BrushCreateSolid($EDITOR_POINT_COLOR)
    If $hBrush <> 0 Then
        _GDIPlus_GraphicsFillEllipse($hGraphics, $iSx - 3, $iSy - 3, 6, 6, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
    EndIf

    Local $iProfSx = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iProfSy = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $hPen = _GDIPlus_PenCreate($EDITOR_POINT_LINK_COLOR, 1)
    If $hPen <> 0 Then
        _GDIPlus_GraphicsDrawLine($hGraphics, $iProfSx, $iProfSy, $iSx, $iSy, $hPen)
        _GDIPlus_PenDispose($hPen)
    EndIf
EndFunc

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

; Modes d'edition par slot.
Global Enum _
        $CE_EDIT_NONE = 0, _
        $CE_EDIT_NUMBER, _
        $CE_EDIT_TEXT, _
        $CE_EDIT_PICK_ANIM, _
        $CE_EDIT_PLACE_POINT, _
        $CE_EDIT_TOGGLE

; Couleurs UI
Global Const $CE_BG_COLOR        = 0xC0101010
Global Const $CE_BORDER_COLOR    = 0xFF555555
Global Const $CE_TEXT_COLOR      = 0xFFFFFFFF
Global Const $CE_TEXT_DIM_COLOR  = 0xFFAAAAAA
Global Const $CE_HIGHLIGHT_COLOR = 0x80FFD700
Global Const $CE_BADGE_COLOR     = 0xFFFFD700
Global Const $CE_POINT_COLOR     = 0xFFFFD700
Global Const $CE_POINT_LINK_COLOR = 0xFFFF7F27

Global Const $CE_PANEL_LEFT_W   = 178
Global Const $CE_PANEL_BOTTOM_H = 70
Global Const $CE_PANEL_RIGHT_W  = 168
Global Const $CE_PANEL_PAD      = 6
Global Const $CE_LIST_LINE_H    = 13
Global Const $CE_HELP_LINE_H    = 10

Global Const $CE_MAX_TEXT_LEN = 64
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
    [$TCS_SPLASH_SCREEN, "Craquage nerveux !", 6000, 0xFFFF1A00, 0xFF6E0B02, 1], _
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
Global $g_sCutsceneEditorTextBuffer = ""
Global $g_sCutsceneEditorTextTarget = ""    ; "text" / "fn"
Global $g_sCutsceneEditorNumberBuffer = ""
Global $g_iCutsceneEditorNumberSign = 1
Global $g_iCutsceneEditorNumberCol = 0       ; 1..5 colonne du step ciblee
Global $g_iCutsceneEditorAnimPreview = -1
Global $g_sCutsceneEditorStatus = ""          ; message court (ex. "exporte")
Global $g_iCutsceneEditorParamSlot = 0        ; slot du parametre selectionne dans le step courant
Global $g_bCutsceneEditorNumberIsHex = False  ; saisie numerique en mode hexa (params rgb)

; Edge detection clavier.
Global $g_bCEKeyF7Down = False
Global $g_bCEKeyHDown = False
Global $g_bCEKeyUpDown = False
Global $g_bCEKeyDownDown = False
Global $g_bCEKeyInsertDown = False
Global $g_bCEKeyDeleteDown = False
Global $g_bCEKeyTabDown = False
Global $g_bCEKeyADown = False
Global $g_bCEKeyMDown = False
Global $g_bCEKeyTDown = False
Global $g_bCEKeyWDown = False
Global $g_bCEKeyFDown = False
Global $g_bCEKeyBDown = False
Global $g_bCEKeySpaceDown = False
Global $g_bCEKeyEscDown = False
Global $g_bCEKeyExportDown = False
Global $g_bCEKeyEnterDown = False
Global $g_bCEKeyPlusDown = False
Global $g_bCEKeyMinusDown = False
Global $g_bCEKeyBackspaceDown = False
Global $g_bCEKeyMouseLeftDown = False
Global $g_bCEKeyLeftDown = False
Global $g_bCEKeyRightDown = False

;--- Cycle de vie -----------------------------------------------------------

Func CutsceneEditor_IsActive()
    Return $g_bCutsceneEditorEnabled
EndFunc

Func CutsceneEditor_CanActivate()
    If MissionEnd_IsActive() Then Return False
    If Not (Scene_IsSchool() Or Scene_IsStaffRoom()) Then Return False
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
    $g_sCutsceneEditorTextBuffer = ""
    $g_sCutsceneEditorNumberBuffer = ""
    $g_iCutsceneEditorAnimPreview = -1
    $g_sCutsceneEditorStatus = ""

    Local $iCount = UBound($g_aCutsceneEditorPreloadSteps)
    If $iCount > 0 Then
        ReDim $g_aCutsceneEditorSteps[$iCount][$TCS_COLS]
        For $i = 0 To $iCount - 1
            For $j = 0 To $TCS_COLS - 1
                $g_aCutsceneEditorSteps[$i][$j] = $g_aCutsceneEditorPreloadSteps[$i][$j]
            Next
        Next
        $g_iCutsceneEditorSelected = 0
    Else
        ReDim $g_aCutsceneEditorSteps[0][$TCS_COLS]
        $g_iCutsceneEditorSelected = -1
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
    Local $aTypes[22] = [$TCS_WAIT, $TCS_FACE, $TCS_ANIM, $TCS_MOVE_TO, $TCS_MOVE_REL, _
            $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH, $TCS_MOVE_NODE, $TCS_TELEPORT, _
            $TCS_FLOAT_TEXT, $TCS_SAY, $TCS_SPLASH_SCREEN, $TCS_CHARACTER_SHAKE, _
            $TCS_SCREEN_SHAKE, $TCS_FADE, $TCS_BURST, $TCS_BURST_AT, $TCS_SHOCKWAVE, _
            $TCS_HP_DELTA, $TCS_CALL, $TCS_SET_FLAG, $TCS_END]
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
    Local $aChoices[37][2] = [ _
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
            [$JAMES_ANIM_PIJAMA,           "PIJAMA"], _
            [$JAMES_ANIM_PIJAMA_WALK_FACE, "PIJAMA_WALK_FACE"], _
            [$JAMES_ANIM_RELAX,            "RELAX"], _
            [$JAMES_ANIM_SHOOT,            "SHOOT"], _
            [$JAMES_ANIM_WALK_FACE,        "WALK_FACE"], _
            [$JAMES_ANIM_CHARGE,           "CHARGE"] _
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
        Case $TCS_BURST_AT
            Return "BURST_AT"
        Case $TCS_SHOCKWAVE
            Return "SHOCKWAVE"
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
        Case $TCS_MOVE_TO, $TCS_MOVE_REL
            Return 3   ; "point" + "keep_anim" + "speed"
        Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            Return 5   ; "fn" + "arg1" + "arg2" + "keep_anim" + "speed"
        Case $TCS_TELEPORT
            Return 1   ; "point" (x+y via PLACE_POINT)
        Case $TCS_FLOAT_TEXT
            Return 2
        Case $TCS_SAY
            Return 3
        Case $TCS_SPLASH_SCREEN
            Return 5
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
        Case $TCS_BURST_AT
            Return 4   ; "anchor" + "rgb" + "x_or_scene" + "y_or_node"
        Case $TCS_SHOCKWAVE
            Return 3   ; "anchor" + "x_or_scene" + "y_or_node"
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
                $sName = "async"
                $iMode = $CE_EDIT_TOGGLE
                $iCol = 5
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
        Case $TCS_MOVE_TO
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ")"
        Case $TCS_MOVE_REL
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ")"
        Case $TCS_TELEPORT
            Return $sName & " (" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][2]) & ")"
        Case $TCS_MOVE_RESOLVED, $TCS_MOVE_PATH
            Local $sFn = String($g_aCutsceneEditorSteps[$iIndex][1])
            If $sFn = "" Then $sFn = "<fn>"
            Return $sName & " " & $sFn & "(" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][3]) & ")"
        Case $TCS_FLOAT_TEXT
            Local $sText = String($g_aCutsceneEditorSteps[$iIndex][1])
            Return $sName & " '" & $sText & "'"
        Case $TCS_SAY
            Local $sText = String($g_aCutsceneEditorSteps[$iIndex][1])
            Local $sSuffix = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][3]) <> 0 Then $sSuffix = " async"
            Return $sName & " '" & $sText & "' " & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "ms" & $sSuffix
        Case $TCS_SPLASH_SCREEN
            Local $sText = String($g_aCutsceneEditorSteps[$iIndex][1])
            Local $sAsync = ""
            If Int($g_aCutsceneEditorSteps[$iIndex][5]) <> 0 Then $sAsync = " async"
            Return $sName & " '" & $sText & "' " & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "ms" & $sAsync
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
        Case $TCS_BURST_AT
            Return $sName & " a=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " 0x" & Hex(Int($g_aCutsceneEditorSteps[$iIndex][2]), 6) & " (" & Int($g_aCutsceneEditorSteps[$iIndex][3]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][4]) & ")"
        Case $TCS_SHOCKWAVE
            Return $sName & " a=" & Int($g_aCutsceneEditorSteps[$iIndex][1]) & " (" & Int($g_aCutsceneEditorSteps[$iIndex][2]) & "," & Int($g_aCutsceneEditorSteps[$iIndex][3]) & ")"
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
        Case $TCS_BURST_AT
            Return "$TCS_BURST_AT"
        Case $TCS_SHOCKWAVE
            Return "$TCS_SHOCKWAVE"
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

Func CutsceneEditor_FormatColumnValue($iIndex, $iCol)
    Local $iType = Int($g_aCutsceneEditorSteps[$iIndex][0])
    Local $vRaw = $g_aCutsceneEditorSteps[$iIndex][$iCol]

    Switch $iType
        Case $TCS_ANIM
            If $iCol = 1 Then Return CutsceneEditor_FormatAnimConst(Int($vRaw))
        Case $TCS_FLOAT_TEXT
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
            If $iCol = 2 Then Return "0x" & Hex(Int($vRaw), 8)
        Case $TCS_SAY
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
        Case $TCS_SPLASH_SCREEN
            If $iCol = 1 Then Return CutsceneEditor_FormatStringLiteral(String($vRaw))
            If $iCol = 3 Then Return "0x" & Hex(Int($vRaw), 8)
            If $iCol = 4 Then Return "0x" & Hex(Int($vRaw), 8)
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
        $g_sCutsceneEditorTextBuffer = ""
        Return
    EndIf
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
    Local $iCol = 1
    If $sTarget = "text" And $iType = $TCS_FLOAT_TEXT Then $iCol = 1
    If $sTarget = "fn" And ($iType = $TCS_MOVE_RESOLVED Or $iType = $TCS_MOVE_PATH) Then $iCol = 1
    $g_sCutsceneEditorTextBuffer = String($g_aCutsceneEditorSteps[$iSel][$iCol])
EndFunc

Func CutsceneEditor_CommitEditText()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel >= 0 Then
        $g_aCutsceneEditorSteps[$iSel][1] = $g_sCutsceneEditorTextBuffer
    EndIf
    $g_sCutsceneEditorTextBuffer = ""
    $g_sCutsceneEditorTextTarget = ""
    $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
EndFunc

Func CutsceneEditor_BeginEditNumber($iCol, $bHex = False)
    $g_iCutsceneEditorMode = $CE_MODE_EDIT_NUMBER
    $g_iCutsceneEditorNumberCol = $iCol
    $g_bCutsceneEditorNumberIsHex = $bHex
    $g_iCutsceneEditorNumberSign = 1

    If $bHex Then
        Local $iSel = $g_iCutsceneEditorSelected
        Local $iVal = 0
        If $iSel >= 0 Then
            $iVal = Int($g_aCutsceneEditorSteps[$iSel][$iCol])
        EndIf
        $g_sCutsceneEditorNumberBuffer = "0x" & Hex($iVal, 8)
    Else
        $g_sCutsceneEditorNumberBuffer = ""
    EndIf
EndFunc

Func CutsceneEditor_CommitEditNumber()
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel >= 0 And $g_iCutsceneEditorNumberCol >= 1 Then
        Local $iVal = 0
        If $g_sCutsceneEditorNumberBuffer <> "" Then
            $iVal = Number($g_sCutsceneEditorNumberBuffer) * $g_iCutsceneEditorNumberSign
        EndIf
        $g_aCutsceneEditorSteps[$iSel][$g_iCutsceneEditorNumberCol] = $iVal
    EndIf
    $g_sCutsceneEditorNumberBuffer = ""
    $g_iCutsceneEditorNumberSign = 1
    $g_bCutsceneEditorNumberIsHex = False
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
EndFunc

Func CutsceneEditor_CommitPlacePoint($iWorldX, $iWorldY)
    Local $iSel = $g_iCutsceneEditorSelected
    If $iSel < 0 Then Return
    Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
    Switch $iType
        Case $TCS_MOVE_TO, $TCS_TELEPORT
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
            If $iType = $TCS_FLOAT_TEXT Or $iType = $TCS_SAY Or $iType = $TCS_SPLASH_SCREEN Then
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
            Else
                $g_aCutsceneEditorSteps[$iSel][$iCol] = Mod(Int($g_aCutsceneEditorSteps[$iSel][$iCol]) + 1, 2)
            EndIf
    EndSwitch
EndFunc

;--- Input keyboard --------------------------------------------------------

Func CutsceneEditor_HandleKeyboard()
    Local $bF7 = _IsPressed("76")
    Local $bF7Edge = ($bF7 And Not $g_bCEKeyF7Down)
    $g_bCEKeyF7Down = $bF7
    If $bF7Edge Then
        CutsceneEditor_Toggle()
        Return $g_bCutsceneEditorEnabled
    EndIf

    If Not $g_bCutsceneEditorEnabled Then Return False

    Local $bH = _IsPressed("48")
    If $bH And Not $g_bCEKeyHDown Then
        $g_bCutsceneEditorHelpVisible = Not $g_bCutsceneEditorHelpVisible
    EndIf
    $g_bCEKeyHDown = $bH

    ; Touche d'annulation : ² (VK_OEM_8 sur AZERTY FR, au-dessus de Tab).
    Local $bEsc = _IsPressed("DF")
    Local $bEscEdge = ($bEsc And Not $g_bCEKeyEscDown)
    $g_bCEKeyEscDown = $bEsc

    Switch $g_iCutsceneEditorMode
        Case $CE_MODE_EDIT_TEXT
            CutsceneEditor_HandleTextInput($bEscEdge)
            Return True
        Case $CE_MODE_EDIT_NUMBER
            CutsceneEditor_HandleNumberInput($bEscEdge)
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

    Local $bUp = _IsPressed("26")
    If $bUp And Not $g_bCEKeyUpDown And $iCount > 0 Then
        $g_iCutsceneEditorSelected -= 1
        If $g_iCutsceneEditorSelected < 0 Then $g_iCutsceneEditorSelected = $iCount - 1
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyUpDown = $bUp

    Local $bDown = _IsPressed("28")
    If $bDown And Not $g_bCEKeyDownDown And $iCount > 0 Then
        $g_iCutsceneEditorSelected += 1
        If $g_iCutsceneEditorSelected >= $iCount Then $g_iCutsceneEditorSelected = 0
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyDownDown = $bDown

    Local $bLeft = _IsPressed("25")
    If $bLeft And Not $g_bCEKeyLeftDown And $g_iCutsceneEditorSelected >= 0 Then
        $g_iCutsceneEditorParamSlot -= 1
        CutsceneEditor_ClampParamSlot()
    EndIf
    $g_bCEKeyLeftDown = $bLeft

    Local $bRight = _IsPressed("27")
    If $bRight And Not $g_bCEKeyRightDown And $g_iCutsceneEditorSelected >= 0 Then
        $g_iCutsceneEditorParamSlot += 1
        CutsceneEditor_ClampParamSlot()
    EndIf
    $g_bCEKeyRightDown = $bRight

    Local $bIns = _IsPressed("2D")
    If $bIns And Not $g_bCEKeyInsertDown Then
        Local $iNew = CutsceneEditor_InsertStepAfter($g_iCutsceneEditorSelected, $TCS_WAIT)
        $g_iCutsceneEditorSelected = $iNew
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyInsertDown = $bIns

    Local $bDel = _IsPressed("2E")
    If $bDel And Not $g_bCEKeyDeleteDown And $g_iCutsceneEditorSelected >= 0 Then
        CutsceneEditor_RemoveStep($g_iCutsceneEditorSelected)
        Local $iNewCount = UBound($g_aCutsceneEditorSteps)
        If $g_iCutsceneEditorSelected >= $iNewCount Then
            $g_iCutsceneEditorSelected = $iNewCount - 1
        EndIf
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyDeleteDown = $bDel

    Local $bTab = _IsPressed("09")
    If $bTab And Not $g_bCEKeyTabDown And $g_iCutsceneEditorSelected >= 0 Then
        CutsceneEditor_CycleStepType($g_iCutsceneEditorSelected, 1)
        $g_iCutsceneEditorParamSlot = 0
    EndIf
    $g_bCEKeyTabDown = $bTab

    Local $bEnter = _IsPressed("0D")
    If $bEnter And Not $g_bCEKeyEnterDown And $g_iCutsceneEditorSelected >= 0 Then
        CutsceneEditor_BeginEditCurrentParam()
    EndIf
    $g_bCEKeyEnterDown = $bEnter

    Local $bSpace = _IsPressed("20")
    If $bSpace And Not $g_bCEKeySpaceDown Then
        CutsceneEditor_StartPreview()
    EndIf
    $g_bCEKeySpaceDown = $bSpace

    Local $bF8 = _IsPressed("77")
    If $bF8 And Not $g_bCEKeyExportDown Then
        CutsceneEditor_DoExport()
    EndIf
    $g_bCEKeyExportDown = $bF8

    Return True
EndFunc

Func CutsceneEditor_HandleTextInput($bEscEdge)
    If $bEscEdge Then
        $g_sCutsceneEditorTextBuffer = ""
        $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
        Return
    EndIf

    Local $bEnter = _IsPressed("0D")
    If $bEnter And Not $g_bCEKeyEnterDown Then
        CutsceneEditor_CommitEditText()
        $g_bCEKeyEnterDown = $bEnter
        Return
    EndIf
    $g_bCEKeyEnterDown = $bEnter

    Local $bBs = _IsPressed("08")
    If $bBs And Not $g_bCEKeyBackspaceDown Then
        If StringLen($g_sCutsceneEditorTextBuffer) > 0 Then
            $g_sCutsceneEditorTextBuffer = StringLeft($g_sCutsceneEditorTextBuffer, StringLen($g_sCutsceneEditorTextBuffer) - 1)
        EndIf
    EndIf
    $g_bCEKeyBackspaceDown = $bBs

    ; Lettres / chiffres / underscore (charset volontairement restreint)
    CutsceneEditor_AppendPressedTextChar()
EndFunc

Func CutsceneEditor_AppendPressedTextChar()
    Static $aDown[256]
    If StringLen($g_sCutsceneEditorTextBuffer) >= $CE_MAX_TEXT_LEN Then Return

    ; Scanne les VK pertinents et delegue le mapping au layout courant
    ; via ToUnicode : marche pour AZERTY/QWERTY, lettres, chiffres, ponctuations.
    For $iVk = 0x30 To 0x39
        CutsceneEditor_TryAppendCharForVk($iVk, $aDown)
    Next
    For $iVk = 0x41 To 0x5A
        CutsceneEditor_TryAppendCharForVk($iVk, $aDown)
    Next
    For $iVk = 0x60 To 0x69
        CutsceneEditor_TryAppendCharForVk($iVk, $aDown)
    Next
    CutsceneEditor_TryAppendCharForVk(0x20, $aDown)
    For $iVk = 0xBA To 0xC0
        CutsceneEditor_TryAppendCharForVk($iVk, $aDown)
    Next
    For $iVk = 0xDB To 0xDE
        CutsceneEditor_TryAppendCharForVk($iVk, $aDown)
    Next
    ; 0xDF (touche ²) reservee a l'annulation : on ne l'ajoute pas au texte.
    CutsceneEditor_TryAppendCharForVk(0xE2, $aDown)
EndFunc

Func CutsceneEditor_TryAppendCharForVk($iVk, ByRef $aDown)
    Local $bDown = _IsPressed(Hex($iVk, 2))
    If $bDown And Not $aDown[$iVk] Then
        If StringLen($g_sCutsceneEditorTextBuffer) < $CE_MAX_TEXT_LEN Then
            Local $sCh = CutsceneEditor_GetUnicodeForVk($iVk)
            If $sCh <> "" Then
                $g_sCutsceneEditorTextBuffer &= $sCh
            EndIf
        EndIf
    EndIf
    $aDown[$iVk] = $bDown
EndFunc

; Convertit un VK en caractere Unicode selon le layout clavier courant.
; Renvoie une chaine vide si la touche n'a pas de caractere imprimable
; (modificateur, dead key, etc.).
Func CutsceneEditor_GetUnicodeForVk($iVk)
    Local $tKeyState = DllStructCreate("byte[256]")
    DllCall("user32.dll", "bool", "GetKeyboardState", "struct*", $tKeyState)
    If @error Then Return ""

    Local $tBuf = DllStructCreate("wchar[4]")
    Local $aRet = DllCall("user32.dll", "int", "ToUnicode", _
            "uint", $iVk, _
            "uint", 0, _
            "struct*", $tKeyState, _
            "struct*", $tBuf, _
            "int", 4, _
            "uint", 0)

    If @error Or Not IsArray($aRet) Or $aRet[0] <= 0 Then Return ""

    Local $sResult = DllStructGetData($tBuf, 1)
    If StringLen($sResult) = 0 Then Return ""
    Local $iAsc = AscW($sResult)
    If $iAsc < 32 Then Return ""
    Return $sResult
EndFunc

Func CutsceneEditor_HandleNumberInput($bEscEdge)
    If $bEscEdge Then
        $g_sCutsceneEditorNumberBuffer = ""
        $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
        Return
    EndIf

    Local $bEnter = _IsPressed("0D")
    If $bEnter And Not $g_bCEKeyEnterDown Then
        CutsceneEditor_CommitEditNumber()
        $g_bCEKeyEnterDown = $bEnter
        Return
    EndIf
    $g_bCEKeyEnterDown = $bEnter

    Local $bBs = _IsPressed("08")
    If $bBs And Not $g_bCEKeyBackspaceDown Then
        If StringLen($g_sCutsceneEditorNumberBuffer) > 0 Then
            $g_sCutsceneEditorNumberBuffer = StringLeft($g_sCutsceneEditorNumberBuffer, StringLen($g_sCutsceneEditorNumberBuffer) - 1)
        EndIf
    EndIf
    $g_bCEKeyBackspaceDown = $bBs

    ; Signe - (uniquement en saisie decimale).
    If Not $g_bCutsceneEditorNumberIsHex Then
        Local $bMin = _IsPressed("BD") Or _IsPressed("6D")
        If $bMin And Not $g_bCEKeyMinusDown Then
            $g_iCutsceneEditorNumberSign = -$g_iCutsceneEditorNumberSign
        EndIf
        $g_bCEKeyMinusDown = $bMin
    EndIf

    Local $iMaxLen = 8
    If $g_bCutsceneEditorNumberIsHex Then $iMaxLen = 10  ; "0x" + 8 chiffres hex

    Static $aDownNum[256]
    Local $bShift = (_IsPressed("10") Or _IsPressed("A0") Or _IsPressed("A1"))

    ; Chiffres top row 0-9
    For $iVk = 0x30 To 0x39
        Local $bDown = _IsPressed(Hex($iVk, 2))
        If $bDown And Not $aDownNum[$iVk] Then
            If StringLen($g_sCutsceneEditorNumberBuffer) < $iMaxLen Then
                $g_sCutsceneEditorNumberBuffer &= Chr($iVk)
            EndIf
        EndIf
        $aDownNum[$iVk] = $bDown
    Next

    ; Pave numerique 0-9
    For $iVk = 0x60 To 0x69
        Local $bDown = _IsPressed(Hex($iVk, 2))
        If $bDown And Not $aDownNum[$iVk] Then
            If StringLen($g_sCutsceneEditorNumberBuffer) < $iMaxLen Then
                $g_sCutsceneEditorNumberBuffer &= Chr($iVk - 0x30)
            EndIf
        EndIf
        $aDownNum[$iVk] = $bDown
    Next

    ; Chiffres hex (a-f, x) en mode hex.
    If $g_bCutsceneEditorNumberIsHex Then
        For $iVk = 0x41 To 0x46  ; A-F
            Local $bDown = _IsPressed(Hex($iVk, 2))
            If $bDown And Not $aDownNum[$iVk] Then
                If StringLen($g_sCutsceneEditorNumberBuffer) < $iMaxLen Then
                    Local $sCh = Chr($iVk)
                    If Not $bShift Then $sCh = StringLower($sCh)
                    $g_sCutsceneEditorNumberBuffer &= $sCh
                EndIf
            EndIf
            $aDownNum[$iVk] = $bDown
        Next
        Local $bX = _IsPressed("58")
        If $bX And Not $aDownNum[0x58] Then
            If StringLen($g_sCutsceneEditorNumberBuffer) < $iMaxLen Then
                If $bShift Then
                    $g_sCutsceneEditorNumberBuffer &= "X"
                Else
                    $g_sCutsceneEditorNumberBuffer &= "x"
                EndIf
            EndIf
        EndIf
        $aDownNum[0x58] = $bX
    EndIf
EndFunc

Func CutsceneEditor_HandlePickAnimInput($bEscEdge)
    If $bEscEdge Then
        $g_iCutsceneEditorAnimPreview = -1
        $g_iCutsceneEditorMode = $CE_MODE_NAVIGATE
        Return
    EndIf

    Local $bEnter = _IsPressed("0D")
    If $bEnter And Not $g_bCEKeyEnterDown Then
        CutsceneEditor_CommitPickAnim()
        $g_bCEKeyEnterDown = $bEnter
        Return
    EndIf
    $g_bCEKeyEnterDown = $bEnter

    Local $bPlus = _IsPressed("6B") Or _IsPressed("BB")
    If $bPlus And Not $g_bCEKeyPlusDown Then
        CutsceneEditor_CycleAnimPreview(1)
    EndIf
    $g_bCEKeyPlusDown = $bPlus

    Local $bMin = _IsPressed("6D") Or _IsPressed("BD")
    If $bMin And Not $g_bCEKeyMinusDown Then
        CutsceneEditor_CycleAnimPreview(-1)
    EndIf
    $g_bCEKeyMinusDown = $bMin
EndFunc

;--- Input mouse -----------------------------------------------------------

Func CutsceneEditor_HandleMouse()
    If Not $g_bCutsceneEditorEnabled Then Return False

    ; Met a jour la position souris (Input_Handle a court-circuite son propre update).
    Local $aCursor = GUIGetCursorInfo($g_tEngine[$ENGINE_GUI])
    If IsArray($aCursor) Then
        Local $iUiMouseX = Int($aCursor[0] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
        Local $iUiMouseY = Int($aCursor[1] / $g_tEngine[$ENGINE_DISPLAY_SCALE])
        Local $iGameMouseX = $iUiMouseX
        Local $iGameMouseY = $iUiMouseY
        Local $bMouseInGameView = RenderOutGameUi_ScreenToGamePoint($iUiMouseX, $iUiMouseY, $iGameMouseX, $iGameMouseY)
        $g_tEngine[$ENGINE_MOUSE_X] = ($bMouseInGameView ? $iGameMouseX : $iUiMouseX)
        $g_tEngine[$ENGINE_MOUSE_Y] = ($bMouseInGameView ? $iGameMouseY : $iUiMouseY)
    EndIf

    Local $bLeft = _IsPressed("01")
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
    Local $iListX = $CE_PANEL_PAD
    Local $iListY = $CE_PANEL_PAD
    Local $iListW = $CE_PANEL_LEFT_W
    Local $iListBottom = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $CE_PANEL_BOTTOM_H - $CE_PANEL_PAD
    If $iMx >= $iListX And $iMx < $iListX + $iListW And $iMy >= $iListY And $iMy < $iListBottom Then
        Local $iLine = Int(($iMy - $iListY - 12) / $CE_LIST_LINE_H)
        If $iLine >= 0 And $iLine < UBound($g_aCutsceneEditorSteps) Then
            $g_iCutsceneEditorSelected = $iLine
        EndIf
    EndIf
    Return True
EndFunc

;--- Render overlay --------------------------------------------------------

Func CutsceneEditor_FillRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hBrush = _GDIPlus_BrushCreateSolid($iColor)
    If $hBrush = 0 Then Return
    _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY, $iW, $iH, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func CutsceneEditor_DrawText($hGraphics, $sText, $iX, $iY, $iColor = $CE_TEXT_COLOR)
    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sText, $iX, $iY, 1, $iColor, 0xFF000000)
EndFunc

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
    Local $iX = $CE_PANEL_PAD
    Local $iY = $CE_PANEL_PAD
    Local $iW = $CE_PANEL_LEFT_W
    Local $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $CE_PANEL_BOTTOM_H - ($CE_PANEL_PAD * 2)

    CutsceneEditor_FillRect($hGraphics, $iX, $iY, $iW, $iH, $CE_BG_COLOR)
    CutsceneEditor_DrawText($hGraphics, "STEPS (" & UBound($g_aCutsceneEditorSteps) & ")", $iX + 4, $iY + 2)

    Local $iLineY = $iY + 14
    Local $iCount = UBound($g_aCutsceneEditorSteps)
    For $i = 0 To $iCount - 1
        If $iLineY + $CE_LIST_LINE_H > $iY + $iH Then ExitLoop
        If $i = $g_iCutsceneEditorSelected Then
            CutsceneEditor_FillRect($hGraphics, $iX + 1, $iLineY + 3, $iW - 2, $CE_LIST_LINE_H, $CE_HIGHLIGHT_COLOR)
        EndIf
        Local $sLine = "[" & $i & "] " & CutsceneEditor_GetStepSummary($i)
        CutsceneEditor_DrawText($hGraphics, $sLine, $iX + 3, $iLineY)
        $iLineY += $CE_LIST_LINE_H
    Next
EndFunc

Func CutsceneEditor_DrawEditorPanel($hGraphics)
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iX = $CE_PANEL_PAD
    Local $iY = $iLogicalH - $CE_PANEL_BOTTOM_H - $CE_PANEL_PAD
    Local $iW = $iLogicalW - ($CE_PANEL_PAD * 2)
    Local $iH = $CE_PANEL_BOTTOM_H

    CutsceneEditor_FillRect($hGraphics, $iX, $iY, $iW, $iH, $CE_BG_COLOR)

    Local $iSel = $g_iCutsceneEditorSelected
    Local $iCount = UBound($g_aCutsceneEditorSteps)
    Local $sHeader = "step " & $iSel+1 & "/" & $iCount
    If $iSel < 0 Or $iSel >= $iCount Then
        $sHeader = "aucun step (Insert pour ajouter)"
    EndIf
    CutsceneEditor_DrawText($hGraphics, $sHeader, $iX + 4, $iY + 2)

    If $iSel >= 0 And $iSel < $iCount Then
        Local $iType = Int($g_aCutsceneEditorSteps[$iSel][0])
        CutsceneEditor_DrawText($hGraphics, "type : " & CutsceneEditor_GetTypeName($iType) & " (Tab pour cycler)", $iX + 4, $iY + 14)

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
                CutsceneEditor_FillRect($hGraphics, $iSlotX - 2, $iSlotY + 3, $iLabelW, 13, $CE_HIGHLIGHT_COLOR)
            EndIf
            CutsceneEditor_DrawText($hGraphics, $sLabel, $iSlotX, $iSlotY)
            $iSlotX += $iLabelW + 6
        Next
    EndIf

    If $g_iCutsceneEditorMode = $CE_MODE_EDIT_TEXT Then
        CutsceneEditor_DrawText($hGraphics, "saisie [" & $g_sCutsceneEditorTextTarget & "] : " & $g_sCutsceneEditorTextBuffer & "_", $iX + 4, $iY + 42, $CE_BADGE_COLOR)
        CutsceneEditor_DrawText($hGraphics, "Enter valide, ² annule, Backspace efface", $iX + 4, $iY + 54, $CE_TEXT_DIM_COLOR)
    ElseIf $g_iCutsceneEditorMode = $CE_MODE_EDIT_NUMBER Then
        Local $sShown = $g_sCutsceneEditorNumberBuffer
        If Not $g_bCutsceneEditorNumberIsHex And $g_iCutsceneEditorNumberSign < 0 Then $sShown = "-" & $sShown
        Local $sLabel = "saisie [col " & $g_iCutsceneEditorNumberCol & "]"
        If $g_bCutsceneEditorNumberIsHex Then $sLabel &= " (hex)"
        CutsceneEditor_DrawText($hGraphics, $sLabel & " : " & $sShown & "_", $iX + 4, $iY + 42, $CE_BADGE_COLOR)
        If $g_bCutsceneEditorNumberIsHex Then
            CutsceneEditor_DrawText($hGraphics, "Enter valide, ² annule, 0-9 / a-f / x autorises", $iX + 4, $iY + 54, $CE_TEXT_DIM_COLOR)
        Else
            CutsceneEditor_DrawText($hGraphics, "Enter valide, ² annule, - inverse signe", $iX + 4, $iY + 54, $CE_TEXT_DIM_COLOR)
        EndIf
    ElseIf $g_iCutsceneEditorMode = $CE_MODE_PICK_ANIM Then
        Local $aChoices
        CutsceneEditor_GetAnimChoices($aChoices)
        If $g_iCutsceneEditorAnimPreview >= 0 And $g_iCutsceneEditorAnimPreview < UBound($aChoices) Then
            CutsceneEditor_DrawText($hGraphics, "anim : " & String($aChoices[$g_iCutsceneEditorAnimPreview][1]) & " (#" & Int($aChoices[$g_iCutsceneEditorAnimPreview][0]) & ")", $iX + 4, $iY + 42, $CE_BADGE_COLOR)
        EndIf
        CutsceneEditor_DrawText($hGraphics, "+/- cycle, Enter valide, ² annule", $iX + 4, $iY + 54, $CE_TEXT_DIM_COLOR)
    ElseIf $g_iCutsceneEditorMode = $CE_MODE_PLACE_POINT Then
        CutsceneEditor_DrawText($hGraphics, "clic dans la scene pour poser le point", $iX + 4, $iY + 42, $CE_BADGE_COLOR)
    Else
        If $g_sCutsceneEditorStatus <> "" Then
            CutsceneEditor_DrawText($hGraphics, $g_sCutsceneEditorStatus, $iX + 4, $iY + 54, $CE_BADGE_COLOR)
        EndIf
    EndIf
EndFunc

Func CutsceneEditor_DrawHelpPanel($hGraphics)
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iX = $iLogicalW - $CE_PANEL_RIGHT_W - $CE_PANEL_PAD
    Local $iY = $CE_PANEL_PAD
    Local $iW = $CE_PANEL_RIGHT_W

    Local $aRows[12][2] = [ _
            ["F7",          "toggle editeur"], _
            ["H",           "toggle aide"], _
            ["Up/Down",     "selection step"], _
            ["Left/Right",  "selection param"], _
            ["Enter",       "editer / cycler"], _
            ["Insert",      "ajouter step"], _
            ["Suppr",       "retirer step"], _
            ["Tab",         "cycler type"], _
            ["Espace",      "preview"], _
            ["²",           "annuler mode"], _
            ["F8",          "export Au3"], _
            ["",            "Saisie : 0-9, A-Z, Bksp, -"] _
    ]

    Local $iH = 30 + ($CE_HELP_LINE_H * UBound($aRows))
    CutsceneEditor_FillRect($hGraphics, $iX, $iY, $iW, $iH, $CE_BG_COLOR)

    Local $iLineY = $iY + 4
    CutsceneEditor_DrawText($hGraphics, "AIDE (H)", $iX + 4, $iLineY)
    $iLineY += 14

    Local $iLeftX = $iX + 4
    Local $iRightEdge = $iX + $iW - 4

    For $i = 0 To UBound($aRows) - 1
        Local $sKey = $aRows[$i][0]
        Local $sDesc = $aRows[$i][1]

        If $sKey <> "" Then
            CutsceneEditor_DrawText($hGraphics, $sKey, $iLeftX, $iLineY, $CE_TEXT_DIM_COLOR)
        EndIf

        If $sDesc <> "" Then
            Local $iDescW = 0
            Local $aMeasure = Render_MeasureSmallText($hGraphics, $sDesc, 1)
            If IsArray($aMeasure) Then
                $iDescW = Int($aMeasure[0])
            EndIf
            CutsceneEditor_DrawText($hGraphics, $sDesc, $iRightEdge - $iDescW, $iLineY, $CE_TEXT_DIM_COLOR)
        EndIf

        $iLineY += $CE_HELP_LINE_H
    Next
EndFunc

Func CutsceneEditor_DrawBadge($hGraphics)
    Local $sMode = CutsceneEditor_GetModeName()
    Local $sLabel = "[F7 EDITOR " & $sMode & "]"
    Local $iX = Int($g_tEngine[$ENGINE_LOGICAL_WIDTH] / 2) - 60
    Local $iY = 2
    CutsceneEditor_FillRect($hGraphics, $iX - 2, $iY - 1, 130, 20, $CE_BG_COLOR)
    CutsceneEditor_DrawText($hGraphics, $sLabel, $iX, $iY, $CE_BADGE_COLOR)
EndFunc

Func CutsceneEditor_DrawCrosshairIfPlacing($hGraphics)
    If $g_iCutsceneEditorMode <> $CE_MODE_PLACE_POINT Then Return
    Local $iMx = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMy = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $hPen = _GDIPlus_PenCreate($CE_BADGE_COLOR, 1)
    If $hPen = 0 Then Return
    _GDIPlus_GraphicsDrawLine($hGraphics, $iMx - 6, $iMy, $iMx + 6, $iMy, $hPen)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iMx, $iMy - 6, $iMx, $iMy + 6, $hPen)
    _GDIPlus_PenDispose($hPen)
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

    Local $hBrush = _GDIPlus_BrushCreateSolid($CE_POINT_COLOR)
    If $hBrush <> 0 Then
        _GDIPlus_GraphicsFillEllipse($hGraphics, $iSx - 3, $iSy - 3, 6, 6, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
    EndIf

    Local $iProfSx = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iProfSy = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $hPen = _GDIPlus_PenCreate($CE_POINT_LINK_COLOR, 1)
    If $hPen <> 0 Then
        _GDIPlus_GraphicsDrawLine($hGraphics, $iProfSx, $iProfSy, $iSx, $iSy, $hPen)
        _GDIPlus_PenDispose($hPen)
    EndIf
EndFunc

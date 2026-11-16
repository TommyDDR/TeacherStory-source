#include-once

; Editeur in-game des nodes ScenePath (F8).
; Permet d'ajouter, deplacer, typer (INTEREST/WAYPOINT/EXIT) et relier les
; nodes du graph de pathfinding. Edite la scene active courante (staff_room
; ou home). Export Au3 (presse-papier + cache/scene_nodes_export.au3) :
; bloc de ScenePath_SetNode + ScenePath_AddLink pret a coller dans
; ScenePath_EnsureGraphsInitialized.
;
; Utilise EditorCommon.au3 pour les primitives partagees avec F7.

;--- Constantes -------------------------------------------------------------

Global Enum _
        $NE_MODE_NAVIGATE = 0, _
        $NE_MODE_PLACE_POINT, _
        $NE_MODE_LINK, _
        $NE_MODE_EDIT_LABEL

Global Const $NE_EXPORT_PATH = "cache/scene_nodes_export.au3"

; Couleur du node selectionne (en plus du highlight de hover en blanc).
Global Const $NE_SELECTED_COLOR = 0xFFFFD700
; Couleur d'un lien existant en mode LINK (depuis le node selectionne).
Global Const $NE_LINK_EXISTING_COLOR = 0xFF22B14C
; Couleur du candidat de lien en mode LINK (pas encore lie).
Global Const $NE_LINK_CANDIDATE_COLOR = 0xFFAAAAAA

;--- Etat persistant --------------------------------------------------------

Global $g_bNodeEditorEnabled = False
Global $g_bNodeEditorHelpVisible = True
Global $g_iNodeEditorSelectedNode = 0      ; 1-based, 0 = aucun
Global $g_iNodeEditorMode = $NE_MODE_NAVIGATE
Global $g_sNodeEditorStatus = ""
Global $g_iNodeEditorListScrollTop = 0     ; index du premier node visible dans la liste

; Edge detection clavier.
Global $g_bNEKeyF8Down = False
Global $g_bNEKeyHDown = False
Global $g_bNEKeyUpDown = False
Global $g_bNEKeyDownDown = False
Global $g_bNEKeyInsertDown = False
Global $g_bNEKeyDeleteDown = False
Global $g_bNEKeyTabDown = False
Global $g_bNEKeyLDown = False
Global $g_bNEKeyNDown = False
Global $g_bNEKeyExportDown = False         ; F9
Global $g_bNEKeyMouseLeftDown = False
Global $g_bNEKeyMouseRightDown = False

;--- Cycle de vie -----------------------------------------------------------

Func NodeEditor_IsActive()
    Return $g_bNodeEditorEnabled
EndFunc

; Editeur autorise dans les scenes qui exposent un graphe de nodes editable. La
; classe n'en a plus (grille de navigation, US #1160) : F8 y bascule l'affichage
; de debug de la grille.
Func NodeEditor_CanActivate()
    If MissionEnd_IsActive() Then Return False
    If Scene_IsStaffRoom() Or Scene_IsHome() Then Return True
    Return False
EndFunc

Func NodeEditor_Toggle()
    If $g_bNodeEditorEnabled Then
        NodeEditor_Close()
        Return
    EndIf
    If Scene_IsSchool() Then
        NavClass_ToggleDebug()
        Return
    EndIf
    If Not NodeEditor_CanActivate() Then Return
    NodeEditor_Open()
EndFunc

Func NodeEditor_Open()
    $g_bNodeEditorEnabled = True
    $g_iNodeEditorMode = $NE_MODE_NAVIGATE
    $g_sNodeEditorStatus = ""
    $g_iNodeEditorListScrollTop = 0

    ScenePath_EnsureGraphsInitialized()
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    $g_iNodeEditorSelectedNode = NodeEditor_FirstOccupiedNode($iSceneType)
EndFunc

Func NodeEditor_Close()
    $g_bNodeEditorEnabled = False
    $g_iNodeEditorMode = $NE_MODE_NAVIGATE
EndFunc

;--- Helpers nodes ---------------------------------------------------------

Func NodeEditor_IsNodeOccupied($iSceneType, $iNodeId)
    Return Not ScenePath_IsNodeEmpty($iSceneType, $iNodeId)
EndFunc

Func NodeEditor_FirstOccupiedNode($iSceneType)
    Local $iCapacity = ScenePath_GetCapacity()
    For $i = 1 To $iCapacity
        If NodeEditor_IsNodeOccupied($iSceneType, $i) Then Return $i
    Next
    Return 0
EndFunc

; Trouve le node occupe precedent / suivant (delta = -1 ou +1) depuis $iFrom,
; en bouclant en cas de besoin. Retourne 0 s'il n'y a aucun node occupe.
Func NodeEditor_NextOccupiedNode($iSceneType, $iFrom, $iDelta)
    Local $iCapacity = ScenePath_GetCapacity()
    If $iCapacity < 1 Then Return 0
    Local $iSteps = 0
    Local $i = $iFrom
    While $iSteps < $iCapacity
        $i += $iDelta
        If $i > $iCapacity Then $i = 1
        If $i < 1 Then $i = $iCapacity
        If NodeEditor_IsNodeOccupied($iSceneType, $i) Then Return $i
        $iSteps += 1
    WEnd
    Return 0
EndFunc

; Premier slot libre (1-based). Etend la capacite de chunk si tous occupes.
Func NodeEditor_FirstFreeSlot($iSceneType)
    Local $iCapacity = ScenePath_GetCapacity()
    For $i = 1 To $iCapacity
        If Not NodeEditor_IsNodeOccupied($iSceneType, $i) Then Return $i
    Next
    ScenePath_EnsureCapacity($iCapacity + 1)
    Return $iCapacity + 1
EndFunc

Func NodeEditor_GetTypeName($iType)
    Switch $iType
        Case $SCENE_PATH_NODE_TYPE_INTEREST
            Return "INTEREST"
        Case $SCENE_PATH_NODE_TYPE_WAYPOINT
            Return "WAYPOINT"
        Case $SCENE_PATH_NODE_TYPE_EXIT
            Return "EXIT"
    EndSwitch
    Return "?"
EndFunc

Func NodeEditor_GetSceneName($iSceneType)
    Switch $iSceneType
        Case $SCENE_TYPE_SCHOOL
            Return "SCHOOL"
        Case $SCENE_TYPE_STAFF_ROOM
            Return "STAFF_ROOM"
        Case $SCENE_TYPE_HOME
            Return "HOME"
    EndSwitch
    Return "?"
EndFunc

Func NodeEditor_GetSceneTypeConst($iSceneType)
    Switch $iSceneType
        Case $SCENE_TYPE_SCHOOL
            Return "$SCENE_TYPE_SCHOOL"
        Case $SCENE_TYPE_STAFF_ROOM
            Return "$SCENE_TYPE_STAFF_ROOM"
        Case $SCENE_TYPE_HOME
            Return "$SCENE_TYPE_HOME"
    EndSwitch
    Return String($iSceneType)
EndFunc

Func NodeEditor_GetTypeConst($iType)
    Switch $iType
        Case $SCENE_PATH_NODE_TYPE_INTEREST
            Return ""    ; valeur par defaut, ne pas l'ecrire
        Case $SCENE_PATH_NODE_TYPE_WAYPOINT
            Return "$SCENE_PATH_NODE_TYPE_WAYPOINT"
        Case $SCENE_PATH_NODE_TYPE_EXIT
            Return "$SCENE_PATH_NODE_TYPE_EXIT"
    EndSwitch
    Return String($iType)
EndFunc

; Compte les voisins d'un node (degree).
Func NodeEditor_CountNeighbors($iSceneType, $iNodeId)
    Local $iCapacity = ScenePath_GetCapacity()
    Local $iCount = 0
    For $i = 1 To $iCapacity
        If $g_aScenePathLinks[$iSceneType][$iNodeId][$i] <> 0 Then $iCount += 1
    Next
    Return $iCount
EndFunc

; Liste compacte des voisins ("3, 7, 18").
Func NodeEditor_BuildNeighborList($iSceneType, $iNodeId)
    Local $iCapacity = ScenePath_GetCapacity()
    Local $sList = ""
    For $i = 1 To $iCapacity
        If $g_aScenePathLinks[$iSceneType][$iNodeId][$i] = 0 Then ContinueLoop
        If $sList <> "" Then $sList &= ", "
        $sList &= String($i)
    Next
    If $sList = "" Then Return "(aucun)"
    Return $sList
EndFunc

;--- Operations sur les nodes ----------------------------------------------

Func NodeEditor_AddNode($iSceneType, $iWorldX, $iWorldY)
    Local $iSlot = NodeEditor_FirstFreeSlot($iSceneType)
    ; Le marker (raw=0,0) signale un slot vide. Pour SCHOOL le storage est
    ; relatif a la classroom, donc on verifie la valeur APRES soustraction
    ; eventuelle de l'offset avant de decaler d'un pixel.
    Local $iCheckX = $iWorldX
    Local $iCheckY = $iWorldY
    If $iSceneType = $SCENE_TYPE_SCHOOL Then
        $iCheckX -= $g_tScene[$SCENE_ACTIVE_ROOM_X]
        $iCheckY -= $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    EndIf
    If $iCheckX = 0 And $iCheckY = 0 Then
        $iWorldX += 1
        $iWorldY += 1
    EndIf
    ScenePath_SetNodeWorldPos($iSceneType, $iSlot, $iWorldX, $iWorldY, $SCENE_PATH_NODE_TYPE_INTEREST)
    Return $iSlot
EndFunc

Func NodeEditor_DeleteNode($iSceneType, $iNodeId)
    If $iNodeId < 1 Then Return
    Local $iCapacity = ScenePath_GetCapacity()
    If $iNodeId > $iCapacity Then Return

    ; Retire toutes les liaisons.
    For $i = 1 To $iCapacity
        $g_aScenePathLinks[$iSceneType][$iNodeId][$i] = 0
        $g_aScenePathLinks[$iSceneType][$i][$iNodeId] = 0
    Next

    ; Reset position + type (la convention "(0,0) = vide" reprend).
    $g_aScenePathNodeWorldX[$iSceneType][$iNodeId] = 0
    $g_aScenePathNodeWorldY[$iSceneType][$iNodeId] = 0
    $g_aScenePathNodeType[$iSceneType][$iNodeId] = $SCENE_PATH_NODE_TYPE_INTEREST
EndFunc

Func NodeEditor_CycleNodeType($iSceneType, $iNodeId)
    If $iNodeId < 1 Then Return
    Local $iType = $g_aScenePathNodeType[$iSceneType][$iNodeId]
    $iType = Mod($iType + 1, 3)
    $g_aScenePathNodeType[$iSceneType][$iNodeId] = $iType
EndFunc

; Toggle le lien bidirectionnel A <-> B.
Func NodeEditor_ToggleLink($iSceneType, $iNodeA, $iNodeB)
    If $iNodeA = $iNodeB Or $iNodeA < 1 Or $iNodeB < 1 Then Return
    Local $iCapacity = ScenePath_GetCapacity()
    If $iNodeA > $iCapacity Or $iNodeB > $iCapacity Then Return

    Local $iCurrent = $g_aScenePathLinks[$iSceneType][$iNodeA][$iNodeB]
    Local $iNew = ($iCurrent <> 0 ? 0 : 1)
    $g_aScenePathLinks[$iSceneType][$iNodeA][$iNodeB] = $iNew
    $g_aScenePathLinks[$iSceneType][$iNodeB][$iNodeA] = $iNew
EndFunc

;--- Mode PLACE_POINT ------------------------------------------------------

; $bWarp = True (defaut) pour le mode "deplacer un point existant" (Enter) :
; le curseur saute a la position courante du node selectionne pour eviter la
; traversee d'ecran. False pour Insert (le node vient juste d'etre cree a la
; position du curseur, donc le warp ferait un aller-retour visuel inutile).
Func NodeEditor_BeginPlacePoint($bWarp = True)
    If $g_iNodeEditorSelectedNode < 1 Then Return
    $g_iNodeEditorMode = $NE_MODE_PLACE_POINT
    If Not $bWarp Then Return

    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    If Not ScenePath_IsNodeEmpty($iSceneType, $g_iNodeEditorSelectedNode) Then
        Local $iWX = ScenePath_GetNodeWorldX($iSceneType, $g_iNodeEditorSelectedNode)
        Local $iWY = ScenePath_GetNodeWorldY($iSceneType, $g_iNodeEditorSelectedNode)
        EditorCommon_WarpCursorToWorldPoint($iWX, $iWY)
    EndIf
EndFunc

Func NodeEditor_CommitPlacePoint($iWorldX, $iWorldY)
    If $g_iNodeEditorSelectedNode < 1 Then Return
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    ; Le marker (0,0) est reserve aux slots vides : si l'utilisateur clique
    ; pile sur l'origine relative de la classroom (cas SCHOOL) ou monde, on
    ; decale d'un pixel pour ne pas etre confondu avec un slot libre.
    Local $iCheckX = $iWorldX
    Local $iCheckY = $iWorldY
    If $iSceneType = $SCENE_TYPE_SCHOOL Then
        $iCheckX -= $g_tScene[$SCENE_ACTIVE_ROOM_X]
        $iCheckY -= $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    EndIf
    If $iCheckX = 0 And $iCheckY = 0 Then
        $iWorldX += 1
        $iWorldY += 1
    EndIf
    ScenePath_SetNodeWorldPos($iSceneType, $g_iNodeEditorSelectedNode, $iWorldX, $iWorldY, $g_aScenePathNodeType[$iSceneType][$g_iNodeEditorSelectedNode])
    $g_iNodeEditorMode = $NE_MODE_NAVIGATE
EndFunc

;--- Mode EDIT_LABEL -------------------------------------------------------

Func NodeEditor_BeginEditLabel()
    If $g_iNodeEditorSelectedNode < 1 Then Return
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    $g_iNodeEditorMode = $NE_MODE_EDIT_LABEL
    EditorCommon_BeginTextEdit(ScenePath_GetNodeName($iSceneType, $g_iNodeEditorSelectedNode))
EndFunc

Func NodeEditor_CommitEditLabel()
    If $g_iNodeEditorSelectedNode >= 1 Then
        Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
        ScenePath_SetNodeName($iSceneType, $g_iNodeEditorSelectedNode, EditorCommon_GetTextBuffer())
    EndIf
    EditorCommon_BeginTextEdit("")
    $g_iNodeEditorMode = $NE_MODE_NAVIGATE
EndFunc

;--- Export -----------------------------------------------------------------

; Sanitise un label pour qu'il soit utilisable comme suffixe de variable AutoIt
; (uppercase, remplace tout non-[A-Z0-9_] par _).
Func NodeEditor_SanitizeLabel($sLabel)
    Local $sUp = StringUpper($sLabel)
    Local $sOut = ""
    For $i = 1 To StringLen($sUp)
        Local $iAsc = Asc(StringMid($sUp, $i, 1))
        Local $bOk = (($iAsc >= 0x41 And $iAsc <= 0x5A) Or ($iAsc >= 0x30 And $iAsc <= 0x39) Or $iAsc = 0x5F)
        $sOut &= ($bOk ? StringMid($sUp, $i, 1) : "_")
    Next
    Return $sOut
EndFunc

; Renvoie la reference Au3 a utiliser pour designer le node $iId dans l'export :
; - global $<SCENE>_PATH_NODE_<LABEL> si labelise
; - local $iNode_<id> sinon (declaree dans le bloc emis par BuildExportString)
Func NodeEditor_GetNodeReference($iSceneType, $iId)
    Local $sLabel = ScenePath_GetNodeName($iSceneType, $iId)
    If $sLabel = "" Then
        Return "$iNode_" & $iId
    EndIf
    Return "$" & NodeEditor_GetSceneName($iSceneType) & "_PATH_NODE_" & NodeEditor_SanitizeLabel($sLabel)
EndFunc

Func NodeEditor_BuildExportString($iSceneType)
    Local $iCapacity = ScenePath_GetCapacity()
    Local $sScene = NodeEditor_GetSceneTypeConst($iSceneType)
    Local $sOut = "    ; === " & NodeEditor_GetSceneName($iSceneType) & " === (NodeEditor F8 export)" & @CRLF
    $sOut &= "    ; Les nodes labelises requierent une declaration globale" & @CRLF
    $sOut &= "    ;   Global $" & NodeEditor_GetSceneName($iSceneType) & "_PATH_NODE_<LABEL> = 0" & @CRLF
    $sOut &= "    ; hors de cette fonction. Les anonymes restent locaux." & @CRLF
    $sOut &= @CRLF

    ; Pass 1 : collecte des (lhs, rhs) et calcul de la largeur max du lhs pour
    ; aligner les "=" sur toutes les lignes.
    Local $aLhs[0]
    Local $aRhs[0]
    Local $iMaxLhs = 0
    For $i = 1 To $iCapacity
        If Not NodeEditor_IsNodeOccupied($iSceneType, $i) Then ContinueLoop
        Local $iX = $g_aScenePathNodeWorldX[$iSceneType][$i]
        Local $iY = $g_aScenePathNodeWorldY[$iSceneType][$i]
        Local $iType = $g_aScenePathNodeType[$iSceneType][$i]
        Local $sLabel = ScenePath_GetNodeName($iSceneType, $i)
        Local $sLabelArg = '"' & NodeEditor_SanitizeLabel($sLabel) & '"'
        Local $sTypeArg = NodeEditor_GetTypeConst($iType)
        Local $sLhs
        If $sLabel = "" Then
            $sLhs = "Local $iNode_" & $i
        Else
            $sLhs = "$" & NodeEditor_GetSceneName($iSceneType) & "_PATH_NODE_" & NodeEditor_SanitizeLabel($sLabel)
        EndIf
        Local $sCall = "ScenePath_AddNamedNode(" & $sScene & ", " & $iX & ", " & $iY & ", " & $sLabelArg
        If $sTypeArg <> "" Then $sCall &= ", " & $sTypeArg
        $sCall &= ")"

        Local $iCount = UBound($aLhs)
        ReDim $aLhs[$iCount + 1]
        ReDim $aRhs[$iCount + 1]
        $aLhs[$iCount] = $sLhs
        $aRhs[$iCount] = $sCall
        If StringLen($sLhs) > $iMaxLhs Then $iMaxLhs = StringLen($sLhs)
    Next

    ; Pass 2 : emission avec lhs left-justified sur $iMaxLhs caracteres pour
    ; aligner les "=" verticalement.
    Local $sFmt = "%-" & $iMaxLhs & "s = %s" & @CRLF
    For $i = 0 To UBound($aLhs) - 1
        $sOut &= "    " & StringFormat($sFmt, $aLhs[$i], $aRhs[$i])
    Next

    $sOut &= @CRLF
    For $i = 1 To $iCapacity
        For $j = $i + 1 To $iCapacity
            If $g_aScenePathLinks[$iSceneType][$i][$j] = 0 Then ContinueLoop
            $sOut &= "    ScenePath_AddLink(" & $sScene & ", " & NodeEditor_GetNodeReference($iSceneType, $i) & ", " & NodeEditor_GetNodeReference($iSceneType, $j) & ")" & @CRLF
        Next
    Next

    Return $sOut
EndFunc

Func NodeEditor_DoExport()
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    Local $sOut = NodeEditor_BuildExportString($iSceneType)
    If $sOut = "" Then
        $g_sNodeEditorStatus = "rien a exporter"
        Return
    EndIf

    ClipPut($sOut)
    Local $hFile = FileOpen(Game_ProjectPath($NE_EXPORT_PATH), 2 + 8)
    If $hFile <> -1 Then
        FileWrite($hFile, $sOut)
        FileClose($hFile)
        $g_sNodeEditorStatus = "exporte (clip + " & $NE_EXPORT_PATH & ")"
    Else
        $g_sNodeEditorStatus = "exporte (clip seulement)"
    EndIf
EndFunc

;--- Input keyboard --------------------------------------------------------

Func NodeEditor_HandleKeyboard()
    Local $bF8 = Input_IsKeyDown(0x77)
    Local $bF8Edge = ($bF8 And Not $g_bNEKeyF8Down)
    $g_bNEKeyF8Down = $bF8
    If $bF8Edge Then
        NodeEditor_Toggle()
        Return $g_bNodeEditorEnabled
    EndIf

    If Not $g_bNodeEditorEnabled Then Return False

    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    Local $bEscEdge = EditorCommon_DetectEscEdge()

    ; Mode EDIT_LABEL : delegue la saisie texte a EditorCommon. Reagit
    ; uniquement au statut de retour (commit / cancel) et bloque le reste
    ; des raccourcis pour eviter la collision avec les lettres saisies.
    If $g_iNodeEditorMode = $NE_MODE_EDIT_LABEL Then
        Local $iStatus = EditorCommon_HandleTextInput($bEscEdge)
        If $iStatus = $EDITOR_INPUT_COMMITTED Then
            NodeEditor_CommitEditLabel()
        ElseIf $iStatus = $EDITOR_INPUT_CANCELLED Then
            $g_iNodeEditorMode = $NE_MODE_NAVIGATE
        EndIf
        Return True
    EndIf

    Local $bH = Input_IsKeyDown(0x48)
    If $bH And Not $g_bNEKeyHDown Then
        $g_bNodeEditorHelpVisible = Not $g_bNodeEditorHelpVisible
    EndIf
    $g_bNEKeyHDown = $bH

    ; Sortie de sous-mode via ²
    If $bEscEdge And $g_iNodeEditorMode <> $NE_MODE_NAVIGATE Then
        $g_iNodeEditorMode = $NE_MODE_NAVIGATE
        Return True
    EndIf

    Local $bUp = Input_IsKeyDown(0x26)
    If $bUp And Not $g_bNEKeyUpDown Then
        Local $iNext = NodeEditor_NextOccupiedNode($iSceneType, $g_iNodeEditorSelectedNode, -1)
        If $iNext > 0 Then $g_iNodeEditorSelectedNode = $iNext
    EndIf
    $g_bNEKeyUpDown = $bUp

    Local $bDown = Input_IsKeyDown(0x28)
    If $bDown And Not $g_bNEKeyDownDown Then
        Local $iNext = NodeEditor_NextOccupiedNode($iSceneType, $g_iNodeEditorSelectedNode, 1)
        If $iNext > 0 Then $g_iNodeEditorSelectedNode = $iNext
    EndIf
    $g_bNEKeyDownDown = $bDown

    Local $bIns = Input_IsKeyDown(0x2D)
    If $bIns And Not $g_bNEKeyInsertDown Then
        ; Ajoute le node a la position du curseur. Si le curseur est hors du
        ; game view (panneau, hors fenetre), on tombe sur le centre du game view.
        Local $bInGame = EditorCommon_UpdateMousePosition()
        Local $iWX, $iWY
        If $bInGame Then
            $iWX = Render_ScreenToWorldX($g_tEngine[$ENGINE_MOUSE_X])
            $iWY = Render_ScreenToWorldY($g_tEngine[$ENGINE_MOUSE_Y])
        Else
            $iWX = Render_ScreenToWorldX(Int($g_tEngine[$ENGINE_LOGICAL_WIDTH] / 2))
            $iWY = Render_ScreenToWorldY(Int($g_tEngine[$ENGINE_LOGICAL_HEIGHT] / 2))
        EndIf
        Local $iSlot = NodeEditor_AddNode($iSceneType, $iWX, $iWY)
        $g_iNodeEditorSelectedNode = $iSlot
        ; PLACE_POINT sans warp : le node est deja sous le curseur, le clic
        ; suivant commit/refine la position.
        NodeEditor_BeginPlacePoint(False)
    EndIf
    $g_bNEKeyInsertDown = $bIns

    Local $bDel = Input_IsKeyDown(0x2E)
    If $bDel And Not $g_bNEKeyDeleteDown And $g_iNodeEditorSelectedNode >= 1 Then
        ; On garde la position visuelle dans la liste : apres suppression, le
        ; node qui prend la place du supprime est selectionne. Si le supprime
        ; etait le dernier, fallback sur le nouveau dernier.
        Local $iRow = NodeEditor_FindNodeRow($iSceneType, $g_iNodeEditorSelectedNode)
        NodeEditor_DeleteNode($iSceneType, $g_iNodeEditorSelectedNode)
        $g_iNodeEditorSelectedNode = NodeEditor_NodeAtRowOrLast($iSceneType, $iRow)
        $g_iNodeEditorMode = $NE_MODE_NAVIGATE
    EndIf
    $g_bNEKeyDeleteDown = $bDel

    Local $bTab = Input_IsKeyDown(0x09)
    If $bTab And Not $g_bNEKeyTabDown And $g_iNodeEditorSelectedNode >= 1 Then
        NodeEditor_CycleNodeType($iSceneType, $g_iNodeEditorSelectedNode)
    EndIf
    $g_bNEKeyTabDown = $bTab

    Local $bEnter = Input_IsKeyDown(0x0D)
    If $bEnter And Not $g_bEditorKeyEnterDown And $g_iNodeEditorSelectedNode >= 1 Then
        NodeEditor_BeginPlacePoint()
    EndIf
    $g_bEditorKeyEnterDown = $bEnter

    Local $bL = Input_IsKeyDown(0x4C)
    If $bL And Not $g_bNEKeyLDown And $g_iNodeEditorSelectedNode >= 1 Then
        If $g_iNodeEditorMode = $NE_MODE_LINK Then
            $g_iNodeEditorMode = $NE_MODE_NAVIGATE
        Else
            $g_iNodeEditorMode = $NE_MODE_LINK
        EndIf
    EndIf
    $g_bNEKeyLDown = $bL

    Local $bN = Input_IsKeyDown(0x4E)
    If $bN And Not $g_bNEKeyNDown And $g_iNodeEditorSelectedNode >= 1 Then
        NodeEditor_BeginEditLabel()
    EndIf
    $g_bNEKeyNDown = $bN

    Local $bF9 = Input_IsKeyDown(0x78)
    If $bF9 And Not $g_bNEKeyExportDown Then
        NodeEditor_DoExport()
    EndIf
    $g_bNEKeyExportDown = $bF9

    Return True
EndFunc

;--- Input mouse -----------------------------------------------------------

Func NodeEditor_HandleMouse()
    If Not $g_bNodeEditorEnabled Then Return False

    EditorCommon_UpdateMousePosition()

    Local $bLeft = Input_IsKeyDown(0x01)
    Local $bRight = Input_IsKeyDown(0x02)
    Local $bLeftEdge = ($bLeft And Not $g_bNEKeyMouseLeftDown)
    Local $bRightEdge = ($bRight And Not $g_bNEKeyMouseRightDown)
    $g_bNEKeyMouseLeftDown = $bLeft
    $g_bNEKeyMouseRightDown = $bRight

    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    If $bRightEdge And $g_iNodeEditorMode = $NE_MODE_NAVIGATE Then
        Local $iHoveredRight = ScenePath_GetHoveredNode($iSceneType)
        If $iHoveredRight > 0 Then
            NodeEditor_MoveTeacherToNode($iSceneType, $iHoveredRight)
        EndIf
        Return True
    EndIf

    If Not $bLeftEdge Then Return True

    Switch $g_iNodeEditorMode
        Case $NE_MODE_PLACE_POINT
            Local $iWX = Render_ScreenToWorldX($g_tEngine[$ENGINE_MOUSE_X])
            Local $iWY = Render_ScreenToWorldY($g_tEngine[$ENGINE_MOUSE_Y])
            NodeEditor_CommitPlacePoint($iWX, $iWY)
            Return True

        Case $NE_MODE_LINK
            Local $iHovered = ScenePath_GetHoveredNode($iSceneType)
            If $iHovered > 0 And $iHovered <> $g_iNodeEditorSelectedNode Then
                NodeEditor_ToggleLink($iSceneType, $g_iNodeEditorSelectedNode, $iHovered)
            EndIf
            Return True

        Case Else
            ; NAVIGATE : selectionner le node sous le curseur (si dans le monde),
            ; sinon selectionner via la liste de gauche.
            Local $iHovered = ScenePath_GetHoveredNode($iSceneType)
            If $iHovered > 0 Then
                $g_iNodeEditorSelectedNode = $iHovered
                Return True
            EndIf
            NodeEditor_HandleListClick($iSceneType)
            Return True
    EndSwitch
EndFunc

Func NodeEditor_HandleListClick($iSceneType)
    Local $iMx = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMy = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iListX = $EDITOR_PANEL_PAD
    Local $iListY = $EDITOR_PANEL_PAD
    Local $iListW = $EDITOR_PANEL_LEFT_W
    Local $iListBottom = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $EDITOR_PANEL_BOTTOM_H - $EDITOR_PANEL_PAD
    If Not HitTest_PointInRectWH($iMx, $iMy, $iListX, $iListY, $iListW, $iListBottom - $iListY) Then Return

    Local $iLine = Int(($iMy - $iListY - 12) / $EDITOR_LIST_LINE_H)
    If $iLine < 0 Then Return

    ; Mappe la ligne visible vers le Nieme node occupe (en tenant compte du scroll).
    Local $iCapacity = ScenePath_GetCapacity()
    Local $iVisibleSkipped = 0
    For $i = 1 To $iCapacity
        If Not NodeEditor_IsNodeOccupied($iSceneType, $i) Then ContinueLoop
        If $iVisibleSkipped < $g_iNodeEditorListScrollTop Then
            $iVisibleSkipped += 1
            ContinueLoop
        EndIf
        If $iLine = 0 Then
            $g_iNodeEditorSelectedNode = $i
            Return
        EndIf
        $iLine -= 1
    Next
EndFunc

Func NodeEditor_MoveTeacherToNode($iSceneType, $iNodeId)
    If $iNodeId <= 0 Then
        Return False
    EndIf
    If Teacher_HasSpecialAnimation() Then
        $g_sNodeEditorStatus = "James est occupe"
        Return False
    EndIf
    If Not ScenePath_BuildTeacherPathToNode($iSceneType, $iNodeId) Then
        $g_sNodeEditorStatus = "Aucun chemin vers le node"
        Return False
    EndIf
    $g_iNodeEditorSelectedNode = $iNodeId
    $g_sNodeEditorStatus = "James se deplace vers le node " & String($iNodeId)
    Return True
EndFunc

;--- Render overlay --------------------------------------------------------

Func NodeEditor_Render($hGraphics)
    If Not $g_bNodeEditorEnabled Or $hGraphics = 0 Then Return
    If $g_iNodeEditorMode = $NE_MODE_PLACE_POINT Then
        NodeEditor_DrawWorldOverlay($hGraphics)
        EditorCommon_DrawCrosshair($hGraphics)
        EditorCommon_DrawBadge($hGraphics, "[F8 NODES " & NodeEditor_GetModeName() & "]")
        Return
    EndIf
    NodeEditor_DrawWorldOverlay($hGraphics)
    NodeEditor_DrawListPanel($hGraphics)
    NodeEditor_DrawEditPanel($hGraphics)
    If $g_bNodeEditorHelpVisible Then
        NodeEditor_DrawHelpPanel($hGraphics)
    EndIf
    EditorCommon_DrawBadge($hGraphics, "[F8 NODES " & NodeEditor_GetModeName() & "]")
EndFunc

Func NodeEditor_GetModeName()
    Switch $g_iNodeEditorMode
        Case $NE_MODE_NAVIGATE
            Return "NAVIGATE"
        Case $NE_MODE_PLACE_POINT
            Return "PLACE POINT"
        Case $NE_MODE_LINK
            Return "LINK"
        Case $NE_MODE_EDIT_LABEL
            Return "EDIT LABEL"
    EndSwitch
    Return ""
EndFunc

; Surimpression dans le monde : marqueur sur le node selectionne, et en mode
; LINK, lignes vers tous les voisins (vert) plus une ligne candidate vers le
; node hovere (gris).
Func NodeEditor_DrawWorldOverlay($hGraphics)
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    Local $iSel = $g_iNodeEditorSelectedNode
    If $iSel < 1 Or Not NodeEditor_IsNodeOccupied($iSceneType, $iSel) Then Return

    Local $iSelX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $iSel))
    Local $iSelY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $iSel))

    ; Anneau de selection.
    Local $hPenSel = _GDIPlus_PenCreate($NE_SELECTED_COLOR, 2)
    If $hPenSel <> 0 Then
        _GDIPlus_GraphicsDrawEllipse($hGraphics, $iSelX - 6, $iSelY - 6, 12, 12, $hPenSel)
        _GDIPlus_PenDispose($hPenSel)
    EndIf

    If $g_iNodeEditorMode = $NE_MODE_LINK Then
        Local $iCapacity = ScenePath_GetCapacity()
        Local $hPenExisting = _GDIPlus_PenCreate($NE_LINK_EXISTING_COLOR, 2)
        If $hPenExisting <> 0 Then
            For $i = 1 To $iCapacity
                If $g_aScenePathLinks[$iSceneType][$iSel][$i] = 0 Then ContinueLoop
                Local $iX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $i))
                Local $iY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $i))
                _GDIPlus_GraphicsDrawLine($hGraphics, $iSelX, $iSelY, $iX, $iY, $hPenExisting)
            Next
            _GDIPlus_PenDispose($hPenExisting)
        EndIf

        Local $iHovered = ScenePath_GetHoveredNode($iSceneType)
        If $iHovered > 0 And $iHovered <> $iSel Then
            Local $iAlreadyLinked = ($g_aScenePathLinks[$iSceneType][$iSel][$iHovered] <> 0)
            Local $iColor = ($iAlreadyLinked ? $NE_LINK_EXISTING_COLOR : $NE_LINK_CANDIDATE_COLOR)
            Local $hPenC = _GDIPlus_PenCreate($iColor, 2)
            If $hPenC <> 0 Then
                Local $iX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $iHovered))
                Local $iY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $iHovered))
                _GDIPlus_GraphicsDrawLine($hGraphics, $iSelX, $iSelY, $iX, $iY, $hPenC)
                _GDIPlus_PenDispose($hPenC)
            EndIf
        EndIf
    EndIf
EndFunc

Func NodeEditor_DrawListPanel($hGraphics)
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    Local $iX = $EDITOR_PANEL_PAD
    Local $iY = $EDITOR_PANEL_PAD
    Local $iW = $EDITOR_PANEL_LEFT_W
    Local $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $EDITOR_PANEL_BOTTOM_H - ($EDITOR_PANEL_PAD * 2)

    EditorCommon_FillRect($hGraphics, $iX, $iY, $iW, $iH, $EDITOR_BG_COLOR)

    ; Comptage des nodes occupes pour le header.
    Local $iCapacity = ScenePath_GetCapacity()
    Local $iCount = 0
    For $i = 1 To $iCapacity
        If NodeEditor_IsNodeOccupied($iSceneType, $i) Then $iCount += 1
    Next

    EditorCommon_DrawText($hGraphics, "NODES " & NodeEditor_GetSceneName($iSceneType) & " (" & $iCount & ")", $iX + 4, $iY + 2)

    ; Auto-scroll : assure que le node selectionne reste visible.
    Local $iVisibleRows = Int(($iH - 14) / $EDITOR_LIST_LINE_H)
    If $iVisibleRows < 1 Then $iVisibleRows = 1

    Local $iSelRow = NodeEditor_FindNodeRow($iSceneType, $g_iNodeEditorSelectedNode)
    If $iSelRow >= 0 Then
        If $iSelRow < $g_iNodeEditorListScrollTop Then
            $g_iNodeEditorListScrollTop = $iSelRow
        ElseIf $iSelRow >= $g_iNodeEditorListScrollTop + $iVisibleRows Then
            $g_iNodeEditorListScrollTop = $iSelRow - $iVisibleRows + 1
        EndIf
    EndIf

    Local $iLineY = $iY + 14
    Local $iSkipped = 0
    For $i = 1 To $iCapacity
        If Not NodeEditor_IsNodeOccupied($iSceneType, $i) Then ContinueLoop
        If $iSkipped < $g_iNodeEditorListScrollTop Then
            $iSkipped += 1
            ContinueLoop
        EndIf
        If $iLineY + $EDITOR_LIST_LINE_H > $iY + $iH Then ExitLoop

        If $i = $g_iNodeEditorSelectedNode Then
            EditorCommon_FillRect($hGraphics, $iX + 1, $iLineY + 3, $iW - 2, $EDITOR_LIST_LINE_H, $EDITOR_HIGHLIGHT_COLOR)
        EndIf

        Local $sType = NodeEditor_GetTypeName($g_aScenePathNodeType[$iSceneType][$i])
        Local $iWX = ScenePath_GetNodeWorldX($iSceneType, $i)
        Local $iWY = ScenePath_GetNodeWorldY($iSceneType, $i)
        Local $iDeg = NodeEditor_CountNeighbors($iSceneType, $i)
        Local $sLine = "[" & $i & "] " & StringLeft($sType, 1) & " " & $iWX & "," & $iWY & " d" & $iDeg
        EditorCommon_DrawText($hGraphics, $sLine, $iX + 3, $iLineY)
        $iLineY += $EDITOR_LIST_LINE_H
    Next
EndFunc

Func NodeEditor_FindNodeRow($iSceneType, $iNodeId)
    If $iNodeId < 1 Then Return -1
    Local $iCapacity = ScenePath_GetCapacity()
    Local $iRow = 0
    For $i = 1 To $iCapacity
        If Not NodeEditor_IsNodeOccupied($iSceneType, $i) Then ContinueLoop
        If $i = $iNodeId Then Return $iRow
        $iRow += 1
    Next
    Return -1
EndFunc

; Retourne le node id correspondant a la position visuelle $iRow (0-based)
; dans la liste des nodes occupes, ou le dernier de la liste si $iRow depasse.
; Retourne 0 si aucun node occupe.
Func NodeEditor_NodeAtRowOrLast($iSceneType, $iRow)
    Local $iCapacity = ScenePath_GetCapacity()
    Local $iCurrentRow = 0
    Local $iLastOccupied = 0
    For $i = 1 To $iCapacity
        If Not NodeEditor_IsNodeOccupied($iSceneType, $i) Then ContinueLoop
        $iLastOccupied = $i
        If $iCurrentRow = $iRow Then Return $i
        $iCurrentRow += 1
    Next
    Return $iLastOccupied
EndFunc

Func NodeEditor_DrawEditPanel($hGraphics)
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iX = $EDITOR_PANEL_PAD
    Local $iY = $iLogicalH - $EDITOR_PANEL_BOTTOM_H - $EDITOR_PANEL_PAD
    Local $iW = $iLogicalW - ($EDITOR_PANEL_PAD * 2)
    Local $iH = $EDITOR_PANEL_BOTTOM_H

    EditorCommon_FillRect($hGraphics, $iX, $iY, $iW, $iH, $EDITOR_BG_COLOR)

    Local $iSel = $g_iNodeEditorSelectedNode
    If $iSel < 1 Or Not NodeEditor_IsNodeOccupied($iSceneType, $iSel) Then
        EditorCommon_DrawText($hGraphics, "aucun node (Insert pour ajouter)", $iX + 4, $iY + 2)
        Return
    EndIf

    Local $iWX = ScenePath_GetNodeWorldX($iSceneType, $iSel)
    Local $iWY = ScenePath_GetNodeWorldY($iSceneType, $iSel)
    Local $iType = $g_aScenePathNodeType[$iSceneType][$iSel]

    Local $sLabel = ScenePath_GetNodeName($iSceneType, $iSel)
    Local $sLabelDisplay = ($sLabel = "" ? "(sans nom)" : $sLabel)

    EditorCommon_DrawText($hGraphics, "node #" & $iSel & "  type=" & NodeEditor_GetTypeName($iType) & " (Tab pour cycler)", $iX + 4, $iY + 2)
    EditorCommon_DrawText($hGraphics, "x=" & $iWX & "  y=" & $iWY & "  (Enter pour deplacer)", $iX + 4, $iY + 14)
    EditorCommon_DrawText($hGraphics, "label : " & $sLabelDisplay & "  (N pour editer)", $iX + 4, $iY + 26)
    EditorCommon_DrawText($hGraphics, "voisins : " & NodeEditor_BuildNeighborList($iSceneType, $iSel), $iX + 4, $iY + 38)

    If $g_iNodeEditorMode = $NE_MODE_PLACE_POINT Then
        EditorCommon_DrawText($hGraphics, "clic dans la scene pour repositionner", $iX + 4, $iY + 54, $EDITOR_BADGE_COLOR)
    ElseIf $g_iNodeEditorMode = $NE_MODE_LINK Then
        EditorCommon_DrawText($hGraphics, "clic sur un autre node pour toggle le lien (L pour sortir)", $iX + 4, $iY + 54, $EDITOR_BADGE_COLOR)
    ElseIf $g_iNodeEditorMode = $NE_MODE_EDIT_LABEL Then
        EditorCommon_DrawText($hGraphics, "saisie label : " & EditorCommon_GetTextBuffer() & "_", $iX + 4, $iY + 54, $EDITOR_BADGE_COLOR)
    Else
        If $g_sNodeEditorStatus <> "" Then
            EditorCommon_DrawText($hGraphics, $g_sNodeEditorStatus, $iX + 4, $iY + 54, $EDITOR_BADGE_COLOR)
        EndIf
    EndIf
EndFunc

Func NodeEditor_DrawHelpPanel($hGraphics)
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iX = $iLogicalW - $EDITOR_PANEL_RIGHT_W - $EDITOR_PANEL_PAD
    Local $iY = $EDITOR_PANEL_PAD
    Local $iW = $EDITOR_PANEL_RIGHT_W

    Local $aRows[12][2] = [ _
            ["F8",         "toggle editeur"], _
            ["H",          "toggle aide"], _
            ["Up/Down",    "selection node"], _
            ["Insert",     "ajouter node"], _
            ["Suppr",      "retirer node"], _
            ["Tab",        "cycler type"], _
            ["Enter",      "deplacer (clic souris)"], _
            ["L",          "mode LINK (clic = toggle)"], _
            ["N",          "editer label (saisie texte)"], _
            ["²",          "annuler sous-mode"], _
            ["F9",         "export Au3"], _
            ["",           "Clic node = selection"] _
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
            If IsArray($aMeasure) Then $iDescW = Int($aMeasure[0])
            EditorCommon_DrawText($hGraphics, $sDesc, $iRightEdge - $iDescW, $iLineY, $EDITOR_TEXT_DIM_COLOR)
        EndIf
        $iLineY += $EDITOR_HELP_LINE_H
    Next
EndFunc

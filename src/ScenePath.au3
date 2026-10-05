#include-once

; Graphe de navigation des scenes (issue #492). Fonctions ScenePath_*
; extraites de main.au3 sans modification. Les globals ($g_aScenePath*) et
; constantes ($SCENE_PATH_*, $SCHOOL_PATH_NODE_*...) restent declares dans
; main.au3 (references aussi hors de ces fonctions) et sont vus au runtime.

Func ScenePath_ClearCurrentPath()
    $g_iSceneMovePathCount = 0
    $g_iSceneMovePathIndex = 0
EndFunc

Func ScenePath_AddCurrentPathPoint($iX, $iY)
    If $g_iSceneMovePathCount >= $SCENE_PATH_MAX_POINTS Then
        Return False
    EndIf

    $g_aSceneMovePath[$g_iSceneMovePathCount][0] = $iX
    $g_aSceneMovePath[$g_iSceneMovePathCount][1] = $iY
    $g_iSceneMovePathCount += 1
    Return True
EndFunc

; Nombre de slots nodes utilisables (les indices vont de 1 a ScenePath_GetCapacity()).
Func ScenePath_GetCapacity()
    Return UBound($g_aScenePathNodeWorldX, 2) - 1
EndFunc

; Garantit que les arrays peuvent stocker au moins $iMinNodes (croissance par chunks).
; Le tableau de noeuds (2D) est ReDim sur la derniere dim (preservation OK en AutoIt).
; Le tableau de liens (3D) est reconstruit a la main car ReDim ne preserve que la
; derniere dimension : on doit grandir les 2 dims node-side ensemble.
Func ScenePath_EnsureCapacity($iMinNodes)
    Local $iCurrent = ScenePath_GetCapacity()
    If $iMinNodes <= $iCurrent Then Return

    Local $iNew = $iCurrent
    If $iNew < 1 Then $iNew = 0
    While $iNew < $iMinNodes
        $iNew += $SCENE_PATH_NODE_CHUNK
    WEnd

    Local $iSceneCount = $SCENE_TYPE_HOME + 1
    ReDim $g_aScenePathNodeWorldX[$iSceneCount][$iNew + 1]
    ReDim $g_aScenePathNodeWorldY[$iSceneCount][$iNew + 1]
    ReDim $g_aScenePathNodeType[$iSceneCount][$iNew + 1]
    ReDim $g_aScenePathNodeName[$iSceneCount][$iNew + 1]

    Local $aNewLinks[$iSceneCount][$iNew + 1][$iNew + 1]
    For $s = 0 To $iSceneCount - 1
        For $i = 0 To $iCurrent
            For $j = 0 To $iCurrent
                $aNewLinks[$s][$i][$j] = $g_aScenePathLinks[$s][$i][$j]
            Next
        Next
    Next
    $g_aScenePathLinks = $aNewLinks
EndFunc

Func ScenePath_AddLink($iSceneType, $iNodeA, $iNodeB)
    Local $iMax = $iNodeA
    If $iNodeB > $iMax Then $iMax = $iNodeB
    ScenePath_EnsureCapacity($iMax)
    $g_aScenePathLinks[$iSceneType][$iNodeA][$iNodeB] = 1
    $g_aScenePathLinks[$iSceneType][$iNodeB][$iNodeA] = 1
EndFunc

Func ScenePath_SetNode($iSceneType, $iNodeId, $iX, $iY, $iNodeType = $SCENE_PATH_NODE_TYPE_INTEREST)
    ScenePath_EnsureCapacity($iNodeId)
    $g_aScenePathNodeWorldX[$iSceneType][$iNodeId] = $iX
    $g_aScenePathNodeWorldY[$iSceneType][$iNodeId] = $iY
    $g_aScenePathNodeType[$iSceneType][$iNodeId] = $iNodeType
EndFunc

; Coord monde absolue d'un node, recomposee a partir du storage. Pour SCHOOL,
; les nodes sont stockes en relatif a la classroom active : on ajoute l'offset
; $SCENE_ACTIVE_ROOM_X/Y a la lecture pour que le pathfinding et le rendering
; obtiennent la coord world reelle. Slot vide -> renvoie 0 (compatible avec
; les checks "(X=0 et Y=0) = vide" mais prefer ScenePath_IsNodeEmpty).
Func ScenePath_GetNodeWorldX($iSceneType, $iNodeId)
    Local $iRawX = $g_aScenePathNodeWorldX[$iSceneType][$iNodeId]
    Local $iRawY = $g_aScenePathNodeWorldY[$iSceneType][$iNodeId]
    If $iRawX = 0 And $iRawY = 0 Then Return 0
    If $iSceneType = $SCENE_TYPE_SCHOOL Then Return $iRawX + $g_tScene[$SCENE_ACTIVE_ROOM_X]
    Return $iRawX
EndFunc

Func ScenePath_GetNodeWorldY($iSceneType, $iNodeId)
    Local $iRawX = $g_aScenePathNodeWorldX[$iSceneType][$iNodeId]
    Local $iRawY = $g_aScenePathNodeWorldY[$iSceneType][$iNodeId]
    If $iRawX = 0 And $iRawY = 0 Then Return 0
    If $iSceneType = $SCENE_TYPE_SCHOOL Then Return $iRawY + $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    Return $iRawY
EndFunc

; Stocke un node a partir d'une coord world absolue (typiquement venue d'un
; clic souris dans l'editeur). Pour SCHOOL, soustrait l'offset classroom avant
; storage pour que la coord soit classroom-invariante.
Func ScenePath_SetNodeWorldPos($iSceneType, $iNodeId, $iWorldX, $iWorldY, $iNodeType = $SCENE_PATH_NODE_TYPE_INTEREST)
    If $iSceneType = $SCENE_TYPE_SCHOOL Then
        $iWorldX -= $g_tScene[$SCENE_ACTIVE_ROOM_X]
        $iWorldY -= $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    EndIf
    ScenePath_SetNode($iSceneType, $iNodeId, $iWorldX, $iWorldY, $iNodeType)
EndFunc

; Slot vide = (raw_x=0, raw_y=0). Convention partagee avec ScenePath_AddNamedNode.
Func ScenePath_IsNodeEmpty($iSceneType, $iNodeId)
    Return ($g_aScenePathNodeWorldX[$iSceneType][$iNodeId] = 0 _
            And $g_aScenePathNodeWorldY[$iSceneType][$iNodeId] = 0)
EndFunc

Func ScenePath_SetNodeName($iSceneType, $iNodeId, $sName)
    ScenePath_EnsureCapacity($iNodeId)
    $g_aScenePathNodeName[$iSceneType][$iNodeId] = String($sName)
EndFunc

Func ScenePath_GetNodeName($iSceneType, $iNodeId)
    If $iNodeId < 1 Or $iNodeId > ScenePath_GetCapacity() Then Return ""
    Return String($g_aScenePathNodeName[$iSceneType][$iNodeId])
EndFunc

; Ajoute un node dans le 1er slot libre de la scene (par convention "vide" =
; x=0 et y=0). Retourne l'ID assigne. Garantit la croissance de capacite si
; tous les slots existants sont occupes. Le label est optionnel : present, il
; sert a la fois pour l'export Au3 (forme nommee) et pour l'affichage F8.
Func ScenePath_AddNamedNode($iSceneType, $iX, $iY, $sName = "", $iNodeType = $SCENE_PATH_NODE_TYPE_INTEREST)
    Local $iCapacity = ScenePath_GetCapacity()
    For $i = 1 To $iCapacity
        If ScenePath_IsNodeEmpty($iSceneType, $i) Then
            ScenePath_SetNode($iSceneType, $i, $iX, $iY, $iNodeType)
            ScenePath_SetNodeName($iSceneType, $i, $sName)
            Return $i
        EndIf
    Next
    ; Aucun slot libre : on grandit, et on prend le 1er nouveau (= ancien capacity + 1).
    ScenePath_EnsureCapacity($iCapacity + 1)
    Local $iNewId = $iCapacity + 1
    ScenePath_SetNode($iSceneType, $iNewId, $iX, $iY, $iNodeType)
    ScenePath_SetNodeName($iSceneType, $iNewId, $sName)
    Return $iNewId
EndFunc

Func ScenePath_EnsureGraphsInitialized()
    If $g_bScenePathGraphsInitialized Then
        Return
    EndIf

    ; === STAFF_ROOM === ID assignes au runtime via AddNamedNode. L'ordre
    ; d'insertion fixe les IDs ; les variables globales nommees deviennent
    ; la seule source de verite pour les references depuis les cutscenes.
    ; Les waypoints intermediaires (PATH_11..19) n'ont pas de label car ils
    ; ne sont jamais references depuis les cutscenes : on capture juste leur
    ; ID dans des locales pour batir les liens.

     ; === STAFF_ROOM === (NodeEditor F8 export)
    ; Les nodes labelises requierent une declaration globale
    ;   Global $STAFF_ROOM_PATH_NODE_<LABEL> = 0
    ; hors de cette fonction. Les anonymes restent locaux.

    $STAFF_ROOM_PATH_NODE_SPAWN               = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 265, 103, "SPAWN")
    $STAFF_ROOM_PATH_NODE_REST_COUCH          = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 137, 131, "REST_COUCH")
    $STAFF_ROOM_PATH_NODE_REST_EXIT           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 142, 133, "REST_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR       = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 178, 131, "CORRECT_CHAIR")
    $STAFF_ROOM_PATH_NODE_CORRECT_EXIT        = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 182, 116, "CORRECT_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $STAFF_ROOM_PATH_NODE_COMPUTER            = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 239, 92, "COMPUTER")
    $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT       = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 255, 100, "COMPUTER_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $STAFF_ROOM_PATH_NODE_COMPUTER_WAIT_CHAIR = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 248, 93, "COMPUTER_WAIT_CHAIR")
    $STAFF_ROOM_PATH_NODE_GO_TO_CLASS         = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 252, 111, "GO_TO_CLASS")
    $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT    = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 273, 103, "GO_TO_CLASS_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $STAFF_ROOM_PATH_NODE_COFFEE              = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 295, 121, "COFFEE")
    $STAFF_ROOM_PATH_NODE_RANKING             = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 184, 110, "RANKING")
    $STAFF_ROOM_PATH_NODE_EINSTEIN            = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 124, 143, "EINSTEIN")
    $STAFF_ROOM_PATH_NODE_PEGGY               = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 192, 174, "PEGGY")
    $STAFF_ROOM_PATH_NODE_EDDY                = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 241, 120, "EDDY")
    Local $iNode_16                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 236, 153, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_17                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 204, 170, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_18                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 179, 185, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_19                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 137, 165, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_20                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 137, 147, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_21                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 196, 103, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_22                           = ScenePath_AddNamedNode($SCENE_TYPE_STAFF_ROOM, 227, 109, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)

    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $STAFF_ROOM_PATH_NODE_COFFEE)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $STAFF_ROOM_PATH_NODE_EDDY)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $iNode_21)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SPAWN, $iNode_22)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_COUCH, $STAFF_ROOM_PATH_NODE_REST_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $iNode_20)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $STAFF_ROOM_PATH_NODE_EINSTEIN)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_REST_EXIT, $iNode_21)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT, $iNode_21)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER, $STAFF_ROOM_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $STAFF_ROOM_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $STAFF_ROOM_PATH_NODE_EDDY)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT, $iNode_22)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $STAFF_ROOM_PATH_NODE_COFFEE)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $STAFF_ROOM_PATH_NODE_EDDY)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, $iNode_22)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COFFEE, $STAFF_ROOM_PATH_NODE_EDDY)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_EDDY, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_EDDY, $iNode_22)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_16, $iNode_17)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_17, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_18, $iNode_19)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_19, $iNode_20)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_20, $STAFF_ROOM_PATH_NODE_EINSTEIN)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_21, $iNode_22)
    ; Peggy (issue #688) : le node PEGGY etait orphelin, on le relie aux waypoints
    ; voisins pour que James puisse s'y rendre depuis le reste de la salle.
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_17, $STAFF_ROOM_PATH_NODE_PEGGY)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $iNode_18, $STAFF_ROOM_PATH_NODE_PEGGY)
    ; Tableau de liege (issue #618) : accessible depuis la sortie du canape et le
    ; waypoint central pour que James puisse s'y rendre depuis n'importe ou.
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_RANKING, $STAFF_ROOM_PATH_NODE_REST_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_RANKING, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT)
    ScenePath_AddLink($SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_RANKING, $iNode_21)


    ; === HOME === (NodeEditor F8 export)
    ; Les nodes labelises requierent une declaration globale
    ;   Global $HOME_PATH_NODE_<LABEL> = 0
    ; hors de cette fonction. Les anonymes restent locaux.

    $HOME_PATH_NODE_SPAWN               = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 34, $HOME_RENDER_Y + 27, "SPAWN")
    $HOME_PATH_NODE_COMPUTER            = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 120, $HOME_RENDER_Y + 31, "COMPUTER")
    $HOME_PATH_NODE_COMPUTER_EXIT       = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 132, $HOME_RENDER_Y + 38, "COMPUTER_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_COMPUTER_WAIT_CHAIR = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 132, $HOME_RENDER_Y + 38, "COMPUTER_WAIT_CHAIR", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_REST_COUCH          = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 153, $HOME_RENDER_Y + 42, "REST_COUCH")
    $HOME_PATH_NODE_REST_EXIT           = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 148, $HOME_RENDER_Y + 49, "REST_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_CORRECT_CHAIR       = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 99, $HOME_RENDER_Y + 64, "CORRECT_CHAIR")
    $HOME_PATH_NODE_CORRECT_CHAIR_EXIT  = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 106, $HOME_RENDER_Y + 47, "CORRECT_CHAIR_EXIT", $SCENE_PATH_NODE_TYPE_EXIT)
    $HOME_PATH_NODE_ENTER_BED           = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 49, $HOME_RENDER_Y + 33, "ENTER_BED")
    $HOME_PATH_NODE_BED                 = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 66, $HOME_RENDER_Y + 20, "BED")
    $HOME_PATH_NODE_INTERRUPTEUR        = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 40, $HOME_RENDER_Y + 25, "INTERRUPTEUR")
    $HOME_PATH_NODE_SDB                 = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 68, $HOME_RENDER_Y + 74, "SDB")
    $HOME_PATH_NODE_BAIGNOIRE           = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 27, $HOME_RENDER_Y + 76, "BAIGNOIRE")
    Local $iNode_14                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 71, $HOME_RENDER_Y + 47, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_15                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 109, $HOME_RENDER_Y + 29, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_16                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 79, $HOME_RENDER_Y + 11, "")
    Local $iNode_18                     = ScenePath_AddNamedNode($SCENE_TYPE_HOME, $HOME_RENDER_X + 87, $HOME_RENDER_Y + 54, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)

    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SPAWN, $HOME_PATH_NODE_ENTER_BED)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SPAWN, $HOME_PATH_NODE_INTERRUPTEUR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SPAWN, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER, $HOME_PATH_NODE_COMPUTER_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER, $HOME_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_COMPUTER_WAIT_CHAIR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_REST_COUCH)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_REST_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_COMPUTER_EXIT, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_REST_COUCH, $HOME_PATH_NODE_REST_EXIT)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT)
    ;ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $HOME_PATH_NODE_SDB)
    ;ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $iNode_14)
    ;ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT, $iNode_15)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_CORRECT_CHAIR_EXIT, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, $HOME_PATH_NODE_BED)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, $HOME_PATH_NODE_INTERRUPTEUR)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB, $HOME_PATH_NODE_BAIGNOIRE)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_14, $iNode_15)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_14, $iNode_18)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_15, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_HOME, $iNode_15, $iNode_18)

    ; Coords stockees en RELATIF a la classroom active : la coord world
    ; absolue est recomposee a la lecture via ScenePath_GetNodeWorldX/Y
    ; en ajoutant $g_tScene[$SCENE_ACTIVE_ROOM_X/Y]. Permet d'utiliser le
    ; meme jeu de nodes pour les 3 classrooms (room_1/2/3) du school.

    ; === SCHOOL === (NodeEditor F8 export)
    ; Les nodes labelises requierent une declaration globale
    ;   Global $SCHOOL_PATH_NODE_<LABEL> = 0
    ; hors de cette fonction. Les anonymes restent locaux.

    $SCHOOL_PATH_NODE_BACKBOARD         = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 102, 137, "BACKBOARD")
    $SCHOOL_PATH_NODE_DESKTOP           = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 110, 124, "DESKTOP")
    $SCHOOL_PATH_NODE_DOOR              = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 63, 91, "DOOR")
    $SCHOOL_PATH_NODE_ATTACK            = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 120, 131, "ATTACK")
    $SCHOOL_PATH_NODE_DOOR_EXT          = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 38, 64, "DOOR_EXT")
    $SCHOOL_PATH_NODE_JAMES_COULOIR     = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, -60, 113, "JAMES_COULOIR")
    $SCHOOL_PATH_NODE_BONJOUR           = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 92, 101, "BONJOUR")
    $SCHOOL_PATH_NODE_FOREIN_ASSISTANT  = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 75, 113, "FOREIN_ASSISTANT")
    $SCHOOL_PATH_NODE_STUDENT_LATE      = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 145, 116, "STUDENT_LATE")
    $SCHOOL_PATH_NODE_FRONT_TABLES      = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 155, 122, "FRONT_TABLES")
    $SCHOOL_PATH_NODE_WAIT_STUDENT      = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 99, 117, "WAIT_STUDENT")
    $SCHOOL_PATH_NODE_VIDEOPROJ         = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 164, 157, "VIDEOPROJ")
    Local $iNode_13                     = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 89, 105, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_14                     = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 109, 133, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_15                     = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 103, 107, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)
    Local $iNode_16                     = ScenePath_AddNamedNode($SCENE_TYPE_SCHOOL, 141, 129, "", $SCENE_PATH_NODE_TYPE_WAYPOINT)

    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DESKTOP, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DESKTOP, $SCHOOL_PATH_NODE_WAIT_STUDENT)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DESKTOP, $SCHOOL_PATH_NODE_DESKTOP)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR, $SCHOOL_PATH_NODE_DOOR_EXT)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR, $SCHOOL_PATH_NODE_BONJOUR)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, $iNode_14)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR_EXT, $SCHOOL_PATH_NODE_JAMES_COULOIR)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BONJOUR, $iNode_13)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BONJOUR, $iNode_15)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FOREIN_ASSISTANT, $SCHOOL_PATH_NODE_BACKBOARD)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FOREIN_ASSISTANT, $SCHOOL_PATH_NODE_DOOR)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FOREIN_ASSISTANT, $iNode_13)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FOREIN_ASSISTANT, $SCHOOL_PATH_NODE_WAIT_STUDENT)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_STUDENT_LATE, $iNode_15)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_STUDENT_LATE, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_STUDENT_LATE, $SCHOOL_PATH_NODE_FRONT_TABLES)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES, $iNode_16)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_VIDEOPROJ, $SCHOOL_PATH_NODE_BACKBOARD)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_VIDEOPROJ, $SCHOOL_PATH_NODE_ATTACK)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_WAIT_STUDENT, $iNode_13)
    ScenePath_AddLink($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_WAIT_STUDENT, $iNode_15)


    $g_bScenePathGraphsInitialized = True
EndFunc

Func ScenePath_GetClosestNode($iSceneType, $iWorldX, $iWorldY)
    ScenePath_EnsureGraphsInitialized()

    Local $iCapacity = ScenePath_GetCapacity()
    Local $iBestNode = 0
    Local $fBestDistance = 9999999
    For $i = 1 To $iCapacity
        If ScenePath_IsNodeEmpty($iSceneType, $i) Then
            ContinueLoop
        EndIf
        Local $iNodeX = ScenePath_GetNodeWorldX($iSceneType, $i)
        Local $iNodeY = ScenePath_GetNodeWorldY($iSceneType, $i)
        Local $fDeltaX = $iNodeX - $iWorldX
        Local $fDeltaY = $iNodeY - $iWorldY
        Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))
        If $fDistance < $fBestDistance Then
            $fBestDistance = $fDistance
            $iBestNode = $i
        EndIf
    Next
    Return $iBestNode
EndFunc

Func ScenePath_BuildTeacherPathToNode($iSceneType, $iTargetNodeId)
    ScenePath_ClearCurrentPath()
    ScenePath_EnsureGraphsInitialized()

    Local $iCapacity = ScenePath_GetCapacity()
    If $iTargetNodeId < 1 Or $iTargetNodeId > $iCapacity Then
        Return False
    EndIf

    Local $iStartNodeId = ScenePath_GetClosestNode($iSceneType, $g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y])
    If $iStartNodeId = 0 Then
        Return False
    EndIf
    If $iStartNodeId = $iTargetNodeId Then
        ScenePath_AddCurrentPathPoint(ScenePath_GetNodeWorldX($iSceneType, $iTargetNodeId), ScenePath_GetNodeWorldY($iSceneType, $iTargetNodeId))
        Return True
    EndIf

    Local $aPrev[$iCapacity + 1]
    Local $aVisited[$iCapacity + 1]
    Local $aDistance[$iCapacity + 1]
    For $i = 1 To $iCapacity
        $aDistance[$i] = 9999999
    Next
    $aDistance[$iStartNodeId] = 0

    While True
        Local $iCurrentNode = 0
        Local $fCurrentDistance = 9999999
        For $i = 1 To $iCapacity
            If $aVisited[$i] Then
                ContinueLoop
            EndIf
            If $aDistance[$i] < $fCurrentDistance Then
                $fCurrentDistance = $aDistance[$i]
                $iCurrentNode = $i
            EndIf
        Next

        If $iCurrentNode = 0 Then
            ExitLoop
        EndIf

        $aVisited[$iCurrentNode] = 1
        If $iCurrentNode = $iTargetNodeId Then
            ExitLoop
        EndIf

        For $i = 1 To $iCapacity
            If $g_aScenePathLinks[$iSceneType][$iCurrentNode][$i] = 0 Or $aVisited[$i] Then
                ContinueLoop
            EndIf

            Local $fDeltaX = ScenePath_GetNodeWorldX($iSceneType, $i) - ScenePath_GetNodeWorldX($iSceneType, $iCurrentNode)
            Local $fDeltaY = ScenePath_GetNodeWorldY($iSceneType, $i) - ScenePath_GetNodeWorldY($iSceneType, $iCurrentNode)
            Local $fLinkDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))
            Local $fNewDistance = $aDistance[$iCurrentNode] + $fLinkDistance
            If $fNewDistance < $aDistance[$i] Then
                $aDistance[$i] = $fNewDistance
                $aPrev[$i] = $iCurrentNode
            EndIf
        Next
    WEnd

    If Not $aVisited[$iTargetNodeId] Then
        Return False
    EndIf

    Local $aNodePath[$iCapacity + 1]
    Local $iNodePathCount = 0
    Local $iTraceNode = $iTargetNodeId
    While $iTraceNode <> 0
        $aNodePath[$iNodePathCount] = $iTraceNode
        $iNodePathCount += 1
        If $iTraceNode = $iStartNodeId Then
            ExitLoop
        EndIf
        $iTraceNode = $aPrev[$iTraceNode]
    WEnd

    For $i = $iNodePathCount - 2 To 0 Step -1
        Local $iNodeId = $aNodePath[$i]
        ScenePath_AddCurrentPathPoint(ScenePath_GetNodeWorldX($iSceneType, $iNodeId), ScenePath_GetNodeWorldY($iSceneType, $iNodeId))
    Next
    Return ($g_iSceneMovePathCount > 0)
EndFunc

Func ScenePath_GetHoveredNode($iSceneType)
    If Not NodeEditor_IsActive() Then
        Return 0
    EndIf

    ; Souris dans le repere de la zone de jeu (issue #1127).
    Local $iMouseX = 0, $iMouseY = 0
    If Not Input_GetGameMousePoint($iMouseX, $iMouseY) Then
        Return 0
    EndIf

    ScenePath_EnsureGraphsInitialized()

    Local $iCapacity = ScenePath_GetCapacity()
    Local $iHoverRadius = Render_ScaledSize($SCENE_PATH_DEBUG_HOVER_RADIUS)
    Local $iBestNode = 0
    Local $fBestDistance = 9999999
    For $i = 1 To $iCapacity
        If ScenePath_IsNodeEmpty($iSceneType, $i) Then
            ContinueLoop
        EndIf

        Local $iScreenX = Render_WorldToScreenX(ScenePath_GetNodeWorldX($iSceneType, $i))
        Local $iScreenY = Render_WorldToScreenY(ScenePath_GetNodeWorldY($iSceneType, $i))
        Local $fDeltaX = $iMouseX - $iScreenX
        Local $fDeltaY = $iMouseY - $iScreenY
        Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))
        If $fDistance <= $iHoverRadius And $fDistance < $fBestDistance Then
            $fBestDistance = $fDistance
            $iBestNode = $i
        EndIf
    Next

    Return $iBestNode
EndFunc

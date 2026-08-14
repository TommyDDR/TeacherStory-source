#include-once

; Mise en scene des skills « Un peu de sérieux ! » (US #916) et « Pichenette
; éducative » (US #918) -- ids $g_aSeriousSkillIds. Deux dernieres US en date de
; l'epic « animations des attaques de James », apres « Travail personnel » (#914).
;
; Les deux jouent la MEME sequence, a une chose pres : la teinte de l'entaille
; (rouge pour « Un peu de sérieux ! », l'orange source de l'effet pour
; « Pichenette éducative », cf. Serious_GetFxColor). Le reste -- descente dans la
; classe, file d'eleves, cadence, retour -- est commun.
;
; C'est la premiere mise en scene ou JAMES quitte la ligne de circulation et
; descend DANS la classe : il ne se plante pas au node ATTACK, il vient au
; contact. Un seul autre code du jeu fait deja marcher James dans la grille -- le
; ramassage d'objet (ClassroomObject.au3) --, dont ce module reprend le squelette
; de trajet a l'identique.
;
;   1. James rejoint le node FRONT_TABLES, la ligne de circulation devant le 1er
;      rang. Step bloquant, comme tout deplacement de cinematique.
;
;   2. Il longe cette ligne jusqu'a l'ALLEE libre la plus proche de l'eleve vise,
;      la descend, et s'arrete au niveau de sa RANGEE
;      ($TCS_MOVE_PATH + Serious_ResolveWalkPath). Une allee est une colonne SANS
;      table sur toute la hauteur : c'est la seule descendable. Le cas d'un eleve
;      au MILIEU d'une table de 3 se traite donc tout seul -- aucun de ses deux
;      cotes n'est libre, on prend le couloir de passage le plus court
;      (ClassroomNav_FindNearestAisleColumn), James ne traverse jamais un plateau.
;
;   3. Il se tourne vers l'eleve. L'orientation vient du point ou il FINIT par se
;      planter, pas du node qu'il a traverse -- meme regle que « Hurler le cours ».
;
;   4. Les eleves vises reagissent, un apres l'autre, a $SERIOUS_REACT_GAP_MS
;      d'intervalle : UNE entaille (Fx_Slices, $SERIOUS_SLICE_COUNT = 1), yeux
;      etonnes, bouche O et un gros hit. Pas de hop, contrairement a
;      « Enseigner » : les US n'en demandent pas.
;
;   5. Les degats suivent la regle generale de l'epic -- $ATTACK_FX_TO_LOSS_MS
;      apres la DERNIERE entaille, pas en meme temps qu'elles.
;
;   6. Retour : James remonte l'allee, repasse par FRONT_TABLES, puis regagne le
;      tableau. Le passage par FRONT_TABLES n'est PAS decoratif : $TCS_MOVE_NODE
;      part du node du graphe le plus proche de James, et depuis le fond d'une
;      allee ce node peut etre a l'autre bout de la scene (piege deja rencontre au
;      ramassage d'objet, cf. ClassroomObject_BuildPickupCutscene).
;
; La file d'eleves rejoue exactement la resolution de cibles du pipeline de
; degats, comme « Enseigner » : toute la table contigue pour « Un peu de
; sérieux ! » (target_type 'table'), le seul eleve clique pour « Pichenette
; éducative » (target_type 'student'). Les effets eux-memes (3 points de vie ou
; de savoir a travers l'ennui pour le premier, 1 point de vie et un bonus de note
; a la defaite pour le second) restent entierement data-driven, appliques par
; SkillCast_ApplyPending.

;--- Constantes -------------------------------------------------------------

; $g_aSeriousSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Serious_BuildCutscene.

; Le coup porte : une entaille et un gros hit par eleve.
Global Const $SERIOUS_SLICE_SFX = "assets/sounds/sfx/61__SFX_bigHit03.wav"
; Le moteur de particules ne prend pas d'ARGB libre mais un index de sa palette :
; $FX_COL_DOTSEXPL est son entree ROUGE (0xFF0000 pile, la couleur source de
; dotsExplosion). Meme choix que « Apprentissage avancé » pour le meme besoin,
; cf. $ADVANCED_LEARNING_FX_COLOR.
Global Const $SERIOUS_FX_COLOR = $FX_COL_DOTSEXPL
; « Pichenette éducative » veut la meme entaille en ORANGE : $PAL_SOURCE laisse
; l'effet sur SA couleur source, l'orange 0xFFAC00 de slices ($FX_COL_SLICES), le
; seul fidele au SWF. Meme choix que « Enseigner » et « Pointe de sagesse ».
Global Const $PICHENETTE_FX_COLOR = $PAL_SOURCE
; UNE seule entaille, la ou l'eventail du source en compte six : l'US veut un
; coup sec, pas une rafale. Le nombre passe par le $iParam de Gfx_PlayAtStudent.
Global Const $SERIOUS_SLICE_COUNT = 1

; Cadence de la file : la meme que celle des pertes de points (regle generale
; #880) -- les eleves d'une table sont touches l'un apres l'autre, jamais dans la
; meme frame.
Global Const $SERIOUS_REACT_GAP_MS = $ATTACK_LOSS_TO_LOSS_MS
; Duree pendant laquelle les tetes tiennent une fois le dernier eleve touche,
; avant remise a zero de toutes les expressions. Sans hop pour la rendre en cours
; de route, la bouche O tient elle aussi jusqu'ici.
Global Const $SERIOUS_EYES_HOLD_MS = 600

; Etapes de trajet de James (argument du resolveur de chemin).
Global Enum _
        $SERIOUS_WALK_TO_STUDENT = 0, _
        $SERIOUS_WALK_TO_FRONT

Global Enum _
        $SERIOUS_PHASE_IDLE = 0, _
        $SERIOUS_PHASE_SLICE, _
        $SERIOUS_PHASE_HOLD

;--- Etat -------------------------------------------------------------------

Global $g_iSeriousPhase = $SERIOUS_PHASE_IDLE
Global $g_fSeriousPhaseMs = 0
; File des eleves vises, dans l'ordre geometrique, et index de celui qui vient de
; prendre son entaille.
Global $g_aSeriousStudents[0]
Global $g_iSeriousCursor = -1
; Teinte des entailles, resolue une fois a l'armement de la file : la reaction
; court sur plusieurs secondes et ne doit pas dependre de l'etat du pipeline de
; cast au moment ou chaque eleve joue son tour.
Global $g_iSeriousFxColor = $PAL_SOURCE

;--- Cinematique de James ---------------------------------------------------

Func Serious_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aSeriousSkillIds) - 1
        If Int($g_aSeriousSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Teinte a imposer aux entailles pour ce skill : le rouge de la palette pour
; « Un peu de sérieux ! », $PAL_SOURCE (l'effet garde SA couleur, l'orange
; source) pour « Pichenette éducative ».
Func Serious_GetFxColor($iSkillId)
    If Int($iSkillId) = $PICHENETTE_SKILL_ID Then Return $PICHENETTE_FX_COLOR
    Return $SERIOUS_FX_COLOR
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations) sont les memes que
; la cinematique generique ; le RETOUR, lui, ne l'est pas -- il faut ressortir de
; l'allee avant de reprendre le graphe de nodes (cf. l'en-tete).
Func Serious_BuildCutscene($bFlipX)
    ; L'orientation vient du point ou James se plante, au fond de l'allee, et non
    ; du node FRONT_TABLES qu'il ne fait que traverser. Sans point resolvable, on
    ; garde celle calculee par SkillCast.
    Local $iStandX = 0
    Local $iStandY = 0
    If Serious_GetStandPoint($g_iSkillCastArg1, $iStandX, $iStandY) Then
        $bFlipX = ((Int($g_aStudents[$g_iSkillCastArg1][$STUDENT_WORLD_X]) < $iStandX) ? 1 : 0)
    EndIf

    Local $aSteps[12][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_PATH, "Serious_ResolveWalkPath", $SERIOUS_WALK_TO_STUDENT, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Serious_OnStudentsReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Serious_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_PATH, "Serious_ResolveWalkPath", $SERIOUS_WALK_TO_FRONT, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; James est en place : la table prend son coup, un eleve apres l'autre. Les
; degats ne partent qu'une fois TOUTES les entailles jouees,
; $ATTACK_FX_TO_LOSS_MS plus tard (steps suivants).
Func Serious_OnStudentsReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Serious_StartReaction($g_iSkillCastSkillId, $g_iSkillCastArg1)
EndFunc

;--- Calage sur l'allee de l'eleve ------------------------------------------

; Rangee de l'eleve vise et allee empruntee pour la rejoindre. False quand le
; trajet n'est pas calculable (hors classe, cible invalide, eleve debout, salle
; sans aucune colonne libre) : la mise en scene se joue alors depuis
; FRONT_TABLES, sans descente, et les degats tombent quand meme.
Func Serious_GetTargetLane($iStudent, ByRef $iRow, ByRef $iAisleCol)
    $iRow = -1
    $iAisleCol = -1
    If Not Scene_IsSchool() Then Return False
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return False

    $iRow = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    $iAisleCol = ClassroomNav_FindNearestAisleColumn(Int($g_aStudents[$iStudent][$STUDENT_COL]))
    Return ($iAisleCol >= 0)
EndFunc

; Point ou James se plante : la case d'allee au niveau de la rangee de l'eleve,
; convertie de l'espace ancre eleve vers son espace pieds.
Func Serious_GetStandPoint($iStudent, ByRef $iStandX, ByRef $iStandY)
    $iStandX = 0
    $iStandY = 0

    Local $iRow = -1
    Local $iAisleCol = -1
    If Not Serious_GetTargetLane($iStudent, $iRow, $iAisleCol) Then Return False

    Local $fAnchorX = 0
    Local $fAnchorY = 0
    StudentWalk_GridToAnchor($iRow, $iAisleCol, $fAnchorX, $fAnchorY)
    $iStandX = Int($fAnchorX + $JAMES_FEET_TO_ANCHOR_X)
    $iStandY = Int($fAnchorY + $JAMES_FEET_TO_ANCHOR_Y)
    Return True
EndFunc

; Resolveur de trajet du moteur de cinematique, en coordonnees PIEDS (le
; squelette est produit en espace ancre eleve, cf. $JAMES_FEET_TO_ANCHOR_X/_Y).
;   $iArg1 = $SERIOUS_WALK_TO_STUDENT : aller
;   $iArg1 = $SERIOUS_WALK_TO_FRONT   : retour (le MOVE_NODE qui suit ramene
;       James sur le node FRONT_TABLES)
;
; Aller, en 4 segments : rejoindre la ligne de circulation devant les tables sans
; changer de colonne (rien a traverser devant le 1er rang) -> la longer jusqu'a
; l'allee -> descendre l'allee jusqu'au couloir de la rangee visee -> entrer d'un
; quart de rangee pour se retrouver pile au niveau de l'eleve. Retour par le meme
; chemin, dans l'autre sens. Le trajet ne quitte JAMAIS l'allee : contrairement au
; ramassage d'objet, James n'a rien a aller chercher entre deux tables.
;
; Squelette explicite plutot que ClassroomWalk_BuildAnchorPath, pour la meme
; raison qu'au ramassage : ce dernier suppose le marcheur DEJA dans la grille,
; James part de devant le 1er rang.
Func Serious_ResolveWalkPath($iArg1, $iArg2)
    Local $aEmpty[0][2]

    Local $iTargetRow = -1
    Local $iAisleCol = -1
    If Not Serious_GetTargetLane($g_iSkillCastArg1, $iTargetRow, $iAisleCol) Then Return $aEmpty

    Local $fStartRow = 0
    Local $fStartCol = 0
    If Not StudentWalk_AnchorToGrid(Number($g_tScene[$SCENE_PROF_X]) - $JAMES_FEET_TO_ANCHOR_X, _
            Number($g_tScene[$SCENE_PROF_Y]) - $JAMES_FEET_TO_ANCHOR_Y, $fStartRow, $fStartCol) Then
        Return $aEmpty
    EndIf

    ; Ligne de circulation devant les tables : celle du node FRONT_TABLES, ou
    ; James se tient au depart et ou il revient a la fin.
    Local $fFrontRow = 0
    Local $fFrontCol = 0
    If Not StudentWalk_AnchorToGrid(ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES) - $JAMES_FEET_TO_ANCHOR_X, _
            ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES) - $JAMES_FEET_TO_ANCHOR_Y, $fFrontRow, $fFrontCol) Then
        Return $aEmpty
    EndIf

    ; Couloir de circulation de la rangee visee, emprunte pour arriver dessus.
    Local $fTargetCorridor = $iTargetRow + $STUDENT_WALK_CORRIDOR_ROW_OFFSET

    Local $aGridPath[5][2]
    Local $iGridCount = 0
    StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fStartRow, $fStartCol)
    If Int($iArg1) = $SERIOUS_WALK_TO_STUDENT Then
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fFrontRow, $fStartCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fFrontRow, $iAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $iAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $iTargetRow, $iAisleCol)
    Else
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $iAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fFrontRow, $iAisleCol)
    EndIf
    If $iGridCount < 2 Then Return $aEmpty

    Local $aAnchorPath[$STUDENT_WALK_MAX_POINTS][2]
    Local $iCount = 0
    StudentWalk_EmitWaypointsFromGrid($aGridPath, $iGridCount, $aAnchorPath, $iCount)
    If $iCount = 0 Then Return $aEmpty

    Local $aPath[$iCount][2]
    For $i = 0 To $iCount - 1
        $aPath[$i][0] = Int($aAnchorPath[$i][0] + $JAMES_FEET_TO_ANCHOR_X)
        $aPath[$i][1] = Int($aAnchorPath[$i][1] + $JAMES_FEET_TO_ANCHOR_Y)
    Next
    Return $aPath
EndFunc

;--- Reaction des eleves ----------------------------------------------------

Func Serious_IsActive()
    Return ($g_iSeriousPhase <> $SERIOUS_PHASE_IDLE)
EndFunc

; Step WAIT_CALL : vrai quand TOUS les eleves vises ont pris leur entaille. C'est
; ce qui separe les deux moities de la sequence -- les Fx d'abord, tous, puis
; $ATTACK_FX_TO_LOSS_MS plus tard le flux de perte habituel. La phase HOLD (les
; tetes qui tiennent) court en parallele de la perte de points : elle n'a plus de
; Fx a jouer.
Func Serious_AreFxDone()
    Return ($g_iSeriousPhase = $SERIOUS_PHASE_HOLD Or $g_iSeriousPhase = $SERIOUS_PHASE_IDLE)
EndFunc

; Arme la file. Elle rejoue EXACTEMENT la resolution de cibles du pipeline de
; degats : tout le groupe de tables contigu (Skills_GetContiguousTableStudents),
; puis meme ordonnancement (Skills_OrderSequencedTargets : l'eleve clique
; d'abord, le reste de la table ensuite dans l'ordre geometrique). Les entailles
; tombent donc dans l'ordre ou les points seront perdus, et non dans un ordre a
; part. Sans cible valide la sequence ne demarre pas -- les degats, eux, restent
; appliques.
Func Serious_StartReaction($iSkillId, $iTargetStudent)
    Serious_Reset()
    If Not Scene_IsSchool() Then Return

    Local $aStudents[0]
    If Skills_IsTableTargetRequired($iSkillId) Then
        If Not Skills_GetContiguousTableStudents($iTargetStudent, $aStudents) Then Return
    Else
        If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then Return
        ReDim $aStudents[1]
        $aStudents[0] = Int($iTargetStudent)
    EndIf
    If UBound($aStudents) = 0 Then Return
    Skills_OrderSequencedTargets($iSkillId, $iTargetStudent, $aStudents)

    $g_aSeriousStudents = $aStudents
    $g_iSeriousCursor = -1
    ; Apres Serious_Reset(), qui remet la teinte a $PAL_SOURCE.
    $g_iSeriousFxColor = Serious_GetFxColor($iSkillId)
    Serious_BeginNextStudent()
EndFunc

Func Serious_Update()
    If $g_iSeriousPhase = $SERIOUS_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        Serious_Reset()
        Return
    EndIf

    $g_fSeriousPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iSeriousPhase
        Case $SERIOUS_PHASE_SLICE
            If $g_fSeriousPhaseMs < $SERIOUS_REACT_GAP_MS Then Return
            ; File epuisee : les tetes tiennent encore un temps, puis tout est
            ; rendu au jeu. Les expressions ne sont PAS rendues eleve par eleve --
            ; sans hop pour marquer la retombee, la table garde sa tete jusqu'au
            ; bout de la sequence.
            If Not Serious_BeginNextStudent() Then
                $g_iSeriousPhase = $SERIOUS_PHASE_HOLD
                $g_fSeriousPhaseMs = 0
            EndIf

        Case $SERIOUS_PHASE_HOLD
            If $g_fSeriousPhaseMs < $SERIOUS_EYES_HOLD_MS Then Return
            Serious_Reset()
    EndSwitch
EndFunc

; Index de file du prochain eleve capable de jouer sa reaction, -1 si la file est
; epuisee. Un eleve peut avoir quitte la classe (exclusion, toilettes) entre
; l'armement de la file et son tour : il est saute.
Func Serious_FindNextStudentIndex()
    For $i = $g_iSeriousCursor + 1 To UBound($g_aSeriousStudents) - 1
        Local $iStudent = Int($g_aSeriousStudents[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) And $g_aStudents[$iStudent][$STUDENT_SEATED] Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Passe a l'eleve suivant de la file : une entaille, une tete, un hit. False
; quand la file est epuisee.
Func Serious_BeginNextStudent()
    Local $iNext = Serious_FindNextStudentIndex()
    If $iNext < 0 Then
        $g_iSeriousCursor = UBound($g_aSeriousStudents)
        Return False
    EndIf

    $g_iSeriousCursor = $iNext
    Local $iStudent = Int($g_aSeriousStudents[$iNext])
    Student_SetExpression($iStudent, $STUDENT_MOUTH_O, $STUDENT_EYES_ETONNE, -1)
    Gfx_PlayAtStudent($TCS_GFX_SLICES, $iStudent, 0, 0, $SERIOUS_SLICE_COUNT, $g_iSeriousFxColor)
    Sound_PlaySfx($SERIOUS_SLICE_SFX)
    $g_iSeriousPhase = $SERIOUS_PHASE_SLICE
    $g_fSeriousPhaseMs = 0
    Return True
EndFunc

; Sequence finie ou soldee en cours de route : aucun eleve ne garde sa tete figee.
Func Serious_Reset()
    For $i = 0 To UBound($g_aSeriousStudents) - 1
        Local $iStudent = Int($g_aSeriousStudents[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
            Student_ClearExpression($iStudent)
        EndIf
    Next

    ReDim $g_aSeriousStudents[0]
    $g_iSeriousCursor = -1
    $g_iSeriousFxColor = $PAL_SOURCE
    $g_iSeriousPhase = $SERIOUS_PHASE_IDLE
    $g_fSeriousPhaseMs = 0
EndFunc

; Nouveau cours : la file vise l'ancienne classe, on la jette sans jouer.
Func Serious_ResetForNewCourse()
    Serious_Reset()
EndFunc

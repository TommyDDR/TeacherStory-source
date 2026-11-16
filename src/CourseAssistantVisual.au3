#include-once

; ============================================================================
; Presence visuelle de l'assistant de cours en classe (issue #615)
; ----------------------------------------------------------------------------
; Les effets gameplay vivent dans CourseAssistant.au3 (issue #509) ; ce module
; ne gere QUE la representation : arrivee par la porte pendant la cinematique
; d'entree en cours (peu apres James : porte + fondu + sfx, attente a gauche de
; James puis depart vers le poste a l'affichage de « Fight »), sprite anime,
; deplacements propres a chaque assistant, bulle de replique et projectile
; crotte de nez d'Eddy.
;
; Feuilles : assets/images/assistants/[name]/[name].png (chargees en lazy par
; AssistantComposit_GetSheet), cellules 26x37, regardant a DROITE par defaut
; (miroir horizontal pour aller a gauche). Lignes : face, marche face, dos,
; marche dos, idle (optionnelle), crotte de nez (Eddy). Le nombre de frames
; varie par ligne et par assistant (AssistVisual_GetLineFrameCount).
;
; Conventions spatiales : position stockee en "espace ancre eleve"
; (StudentWalk_GridToAnchor), comme les eleves en deplacement (#583) :
; profondeur = ancre Y + $STUDENT_WALK_DEPTH_OFFSET. Les reperes en "espace
; pieds" de James (nodes ScenePath, postes regles a l'ecran) sont convertis
; via AssistVisual_FeetToAnchor ; les positions collees aux tables (poste de
; Dwayne, couloirs, stations de bout de rang) restent en grille ancre.
; L'etat est purement runtime : rien n'est persiste, l'assistant est replace
; a son poste au chargement d'une save (auto-spawn dans AssistVisual_Update).
; ============================================================================

; --- Geometrie de la feuille -------------------------------------------------
Global Const $ASSIST_VISUAL_FRAME_W = 26
Global Const $ASSIST_VISUAL_FRAME_H = 37

; Offsets de l'ombre generique de l'assistant de cours (issue #690), par rapport
; a son point de pieds (centre = ancre + 7, sol = ancre + 21, comme les eleves).
Global Const $ASSIST_VISUAL_OMBRE_OFFSET_X = 0
Global Const $ASSIST_VISUAL_OMBRE_OFFSET_Y = 0

; Lignes de la feuille de sprite.
Global Enum _
        $ASSIST_VISUAL_LINE_FACE = 0, _
        $ASSIST_VISUAL_LINE_WALK_FACE, _
        $ASSIST_VISUAL_LINE_BACK, _
        $ASSIST_VISUAL_LINE_WALK_BACK, _
        $ASSIST_VISUAL_LINE_IDLE, _
        $ASSIST_VISUAL_LINE_SPECIAL

; Etats de l'automate de presence.
Global Enum _
        $ASSIST_VISUAL_STATE_NONE = 0, _
        $ASSIST_VISUAL_STATE_PENDING, _
        $ASSIST_VISUAL_STATE_ARRIVING, _
        $ASSIST_VISUAL_STATE_WALK, _
        $ASSIST_VISUAL_STATE_IDLE, _
        $ASSIST_VISUAL_STATE_SPECIAL, _
        $ASSIST_VISUAL_STATE_FLY_AWAY, _
        $ASSIST_VISUAL_STATE_GONE

; Timeline d'arrivee asynchrone (armee par TCS_CALL AssistVisual_ArrivalBegin,
; deroulee par AssistVisual_Update sans jamais bloquer la cinematique de James) :
; t=0 ouverture de la porte (sfx), puis apparition en fondu, puis fermeture et
; marche vers le point d'attente.
Global Const $ASSIST_VISUAL_ARRIVE_APPEAR_MS = 350
Global Const $ASSIST_VISUAL_ARRIVE_CLOSE_MS = 700

; --- Reglages ----------------------------------------------------------------
; La marche passe par la grille de la classe (US #1160) : vitesse des Helper de
; l'original ($NAV_SPEED_HELPER, plancher $NAV_MIN_SPEED_HELPER), divisee par
; deux pour Tippex et Eddy.
Global Const $ASSIST_VISUAL_SLOW_SPEED_MUL = 0.5
Global Const $ASSIST_VISUAL_FLY_SPEED = $SPEED_RUN     ; envol de Tizoc vers la porte
Global Const $ASSIST_VISUAL_WALK_FRAME_MS = $WALK_FRAME_DEFAULT_MS    ; cadence des frames de marche (cf. James)
Global Const $ASSIST_VISUAL_IDLE_FRAME_MS = 170
; Tippex n'a pas de ligne idle dediee : sa pose d'arret EST la ligne de face,
; qui porte 2 frames d'idle a jouer plus vite que la cadence de marche (#970).
Global Const $ASSIST_VISUAL_TIPPEX_IDLE_FRAME_MS = 100
Global Const $ASSIST_VISUAL_FADE_IN_MS = 300       ; apparition en fondu a la porte
; Envol de Tizoc : fondu sortant sur les derniers px avant la porte.
Global Const $ASSIST_VISUAL_FLY_FADE_DIST = 26.0
; Filet de la mise en scene qui tient l'assistant (sauvetage de Tizoc, #1138).
Global Const $ASSIST_VISUAL_SCENE_HOLD_TIMEOUT_MS = 15000
; helper.event (issue #1138) : le fond bleu des bulles d'evenement de l'original,
; celui de t.event ($SKS_EVENT_BG_COLOR, SkillScore.au3, inclus apres ce module).
Global Const $ASSIST_VISUAL_EVENT_BG_COLOR = 0xFF1B597D

; Conversion espace pieds (nodes ScenePath, reperes regles a l'ecran) -> espace
; ancre : le bas du sprite (ancre + 21, cf. composite eleve) doit tomber sur la
; ligne des pieds de James (pieds + 4, cf. Teacher_ComputeSpriteOrigin), et le
; centre du sprite (ancre + 7) sur le X des pieds.
Global Const $ASSIST_VISUAL_FEET_TO_ANCHOR_X = -7
Global Const $ASSIST_VISUAL_FEET_TO_ANCHOR_Y = -17

; Postes statiques, en espace pieds relatif a la salle active.
; Peggy : sur l'estrade, bord haut-droit (image de reference issue #615).
Global Const $ASSIST_VISUAL_PEGGY_FEET_X = 163, $ASSIST_VISUAL_PEGGY_FEET_Y = 136
; Tizoc ET Nuke : a gauche du bureau de James.
Global Const $ASSIST_VISUAL_TIZOC_FEET_X = 84, $ASSIST_VISUAL_TIZOC_FEET_Y = 112

; Point d'attente pendant l'arrivee : a gauche de James quand il dit
; T_GoodMorning (repere BONJOUR), en espace pieds.
Global Const $ASSIST_VISUAL_WAIT_OFFSET_X = -18
Global Const $ASSIST_VISUAL_WAIT_OFFSET_Y = 2

; Marcheurs (Muzot, Sherlock, Tippex) : au bout GAUCHE du rang courant, en
; ligne avec les tables (grille ancre : colonne de la table la plus a gauche
; moins ce retrait).
Global Const $ASSIST_VISUAL_WALKER_COL_GAP = 0.9

; Dwayne : campe derriere le siege ancre de la table surveillee, sur la ligne
; de couloir du rang (legerement au-dela du 0.25 des eleves pour rester net
; derriere la table). Allee d'approche a -0.5 (la colonne -1 serait sur le mur).
Global Const $ASSIST_VISUAL_DWAYNE_ROW_OFFSET = 0.3
Global Const $ASSIST_VISUAL_DWAYNE_AISLE_COL = -0.5

; Pauses de balade d'Eddy (a chaque noeud atteint) et crotte de nez.
Global Const $ASSIST_VISUAL_EDDY_PAUSE_MIN_MS = 900
Global Const $ASSIST_VISUAL_EDDY_PAUSE_MAX_MS = 2600
Global Const $ASSIST_VISUAL_EDDY_BOOGER_MIN_MS = 30000
Global Const $ASSIST_VISUAL_EDDY_BOOGER_MAX_MS = 45000
; Frame de la ligne crotte de nez (0-based) qui fait apparaitre le projectile.
Global Const $ASSIST_VISUAL_BOGER_SPAWN_FRAME = 8

; Aboiement de Tippex (issue #970) : a intervalle regulier, un Fx_Surprise sur
; lui-meme et un texte "tap" au-dessus de sa tete. Rien d'autre ne change (il
; continue sa ronde de rang), l'echeance est simplement rearmee a chaque fois.
Global Const $ASSIST_VISUAL_TIPPEX_BARK_MIN_MS = 20000
Global Const $ASSIST_VISUAL_TIPPEX_BARK_MAX_MS = 30000
; Ancrage de l'aboiement, en unites monde depuis l'ancre : le centre du sprite
; en X, la tete du chien en Y (il n'occupe que le bas de sa cellule 26x37).
Global Const $ASSIST_VISUAL_TIPPEX_BARK_OFFSET_X = 7
Global Const $ASSIST_VISUAL_TIPPEX_BARK_OFFSET_Y = -2
Global Const $ASSIST_VISUAL_TIPPEX_BARK_RGB = 0xFFFFFF

; Projectile crotte de nez : eddy_boger.png, 3 cellules de 10x5 (vol / impact 1
; / impact 2). Parabole : montee de 10 px puis ecrasement au sol
; (vy0^2 / (2*g) = 40^2 / 160 = 10).
Global Const $ASSIST_VISUAL_BOGER_FRAME_W = 10
Global Const $ASSIST_VISUAL_BOGER_FRAME_H = 5
Global Const $ASSIST_VISUAL_BOGER_VX = 28.0        ; px monde/s vers l'avant
Global Const $ASSIST_VISUAL_BOGER_VY0 = -40.0      ; impulsion verticale initiale
Global Const $ASSIST_VISUAL_BOGER_GRAVITY = 80.0   ; px monde/s^2
Global Const $ASSIST_VISUAL_BOGER_IMPACT_FRAME_MS = 100

; Balade d'Eddy, regle simple (issue #615) : il reste dans la PARTIE HAUTE de
; la classe (devant le rang 1, couloirs entre les rangs, fond) et ne descend
; JAMAIS sous la ligne isometrique du bureau de James (zone du bureau, de
; l'estrade et des positions de travail de James). Les changements de rangee
; passent par une ALLEE (colonne sans table, comme les eleves #583) pour ne
; jamais couper une table en diagonale ; le graphe est reconstruit a chaque
; cours (AssistVisual_BuildEddyGraph). Noeud = {convention, a, b} : conv 0 =
; pieds relatifs salle (a=x, b=y), conv 1 = grille ancre eleve (a=rang,
; b=colonne). Les noeuds 0, 1, 4 et 7 dependent de l'allee tiree.
Global $g_aAssistEddyNodes[10][3] = [ _
        [1, -0.5, 3.5], _ ; 0  entree d'allee (devant le rang 1) [dynamique]
        [1, 0.35, 3.5], _ ; 1  allee x couloir rangs 1-2 [dynamique]
        [1, 0.35, 0.0], _ ; 2  couloir rangs 1-2 (gauche)
        [1, 0.35, 7.0], _ ; 3  couloir rangs 1-2 (droite)
        [1, 1.35, 3.5], _ ; 4  allee x couloir rangs 2-3 [dynamique]
        [1, 1.35, 0.0], _ ; 5  couloir rangs 2-3 (gauche)
        [1, 1.35, 7.0], _ ; 6  couloir rangs 2-3 (droite)
        [1, 2.4, 3.5], _  ; 7  allee x fond de classe [dynamique]
        [1, 2.4, 0.0], _  ; 8  fond de classe (gauche)
        [1, 2.4, 7.0] _   ; 9  fond de classe (droite)
        ]
; Aretes (paires de noeuds) : colonne d'allee verticale avec branches
; laterales dans chaque couloir et au fond.
Global $g_aAssistEddyEdges[9][2] = [ _
        [0, 1], _
        [1, 2], [1, 3], [1, 4], _
        [4, 5], [4, 6], [4, 7], _
        [7, 8], [7, 9] _
        ]
; Noeud de depart de la balade (poste initial d'Eddy apres « Fight »).
Global Const $ASSIST_VISUAL_EDDY_START_NODE = 0

; Sequence de l'animation crotte de nez (frames 0-based de la ligne 6, duree
; ms) : « 1, 2, 3, 4 (250), 3, 4 (500), 5, 6, 7, 8, 9, 10, 11 » en 1-based.
; Le projectile part a la frame 9 (index 8).
Global $g_aAssistEddyBogerSeq[13][2] = [ _
        [0, 100], [1, 100], [2, 100], [3, 250], _
        [2, 100], [3, 500], _
        [4, 100], [5, 100], [6, 100], [7, 100], [8, 100], [9, 100], [10, 100] _
        ]

; Chemin : registre a plat borne petit (4 legs max).
Global Const $ASSIST_VISUAL_MAX_POINTS = 6

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iAssistVisualRoster = -1                 ; roster affiche (survit a la
;                                                    desactivation : envol Tizoc)
Global $g_iAssistVisualState = $ASSIST_VISUAL_STATE_NONE
Global $g_fAssistVisualX = 0.0                     ; ancre, monde
Global $g_fAssistVisualY = 0.0
Global $g_aAssistVisualPath[$ASSIST_VISUAL_MAX_POINTS][2]
Global $g_iAssistVisualPathCount = 0
Global $g_iAssistVisualPathIndex = 0
; Mover de la grille de la classe (NavMover.au3) qui porte la marche.
Global $g_iAssistVisualMover = -1
Global $g_bAssistVisualFacingRight = True          ; feuilles orientees a droite
Global $g_bAssistVisualFacingBack = False
Global $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_FACE
Global $g_iAssistVisualAnimFrame = 0
Global $g_hAssistVisualAnimTimer = 0
Global $g_bAssistVisualAtWait = False              ; en attente a gauche de James
Global $g_bAssistVisualArrivalDoor = False         ; porte ouverte pour l'arrivee
Global $g_hAssistVisualArrivalTimer = 0            ; timeline d'arrivee asynchrone
Global $g_iAssistVisualArrivalPhase = 0            ; 0 rien, 1 porte, 2 apparu, 3 fini
Global $g_hAssistVisualFadeInTimer = 0             ; fondu d'apparition a la porte
Global $g_iAssistVisualSpecialSeq = 0              ; index dans la sequence crotte de nez
Global $g_iAssistVisualShownRow = 0                ; rang visuellement atteint (marcheurs)
Global $g_iAssistVisualEddyNode = $ASSIST_VISUAL_EDDY_START_NODE
Global $g_iAssistVisualEddyPrevNode = -1
Global $g_hAssistVisualEddyBoogerTimer = 0
Global $g_iAssistVisualEddyBoogerDelayMs = 0
Global $g_hAssistVisualTippexBarkTimer = 0
Global $g_iAssistVisualTippexBarkDelayMs = 0
Global $g_hAssistVisualPauseTimer = 0
Global $g_iAssistVisualPauseMs = 0
; Bulle de replique (ex. Peggy) : texte + duree, dessinee au-dessus de la tete.
Global $g_sAssistVisualSayText = ""
Global $g_hAssistVisualSayTimer = 0
Global $g_iAssistVisualSayMs = 0
; Bulle d'evenement (helper.event de l'original) : fond bleu, texte blanc.
Global $g_bAssistVisualSayEvent = False
; Mises en scene de l'original (L_TriggerHelper, issue #1138) : l'assistant tenu
; par sa partition (Tizoc reste en classe le temps de sauver James), son saut
; (helper.jump) et son clignotement (fx.blink).
Global $g_bAssistVisualSceneHeld = False
Global $g_hAssistVisualSceneHeldTimer = 0
Global $g_fAssistVisualHopMs = 0
Global $g_iAssistVisualHopDur = 0
Global $g_fAssistVisualHopPeak = 0
Global $g_iAssistVisualBlinkRgb = 0
Global $g_iAssistVisualBlinkCount = 0
Global $g_iAssistVisualBlinkDur = 0
Global $g_fAssistVisualBlinkMs = 0
; Projectile crotte de nez (independant de l'etat de l'assistant).
Global $g_bAssistBogerActive = False
Global $g_iAssistBogerPhase = 0                    ; 0 = vol, 1 = impact
Global $g_fAssistBogerX = 0.0                      ; centre, monde
Global $g_fAssistBogerY = 0.0
Global $g_fAssistBogerVx = 0.0
Global $g_fAssistBogerVy = 0.0
Global $g_fAssistBogerGroundY = 0.0
Global $g_iAssistBogerImpactFrame = 0
Global $g_hAssistBogerImpactTimer = 0
Global $g_hAssistBogerSheet = 0                    ; bitmap lazy (dispose enregistre)
; Popup au survol de l'assistant (US #739) : survol pixel-perfect + cache du
; cartouche, texte-keye (reconstruit seulement au changement d'assistant).
Global Const $ASSIST_VISUAL_TIP_MAX_W = 122        ; largeur max, comme les popups d'objet
Global $g_bAssistVisualHovered = False
Global $g_hAssistVisualTipBmp = 0
Global $g_sAssistVisualTipCacheText = ""
Global $g_iAssistVisualTipW = 0
Global $g_iAssistVisualTipH = 0

; ============================================================================
; Donnees de feuille
; ============================================================================

; Nombre de frames d'une ligne pour un assistant (0 = ligne absente).
Func AssistVisual_GetLineFrameCount($iRoster, $iLine)
    Switch $iLine
        Case $ASSIST_VISUAL_LINE_FACE
            ; Tippex : sa ligne de face porte une idle de 2 frames (issue #970),
            ; les autres n'ont qu'une pose fixe.
            Return ($iRoster = $COURSE_ASSISTANT_TIPPEX ? 2 : 1)
        Case $ASSIST_VISUAL_LINE_BACK
            ; Tippex (le chien) n'a pas de lignes de dos : profil seul + miroir.
            Return ($iRoster = $COURSE_ASSISTANT_TIPPEX ? 0 : 1)
        Case $ASSIST_VISUAL_LINE_WALK_FACE, $ASSIST_VISUAL_LINE_WALK_BACK
            If $iRoster = $COURSE_ASSISTANT_TIPPEX Then
                Return ($iLine = $ASSIST_VISUAL_LINE_WALK_FACE ? 3 : 0)
            EndIf
            Switch $iRoster
                Case $COURSE_ASSISTANT_DWAYNE, $COURSE_ASSISTANT_NUKE
                    Return 3
                Case $COURSE_ASSISTANT_TIZOC
                    Return 5
            EndSwitch
            Return 2 ; eddy, muzot, peggy, sherlock
        Case $ASSIST_VISUAL_LINE_IDLE
            Switch $iRoster
                Case $COURSE_ASSISTANT_EDDY
                    Return 3
                Case $COURSE_ASSISTANT_SHERLOCK
                    Return 7
            EndSwitch
            Return 0
        Case $ASSIST_VISUAL_LINE_SPECIAL
            Return ($iRoster = $COURSE_ASSISTANT_EDDY ? 11 : 0)
    EndSwitch
    Return 0
EndFunc

; ============================================================================
; Geometrie
; ============================================================================

Func AssistVisual_FeetToAnchor($fFeetX, $fFeetY, ByRef $fX, ByRef $fY)
    $fX = $fFeetX + $ASSIST_VISUAL_FEET_TO_ANCHOR_X
    $fY = $fFeetY + $ASSIST_VISUAL_FEET_TO_ANCHOR_Y
EndFunc

; Repere pieds relatif a la salle active -> ancre monde.
Func AssistVisual_RoomFeetToAnchor($iRoomFeetX, $iRoomFeetY, ByRef $fX, ByRef $fY)
    AssistVisual_FeetToAnchor($g_tScene[$SCENE_ACTIVE_ROOM_X] + $iRoomFeetX, $g_tScene[$SCENE_ACTIVE_ROOM_Y] + $iRoomFeetY, $fX, $fY)
EndFunc

; Ancre monde de la porte de la classe (point d'apparition, node cote interieur).
Func AssistVisual_GetDoorAnchor(ByRef $fX, ByRef $fY)
    AssistVisual_FeetToAnchor(NavClass_SpotFeetX($NAV_SPOT_EXIT), _
            NavClass_SpotFeetY($NAV_SPOT_EXIT), $fX, $fY)
EndFunc

; Ancre monde du point d'attente (a gauche de James au repere BONJOUR).
Func AssistVisual_GetWaitAnchor(ByRef $fX, ByRef $fY)
    AssistVisual_FeetToAnchor(NavClass_SpotFeetX($NAV_SPOT_BONJOUR) + $ASSIST_VISUAL_WAIT_OFFSET_X, _
            NavClass_SpotFeetY($NAV_SPOT_BONJOUR) + $ASSIST_VISUAL_WAIT_OFFSET_Y, $fX, $fY)
EndFunc

; Station d'un marcheur : au bout gauche du rang, en ligne avec les tables.
Func AssistVisual_WalkerStationAnchor($iRow, ByRef $fX, ByRef $fY)
    Local $iLeftCol = CourseAssistant_RowLeftmostTableCol($iRow)
    If $iLeftCol < 0 Then
        $iLeftCol = 0
    EndIf
    StudentWalk_GridToAnchor($iRow, $iLeftCol - $ASSIST_VISUAL_WALKER_COL_GAP, $fX, $fY)
EndFunc

; Reconstruit la partie dynamique du graphe de balade d'Eddy : les changements
; de rangee empruntent une allee (colonne sans table) plutot qu'une diagonale
; qui couperait les tables. Allee retenue : la colonne libre la plus proche du
; centre de la classe.
Func AssistVisual_BuildEddyGraph()
    Local $fAisleCol = 3.5
    Local $iBest = -1
    Local $fBestDist = 0
    For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
        If Not AssistVisual_IsColumnFree($iCol) Then
            ContinueLoop
        EndIf
        Local $fDist = Abs($iCol - 3.5)
        If $iBest < 0 Or $fDist < $fBestDist Then
            $iBest = $iCol
            $fBestDist = $fDist
        EndIf
    Next
    If $iBest >= 0 Then
        $fAisleCol = $iBest
    EndIf

    $g_aAssistEddyNodes[0][2] = $fAisleCol
    $g_aAssistEddyNodes[1][2] = $fAisleCol
    $g_aAssistEddyNodes[4][2] = $fAisleCol
    $g_aAssistEddyNodes[7][2] = $fAisleCol
EndFunc

; Colonne de la grille des tables sans aucune table.
Func AssistVisual_IsColumnFree($iCol)
    For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
        If Scene_FindTableIndex($iRow, $iCol) >= 0 Then Return False
    Next
    Return True
EndFunc

; Coordonnees ancre d'un noeud du graphe de balade d'Eddy.
Func AssistVisual_EddyNodeAnchor($iNode, ByRef $fX, ByRef $fY)
    If $iNode < 0 Or $iNode >= UBound($g_aAssistEddyNodes) Then
        $fX = $g_fAssistVisualX
        $fY = $g_fAssistVisualY
        Return
    EndIf
    If Int($g_aAssistEddyNodes[$iNode][0]) = 0 Then
        AssistVisual_RoomFeetToAnchor($g_aAssistEddyNodes[$iNode][1], $g_aAssistEddyNodes[$iNode][2], $fX, $fY)
    Else
        StudentWalk_GridToAnchor($g_aAssistEddyNodes[$iNode][1], $g_aAssistEddyNodes[$iNode][2], $fX, $fY)
    EndIf
EndFunc

; Poste courant de l'assistant affiche (ancre monde).
Func AssistVisual_ResolvePost(ByRef $fX, ByRef $fY)
    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_PEGGY
            AssistVisual_RoomFeetToAnchor($ASSIST_VISUAL_PEGGY_FEET_X, $ASSIST_VISUAL_PEGGY_FEET_Y, $fX, $fY)
            ;AssistVisual_RoomFeetToAnchor($ASSIST_VISUAL_PEGGY_FEET_X, $ASSIST_VISUAL_PEGGY_FEET_Y, $fX, $fY)
        Case $COURSE_ASSISTANT_NUKE, $COURSE_ASSISTANT_TIZOC
            AssistVisual_RoomFeetToAnchor($ASSIST_VISUAL_TIZOC_FEET_X, $ASSIST_VISUAL_TIZOC_FEET_Y, $fX, $fY)
        Case $COURSE_ASSISTANT_EDDY
            AssistVisual_EddyNodeAnchor($ASSIST_VISUAL_EDDY_START_NODE, $fX, $fY)
        Case $COURSE_ASSISTANT_DWAYNE
            Local $iRow = -1
            Local $iCol = -1
            If CourseAssistant_GetWatchedSeat($iRow, $iCol) Then
                StudentWalk_GridToAnchor($iRow + $ASSIST_VISUAL_DWAYNE_ROW_OFFSET, $iCol, $fX, $fY)
            Else
                ; Pas de table surveillee : repli au bout gauche du rang 1.
                AssistVisual_WalkerStationAnchor(0, $fX, $fY)
            EndIf
        Case Else ; marcheurs : muzot, sherlock, tippex
            AssistVisual_WalkerStationAnchor($g_iAssistVisualShownRow, $fX, $fY)
    EndSwitch
EndFunc

; ============================================================================
; Chemins
; ============================================================================

Func AssistVisual_PathReset()
    $g_iAssistVisualPathCount = 0
    $g_iAssistVisualPathIndex = 0
EndFunc

Func AssistVisual_PathAppend($fX, $fY)
    If $g_iAssistVisualPathCount >= $ASSIST_VISUAL_MAX_POINTS Then
        Return
    EndIf
    ; Deduplication des waypoints degeneres (legs de meme point).
    If $g_iAssistVisualPathCount > 0 Then
        If Abs($g_aAssistVisualPath[$g_iAssistVisualPathCount - 1][0] - $fX) < 0.01 _
                And Abs($g_aAssistVisualPath[$g_iAssistVisualPathCount - 1][1] - $fY) < 0.01 Then
            Return
        EndIf
    EndIf
    $g_aAssistVisualPath[$g_iAssistVisualPathCount][0] = $fX
    $g_aAssistVisualPath[$g_iAssistVisualPathCount][1] = $fY
    $g_iAssistVisualPathCount += 1
EndFunc

; Lance la marche vers le dernier point du chemin, dans la grille de la classe
; (US #1160) : l'A* trace le trajet, les points intermediaires des anciens
; squelettes ne servent plus. Helper.goto : une cible bloquee glisse en x jusqu'a
; une case libre.
Func AssistVisual_StartWalk()
    If $g_iAssistVisualPathCount <= 0 Then
        AssistVisual_EnterIdle()
        Return
    EndIf
    Local $fToX = 0, $fToY = 0
    NavClass_StudentAnchorToCase($g_aAssistVisualPath[$g_iAssistVisualPathCount - 1][0], _
            $g_aAssistVisualPath[$g_iAssistVisualPathCount - 1][1], $fToX, $fToY)
    Local $iToX = NavGrid_CellOf($fToX)
    Local $iToY = NavGrid_CellOf($fToY)
    NavClass_EnsureGrid()
    While $iToX > 0 And NavGrid_IsBlocked($iToX, $iToY, $NAV_ACTOR_TEACHER)
        $iToX -= 1
    WEnd
    While $iToX < $NAV_CLASS_RWID And NavGrid_IsBlocked($iToX, $iToY, $NAV_ACTOR_TEACHER)
        $iToX += 1
    WEnd

    Local $fSpeed = $NAV_SPEED_HELPER
    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_TIPPEX, $COURSE_ASSISTANT_EDDY
            $fSpeed *= $ASSIST_VISUAL_SLOW_SPEED_MUL
    EndSwitch
    If Not NavMover_IsValid($g_iAssistVisualMover) Then
        ; Position dans la case : celle de James (Helper.getInCasePos).
        $g_iAssistVisualMover = NavMover_Create($fSpeed, $NAV_MIN_SPEED_HELPER, $NAV_INCASE_MODE_TEACHER)
    EndIf
    NavMover_SetSpeed($g_iAssistVisualMover, $fSpeed, $NAV_MIN_SPEED_HELPER)
    Local $fFromX = 0, $fFromY = 0
    NavClass_StudentAnchorToCase($g_fAssistVisualX, $g_fAssistVisualY, $fFromX, $fFromY)
    NavClass_MoverGoto($g_iAssistVisualMover, $fFromX, $fFromY, $iToX, $iToY, $NAV_ACTOR_OTHER)
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_WALK
EndFunc

; Chemin de Dwayne vers son poste : il contourne les tables par la marge gauche
; puis suit la ligne de couloir du rang cible (aucune traversee de table).
Func AssistVisual_BuildDwaynePathTo($iTargetRow, $iTargetCol)
    Local $fX = 0.0
    Local $fY = 0.0
    Local $fCorridorRow = $iTargetRow + $ASSIST_VISUAL_DWAYNE_ROW_OFFSET
    StudentWalk_GridToAnchor($fCorridorRow, $ASSIST_VISUAL_DWAYNE_AISLE_COL, $fX, $fY)
    AssistVisual_PathAppend($fX, $fY)
    StudentWalk_GridToAnchor($fCorridorRow, $iTargetCol, $fX, $fY)
    AssistVisual_PathAppend($fX, $fY)
EndFunc

; Chemin d'un marcheur vers la station d'un autre rang : descend/monte par la
; marge gauche (colonne minimale des deux rangs, moins le retrait) pour ne
; jamais couper une table qui depasserait a gauche.
Func AssistVisual_BuildWalkerRowPath($iTargetRow)
    Local $iFromCol = CourseAssistant_RowLeftmostTableCol($g_iAssistVisualShownRow)
    Local $iToCol = CourseAssistant_RowLeftmostTableCol($iTargetRow)
    If $iToCol < 0 Then
        $iToCol = 0
    EndIf
    If $iFromCol < 0 Then
        $iFromCol = $iToCol
    EndIf
    Local $fMarginCol = ($iFromCol < $iToCol ? $iFromCol : $iToCol) - $ASSIST_VISUAL_WALKER_COL_GAP

    Local $fX = 0.0
    Local $fY = 0.0
    StudentWalk_GridToAnchor($g_iAssistVisualShownRow, $fMarginCol, $fX, $fY)
    AssistVisual_PathAppend($fX, $fY)
    StudentWalk_GridToAnchor($iTargetRow, $fMarginCol, $fX, $fY)
    AssistVisual_PathAppend($fX, $fY)
    StudentWalk_GridToAnchor($iTargetRow, $iToCol - $ASSIST_VISUAL_WALKER_COL_GAP, $fX, $fY)
    AssistVisual_PathAppend($fX, $fY)
    $g_iAssistVisualShownRow = $iTargetRow
EndFunc

; Chemin depuis la position courante vers le poste de l'assistant.
Func AssistVisual_BuildPathToPost()
    Local $fX = 0.0
    Local $fY = 0.0
    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_PEGGY
            ; Passe DERRIERE le bureau de James (bande haute de l'estrade),
            ; jamais devant le tableau, puis s'arrete au bord haut-droit.
            AssistVisual_RoomFeetToAnchor(112, 102, $fX, $fY)
            AssistVisual_PathAppend($fX, $fY)
            AssistVisual_RoomFeetToAnchor(140, 112, $fX, $fY)
            AssistVisual_PathAppend($fX, $fY)
            AssistVisual_ResolvePost($fX, $fY)
            AssistVisual_PathAppend($fX, $fY)
        Case $COURSE_ASSISTANT_DWAYNE
            Local $iRow = -1
            Local $iCol = -1
            If CourseAssistant_GetWatchedSeat($iRow, $iCol) Then
                AssistVisual_BuildDwaynePathTo($iRow, $iCol)
            Else
                AssistVisual_ResolvePost($fX, $fY)
                AssistVisual_PathAppend($fX, $fY)
            EndIf
        Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
            $g_iAssistVisualShownRow = AssistVisual_SafeWalkerRow($g_iCourseAssistantRow)
            AssistVisual_WalkerStationAnchor($g_iAssistVisualShownRow, $fX, $fY)
            AssistVisual_PathAppend($fX, $fY)
        Case $COURSE_ASSISTANT_EDDY
            AssistVisual_BuildEddyGraph()
            $g_iAssistVisualEddyNode = $ASSIST_VISUAL_EDDY_START_NODE
            $g_iAssistVisualEddyPrevNode = -1
            AssistVisual_EddyNodeAnchor($ASSIST_VISUAL_EDDY_START_NODE, $fX, $fY)
            AssistVisual_PathAppend($fX, $fY)
        Case Else
            AssistVisual_ResolvePost($fX, $fY)
            AssistVisual_PathAppend($fX, $fY)
    EndSwitch
EndFunc

Func AssistVisual_SafeWalkerRow($iRow)
    $iRow = Int($iRow)
    If $iRow < 0 Then
        $iRow = 0
    ElseIf $iRow >= $CLASSROOM_LAYOUT_ROWS Then
        $iRow = $CLASSROOM_LAYOUT_ROWS - 1
    EndIf
    Return $iRow
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func AssistVisual_Reset()
    NavMover_Free($g_iAssistVisualMover)
    $g_iAssistVisualMover = -1
    $g_iAssistVisualRoster = -1
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_NONE
    AssistVisual_PathReset()
    $g_bAssistVisualFacingRight = True
    $g_bAssistVisualFacingBack = False
    $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_FACE
    $g_iAssistVisualAnimFrame = 0
    $g_hAssistVisualAnimTimer = 0
    $g_bAssistVisualAtWait = False
    AssistVisual_CloseArrivalDoor()
    $g_hAssistVisualArrivalTimer = 0
    $g_iAssistVisualArrivalPhase = 0
    $g_hAssistVisualFadeInTimer = 0
    $g_iAssistVisualSpecialSeq = 0
    $g_iAssistVisualShownRow = 0
    $g_iAssistVisualEddyNode = $ASSIST_VISUAL_EDDY_START_NODE
    $g_iAssistVisualEddyPrevNode = -1
    $g_hAssistVisualEddyBoogerTimer = 0
    $g_iAssistVisualEddyBoogerDelayMs = 0
    $g_hAssistVisualTippexBarkTimer = 0
    $g_iAssistVisualTippexBarkDelayMs = 0
    $g_hAssistVisualPauseTimer = 0
    $g_iAssistVisualPauseMs = 0
    $g_sAssistVisualSayText = ""
    $g_hAssistVisualSayTimer = 0
    $g_bAssistVisualSayEvent = False
    $g_bAssistVisualHovered = False
    $g_bAssistVisualSceneHeld = False
    $g_hAssistVisualSceneHeldTimer = 0
    $g_fAssistVisualHopMs = 0
    $g_iAssistVisualHopDur = 0
    $g_iAssistVisualBlinkDur = 0
EndFunc

Func AssistVisual_ArmEddyBoogerTimer()
    $g_hAssistVisualEddyBoogerTimer = TimerInit()
    $g_iAssistVisualEddyBoogerDelayMs = Random($ASSIST_VISUAL_EDDY_BOOGER_MIN_MS, $ASSIST_VISUAL_EDDY_BOOGER_MAX_MS, 1)
EndFunc

Func AssistVisual_ArmTippexBarkTimer()
    $g_hAssistVisualTippexBarkTimer = TimerInit()
    $g_iAssistVisualTippexBarkDelayMs = Random($ASSIST_VISUAL_TIPPEX_BARK_MIN_MS, $ASSIST_VISUAL_TIPPEX_BARK_MAX_MS, 1)
EndFunc

; Debut du cours (appele apres CourseAssistant_ActivateSelectedAssistant) :
; l'assistant reste hors ecran, la cinematique d'arrivee de James pilotera son
; apparition via les TCS_CALL AssistVisual_Arrival* (RoomCutscenes).
Func AssistVisual_OnCourseStart()
    AssistVisual_Reset()
    If Not Scene_IsSchool() Or Not CourseAssistant_HasActiveAssistant() Then
        Return
    EndIf

    $g_iAssistVisualRoster = Int($g_iCourseAssistantActive)
    $g_iAssistVisualShownRow = AssistVisual_SafeWalkerRow($g_iCourseAssistantRow)
    AssistVisual_GetDoorAnchor($g_fAssistVisualX, $g_fAssistVisualY)
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_PENDING
EndFunc

; Placement direct au poste, sans arrivee (save chargee en pleine classe, ou
; cinematique d'arrivee terminee sans nos steps).
Func AssistVisual_SpawnAtPost()
    AssistVisual_Reset()
    If Not Scene_IsSchool() Or Not CourseAssistant_HasActiveAssistant() Then
        Return
    EndIf

    $g_iAssistVisualRoster = Int($g_iCourseAssistantActive)

    ; Tizoc deja consomme : il a quitte la classe, il ne reapparait pas.
    If $g_iAssistVisualRoster = $COURSE_ASSISTANT_TIZOC And $g_bCourseAssistantTizocUsed Then
        $g_iAssistVisualState = $ASSIST_VISUAL_STATE_GONE
        Return
    EndIf

    $g_iAssistVisualShownRow = AssistVisual_SafeWalkerRow($g_iCourseAssistantRow)
    If $g_iAssistVisualRoster = $COURSE_ASSISTANT_EDDY Then
        AssistVisual_BuildEddyGraph()
        AssistVisual_ArmEddyBoogerTimer()
    ElseIf $g_iAssistVisualRoster = $COURSE_ASSISTANT_TIPPEX Then
        AssistVisual_ArmTippexBarkTimer()
    EndIf
    AssistVisual_ResolvePost($g_fAssistVisualX, $g_fAssistVisualY)
    AssistVisual_EnterIdle()
EndFunc

; ============================================================================
; Arrivee en classe (TCS_CALL de la cinematique School_BuildArrivalCutscene :
; signature imposee a 4 arguments par le moteur de cinematique). L'arrivee est
; ASYNCHRONE : la cinematique de James n'attend jamais l'assistant.
; ============================================================================

; Arme la timeline d'arrivee : ouvre la porte (sfx) tout de suite, la suite
; (apparition en fondu, fermeture, marche vers l'attente) est deroulee par
; AssistVisual_UpdateArriving sur ses propres timers.
Func AssistVisual_ArrivalBegin($iA = 0, $iB = 0, $iC = 0, $iD = 0)
    If $g_iAssistVisualState <> $ASSIST_VISUAL_STATE_PENDING Then
        Return
    EndIf
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_ARRIVING
    $g_iAssistVisualArrivalPhase = 1
    $g_hAssistVisualArrivalTimer = TimerInit()
    $g_bAssistVisualArrivalDoor = True
    TeacherCutscene_SetFlag("school_intro_door_open", 1)
EndFunc

Func AssistVisual_CloseArrivalDoor()
    If Not $g_bAssistVisualArrivalDoor Then
        Return
    EndIf
    $g_bAssistVisualArrivalDoor = False
    TeacherCutscene_SetFlag("school_intro_door_open", 0)
EndFunc

Func AssistVisual_UpdateArriving()
    Local $iElapsed = TimerDiff($g_hAssistVisualArrivalTimer)

    If $g_iAssistVisualArrivalPhase = 1 And $iElapsed >= $ASSIST_VISUAL_ARRIVE_APPEAR_MS Then
        ; Apparition en fondu devant la porte, cote classe.
        $g_iAssistVisualArrivalPhase = 2
        AssistVisual_GetDoorAnchor($g_fAssistVisualX, $g_fAssistVisualY)
        $g_hAssistVisualFadeInTimer = TimerInit()
    EndIf

    If $g_iAssistVisualArrivalPhase = 2 And $iElapsed >= $ASSIST_VISUAL_ARRIVE_CLOSE_MS Then
        ; Porte refermee, puis marche vers le point d'attente a gauche de
        ; James (Peggy file directement a son poste derriere le bureau).
        $g_iAssistVisualArrivalPhase = 3
        AssistVisual_CloseArrivalDoor()
        AssistVisual_PathReset()
        If $g_iAssistVisualRoster = $COURSE_ASSISTANT_PEGGY Then
            $g_bAssistVisualAtWait = False
            AssistVisual_BuildPathToPost()
        Else
            Local $fX = 0.0
            Local $fY = 0.0
            $g_bAssistVisualAtWait = True
            AssistVisual_GetWaitAnchor($fX, $fY)
            AssistVisual_PathAppend($fX, $fY)
        EndIf
        AssistVisual_StartWalk()
    EndIf
EndFunc

; Affichage de « Fight » : l'assistant quitte l'attente pour son poste. Si son
; arrivee n'etait pas terminee (cinematique ecourtee), elle est finie d'un coup.
Func AssistVisual_ArrivalGoPost($iA = 0, $iB = 0, $iC = 0, $iD = 0)
    If $g_iAssistVisualRoster < 0 Then
        Return
    EndIf
    Switch $g_iAssistVisualState
        Case $ASSIST_VISUAL_STATE_ARRIVING
            If $g_iAssistVisualArrivalPhase < 2 Then
                AssistVisual_GetDoorAnchor($g_fAssistVisualX, $g_fAssistVisualY)
                $g_hAssistVisualFadeInTimer = TimerInit()
            EndIf
            AssistVisual_CloseArrivalDoor()
        Case $ASSIST_VISUAL_STATE_WALK, $ASSIST_VISUAL_STATE_IDLE
            If Not $g_bAssistVisualAtWait Then
                Return ; deja parti / en poste (Peggy)
            EndIf
        Case Else
            Return
    EndSwitch

    $g_bAssistVisualAtWait = False
    AssistVisual_PathReset()
    AssistVisual_BuildPathToPost()
    If $g_iAssistVisualRoster = $COURSE_ASSISTANT_EDDY Then
        AssistVisual_ArmEddyBoogerTimer()
    ElseIf $g_iAssistVisualRoster = $COURSE_ASSISTANT_TIPPEX Then
        AssistVisual_ArmTippexBarkTimer()
    EndIf
    AssistVisual_StartWalk()
EndFunc

; ============================================================================
; Envol de Tizoc (effet declenche : il sort de la piece par la porte)
; ============================================================================

Func AssistVisual_OnTizocSaved()
    If $g_iAssistVisualRoster <> $COURSE_ASSISTANT_TIZOC Then
        Return
    EndIf
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_FLY_AWAY Or $g_iAssistVisualState = $ASSIST_VISUAL_STATE_GONE _
            Or $g_iAssistVisualState = $ASSIST_VISUAL_STATE_NONE Then
        Return
    EndIf

    Local $fX = 0.0
    Local $fY = 0.0
    AssistVisual_PathReset()
    AssistVisual_GetDoorAnchor($fX, $fY)
    AssistVisual_PathAppend($fX, $fY)
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_FLY_AWAY
EndFunc

; ============================================================================
; Update (appele chaque frame en classe, cf. Game_Update)
; ============================================================================

Func AssistVisual_Update()
    If Not Scene_IsSchool() Then
        Return
    EndIf

    ; Le projectile crotte de nez vit sa vie meme si l'assistant bouge/part.
    AssistVisual_UpdateBoger()
    AssistVisual_UpdateSceneFx($g_tEngine[$ENGINE_DELTA_MS])

    ; Tenu par sa mise en scene (Tizoc qui sauve James, issue #1138) : il ne fait
    ; que marcher la ou la partition l'envoie. Filet : relache passe le delai.
    If $g_bAssistVisualSceneHeld Then
        If TimerDiff($g_hAssistVisualSceneHeldTimer) < $ASSIST_VISUAL_SCENE_HOLD_TIMEOUT_MS Then
            If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_WALK Then AssistVisual_AdvanceWalk()
            AssistVisual_UpdateAnimFrame()
            Return
        EndIf
        AssistVisual_ReleaseScene()
    EndIf

    ; Filet : envol de Tizoc force sans passer par le hook (debug).
    If $g_iAssistVisualRoster = $COURSE_ASSISTANT_TIZOC And $g_bCourseAssistantTizocUsed Then
        AssistVisual_OnTizocSaved()
    EndIf

    ; L'envol se poursuit meme apres la desactivation de l'assistant
    ; (Scene_AdjustProfHp remet $g_iCourseAssistantActive a -1 en le sauvant).
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_FLY_AWAY Then
        AssistVisual_AdvanceWalk()
        AssistVisual_UpdateAnimFrame()
        Return
    EndIf
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_GONE Then
        Return
    EndIf

    If Not CourseAssistant_HasActiveAssistant() Then
        If $g_iAssistVisualState <> $ASSIST_VISUAL_STATE_NONE Then
            AssistVisual_Reset()
        EndIf
        Return
    EndIf

    ; Auto-spawn de secours : assistant actif sans etat visuel (save chargee
    ; directement en classe) ou arrivee restee en attente sans cinematique.
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_NONE Then
        AssistVisual_SpawnAtPost()
    EndIf
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_PENDING Then
        If Not TeacherCutscene_IsActive() Then
            AssistVisual_SpawnAtPost()
        EndIf
        Return
    EndIf

    Switch $g_iAssistVisualState
        Case $ASSIST_VISUAL_STATE_ARRIVING
            AssistVisual_UpdateArriving()
        Case $ASSIST_VISUAL_STATE_WALK
            AssistVisual_AdvanceWalk()
        Case $ASSIST_VISUAL_STATE_IDLE
            AssistVisual_UpdateIdle()
    EndSwitch

    AssistVisual_UpdateTippexBark()
    AssistVisual_UpdateAnimFrame()
EndFunc

; Aboiement de Tippex (issue #970) : a echeance, un Fx_Surprise sur lui-meme et
; un « Woof. » en texte "tap" au-dessus de sa tete, puis rearmement d'une
; nouvelle echeance. Il aboie aussi bien a son poste qu'en chemin vers le rang
; suivant ; rien d'autre de son etat ne change.
Func AssistVisual_UpdateTippexBark()
    If Int($g_iAssistVisualRoster) <> $COURSE_ASSISTANT_TIPPEX Or $g_hAssistVisualTippexBarkTimer = 0 Then
        Return
    EndIf
    If Not AssistVisual_IsVisible() Then
        Return
    EndIf
    If TimerDiff($g_hAssistVisualTippexBarkTimer) < $g_iAssistVisualTippexBarkDelayMs Then
        Return
    EndIf
    AssistVisual_ArmTippexBarkTimer()

    Gfx_PlayAtWorld($TCS_GFX_SURPRISE, $g_fAssistVisualX + $ASSIST_VISUAL_TIPPEX_BARK_OFFSET_X, _
            $g_fAssistVisualY + $ASSIST_VISUAL_TIPPEX_BARK_OFFSET_Y)
    Teacher_SpawnTapText(Render_WorldToScreenX($g_fAssistVisualX) + Render_ScaledOffset($ASSIST_VISUAL_TIPPEX_BARK_OFFSET_X), _
            Render_WorldToScreenY($g_fAssistVisualY) + Render_ScaledOffset($ASSIST_VISUAL_TIPPEX_BARK_OFFSET_Y), _
            L10n_Get("Dog"), $ASSIST_VISUAL_TIPPEX_BARK_RGB, 0, -1, _
            $TCS_TAP_TEXT_FONT_SIZE, $STUDENT_TAP_TEXT_RISE_PX, $STUDENT_TAP_TEXT_LIFE_MS)
EndFunc

Func AssistVisual_AdvanceWalk()
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_FLY_AWAY Then
        AssistVisual_AdvanceFly()
        Return
    EndIf
    Local $fStartX = $g_fAssistVisualX
    Local $fStartY = $g_fAssistVisualY
    If NavMover_IsMoving($g_iAssistVisualMover) Then NavMover_Update($g_iAssistVisualMover, NavClass_GetDeltaMs())
    ; Position ecrite meme a l'arret : une pose directe (cible inatteignable,
    ; animations coupees) est rendue ici.
    Local $fX = 0, $fY = 0
    If NavMover_GetPos($g_iAssistVisualMover, $fX, $fY) Then
        NavClass_CaseToStudentAnchor($fX, $fY, $g_fAssistVisualX, $g_fAssistVisualY)
        AssistVisual_ApplyMotionAnim($g_fAssistVisualX - $fStartX, $g_fAssistVisualY - $fStartY)
    EndIf
    If Not NavMover_IsMoving($g_iAssistVisualMover) Then AssistVisual_OnWalkArrived()
EndFunc

; Envol de Tizoc : en ligne droite vers la porte, sans la grille (il vole).
Func AssistVisual_AdvanceFly()
    Local $fStep = $ASSIST_VISUAL_FLY_SPEED * Engine_GetMoveDeltaSeconds()
    Local $fStartX = $g_fAssistVisualX
    Local $fStartY = $g_fAssistVisualY
    Local $fX = $fStartX
    Local $fY = $fStartY

    While $fStep > 0 And $g_iAssistVisualPathIndex < $g_iAssistVisualPathCount
        Local $fTargetX = $g_aAssistVisualPath[$g_iAssistVisualPathIndex][0]
        Local $fTargetY = $g_aAssistVisualPath[$g_iAssistVisualPathIndex][1]
        Local $fDeltaX = $fTargetX - $fX
        Local $fDeltaY = $fTargetY - $fY
        Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))

        If $fDistance <= $fStep Then
            $fX = $fTargetX
            $fY = $fTargetY
            $fStep -= $fDistance
            $g_iAssistVisualPathIndex += 1
        Else
            Local $fStepRatio = $fStep / $fDistance
            $fX += $fDeltaX * $fStepRatio
            $fY += $fDeltaY * $fStepRatio
            $fStep = 0
        EndIf
    WEnd

    $g_fAssistVisualX = $fX
    $g_fAssistVisualY = $fY
    AssistVisual_ApplyMotionAnim($fX - $fStartX, $fY - $fStartY)

    If $g_iAssistVisualPathIndex >= $g_iAssistVisualPathCount Then
        $g_iAssistVisualState = $ASSIST_VISUAL_STATE_GONE
    EndIf
EndFunc

Func AssistVisual_OnWalkArrived()
    ; Eddy marque une pause a chaque noeud atteint (il peut s'arreter n'importe
    ; ou sur sa trajectoire), les autres reprennent simplement leur pose.
    If $g_iAssistVisualRoster = $COURSE_ASSISTANT_EDDY And Not $g_bAssistVisualAtWait Then
        $g_hAssistVisualPauseTimer = TimerInit()
        $g_iAssistVisualPauseMs = Random($ASSIST_VISUAL_EDDY_PAUSE_MIN_MS, $ASSIST_VISUAL_EDDY_PAUSE_MAX_MS, 1)
    EndIf
    AssistVisual_EnterIdle()
EndFunc

Func AssistVisual_EnterIdle()
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_IDLE
    AssistVisual_PathReset()
    $g_bAssistVisualFacingBack = False
    ; Orientation a l'arret propre a chaque assistant (Eddy garde la direction
    ; de son dernier deplacement).
    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_DWAYNE, $COURSE_ASSISTANT_PEGGY
            $g_bAssistVisualFacingRight = False
        Case $COURSE_ASSISTANT_EDDY
            ; inchange
        Case Else ; muzot, tizoc, tippex, sherlock, nuke
            $g_bAssistVisualFacingRight = True
    EndSwitch
    ; Idle si la feuille en a une, sinon pose de face.
    If AssistVisual_GetLineFrameCount(Int($g_iAssistVisualRoster), $ASSIST_VISUAL_LINE_IDLE) > 0 Then
        AssistVisual_SetAnimLine($ASSIST_VISUAL_LINE_IDLE)
    Else
        AssistVisual_SetAnimLine($ASSIST_VISUAL_LINE_FACE)
    EndIf
EndFunc

Func AssistVisual_UpdateIdle()
    ; En attente a gauche de James (arrivee) : immobile jusqu'a « Fight ».
    If $g_bAssistVisualAtWait Then
        Return
    EndIf

    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
            ; Rejoint le bout gauche du nouveau rang quand le rang gameplay
            ; change (boucle 1 -> 2 -> 3 -> 1, rangs sans table sautes).
            Local $iTargetRow = AssistVisual_SafeWalkerRow($g_iCourseAssistantRow)
            If $iTargetRow <> $g_iAssistVisualShownRow Then
                AssistVisual_PathReset()
                AssistVisual_BuildWalkerRowPath($iTargetRow)
                AssistVisual_StartWalk()
            EndIf
        Case $COURSE_ASSISTANT_EDDY
            AssistVisual_UpdateEddyIdle()
    EndSwitch
EndFunc

Func AssistVisual_UpdateEddyIdle()
    ; Crotte de nez : prioritaire des que l'echeance est passee, a l'arret.
    If $g_hAssistVisualEddyBoogerTimer <> 0 And TimerDiff($g_hAssistVisualEddyBoogerTimer) >= $g_iAssistVisualEddyBoogerDelayMs Then
        $g_iAssistVisualState = $ASSIST_VISUAL_STATE_SPECIAL
        AssistVisual_SetAnimLine($ASSIST_VISUAL_LINE_SPECIAL)
        Return
    EndIf

    ; Fin de pause : repart vers un noeud voisin du graphe de balade.
    If $g_hAssistVisualPauseTimer <> 0 And TimerDiff($g_hAssistVisualPauseTimer) < $g_iAssistVisualPauseMs Then
        Return
    EndIf

    Local $iNext = AssistVisual_PickEddyNextNode()
    If $iNext < 0 Then
        Return
    EndIf
    Local $fX = 0.0
    Local $fY = 0.0
    AssistVisual_PathReset()
    AssistVisual_EddyNodeAnchor($iNext, $fX, $fY)
    AssistVisual_PathAppend($fX, $fY)
    $g_iAssistVisualEddyPrevNode = $g_iAssistVisualEddyNode
    $g_iAssistVisualEddyNode = $iNext
    AssistVisual_StartWalk()
EndFunc

; Prochain noeud de balade : voisin au hasard, en evitant de revenir sur ses
; pas quand une alternative existe.
Func AssistVisual_PickEddyNextNode()
    Local $aNeighbors[8]
    Local $iCount = 0
    For $i = 0 To UBound($g_aAssistEddyEdges) - 1
        Local $iOther = -1
        If Int($g_aAssistEddyEdges[$i][0]) = $g_iAssistVisualEddyNode Then
            $iOther = Int($g_aAssistEddyEdges[$i][1])
        ElseIf Int($g_aAssistEddyEdges[$i][1]) = $g_iAssistVisualEddyNode Then
            $iOther = Int($g_aAssistEddyEdges[$i][0])
        EndIf
        If $iOther < 0 Or $iCount >= UBound($aNeighbors) Then
            ContinueLoop
        EndIf
        $aNeighbors[$iCount] = $iOther
        $iCount += 1
    Next

    If $iCount <= 0 Then
        Return -1
    EndIf
    If $iCount = 1 Then
        Return $aNeighbors[0]
    EndIf
    ; Tire en excluant le noeud d'ou l'on vient.
    For $iTry = 1 To 8
        Local $iPick = $aNeighbors[Random(0, $iCount - 1, 1)]
        If $iPick <> $g_iAssistVisualEddyPrevNode Then
            Return $iPick
        EndIf
    Next
    Return $aNeighbors[Random(0, $iCount - 1, 1)]
EndFunc

; ============================================================================
; Animation
; ============================================================================

Func AssistVisual_SetAnimLine($iLine)
    If $g_iAssistVisualAnimLine = $iLine And $g_hAssistVisualAnimTimer <> 0 Then
        Return
    EndIf
    $g_iAssistVisualAnimLine = $iLine
    $g_iAssistVisualAnimFrame = 0
    $g_iAssistVisualSpecialSeq = 0
    $g_hAssistVisualAnimTimer = TimerInit()
EndFunc

; Oriente le sprite d'apres le deplacement net de la frame et choisit la ligne
; de marche (dos seulement si le mouvement remonte franchement l'ecran, pente
; >= 50% : un trajet quasi horizontal reste en marche de face ; Tippex n'a pas
; de dos).
Func AssistVisual_ApplyMotionAnim($fDx, $fDy)
    If $fDy < -0.01 And Abs($fDy) >= Abs($fDx) * 0.5 Then
        $g_bAssistVisualFacingBack = True
    ElseIf $fDy > 0.01 Then
        $g_bAssistVisualFacingBack = False
    EndIf
    If $fDx > 0.01 Then
        $g_bAssistVisualFacingRight = True
    ElseIf $fDx < -0.01 Then
        $g_bAssistVisualFacingRight = False
    EndIf

    Local $iLine = ($g_bAssistVisualFacingBack ? $ASSIST_VISUAL_LINE_WALK_BACK : $ASSIST_VISUAL_LINE_WALK_FACE)
    If AssistVisual_GetLineFrameCount(Int($g_iAssistVisualRoster), $iLine) <= 0 Then
        $iLine = $ASSIST_VISUAL_LINE_WALK_FACE
        $g_bAssistVisualFacingBack = False
    EndIf
    AssistVisual_SetAnimLine($iLine)
EndFunc

Func AssistVisual_GetAnimFrameMs()
    If $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_IDLE Then
        Return $ASSIST_VISUAL_IDLE_FRAME_MS
    EndIf
    ; Ligne de face de Tippex : c'est son idle, pas une pose fixe (issue #970).
    If $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_FACE And Int($g_iAssistVisualRoster) = $COURSE_ASSISTANT_TIPPEX Then
        Return $ASSIST_VISUAL_TIPPEX_IDLE_FRAME_MS
    EndIf
    Return $ASSIST_VISUAL_WALK_FRAME_MS
EndFunc

Func AssistVisual_UpdateAnimFrame()
    ; Ligne crotte de nez : sequence dediee (ordre et tempo par frame).
    If $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_SPECIAL Then
        AssistVisual_UpdateSpecialSequence()
        Return
    EndIf

    Local $iFrameCount = AssistVisual_GetLineFrameCount(Int($g_iAssistVisualRoster), $g_iAssistVisualAnimLine)
    If $iFrameCount <= 1 Then
        $g_iAssistVisualAnimFrame = 0
        Return
    EndIf
    If $g_hAssistVisualAnimTimer = 0 Then
        $g_hAssistVisualAnimTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hAssistVisualAnimTimer) < AssistVisual_GetAnimFrameMs() Then
        Return
    EndIf

    $g_hAssistVisualAnimTimer = TimerInit()
    $g_iAssistVisualAnimFrame = Mod($g_iAssistVisualAnimFrame + 1, $iFrameCount)
EndFunc

; Deroule la sequence de la crotte de nez ($g_aAssistEddyBogerSeq) : chaque
; entree est {frame, duree ms}, le projectile part a l'entree de la frame 9
; (index 8), puis retour a l'idle avec rearmement 30-45 s.
Func AssistVisual_UpdateSpecialSequence()
    If $g_hAssistVisualAnimTimer = 0 Then
        $g_hAssistVisualAnimTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hAssistVisualAnimTimer) < Int($g_aAssistEddyBogerSeq[$g_iAssistVisualSpecialSeq][1]) Then
        Return
    EndIf

    $g_hAssistVisualAnimTimer = TimerInit()
    $g_iAssistVisualSpecialSeq += 1
    If $g_iAssistVisualSpecialSeq >= UBound($g_aAssistEddyBogerSeq) Then
        AssistVisual_ArmEddyBoogerTimer()
        $g_hAssistVisualPauseTimer = TimerInit()
        $g_iAssistVisualPauseMs = Random($ASSIST_VISUAL_EDDY_PAUSE_MIN_MS, $ASSIST_VISUAL_EDDY_PAUSE_MAX_MS, 1)
        AssistVisual_EnterIdle()
        Return
    EndIf

    Local $iPrevFrame = $g_iAssistVisualAnimFrame
    $g_iAssistVisualAnimFrame = Int($g_aAssistEddyBogerSeq[$g_iAssistVisualSpecialSeq][0])
    If $g_iAssistVisualAnimFrame = $ASSIST_VISUAL_BOGER_SPAWN_FRAME And $iPrevFrame <> $ASSIST_VISUAL_BOGER_SPAWN_FRAME Then
        AssistVisual_SpawnBoger()
    EndIf
EndFunc

; ============================================================================
; Projectile crotte de nez
; ============================================================================

Func AssistVisual_GetBogerSheet()
    If $g_hAssistBogerSheet = 0 Then
        $g_hAssistBogerSheet = Render_LoadImage("assets/images/assistants/eddy/eddy_boger.png")
        Render_RegisterDisposer("AssistVisual_DisposeBogerSheet")
    EndIf
    Return $g_hAssistBogerSheet
EndFunc

Func AssistVisual_DisposeBogerSheet()
    If $g_hAssistBogerSheet <> 0 Then
        _GDIPlus_ImageDispose($g_hAssistBogerSheet)
        $g_hAssistBogerSheet = 0
    EndIf
EndFunc

; Fait apparaitre la crotte devant Eddy : figee sur la 1re cellule pendant la
; parabole (montee de 10 px puis chute), puis cellules 2 et 3 a l'impact.
Func AssistVisual_SpawnBoger()
    Local $iDir = ($g_bAssistVisualFacingRight ? 1 : -1)
    $g_bAssistBogerActive = True
    $g_iAssistBogerPhase = 0
    $g_fAssistBogerX = $g_fAssistVisualX + 7 + ($iDir * 9)
    $g_fAssistBogerY = $g_fAssistVisualY + 3
    $g_fAssistBogerVx = $iDir * $ASSIST_VISUAL_BOGER_VX
    $g_fAssistBogerVy = $ASSIST_VISUAL_BOGER_VY0
    ; Le sol est la ligne des pieds d'Eddy (bas du sprite = ancre + 21).
    $g_fAssistBogerGroundY = $g_fAssistVisualY + 21
    $g_iAssistBogerImpactFrame = 0
    $g_hAssistBogerImpactTimer = 0
EndFunc

Func AssistVisual_UpdateBoger()
    If Not $g_bAssistBogerActive Then
        Return
    EndIf

    If $g_iAssistBogerPhase = 0 Then
        Local $fDelta = Engine_GetMoveDeltaSeconds()
        $g_fAssistBogerVy += $ASSIST_VISUAL_BOGER_GRAVITY * $fDelta
        $g_fAssistBogerX += $g_fAssistBogerVx * $fDelta
        $g_fAssistBogerY += $g_fAssistBogerVy * $fDelta
        If $g_fAssistBogerY >= $g_fAssistBogerGroundY And $g_fAssistBogerVy > 0 Then
            $g_fAssistBogerY = $g_fAssistBogerGroundY
            $g_iAssistBogerPhase = 1
            $g_iAssistBogerImpactFrame = 1
            $g_hAssistBogerImpactTimer = TimerInit()
        EndIf
        Return
    EndIf

    ; Impact : cellules 2 puis 3, puis disparition.
    If TimerDiff($g_hAssistBogerImpactTimer) < $ASSIST_VISUAL_BOGER_IMPACT_FRAME_MS Then
        Return
    EndIf
    $g_hAssistBogerImpactTimer = TimerInit()
    $g_iAssistBogerImpactFrame += 1
    If $g_iAssistBogerImpactFrame > 2 Then
        $g_bAssistBogerActive = False
    EndIf
EndFunc

; ============================================================================
; Bulle de replique (ex. Peggy)
; ============================================================================

Func AssistVisual_Say($sText, $bEvent = False)
    $sText = String($sText)
    If $sText = "" Or Not AssistVisual_IsVisible() Then
        Return
    EndIf
    $g_sAssistVisualSayText = $sText
    $g_hAssistVisualSayTimer = TimerInit()
    $g_iAssistVisualSayMs = TeacherCutscene_SayDurationMs($sText)
    $g_bAssistVisualSayEvent = $bEvent
EndFunc

; ============================================================================
; Mises en scene de l'original (L_TriggerHelper, issue #1138)
; ============================================================================

; Tizoc sauve James : il reste en classe, hors de son automate, jusqu'a ce que
; sa partition le fasse repartir (AssistVisual_ReleaseScene).
Func AssistVisual_HoldForScene()
    If Not AssistVisual_IsVisible() Then Return
    $g_bAssistVisualSceneHeld = True
    $g_hAssistVisualSceneHeldTimer = TimerInit()
EndFunc

; helper.leave() de Tizoc : il s'envole par la porte.
Func AssistVisual_ReleaseScene()
    If Not $g_bAssistVisualSceneHeld Then Return
    $g_bAssistVisualSceneHeld = False
    $g_hAssistVisualSceneHeldTimer = 0
    AssistVisual_OnTizocSaved()
EndFunc

; helper.gotoXY(teacher.cx - 1, teacher.cy) : il rejoint la case voisine de
; James, cote couloir.
Func AssistVisual_GoNextToTeacher()
    If Not AssistVisual_IsVisible() Then Return
    Local $iX = 0, $iY = 0
    NavClass_GetTeacherCell($iX, $iY)
    Local $fX = 0, $fY = 0
    NavClass_CaseToStudentAnchor($iX - 1, $iY, $fX, $fY)
    AssistVisual_PathReset()
    AssistVisual_PathAppend($fX, $fY)
    AssistVisual_StartWalk()
EndFunc

; Vrai quand il n'a plus de chemin a parcourir.
Func AssistVisual_IsWalking()
    Return ($g_iAssistVisualState = $ASSIST_VISUAL_STATE_WALK)
EndFunc

; helper.jump(n).
Func AssistVisual_StartJump($fPower)
    If $g_fAssistVisualHopMs < $g_iAssistVisualHopDur Then Return
    $g_iAssistVisualHopDur = SkillScoreUnits_JumpMs($fPower)
    $g_fAssistVisualHopPeak = SkillScoreUnits_JumpPeak($fPower)
    $g_fAssistVisualHopMs = 0
EndFunc

; fx.blink(helper, col, count, duration) : la teinte suit 0.9 x |sin(n x pi x t)|.
Func AssistVisual_StartBlink($iRgb, $iCount, $iDurationMs)
    If $iDurationMs <= 0 Then Return
    $g_iAssistVisualBlinkRgb = $iRgb
    $g_iAssistVisualBlinkCount = $iCount
    $g_iAssistVisualBlinkDur = $iDurationMs
    $g_fAssistVisualBlinkMs = 0
EndFunc

Func AssistVisual_UpdateSceneFx($fDeltaMs)
    If $g_fAssistVisualHopMs < $g_iAssistVisualHopDur Then $g_fAssistVisualHopMs += $fDeltaMs
    If $g_iAssistVisualBlinkDur > 0 Then
        $g_fAssistVisualBlinkMs += $fDeltaMs
        If $g_fAssistVisualBlinkMs >= $g_iAssistVisualBlinkDur Then $g_iAssistVisualBlinkDur = 0
    EndIf
EndFunc

; Hauteur du saut en cours, en unites monde (negative : vers le haut).
Func AssistVisual_GetHopOffsetY()
    If $g_iAssistVisualHopDur <= 0 Or $g_fAssistVisualHopMs >= $g_iAssistVisualHopDur Then Return 0
    Return SkillHop_OffsetY($g_fAssistVisualHopMs / $g_iAssistVisualHopDur, $g_fAssistVisualHopPeak, 1)
EndFunc

; Part de teinte du clignotement a cette frame (0 = aucune).
Func AssistVisual_GetBlinkFactor()
    If $g_iAssistVisualBlinkDur <= 0 Then Return 0
    Return SkillScore_BlinkAlpha($g_iAssistVisualBlinkCount, $g_iAssistVisualBlinkDur, $g_fAssistVisualBlinkMs)
EndFunc

; Pieds montres de l'assistant (en l'air pendant un saut) et hauteur de son
; sprite, en coordonnees monde : le point d'ou partent ses effets.
Func AssistVisual_GetDisplayFeet(ByRef $iX, ByRef $iY, ByRef $iHeight)
    If Not AssistVisual_IsVisible() Then Return False
    $iX = Int($g_fAssistVisualX) + 7
    $iY = Int($g_fAssistVisualY) + 21 + AssistVisual_GetHopOffsetY()
    $iHeight = $ASSIST_VISUAL_FRAME_H
    Return True
EndFunc

; ============================================================================
; Rendu
; ============================================================================

Func AssistVisual_IsVisible()
    ; Tenu par sa mise en scene : il survit a sa desactivation (Tizoc).
    If $g_bAssistVisualSceneHeld Then Return Scene_IsSchool()
    Switch $g_iAssistVisualState
        Case $ASSIST_VISUAL_STATE_NONE, $ASSIST_VISUAL_STATE_PENDING, $ASSIST_VISUAL_STATE_GONE
            Return False
        Case $ASSIST_VISUAL_STATE_ARRIVING
            ; Visible seulement une fois apparu devant la porte (phase 2+).
            If $g_iAssistVisualArrivalPhase < 2 Then
                Return False
            EndIf
        Case $ASSIST_VISUAL_STATE_FLY_AWAY
            Return Scene_IsSchool() ; l'envol survit a la desactivation
    EndSwitch
    Return (Scene_IsSchool() And CourseAssistant_HasActiveAssistant())
EndFunc

; Dwayne a-t-il fini de rejoindre son poste, campe derriere le siege surveille ?
; (issue #642) True seulement une fois immobile a son poste (etat IDLE, plus en
; attente a gauche de James) : les particules de la place ne s'emettent qu'alors.
Func AssistVisual_IsDwayneAtPost()
    If $g_iAssistVisualRoster <> $COURSE_ASSISTANT_DWAYNE Then
        Return False
    EndIf
    Return ($g_iAssistVisualState = $ASSIST_VISUAL_STATE_IDLE And Not $g_bAssistVisualAtWait)
EndFunc

; Cle de profondeur : meme convention que les eleves en deplacement (#583).
Func AssistVisual_GetDepthY()
    Return $g_fAssistVisualY + $STUDENT_WALK_DEPTH_OFFSET
EndFunc

Func AssistVisual_GetWorldX()
    Return $g_fAssistVisualX
EndFunc

; Alpha courant : fondu d'apparition a la porte, fondu sortant de l'envol de
; Tizoc a l'approche de la porte.
Func AssistVisual_GetAlpha()
    Local $fAlpha = 1.0
    If $g_hAssistVisualFadeInTimer <> 0 Then
        Local $fProgress = TimerDiff($g_hAssistVisualFadeInTimer) / $ASSIST_VISUAL_FADE_IN_MS
        If $fProgress >= 1.0 Then
            $g_hAssistVisualFadeInTimer = 0
        Else
            $fAlpha = $fProgress
        EndIf
    EndIf

    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_FLY_AWAY And $g_iAssistVisualPathCount > 0 Then
        Local $fEndX = $g_aAssistVisualPath[$g_iAssistVisualPathCount - 1][0]
        Local $fEndY = $g_aAssistVisualPath[$g_iAssistVisualPathCount - 1][1]
        Local $fDx = $fEndX - $g_fAssistVisualX
        Local $fDy = $fEndY - $g_fAssistVisualY
        Local $fRemaining = Sqrt(($fDx * $fDx) + ($fDy * $fDy))
        If $fRemaining < $ASSIST_VISUAL_FLY_FADE_DIST Then
            Local $fFlyAlpha = $fRemaining / $ASSIST_VISUAL_FLY_FADE_DIST
            If $fFlyAlpha < $fAlpha Then
                $fAlpha = $fFlyAlpha
            EndIf
        EndIf
    EndIf

    If $fAlpha < 0 Then
        $fAlpha = 0
    EndIf
    Return $fAlpha
EndFunc

Func AssistVisual_Draw()
    If Not AssistVisual_IsVisible() Then
        Return
    EndIf
    Local $iRoster = Int($g_iAssistVisualRoster)
    Local $hSheet = AssistantComposit_GetSheet($iRoster)
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iFrameCount = AssistVisual_GetLineFrameCount($iRoster, $g_iAssistVisualAnimLine)
    If $iFrameCount < 1 Then
        $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_FACE
        $iFrameCount = 1
    EndIf
    Local $iFrame = $g_iAssistVisualAnimFrame
    If $iFrame < 0 Or $iFrame >= $iFrameCount Then
        $iFrame = 0
    EndIf
    Local $iSrcX = $iFrame * $ASSIST_VISUAL_FRAME_W
    Local $iSrcY = $g_iAssistVisualAnimLine * $ASSIST_VISUAL_FRAME_H

    ; Sprite cale sur l'ancre comme le composite eleve : centre en ancre+7,
    ; bas du sprite en ancre+21.
    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iScreenX = Render_WorldToScreenX($g_fAssistVisualX)
    Local $iScreenY = Render_WorldToScreenY($g_fAssistVisualY)
    Local $iDstX = $iScreenX + Render_ScaledOffset(7 - Int($ASSIST_VISUAL_FRAME_W / 2))
    ; helper.jump (issue #1138) : le sprite decolle, l'ombre reste au sol.
    Local $iDstY = Render_WorldToScreenY($g_fAssistVisualY + AssistVisual_GetHopOffsetY()) _
            + Render_ScaledOffset(21 - $ASSIST_VISUAL_FRAME_H)
    Local $iDstW = Render_ScaledSize($ASSIST_VISUAL_FRAME_W)
    Local $iDstH = Render_ScaledSize($ASSIST_VISUAL_FRAME_H)

    ; Ombre au sol (issue #690) : dessinee hors du miroir de flip, sous les pieds,
    ; avec l'alpha courant de l'assistant (fondu d'arrivee / depart).
    Render_DrawCharacterShadow($hGraphics, _
            $iScreenX + Render_ScaledOffset(7 + $ASSIST_VISUAL_OMBRE_OFFSET_X), _
            $iScreenY + Render_ScaledOffset(21 + $ASSIST_VISUAL_OMBRE_OFFSET_Y), _
            AssistVisual_GetAlpha())

    ; Feuilles orientees a DROITE : miroir horizontal pour regarder a gauche
    ; (autour du centre du sprite, patron des eleves #583).
    Local $bFlip = (Not $g_bAssistVisualFacingRight)
    Local $iMirrorTranslateX = ($iDstX * 2) + $iDstW
    If $bFlip Then
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    EndIf

    Local $fAlpha = AssistVisual_GetAlpha()
    Local $fBlink = AssistVisual_GetBlinkFactor()
    If $fBlink > 0 Then
        ; fx.blink (issue #1138) : la teinte monte et retombe a chaque pulsation.
        ; Handle partage (issue #737), ne pas disposer.
        Local $hBlinkAttributes = Render_ApplyColorizeImageAttributes($g_iAssistVisualBlinkRgb, $fBlink, $fAlpha)
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iSrcX, $iSrcY, $ASSIST_VISUAL_FRAME_W, $ASSIST_VISUAL_FRAME_H, $iDstX, $iDstY, $iDstW, $iDstH, $hBlinkAttributes)
    ElseIf $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iSrcX, $iSrcY, $ASSIST_VISUAL_FRAME_W, $ASSIST_VISUAL_FRAME_H, $iDstX, $iDstY, $iDstW, $iDstH)
    Else
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iSrcX, $iSrcY, $ASSIST_VISUAL_FRAME_W, $ASSIST_VISUAL_FRAME_H, $iDstX, $iDstY, $iDstW, $iDstH, $hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iSrcX, $iSrcY, $ASSIST_VISUAL_FRAME_W, $ASSIST_VISUAL_FRAME_H, $iDstX, $iDstY, $iDstW, $iDstH)
        EndIf
    EndIf

    If $bFlip Then
        ; Inverse du miroir plutot que ResetTransform (#703) : preserve un transform
        ; exterieur (shake de scene) au lieu de l'ecraser.
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
        _GDIPlus_GraphicsTranslateTransform($hGraphics, -$iMirrorTranslateX, 0)
    EndIf
EndFunc

; Overlays hors tri de profondeur (projectile + bulle de replique). A appeler
; apres le rendu de la classe, dans la couche des textes flottants.
Func AssistVisual_DrawOverlays($hGraphics)
    If $hGraphics = 0 Or Not Scene_IsSchool() Then
        Return
    EndIf

    ; Projectile crotte de nez.
    If $g_bAssistBogerActive Then
        Local $hSheet = AssistVisual_GetBogerSheet()
        If $hSheet <> 0 Then
            Local $iFrame = ($g_iAssistBogerPhase = 0 ? 0 : $g_iAssistBogerImpactFrame)
            If $iFrame > 2 Then
                $iFrame = 2
            EndIf
            Local $iDstX = Render_WorldToScreenX($g_fAssistBogerX) - Render_ScaledOffset(Int($ASSIST_VISUAL_BOGER_FRAME_W / 2))
            Local $iDstY = Render_WorldToScreenY($g_fAssistBogerY) - Render_ScaledOffset($ASSIST_VISUAL_BOGER_FRAME_H - 1)
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iFrame * $ASSIST_VISUAL_BOGER_FRAME_W, 0, _
                    $ASSIST_VISUAL_BOGER_FRAME_W, $ASSIST_VISUAL_BOGER_FRAME_H, _
                    $iDstX, $iDstY, Render_ScaledSize($ASSIST_VISUAL_BOGER_FRAME_W), Render_ScaledSize($ASSIST_VISUAL_BOGER_FRAME_H))
        EndIf
    EndIf

    ; Bulle de replique au-dessus de la tete de l'assistant.
    If $g_sAssistVisualSayText <> "" Then
        If TimerDiff($g_hAssistVisualSayTimer) >= $g_iAssistVisualSayMs Then
            $g_sAssistVisualSayText = ""
        ElseIf AssistVisual_IsVisible() Then
            Local $iAnchorX = Render_WorldToScreenX($g_fAssistVisualX) + Render_ScaledOffset(7)
            Local $iAnchorY = Render_WorldToScreenY($g_fAssistVisualY + AssistVisual_GetHopOffsetY()) _
                    + Render_ScaledOffset(21 - $ASSIST_VISUAL_FRAME_H)
            ; helper.event (issue #1138) : la bulle d'evenement, fond bleu.
            Local $iSayBg = ($g_bAssistVisualSayEvent ? $ASSIST_VISUAL_EVENT_BG_COLOR : $TCS_SAY_BG_COLOR)
            Local $iSayText = ($g_bAssistVisualSayEvent ? $COLOR_WHITE : $TCS_SAY_TEXT_COLOR)
            Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY - 4, $g_sAssistVisualSayText, _
                    $iSayBg, True, $TCS_SAY_BORDER_COLOR, True, $iSayText, 2)
        EndIf
    EndIf
EndFunc

; ============================================================================
; Survol de l'assistant : popup nom + description (US #739)
; ----------------------------------------------------------------------------
; Le survol est pixel-perfect sur la frame REELLEMENT dessinee (feuille +
; cellule + miroir), donc pas de popup sur le vide de la boite englobante. Il est
; coupe pendant les transitions ou l'assistant n'est pas pleinement present :
; fondu d'apparition a la porte et envol de Tizoc.
; ============================================================================

; Point ecran sur un pixel opaque du sprite de l'assistant. La geometrie doit
; rester identique a AssistVisual_Draw, sinon le masque alpha est decale.
Func AssistVisual_IsPointOnSprite($iPointX, $iPointY)
    If Not AssistVisual_IsVisible() Then
        Return False
    EndIf
    If $g_hAssistVisualFadeInTimer <> 0 Or $g_iAssistVisualState = $ASSIST_VISUAL_STATE_FLY_AWAY Then
        Return False
    EndIf

    Local $iRoster = Int($g_iAssistVisualRoster)
    Local $hSheet = AssistantComposit_GetSheet($iRoster)
    If $hSheet = 0 Then
        Return False
    EndIf

    ; Repli sur la ligne "face" comme au dessin, mais sans toucher aux globals
    ; d'animation (le survol ne doit rien modifier).
    Local $iLine = $g_iAssistVisualAnimLine
    Local $iFrameCount = AssistVisual_GetLineFrameCount($iRoster, $iLine)
    If $iFrameCount < 1 Then
        $iLine = $ASSIST_VISUAL_LINE_FACE
        $iFrameCount = 1
    EndIf
    Local $iFrame = $g_iAssistVisualAnimFrame
    If $iFrame < 0 Or $iFrame >= $iFrameCount Then
        $iFrame = 0
    EndIf

    Local $iScreenX = Render_WorldToScreenX($g_fAssistVisualX)
    Local $iScreenY = Render_WorldToScreenY($g_fAssistVisualY)
    Return HitTest_PointOnBitmapOpaque($hSheet, _
            $iScreenX + Render_ScaledOffset(7 - Int($ASSIST_VISUAL_FRAME_W / 2)), _
            $iScreenY + Render_ScaledOffset(21 - $ASSIST_VISUAL_FRAME_H), _
            Render_ScaledSize($ASSIST_VISUAL_FRAME_W), Render_ScaledSize($ASSIST_VISUAL_FRAME_H), _
            $iFrame * $ASSIST_VISUAL_FRAME_W, $iLine * $ASSIST_VISUAL_FRAME_H, _
            $ASSIST_VISUAL_FRAME_W, $ASSIST_VISUAL_FRAME_H, $WORLD_RENDER_SCALE, _
            $iPointX, $iPointY, Not $g_bAssistVisualFacingRight)
EndFunc

Func AssistVisual_UpdateHover($iMouseX, $iMouseY)
    $g_bAssistVisualHovered = AssistVisual_IsPointOnSprite($iMouseX, $iMouseY)
EndFunc

; Cartouche sous le curseur, meme mecanique que la popup de nom de decor
; (Render_DrawDecorNameTip) : cache texte-keye + MouseTip_BlitAtCursor. Le texte
; suit la convention "Titre|Texte" (nom en couleur accent, description en corps).
Func AssistVisual_DrawHoverTip($hGfx)
    If $hGfx = 0 Or Not $g_bAssistVisualHovered Then
        Return
    EndIf

    Local $iRoster = Int($g_iAssistVisualRoster)
    Local $mParams[]
    $mParams["nom_assistant"] = Assistants_GetName($iRoster)
    $mParams["description_assistant"] = Assistants_GetDescription($iRoster)
    Local $sText = L10n_Get("AssistantTip", $mParams)
    If $sText = "" Then
        Return
    EndIf

    AssistVisual_EnsureTipCache($hGfx, $sText)
    If $g_hAssistVisualTipBmp = 0 Then
        Return
    EndIf
    MouseTip_BlitAtCursor($hGfx, "assistant_tip", $g_hAssistVisualTipBmp, $g_iAssistVisualTipW, $g_iAssistVisualTipH)
EndFunc

Func AssistVisual_EnsureTipCache($hMeasureGfx, $sText)
    If $g_hAssistVisualTipBmp <> 0 And $g_sAssistVisualTipCacheText = $sText Then Return

    AssistVisual_DisposeTipCache()

    Local $sTitle = ""
    Local $sBody = $sText
    Local $iSep = StringInStr($sText, "|")
    If $iSep > 0 Then
        $sTitle = StringLeft($sText, $iSep - 1)
        $sBody = StringMid($sText, $iSep + 1)
    EndIf

    ; Largeur au contenu (+2px anti-retour a la ligne), plafonnee pour que les
    ; longues descriptions s'enroulent.
    Local $iContentW = SkillsUi_MeasureSmallTextWidth($hMeasureGfx, $sBody, $FONT_SMALL)
    If $sTitle <> "" Then
        Local $iTitleW = SkillsUi_MeasureSmallTextWidth($hMeasureGfx, $sTitle, $FONT_SMALL)
        If $iTitleW > $iContentW Then
            $iContentW = $iTitleW
        EndIf
    EndIf
    $iContentW += 2
    Local $iMaxContentW = Render_HudScaled($ASSIST_VISUAL_TIP_MAX_W) - ($SMALL_TEXT_PADDING_X * 2)
    If $iContentW > $iMaxContentW Then
        $iContentW = $iMaxContentW
    EndIf
    If $iContentW < 1 Then
        Return
    EndIf

    Local $iTitleH = 0
    If $sTitle <> "" Then
        $iTitleH = SkillsUi_MeasureWrappedSmallTextHeight($hMeasureGfx, $sTitle, $FONT_SMALL, $iContentW)
    EndIf
    Local $iBodyH = SkillsUi_MeasureTokenizedSmallTextHeight($hMeasureGfx, $sBody, $FONT_SMALL, $iContentW)

    Local $iW = $iContentW + ($SMALL_TEXT_PADDING_X * 2)
    Local $iH = $iTitleH + $iBodyH

    Local $hBmp = 0, $hG = 0
    If Not MouseTip_CreateBitmap($iW, $iH, $hBmp, $hG) Then Return

    Local $iBodyY = 0
    If $sTitle <> "" Then
        Render_DrawSmallTextOnGraphics($hG, $sTitle, 0, 0, $FONT_SMALL, $SKILLS_UI_POPUP_NAME_COLOR, $iContentW, $iTitleH)
        ; Meme rapprochement titre/corps que les popups d'objet.
        $iBodyY = $iTitleH - Render_HudScaled(2)
    EndIf
    SkillsUi_DrawTokenizedSmallText($hG, $sBody, 0, $iBodyY, $FONT_SMALL, $SKILLS_UI_POPUP_TEXT_COLOR, $iContentW)

    _GDIPlus_GraphicsDispose($hG)

    Render_RegisterDisposer("AssistVisual_DisposeTipCache")
    $g_hAssistVisualTipBmp = $hBmp
    $g_sAssistVisualTipCacheText = $sText
    $g_iAssistVisualTipW = $iW
    $g_iAssistVisualTipH = $iH
EndFunc

Func AssistVisual_DisposeTipCache()
    If $g_hAssistVisualTipBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hAssistVisualTipBmp)
        $g_hAssistVisualTipBmp = 0
    EndIf
    $g_sAssistVisualTipCacheText = ""
    $g_iAssistVisualTipW = 0
    $g_iAssistVisualTipH = 0
EndFunc

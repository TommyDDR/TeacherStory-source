#include-once

; ============================================================================
; Presence visuelle de l'assistant de cours en classe (issue #615, US #1164)
; ----------------------------------------------------------------------------
; Les effets gameplay vivent dans CourseAssistant.au3 (issue #509) ; ce module
; ne gere QUE la representation : arrivee par le couloir et la porte, poste,
; deplacements propres a chaque assistant, sortie, sprite anime, bulle de
; replique et projectile crotte de nez d'Eddy.
;
; Deplacements (US #1164, Helper.hx et iso/h/*.hx de l'original ; regles pures
; dans HelperRules.au3) : tout se fait en cases, dans la grille de la classe
; (NavClass.au3), a la vitesse des Helper (x 0.5 pour Tippex et Eddy).
; - Arrivee (Helper.arrival) : lancee quand James atteint la porte cote couloir.
;   L'assistant descend le couloir jusqu'a la porte, disparait (la porte s'ouvre
;   100 ms plus tard), reapparait sur EXIT 300 ms apres, puis rejoint son poste
;   pendant que la porte se referme. Nuke dit sa replique en arrivant.
; - Poste (defaultPos) : a cote de la porte par defaut ; Peggy, Nuke et Tizoc
;   ont le leur.
; - Une fois la partie lancee : Muzot, Sherlock et Tippex font leur ronde de
;   rang (equivalent de L_HelperMoveTo, dont le declencheur vit cote serveur),
;   Dwayne rejoint le siege surveille (L_SupervisorChoice), Eddy se balade.
; - Sortie (Helper.leave) : en fin de cours, et pour Tizoc apres avoir soigne
;   James. EXIT, disparition, reapparition dans le couloir, 8 cases de couloir.
;
; Feuilles : assets/images/assistants/[name]/[name].png (chargees en lazy par
; AssistantComposit_GetSheet), cellules 26x37, regardant a DROITE par defaut
; (miroir horizontal pour aller a gauche). Lignes : face, marche face, dos,
; marche dos, idle (optionnelle), crotte de nez (Eddy). Le nombre de frames
; varie par ligne et par assistant (AssistVisual_GetLineFrameCount).
;
; Position stockee en "espace ancre eleve" (NavClass_CaseToStudentAnchor), comme
; les eleves en deplacement (#583) : profondeur = ancre Y +
; $STUDENT_WALK_DEPTH_OFFSET. Dans le couloir, l'assistant sort du tri de la
; classe et passe avec James et le livreur (Render_DrawSchoolCorridorActors).
; L'etat est purement runtime : rien n'est persiste, l'assistant est replace au
; chargement d'une save (auto-spawn dans AssistVisual_Update).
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
        $ASSIST_VISUAL_STATE_LEAVING, _
        $ASSIST_VISUAL_STATE_GONE

; Etapes des sequences scriptees de l'arrivee et de la sortie (le cm de
; Helper.arrival et Helper.leave), deroulees par AssistVisual_Update sans jamais
; bloquer la cinematique de James.
Global Enum _
        $ASSIST_VISUAL_SCRIPT_NONE = 0, _
        $ASSIST_VISUAL_SCRIPT_ARRIVE_CORRIDOR, _ ; descend le couloir jusqu'a la porte
        $ASSIST_VISUAL_SCRIPT_ARRIVE_HIDDEN, _   ; disparu, porte ouverte apres 100 ms
        $ASSIST_VISUAL_SCRIPT_ARRIVE_SHOWN, _    ; reapparu sur EXIT, 100 ms
        $ASSIST_VISUAL_SCRIPT_LEAVE_TO_EXIT, _   ; marche jusqu'a EXIT
        $ASSIST_VISUAL_SCRIPT_LEAVE_HIDDEN, _    ; disparu, 300 ms
        $ASSIST_VISUAL_SCRIPT_LEAVE_SHOWN, _     ; reapparu dans le couloir, 300 ms
        $ASSIST_VISUAL_SCRIPT_LEAVE_CORRIDOR, _  ; descend le couloir de 8 cases
        $ASSIST_VISUAL_SCRIPT_LEAVE_FADE         ; disparition finale

; --- Reglages ----------------------------------------------------------------
; Iso.setVisible : apparition et disparition en 250 ms (en fondu).
Global Const $ASSIST_VISUAL_FADE_MS = 250
Global Const $ASSIST_VISUAL_WALK_FRAME_MS = $WALK_FRAME_DEFAULT_MS    ; cadence des frames de marche (cf. James)
Global Const $ASSIST_VISUAL_IDLE_FRAME_MS = 170
; Tippex n'a pas de ligne idle dediee : sa pose d'arret EST la ligne de face,
; qui porte 2 frames d'idle a jouer plus vite que la cadence de marche (#970).
Global Const $ASSIST_VISUAL_TIPPEX_IDLE_FRAME_MS = 100
; Filet de la mise en scene qui tient l'assistant (sauvetage de Tizoc, #1138).
Global Const $ASSIST_VISUAL_SCENE_HOLD_TIMEOUT_MS = 15000
; helper.event (issue #1138) : le fond bleu des bulles d'evenement de l'original,
; celui de t.event ($SKS_EVENT_BG_COLOR, SkillScore.au3, inclus apres ce module).
Global Const $ASSIST_VISUAL_EVENT_BG_COLOR = 0xFF1B597D

; Crotte de nez d'Eddy, a l'arret.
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

; Sequence de l'animation crotte de nez (frames 0-based de la ligne 6, duree
; ms) : « 1, 2, 3, 4 (250), 3, 4 (500), 5, 6, 7, 8, 9, 10, 11 » en 1-based.
; Le projectile part a la frame 9 (index 8).
Global $g_aAssistEddyBogerSeq[13][2] = [ _
        [0, 100], [1, 100], [2, 100], [3, 250], _
        [2, 100], [3, 500], _
        [4, 100], [5, 100], [6, 100], [7, 100], [8, 100], [9, 100], [10, 100] _
        ]

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iAssistVisualRoster = -1                 ; roster affiche (survit a la
;                                                    desactivation : sortie de Tizoc)
Global $g_iAssistVisualState = $ASSIST_VISUAL_STATE_NONE
Global $g_fAssistVisualX = 0.0                     ; ancre, monde
Global $g_fAssistVisualY = 0.0
; Mover de la grille de la classe (NavMover.au3) qui porte la marche.
Global $g_iAssistVisualMover = -1
Global $g_bAssistVisualFacingRight = True          ; feuilles orientees a droite
Global $g_bAssistVisualFacingBack = False
Global $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_FACE
Global $g_iAssistVisualAnimFrame = 0
Global $g_hAssistVisualAnimTimer = 0
; Sequence scriptee en cours (arrivee, sortie) et temps passe dans son etape.
Global $g_iAssistVisualScriptPhase = $ASSIST_VISUAL_SCRIPT_NONE
Global $g_fAssistVisualScriptMs = 0
; Porte ouverte par l'arrivee, et sa fermeture differee (300>>closeDoor()).
Global $g_bAssistVisualDoorOpen = False
Global $g_fAssistVisualDoorCloseMs = -1
; fl_visible et son fondu (0 = invisible, 1 = visible ; progression lineaire).
Global $g_bAssistVisualShown = False
Global $g_fAssistVisualFade = 0.0
; helper.active : arrive a son poste (faux pendant l'arrivee et la sortie).
Global $g_bAssistVisualActive = False
; man.gameStarted : « Fight » passe, James revenu au tableau.
Global $g_bAssistVisualGameStarted = False
; A la fin de la marche en cours : orientation a prendre (0 : inchangee) et
; arrivee au poste (helper.active).
Global $g_iAssistVisualArriveDir = 0
Global $g_bAssistVisualArrivePost = False
Global $g_iAssistVisualSpecialSeq = 0              ; index dans la sequence crotte de nez
Global $g_iAssistVisualShownRow = -1               ; rang vise par la ronde (-1 : aucun)
Global $g_bAssistVisualSupervising = False         ; Dwayne envoye au siege surveille
Global $g_fAssistVisualEddyWanderMs = 0            ; prochaine balade d'Eddy (decompte)
Global $g_hAssistVisualEddyBoogerTimer = 0
Global $g_iAssistVisualEddyBoogerDelayMs = 0
Global $g_hAssistVisualTippexBarkTimer = 0
Global $g_iAssistVisualTippexBarkDelayMs = 0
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
; Cases (grille de la classe)
; ============================================================================

; Genre de poste de l'assistant (HelperRules.au3).
Func AssistVisual_PostKind($iRoster)
    Switch Int($iRoster)
        Case $COURSE_ASSISTANT_PEGGY
            Return $HELPER_POST_PEGGY
        Case $COURSE_ASSISTANT_NUKE
            Return $HELPER_POST_NUKE
        Case $COURSE_ASSISTANT_TIZOC
            Return $HELPER_POST_TIZOC
    EndSwitch
    Return $HELPER_POST_DEFAULT
EndFunc

; Poste de l'assistant affiche (defaultPos) et son orientation d'arrivee.
Func AssistVisual_GetPostCell(ByRef $iX, ByRef $iY, ByRef $iDir)
    HelperRules_GetPost(AssistVisual_PostKind($g_iAssistVisualRoster), $NAV_CLASS_EXIT_X, $NAV_CLASS_EXIT_Y, $iX, $iY, $iDir)
EndFunc

; Case de ronde d'un marcheur (Muzot, Sherlock, Tippex) : a gauche du siege le
; plus a gauche du rang. False si le rang n'a pas de table.
Func AssistVisual_GetRowCell($iRow, ByRef $iX, ByRef $iY)
    Local $iLeftCol = CourseAssistant_RowLeftmostTableCol($iRow)
    If $iLeftCol < 0 Then Return False
    NavGrid_SeatCell($iRow, $iLeftCol, $iX, $iY)
    $iX -= 1
    Return True
EndFunc

; Case du siege surveille par Dwayne. False si aucun siege n'est surveille.
Func AssistVisual_GetSupervisorCell(ByRef $iX, ByRef $iY)
    Local $iRow = -1, $iCol = -1
    If Not CourseAssistant_GetWatchedSeat($iRow, $iCol) Then Return False
    NavGrid_SeatCell($iRow, $iCol, $iX, $iY)
    Return True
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

; Helper.goto : une cible bloquee (grille de James) glisse en x jusqu'a une
; case libre. Rend la colonne retenue.
Func AssistVisual_SlideTarget($iX, $iY)
    NavClass_EnsureGrid()
    Local $aBlocked[$NAV_CLASS_RWID + 1]
    For $i = 0 To $NAV_CLASS_RWID
        $aBlocked[$i] = (NavGrid_IsBlocked($i, $iY, $NAV_ACTOR_TEACHER) ? 1 : 0)
    Next
    Return HelperRules_SlideToFree($iX, $aBlocked, $NAV_CLASS_RWID)
EndFunc

; ============================================================================
; Marche
; ============================================================================

; Mover de l'assistant, a la vitesse des Helper (x 0.5 pour Tippex et Eddy).
; Position dans la case : celle de James (Helper.getInCasePos).
Func AssistVisual_EnsureMover()
    Local $fSpeed = $NAV_SPEED_HELPER
    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_TIPPEX, $COURSE_ASSISTANT_EDDY
            $fSpeed *= $HELPER_SLOW_SPEED_MUL
    EndSwitch
    If Not NavMover_IsValid($g_iAssistVisualMover) Then
        $g_iAssistVisualMover = NavMover_Create($fSpeed, $NAV_MIN_SPEED_HELPER, $NAV_INCASE_MODE_TEACHER)
    EndIf
    NavMover_SetSpeed($g_iAssistVisualMover, $fSpeed, $NAV_MIN_SPEED_HELPER)
    Return $g_iAssistVisualMover
EndFunc

; Ecrit l'ancre monde depuis la position du mover.
Func AssistVisual_WritePos()
    Local $fX = 0, $fY = 0
    If NavMover_GetPos($g_iAssistVisualMover, $fX, $fY) Then
        NavClass_CaseToStudentAnchor($fX, $fY, $g_fAssistVisualX, $g_fAssistVisualY)
    EndIf
EndFunc

; setPos : pose directe dans une case.
Func AssistVisual_PlaceCell($iX, $iY)
    NavMover_PlaceCell(AssistVisual_EnsureMover(), $iX, $iY)
    AssistVisual_WritePos()
EndFunc

; helper.gotoXY(x, y, mult) : marche vers la case, glissee si elle est bloquee.
; A l'arrivee, l'assistant prend l'orientation $iArriveDir (0 : il garde la
; sienne) ; $bPost : c'est son arrivee au poste (helper.active). Les sequences
; scriptees (arrivee, sortie) gardent leur etat et suivent elles-memes la fin
; de la marche.
Func AssistVisual_Goto($iX, $iY, $fMul = 1.0, $iArriveDir = 0, $bPost = False)
    $iX = AssistVisual_SlideTarget($iX, $iY)
    Local $iMover = AssistVisual_EnsureMover()
    Local $fFromX = 0, $fFromY = 0
    NavMover_GetPos($iMover, $fFromX, $fFromY)
    $g_iAssistVisualArriveDir = $iArriveDir
    $g_bAssistVisualArrivePost = $bPost
    NavClass_MoverGoto($iMover, $fFromX, $fFromY, $iX, $iY, $NAV_ACTOR_OTHER, $fMul)
    AssistVisual_WritePos()
    ; Iso.goto : un acteur qu'on fait marcher redevient visible.
    AssistVisual_SetShown(True)
    If $g_iAssistVisualState <> $ASSIST_VISUAL_STATE_ARRIVING And $g_iAssistVisualState <> $ASSIST_VISUAL_STATE_LEAVING Then
        $g_iAssistVisualState = $ASSIST_VISUAL_STATE_WALK
    EndIf
EndFunc

; Avance le mover d'une frame et oriente le sprite d'apres le pas en cours.
Func AssistVisual_AdvanceMover()
    If Not NavMover_IsValid($g_iAssistVisualMover) Then Return
    If NavMover_IsMoving($g_iAssistVisualMover) Then
        NavMover_Update($g_iAssistVisualMover, NavClass_GetDeltaMs())
        Local $iDx = 0, $iDy = 0
        NavMover_GetDir($g_iAssistVisualMover, $iDx, $iDy)
        AssistVisual_ApplyStepAnim($iDx, $iDy)
    EndIf
    ; Position ecrite meme a l'arret : une pose directe (cible inatteignable,
    ; animations coupees) est rendue ici.
    AssistVisual_WritePos()
EndFunc

Func AssistVisual_AdvanceWalk()
    AssistVisual_AdvanceMover()
    If Not NavMover_IsMoving($g_iAssistVisualMover) Then AssistVisual_OnWalkArrived()
EndFunc

; onArrive : pose debout, orientation demandee, arrivee au poste.
Func AssistVisual_OnWalkArrived()
    AssistVisual_EnterIdle()
    If $g_iAssistVisualArriveDir <> 0 Then $g_bAssistVisualFacingRight = ($g_iAssistVisualArriveDir > 0)
    $g_iAssistVisualArriveDir = 0
    If $g_bAssistVisualArrivePost Then
        $g_bAssistVisualArrivePost = False
        AssistVisual_OnActive(True)
    EndIf
EndFunc

; helper.active : l'assistant est a son poste. Nuke dit sa replique en arrivant
; (Nuke.arrival : chainToLast say(Tx.Duke)).
Func AssistVisual_OnActive($bArrival)
    $g_bAssistVisualActive = True
    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_EDDY
            AssistVisual_ArmEddyBoogerTimer()
        Case $COURSE_ASSISTANT_TIPPEX
            AssistVisual_ArmTippexBarkTimer()
        Case $COURSE_ASSISTANT_NUKE
            If $bArrival And Not Anim_IsMuted() Then AssistVisual_Say(L10n_Get("Duke"))
    EndSwitch
EndFunc

Func AssistVisual_EnterIdle()
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_IDLE
    AssistVisual_StandPose()
EndFunc

; setAnim("stand") : idle si la feuille en a une, sinon pose de face.
Func AssistVisual_StandPose()
    $g_bAssistVisualFacingBack = False
    If AssistVisual_GetLineFrameCount(Int($g_iAssistVisualRoster), $ASSIST_VISUAL_LINE_IDLE) > 0 Then
        AssistVisual_SetAnimLine($ASSIST_VISUAL_LINE_IDLE)
    Else
        AssistVisual_SetAnimLine($ASSIST_VISUAL_LINE_FACE)
    EndIf
EndFunc

; ============================================================================
; Visibilite (fl_visible, fondu de 250 ms)
; ============================================================================

Func AssistVisual_SetShown($bShown)
    $g_bAssistVisualShown = $bShown
    If Anim_IsDisabled() Then $g_fAssistVisualFade = ($bShown ? 1.0 : 0.0)
EndFunc

Func AssistVisual_UpdateFade($fDeltaMs)
    Local $fStep = $fDeltaMs / $ASSIST_VISUAL_FADE_MS
    If $g_bAssistVisualShown Then
        $g_fAssistVisualFade += $fStep
        If $g_fAssistVisualFade > 1 Then $g_fAssistVisualFade = 1.0
    Else
        $g_fAssistVisualFade -= $fStep
        If $g_fAssistVisualFade < 0 Then $g_fAssistVisualFade = 0.0
    EndIf
EndFunc

; ============================================================================
; Porte de la classe
; ============================================================================

; man.openDoor() / man.closeDoor() de l'arrivee (meme porte et memes sons que
; la partition de fin de cours).
Func AssistVisual_SetDoor($bOpen)
    If $bOpen = $g_bAssistVisualDoorOpen Then Return
    $g_bAssistVisualDoorOpen = $bOpen
    SceneScore_CbDoor($bOpen ? 1 : 0)
EndFunc

; 300>>closeDoor() : fermeture differee, decomptee meme pendant la marche.
Func AssistVisual_UpdateDoorClose($fDeltaMs)
    If $g_fAssistVisualDoorCloseMs < 0 Then Return
    $g_fAssistVisualDoorCloseMs -= $fDeltaMs
    If $g_fAssistVisualDoorCloseMs > 0 And Not Anim_IsDisabled() Then Return
    $g_fAssistVisualDoorCloseMs = -1
    AssistVisual_SetDoor(False)
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func AssistVisual_Reset()
    NavMover_Free($g_iAssistVisualMover)
    $g_iAssistVisualMover = -1
    AssistVisual_SetDoor(False)
    $g_fAssistVisualDoorCloseMs = -1
    $g_iAssistVisualRoster = -1
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_NONE
    $g_iAssistVisualScriptPhase = $ASSIST_VISUAL_SCRIPT_NONE
    $g_fAssistVisualScriptMs = 0
    $g_bAssistVisualFacingRight = True
    $g_bAssistVisualFacingBack = False
    $g_iAssistVisualAnimLine = $ASSIST_VISUAL_LINE_FACE
    $g_iAssistVisualAnimFrame = 0
    $g_hAssistVisualAnimTimer = 0
    $g_bAssistVisualShown = False
    $g_fAssistVisualFade = 0.0
    $g_bAssistVisualActive = False
    $g_bAssistVisualGameStarted = False
    $g_iAssistVisualArriveDir = 0
    $g_bAssistVisualArrivePost = False
    $g_iAssistVisualSpecialSeq = 0
    $g_iAssistVisualShownRow = -1
    $g_bAssistVisualSupervising = False
    $g_fAssistVisualEddyWanderMs = 0
    $g_hAssistVisualEddyBoogerTimer = 0
    $g_iAssistVisualEddyBoogerDelayMs = 0
    $g_hAssistVisualTippexBarkTimer = 0
    $g_iAssistVisualTippexBarkDelayMs = 0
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
; l'assistant reste hors ecran, la cinematique d'arrivee de James le lance
; (TCS_CALL AssistVisual_ArrivalBegin, RoomCutscenes).
Func AssistVisual_OnCourseStart()
    AssistVisual_Reset()
    If Not Scene_IsSchool() Or Not CourseAssistant_HasActiveAssistant() Then
        Return
    EndIf
    $g_iAssistVisualRoster = Int($g_iCourseAssistantActive)
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_PENDING
EndFunc

; Placement direct, sans arrivee (save chargee en pleine classe, ou cinematique
; d'arrivee terminee sans nos steps). Partie deja lancee : l'assistant est pose
; a sa place de jeu (rang de sa ronde, siege surveille), sinon a son poste.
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

    Local $iX = 0, $iY = 0, $iDir = $HELPER_DIR_RIGHT
    AssistVisual_GetPostCell($iX, $iY, $iDir)
    $g_bAssistVisualGameStarted = Not TeacherCutscene_IsActive()
    If $g_bAssistVisualGameStarted Then
        Switch $g_iAssistVisualRoster
            Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
                Local $iRow = AssistVisual_SafeWalkerRow($g_iCourseAssistantRow)
                If AssistVisual_GetRowCell($iRow, $iX, $iY) Then
                    $g_iAssistVisualShownRow = $iRow
                    $iDir = $HELPER_DIR_RIGHT
                EndIf
            Case $COURSE_ASSISTANT_DWAYNE
                If AssistVisual_GetSupervisorCell($iX, $iY) Then
                    $g_bAssistVisualSupervising = True
                    $iDir = $HELPER_DIR_LEFT
                EndIf
        EndSwitch
    EndIf
    AssistVisual_PlaceCell(AssistVisual_SlideTarget($iX, $iY), $iY)
    $g_bAssistVisualShown = True
    $g_fAssistVisualFade = 1.0
    AssistVisual_EnterIdle()
    $g_bAssistVisualFacingRight = ($iDir >= 0)
    AssistVisual_OnActive(False)
EndFunc

; ============================================================================
; Arrivee en classe (Helper.arrival). TCS_CALL de la cinematique
; School_BuildArrivalCutscene : signature imposee a 4 arguments par le moteur
; de cinematique. L'arrivee est ASYNCHRONE : la cinematique de James
; n'attend jamais l'assistant.
; ============================================================================

; James atteint la porte cote couloir : l'assistant part du haut du couloir.
Func AssistVisual_ArrivalBegin($iA = 0, $iB = 0, $iC = 0, $iD = 0)
    If $g_iAssistVisualState <> $ASSIST_VISUAL_STATE_PENDING Then
        Return
    EndIf
    Local $iX = 0, $iY = 0
    HelperRules_ArrivalStart($NAV_CLASS_EXIT_X, $NAV_CLASS_EXIT_Y, $iX, $iY)
    AssistVisual_PlaceCell($iX, $iY)
    ; Visible des sa creation (Iso), sans fondu.
    $g_bAssistVisualShown = True
    $g_fAssistVisualFade = 1.0
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_ARRIVING
    AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_ARRIVE_CORRIDOR)
    HelperRules_DoorOutside($NAV_CLASS_EXIT_X, $NAV_CLASS_EXIT_Y, $iX, $iY)
    AssistVisual_Goto($iX, $iY)
EndFunc

; « Fight » passe et James revenu au tableau (man.gameStarted) : les rondes,
; la surveillance de Dwayne et la balade d'Eddy peuvent commencer.
Func AssistVisual_OnGameStarted($iA = 0, $iB = 0, $iC = 0, $iD = 0)
    $g_bAssistVisualGameStarted = True
EndFunc

Func AssistVisual_SetScriptPhase($iPhase)
    $g_iAssistVisualScriptPhase = $iPhase
    $g_fAssistVisualScriptMs = 0
EndFunc

; Vrai quand l'etape scriptee a dure $iMs (tout de suite, animations coupees).
Func AssistVisual_ScriptElapsed($iMs)
    Return (Anim_IsDisabled() Or $g_fAssistVisualScriptMs >= $iMs)
EndFunc

Func AssistVisual_UpdateArriving($fDeltaMs)
    $g_fAssistVisualScriptMs += $fDeltaMs
    Switch $g_iAssistVisualScriptPhase
        Case $ASSIST_VISUAL_SCRIPT_ARRIVE_CORRIDOR
            ; gotoXY(EXIT.x - 2, EXIT.y) > end ; fl_visible = false.
            AssistVisual_AdvanceMover()
            If Not NavMover_IsMoving($g_iAssistVisualMover) Then
                AssistVisual_StandPose()
                AssistVisual_SetShown(False)
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_ARRIVE_HIDDEN)
            EndIf
        Case $ASSIST_VISUAL_SCRIPT_ARRIVE_HIDDEN
            ; 100>>openDoor() ; 300 ; setPos(EXIT) ; fl_visible = true.
            If AssistVisual_ScriptElapsed($HELPER_ARRIVAL_DOOR_OPEN_MS) Then AssistVisual_SetDoor(True)
            If AssistVisual_ScriptElapsed($HELPER_ARRIVAL_HIDDEN_MS) Then
                AssistVisual_PlaceCell($NAV_CLASS_EXIT_X, $NAV_CLASS_EXIT_Y)
                AssistVisual_SetShown(True)
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_ARRIVE_SHOWN)
            EndIf
        Case $ASSIST_VISUAL_SCRIPT_ARRIVE_SHOWN
            ; 100 ; 300>>closeDoor() ; gotoXY(defaultPos) > end ; updateDir(dir).
            If AssistVisual_ScriptElapsed($HELPER_ARRIVAL_APPEAR_WAIT_MS) Then
                $g_fAssistVisualDoorCloseMs = $HELPER_ARRIVAL_DOOR_CLOSE_MS
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_NONE)
                $g_iAssistVisualState = $ASSIST_VISUAL_STATE_WALK
                Local $iX = 0, $iY = 0, $iDir = $HELPER_DIR_RIGHT
                AssistVisual_GetPostCell($iX, $iY, $iDir)
                AssistVisual_Goto($iX, $iY, 1.0, $iDir, True)
            EndIf
    EndSwitch
EndFunc

; ============================================================================
; Sortie (Helper.leave) : fin de cours, ou Tizoc qui a soigne James
; ============================================================================

Func AssistVisual_Leave()
    $g_bAssistVisualSceneHeld = False
    $g_hAssistVisualSceneHeldTimer = 0
    Switch $g_iAssistVisualState
        Case $ASSIST_VISUAL_STATE_NONE, $ASSIST_VISUAL_STATE_GONE, $ASSIST_VISUAL_STATE_LEAVING
            Return
        Case $ASSIST_VISUAL_STATE_PENDING
            $g_iAssistVisualState = $ASSIST_VISUAL_STATE_GONE
            Return
        Case $ASSIST_VISUAL_STATE_ARRIVING
            ; Encore dans le couloir ou derriere la porte : il repart sans entrer.
            If $g_iAssistVisualScriptPhase <> $ASSIST_VISUAL_SCRIPT_ARRIVE_SHOWN Then
                AssistVisual_SetDoor(False)
                NavMover_Cancel($g_iAssistVisualMover)
                AssistVisual_StandPose()
                AssistVisual_SetShown(False)
                $g_iAssistVisualState = $ASSIST_VISUAL_STATE_LEAVING
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_LEAVE_FADE)
                Return
            EndIf
    EndSwitch
    ; cancelPath ; active = false ; goto(EXIT) > end.
    $g_bAssistVisualActive = False
    $g_bAssistVisualArrivePost = False
    $g_iAssistVisualState = $ASSIST_VISUAL_STATE_LEAVING
    AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_LEAVE_TO_EXIT)
    AssistVisual_StandPose()
    AssistVisual_Goto($NAV_CLASS_EXIT_X, $NAV_CLASS_EXIT_Y)
EndFunc

Func AssistVisual_UpdateLeaving($fDeltaMs)
    $g_fAssistVisualScriptMs += $fDeltaMs
    Local $iX = 0, $iY = 0
    Switch $g_iAssistVisualScriptPhase
        Case $ASSIST_VISUAL_SCRIPT_LEAVE_TO_EXIT
            ; goto(EXIT) > end ; fl_visible = false.
            AssistVisual_AdvanceMover()
            If Not NavMover_IsMoving($g_iAssistVisualMover) Then
                AssistVisual_StandPose()
                AssistVisual_SetShown(False)
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_LEAVE_HIDDEN)
            EndIf
        Case $ASSIST_VISUAL_SCRIPT_LEAVE_HIDDEN
            ; 300 ; setPos(EXIT.x - 2, EXIT.y) ; fl_visible = true.
            If AssistVisual_ScriptElapsed($HELPER_LEAVE_DOOR_MS) Then
                HelperRules_DoorOutside($NAV_CLASS_EXIT_X, $NAV_CLASS_EXIT_Y, $iX, $iY)
                AssistVisual_PlaceCell($iX, $iY)
                AssistVisual_SetShown(True)
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_LEAVE_SHOWN)
            EndIf
        Case $ASSIST_VISUAL_SCRIPT_LEAVE_SHOWN
            ; 300 ; gotoXY(cx, cy + 8) > end.
            If AssistVisual_ScriptElapsed($HELPER_LEAVE_CORRIDOR_WAIT_MS) Then
                NavMover_GetCell($g_iAssistVisualMover, $iX, $iY)
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_LEAVE_CORRIDOR)
                AssistVisual_Goto($iX, $iY + $HELPER_LEAVE_CORRIDOR_CELLS)
            EndIf
        Case $ASSIST_VISUAL_SCRIPT_LEAVE_CORRIDOR
            ; fl_visible = false.
            AssistVisual_AdvanceMover()
            If Not NavMover_IsMoving($g_iAssistVisualMover) Then
                AssistVisual_StandPose()
                AssistVisual_SetShown(False)
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_LEAVE_FADE)
            EndIf
        Case Else
            If $g_fAssistVisualFade <= 0 Then
                AssistVisual_SetScriptPhase($ASSIST_VISUAL_SCRIPT_NONE)
                $g_iAssistVisualState = $ASSIST_VISUAL_STATE_GONE
            EndIf
    EndSwitch
EndFunc

; ============================================================================
; Update (appele chaque frame en classe, cf. Game_Update)
; ============================================================================

Func AssistVisual_Update()
    If Not Scene_IsSchool() Then
        Return
    EndIf

    Local $fDeltaMs = NavClass_GetDeltaMs()
    ; Le projectile crotte de nez vit sa vie meme si l'assistant bouge/part.
    AssistVisual_UpdateBoger()
    AssistVisual_UpdateSceneFx($g_tEngine[$ENGINE_DELTA_MS])
    AssistVisual_UpdateFade($fDeltaMs)
    AssistVisual_UpdateDoorClose($fDeltaMs)
    If $g_fAssistVisualEddyWanderMs > 0 Then $g_fAssistVisualEddyWanderMs -= $fDeltaMs

    ; Tenu par sa mise en scene (Tizoc qui sauve James, issue #1138) : il ne fait
    ; que marcher la ou la partition l'envoie. Filet : il sort passe le delai.
    If $g_bAssistVisualSceneHeld Then
        If TimerDiff($g_hAssistVisualSceneHeldTimer) < $ASSIST_VISUAL_SCENE_HOLD_TIMEOUT_MS Then
            If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_WALK Then AssistVisual_AdvanceWalk()
            AssistVisual_UpdateAnimFrame()
            Return
        EndIf
        AssistVisual_Leave()
    EndIf

    ; Filet : Tizoc consomme sans sa mise en scene (debug) sort quand meme.
    If $g_iAssistVisualRoster = $COURSE_ASSISTANT_TIZOC And $g_bCourseAssistantTizocUsed Then
        AssistVisual_Leave()
    EndIf

    ; La sortie se poursuit meme apres la desactivation de l'assistant
    ; (Scene_AdjustProfHp remet $g_iCourseAssistantActive a -1 en le sauvant).
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_LEAVING Then
        AssistVisual_UpdateLeaving($fDeltaMs)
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
    ; Filet du « gameStarted » : la cinematique d'arrivee est finie.
    If Not $g_bAssistVisualGameStarted And Not TeacherCutscene_IsActive() Then
        $g_bAssistVisualGameStarted = True
    EndIf

    Switch $g_iAssistVisualState
        Case $ASSIST_VISUAL_STATE_ARRIVING
            AssistVisual_UpdateArriving($fDeltaMs)
        Case $ASSIST_VISUAL_STATE_WALK
            AssistVisual_AdvanceWalk()
        Case $ASSIST_VISUAL_STATE_IDLE
            AssistVisual_UpdateIdle()
    EndSwitch

    AssistVisual_UpdateEddyWander()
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
    If Not $g_bAssistVisualActive Or Not AssistVisual_IsVisible() Then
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

; A l'arret, une fois la partie lancee : ronde des marcheurs, surveillance de
; Dwayne, crotte de nez d'Eddy.
Func AssistVisual_UpdateIdle()
    If Not $g_bAssistVisualActive Or Not $g_bAssistVisualGameStarted Then
        Return
    EndIf

    Local $iX = 0, $iY = 0
    Switch Int($g_iAssistVisualRoster)
        Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
            ; Ronde (L_HelperMoveTo) : rejoint le nouveau rang quand le rang
            ; gameplay change (boucle 1 -> 2 -> 3 -> 1, rangs sans table sautes),
            ; a x 1, puis se tourne vers (1, 0).
            Local $iRow = AssistVisual_SafeWalkerRow($g_iCourseAssistantRow)
            If $iRow <> $g_iAssistVisualShownRow And AssistVisual_GetRowCell($iRow, $iX, $iY) Then
                $g_iAssistVisualShownRow = $iRow
                AssistVisual_Goto($iX, $iY, 1.0, $HELPER_DIR_RIGHT)
            EndIf
        Case $COURSE_ASSISTANT_DWAYNE
            ; L_SupervisorChoice : la case du siege surveille a x 0.6, puis il se
            ; tourne vers (0, 1).
            If Not $g_bAssistVisualSupervising And AssistVisual_GetSupervisorCell($iX, $iY) Then
                $g_bAssistVisualSupervising = True
                AssistVisual_Goto($iX, $iY, $HELPER_SUPERVISOR_MUL, $HELPER_DIR_LEFT)
            EndIf
        Case $COURSE_ASSISTANT_EDDY
            ; Crotte de nez : prioritaire des que l'echeance est passee, a l'arret.
            If $g_hAssistVisualEddyBoogerTimer <> 0 And TimerDiff($g_hAssistVisualEddyBoogerTimer) >= $g_iAssistVisualEddyBoogerDelayMs Then
                $g_iAssistVisualState = $ASSIST_VISUAL_STATE_SPECIAL
                AssistVisual_SetAnimLine($ASSIST_VISUAL_LINE_SPECIAL)
            EndIf
    EndSwitch
EndFunc

; Eddy.update : une fois la partie lancee, toutes les 4 a 11 s, il part vers
; l'un de ses 9 points, jamais sa case actuelle (meme en marche).
Func AssistVisual_UpdateEddyWander()
    If Int($g_iAssistVisualRoster) <> $COURSE_ASSISTANT_EDDY Then Return
    If Not $g_bAssistVisualActive Or Not $g_bAssistVisualGameStarted Then Return
    If $g_iAssistVisualState <> $ASSIST_VISUAL_STATE_IDLE And $g_iAssistVisualState <> $ASSIST_VISUAL_STATE_WALK Then Return
    If $g_fAssistVisualEddyWanderMs > 0 Then Return
    $g_fAssistVisualEddyWanderMs = HelperRules_EddyWanderMs(Random())

    NavClass_EnsureGrid()
    Local $iCx = 0, $iCy = 0
    NavMover_GetCell($g_iAssistVisualMover, $iCx, $iCy)
    Local $iBoardX = 0, $iBoardY = 0
    NavGrid_GetPoint($NAV_POINT_BOARD, $iBoardX, $iBoardY)
    Local $iSpot = HelperRules_PickEddySpot($iCx, $iCy, $NAV_CLASS_RWID, $iBoardX, $iBoardY, Random())
    Local $iX = 0, $iY = 0
    HelperRules_EddySpot($iSpot, $NAV_CLASS_RWID, $iBoardX, $iBoardY, $iX, $iY)
    AssistVisual_Goto($iX, $iY)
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

; Helper.updateDir sur le pas en cours (dx, dy en cases) : de dos s'il monte a
; l'ecran (Tippex n'a pas de dos), miroir s'il va vers la gauche.
Func AssistVisual_ApplyStepAnim($iDx, $iDy)
    If $iDx = 0 And $iDy = 0 Then Return
    $g_bAssistVisualFacingRight = NavClass_StepGoesRight($iDx, $iDy)
    $g_bAssistVisualFacingBack = NavClass_StepGoesUp($iDx, $iDy)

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
    ; helper.say ou helper.event : chacune sa duree (issue #1291).
    $g_iAssistVisualSayMs = $bEvent ? BubbleRules_EventMs($sText) : BubbleRules_SayMs($sText)
    $g_bAssistVisualSayEvent = $bEvent
EndFunc

; ============================================================================
; Mises en scene de l'original (L_TriggerHelper, issue #1138)
; ============================================================================

; Tizoc sauve James : il reste en classe, hors de son automate, jusqu'a ce que
; sa partition le fasse sortir (AssistVisual_Leave). Appele apres sa
; desactivation (Scene_AdjustProfHp) : on teste sa presence, pas
; CourseAssistant_HasActiveAssistant.
Func AssistVisual_HoldForScene()
    If Not Scene_IsSchool() Or Not $g_bAssistVisualShown Then Return
    Switch $g_iAssistVisualState
        Case $ASSIST_VISUAL_STATE_WALK, $ASSIST_VISUAL_STATE_IDLE, $ASSIST_VISUAL_STATE_SPECIAL
            $g_bAssistVisualSceneHeld = True
            $g_hAssistVisualSceneHeldTimer = TimerInit()
    EndSwitch
EndFunc

; helper.gotoXY(teacher.cx - 1, teacher.cy) : il rejoint la case voisine de
; James, cote couloir.
Func AssistVisual_GoNextToTeacher()
    If Not AssistVisual_IsVisible() Then Return
    Local $iX = 0, $iY = 0
    NavClass_GetTeacherCell($iX, $iY)
    AssistVisual_Goto($iX - 1, $iY)
EndFunc

; Vrai tant qu'il a des cases a parcourir.
Func AssistVisual_IsWalking()
    Return NavMover_IsMoving($g_iAssistVisualMover)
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
    If Not Scene_IsSchool() Then Return False
    Switch $g_iAssistVisualState
        Case $ASSIST_VISUAL_STATE_NONE, $ASSIST_VISUAL_STATE_PENDING, $ASSIST_VISUAL_STATE_GONE
            Return False
    EndSwitch
    If Not $g_bAssistVisualShown And $g_fAssistVisualFade <= 0 Then Return False
    ; La sortie et la mise en scene survivent a la desactivation (Tizoc).
    If $g_iAssistVisualState = $ASSIST_VISUAL_STATE_LEAVING Or $g_bAssistVisualSceneHeld Then Return True
    Return CourseAssistant_HasActiveAssistant()
EndFunc

; Dans le couloir (arrivee, sortie) : dessine avec James et le livreur, hors du
; tri de profondeur de la classe (Render_DrawSchoolCorridorActors).
Func AssistVisual_IsInCorridor()
    If Not AssistVisual_IsVisible() Then Return False
    Return Teacher_IsPointInCorridor($g_fAssistVisualX - $NAV_STUDENT_ANCHOR_FROM_FEET_X, _
            $g_fAssistVisualY - $NAV_STUDENT_ANCHOR_FROM_FEET_Y)
EndFunc

; Dwayne a-t-il rejoint le siege surveille ? (issue #642) Vrai une fois immobile
; sur sa case (Supervisor.update : active et a l'arret) : les particules de la
; place ne s'emettent qu'alors.
Func AssistVisual_IsDwayneAtPost()
    If $g_iAssistVisualRoster <> $COURSE_ASSISTANT_DWAYNE Then
        Return False
    EndIf
    Return ($g_bAssistVisualSupervising And $g_bAssistVisualActive And $g_iAssistVisualState = $ASSIST_VISUAL_STATE_IDLE)
EndFunc

; Cle de profondeur : meme convention que les eleves en deplacement (#583).
Func AssistVisual_GetDepthY()
    Return $g_fAssistVisualY + $STUDENT_WALK_DEPTH_OFFSET
EndFunc

Func AssistVisual_GetWorldX()
    Return $g_fAssistVisualX
EndFunc

; Alpha courant (Iso.applyVisibility) : apparition en TEaseOut, disparition
; lineaire.
Func AssistVisual_GetAlpha()
    Local $f = $g_fAssistVisualFade
    If $f <= 0 Then Return 0
    If $f >= 1 Then Return 1.0
    If $g_bAssistVisualShown Then Return 1 - (1 - $f) * (1 - $f)
    Return $f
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
    AssistVisual_DrawSpriteAt($g_tEngine[$ENGINE_LOGICAL_GFX], $hSheet, $g_fAssistVisualX, $g_fAssistVisualY, AssistVisual_GetHopOffsetY(), _
            $g_iAssistVisualAnimLine, $iFrame, Not $g_bAssistVisualFacingRight, AssistVisual_GetAlpha(), _
            AssistVisual_GetBlinkFactor(), $g_iAssistVisualBlinkRgb)
EndFunc

; Assistant a l'ancre monde ($fX, $fY), souleve de $fHopY : image $iFrame de la
; ligne $iLine de $hSheet, regard a gauche ($bFlip), opacite $fAlpha, teinte de
; clignotement $fBlink de couleur $iBlinkRgb. Partage par la classe et le
; bestiaire du forum (issue #1266).
Func AssistVisual_DrawSpriteAt($hGraphics, $hSheet, $fX, $fY, $fHopY, $iLine, $iFrame, $bFlip, $fAlpha, $fBlink, $iBlinkRgb)
    Local $iSrcX = $iFrame * $ASSIST_VISUAL_FRAME_W
    Local $iSrcY = $iLine * $ASSIST_VISUAL_FRAME_H

    ; Sprite cale sur l'ancre comme le composite eleve : centre en ancre+7,
    ; bas du sprite en ancre+21.
    Local $iScreenX = Render_WorldToScreenX($fX)
    Local $iScreenY = Render_WorldToScreenY($fY)
    Local $iDstX = $iScreenX + Render_ScaledOffset(7 - Int($ASSIST_VISUAL_FRAME_W / 2))
    ; helper.jump (issue #1138) : le sprite decolle, l'ombre reste au sol.
    Local $iDstY = Render_WorldToScreenY($fY + $fHopY) _
            + Render_ScaledOffset(21 - $ASSIST_VISUAL_FRAME_H)
    Local $iDstW = Render_ScaledSize($ASSIST_VISUAL_FRAME_W)
    Local $iDstH = Render_ScaledSize($ASSIST_VISUAL_FRAME_H)

    ; Ombre au sol (issue #690) : dessinee hors du miroir de flip, sous les pieds,
    ; avec l'alpha courant de l'assistant (fondu d'arrivee / depart).
    Render_DrawCharacterShadow($hGraphics, _
            $iScreenX + Render_ScaledOffset(7 + $ASSIST_VISUAL_OMBRE_OFFSET_X), _
            $iScreenY + Render_ScaledOffset(21 + $ASSIST_VISUAL_OMBRE_OFFSET_Y), _
            $fAlpha)

    ; Feuilles orientees a DROITE : miroir horizontal pour regarder a gauche
    ; (autour du centre du sprite, patron des eleves #583).
    Local $iMirrorTranslateX = ($iDstX * 2) + $iDstW
    If $bFlip Then
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    EndIf

    If $fBlink > 0 Then
        ; fx.blink (issue #1138) : la teinte monte et retombe a chaque pulsation.
        ; Handle partage (issue #737), ne pas disposer.
        Local $hBlinkAttributes = Render_ApplyColorizeImageAttributes($iBlinkRgb, $fBlink, $fAlpha)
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
                    $iSayBg, True, $TCS_SAY_BORDER_COLOR, True, $iSayText, 2, $TCS_SAY_BELOW_EXTRA_Y)
        EndIf
    EndIf
EndFunc

; ============================================================================
; Survol de l'assistant : popup nom + description (US #739, issue #1201)
; ----------------------------------------------------------------------------
; Zone ronde de l'original (setAmbiantDesc), texte HelperTip : nom en blanc,
; description dans la couleur des descriptions d'ambiance. Le survol est coupe
; pendant les transitions ou l'assistant n'est pas pleinement present :
; arrivee, sortie, fondus.
; ============================================================================
Global Const $ASSIST_VISUAL_HOTSPOT_X = 7
Global Const $ASSIST_VISUAL_HOTSPOT_Y = 10
Global Const $ASSIST_VISUAL_HOTSPOT_RADIUS = 11

; Point ecran sur un pixel opaque du sprite de l'assistant. La geometrie doit
; rester identique a AssistVisual_Draw, sinon le masque alpha est decale.
Func AssistVisual_IsPointOnSprite($iPointX, $iPointY)
    If Not AssistVisual_IsVisible() Then
        Return False
    EndIf
    If Not $g_bAssistVisualActive Or AssistVisual_GetAlpha() < 0.995 Then
        Return False
    EndIf

    ; Zone ronde de setAmbiantDesc (Helper.hx l. 73 : rayon 11 autour du point
    ; chaud (0, 12) du sprite, dont le clip est pose 23 px plus bas). Nos pieds
    ; sont a +21 du point monde et le milieu de la cellule a +7 (cf.
    ; AssistVisual_Draw) : le point chaud tombe donc a (+7, +10) px source.
    Local $iDx = $iPointX - (Render_WorldToScreenX($g_fAssistVisualX) + Render_ScaledOffset($ASSIST_VISUAL_HOTSPOT_X))
    Local $iDy = $iPointY - (Render_WorldToScreenY($g_fAssistVisualY) + Render_ScaledOffset($ASSIST_VISUAL_HOTSPOT_Y))
    Local $iRadius = Render_ScaledSize($ASSIST_VISUAL_HOTSPOT_RADIUS)
    Return ($iDx * $iDx + $iDy * $iDy <= $iRadius * $iRadius)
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
    $mParams["name"] = Assistants_GetName($iRoster)
    $mParams["desc"] = Assistants_GetDescription($iRoster)
    ; HelperTip est en HTML de l'original : <br/> separe le nom de la
    ; description (convention « Titre|Texte » de nos popups), les balises de
    ; couleur sont portees par le rendu.
    Local $sText = L10n_Get("HelperTip", $mParams)
    $sText = StringRegExpReplace($sText, "(?i)<br\s*/?>", "|")
    $sText = StringRegExpReplace($sText, "<[^>]*>", "")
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
        Render_DrawSmallTextOnGraphics($hG, $sTitle, 0, 0, $FONT_SMALL, $COLOR_WHITE, $iContentW, $iTitleH)
        ; Meme rapprochement titre/corps que les popups d'objet.
        $iBodyY = $iTitleH - Render_HudScaled(2)
    EndIf
    SkillsUi_DrawTokenizedSmallText($hG, $sBody, 0, $iBodyY, $FONT_SMALL, $COLOR_DECOR_TIP_TEXT, $iContentW)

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

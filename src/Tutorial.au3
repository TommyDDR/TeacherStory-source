#include-once
#include <GDIPlus.au3>
#include "TutorialRules.au3"
#include "HtmlTextMarkup.au3"

; ============================================================================
; Tutoriel de l'original (issue #1204)
; ----------------------------------------------------------------------------
; Bulles montrees une seule fois (docs/client/src/Tutorial.hx, appels
; tuto.showOnce de Manager.hx). La file et la memoire vivent dans
; TutorialRules.au3 ; ce module les branche sur le jeu :
;
;   - PAUSE ET DEBUT DE TOUR. L'original met la file en pause a l'envoi d'une
;     action (sendAction, l. 4166) et la vide au debut du tour suivant
;     (onBeginTurn, l. 4481), une fois jouee toute la reponse du serveur. Ici,
;     c'est le blocage des actions (ActionLock, issue #1200) : la file se met en
;     pause des que les actions se bloquent, et le debut de tour est leur
;     deblocage, ou l'arrivee dans une scene. Les bulles du debut de tour
;     partent 600 ms plus tard (delayer.add, l. 4510).
;   - MENU DE CHOIX. query() vide aussi la file (l. 3530) : popup d'achat et
;     reponses a une main levee.
;   - VERROU. Tant qu'une bulle est affichee, l'interface ne repond plus
;     (interfaceLocked, l. 2932) : un clic n'importe ou passe a la suivante
;     (Input_HandleMouse).
;   - ANCRAGES. Les coordonnees de l'original sont des pixels de son ecran
;     (680 x 390, celui de notre zone de jeu) : les zones de piece restent
;     telles quelles, celles du HUD, des eleves, de James et des meubles sont
;     prises sur nos elements, au moment ou la bulle s'affiche.
;   - SAUVEGARDE. Les cles vues vont dans save.tutorial_seen des leur
;     affichage (l'original les envoyait avec l'action suivante, `_tu`).
;
; Rendu (Tutorial.message, l. 210) : voile blanc a 80 % troue sur la zone,
; contour blanc, boite noire (sans l'ombre portee de l'original, retiree a la
; demande). useAnims passe a faux au
; chargement (l. 1373) et n'est jamais retabli : la fermeture est instantanee.
; ============================================================================

; Ancrages d'une bulle (colonne $TUT_Q_ANCHOR, valeurs $TUT_Q_A1..A4).
Global Enum $TUT_ANCHOR_NONE = 0, _
        $TUT_ANCHOR_CIRCLE, _       ; x, y, rayon
        $TUT_ANCHOR_RECT, _         ; x, y, w, h
        $TUT_ANCHOR_TEACHER, _      ; rayon
        $TUT_ANCHOR_STUDENT, _      ; eleve, dx, dy, rayon
        $TUT_ANCHOR_SOFA, _         ; dy, rayon
        $TUT_ANCHOR_HUD_TOP_ROW, _  ; marge x, marge y
        $TUT_ANCHOR_HUD_BOTTOM_ROW, _ ; marge x, marge y
        $TUT_ANCHOR_HUD_LIFE, _     ; rayon
        $TUT_ANCHOR_HUD_HOURGLASS, _ ; rayon
        $TUT_ANCHOR_HUD_SLOT, _     ; type de slot, index, rayon
        $TUT_ANCHOR_CLASS_ROW, _    ; rang de la grille (0 = le premier), rayon
        $TUT_ANCHOR_HAND_BUBBLE, _  ; eleve, rayon
        $TUT_ANCHOR_HOME_MENU, _    ; marge
        $TUT_ANCHOR_REPLY_MENU      ; marge

; Forme resolue de la zone.
Global Const $TUT_SHAPE_NONE = 0
Global Const $TUT_SHAPE_CIRCLE = 1
Global Const $TUT_SHAPE_RECT = 2

; Tutorial.message.
Global Const $TUT_DEFAULT_RADIUS = 45          ; if( w==null ) w = 45
Global Const $TUT_ROUND_RECT_DIAMETER = 6      ; drawRoundRect(x, y, w, h, 6)
Global Const $TUT_OUTLINE_WIDTH = 2            ; lineStyle(2, 0xFFFFFF, 0.7)
Global Const $TUT_TEXT_MAX_W = 350             ; stf.setSize(350, 300)
Global Const $TUT_TEXT_MARGIN = 5              ; stf.wrapper.x = y = 5
Global Const $TUT_BOX_EXTRA = 15               ; drawRect(0, 0, textWidth + 15, textHeight + 15)
Global Const $TUT_FLATTEN_PAD = 16             ; Lib.flatten(wrapper, 16)
; Police « big » 16 px : 12 points a 96 ppp (Render_GetBigFontRaw prend des points).
Global Const $TUT_FONT_SIZE_PT = 12
; Tweens (Tweenie, TEase) : voile, chute de la boite globale, fondu et montee de
; la boite a zone.
Global Const $TUT_MASK_FADE_MS = 300
Global Const $TUT_GLOBAL_DROP_MS = 900         ; var d = 900
Global Const $TUT_ZONE_FADE_MS = 450           ; d * 0.5
Global Const $TUT_ZONE_RISE_MS = 225           ; d * 0.25
Global Const $TUT_ZONE_RISE_PX = 10
; delayer.add(..., 600) d'onBeginTurn.
Global Const $TUT_BEGIN_TURN_DELAY_MS = 600
; Seuils d'onBeginTurn.
Global Const $TUT_LIFE_RATIO = 0.8
Global Const $TUT_TIME_RATIO = 0.6
Global Const $TUT_LOW_LIFE_RATIO = 0.5
; Point de l'Iso de l'original (sprite.x, sprite.y) depuis les pieds d'un
; personnage debout : celui de James (Teacher_ComputeSpriteOrigin + son point
; d'Iso), soit le point de reference de getGlobalCoords.
Global Const $TUT_ISO_FROM_FEET_X = -Int($JAMES_FRAME_WIDTH / 2) + $JAMES_ISO_POINT_X
Global Const $TUT_ISO_FROM_FEET_Y = -$JAMES_FRAME_HEIGHT + 4 + $JAMES_ISO_POINT_Y
; Cercle d'un rang (Tuto_Swap2 a Tuto_Swap4) : sous la tete de l'eleve retenu,
; comme la bulle d'un eleve vaincu (Tuto_Done1, pt.y + 20).
Global Const $TUT_ROW_CENTER_DY = 20
; Le canape de la salle des profs : new Iso(0, 7).
Global Const $TUT_SOFA_CASE_X = 0
Global Const $TUT_SOFA_CASE_Y = 7

; --- Etat du branchement -------------------------------------------------------
Global $g_iTutorialSceneType = -1         ; scene de la derniere frame
Global $g_bTutorialBeginTurnPending = False
Global $g_bTutorialLockPeriod = False     ; actions bloquees depuis le dernier debut de tour
Global $g_fTutorialBeginTurnDelayMs = -1  ; delai des bulles du debut de tour, -1 = aucun

; --- Etat du rendu ----------------------------------------------------------------
Global $g_iTutorialAnimSerial = 0         ; bulle dont les animations tournent
Global $g_fTutorialBubbleMs = 0           ; temps ecoule depuis son affichage
Global $g_fTutorialMaskFrom = 0           ; opacite de depart du voile
Global $g_fTutorialMaskAlpha = 0          ; opacite courante du voile
Global $g_iTutorialBuiltSerial = 0        ; bulle dont la boite est construite
Global $g_hTutorialBox = 0                ; boite aplatie (marge de filtre comprise)
Global $g_iTutorialBoxW = 0
Global $g_iTutorialBoxH = 0
Global $g_iTutorialBoxX = 0               ; position finale de la boite
Global $g_iTutorialBoxY = 0
Global $g_iTutorialShape = $TUT_SHAPE_NONE
Global $g_fTutorialShapeX = 0
Global $g_fTutorialShapeY = 0
Global $g_fTutorialShapeW = 0             ; rayon d'un cercle
Global $g_fTutorialShapeH = 0
Global $g_hTutorialStringFormat = 0

;==============================================================================
; Sauvegarde
;==============================================================================

; loadState : les bulles vues de la sauvegarde. Chargement = nouvelle page de
; l'original, rien en file ni a l'ecran.
Func Tutorial_LoadFromDb()
    TutorialRules_Reset()
    Tutorial_ResetSceneState()
    Local $aKeys[0]
    If $g_hSaveDb <> 0 Then
        Local $hQuery = 0, $aRow
        If _SQLite_Query($g_hSaveDb, "SELECT tuto_key FROM tutorial_seen", $hQuery) = $SQLITE_OK Then
            While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
                ReDim $aKeys[UBound($aKeys) + 1]
                $aKeys[UBound($aKeys) - 1] = String($aRow[0])
            WEnd
            _SQLite_QueryFinalize($hQuery)
        EndIf
    EndIf
    TutorialRules_LoadSeen($aKeys)
EndFunc

; Ecrit les cles devenues vues (idempotent).
Func Tutorial_SaveNewlySeen()
    Local $aKeys = TutorialRules_TakeNewlySeen()
    If $g_hSaveDb = 0 Then Return
    For $i = 0 To UBound($aKeys) - 1
        _SQLite_Exec($g_hSaveDb, "INSERT OR IGNORE INTO tutorial_seen (tuto_key) VALUES (" & Save_Quote($aKeys[$i]) & ")")
    Next
EndFunc

;==============================================================================
; File, pause et debut de tour
;==============================================================================

Func Tutorial_IsVisible()
    Return TutorialRules_IsVisible()
EndFunc

; showOnce. $sParam : « nom=valeur » pour un texte a parametre.
Func Tutorial_Show($sKey, $iAnchor = $TUT_ANCHOR_NONE, $v1 = 0, $v2 = 0, $v3 = 0, $v4 = 0, $sParam = "")
    ; Une bulle demandee dans la frame qui bloque les actions, avant
    ; Tutorial_Update, part deja en file comme celles de l'action.
    Tutorial_SyncLock()
    TutorialRules_Request($sKey, $sParam, $iAnchor, $v1, $v2, $v3, $v4)
    Tutorial_SaveNewlySeen()
EndFunc

; query() : un menu de choix s'ouvre.
Func Tutorial_FlushQueue()
    Tutorial_SyncLock()
    TutorialRules_Flush()
    Tutorial_SaveNewlySeen()
EndFunc

; Clic pendant qu'une bulle est affichee (onClick de Tutorial.hx).
Func Tutorial_HandleClick()
    TutorialRules_Next()
    Tutorial_SaveNewlySeen()
EndFunc

; startQueuing, une fois par periode de blocage des actions : le flushQueue d'un
; menu de choix leve la pause jusqu'a la fin de l'action, comme dans l'original.
Func Tutorial_SyncLock()
    If $g_bTutorialLockPeriod Then Return
    If Not (ActionLock_IsOn() Or ActionLock_IsRawLocked()) Then Return
    $g_bTutorialLockPeriod = True
    TutorialRules_StartQueuing()
EndFunc

Func Tutorial_ResetSceneState()
    $g_iTutorialSceneType = -1
    $g_bTutorialBeginTurnPending = False
    $g_bTutorialLockPeriod = False
    $g_fTutorialBeginTurnDelayMs = -1
EndFunc

; Scene ou le joueur joue son tour : ni ecran plein (fin de mission, choix de
; competence), ni fin de cours en attente.
Func Tutorial_IsSceneReady()
    If Not (Scene_IsSchool() Or Scene_IsStaffRoom() Or Scene_IsHome()) Then Return False
    If MissionEnd_IsActive() Or SkillChoice_IsActive() Then Return False
    If ChezSoi_IsActive() Or GrandesVacances_IsActive() Or RankingScreen_IsActive() Or ForumScreen_IsActive() Then Return False
    If $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Then Return False
    Return True
EndFunc

; Chaque image (Game_Update), apres ActionLock_Update.
Func Tutorial_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]

    ; Changement de scene : nouvelle page de l'original, file perdue.
    Local $iScene = $g_tScene[$SCENE_ACTIVE_TYPE]
    If $iScene <> $g_iTutorialSceneType Then
        Tutorial_ResetSceneState()
        $g_iTutorialSceneType = $iScene
        TutorialRules_ClearQueue()
        TutorialRules_Hide()
        $g_bTutorialBeginTurnPending = True
    EndIf

    Tutorial_SyncLock()
    Local $bLocked = (ActionLock_IsOn() Or ActionLock_IsRawLocked())
    If Not $bLocked And ($g_bTutorialLockPeriod Or $g_bTutorialBeginTurnPending) And Tutorial_IsSceneReady() Then
        ; onBeginTurn.
        $g_bTutorialLockPeriod = False
        $g_bTutorialBeginTurnPending = False
        TutorialRules_Flush()
        Tutorial_SaveNewlySeen()
        $g_fTutorialBeginTurnDelayMs = $TUT_BEGIN_TURN_DELAY_MS
    EndIf

    If $g_fTutorialBeginTurnDelayMs >= 0 Then
        $g_fTutorialBeginTurnDelayMs -= $fDeltaMs
        If $g_fTutorialBeginTurnDelayMs < 0 And Tutorial_IsSceneReady() Then
            Tutorial_RunBeginTurnChecks()
        ElseIf $g_fTutorialBeginTurnDelayMs < 0 Then
            ; Ecran plein ouvert entre-temps : on attend qu'il se ferme.
            $g_fTutorialBeginTurnDelayMs = 0
        EndIf
    EndIf

    Tutorial_UpdateAnimation($fDeltaMs)
EndFunc

; Le delayer d'onBeginTurn, l. 4510.
Func Tutorial_RunBeginTurnChecks()
    If Hats_GetGradeUnlockedCount() > 0 Then
        Tutorial_Show("Tuto_Hat1", $TUT_ANCHOR_TEACHER, 50)
        Tutorial_Show("Tuto_Hat2", $TUT_ANCHOR_TEACHER, 80)
    EndIf

    If Scene_IsStaffRoom() Then
        Tutorial_Show("Tuto_HQ1", $TUT_ANCHOR_RECT, 200, 35, 270, 165)
        Tutorial_Show("Tuto_HQ2", $TUT_ANCHOR_HUD_TOP_ROW, 10, 10)
        Tutorial_Show("Tuto_HQ3", $TUT_ANCHOR_SOFA, 40, 60)
        Tutorial_Show("Tuto_HQ4", $TUT_ANCHOR_RECT, 200, 35, 270, 165)
    EndIf

    If Scene_IsHome() Then
        Tutorial_Show("Tuto_Home1", $TUT_ANCHOR_RECT, 200, 35, 270, 165)
        Tutorial_Show("Tuto_Home2", $TUT_ANCHOR_HUD_TOP_ROW, 10, 10)
        Tutorial_Show("Tuto_Home3", $TUT_ANCHOR_RECT, 180, 35, 310, 165)
        If Tutorial_HasHomeCustomization() Then Tutorial_Show("Tuto_HomeCust1", $TUT_ANCHOR_HOME_MENU, 3)
    EndIf

    If Not Scene_IsSchool() Then Return

    If Not TutorialRules_HasSeen("Tuto_Intro1") Then
        Tutorial_Show("Tuto_Intro1")
        Local $iBored = Tutorial_PickBoredStudent()
        If $iBored >= 0 Then
            Tutorial_Show("Tuto_Intro2", $TUT_ANCHOR_STUDENT, $iBored, -15, 15, $TUT_DEFAULT_RADIUS)
            Tutorial_Show("Tuto_Intro3", $TUT_ANCHOR_STUDENT, $iBored, -15, 15, $TUT_DEFAULT_RADIUS)
        EndIf
        Tutorial_Show("Tuto_Intro4", $TUT_ANCHOR_RECT, 200, 35, 270, 165)
        Tutorial_Show("Tuto_Intro5", $TUT_ANCHOR_HUD_TOP_ROW, 10, 10)
        Tutorial_Show("Tuto_Intro6", $TUT_ANCHOR_HUD_BOTTOM_ROW, 15, 15)
    EndIf

    Local $fLife = $g_tScene[$SCENE_PROF_HP]
    Local $fLifeMax = $g_tScene[$SCENE_PROF_HP_MAX]
    If $fLife <= $fLifeMax * $TUT_LIFE_RATIO Then Tutorial_Show("Tuto_Life", $TUT_ANCHOR_HUD_LIFE, 90)
    If Mission_GetRemainingRounds() <= $g_tScene[$SCENE_TURN_MAX] * $TUT_TIME_RATIO Then
        Tutorial_Show("Tuto_Time", $TUT_ANCHOR_HUD_HOURGLASS, 80)
    EndIf
    ; getPotionCoordinates : la boisson n'est dans la barre que si James en a.
    If $fLife <= $fLifeMax * $TUT_LOW_LIFE_RATIO And $g_tScene[$SCENE_PROF_DRINK_COUNT] > 0 Then
        Tutorial_Show("Tuto_LowLife1", $TUT_ANCHOR_HUD_SLOT, $HUD_SLOT_ITEM, 0, $TUT_DEFAULT_RADIUS)
        Tutorial_Show("Tuto_LowLife2", $TUT_ANCHOR_HUD_HOURGLASS, 80)
    EndIf
    Local $iPetSlot = Tutorial_FindActionSlot($g_aChoosePetSkillIds)
    If $iPetSlot >= 0 Then
        Tutorial_Show("Tuto_Pet1", $TUT_ANCHOR_HUD_SLOT, $HUD_SLOT_ACTION, $iPetSlot, $TUT_DEFAULT_RADIUS)
        Tutorial_Show("Tuto_Pet2", $TUT_ANCHOR_RECT, 200, 35, 270, 165)
    EndIf
EndFunc

;==============================================================================
; Declencheurs en cours d'action
;==============================================================================

; Clic sur « Changement de place » (l. 4015) : bonus de note du 1er et du 2e rang.
Func Tutorial_OnSwapSelected($iSlot)
    If Not Scene_IsSchool() Then Return
    Tutorial_Show("Tuto_Swap1", $TUT_ANCHOR_HUD_SLOT, $HUD_SLOT_ACTION, $iSlot, $TUT_DEFAULT_RADIUS)
    Tutorial_Show("Tuto_Swap2", $TUT_ANCHOR_CLASS_ROW, 0, 80, 0, 0, "value=" & $g_aGradeBonusByRow[0])
    Tutorial_Show("Tuto_Swap3", $TUT_ANCHOR_CLASS_ROW, 1, 80, 0, 0, "value=" & $g_aGradeBonusByRow[1])
    Tutorial_Show("Tuto_Swap4", $TUT_ANCHOR_CLASS_ROW, $CLASSROOM_LAYOUT_ROWS - 1, 80)
    Tutorial_Show("Tuto_Swap5")
EndFunc

; Etat pose sur un eleve (L_AddState, l. 5548).
Func Tutorial_OnStateAdded($iStudent, $bBuff)
    If Not Scene_IsSchool() Then Return
    If $bBuff Then
        Tutorial_Show("Tuto_Buff", $TUT_ANCHOR_STUDENT, $iStudent, 0, 10, $TUT_DEFAULT_RADIUS)
    Else
        Tutorial_Show("Tuto_Debuff", $TUT_ANCHOR_STUDENT, $iStudent, 0, 10, $TUT_DEFAULT_RADIUS)
    EndIf
EndFunc

; Eleve vaincu, note gagnee (l. 6015).
Func Tutorial_OnStudentDefeated($iStudent)
    If Not Scene_IsSchool() Then Return
    Tutorial_Show("Tuto_Done1", $TUT_ANCHOR_STUDENT, $iStudent, 0, 20, $TUT_DEFAULT_RADIUS)
    Tutorial_Show("Tuto_Done2", $TUT_ANCHOR_STUDENT, $iStudent, 0, 20, $TUT_DEFAULT_RADIUS)
EndFunc

; Main levee (L_HandUpStart, l. 6046) : l'eleve, puis le bouton de sa main.
Func Tutorial_OnHandUp($iStudent)
    If Not Scene_IsSchool() Then Return
    Tutorial_Show("Tuto_StudentQuestion1", $TUT_ANCHOR_STUDENT, $iStudent, 0, 30, $TUT_DEFAULT_RADIUS)
    Tutorial_Show("Tuto_StudentQuestion2", $TUT_ANCHOR_HAND_BUBBLE, $iStudent, 25)
EndFunc

; Menu des reponses a une question (HW_Question, l. 5457), juste apres query().
Func Tutorial_OnQuestionChoiceOpened()
    Tutorial_Show("Tuto_StudentReply", $TUT_ANCHOR_REPLY_MENU, 20)
EndFunc

;==============================================================================
; Lectures du jeu
;==============================================================================

; getOneStudent(boredom > 0) : un eleve actif qui a de l'ennui, au hasard.
Func Tutorial_PickBoredStudent()
    Local $aPool[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then ContinueLoop
        If $g_aStudents[$i][$STUDENT_BOREDOM] <= 0 Then ContinueLoop
        ReDim $aPool[UBound($aPool) + 1]
        $aPool[UBound($aPool) - 1] = $i
    Next
    If UBound($aPool) = 0 Then Return -1
    Return $aPool[Random(0, UBound($aPool) - 1, 1)]
EndFunc

; Slot d'action de la rangee basse qui porte l'une des actions $aSkillIds, -1 sinon.
Func Tutorial_FindActionSlot(ByRef $aSkillIds)
    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Hud_GetSlotAsset($HUD_SLOT_ACTION, $i) < 0 Then ContinueLoop
        Local $iSkillId = Skills_GetHudActionSlotSkillId($i)
        For $j = 0 To UBound($aSkillIds) - 1
            If $iSkillId = $aSkillIds[$j] Then Return $i
        Next
    Next
    Return -1
EndFunc

; !homeCustomizer.isEmpty() : au moins une categorie de deco personnalisable.
Func Tutorial_HasHomeCustomization()
    For $i = 1 To UBound($g_aHomeDecoMenuRowKind) - 1
        If $g_aHomeDecoMenuRowKind[$i] = $HOMEDECO_ROW_CATEGORY And HomeDecoMenu_IsRowVisible($i) Then Return True
    Next
    Return False
EndFunc

;==============================================================================
; Ancrages
;==============================================================================

; Point de l'Iso (getGlobalCoords) d'un point aux pieds, en ecran.
Func Tutorial_FeetToIsoScreen($fFeetX, $fFeetY, ByRef $fX, ByRef $fY)
    $fX = Render_WorldToScreenX(Int($fFeetX) + $TUT_ISO_FROM_FEET_X)
    $fY = Render_WorldToScreenY(Int($fFeetY) + $TUT_ISO_FROM_FEET_Y)
EndFunc

Func Tutorial_SetCircle(ByRef $iShape, ByRef $fX, ByRef $fY, ByRef $fW, ByRef $fH, $fCx, $fCy, $fR)
    $iShape = $TUT_SHAPE_CIRCLE
    $fX = $fCx
    $fY = $fCy
    $fW = $fR
    $fH = 0
EndFunc

Func Tutorial_SetRect(ByRef $iShape, ByRef $fX, ByRef $fY, ByRef $fW, ByRef $fH, $fRx, $fRy, $fRw, $fRh)
    $iShape = $TUT_SHAPE_RECT
    $fX = $fRx
    $fY = $fRy
    $fW = $fRw
    $fH = $fRh
EndFunc

; Rectangle englobant des slots visibles d'une rangee du HUD, agrandi de la marge.
Func Tutorial_HudRowRect($bTopRow, $iMarginX, $iMarginY, ByRef $fX, ByRef $fY, ByRef $fW, ByRef $fH)
    Local $fMinX = 1e9, $fMinY = 1e9, $fMaxX = -1e9, $fMaxY = -1e9
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    If $bTopRow Then
        For $i = 0 To Hud_GetSkillSlotCount() - 1
            If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) < 0 Then ContinueLoop
            Hud_GetSlotRect($HUD_SLOT_SKILL, $i, $iX, $iY, $iW, $iH)
            Tutorial_GrowBounds($fMinX, $fMinY, $fMaxX, $fMaxY, $iX, $iY, $iW, $iH)
        Next
        If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
            Hud_GetSlotRect($HUD_SLOT_SKILL_ADD, 0, $iX, $iY, $iW, $iH)
            Tutorial_GrowBounds($fMinX, $fMinY, $fMaxX, $fMaxY, $iX, $iY, $iW, $iH)
        EndIf
    Else
        For $i = 0 To 2
            Hud_GetSlotRect($HUD_SLOT_ITEM, $i, $iX, $iY, $iW, $iH)
            Tutorial_GrowBounds($fMinX, $fMinY, $fMaxX, $fMaxY, $iX, $iY, $iW, $iH)
        Next
        For $i = 0 To Hud_GetActionSlotCount() - 1
            Hud_GetSlotRect($HUD_SLOT_ACTION, $i, $iX, $iY, $iW, $iH)
            Tutorial_GrowBounds($fMinX, $fMinY, $fMaxX, $fMaxY, $iX, $iY, $iW, $iH)
        Next
    EndIf
    If $fMaxX < $fMinX Then Return False
    $fX = $fMinX - $iMarginX
    $fY = $fMinY - $iMarginY
    $fW = ($fMaxX - $fMinX) + 2 * $iMarginX
    $fH = ($fMaxY - $fMinY) + 2 * $iMarginY
    Return True
EndFunc

Func Tutorial_GrowBounds(ByRef $fMinX, ByRef $fMinY, ByRef $fMaxX, ByRef $fMaxY, $iX, $iY, $iW, $iH)
    If $iX < $fMinX Then $fMinX = $iX
    If $iY < $fMinY Then $fMinY = $iY
    If $iX + $iW > $fMaxX Then $fMaxX = $iX + $iW
    If $iY + $iH > $fMaxY Then $fMaxY = $iY + $iH
EndFunc

; Centre ecran du cercle d'un rang de la grille (0 = le premier, le dernier =
; le fond), issue #1307 : l'eleve du rang le plus proche du milieu du rang,
; vaincu ou non ; sans eleve, la table posee la plus proche du milieu ; rang
; vide, la place theorique du milieu du rang. Toujours resolu en classe.
Func Tutorial_ClassRowCenter($iRow, ByRef $fX, ByRef $fY)
    Local $iX = 0, $iY = 0

    ; 1. Eleve assis a ce rang.
    Local $aStudentCols[0], $aStudentIdx[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_ROW]) <> $iRow Or Int($g_aStudents[$i][$STUDENT_COL]) < 0 Then ContinueLoop
        ReDim $aStudentCols[UBound($aStudentCols) + 1]
        ReDim $aStudentIdx[UBound($aStudentIdx) + 1]
        $aStudentCols[UBound($aStudentCols) - 1] = Int($g_aStudents[$i][$STUDENT_COL])
        $aStudentIdx[UBound($aStudentIdx) - 1] = $i
    Next
    Local $iPick = TutorialRules_ClosestToRowMiddle($aStudentCols, $CLASSROOM_LAYOUT_COLS)
    If $iPick >= 0 And Student_GetHeadScreenPoint($aStudentIdx[$iPick], $iX, $iY) Then
        $fX = $iX
        $fY = $iY + $TUT_ROW_CENTER_DY
        Return True
    EndIf

    ; 2. Table vide de ce rang, sinon 3. place theorique du milieu.
    Local $aTableCols[0]
    For $i = 0 To UBound($g_aTables) - 1
        If Int($g_aTables[$i][$TABLE_ROW]) <> $iRow Then ContinueLoop
        ReDim $aTableCols[UBound($aTableCols) + 1]
        $aTableCols[UBound($aTableCols) - 1] = Int($g_aTables[$i][$TABLE_COL])
    Next
    $iPick = TutorialRules_ClosestToRowMiddle($aTableCols, $CLASSROOM_LAYOUT_COLS)
    Local $fSeatX = 0, $fSeatY = 0
    If $iPick >= 0 And Scene_GetSeatAnchor($iRow, $aTableCols[$iPick], $iX, $iY) Then
        $fSeatX = $iX
        $fSeatY = $iY
    Else
        Scene_GetTheoreticalSeatAnchor($iRow, ($CLASSROOM_LAYOUT_COLS - 1) / 2, $fSeatX, $fSeatY)
    EndIf
    ; Meme point qu'un eleve assis a cette place (Student_GetHeadScreenPoint).
    $fX = ($fSeatX - Render_GetSnappedCameraX()) * $WORLD_RENDER_SCALE + Render_ScaledOffset(7)
    $fY = ($fSeatY - Render_GetSnappedCameraY()) * $WORLD_RENDER_SCALE + Render_ScaledOffset(1) + $TUT_ROW_CENTER_DY
    Return True
EndFunc

; Zone de la bulle affichee, au moment ou elle s'affiche. False : sans zone.
Func Tutorial_ResolveAnchor($hGfx, ByRef $iShape, ByRef $fX, ByRef $fY, ByRef $fW, ByRef $fH)
    $iShape = $TUT_SHAPE_NONE
    Local $v1 = TutorialRules_GetCurrent($TUT_Q_A1)
    Local $v2 = TutorialRules_GetCurrent($TUT_Q_A2)
    Local $v3 = TutorialRules_GetCurrent($TUT_Q_A3)
    Local $v4 = TutorialRules_GetCurrent($TUT_Q_A4)
    Local $fPx = 0, $fPy = 0
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0

    Switch Int(TutorialRules_GetCurrent($TUT_Q_ANCHOR))
        Case $TUT_ANCHOR_CIRCLE
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $v1, $v2, $v3)

        Case $TUT_ANCHOR_RECT
            Tutorial_SetRect($iShape, $fX, $fY, $fW, $fH, $v1, $v2, $v3, $v4)

        Case $TUT_ANCHOR_TEACHER
            Tutorial_FeetToIsoScreen($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y], $fPx, $fPy)
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $fPx, $fPy, $v1)

        Case $TUT_ANCHOR_STUDENT
            If Not Student_GetHeadScreenPoint(Int($v1), $iX, $iY) Then Return False
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $iX + $v2, $iY + $v3, $v4)

        Case $TUT_ANCHOR_SOFA
            Local $fFeetX = 0, $fFeetY = 0
            NavClass_CaseToFeet($TUT_SOFA_CASE_X, $TUT_SOFA_CASE_Y, $fFeetX, $fFeetY)
            Tutorial_FeetToIsoScreen($fFeetX, $fFeetY, $fPx, $fPy)
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $fPx, $fPy + $v1, $v2)

        Case $TUT_ANCHOR_HUD_TOP_ROW, $TUT_ANCHOR_HUD_BOTTOM_ROW
            Local $fRx = 0, $fRy = 0, $fRw = 0, $fRh = 0
            Local $bTop = (Int(TutorialRules_GetCurrent($TUT_Q_ANCHOR)) = $TUT_ANCHOR_HUD_TOP_ROW)
            If Not Tutorial_HudRowRect($bTop, $v1, $v2, $fRx, $fRy, $fRw, $fRh) Then Return False
            Tutorial_SetRect($iShape, $fX, $fY, $fW, $fH, $fRx, $fRy, $fRw, $fRh)

        Case $TUT_ANCHOR_HUD_LIFE
            ; Rectangle de survol de la jauge (Hud_IsSelfControlHovered).
            $iX = Render_HudScaled(6)
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaledOffset(30)
            $iW = Render_HudScaled(Render_GetAssetWidth($ASSET_HUD_LIFE))
            $iH = Render_HudScaled(Render_GetAssetHeight($ASSET_HUD_LIFE))
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $iX + $iW / 2, $iY + $iH / 2, $v1)

        Case $TUT_ANCHOR_HUD_HOURGLASS
            ; Rectangle de survol du sablier (Hud_IsHourglassHovered).
            $iX = Render_HudScaled($HGL_HOVER_X)
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($HGL_HOVER_Y)
            $iW = Render_HudScaled($HGL_HOVER_W)
            $iH = Render_HudScaled($HGL_HOVER_H)
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $iX + $iW / 2, $iY + $iH / 2, $v1)

        Case $TUT_ANCHOR_HUD_SLOT
            ; getActionCoordinate : centre du bouton.
            Hud_GetSlotRect(Int($v1), Int($v2), $iX, $iY, $iW, $iH)
            If $iX < -100 Then Return False
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $iX + $iW / 2, $iY + $iH / 2, $v3)

        Case $TUT_ANCHOR_CLASS_ROW
            If Not Tutorial_ClassRowCenter(Int($v1), $fPx, $fPy) Then Return False
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $fPx, $fPy, $v2)

        Case $TUT_ANCHOR_HAND_BUBBLE
            If Not RaiseHand_GetBubbleRect(Int($v1), $iX, $iY, $iW, $iH) Then Return False
            Tutorial_SetCircle($iShape, $fX, $fY, $fW, $fH, $iX + $iW / 2, $iY + $iH / 2, $v2)

        Case $TUT_ANCHOR_HOME_MENU
            HomeDecoMenu_EnsureMetrics($hGfx)
            HomeDecoMenu_GetRowRect(0, $iX, $iY, $iW, $iH)
            If $iW <= 0 Or $iH <= 0 Then Return False
            Tutorial_SetRect($iShape, $fX, $fY, $fW, $fH, $iX - $v1, $iY - $v1, $iW + 2 * $v1, $iH + 2 * $v1)

        Case $TUT_ANCHOR_REPLY_MENU
            ; curQuery.localToGlobal, cadre agrandi de 20 px.
            Local $aRowY[0], $iRowH = 0
            If Not RaiseHand_ComputeChoiceLayout($hGfx, $iX, $iY, $iW, $iH, $aRowY, $iRowH) Then Return False
            Tutorial_SetRect($iShape, $fX, $fY, $fW, $fH, $iX - $v1, $iY - $v1, $iW + 2 * $v1, $iH + 2 * $v1)

        Case Else
            Return False
    EndSwitch
    Return True
EndFunc

;==============================================================================
; Rendu
;==============================================================================

; Opacite du voile et horloge de la bulle.
Func Tutorial_UpdateAnimation($fDeltaMs)
    If Not TutorialRules_IsVisible() Then
        $g_fTutorialMaskAlpha = 0
        Return
    EndIf
    If TutorialRules_GetSerial() <> $g_iTutorialAnimSerial Then
        $g_iTutorialAnimSerial = TutorialRules_GetSerial()
        $g_fTutorialBubbleMs = 0
        ; var maskAlpha = mask!=null ? mask.alpha : 0
        $g_fTutorialMaskFrom = (TutorialRules_IsMaskContinued() ? $g_fTutorialMaskAlpha : 0)
    Else
        $g_fTutorialBubbleMs += $fDeltaMs
    EndIf
    If Anim_IsDisabled() Then
        $g_fTutorialMaskAlpha = 1
        Return
    EndIf
    $g_fTutorialMaskAlpha = $g_fTutorialMaskFrom + (1 - $g_fTutorialMaskFrom) * _
            TutorialRules_Ease($g_fTutorialBubbleMs / $TUT_MASK_FADE_MS)
EndFunc

; Par-dessus toute la zone de jeu ($hGfx = contexte de la game view).
Func Tutorial_Render($hGfx)
    If $hGfx = 0 Or Not TutorialRules_IsVisible() Then Return
    If TutorialRules_GetSerial() <> $g_iTutorialBuiltSerial Then
        $g_iTutorialBuiltSerial = TutorialRules_GetSerial()
        Tutorial_BuildBubble($hGfx)
    EndIf
    ; Premiere image d'une bulle affichee par un clic : son horloge n'a pas
    ; encore tourne, on part de l'opacite courante du voile.
    If $g_iTutorialAnimSerial <> TutorialRules_GetSerial() Then Tutorial_UpdateAnimation(0)

    Tutorial_DrawVeil($hGfx)
    Tutorial_DrawBox($hGfx)
EndFunc

; Voile blanc troue et contour de la zone (le Sprite « mask »).
Func Tutorial_DrawVeil($hGfx)
    Local $fAlpha = $g_fTutorialMaskAlpha
    If $fAlpha <= 0 Then Return
    Local $iViewW = $GAME_VIEW_WIDTH
    Local $iViewH = $GAME_VIEW_HEIGHT

    Local $hPath = _GDIPlus_PathCreate()
    If $hPath = 0 Then Return
    _GDIPlus_PathAddRectangle($hPath, 0, 0, $iViewW, $iViewH)
    Local $hHole = Tutorial_CreateShapePath()
    If $hHole <> 0 Then
        _GDIPlus_PathAddPath($hPath, $hHole, False)
    EndIf

    Local $iSmoothing = _GDIPlus_GraphicsGetSmoothingMode($hGfx)
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 4)
    ; Remplissage pair-impair (defaut) : la zone est un trou.
    _GDIPlus_GraphicsFillPath($hGfx, $hPath, Render_GetSolidBrush(Tutorial_ScaleAlpha($COLOR_TUTORIAL_VEIL, $fAlpha)))
    If $hHole <> 0 Then
        Local $hPen = _GDIPlus_PenCreate(Tutorial_ScaleAlpha($COLOR_TUTORIAL_OUTLINE, $fAlpha), $TUT_OUTLINE_WIDTH)
        _GDIPlus_GraphicsDrawPath($hGfx, $hHole, $hPen)
        _GDIPlus_PenDispose($hPen)
        _GDIPlus_PathDispose($hHole)
    EndIf
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, $iSmoothing)
    _GDIPlus_PathDispose($hPath)
EndFunc

; Chemin de la zone : cercle, ou rectangle aux coins arrondis. 0 sans zone.
Func Tutorial_CreateShapePath()
    Switch $g_iTutorialShape
        Case $TUT_SHAPE_CIRCLE
            Local $hCircle = _GDIPlus_PathCreate()
            _GDIPlus_PathAddEllipse($hCircle, $g_fTutorialShapeX - $g_fTutorialShapeW, $g_fTutorialShapeY - $g_fTutorialShapeW, _
                    2 * $g_fTutorialShapeW, 2 * $g_fTutorialShapeW)
            Return $hCircle
        Case $TUT_SHAPE_RECT
            ; drawRoundRect prend le diametre des coins.
            Return Render_CreateRoundedRectPath($g_fTutorialShapeX, $g_fTutorialShapeY, $g_fTutorialShapeW, $g_fTutorialShapeH, _
                    $TUT_ROUND_RECT_DIAMETER / 2)
    EndSwitch
    Return 0
EndFunc

Func Tutorial_ScaleAlpha($iArgb, $fAlpha)
    Local $iA = Int(BitAND(BitShift($iArgb, 24), 0xFF) * $fAlpha + 0.5)
    If $iA < 0 Then $iA = 0
    If $iA > 255 Then $iA = 255
    Return BitOR(BitShift($iA, -24), BitAND($iArgb, 0x00FFFFFF))
EndFunc

; Boite de texte, a sa position animee.
Func Tutorial_DrawBox($hGfx)
    If $g_hTutorialBox = 0 Then Return
    Local $iX = $g_iTutorialBoxX
    Local $iY = $g_iTutorialBoxY
    Local $fAlpha = 1
    Local $fT = $g_fTutorialBubbleMs
    If Not Anim_IsDisabled() Then
        If $g_iTutorialShape = $TUT_SHAPE_NONE Then
            ; current.y = -current.height, tween vers 0.
            $iY = Int(-$g_iTutorialBoxH + ($g_iTutorialBoxY + $g_iTutorialBoxH) * TutorialRules_Ease($fT / $TUT_GLOBAL_DROP_MS))
        Else
            ; alpha 0 -> 1, et y + 10 -> y au pixel.
            $fAlpha = TutorialRules_Ease($fT / $TUT_ZONE_FADE_MS)
            $iY = $g_iTutorialBoxY + Int($TUT_ZONE_RISE_PX * (1 - TutorialRules_Ease($fT / $TUT_ZONE_RISE_MS)) + 0.5)
        EndIf
    EndIf
    If $fAlpha <= 0 Then Return
    Render_DrawImageWithAlphaToGraphics($hGfx, $g_hTutorialBox, $iX, $iY, $g_iTutorialBoxW, $g_iTutorialBoxH, $fAlpha)
EndFunc

; Construit la boite de la bulle affichee et la place (Tutorial.message).
Func Tutorial_BuildBubble($hGfx)
    Tutorial_DisposeBox()
    If Not Tutorial_ResolveAnchor($hGfx, $g_iTutorialShape, $g_fTutorialShapeX, $g_fTutorialShapeY, $g_fTutorialShapeW, $g_fTutorialShapeH) Then
        $g_iTutorialShape = $TUT_SHAPE_NONE
    EndIf

    Local $mParams = Default
    Local $sParam = String(TutorialRules_GetCurrent($TUT_Q_PARAM))
    Local $iEq = StringInStr($sParam, "=")
    If $iEq > 0 Then $mParams = __L10n_P(StringLeft($sParam, $iEq - 1), StringMid($sParam, $iEq + 1))
    Local $sText = L10n_Get(TutorialRules_GetCurrent($TUT_Q_KEY), $mParams)
    Local $sMarkup = HtmlText_ToColorMarkup(TutorialRules_ExpandIconMarkers($sText), _
            "[" & Tutorial_RgbHex($COLOR_TUTORIAL_TEXT) & "]", "[" & Tutorial_RgbHex($COLOR_TUTORIAL_BOLD) & "]")

    Local $aItems[0][5], $iTextW = 0, $iTextH = 0, $iLineH = 0
    Tutorial_LayoutText($hGfx, $sMarkup, $aItems, $iTextW, $iTextH, $iLineH)

    Local $iBgW = $iTextW + $TUT_BOX_EXTRA
    Local $iBgH = $iTextH + $TUT_BOX_EXTRA
    $g_iTutorialBoxW = $iBgW + 2 * $TUT_FLATTEN_PAD
    $g_iTutorialBoxH = $iBgH + 2 * $TUT_FLATTEN_PAD
    Local $hG = 0
    $g_hTutorialBox = Render_CreateOffscreenBitmap($g_iTutorialBoxW, $g_iTutorialBoxH, $hG, $GDIP_PXF32ARGB)
    If $g_hTutorialBox = 0 Then Return
    Render_RegisterDisposer("Tutorial_DisposeBox")
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    _GDIPlus_GraphicsFillRect($hG, $TUT_FLATTEN_PAD, $TUT_FLATTEN_PAD, $iBgW, $iBgH, Render_GetSolidBrush($COLOR_TUTORIAL_BOX))
    Tutorial_DrawTextItems($hG, $aItems, $TUT_FLATTEN_PAD + $TUT_TEXT_MARGIN, $TUT_FLATTEN_PAD + $TUT_TEXT_MARGIN, $iLineH)
    _GDIPlus_GraphicsDispose($hG)

    ; Placement final.
    If $g_iTutorialShape = $TUT_SHAPE_NONE Then
        $g_iTutorialBoxX = Int($GAME_VIEW_WIDTH * 0.5 - $g_iTutorialBoxW * 0.5)
        $g_iTutorialBoxY = 0
    Else
        TutorialRules_PlaceBox(($g_iTutorialShape = $TUT_SHAPE_CIRCLE), $g_fTutorialShapeX, $g_fTutorialShapeY, _
                $g_fTutorialShapeW, $g_fTutorialShapeH, $g_iTutorialBoxW, $g_iTutorialBoxH, $GAME_VIEW_WIDTH, _
                $g_iTutorialBoxX, $g_iTutorialBoxY)
    EndIf
EndFunc

; « 0xRRGGBB » d'une couleur ARGB, pour le markup.
Func Tutorial_RgbHex($iArgb)
    Return "0x" & Hex(BitAND($iArgb, 0x00FFFFFF), 6)
EndFunc

; StringFormat typographique (sans marge GDI+), espaces de fin mesurees : les
; mots se posent bout a bout a leur largeur exacte.
Func Tutorial_GetStringFormat()
    If $g_hTutorialStringFormat <> 0 Then Return $g_hTutorialStringFormat
    Local $aGeneric = DllCall($__g_hGDIPDll, "int", "GdipStringFormatGetGenericTypographic", "handle*", 0)
    If @error Or $aGeneric[0] <> 0 Then Return Render_GetSharedBigStringFormat()
    Local $aClone = DllCall($__g_hGDIPDll, "int", "GdipCloneStringFormat", "handle", $aGeneric[1], "handle*", 0)
    If @error Or $aClone[0] <> 0 Then Return Render_GetSharedBigStringFormat()
    $g_hTutorialStringFormat = $aClone[2]
    ; MeasureTrailingSpaces (0x800) | NoWrap (0x1000).
    DllCall($__g_hGDIPDll, "int", "GdipSetStringFormatFlags", "handle", $g_hTutorialStringFormat, "int", 0x1800)
    Render_RegisterDisposer("Tutorial_DisposeStringFormat")
    Return $g_hTutorialStringFormat
EndFunc

Func Tutorial_DisposeStringFormat()
    If $g_hTutorialStringFormat <> 0 Then _GDIPlus_StringFormatDispose($g_hTutorialStringFormat)
    $g_hTutorialStringFormat = 0
EndFunc

Func Tutorial_DisposeBox()
    If $g_hTutorialBox <> 0 Then _GDIPlus_BitmapDispose($g_hTutorialBox)
    $g_hTutorialBox = 0
EndFunc

Func Tutorial_MeasureWidth($hGfx, $hFont, $hFmt, $sText)
    Local $fW = 0, $fH = 0
    Render_MeasureStringWH($hGfx, $sText, $hFont, $hFmt, 4000, 4000, $fW, $fH)
    Return $fW
EndFunc

; Mise en page du markup : mots colores et icones sur des lignes de
; $TUT_TEXT_MAX_W au plus (SuperText.setSize + autoResize). $aItems :
; [ligne, x, couleur ARGB, texte, est une icone].
Func Tutorial_LayoutText($hGfx, $sMarkup, ByRef $aItems, ByRef $iTextW, ByRef $iTextH, ByRef $iLineH)
    ReDim $aItems[0][5]
    $iTextW = 0
    $iTextH = 0
    Local $hFont = Render_GetBigFontRaw($TUT_FONT_SIZE_PT)
    Local $hFmt = Tutorial_GetStringFormat()
    If $hFont = 0 Then Return
    Local $fW = 0, $fH = 0
    Render_MeasureStringWH($hGfx, "Ag", $hFont, $hFmt, 4000, 4000, $fW, $fH)
    $iLineH = Int($fH + 0.5)
    If $iLineH < 1 Then $iLineH = 16

    Local $aSegs = Render_SplitSegmentsOnInlineTokens(Render_ParseColorMarkup($sMarkup, $COLOR_TUTORIAL_TEXT))
    Local $iLine = 0, $fCurX = 0, $iSrcLine = -1, $iCount = 0, $fMaxX = 0
    For $s = 0 To UBound($aSegs) - 1
        If Int($aSegs[$s][0]) <> $iSrcLine Then
            If $iSrcLine >= 0 Then
                $iLine += 1
                $fCurX = 0
            EndIf
            $iSrcLine = Int($aSegs[$s][0])
        EndIf
        Local $sSeg = String($aSegs[$s][2])
        If $sSeg = "" Then ContinueLoop

        Local $aWords
        Local $iTokW = Render_GetInlineTokenIconWidth($sSeg)
        If $iTokW > 0 Then
            Local $aOne[1] = [$sSeg]
            $aWords = $aOne
        Else
            $aWords = StringRegExp($sSeg, "\S+|\s+", 3)
            If Not IsArray($aWords) Then ContinueLoop
        EndIf

        For $w = 0 To UBound($aWords) - 1
            Local $sWord = $aWords[$w]
            Local $bToken = ($iTokW > 0)
            Local $bSpace = (Not $bToken And StringStripWS($sWord, 8) = "")
            Local $fWordW = ($bToken ? $iTokW : Tutorial_MeasureWidth($hGfx, $hFont, $hFmt, $sWord))
            If Not $bSpace And $fCurX > 0 And $fCurX + $fWordW > $TUT_TEXT_MAX_W Then
                $iLine += 1
                $fCurX = 0
            EndIf
            If $bSpace And $fCurX = 0 Then ContinueLoop
            ReDim $aItems[$iCount + 1][5]
            $aItems[$iCount][0] = $iLine
            $aItems[$iCount][1] = $fCurX
            $aItems[$iCount][2] = $aSegs[$s][1]
            $aItems[$iCount][3] = $sWord
            $aItems[$iCount][4] = $bToken
            $iCount += 1
            $fCurX += $fWordW
            If Not $bSpace And $fCurX > $fMaxX Then $fMaxX = $fCurX
        Next
    Next
    $iTextW = Int($fMaxX + 0.999)
    $iTextH = ($iCount > 0) ? ($iLine + 1) * $iLineH : 0
EndFunc

Func Tutorial_DrawTextItems($hG, ByRef $aItems, $iOriginX, $iOriginY, $iLineH)
    Local $hFont = Render_GetBigFontRaw($TUT_FONT_SIZE_PT)
    Local $hFmt = Tutorial_GetStringFormat()
    If $hFont = 0 Then Return
    For $i = 0 To UBound($aItems) - 1
        Local $fX = $iOriginX + $aItems[$i][1]
        Local $fY = $iOriginY + $aItems[$i][0] * $iLineH
        If $aItems[$i][4] Then
            Local $sTok = $aItems[$i][3]
            Render_DrawInlineTokenIcon($hG, $sTok, Int($fX), Int($fY + ($iLineH - Render_GetInlineTokenIconHeight($sTok)) / 2))
            ContinueLoop
        EndIf
        If StringStripWS($aItems[$i][3], 8) = "" Then ContinueLoop
        Local $tLayout = _GDIPlus_RectFCreate($fX, $fY, 4000, $iLineH + 8)
        _GDIPlus_GraphicsDrawStringEx($hG, $aItems[$i][3], $hFont, $tLayout, $hFmt, Render_GetSolidBrush($aItems[$i][2]))
    Next
EndFunc

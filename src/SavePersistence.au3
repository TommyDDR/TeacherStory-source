#include-once
#include "SaveSchema.au3"
#include "GameStateGlobals.au3"
#include "StateEngine.au3"
#include "SaveSerialize.au3"

; Compteur d'imbrication des transactions : SQLite ne supporte pas les
; BEGIN imbriqués. On n'ouvre une vraie transaction qu'au niveau 0, ce qui
; permet d'encadrer une fonction isolée comme un bloc plus large sans risque.
Global $g_iSaveTxDepth = 0
; Drapeau d'echec de la transaction de sauvegarde courante (issue #491). Mis a
; True par Save_Exec si une ecriture echoue dans une transaction ; Save_CommitTx
; fait alors un ROLLBACK au lieu d'un COMMIT. Remis a False a l'ouverture (depth 0).
Global $g_bSaveTxError = False

Func Save_BeginTx()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    If $g_iSaveTxDepth = 0 Then
        $g_bSaveTxError = False
        _SQLite_Exec($g_hSaveDb, "BEGIN TRANSACTION;")
    EndIf
    $g_iSaveTxDepth += 1
EndFunc

Func Save_CommitTx()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    If $g_iSaveTxDepth <= 0 Then
        Return
    EndIf
    $g_iSaveTxDepth -= 1
    If $g_iSaveTxDepth = 0 Then
        ; Si une ecriture a echoue pendant la transaction, on annule tout plutot
        ; que de committer une sauvegarde partielle (issue #491).
        If $g_bSaveTxError Then
            _SQLite_Exec($g_hSaveDb, "ROLLBACK;")
            ConsoleWrite("[Save] Transaction annulee (ROLLBACK) suite a une erreur SQLite." & @CRLF)
        Else
            _SQLite_Exec($g_hSaveDb, "COMMIT;")
        EndIf
    EndIf
EndFunc

; Exec verifie pour toutes les ecritures de sauvegarde (issue #491). Logue en cas
; d'echec et, si on est dans une transaction, la marque pour ROLLBACK au commit.
; Convention : les ecritures de sauvegarde passent par Save_Exec (pas
; _SQLite_Exec direct), et les ecritures multi-instructions sont encadrees par
; Save_BeginTx / Save_CommitTx.
Func Save_Exec($sSql)
    If $g_hSaveDb = 0 Then
        Return $SQLITE_ERROR
    EndIf
    Local $iRet = _SQLite_Exec($g_hSaveDb, $sSql)
    If $iRet <> $SQLITE_OK Then
        If $g_iSaveTxDepth > 0 Then
            $g_bSaveTxError = True
        EndIf
        ConsoleWrite("[Save] Echec SQLite (code " & $iRet & ") : " & StringLeft($sSql, 120) & @CRLF)
    EndIf
    Return $iRet
EndFunc

Func Save_LoadGame()
    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    ; Chargé en premier : les passifs influencent le reste du chargement
    ; (turn_max via extra_turn, taille de main via extra_action_draw, ...).
    SkillChoice_LoadFromDb()

    Local $bHasTeacher = Save_LoadTeacherState()
    ; Passifs disparus de la reference depuis l'ecriture de la sauvegarde (issue
    ; #1197) : apres l'etat de James, dont le self-control maximum en depend.
    If $bHasTeacher Then SkillChoice_RepairRemovedPassives()
    Local $bHasClassroom = Save_LoadClassroomState()
    Save_LoadActiveMission()
    Save_LoadStudentActiveStates()
    Save_LoadTeacherActiveStates()
    Save_LoadCharacterPetDraws()
    Skills_LoadCooldownsFromDb()
    ; Bulles du tutoriel deja vues (issue #1204).
    Tutorial_LoadFromDb()
    ; Chapeaux de Noel obtenus (issue #1268).
    XmasHats_LoadOwned()
    ; Scores du classement « professeur du mois » (issue #1264).
    Ranking_Load()
    ; Fete de toutes les competences deja vue : trophee sur la table (issue #1367).
    Celebration_Load()
    ; Fils du forum de l'ecole et astuces lues (issue #1265).
    Forum_Load()

    Return ($bHasTeacher And $bHasClassroom)
EndFunc

; Skills de chouchou tires au sort sur le grade courant (US #822). Le tableau est
; creux et indexe par id de caractere : -1 = aucun tirage.
Func Save_LoadCharacterPetDraws()
    ReDim $g_aCharacterPetDrawnSkillIds[0]
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT character_id, skill_id FROM character_pet_draws", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        CharacterPet_StoreDrawnSkillId(Int(Number($aRow[0])), Int(Number($aRow[1])))
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

Func CharacterPet_GetDrawnSkillId($iCharacterId)
    Local $iIndex = Int($iCharacterId)
    If $iIndex < 0 Or $iIndex >= UBound($g_aCharacterPetDrawnSkillIds) Then
        Return -1
    EndIf
    Return Int($g_aCharacterPetDrawnSkillIds[$iIndex])
EndFunc

; Ecrit le tirage en memoire uniquement (agrandit le tableau creux au besoin).
Func CharacterPet_StoreDrawnSkillId($iCharacterId, $iSkillId)
    Local $iIndex = Int($iCharacterId)
    If $iIndex < 0 Then
        Return
    EndIf
    Local $iOldSize = UBound($g_aCharacterPetDrawnSkillIds)
    If $iIndex >= $iOldSize Then
        ReDim $g_aCharacterPetDrawnSkillIds[$iIndex + 1]
        For $i = $iOldSize To $iIndex - 1
            $g_aCharacterPetDrawnSkillIds[$i] = -1
        Next
    EndIf
    $g_aCharacterPetDrawnSkillIds[$iIndex] = Int($iSkillId)
EndFunc

; Tire au sort le skill de chouchou du caractere s'il n'en a pas encore un pour ce
; grade, et retourne le skill effectif (-1 si le caractere n'a aucun pool, cas
; deja bloque au demarrage par Data_ValidateCharacterPetSkills). Tirage
; independant par caractere : deux caracteres peuvent porter le meme skill.
; Tirage pondere par la position dans la liste du caractere (PetSkillRules.au3,
; issue #1197) : la derniere action de la liste est la plus rare.
Func CharacterPet_EnsureDrawnSkillId($iCharacterId)
    Local $iSkillId = CharacterPet_GetDrawnSkillId($iCharacterId)
    If $iSkillId >= 0 Then
        Return $iSkillId
    EndIf

    Local $aSkillIds[0]
    Local $iPoolCount = Data_BuildCharacterPetSkillPool($iCharacterId, $aSkillIds)
    If $iPoolCount = 0 Then
        Return -1
    EndIf

    $iSkillId = Int($aSkillIds[PetSkillRules_Draw($iPoolCount)])
    CharacterPet_StoreDrawnSkillId($iCharacterId, $iSkillId)
    If $g_hSaveDb <> 0 Then
        Save_Exec("INSERT OR REPLACE INTO character_pet_draws (character_id, skill_id) VALUES (" & Int($iCharacterId) & ", " & $iSkillId & ")")
    EndIf
    Return $iSkillId
EndFunc

; Vacances scolaires : tous les caracteres redeviennent inconnus, le prochain
; chouchou de chaque caractere provoquera un nouveau tirage.
Func CharacterPet_ResetDraws()
    ReDim $g_aCharacterPetDrawnSkillIds[0]
    If $g_hSaveDb <> 0 Then
        Save_Exec("DELETE FROM character_pet_draws")
    EndIf
EndFunc

Func Save_LoadTeacherState()
    ; Le compteur de missions terminees (deblocages deco) sera recalcule depuis
    ; la base chargee, avant le clamp des variantes dans HomeDeco_Deserialize.
    Save_InvalidateCompletedMissionCount()
    Local $hQuery = 0
    Local $aRow
    Local $sSql = "SELECT level, grade, xp, money_spent, skill_count, hp, hp_max, drink_type, prof_glow_active, turn_elapsed, class_difficulty, prof_x, prof_y, item_heal, item_eponge, item_twinoide, skill_hand, collectibles, staff_room_deadline, " & _
            "assistant_offers, selected_assistant, course_assistant_active, course_assistant_row, course_assistant_tizoc_used, course_assistant_nuke_pending, course_assistant_watched_students, foreign_assistant_variant, foreign_assistant_hp, foreign_assistant_hp_max, budget, xp_earned_in_class, mission_end_cause, scene_active_type, staff_room_go_to_class_used, staff_room_turn_elapsed, mission_end_phase, home_decoration, home_decoration_colors, points, unlocked_assistants, selected_hat, students_beaten_last_course, class_object, raise_hand, student_turn, xmas_gifts FROM teacher WHERE slot = 1"
    If _SQLite_Query($g_hSaveDb, $sSql, $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_LEVEL] = Number($aRow[0])
    $g_tScene[$SCENE_PROF_GRADE] = Number($aRow[1])
    $g_tScene[$SCENE_PROF_XP] = Number($aRow[2])
    Progression_NormalizeTeacherState()
    $g_tScene[$SCENE_PROF_MONEY_SPENT] = Number($aRow[3])
    $g_tScene[$SCENE_PROF_SKILL_COUNT] = Number($aRow[4])
    If $g_tScene[$SCENE_PROF_SKILL_COUNT] < 1 Then
        $g_tScene[$SCENE_PROF_SKILL_COUNT] = 1
    ElseIf $g_tScene[$SCENE_PROF_SKILL_COUNT] > Skills_GetPermanentHandSizeCap() Then
        $g_tScene[$SCENE_PROF_SKILL_COUNT] = Skills_GetPermanentHandSizeCap()
    EndIf
    $g_tScene[$SCENE_PROF_HP] = Number($aRow[5])
    $g_tScene[$SCENE_PROF_HP_MAX] = Number($aRow[6])
    $g_tScene[$SCENE_PROF_DRINK_TYPE] = Int(Number($aRow[7]))
    $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = (Number($aRow[8]) <> 0)
    $g_tScene[$SCENE_TURN_ELAPSED] = Number($aRow[9])
    $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_tScene[$SCENE_CLASS_DIFFICULTY] = Save_NormalizeClassDifficulty($aRow[10])
    $g_tScene[$SCENE_PROF_X] = Number($aRow[11])
    $g_tScene[$SCENE_PROF_Y] = Number($aRow[12])
    $g_tScene[$SCENE_PROF_DRINK_COUNT] = Number($aRow[13])
    $g_tScene[$SCENE_PROF_SPONGE_COUNT] = Number($aRow[14])
    $g_tScene[$SCENE_PROF_PILL_COUNT] = Number($aRow[15])
    Save_ParseIntList($aRow[16], $g_aProfTurnSkills, UBound($g_aProfTurnSkills), -1)
    Save_ParseIntList($aRow[17], $g_aProfCollectibles, 8, 0)
    $g_sStaffRoomDeadline = String($aRow[18])
    ; Longueur variable : 2 assistants de base, +1 par niveau du passif extra_assistant.
    Save_ParseFlexibleIntList($aRow[19], $g_aStaffRoomAssistantSlots, -1)
    $g_iStaffRoomSelectedAssistant = Int(Number($aRow[20]))
    $g_iCourseAssistantActive = Int(Number($aRow[21]))
    $g_iCourseAssistantRow = Int(Number($aRow[22]))
    $g_bCourseAssistantTizocUsed = (Int(Number($aRow[23])) <> 0)
    $g_bCourseAssistantNukeBonusPending = (Int(Number($aRow[24])) <> 0)
    Save_ParseFlexibleIntList($aRow[25], $g_aCourseAssistantWatchedStudents, -1)
    $g_bCourseAssistantWatchedLegacy = (UBound($g_aCourseAssistantWatchedStudents) = 2)
    ; Assistant etranger invoque (issue #686) : variant de sprite + PV restants,
    ; restaures tels quels pour survivre a un arret du programme.
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT] = Int(Number($aRow[26]))
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] = Int(Number($aRow[27]))
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = Int(Number($aRow[28]))
    $g_tScene[$SCENE_PROF_BUDGET] = Number($aRow[29])
    $g_tScene[$SCENE_PROF_XP_EARNED_IN_CLASS] = Number($aRow[30])
    $g_tScene[$SCENE_PROF_MISSION_END_CAUSE] = Int(Number($aRow[31]))
    $g_tScene[$SCENE_ACTIVE_TYPE] = Int(Number($aRow[32]))
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = (Int(Number($aRow[33])) <> 0)
    $g_tScene[$SCENE_PROF_MISSION_END_PHASE] = Int(Number($aRow[35]))
    HomeDeco_Deserialize($aRow[36])
    HomeDeco_DeserializeColors($aRow[37])
    ; Liste des assistants debloques (figee) chargee avant les points : Evaluate
    ; est idempotent, aucun tirage aleatoire n'est rejoue au chargement.
    AssistantUnlock_DeserializeUnlocked($aRow[39])
    AssistantUnlock_SetPoints(Number($aRow[38]))
    ; Chapeau porte par James ("" = tete nue) (issue #444).
    $g_sSelectedHat = String($aRow[40])
    ; Eleves battus au cours precedent : persistes pour survivre a un save/reload
    ; au repos (correction des copies). Vides au lancement d'un nouveau cours
    ; (Student_ResetForNewCourse). Issue #537.
    Save_ParseFlexibleIntList($aRow[41], $g_aStudentsBeatenLastCourse, -1)
    ; Objet lance en classe (US #745) : action deja jouee ce cours + objet
    ; eventuellement encore au sol.
    ClassroomObject_Deserialize($aRow[42])
    ; Main levee en attente / echange a rejouer (US #770).
    RaiseHand_Deserialize($aRow[43])
    ; Comptes a rebours du tour des eleves : ultime et objet du cours (issue #1195).
    StudentTurn_Deserialize($aRow[44])
    ; Cadeaux de Noel pas encore ouverts (issue #1271).
    XmasGift_SetStock($aRow[45])
    $g_tScene[$SCENE_TURN_MAX] = Mission_GetTurnMax()
    If $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM Then
        $g_tScene[$SCENE_TURN_ELAPSED] = Int(Number($aRow[34]))
    EndIf
    ; Buff twinoide (issue #1041) : perdu en sortant de classe. Une sauvegarde
    ; anterieure au correctif peut encore porter le glow hors ecole.
    If $g_tScene[$SCENE_ACTIVE_TYPE] <> $SCENE_TYPE_SCHOOL Then
        $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = False
    EndIf
    If $g_tScene[$SCENE_TURN_ELAPSED] < 0 Then
        $g_tScene[$SCENE_TURN_ELAPSED] = 0
    ElseIf $g_tScene[$SCENE_TURN_ELAPSED] > $g_tScene[$SCENE_TURN_MAX] Then
        $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
    EndIf
    $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
    Skills_RecalculateTemporaryTurnHandBonusFromHand()

    Return True
EndFunc

Func Save_LoadClassroomState()
    Local $hQuery = 0
    Local $aRow
    Local $iFetch = 0
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT row_idx, col_idx, occupant FROM classroom_tables ORDER BY save_index", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    ReDim $g_aTables[0][$TABLE_MAX]
    While True
        $iFetch = _SQLite_FetchData($hQuery, $aRow)
        If $iFetch <> $SQLITE_OK Then
            ExitLoop
        EndIf

        ReDim $g_aTables[$iCount + 1][$TABLE_MAX]
        $g_aTables[$iCount][$TABLE_ROW] = Number($aRow[$TABLE_ROW])
        $g_aTables[$iCount][$TABLE_COL] = Number($aRow[$TABLE_COL])
        $g_aTables[$iCount][$TABLE_OCCUPANT] = Number($aRow[$TABLE_OCCUPANT])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If $iCount = 0 Then
        ReDim $g_aTables[0][$TABLE_MAX]
        Return False
    EndIf

    If _SQLite_Query($g_hSaveDb, "SELECT name, last_name, character_id, grade, hp, hp_max, boredom, boredom_max, row_idx, col_idx, seated, sprite_id, sex, head_id, bottom_id, hair_id, top_id, mouth_idle_id, eyes_id, bottom_tint, hair_tint, top_tint, grade_gained_in_class, base_hp, base_boredom, initiative, late_turns, excluded, toilet_turns, skin_tint, hostile, last_attack, attack_cooldown, iq, from_grade FROM classroom_students ORDER BY save_index", $hQuery) <> $SQLITE_OK Then
        ReDim $g_aStudents[0][$STUDENT_MAX]
        Return False
    EndIf

    ReDim $g_aStudents[0][$STUDENT_MAX]
    $iCount = 0
    While True
        $iFetch = _SQLite_FetchData($hQuery, $aRow)
        If $iFetch <> $SQLITE_OK Then
            ExitLoop
        EndIf

        ReDim $g_aStudents[$iCount + 1][$STUDENT_MAX]
        $g_aStudents[$iCount][$STUDENT_NAME] = $aRow[$STUDENT_NAME]
        $g_aStudents[$iCount][$STUDENT_LAST_NAME] = $aRow[$STUDENT_LAST_NAME]
        $g_aStudents[$iCount][$STUDENT_CHARACTER_ID] = Number($aRow[$STUDENT_CHARACTER_ID])
        $g_aStudents[$iCount][$STUDENT_GRADE] = Number($aRow[$STUDENT_GRADE])
        $g_aStudents[$iCount][$STUDENT_HP] = Number($aRow[$STUDENT_HP])
        $g_aStudents[$iCount][$STUDENT_HP_MAX] = Number($aRow[$STUDENT_HP_MAX])
        $g_aStudents[$iCount][$STUDENT_BOREDOM] = Number($aRow[$STUDENT_BOREDOM])
        If Int($g_aStudents[$iCount][$STUDENT_HP]) <= 0 Then
            $g_aStudents[$iCount][$STUDENT_BOREDOM] = 0
        EndIf
        $g_aStudents[$iCount][$STUDENT_BOREDOM_MAX] = Number($aRow[$STUDENT_BOREDOM_MAX])
        $g_aStudents[$iCount][$STUDENT_ROW] = Number($aRow[$STUDENT_ROW])
        $g_aStudents[$iCount][$STUDENT_COL] = Number($aRow[$STUDENT_COL])
        $g_aStudents[$iCount][$STUDENT_SEATED] = Number($aRow[$STUDENT_SEATED])
        $g_aStudents[$iCount][$STUDENT_SPRITE_ID] = Number($aRow[$STUDENT_SPRITE_ID])
        $g_aStudents[$iCount][$STUDENT_SEX] = Number($aRow[$STUDENT_SEX])
        $g_aStudents[$iCount][$STUDENT_HEAD_ID] = Number($aRow[$STUDENT_HEAD_ID])
        $g_aStudents[$iCount][$STUDENT_BOTTOM_ID] = Number($aRow[$STUDENT_BOTTOM_ID])
        $g_aStudents[$iCount][$STUDENT_HAIR_ID] = Number($aRow[$STUDENT_HAIR_ID])
        $g_aStudents[$iCount][$STUDENT_TOP_ID] = Number($aRow[$STUDENT_TOP_ID])
        $g_aStudents[$iCount][$STUDENT_MOUTH_IDLE_ID] = Number($aRow[$STUDENT_MOUTH_IDLE_ID])
        $g_aStudents[$iCount][$STUDENT_EYES_ID] = Number($aRow[$STUDENT_EYES_ID])
        $g_aStudents[$iCount][$STUDENT_BOTTOM_TINT] = Number($aRow[$STUDENT_BOTTOM_TINT])
        $g_aStudents[$iCount][$STUDENT_HAIR_TINT] = Number($aRow[$STUDENT_HAIR_TINT])
        $g_aStudents[$iCount][$STUDENT_TOP_TINT] = Number($aRow[$STUDENT_TOP_TINT])
        $g_aStudents[$iCount][$STUDENT_GRADE_GAINED_IN_CLASS] = Number($aRow[$STUDENT_GRADE_GAINED_IN_CLASS])
        $g_aStudents[$iCount][$STUDENT_BASE_HP] = Number($aRow[$STUDENT_BASE_HP])
        $g_aStudents[$iCount][$STUDENT_BASE_BOREDOM] = Number($aRow[$STUDENT_BASE_BOREDOM])
        $g_aStudents[$iCount][$STUDENT_INITIATIVE] = Int(Number($aRow[$STUDENT_INITIATIVE]))
        ; late_turns / excluded / toilet_turns ajoutes en fin de SELECT (indices
        ; 26/27/28) : le mapping positionnel $aRow[$STUDENT_X] ne vaut que pour
        ; les colonnes 0..25.
        $g_aStudents[$iCount][$STUDENT_LATE_TURNS] = Int(Number($aRow[26]))
        $g_aStudents[$iCount][$STUDENT_EXCLUDED] = Int(Number($aRow[27]))
        $g_aStudents[$iCount][$STUDENT_TOILET_TURNS] = Int(Number($aRow[28]))
        $g_aStudents[$iCount][$STUDENT_SKIN_TINT] = Int(Number($aRow[29]))
        ; Tour des eleves (issue #1195) : hostilite et derniere action jouee.
        $g_aStudents[$iCount][$STUDENT_HOSTILE] = (Int(Number($aRow[30])) <> 0)
        $g_aStudents[$iCount][$STUDENT_LAST_ATTACK] = Int(Number($aRow[31]))
        ; Recharge des attaques (issue #1214) : le compteur du cours en cours.
        $g_aStudents[$iCount][$STUDENT_ATTACK_COOLDOWN] = Int(Number($aRow[32]))
        ; Betise d'un cours a l'autre (issue #1260).
        $g_aStudents[$iCount][$STUDENT_IQ] = Int(Number($aRow[33]))
        $g_aStudents[$iCount][$STUDENT_FROM_GRADE] = Number($aRow[34])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    Return ($iCount > 0)
EndFunc

Func Save_LoadStudentActiveStates()
    Local $hQuery = 0
    Local $aRow

    State_ResetActiveStates()

    If _SQLite_Query($g_hSaveDb, "SELECT student_index, etat_id, source_id, remaining_turns, stacks, flags, age FROM classroom_student_states ORDER BY student_index, id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    ; Repose en masse : pas de son ni de texte "tap" d'application (US #759).
    $g_bStateFeedbackSuppressed = True
    ; Les etats sauvegardes sont deja la consequence de leurs poses : les
    ; reposer ne doit rien retirer (issue #1217).
    $g_bStateLinksSuppressed = True
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        State_AddActiveState(Int(Number($aRow[0])), Int(Number($aRow[1])), Int(Number($aRow[2])), $aRow[3], Int(Number($aRow[4])), String($aRow[5]))
        ; L'anciennete de l'etat (issue #1196) : la pose vient de la remettre a zero.
        State_SetActiveStateAge(Int(Number($aRow[0])), Int(Number($aRow[1])), Int(Number($aRow[6])))
    WEnd
    $g_bStateFeedbackSuppressed = False
    $g_bStateLinksSuppressed = False

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

Func Save_LoadTeacherActiveStates()
    Local $hQuery = 0
    Local $aRow

    If _SQLite_Query($g_hSaveDb, "SELECT etat_id, source_id, remaining_turns, stacks, flags FROM teacher_active_states ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        State_AddTeacherActiveState(Int(Number($aRow[0])), Int(Number($aRow[1])), $aRow[2], Int(Number($aRow[3])), String($aRow[4]))
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

Func Save_SaveGame()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    ; Marches en cours terminees avant serialisation (issue #583) : le save
    ; stocke $STUDENT_SEATED et la position monde ; un eleve fige non assis
    ; ne se rassoirait jamais au chargement.
    StudentWalk_FinishAll()

    ; Attaque multi-cible sequencee encore en file (#609) : degats restants
    ; appliques avant serialisation pour capturer l'etat complet (no-op hors classe,
    ; la file n'est alimentee qu'en cours).
    Skills_FlushPendingSequencedAttacks()

    ; Sauvegarde complete atomique (issue #491) : les sous-sauvegardes, deja
    ; transactionnelles individuellement, sont regroupees en une seule
    ; transaction via le compteur de profondeur. Un echec annule tout le lot.
    Save_BeginTx()
    Save_SaveTeacherState()
    Save_SaveClassroomState()
    Save_SaveMissionState()
    Save_SaveMissionOffers()
    SkillChoice_SaveToDb()
    Skills_SaveCooldownsToDb()
    ; Statistiques de carriere et temps de jeu (issue #1317).
    CareerStats_Flush()
    Save_CommitTx()
EndFunc

Func Save_LoadActiveMission()
    Mission_Reset()
    Mission_ResetOffers()
    BonusStudent_Reset()

    Local $hQuery = 0
    Local $aRow
    Local $sSql = "SELECT id, class_level, class_letter, course_type, xp_reward, max_rounds, difficulty, status, current_round, courses_elapsed, defeated_course_cells, consumed_sick_leave_cells, sick_leave_trigger_cells FROM missions WHERE status = 'active' ORDER BY id DESC LIMIT 1"
    If _SQLite_Query($g_hSaveDb, $sSql, $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return False
    EndIf

    $g_tMission[$MISSION_ID] = Int(Number($aRow[0]))
    $g_tMission[$MISSION_CLASS_LEVEL] = String($aRow[1])
    $g_tMission[$MISSION_CLASS_LETTER] = String($aRow[2])
    $g_tMission[$MISSION_COURSE_TYPE] = Int(Number($aRow[3]))
    $g_tMission[$MISSION_XP_REWARD] = Int(Number($aRow[4]))
    $g_tMission[$MISSION_MAX_ROUNDS] = Int(Number($aRow[5]))
    $g_tMission[$MISSION_DIFFICULTY] = Save_NormalizeClassDifficulty($aRow[6])
    $g_tMission[$MISSION_STATUS] = String($aRow[7])
    $g_tMission[$MISSION_CURRENT_ROUND] = Int(Number($aRow[8]))
    $g_tMission[$MISSION_COURSES_ELAPSED] = Int(Number($aRow[9]))
    Save_ParseFlexibleIntList($aRow[10], $g_aMissionDefeatedCourseCells, 0)
    Save_ParseFlexibleIntList($aRow[11], $g_aMissionConsumedSickLeaveCells, 0)
    Save_ParseFlexibleIntList($aRow[12], $g_aMissionSickLeaveTriggerCells, 0)
    $g_tScene[$SCENE_CLASS_DIFFICULTY] = Mission_GetDifficulty()

    Save_LoadMissionObjective(Int($g_tMission[$MISSION_ID]))
    Save_LoadMissionStudents(Int($g_tMission[$MISSION_ID]))
    Save_LoadBonusStudents(Int($g_tMission[$MISSION_ID]))
    Mission_Normalize()
    Return True
EndFunc

; Eleves recus et objectifs bonus de la mission (issue #1187).
Func Save_LoadBonusStudents($iMissionId)
    BonusStudent_Reset()
    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT student_index, target_grade, gift, entry_pending, status, reward_budget, reward_item_id" & _
            " FROM mission_bonus_students WHERE mission_id = " & Int($iMissionId) & " ORDER BY slot", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        BonusStudent_AddRecord(Int(Number($aRow[0])), Int(Number($aRow[1])), Int(Number($aRow[2])), _
                (Int(Number($aRow[3])) <> 0), Int(Number($aRow[4])), Int(Number($aRow[5])), Int(Number($aRow[6])))
    WEnd
    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

Func Save_SaveBonusStudents($iMissionId)
    Save_Exec("DELETE FROM mission_bonus_students WHERE mission_id = " & Int($iMissionId))
    For $i = 0 To UBound($g_aBonusStudents) - 1
        Save_Exec("INSERT INTO mission_bonus_students (mission_id, slot, student_index, target_grade, gift, entry_pending, status, reward_budget, reward_item_id) VALUES (" & _
                Int($iMissionId) & ", " & $i & ", " & Int($g_aBonusStudents[$i][$BONUS_STUDENT]) & ", " & _
                Int($g_aBonusStudents[$i][$BONUS_TARGET]) & ", " & Int($g_aBonusStudents[$i][$BONUS_GIFT]) & ", " & _
                Int($g_aBonusStudents[$i][$BONUS_ENTRY_PENDING]) & ", " & Int($g_aBonusStudents[$i][$BONUS_STATUS]) & ", " & _
                Int($g_aBonusStudents[$i][$BONUS_REWARD_BUDGET]) & ", " & Int($g_aBonusStudents[$i][$BONUS_REWARD_ITEM]) & ")")
    Next
EndFunc

Func Save_LoadMissionOffers()
    Mission_ResetOffers()

    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT id, offer_index, class_level, class_letter, course_type, xp_reward, max_rounds, difficulty, student_count, psy_unlocked FROM mission_offers ORDER BY offer_index", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aMissionOffers[$iCount + 1][$MISSION_MAX]
        $g_aMissionOffers[$iCount][$MISSION_ID] = Int(Number($aRow[0]))
        $g_aMissionOffers[$iCount][$MISSION_CLASS_LEVEL] = String($aRow[2])
        $g_aMissionOffers[$iCount][$MISSION_CLASS_LETTER] = String($aRow[3])
        $g_aMissionOffers[$iCount][$MISSION_COURSE_TYPE] = Int(Number($aRow[4]))
        $g_aMissionOffers[$iCount][$MISSION_XP_REWARD] = Int(Number($aRow[5]))
        $g_aMissionOffers[$iCount][$MISSION_MAX_ROUNDS] = Int(Number($aRow[6]))
        $g_aMissionOffers[$iCount][$MISSION_DIFFICULTY] = Save_NormalizeClassDifficulty($aRow[7])
        $g_aMissionOffers[$iCount][$MISSION_STATUS] = ""
        $g_aMissionOffers[$iCount][$MISSION_CURRENT_ROUND] = 0
        $g_aMissionOffers[$iCount][$MISSION_STUDENT_COUNT] = Int(Number($aRow[8]))
        $g_aMissionOffers[$iCount][$MISSION_PSY_UNLOCKED] = Int(Number($aRow[9]))
        Save_LoadMissionOfferObjective($iCount, Int($aRow[0]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If $iCount > 0 Then
        Save_LoadMissionOfferStudents()
    EndIf
    Mission_SetOffersDirty(False)
    Return ($iCount > 0)
EndFunc

Func Save_LoadMissionOfferObjective($iOfferIndex, $iOfferId)
    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT min_grade, required_student_count FROM mission_offer_objectives WHERE offer_id = " & Int($iOfferId), $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return False
    EndIf

    $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE] = Int(Number($aRow[0]))
    $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = Int(Number($aRow[1]))
    Mission_NormalizeOffer($iOfferIndex)
    Return True
EndFunc

Func Save_LoadMissionOfferStudents()
    Local $iOfferCount = UBound($g_aMissionOffers)
    Local $iMaxStudents = Save_GetMissionOfferMaxStudentCount()
    ReDim $g_aMissionOfferStudents[$iOfferCount][$iMaxStudents][$MISSION_STUDENT_MAX]

    For $iOffer = 0 To $iOfferCount - 1
        Local $hQuery = 0
        Local $aRow
        Local $iStudent = 0
        Local $iOfferId = Int($g_aMissionOffers[$iOffer][$MISSION_ID])
        If _SQLite_Query($g_hSaveDb, "SELECT first_name, character_id, base_grade FROM mission_offer_students WHERE offer_id = " & Int($iOfferId) & " ORDER BY student_index", $hQuery) <> $SQLITE_OK Then
            ContinueLoop
        EndIf

        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            If $iStudent >= $iMaxStudents Then ExitLoop
            $g_aMissionOfferStudents[$iOffer][$iStudent][$MISSION_STUDENT_FIRST_NAME] = String($aRow[0])
            $g_aMissionOfferStudents[$iOffer][$iStudent][$MISSION_STUDENT_CHARACTER_ID] = Int(Number($aRow[1]))
            $g_aMissionOfferStudents[$iOffer][$iStudent][$MISSION_STUDENT_BASE_GRADE] = Number($aRow[2])
            $iStudent += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    Next
EndFunc

; Nombre TOTAL de missions terminees (lignes 'completed' de la table missions).
; Pilote le deblocage progressif de la deco du Home (cf. HomeUnlocks.au3).
; Mis en cache memoire ($g_iCompletedMissionCount = -1 => a recalculer) pour
; eviter un COUNT SQL a chaque frame (la cle de cache du menu deco le lit).
Global $g_iCompletedMissionCount = -1

Func Save_GetCompletedMissionCount()
    If $g_iCompletedMissionCount >= 0 Then
        Return $g_iCompletedMissionCount
    EndIf
    $g_iCompletedMissionCount = 0
    If $g_hSaveDb = 0 Then
        Return 0
    EndIf
    Local $aResult = 0, $iRows = 0, $iCols = 0
    Local $iRet = _SQLite_GetTable2d($g_hSaveDb, "SELECT COUNT(*) FROM missions WHERE status = " & Save_Quote($MISSION_STATUS_COMPLETED), $aResult, $iRows, $iCols)
    If $iRet = $SQLITE_OK And $iRows >= 1 Then
        $g_iCompletedMissionCount = Int(Number($aResult[1][0]))
    EndIf
    Return $g_iCompletedMissionCount
EndFunc

; Invalide le cache du compteur (chargement d'une partie, nouvelle mission
; terminee...). Le prochain Save_GetCompletedMissionCount recalcule depuis la base.
Func Save_InvalidateCompletedMissionCount()
    $g_iCompletedMissionCount = -1
EndFunc

Func Save_GetMissionOfferMaxStudentCount()
    Local $aResult = 0, $iRows = 0, $iCols = 0
    Local $iRet = _SQLite_GetTable2d($g_hSaveDb, "SELECT COUNT(*) FROM mission_offer_students GROUP BY offer_id ORDER BY COUNT(*) DESC LIMIT 1", $aResult, $iRows, $iCols)
    If $iRet <> $SQLITE_OK Or $iRows < 1 Then
        Return 0
    EndIf
    Return Int(Number($aResult[1][0]))
EndFunc

Func Save_LoadMissionObjective($iMissionId)
    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT min_grade, required_student_count FROM mission_objectives WHERE mission_id = " & Int($iMissionId), $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return False
    EndIf

    $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = Int(Number($aRow[0]))
    $g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = Int(Number($aRow[1]))
    Return True
EndFunc

Func Save_LoadMissionStudents($iMissionId)
    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0
    ReDim $g_aMissionStudents[0][$MISSION_STUDENT_MAX]

    If _SQLite_Query($g_hSaveDb, "SELECT first_name, character_id, base_grade FROM mission_students WHERE mission_id = " & Int($iMissionId) & " ORDER BY student_index", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aMissionStudents[$iCount + 1][$MISSION_STUDENT_MAX]
        $g_aMissionStudents[$iCount][$MISSION_STUDENT_FIRST_NAME] = String($aRow[0])
        $g_aMissionStudents[$iCount][$MISSION_STUDENT_CHARACTER_ID] = Int(Number($aRow[1]))
        $g_aMissionStudents[$iCount][$MISSION_STUDENT_BASE_GRADE] = Number($aRow[2])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    $g_tMission[$MISSION_STUDENT_COUNT] = $iCount
    Return True
EndFunc

Func Save_SaveMissionState()
    If Not Mission_HasActive() Then
        Return
    EndIf
    Mission_UpdateCurrentRoundFromScene()
    Mission_Normalize()
    If UBound($g_aMissionStudents) = 0 And UBound($g_aStudents) > 0 Then
        Mission_SyncStudentsFromClass()
    EndIf

    Local $sDefeatedCells = Save_JoinIntList($g_aMissionDefeatedCourseCells)
    Local $sConsumedSickLeaveCells = Save_JoinIntList($g_aMissionConsumedSickLeaveCells)
    Local $sSickLeaveTriggerCells = Save_JoinIntList($g_aMissionSickLeaveTriggerCells)
    Local $iMissionId = Int($g_tMission[$MISSION_ID])
    Save_BeginTx()
    If $iMissionId <= 0 Or Not Save_MissionExists($iMissionId) Then
        Save_Exec("INSERT INTO missions (class_level, class_letter, course_type, xp_reward, max_rounds, difficulty, status, current_round, courses_elapsed, defeated_course_cells, consumed_sick_leave_cells, sick_leave_trigger_cells) VALUES (" & _
                Save_Quote($g_tMission[$MISSION_CLASS_LEVEL]) & ", " & Save_Quote($g_tMission[$MISSION_CLASS_LETTER]) & ", " & Int($g_tMission[$MISSION_COURSE_TYPE]) & ", " & _
                Int($g_tMission[$MISSION_XP_REWARD]) & ", " & Int($g_tMission[$MISSION_MAX_ROUNDS]) & ", " & Int(Mission_GetDifficulty()) & ", " & _
                Save_Quote($g_tMission[$MISSION_STATUS]) & ", " & Int($g_tMission[$MISSION_CURRENT_ROUND]) & ", " & Int($g_tMission[$MISSION_COURSES_ELAPSED]) & ", " & Save_Quote($sDefeatedCells) & ", " & Save_Quote($sConsumedSickLeaveCells) & ", " & Save_Quote($sSickLeaveTriggerCells) & ")")
        $iMissionId = Save_GetLastInsertId()
        $g_tMission[$MISSION_ID] = $iMissionId
    Else
        Save_Exec("UPDATE missions SET class_level = " & Save_Quote($g_tMission[$MISSION_CLASS_LEVEL]) & _
                ", class_letter = " & Save_Quote($g_tMission[$MISSION_CLASS_LETTER]) & _
                ", course_type = " & Int($g_tMission[$MISSION_COURSE_TYPE]) & _
                ", xp_reward = " & Int($g_tMission[$MISSION_XP_REWARD]) & _
                ", max_rounds = " & Int($g_tMission[$MISSION_MAX_ROUNDS]) & _
                ", difficulty = " & Int(Mission_GetDifficulty()) & _
                ", status = " & Save_Quote($g_tMission[$MISSION_STATUS]) & _
                ", current_round = " & Int($g_tMission[$MISSION_CURRENT_ROUND]) & _
                ", courses_elapsed = " & Int($g_tMission[$MISSION_COURSES_ELAPSED]) & _
                ", defeated_course_cells = " & Save_Quote($sDefeatedCells) & _
                ", consumed_sick_leave_cells = " & Save_Quote($sConsumedSickLeaveCells) & _
                ", sick_leave_trigger_cells = " & Save_Quote($sSickLeaveTriggerCells) & _
                " WHERE id = " & Int($iMissionId))
    EndIf

    Save_Exec("REPLACE INTO mission_objectives (mission_id, min_grade, required_student_count) VALUES (" & _
            Int($iMissionId) & ", " & Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE]) & ", " & Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT]) & ")")
    Save_Exec("DELETE FROM mission_students WHERE mission_id = " & Int($iMissionId))
    For $i = 0 To UBound($g_aMissionStudents) - 1
        Save_Exec("INSERT INTO mission_students (mission_id, student_index, first_name, character_id, base_grade) VALUES (" & _
                Int($iMissionId) & ", " & Int($i) & ", " & Save_Quote($g_aMissionStudents[$i][$MISSION_STUDENT_FIRST_NAME]) & ", " & _
                Int($g_aMissionStudents[$i][$MISSION_STUDENT_CHARACTER_ID]) & ", " & Number($g_aMissionStudents[$i][$MISSION_STUDENT_BASE_GRADE]) & ")")
    Next
    Save_SaveBonusStudents($iMissionId)
    Save_CommitTx()
EndFunc

Func Save_SaveMissionOffers()
    If Mission_HasActive() Then
        If Mission_HasOffers() Or Mission_AreOffersDirty() Then
            Save_ClearMissionOffers()
            Mission_SetOffersDirty(False)
        EndIf
        Return
    EndIf
    If Not Mission_HasOffers() Then
        Return
    EndIf
    If Not Mission_AreOffersDirty() Then
        Return
    EndIf

    Save_BeginTx()
    Save_ClearMissionOffers()
    For $iOffer = 0 To UBound($g_aMissionOffers) - 1
        Mission_NormalizeOffer($iOffer)
        Save_Exec("INSERT INTO mission_offers (offer_index, class_level, class_letter, course_type, xp_reward, max_rounds, difficulty, student_count, psy_unlocked) VALUES (" & _
                Int($iOffer) & ", " & Save_Quote($g_aMissionOffers[$iOffer][$MISSION_CLASS_LEVEL]) & ", " & Save_Quote($g_aMissionOffers[$iOffer][$MISSION_CLASS_LETTER]) & ", " & _
                Int($g_aMissionOffers[$iOffer][$MISSION_COURSE_TYPE]) & ", " & Int($g_aMissionOffers[$iOffer][$MISSION_XP_REWARD]) & ", " & _
                Int($g_aMissionOffers[$iOffer][$MISSION_MAX_ROUNDS]) & ", " & Int($g_aMissionOffers[$iOffer][$MISSION_DIFFICULTY]) & ", " & Int($g_aMissionOffers[$iOffer][$MISSION_STUDENT_COUNT]) & ", " & Int($g_aMissionOffers[$iOffer][$MISSION_PSY_UNLOCKED]) & ")")
        Local $iOfferId = Save_GetLastInsertId()
        $g_aMissionOffers[$iOffer][$MISSION_ID] = $iOfferId
        Save_Exec("INSERT INTO mission_offer_objectives (offer_id, min_grade, required_student_count) VALUES (" & _
                Int($iOfferId) & ", " & Int($g_aMissionOffers[$iOffer][$MISSION_OBJECTIVE_MIN_GRADE]) & ", " & Int($g_aMissionOffers[$iOffer][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT]) & ")")

        Local $iStudentCount = Int($g_aMissionOffers[$iOffer][$MISSION_STUDENT_COUNT])
        If $iStudentCount > UBound($g_aMissionOfferStudents, 2) Then $iStudentCount = UBound($g_aMissionOfferStudents, 2)
        For $iStudent = 0 To $iStudentCount - 1
            Save_Exec("INSERT INTO mission_offer_students (offer_id, student_index, first_name, character_id, base_grade) VALUES (" & _
                    Int($iOfferId) & ", " & Int($iStudent) & ", " & Save_Quote($g_aMissionOfferStudents[$iOffer][$iStudent][$MISSION_STUDENT_FIRST_NAME]) & ", " & _
                    Int($g_aMissionOfferStudents[$iOffer][$iStudent][$MISSION_STUDENT_CHARACTER_ID]) & ", " & Number($g_aMissionOfferStudents[$iOffer][$iStudent][$MISSION_STUDENT_BASE_GRADE]) & ")")
        Next
    Next
    Save_CommitTx()
    Mission_SetOffersDirty(False)
EndFunc

Func Save_ClearMissionOffers()
    Save_BeginTx()
    Save_Exec("DELETE FROM mission_offer_students")
    Save_Exec("DELETE FROM mission_offer_objectives")
    Save_Exec("DELETE FROM mission_offers")
    Save_CommitTx()
EndFunc

; Supprime de la base la mission en cours (lignes missions / mission_students /
; mission_objectives). Utilise au passage de grade (Grandes vacances) : une
; mission non terminee est effacee plutot que marquee « completed », pour ne pas
; compter dans le total des missions validees.
Func Save_DeleteActiveMission()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    Local $iMissionId = Int($g_tMission[$MISSION_ID])
    If $iMissionId <= 0 Then
        Return
    EndIf
    Save_BeginTx()
    Save_Exec("DELETE FROM mission_bonus_students WHERE mission_id = " & $iMissionId)
    Save_Exec("DELETE FROM mission_students WHERE mission_id = " & $iMissionId)
    Save_Exec("DELETE FROM mission_objectives WHERE mission_id = " & $iMissionId)
    Save_Exec("DELETE FROM missions WHERE id = " & $iMissionId)
    Save_CommitTx()
EndFunc

Func Save_AcceptMissionOffer($iOfferIndex)
    If Not Mission_AcceptOffer($iOfferIndex) Then
        Return False
    EndIf
    ; Accepter une mission ne debloque plus les caracteres de la classe (#761) :
    ; un caractere n'est "rencontre" que lorsqu'un eleve qui le porte est designe
    ; Chouchou, cf. Skills_HandleSelectFavorite.
    Save_SaveMissionState()
    Save_ClearMissionOffers()
    Return True
EndFunc

Func Save_PersistMissionStatusUpdate()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    Local $iMissionId = Int($g_tMission[$MISSION_ID])
    If $iMissionId <= 0 Then
        Return
    EndIf
    Save_Exec("UPDATE missions SET status = " & Save_Quote($g_tMission[$MISSION_STATUS]) & _
            ", current_round = " & Int($g_tMission[$MISSION_CURRENT_ROUND]) & _
            ", courses_elapsed = " & Int($g_tMission[$MISSION_COURSES_ELAPSED]) & _
            " WHERE id = " & Int($iMissionId))
EndFunc

; Ecriture ciblee du ramassage d'un objet en cours (US #781) : objet confisque
; (dans le blob du cours) et gain de points d'assistant, deblocages compris. Le
; ramassage ne doit pas dependre de la prochaine sauvegarde complete, qui
; n'intervient qu'au cours suivant ou a la fermeture du jeu — sinon le bilan
; reafficherait un objet dont les points n'auraient pas ete credites.
Func Save_PersistItemPickup()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    Save_Exec("UPDATE teacher SET class_object = " & Save_Quote(ClassroomObject_Serialize()) & _
            ", points = " & Int(AssistantUnlock_GetPoints()) & _
            ", unlocked_assistants = " & Save_Quote(AssistantUnlock_SerializeUnlocked()) & " WHERE slot = 1")
EndFunc

; Cadeau de Noel ouvert (issue #1271) : stock et points d'assistant gagnes,
; persistes tout de suite comme un objet ramasse (Save_PersistItemPickup).
Func Save_PersistXmasGifts()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    Save_Exec("UPDATE teacher SET xmas_gifts = " & Int(XmasGift_GetStock()) & _
            ", points = " & Int(AssistantUnlock_GetPoints()) & _
            ", unlocked_assistants = " & Save_Quote(AssistantUnlock_SerializeUnlocked()) & " WHERE slot = 1")
EndFunc

Func Save_PersistMissionEndCause()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    Save_BeginTx()
    Save_Exec("UPDATE teacher SET mission_end_cause = " & Int($g_tScene[$SCENE_PROF_MISSION_END_CAUSE]) & _
            ", mission_end_phase = " & Int($g_tScene[$SCENE_PROF_MISSION_END_PHASE]) & " WHERE slot = 1")

    Local $iMissionId = Int($g_tMission[$MISSION_ID])
    If $iMissionId > 0 Then
        Save_Exec("UPDATE missions SET courses_elapsed = " & Int($g_tMission[$MISSION_COURSES_ELAPSED]) & _
                ", defeated_course_cells = " & Save_Quote(Save_JoinIntList($g_aMissionDefeatedCourseCells)) & _
                ", consumed_sick_leave_cells = " & Save_Quote(Save_JoinIntList($g_aMissionConsumedSickLeaveCells)) & _
                ", sick_leave_trigger_cells = " & Save_Quote(Save_JoinIntList($g_aMissionSickLeaveTriggerCells)) & _
                " WHERE id = " & Int($iMissionId))
    EndIf
    Save_CommitTx()
EndFunc

Func Save_MissionExists($iMissionId)
    Local $aResult = 0, $iRows = 0, $iCols = 0
    Local $iRet = _SQLite_GetTable2d($g_hSaveDb, "SELECT id FROM missions WHERE id = " & Int($iMissionId), $aResult, $iRows, $iCols)
    If $iRet <> $SQLITE_OK Then
        Return False
    EndIf
    Return ($iRows > 0)
EndFunc

Func Save_GetLastInsertId()
    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT last_insert_rowid()", $hQuery) <> $SQLITE_OK Then
        Return -1
    EndIf
    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return -1
    EndIf
    Return Int(Number($aRow[0]))
EndFunc

Func Save_SaveTeacherState()
    Local $sSkillHand = Save_JoinIntList($g_aProfTurnSkills)
    Local $sCollectibles = Save_JoinIntList($g_aProfCollectibles)
    Local $sAssistantOffers = Save_JoinIntList($g_aStaffRoomAssistantSlots)
    Local $sCourseAssistantWatchedStudents = Save_JoinIntList($g_aCourseAssistantWatchedStudents)
    Local $sStudentsBeatenLastCourse = Save_JoinIntList($g_aStudentsBeatenLastCourse)
    Local $sUnlockedAssistants = AssistantUnlock_SerializeUnlocked()
    Local $iTurnElapsedToSave = $g_tScene[$SCENE_TURN_ELAPSED]
    If $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM Then
        If $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
            $iTurnElapsedToSave = $g_iSchoolTurnElapsedBeforeStaffRoom
        EndIf
    EndIf
    Progression_NormalizeTeacherState()
    Local $iStaffRoomTurnElapsedToSave = 0
    If $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM Then
        $iStaffRoomTurnElapsedToSave = Int($g_tScene[$SCENE_TURN_ELAPSED])
    EndIf
    Local $sSQL = "REPLACE INTO teacher (slot, level, grade, xp, money_spent, skill_count, hp, hp_max, drink_type, prof_glow_active, turn_elapsed, class_difficulty, prof_x, prof_y, item_heal, item_eponge, item_twinoide, skill_hand, collectibles, staff_room_deadline, assistant_offers, selected_assistant, course_assistant_active, course_assistant_row, course_assistant_tizoc_used, course_assistant_nuke_pending, course_assistant_watched_students, foreign_assistant_variant, foreign_assistant_hp, foreign_assistant_hp_max, budget, xp_earned_in_class, mission_end_cause, scene_active_type, staff_room_go_to_class_used, staff_room_turn_elapsed, mission_end_phase, home_decoration, home_decoration_colors, points, unlocked_assistants, selected_hat, students_beaten_last_course, class_object, raise_hand, student_turn, xmas_gifts) VALUES (" & _
            "1, " & Int($g_tScene[$SCENE_PROF_LEVEL]) & ", " & Int($g_tScene[$SCENE_PROF_GRADE]) & ", " & Int($g_tScene[$SCENE_PROF_XP]) & ", " & Int($g_tScene[$SCENE_PROF_MONEY_SPENT]) & ", " & Int($g_tScene[$SCENE_PROF_SKILL_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_HP]) & ", " & Int($g_tScene[$SCENE_PROF_HP_MAX]) & ", " & Int($g_tScene[$SCENE_PROF_DRINK_TYPE]) & ", " & Int($g_tScene[$SCENE_PROF_GLOW_ACTIVE] <> 0) & ", " & _
            Int($iTurnElapsedToSave) & ", " & Int(Scene_GetClassDifficulty()) & ", " & $g_tScene[$SCENE_PROF_X] & ", " & $g_tScene[$SCENE_PROF_Y] & ", " & _
            Int($g_tScene[$SCENE_PROF_DRINK_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_SPONGE_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_PILL_COUNT]) & ", " & Save_Quote($sSkillHand) & ", " & Save_Quote($sCollectibles) & ", " & Save_Quote($g_sStaffRoomDeadline) & ", " & Save_Quote($sAssistantOffers) & ", " & Int($g_iStaffRoomSelectedAssistant) & ", " & Int($g_iCourseAssistantActive) & ", " & Int($g_iCourseAssistantRow) & ", " & Int($g_bCourseAssistantTizocUsed <> 0) & ", " & Int($g_bCourseAssistantNukeBonusPending <> 0) & ", " & Save_Quote($sCourseAssistantWatchedStudents) & ", " & Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT]) & ", " & Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP]) & ", " & Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP_MAX]) & ", " & Int($g_tScene[$SCENE_PROF_BUDGET]) & ", " & Int($g_tScene[$SCENE_PROF_XP_EARNED_IN_CLASS]) & ", " & Int($g_tScene[$SCENE_PROF_MISSION_END_CAUSE]) & ", " & Int($g_tScene[$SCENE_ACTIVE_TYPE]) & ", " & Int($g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] <> 0) & ", " & $iStaffRoomTurnElapsedToSave & ", " & Int($g_tScene[$SCENE_PROF_MISSION_END_PHASE]) & ", " & Save_Quote(HomeDeco_Serialize()) & ", " & Save_Quote(HomeDeco_SerializeColors()) & ", " & Int(AssistantUnlock_GetPoints()) & ", " & Save_Quote($sUnlockedAssistants) & ", " & Save_Quote($g_sSelectedHat) & ", " & Save_Quote($sStudentsBeatenLastCourse) & ", " & Save_Quote(ClassroomObject_Serialize()) & ", " & Save_Quote(RaiseHand_Serialize()) & ", " & _
            Save_Quote(StudentTurn_Serialize()) & ", " & Int(XmasGift_GetStock()) & ")"
    Save_Exec($sSQL)
EndFunc

Func Save_NormalizeClassDifficulty($vDifficulty)
    Local $iDifficulty = Int(Number($vDifficulty))
    If $iDifficulty < 1 Then
        Return 1
    EndIf
    If $iDifficulty > 4 Then
        Return 4
    EndIf
    Return $iDifficulty
EndFunc

Func Save_SaveClassroomState()
    Save_BeginTx()
    Save_Exec("DELETE FROM classroom_tables")
    Save_Exec("DELETE FROM classroom_students")
    Save_Exec("DELETE FROM classroom_student_states")
    Save_Exec("DELETE FROM teacher_active_states")

    For $i = 0 To UBound($g_aTables) - 1
        Save_Exec("INSERT INTO classroom_tables (save_index, row_idx, col_idx, occupant) VALUES (" & _
                $i & ", " & Int($g_aTables[$i][$TABLE_ROW]) & ", " & Int($g_aTables[$i][$TABLE_COL]) & ", " & Int($g_aTables[$i][$TABLE_OCCUPANT]) & ")")
    Next

    For $i = 0 To UBound($g_aStudents) - 1
        Local $iBoredomToSave = Int($g_aStudents[$i][$STUDENT_BOREDOM])
        If Int($g_aStudents[$i][$STUDENT_HP]) <= 0 Then
            $iBoredomToSave = 0
        EndIf
        Save_Exec("INSERT INTO classroom_students (save_index, name, last_name, character_id, grade, hp, hp_max, boredom, boredom_max, row_idx, col_idx, seated, sprite_id, sex, head_id, bottom_id, hair_id, top_id, mouth_idle_id, eyes_id, bottom_tint, hair_tint, top_tint, grade_gained_in_class, base_hp, base_boredom, initiative, late_turns, excluded, toilet_turns, skin_tint, hostile, last_attack, attack_cooldown, iq, from_grade) VALUES (" & _
                $i & ", " & Save_Quote($g_aStudents[$i][$STUDENT_NAME]) & ", " & Save_Quote($g_aStudents[$i][$STUDENT_LAST_NAME]) & ", " & Int($g_aStudents[$i][$STUDENT_CHARACTER_ID]) & ", " & _
                Number($g_aStudents[$i][$STUDENT_GRADE]) & ", " & Int($g_aStudents[$i][$STUDENT_HP]) & ", " & Int($g_aStudents[$i][$STUDENT_HP_MAX]) & ", " & $iBoredomToSave & ", " & Int($g_aStudents[$i][$STUDENT_BOREDOM_MAX]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_ROW]) & ", " & Int($g_aStudents[$i][$STUDENT_COL]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_SEATED]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_SPRITE_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_SEX]) & ", " & Int($g_aStudents[$i][$STUDENT_HEAD_ID]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_BOTTOM_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_HAIR_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_TOP_ID]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_MOUTH_IDLE_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_EYES_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_BOTTOM_TINT]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_HAIR_TINT]) & ", " & Int($g_aStudents[$i][$STUDENT_TOP_TINT]) & ", " & Number($g_aStudents[$i][$STUDENT_GRADE_GAINED_IN_CLASS]) & ", " & Int($g_aStudents[$i][$STUDENT_BASE_HP]) & ", " & Int($g_aStudents[$i][$STUDENT_BASE_BOREDOM]) & ", " & Int($g_aStudents[$i][$STUDENT_INITIATIVE]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_LATE_TURNS]) & ", " & Int($g_aStudents[$i][$STUDENT_EXCLUDED]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_TOILET_TURNS]) & ", " & Int($g_aStudents[$i][$STUDENT_SKIN_TINT]) & ", " & _
                ($g_aStudents[$i][$STUDENT_HOSTILE] ? 1 : 0) & ", " & Int($g_aStudents[$i][$STUDENT_LAST_ATTACK]) & ", " & Int($g_aStudents[$i][$STUDENT_ATTACK_COOLDOWN]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_IQ]) & ", " & Number($g_aStudents[$i][$STUDENT_FROM_GRADE]) & ")")
    Next

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $sRemainingTurns = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING])
        Save_Exec("INSERT INTO classroom_student_states (student_index, etat_id, source_id, remaining_turns, stacks, flags, age) VALUES (" & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID]) & ", " & Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) & ", " & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_SOURCE_ID]) & ", " & $sRemainingTurns & ", " & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STACKS]) & ", " & Save_Quote($g_aStudentActiveStates[$i][$STATE_ACTIVE_FLAGS]) & ", " & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_AGE]) & ")")
    Next

    For $i = 0 To UBound($g_aTeacherActiveStates) - 1
        Local $sTeacherRemainingTurns = Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_REMAINING])
        Save_Exec("INSERT INTO teacher_active_states (etat_id, source_id, remaining_turns, stacks, flags) VALUES (" & _
                Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) & ", " & _
                Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_SOURCE_ID]) & ", " & $sTeacherRemainingTurns & ", " & _
                Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_STACKS]) & ", " & Save_Quote($g_aTeacherActiveStates[$i][$STATE_ACTIVE_FLAGS]) & ")")
    Next
    Save_CommitTx()
EndFunc

Func Save_Quote($vValue)
    Return "'" & StringReplace(String($vValue), "'", "''") & "'"
EndFunc

; Lit un reglage applicatif global (table app_settings). Retourne $sDefault si
; la cle est absente ou la base indisponible.
Func Save_GetSetting($sKey, $sDefault = "")
    If $g_hSaveDb = 0 Then
        Return $sDefault
    EndIf

    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT value FROM app_settings WHERE key = " & Save_Quote($sKey), $hQuery) <> $SQLITE_OK Then
        Return $sDefault
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return $sDefault
    EndIf
    Return $aRow[0]
EndFunc

; Ecrit (cree ou remplace) un reglage applicatif global.
Func Save_SetSetting($sKey, $sValue)
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    Save_Exec("INSERT OR REPLACE INTO app_settings (key, value) VALUES (" & _
            Save_Quote($sKey) & ", " & Save_Quote($sValue) & ")")
EndFunc

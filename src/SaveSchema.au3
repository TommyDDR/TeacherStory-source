#include-once
#include "SaveDb.au3"

; Tables de progression du joueur, dans la base attachee `save` (savegame.db,
; issue #1088). Seule base persistee : c'est elle, et elle seule, que les
; mises a jour du jeu devront faire evoluer. Toute table ecrite par le jeu
; pendant la partie se declare ici, prefixee `save.`.
Func Save_EnsureSchema()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.teacher (" & _
            "slot INTEGER PRIMARY KEY, " & _
            "xp INTEGER NOT NULL DEFAULT 0, " & _
            "level INTEGER NOT NULL, " & _
            "grade INTEGER NOT NULL DEFAULT 1, " & _
            "money_spent INTEGER NOT NULL DEFAULT 0, " & _
            "skill_count INTEGER NOT NULL, " & _
            "hp INTEGER NOT NULL, " & _
            "hp_max INTEGER NOT NULL, " & _
            "drink_type INTEGER NOT NULL DEFAULT 0, " & _
            "prof_glow_active INTEGER NOT NULL DEFAULT 0, " & _
            "turn_elapsed INTEGER NOT NULL, " & _
            "class_difficulty INTEGER NOT NULL DEFAULT 1, " & _
            "prof_x REAL NOT NULL, " & _
            "prof_y REAL NOT NULL, " & _
            "item_heal INTEGER NOT NULL, " & _
            "item_eponge INTEGER NOT NULL, " & _
            "item_twinoide INTEGER NOT NULL, " & _
            "skill_hand TEXT NOT NULL DEFAULT '-1,-1,-1,-1,-1', " & _
            "collectibles TEXT NOT NULL, " & _
            "staff_room_deadline TEXT NOT NULL DEFAULT '', " & _
            "assistant_offers TEXT NOT NULL DEFAULT '-1,-1', " & _
            "selected_assistant INTEGER NOT NULL DEFAULT -1, " & _
            "course_assistant_active INTEGER NOT NULL DEFAULT -1, " & _
            "course_assistant_row INTEGER NOT NULL DEFAULT -1, " & _
            "course_assistant_tizoc_used INTEGER NOT NULL DEFAULT 0, " & _
            "course_assistant_nuke_pending INTEGER NOT NULL DEFAULT 0, " & _
            "course_assistant_watched_students TEXT NOT NULL DEFAULT '', " & _
            "foreign_assistant_variant INTEGER NOT NULL DEFAULT -1, " & _
            "foreign_assistant_hp INTEGER NOT NULL DEFAULT 0, " & _
            "foreign_assistant_hp_max INTEGER NOT NULL DEFAULT 0, " & _
            "budget INTEGER NOT NULL DEFAULT 0, " & _
            "xp_earned_in_class INTEGER NOT NULL DEFAULT 0, " & _
            "mission_end_cause INTEGER NOT NULL DEFAULT 0, " & _
            "mission_end_phase INTEGER NOT NULL DEFAULT 0, " & _
            "scene_active_type INTEGER NOT NULL DEFAULT 0, " & _
            "staff_room_go_to_class_used INTEGER NOT NULL DEFAULT 0, " & _
            "staff_room_turn_elapsed INTEGER NOT NULL DEFAULT 0, " & _
            "home_decoration TEXT NOT NULL DEFAULT '', " & _
            "home_decoration_colors TEXT NOT NULL DEFAULT '', " & _
            "points INTEGER NOT NULL DEFAULT 0, " & _
            "selected_hat TEXT NOT NULL DEFAULT '', " & _
            "unlocked_assistants TEXT NOT NULL DEFAULT '', " & _
            "students_beaten_last_course TEXT NOT NULL DEFAULT '', " & _
            "class_object TEXT NOT NULL DEFAULT '', " & _
            "raise_hand TEXT NOT NULL DEFAULT '', " & _
            "student_turn TEXT NOT NULL DEFAULT '', " & _
            "xmas_gifts INTEGER NOT NULL DEFAULT 0)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.classroom_tables (" & _
            "save_index INTEGER PRIMARY KEY, " & _
            "row_idx INTEGER NOT NULL, " & _
            "col_idx INTEGER NOT NULL, " & _
            "occupant INTEGER NOT NULL)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.classroom_students (" & _
            "save_index INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "last_name TEXT NOT NULL DEFAULT '', " & _
            "character_id INTEGER NOT NULL, " & _
            "grade INTEGER NOT NULL DEFAULT 10, " & _
            "hp INTEGER NOT NULL, " & _
            "hp_max INTEGER NOT NULL, " & _
            "boredom INTEGER NOT NULL, " & _
            "boredom_max INTEGER NOT NULL, " & _
            "row_idx INTEGER NOT NULL, " & _
            "col_idx INTEGER NOT NULL, " & _
            "seated INTEGER NOT NULL, " & _
            "sprite_id INTEGER NOT NULL, " & _
            "sex INTEGER NOT NULL, " & _
            "head_id INTEGER NOT NULL, " & _
            "bottom_id INTEGER NOT NULL, " & _
            "hair_id INTEGER NOT NULL, " & _
            "top_id INTEGER NOT NULL, " & _
            "mouth_idle_id INTEGER NOT NULL, " & _
            "eyes_id INTEGER NOT NULL, " & _
            "bottom_tint INTEGER NOT NULL, " & _
            "hair_tint INTEGER NOT NULL, " & _
            "top_tint INTEGER NOT NULL, " & _
            "grade_gained_in_class REAL NOT NULL DEFAULT 0, " & _
            "base_hp INTEGER NOT NULL DEFAULT 0, " & _
            "base_boredom INTEGER NOT NULL DEFAULT 0, " & _
            "initiative INTEGER NOT NULL DEFAULT 20, " & _
            "late_turns INTEGER NOT NULL DEFAULT 0, " & _
            "excluded INTEGER NOT NULL DEFAULT 0, " & _
            "toilet_turns INTEGER NOT NULL DEFAULT 0, " & _
            "skin_tint INTEGER NOT NULL DEFAULT 0, " & _
            "hostile INTEGER NOT NULL DEFAULT 0, " & _
            "last_attack INTEGER NOT NULL DEFAULT -1, " & _
            "attack_cooldown INTEGER NOT NULL DEFAULT 0, " & _
            "iq INTEGER NOT NULL DEFAULT 0, " & _
            "from_grade REAL NOT NULL DEFAULT 0)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.classroom_student_states (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "student_index INTEGER NOT NULL, " & _
            "etat_id INTEGER NOT NULL, " & _
            "source_id INTEGER NOT NULL DEFAULT -1, " & _
            "remaining_turns INTEGER NOT NULL DEFAULT -1, " & _
            "stacks INTEGER NOT NULL DEFAULT 1, " & _
            "flags TEXT NOT NULL DEFAULT '', " & _
            "age INTEGER NOT NULL DEFAULT 0)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.teacher_active_states (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "etat_id INTEGER NOT NULL, " & _
            "source_id INTEGER NOT NULL DEFAULT -1, " & _
            "remaining_turns INTEGER NOT NULL DEFAULT -1, " & _
            "stacks INTEGER NOT NULL DEFAULT 1, " & _
            "flags TEXT NOT NULL DEFAULT '')")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.teacher_skill_choices (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "slot INTEGER NOT NULL, " & _
            "level INTEGER NOT NULL, " & _
            "skill_type TEXT NOT NULL, " & _
            "proposals TEXT NOT NULL, " & _
            "chosen_skill_id INTEGER NOT NULL DEFAULT -1, " & _
            "conserved_grade INTEGER NOT NULL DEFAULT 0, " & _
            "disabled INTEGER NOT NULL DEFAULT 0, " & _
            "FOREIGN KEY(slot) REFERENCES teacher(slot))")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.missions (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "class_level TEXT NOT NULL, " & _
            "class_letter TEXT NOT NULL, " & _
            "course_type INTEGER NOT NULL, " & _
            "xp_reward INTEGER NOT NULL, " & _
            "max_rounds INTEGER NOT NULL, " & _
            "difficulty INTEGER NOT NULL, " & _
            "status TEXT NOT NULL, " & _
            "current_round INTEGER NOT NULL DEFAULT 0, " & _
            "courses_elapsed INTEGER NOT NULL DEFAULT 0, " & _
            "defeated_course_cells TEXT NOT NULL DEFAULT '', " & _
            "consumed_sick_leave_cells TEXT NOT NULL DEFAULT '', " & _
            "sick_leave_trigger_cells TEXT NOT NULL DEFAULT '', " & _
            "perfect_course_cells TEXT NOT NULL DEFAULT '', " & _
            "created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, " & _
            "completed_at TEXT NOT NULL DEFAULT '')")
    _SQLite_Exec($g_hSaveDb, "CREATE UNIQUE INDEX IF NOT EXISTS save.idx_missions_one_active ON missions(status) WHERE status = 'active'")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.mission_objectives (" & _
            "mission_id INTEGER PRIMARY KEY, " & _
            "min_grade INTEGER NOT NULL, " & _
            "required_student_count INTEGER NOT NULL, " & _
            "FOREIGN KEY(mission_id) REFERENCES missions(id))")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.mission_students (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "mission_id INTEGER NOT NULL, " & _
            "student_index INTEGER NOT NULL, " & _
            "first_name TEXT NOT NULL, " & _
            "character_id INTEGER NOT NULL, " & _
            "base_grade REAL NOT NULL, " & _
            "FOREIGN KEY(mission_id) REFERENCES missions(id))")

    ; Eleves recus par la mission et leurs objectifs bonus (issue #1187).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.mission_bonus_students (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "mission_id INTEGER NOT NULL, " & _
            "slot INTEGER NOT NULL, " & _
            "student_index INTEGER NOT NULL, " & _
            "target_grade INTEGER NOT NULL, " & _
            "gift INTEGER NOT NULL DEFAULT -1, " & _
            "entry_pending INTEGER NOT NULL DEFAULT 0, " & _
            "status INTEGER NOT NULL DEFAULT 0, " & _
            "reward_budget INTEGER NOT NULL DEFAULT 0, " & _
            "reward_item_id INTEGER NOT NULL DEFAULT -1, " & _
            "FOREIGN KEY(mission_id) REFERENCES missions(id))")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.mission_offers (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "offer_index INTEGER NOT NULL, " & _
            "class_level TEXT NOT NULL, " & _
            "class_letter TEXT NOT NULL, " & _
            "course_type INTEGER NOT NULL, " & _
            "xp_reward INTEGER NOT NULL, " & _
            "max_rounds INTEGER NOT NULL, " & _
            "difficulty INTEGER NOT NULL, " & _
            "student_count INTEGER NOT NULL DEFAULT 0, " & _
            "psy_unlocked INTEGER NOT NULL DEFAULT 0, " & _
            "created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)")
    _SQLite_Exec($g_hSaveDb, "CREATE UNIQUE INDEX IF NOT EXISTS save.idx_mission_offers_offer_index ON mission_offers(offer_index)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.mission_offer_objectives (" & _
            "offer_id INTEGER PRIMARY KEY, " & _
            "min_grade INTEGER NOT NULL, " & _
            "required_student_count INTEGER NOT NULL, " & _
            "FOREIGN KEY(offer_id) REFERENCES mission_offers(id))")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.mission_offer_students (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "offer_id INTEGER NOT NULL, " & _
            "student_index INTEGER NOT NULL, " & _
            "first_name TEXT NOT NULL, " & _
            "character_id INTEGER NOT NULL, " & _
            "base_grade REAL NOT NULL, " & _
            "FOREIGN KEY(offer_id) REFERENCES mission_offers(id))")

    ; Skill de chouchou tire au sort par caractere sur le grade courant (US #822).
    ; Une ligne = un caractere dont le skill est connu ; l'absence de ligne vaut
    ; caractere inconnu (icone "new" au choix de mission, action masquee). Table
    ; videe au passage de grade (vacances scolaires).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.character_pet_draws (" & _
            "character_id INTEGER PRIMARY KEY, " & _
            "skill_id INTEGER NOT NULL)")

    ; Cooldowns de skills en cours (issue #936) : une ligne par skill dont le
    ; cooldown court encore, l'absence de ligne valant zero. Sans cette table, un
    ; skill joue juste avant l'arret du jeu redevenait disponible au relancement
    ; (l'action de chouchou notamment). Videe a chaque debut de cours.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.skill_cooldowns (" & _
            "skill_id INTEGER PRIMARY KEY, " & _
            "remaining INTEGER NOT NULL DEFAULT 0)")

    ; Objets de collection debloques par le joueur (US #745) : une ligne par
    ; objet ramasse en classe. Le catalogue de reference reste `collection_items`.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.collection_items_unlocked (" & _
            "item_id INTEGER PRIMARY KEY)")

    ; Bulles du tutoriel deja vues (issue #1204) : une ligne par cle de texte
    ; (« Tuto_Swap2 »), le `checks` de Tutorial.hx. Partie neuve = table vide.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.tutorial_seen (" & _
            "tuto_key TEXT PRIMARY KEY)")

    ; Chapeaux de Noel obtenus en cliquant sur l'etoile d'un sapin (issue #1268) :
    ; une ligne par cle de chapeau (reference `xmas_hats`). Definitif.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.hats_unlocked (" & _
            "chapeau TEXT PRIMARY KEY)")

    ; Classement (issue #1264). Scores du « professeur du mois » de la periode en
    ; cours : une ligne par professeur (0 = James, sinon id de `ranking_teachers`),
    ; avec ses titres gagnes, son dernier gain (affiche a cote du score) et son
    ; score final du mois precedent (tableau final, issue #1319).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.ranking_scores (" & _
            "teacher_id INTEGER PRIMARY KEY, " & _
            "score INTEGER NOT NULL DEFAULT 0, " & _
            "titles INTEGER NOT NULL DEFAULT 0, " & _
            "last_gain INTEGER NOT NULL DEFAULT 0, " & _
            "last_month_score INTEGER NOT NULL DEFAULT 0)")
    ; Une seule ligne (slot 1) : periodes closes, missions de la periode en cours,
    ; serie de missions finies dans les temps, dernier professeur du mois et prime
    ; du mois pas encore versee (versee a la fermeture du message, issue #1319).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.ranking_state (" & _
            "slot INTEGER PRIMARY KEY, " & _
            "period INTEGER NOT NULL DEFAULT 0, " & _
            "missions_in_period INTEGER NOT NULL DEFAULT 0, " & _
            "in_time_streak INTEGER NOT NULL DEFAULT 0, " & _
            "last_winner INTEGER NOT NULL DEFAULT -1, " & _
            "pending_reward INTEGER NOT NULL DEFAULT 0)")
    ; Records personnels : une ligne par record deja etabli ($RANKING_RECORD_*).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.records (" & _
            "record_key TEXT PRIMARY KEY, " & _
            "value REAL NOT NULL)")
    ; Tableau d'honneur : eleves notes a la validation d'une mission, elagues aux
    ; meilleurs et aux pires ($RANKING_HONOR_SIZE de chaque).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.honor_roll (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "mission_id INTEGER NOT NULL, " & _
            "first_name TEXT NOT NULL, " & _
            "last_name TEXT NOT NULL DEFAULT '', " & _
            "character_id INTEGER NOT NULL, " & _
            "class_name TEXT NOT NULL, " & _
            "grade REAL NOT NULL)")

    ; Forum de l'ecole (issue #1265). Fils generes a la validation d'une mission :
    ; modele (`forum_templates`), numero de la mission, valeurs resolues a la
    ; creation (ForumRules_SerializeParams) et etat lu / non lu.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.forum_threads (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "template_id INTEGER NOT NULL, " & _
            "mission_number INTEGER NOT NULL DEFAULT 0, " & _
            "params TEXT NOT NULL DEFAULT '', " & _
            "is_read INTEGER NOT NULL DEFAULT 0)")
    ; Astuces (`forum_tips`) deja lues.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.forum_tips_read (" & _
            "tip_id INTEGER PRIMARY KEY)")
    ; Evenements notes depuis la derniere mission validee (un par type), relus au
    ; chargement : le fil de la mission les tire a sa validation.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.forum_pending (" & _
            "event TEXT PRIMARY KEY, " & _
            "event_key TEXT NOT NULL DEFAULT '', " & _
            "params TEXT NOT NULL DEFAULT '')")

    ; Reglages applicatifs globaux (cle -> valeur), independants du slot de
    ; sauvegarde : volume musique / SFX, etc. (issue #323).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.app_settings (" & _
            "key TEXT PRIMARY KEY, " & _
            "value TEXT NOT NULL)")

    ; Signature du contenu de la sauvegarde (SaveIntegrity.au3, issue #1411) :
    ; une seule ligne, recalculee a chaque ecriture, seule table hors signature.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS save.integrity (" & _
            "slot INTEGER PRIMARY KEY CHECK (slot = 1), " & _
            "sig TEXT NOT NULL)")
EndFunc

; Donnees de reference (skills, personnages, objets, regles de progression...),
; semees a CHAQUE lancement dans la base principale en memoire (issue #1088) :
; elles suivent toujours le code, sans fichier a livrer ni a migrer. Le jeu ne
; les ecrit jamais ensuite -- une ecriture serait perdue au relancement (garde
; statique dans tests\test_save_databases.au3).
Func Save_EnsureBasicDatas()
    Save_EnsureCourseTypes()
    Save_EnsureItems()
    Save_EnsureCollectionItems()
    Save_EnsureCollectionItemParts()
    Save_EnsureValeurs()
    Save_EnsureXmasHats()
    Save_EnsureHomeCustom()
    Save_EnsureRankingTeachers()
    Save_EnsureForum()
    Save_EnsureAssistants()
    Save_EnsureAssistantUnlocks()
    Save_EnsureEtats()
    Save_EnsureEtatsEffets()
    Save_EnsureSkills()
    Save_EnsureCharacters()
    Save_EnsureCharacterPetSkills()
    Save_EnsureStudentAttacks()
    Save_EnsureEtatTurnRules()
    Save_EnsureEtatPoseRemoves()
    Save_EnsureCharacterAttacks()
    Save_EnsureStudentFirstNames()
    Save_EnsureStudentLastNames()
    Save_EnsureSkillAvailability()
    Save_EnsureSkillUnlocks()
    Save_EnsureSkillEffects()
    Save_EnsurePassiveSkills()
    Save_EnsureTeacherProgression()
    Save_EnsureMissionClassSizeRules()
    Save_EnsureMissionBaseGradeWeights()
EndFunc

; --- Traductions des donnees de reference (issue #1415) ----------------------
;
; Le seed ci-dessous est ecrit en francais, la langue de reference. Les colonnes
; de texte affichees au joueur sont traduisibles : lang/<locale>/data.txt donne
; leur texte sous la cle "table.id.colonne" (id = valeur de la colonne cle).
; Save_ApplyReferenceTranslations les pose apres le seed, et les repose a chaud
; quand le joueur change de langue : c'est un complement du seed, pas une
; ecriture du jeu (la garde statique de tests\test_save_databases.au3 ignore ce
; fichier pour la meme raison).
;
; Une entree par table : "table|colonne cle|colonne,colonne...". Les colonnes
; qui contiennent deja une cle i18n (home_custom.texte, etat_turn_rules.turn_word)
; ou un identifiant (code, asset, logic_key...) n'en font pas partie, ni
; course_types.name que le jeu n'affiche pas (CourseType_* dans ui.txt).
Global Const $SAVE_L10N_COLUMNS = _
        "items|id|name,desc,flavor;" & _
        "collection_items|id|name,desc;" & _
        "valeurs|id|metier,nom,titre,description;" & _
        "ranking_teachers|id|name,profile;" & _
        "assistants|roster_index|name,short_name,description;" & _
        "etats|id|name,desc;" & _
        "skills|id|name,desc;" & _
        "passive_skills|id|name,desc;" & _
        "characters|id|name,desc;" & _
        "student_attacks|id|name;" & _
        "prenoms|id|name;" & _
        "noms|id|name"

; Texte francais du seed, pris au premier appel : "table.id.colonne" -> texte.
; Les valeurs NULL du seed (objet sans phrase d'ambiance...) sont listees a part
; pour etre remises a NULL au retour au francais.
Global $g_mSaveL10nFrench[]
Global $g_mSaveL10nFrenchNull[]
; Texte actuellement en base, pour ne reecrire que ce qui change.
Global $g_mSaveL10nApplied[]
Global $g_bSaveL10nFrenchTaken = False

; Tables traduisibles : tableau de "table|colonne cle|colonnes".
Func Save_GetReferenceL10nTables()
    Return StringSplit($SAVE_L10N_COLUMNS, ";", 2)
EndFunc

; Pose sur la base de reference les textes de $mTranslations (Map
; "table.id.colonne" -> texte, cf. L10n_GetDataMap) ; toute entree absente de la
; Map reprend son texte francais du seed. Retourne le nombre de cellules
; reecrites, -1 si la base est indisponible.
Func Save_ApplyReferenceTranslations($mTranslations)
    If $g_hSaveDb = 0 Then Return -1
    If Not IsMap($mTranslations) Then
        Local $mNone[]
        $mTranslations = $mNone
    EndIf
    If Not $g_bSaveL10nFrenchTaken Then
        If Not __Save_TakeReferenceFrench() Then Return -1
    EndIf

    Local $bOwnTx = ($g_iSaveTxDepth = 0)
    If $bOwnTx Then _SQLite_Exec($g_hSaveDb, "BEGIN TRANSACTION;")

    ; Colonne cle de chaque table traduisible.
    Local $mKeyCol[]
    Local $aTables = Save_GetReferenceL10nTables()
    For $t = 0 To UBound($aTables) - 1
        Local $aDef = StringSplit($aTables[$t], "|", 2)
        $mKeyCol[$aDef[0]] = $aDef[1]
    Next

    Local $iWritten = 0
    Local $aCells = MapKeys($g_mSaveL10nFrench)
    For $i = 0 To UBound($aCells) - 1
        Local $sCell = $aCells[$i]
        Local $bNull = False
        Local $sText
        If MapExists($mTranslations, $sCell) Then
            $sText = $mTranslations[$sCell]
        Else
            $sText = $g_mSaveL10nFrench[$sCell]
            $bNull = MapExists($g_mSaveL10nFrenchNull, $sCell)
        EndIf
        Local $sState = ($bNull ? Chr(0) : $sText)
        If $g_mSaveL10nApplied[$sCell] == $sState Then ContinueLoop

        ; "table.id.colonne" : la table avant le premier point, la colonne
        ; apres le dernier, l'id entre les deux.
        Local $iFirstDot = StringInStr($sCell, ".")
        Local $iLastDot = StringInStr($sCell, ".", 0, -1)
        Local $sTable = StringLeft($sCell, $iFirstDot - 1)
        Local $sId = StringMid($sCell, $iFirstDot + 1, $iLastDot - $iFirstDot - 1)
        Local $sCol = StringMid($sCell, $iLastDot + 1)
        Local $sValueSql = ($bNull ? "NULL" : "'" & StringReplace($sText, "'", "''") & "'")
        If _SQLite_Exec($g_hSaveDb, "UPDATE " & $sTable & " SET " & $sCol & " = " & $sValueSql & _
                " WHERE " & $mKeyCol[$sTable] & " = " & Int($sId) & ";") = $SQLITE_OK Then
            $g_mSaveL10nApplied[$sCell] = $sState
            $iWritten += 1
        EndIf
    Next

    If $bOwnTx Then _SQLite_Exec($g_hSaveDb, "COMMIT;")
    Return $iWritten
EndFunc

; Texte francais d'une cellule traduisible ("table.id.colonne"), "" si inconnue.
; Sert aux outils (tools\dump_l10n_data.au3) et aux tests.
Func Save_GetReferenceFrenchText($sCell)
    If Not $g_bSaveL10nFrenchTaken Then __Save_TakeReferenceFrench()
    If MapExists($g_mSaveL10nFrench, $sCell) Then Return $g_mSaveL10nFrench[$sCell]
    Return ""
EndFunc

; Cellules traduisibles, dans l'ordre des tables puis des lignes du seed :
; tableau de "table.id.colonne". Les valeurs NULL ou vides du seed n'en font
; pas partie (rien a traduire).
Func Save_GetReferenceL10nCells()
    Local $aOut[0]
    If $g_hSaveDb = 0 Then Return $aOut
    ; Les NULL du seed sont connus par le releve du francais.
    If Not $g_bSaveL10nFrenchTaken Then __Save_TakeReferenceFrench()
    Local $aTables = Save_GetReferenceL10nTables()
    For $t = 0 To UBound($aTables) - 1
        Local $aDef = StringSplit($aTables[$t], "|", 2)
        Local $aCols = StringSplit($aDef[2], ",", 2)
        Local $aRes, $iRows, $iCols
        If _SQLite_GetTable2d($g_hSaveDb, "SELECT " & $aDef[1] & ", " & $aDef[2] & " FROM " & $aDef[0] & _
                " ORDER BY " & $aDef[1] & ";", $aRes, $iRows, $iCols) <> $SQLITE_OK Then ContinueLoop
        For $r = 1 To $iRows
            For $c = 0 To UBound($aCols) - 1
                Local $sCell = $aDef[0] & "." & Int($aRes[$r][0]) & "." & $aCols[$c]
                If MapExists($g_mSaveL10nFrenchNull, $sCell) Then ContinueLoop
                If $g_mSaveL10nFrench[$sCell] == "" Then ContinueLoop
                ReDim $aOut[UBound($aOut) + 1]
                $aOut[UBound($aOut) - 1] = $sCell
            Next
        Next
    Next
    Return $aOut
EndFunc

; Releve le texte francais semé des colonnes traduisibles (une fois par base).
Func __Save_TakeReferenceFrench()
    If $g_hSaveDb = 0 Then Return False
    Local $mFr[], $mNull[], $mApplied[]
    Local $aTables = Save_GetReferenceL10nTables()
    For $t = 0 To UBound($aTables) - 1
        Local $aDef = StringSplit($aTables[$t], "|", 2)
        Local $aCols = StringSplit($aDef[2], ",", 2)
        For $c = 0 To UBound($aCols) - 1
            Local $aRes, $iRows, $iCols
            If _SQLite_GetTable2d($g_hSaveDb, "SELECT " & $aDef[1] & ", " & $aCols[$c] & ", " & $aCols[$c] & _
                    " IS NULL FROM " & $aDef[0] & ";", $aRes, $iRows, $iCols) <> $SQLITE_OK Then Return False
            For $r = 1 To $iRows
                Local $sCell = $aDef[0] & "." & Int($aRes[$r][0]) & "." & $aCols[$c]
                $mFr[$sCell] = String($aRes[$r][1])
                If Int($aRes[$r][2]) = 1 Then
                    $mNull[$sCell] = True
                    $mApplied[$sCell] = Chr(0)
                Else
                    $mApplied[$sCell] = String($aRes[$r][1])
                EndIf
            Next
        Next
    Next
    $g_mSaveL10nFrench = $mFr
    $g_mSaveL10nFrenchNull = $mNull
    $g_mSaveL10nApplied = $mApplied
    $g_bSaveL10nFrenchTaken = True
    Return True
EndFunc

; A appeler quand la base de reference est recreee (nouvelle connexion) : le
; releve du francais et l'etat applique ne valent que pour une base.
Func Save_ResetReferenceTranslations()
    Local $mFr[], $mNull[], $mApplied[]
    $g_mSaveL10nFrench = $mFr
    $g_mSaveL10nFrenchNull = $mNull
    $g_mSaveL10nApplied = $mApplied
    $g_bSaveL10nFrenchTaken = False
EndFunc

Func Save_EnsureItems()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS items (" & _
            "id INTEGER PRIMARY KEY, " & _
            "hud_slot INTEGER NOT NULL, " & _
            "variant INTEGER NOT NULL DEFAULT 0, " & _
            "name TEXT NOT NULL, " & _
            "desc TEXT NOT NULL, " & _
            "flavor TEXT NULL, " & _
            "always_use INTEGER NOT NULL DEFAULT 0, " & _
            "frame INTEGER NOT NULL DEFAULT 0, " & _
            "heal_base INTEGER NOT NULL DEFAULT 0, " & _
            "pack_1 INTEGER NOT NULL DEFAULT 0, " & _
            "pack_2 INTEGER NOT NULL DEFAULT 0, " & _
            "cost_1 INTEGER NOT NULL DEFAULT 0, " & _
            "cost_2 INTEGER NOT NULL DEFAULT 0)")

    Local $aSql[6] = [ _
        "INSERT INTO items (id, hud_slot, variant, name, desc, flavor, always_use, frame, heal_base, pack_1, pack_2, cost_1, cost_2) VALUES (0, 0, 0, 'Verre de Batoit', 'Vous récupérez ::OBJHEAL:: points de self-control.', 'Un petit verre d''eau pétillante Batoit, ça fait du bien.', 1, 101, 15, 3, 10, 100, 250);", _
        "INSERT INTO items (id, hud_slot, variant, name, desc, flavor, always_use, frame, heal_base, pack_1, pack_2, cost_1, cost_2) VALUES (1, 0, 1, 'Bouteille de Batoit', 'Vous récupérez ::OBJHEAL:: points de self-control.', 'Une bouteille de Batoit, et ça repart !', 1, 102, 20, 3, 10, 100, 250);", _
        "INSERT INTO items (id, hud_slot, variant, name, desc, flavor, always_use, frame, heal_base, pack_1, pack_2, cost_1, cost_2) VALUES (2, 0, 2, 'Jerrican de Batoit', 'Vous récupérez ::OBJHEAL:: points de self-control.', 'Pour moi la Batoit, c''est cul sec !', 1, 103, 30, 3, 10, 100, 250);", _
        "INSERT INTO items (id, hud_slot, variant, name, desc, flavor, always_use, frame, heal_base, pack_1, pack_2, cost_1, cost_2) VALUES (3, 1, 0, 'Eponge', 'L''élève ciblé perd tous ses états critiques et négatifs, et 2 {boredom}', 'Toujours en pleine poire.', 0, 105, 0, 3, 10, 50, 120);", _
        "INSERT INTO items (id, hud_slot, variant, name, desc, flavor, always_use, frame, heal_base, pack_1, pack_2, cost_1, cost_2) VALUES (4, 2, 0, 'Twinoïde', '+2 {life} sur votre prochaine action de dégâts directs.', NULL, 0, 113, 0, 3, 10, 60, 150);", _
        "INSERT INTO items (id, hud_slot, variant, name, desc, flavor, always_use, frame, heal_base, pack_1, pack_2, cost_1, cost_2) VALUES (5, 2, 1, 'Twinoïde vitaminée', '+2 {life} sur votre prochaine action de dégâts directs, puis +1 {life} à la suivante.', NULL, 0, 113, 0, 3, 10, 60, 150);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion items")
EndFunc

; Objets de collection (issue #743) : catalogue de reference des objets
; confiscables en cours. `code` est le nom court unique utilise par le reste
; du jeu, `rarity` va de 0 (commun) a 5 (legendaire), et `event` vaut '',
; 'xmas' pour les objets lies a un evenement saisonnier, ou 'craft' pour un
; objet assemble (issue #1401) : jamais tire, il se debloque quand le joueur
; possede tous ses elements (table `collection_item_parts`).
Func Save_EnsureCollectionItems()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS collection_items (" & _
            "id INTEGER PRIMARY KEY, " & _
            "code TEXT NOT NULL UNIQUE, " & _
            "name TEXT NOT NULL, " & _
            "desc TEXT NOT NULL, " & _
            "rarity INTEGER NOT NULL DEFAULT 0, " & _
            "event TEXT NOT NULL DEFAULT '', " & _
            "asset TEXT NOT NULL DEFAULT '')")

    Local $aSql[214] = [ _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (1, 'dundee', 'Alligator Dundee', 'Alligator Dundee, une figurine en latex du jeu de récré Labrute.', 2, '', 'Dundee.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (2, 'ring', 'Anneau de la table du milieu', 'Un anneau en plastique doré. Il vient probablement de la table du milieu...', 3, '', 'Ring.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (3, 'boitier', 'Appareil photo', 'C''est un appareil photo P-Skool pour enfant.', 3, '', 'Boitier.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (4, 'jetabl', 'Appareil photo jetable', 'C''est un appareil photo jetable pour enfant.', 2, '', 'Jetable.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (5, 'arbal', 'Arbalète en papier', 'Une arbalète en papier... Le pire, c''est qu''elle fonctionne très bien.', 1, '', 'Arbalete.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (6, 'badgeno', 'Badge de la Nuit', 'Un badge sombre on dirait que les yeux et la bouche brillent dans le noir.', 3, '', 'Badgeno.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (7, 'badgeev', 'Badge Evolution', 'Un badge smiley avec trois yeux.', 2, '', 'Badgeev.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (8, 'badgeha', 'Badge Happy', 'Un badge smiley particulièrement heureux.', 2, '', 'Badgeha.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (9, 'badgepi', 'Badge pirate', 'Un badge smiley pirate borgne.', 1, '', 'Badgepi.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (10, 'badgero', 'Badge rose', 'Un badge rose,', 2, '', 'Badgero.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (11, 'badgeso', 'Badge Smiley Original', 'C''est la mode, les smileys. Ce sont des badges, mais un jour ils changeront de support et révolutionneront le monde de la communication.', 0, '', 'Badgeso.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (12, 'badgewa', 'Badge Watcher', 'Un badge smiley avec une petite éclaboussure de sang. Fausse, bien sûr !', 3, '', 'Badgewa.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (13, 'bball', 'Balle de baseball', 'Une balle de Baseball. Ça... ça peut faire mal. Vraiment mal.', 1, '', 'BaseBall.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (14, 'ball1', 'Balle de ping-pong blanche', 'Une balle de ping-pong blanche trois étoiles.', 0, '', 'WhitePong.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (15, 'ball2', 'Balle de ping-pong orange', 'Une balle de ping-pong orange trois étoiles.', 0, '', 'OrangePong.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (16, 'tennis', 'Balle de tennis', 'Une balle de tennis. Ça vous rappelle que vous avez un match ce week-end à Roland Garros.', 0, '', 'TennisBall.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (17, 'bReb', 'Balle rebondissante', 'Une balle rebondissante. Elle n''était pas facile à attraper !', 1, '', 'ReBall.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (18, 'bReb2', 'Balle rebondissante géante', 'Une grosse balle rebondissante. C''est très tentant de la balancer très fort contre le mur.', 1, '', 'BigReBall.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (19, 'mars', 'Barre chocolatée Janvier', 'Un Janvier, et ça repart !', 0, '', 'Mars.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (20, 'uhu', 'Baton de colle OUHOU', 'De la colle. Tout le monde en a de la comme ça.', 2, '', 'Uhu.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (21, 'billAl', 'Bille abeille', 'C''est une bille abeille.', 2, '', 'BillAl.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (22, 'billAb', 'Bille araignée bleue', 'C''est une bille araignée bleue.', 2, '', 'BillAb.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (23, 'billAo', 'Bille araignée orange', 'C''est une bille araignée orange.', 2, '', 'BillAo.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (24, 'billAv', 'Bille araignée verte', 'C''est une bille araignée verte', 2, '', 'BillAv.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (25, 'billM', 'Bille météorite', 'C''est une bille météorite du plus bel effet !', 2, '', 'BillM.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (26, 'billOr', 'Bille orque', 'C''est une bille orque.', 2, '', 'BillOr.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (27, 'billP', 'Bille pétrole', 'C''est une bille pétrole.', 2, '', 'BillP.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (28, 'BillT', 'Bille tortue', 'C''est une bille tortue.', 2, '', 'BillT.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (29, 'kissmB', 'Blague Kissmar', 'Petite devinette : Tu connais l''histoire de la feuille de papier ? - Non. - Elle déchire !', 2, '', 'KissmB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (30, 'kissmJ', 'Blague Kissmar', 'Attention, blague jaune : Où les super héros vont-ils faire leurs courses ? Au super-marché !', 2, '', 'KissmJ.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (31, 'kissmN', 'Blague Kissmar', 'Julien a une bonne idée pour sécher l''école : - Allô, c''est la maîtresse? Je vous téléphone pour vous dire que Julien est malade. - Et qui est à l''appareil ? - C''est mon papa !... On me l''a fait 7 fois cette semaine, celle-là... Et c''était pas censé être des blagues.', 2, '', 'KissmN.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (32, 'kissmR', 'Blague Kissmar', 'Houla, blague rouge... Attention, c''est du lourd : Comment s''appelle la femelle du hamster ? Amsterdam (hamster-dame)', 2, '', 'KissmR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (33, 'blueP', 'Blueprint de Gort – Mark I', 'On dirait le plan industriel d''un robot humanoïde nommé Gort. Il est signé ""Kevin Norray"", et ""ideée de chariotte"" a été rajouté au crayon.', 2, '', 'BluePrint.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (34, 'crist', 'Boule de Cristal', 'Une boule de cristal... en plastique. Probablement pour essayer de deviner la note de leur prochain devoir.', 4, '', 'Cristal.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (35, 'knife', 'Bowie', 'Un couteau australien... Il y a de quoi tuer un crocodile marin.', 3, '', 'Knife.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (36, 'gortBD', 'Bras droit de Gort', 'Le bras droit d''un robot. On dirait qu''il peut s''enclencher dans une autre partie.', 5, '', 'GortBD.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (37, 'gortBG', 'Bras gauche de Gort', 'C''est le bras gauche d''un robot.', 5, '', 'GortBG.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (38, 'gortBG2', 'Bras gauche Mark II', 'Le bouclier de Capitaine Etats-Unis a été fixé sur l''avant bras. Ce n''est qu''une boucle de ceinture, mais l''effet est réussi.', 2, '', 'GortBG2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (39, 'brutor', 'Brutor le Cruel', 'C''est une figurine Labrute en latex. Celle-ci représente Brutor Le Cruel.', 2, '', 'Brutor.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (40, 'capB', 'Capuchon bleu', 'Beurk, un capuchon tout mordillé... Celui-ci est bleu.', 0, '', 'CapuchonB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (41, 'capN', 'Capuchon noir', 'C''est un capuchon de stylo noir.', 0, '', 'CapuchonN.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (42, 'capR', 'Capuchon rouge', 'Un capuchon tout mordillé... Celui-ci est rouge, et... Ho ! Il reste même un peu de salive dedans !', 0, '', 'CapuchonR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (43, 'capV', 'Capuchon vert', 'C''est un capuchon de stylo vert.', 0, '', 'CapuchonV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (44, 'nba', 'Cartes de basket', 'La collection complète des logos des clubs de basket américains ! Quelle chance !', 0, '', 'Nba.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (45, 'raider', 'Catacomb Raider 2', 'La suite des aventures de la célèbre Lara Drift. Cette fois, l''histoire commence à Venise et se termine en Chine, en passant par les fonds marins. Le jeu tient sur une belle paire de CD.', 2, '', 'Raider.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (46, 'catG', 'Catgirl', 'Une autre figurine Labrute officielle. Elle ne tient pas debout,,, En fait c''est pire : elle tient debout, mais seulement quelques secondes. C''est énervant !', 2, '', 'CatGirl.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (47, 'chuck', 'Chuck Maurice', 'C''est la figurine de Chuck Maurice du jeu Labrute. Presque aussi puissant que le vrai.', 5, '', 'Maurice.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (48, 'chuF', 'Chupi Chupa à la fraise', 'Une sucette à la fraise.', 1, '', 'ChupF.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (49, 'chuP', 'Chupi Chupa à la pomme', 'Une sucette à la pomme. C''est bon la pomme. Mais pourquoi est-elle gelée ?', 1, '', 'ChupP.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (50, 'chuO', 'Chupi Chupa à l''orange', 'Une sucette à l''orange. Un classique.', 0, '', 'ChupO.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (51, 'chuC', 'Chupi Chupa au chocolat', 'Une sucette au chocolat. Plutôt étrange comme parfum pour une sucette.', 2, '', 'ChupC.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (52, 'chuCo', 'Chupi Chupa au coca', 'Une sucette au coca, c''est toujours celle-là qu''on veut. Celle-ci est glacée. Etrange...', 3, '', 'ChupCo.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (53, 'uhuM', 'colle OUHOU Magik', 'La version ""Magik"" du célèbre baton de colle. Il y a un colorant pour voir où on applique la colle. On dirait du rouge à lèvres... Ca pourrait être un bon piège pour les bavardes. Il suffirait juste de changer l''étiquette.', 2, '', 'UhuM.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (54, 'compa', 'Compas', 'Un compas doré. Certains n''ont pas de problème de budget on dirait...', 3, '', 'Compas.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (55, 'gortC', 'Corps de Gort', 'On dirait le tronc d''un robot. Il manque les bras, les jambes, et la tête.', 4, '', 'GortCorps.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (56, 'gortCorps2', 'Corps Mark II', 'L''écusson des Transformateurs a été fixé sur le plastron du robot. Il représente l''alliance entre les entités robotiques autonomes et les humains dans leur combat pour la Justice et la Liberté.', 2, '', 'GortCorps2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (57, 'dent2', 'Dentier du Doyen', 'Mais comment ont-ils réussi à avoir ça ?... Il y a encore un grain de riz collé dessus.', 2, '', 'Dent2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (58, 'dents', 'Dents de vampire', 'Un dentier de vampire. Un grain de riz y est coincé, sûrement de la cantine.', 1, '', 'Dentier.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (59, 'euler', 'Disque D''Euler', 'La composition de ce disque lui permet de tourner comme une pièce pendant trois minutes. Il s''arrête à cause du frottement sur le socle. Il produit un son bizarre à la fin, c''est flippant.', 4, '', 'Euler.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (60, 'dollPVT', 'Dolly Pocket Forêt Enchantée', 'Quand on ouvre cette boîte, les arbres se déplient. Attention de ne pas faire tomber les minuscules personnages à l''intérieur.', 2, '', 'DollyPVT.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (61, 'dollPM', 'Dolly Pocket Pop Star', 'Un jouet pour fille. On dirait la scène d''une émission télévisée de nouvelles stars, en tout petit.', 2, '', 'DollyPM.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (62, 'dollP1', 'Dolly Pocket Salon de Coiffure', 'C''est comme une boîte avec un petit monde à l''intérieur. Il y a aussi de minuscules figurines. Ca a l''air fragile.', 2, '', 'DollyP1.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (63, 'dgun', 'Double pistolets à eau', 'Deux pistolets à eau pour le prix d''un ! Ca sera utile dans quelques années, quand Hordes sera sorti.', 1, '', 'DoubleWgun.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (64, 'elast', 'Elastique', 'Un élastique. Il a fait mal celui-là... Ça pique encore.', 0, '', 'Elastique.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (65, 'enjo', 'Enjoliveur', 'Un enjoliveur de voiture. Probablement trouvé sur le bord du trottoir.', 5, '', 'Enjo.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (66, 'equer', 'Equerre', 'Une équerre en or. Il me semble qu''il y a un compas qui va avec.', 3, '', 'Equerre.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (67, 'fifi', 'Fifi Brin de Titane', 'Une figurine Labrute en latex. Elle en a pris des gnons, celle-là.', 2, '', 'FifiT.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (68, 'Flash', 'Flash', 'C''est un flash pour appareil photo P-Skool.', 4, '', 'Flash.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (69, 'fourc', 'Fourchette', 'Une fourchette en inox... N''importe quoi.', 1, '', 'Fourchette.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (70, 'gameb', 'Gameboite', 'C''est une Gameboite, la toute nouvelle console portable. Elle n''a plus de pile...', 0, '', 'Gameboite.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (71, 'gamji', 'Gamjir', 'C''est une console portable, la célèbre Gamjir ! Elle est noire, mais la couleur est à l''intérieur.', 3, '', 'Gamjir.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (72, 'epee2', 'Garde d''épée', 'Une garde d''épée. Il y a un oeil de saumon collé qui a été peint en rouge... Pouah, ça pue !', 3, '', 'EpeeGarde.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (73, 'psyco', 'gigot mette', 'Si mes souvenirs sont exacts, ceci est sensé représenter un gigomètre, un appareil d''analyse spectrale. Celui-ci a été construit avec une moitié de valise de secours, des boites d''allumettes, et des puces.', 2, '', 'Psyco.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (74, 'gren1', 'Grenouille en papier', 'Une petite grenouille en papier. Elle saute pour de vrai quand on appuie à l''arrière et qu''on relâche.', 0, '', 'Grenouille1.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (75, 'gren3', 'Grenouille en papier millimétré', 'Une petite grenouille en papier. Celle-ci est faite avec du papier millimétré... Bah, c''est de la géométrie en 3D, après tout.', 2, '', 'Grenouille3.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (76, 'gren2', 'Grenouille en papier quadrillé', 'Une petite grenouille en papier. Celle-ci est faite avec du papier quadrillé, probablement d''un bloc-notes.', 1, '', 'Grenouille2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (77, 'gren4', 'Grenouille turbo', 'Une petite grenouille faite avec du transparent de rétro-projecteur. Cette matière plastifiée très rigide lui permet de faire des bonds de plusieurs mètres. Impressionnant !', 3, '', 'Grenouille4.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (78, 'grobra', 'Grobra', 'Venu du nulle part c''est Grooobra ! Plus vif que le serpent c''est Grooobra ! Personne ne l''aperçoit c''est Grooobra ! Mais il est toujours là, c''est Grobra...', 5, '', 'Grobra.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (79, 'gyro', 'Gyroscope', 'Si on le lance, il tournera pendant des heures sans tenir compte de la gravité ou de la rotation de la planète.', 4, '', 'Gyro.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (80, 'assas', 'Insigne Assassin''s Craie', 'C''est un arrache-agrafes... On dirait l''insigne d''une célèbre société secrète.', 3, '', 'Assassin.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (81, 'jamb', 'Jambe de Bonaparte', 'C''est la jambe du squelette de la salle d''histoire-géo.', 3, '', 'Jamb.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (82, 'gortJD', 'Jambe droite de Gort', 'C''est une jambe de robot. La droite.', 4, '', 'GortJD.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (83, 'gortJG', 'Jambe gauche de Gort', 'C''est la jambe gauche d''un robot.', 4, '', 'GortJG.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (84, 'kazou', 'Kazou Boy', 'Une figurine Labrute en latex. Le personnage est sensé taper avec un kazou géant.', 2, '', 'Kazou.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (85, 'lancP', 'Lance-pierres', 'Un lance-pierres qui lance des pierres.', 0, '', 'LancePierre.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (86, 'arbi', 'L''Arbitre', 'L''Arbitre du jeu Labrute en figurine de latex. Il ne s''est jamais battu, mais c''est lui qui a dû se prendre le plus de coups.', 2, '', 'Arbitre.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (87, 'laseB', 'Laser pointeur bleu', 'Un laser pointeur bleu. On dirait presque un sabre laser, la classe.', 2, '', 'LaserB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (88, 'laseO', 'Laser pointeur orange', 'Un laser pointeur orange. C''est une longueur d''onde plutôt rare pour un laser.', 3, '', 'LaserO.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (89, 'laseR', 'Laser pointeur rouge', 'Un laser pointeur rouge. On peut changer l''embout. Celui-ci projette ""SOS"".', 1, '', 'LaserR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (90, 'laseV', 'Laser pointeur vert', 'Un laser pointeur vert. Avec un peu de poussière de craie, on voit très bien le faisceau.', 2, '', 'LaserV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (91, 'licorn', 'Licorne gonflable', 'C''est un ballon de plage gonflable en forme de licorne.', 1, '', 'Licorne.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (92, 'lukeL', 'Luke Logan', 'C''est une figurine articulée de Luke Logan, une superstar du catch.', 4, '', 'LukeL.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (93, 'macht', 'Machette anti-zombies', 'Un anti-zombies sous forme de machette pour application locale.', 2, '', 'Machette.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (94, 'glubl', 'Main collante bleue', 'Une main gluante bleue. Il y a des miettes collées dessus, c''est vaiment dégueu...', 0, '', 'Glubl.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (95, 'gluja', 'Main collante jaune', 'Une main collante jaune toute crasseuse... mais qui a envie de confisquer ça ?', 1, '', 'Gluja.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (96, 'gluro', 'Main collante rose', 'Une main collante rose. Enfin, rose-gris-jaune-poussière plutôt.', 2, '', 'Gluro.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (97, 'gluve', 'Main collante verte', 'Une main collante verte qu''on claque contre le mur. Ou contre ses voisins...', 1, '', 'Gluve.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (98, 'pony2', 'Maman poney', 'Un poney rose avec une crinière mauve.', 0, '', 'Poney2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (99, 'marto', 'Marteau', 'Un marteau. N''importe quoi... Au moins, celui-ci ne me cassera plus la tête.', 1, '', 'Marteau.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (100, 'maxi', 'Maximan', 'Un petit gladiateur en latex du jeu Labrute.', 5, '', 'Maxi.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (101, 'mkbaL', 'Merkaba Pierre de Lune', 'C''est une Merkaba en Pierre de Lune. Une roche spirituelle taillée en forme de deux tétraèdres imbriqués l''un dans l''autre. Mais où ont-ils trouvé ça ?', 4, '', 'MkbaL.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (102, 'mister', 'Mister V', 'La figurine de Mister V, un combattant de Labrute très puissant en fin de partie. C''est vraiment... la dernière chance, au dernier moment !', 5, '', 'Mister.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (103, 'kalas', 'Mitraillette en papier', 'Une mitraillette à l''échelle 1/1, faite entièrement en papier... Il y a presque de quoi être fier.', 3, '', 'Kalash.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (104, 'moonp', 'Moon Patrouille', 'La disquette 5 pouces 1/4 d''un super jeu vidéo ! On controle un véhicule sur un terrain accidenté en tirant des projectiles devant pour detruire les obstacles, et en haut pour tuer les ennemis.', 2, '', 'Moonp.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (105, 'epee3', 'Morceau de lame', 'On dirait une lame en plastique. Il est écrit ""La lame s''allume en"". La suite doit être sur un autre morceau. C''est étrange, on dirait qu''elle sent le poisson...', 2, '', 'EpeeLame1.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (106, 'epee4', 'Morceau de lame', 'Un morceau de lame en plastique. Il est écrit ""vert quand un"". Le reste doit être sur d''autres morceaux.', 2, '', 'EpeeLame2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (107, 'epee5', 'Morceau de lame', 'Un morceau de lame en plastique. Il est écrit ""prof est proche."". Le début doit être sur un autre morceau.', 2, '', 'EpeeLame3.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (108, 'mototr', 'Moto Tracer', 'Un des meilleurs jeu de moto avec Hang Off et Motocross Sadness.', 1, '', 'Mototr.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (109, 'turbo', 'Motus Turbo Challenge 2', 'Un jeu de course qui ressemble beaucoup à Outfun. La musique est composée par le célèbre Barry Leitch. Do not copy this game !', 1, '', 'Turbo.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (110, 'pablo', 'Mysterious Pablo', 'Un jouet représentant Mysterious Pablo, une superstar du catch. Il a été champion en 1986. Mystérieusement, bien sûr.', 4, '', 'Pablo.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (111, 'objec', 'Objectif', 'Un objectif renforcé de caoutchouc pour pouvoir être manipulé en toute sécurité.', 3, '', 'Objectif.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (112, 'billO3', 'Oeil de chat blanc', 'C''est une bille oeil de chat blanc.', 2, '', 'BillO3.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (113, 'billO1', 'Oeil de chat bleu', 'C''est une bille oeil de chat bleu.', 2, '', 'BillO1.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (114, 'billO2', 'Oeil de chat jaune', 'C''est une bille oeil de chat jaune, Il y a de l''orange aussi.', 2, '', 'BillO2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (115, 'dollar', 'One Dollar Man', 'Une figurine articulée d''une superstar du catch. Lui, c''est One Dollar Man. Un sacré frimeur celui-là.', 4, '', 'Dollar.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (116, 'pad', 'P.A.D.', 'Planet After Death, un jeu de course futuriste sur une planète du futur détruite par un virus du futur.', 0, '', 'Pad.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (117, 'packP', 'pac a poltron', 'Des bouteilles de lait, un tuyau d''arrosage, et un vinyle scotchés ensemble. Il est écrit dessus ""pac a poltron"". Ca doit sûrement être un ""pack à protons"".', 2, '', 'PackP.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (118, 'kurli', 'Paquet de Kurli', 'Un paquet de Kurli coupable de beaucoup de bruit. Il est vide... dommage...', 1, '', 'Kurli.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (119, 'pke', 'pécaheu', 'Deux crayons plantés dans une boite d''allumettes scotchée sur une truelle. Sans doute une réplique d''un PKE.', 2, '', 'Pke.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (120, 'ectog', 'pécto lunnettes', '""Ecto lunettes"" sans doute... Des rouleaux de papier WC scotchés sur des lunettes noires en plastique.', 2, '', 'Ectog.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (121, 'mouta', 'Peluche Chevalier Moutarde', 'C''est le Chevalier Moutarde de Swapou 2 en peluche.', 4, '', 'Mouta.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (122, 'cerbere', 'Peluche de Cerbère le poney', 'La peluche de Cerbère le Poney. C''était risqué de confisquer ça à une gamine...', 5, '', 'Cerbere.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (123, 'sheep', 'Peluche de mouton', 'Une peluche de mouton. On dirait qu''elle vient de Majority. Il y a un nom écrit au feutre sur l''étiquette : ""Silvertiger"".', 4, '', 'Sheep.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (124, 'gomo', 'Peluche Gomola', 'Une grosse mouche bleue en peluche. Pardon, pas une mouche, une tzongre.', 4, '', 'Gomo.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (125, 'igor', 'Peluche Igor', 'La peluche d''Igor, le héros des Cavernes de Hammerfest. Drôle de nom pour un bonhomme de neige.', 4, '', 'Igor.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (126, 'lapin', 'Peluche lapin bleu', 'Un lapin bleu. Vous aviez le même autrefois.', 2, '', 'Rabbit.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (127, 'piou', 'Peluche Pioupiou', 'Une peluche Pioupiou, fabriquée en France. C''est bon pour l''économie ça !', 1, '', 'Piou.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (128, 'rototo', 'Peluche Rototo', 'Une peluche représentant une étrange créature...', 1, '', 'Rototo.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (129, 'pend', 'Pendule', 'Un pendule artisanal fabriqué avec un bout de verre, une ficelle, et un boulon. Ca leur serait utile pour retrouver leurs objets perdus. Dommage qu''ils l''aient perdu aussi.', 4, '', 'pend.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (130, 'pony4', 'Petit poney', 'C''est un petit poney rose pâle avec une crinière verte bleutée.', 0, '', 'Poney4.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (131, 'pony1', 'Petit poney licorne', 'Un petit poney bleu. Celui-ci possède une corne frontale, probablement pour éventrer ses ennemis. Quelle violence...', 2, '', 'Poney1.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (132, 'trap', 'piaige a feNthome', 'Une poignée de casserole fixée sur une boite de chaussures. Mmm... Vu l''orthographe et l''ingéniosité, je crois savoir qui a fabriqué ça.', 1, '', 'Trap.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (133, 'diamB', 'Pierre précieuse', 'C''est un faux diamant en plastique. Vu son indice de réfraction de 1.491, c''est de l''acrylique sans aucun doute.', 0, '', 'DiamB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (134, 'diamJ', 'Pierre précieuse jaune', 'Une topaze impériale ! Sa double réfraction et ses index réfringents confirment son authenticité.', 3, '', 'DiamJ.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (135, 'diamR', 'Pierre précieuse rouge', 'C''est un faux rubis en plastique. Son reflet à la lumière du soleil ne correspond pas, ça crève les yeux.', 1, '', 'DiamR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (136, 'diamV', 'Pierre précieuse verte', 'C''est une grossière imitation d''émeraude en plastique... C''est gravé ""Made in Taiwan"".', 1, '', 'DiamV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (137, 'diamM', 'Pierre précieuse violette', 'Une fausse améthyste en acrylique... Ca n''a aucune valeur.', 0, '', 'DiamM.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (138, 'wgun', 'Pistolet à eau', 'Un pistolet à eau. Comme tous les pistolets à eau, il fuit... Evidemment...', 0, '', 'WaterGun.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (139, 'gort', 'Plan de Gort', 'On dirait le plan d''un robot humanoide... Il est signé ""chariottte"". Pas de doute, c''est bien à elle.', 1, '', 'Gort.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (140, 'epee1', 'Poignée d''épée', 'Un morceau d''épée. C''est la poignée, il faut récupérer les autres bouts.', 3, '', 'EpeeManche.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (141, 'epee6', 'Pointe de lame', 'Une pointe de lame en plastique. Heureusement, elle est complètement inoffensive. Il doit y avoir le reste quelque part.', 2, '', 'EpeePointe.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (142, 'pomme', 'Pomme', 'Une pomme. Mordez une fois dedans pour la ""norriser"", elle aura bien plus de valeur !', 0, '', 'Apple.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (143, 'pony3', 'Poney pégase', 'Un petit poney jaune. Il possède des ailes, ça doit lui permettre de voler... Voyons ça.', 3, '', 'Poney3.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (144, 'pdc', 'Pot de colle', 'Le fameux pot de colle qu''il faut étaler avec la palette. Ils sont tous dingues de l''odeur... snif... C''est vrai que ça sent bon... snnnnnnnif !!!', 2, '', 'Pdc.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (145, 'pogs', 'Pozg', 'Des Pozg authentiques à l''effigie de Frutiparc. Kaluga, Swapou... Il y a même les logos de Burning Kiwi !', 0, '', 'Pogs.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (146, 'prehista', 'Prehista', 'Une figurine Labrute en latex. On dirait une fille préhistorique avec des cheveux roses, des tongues en bois, et un os... Ils font vraiment n''importe quoi les designers...', 2, '', 'Prehista.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (147, 'puceN', 'Puce noire démoniaque', 'La puce noire démoniaque ! Ce n''est pas trop tôt. Depuis le temps que vous rêviez de mettre la main dessus...', 3, '', 'PuceN.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (148, 'puceR', 'Puce rose', 'Une puce rose... Heureusement, celle-ci est hors d''état de nuire.', 0, '', 'PuceR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (149, 'puceV', 'Puce verte', 'Une de ces satanées puces... Au moins, celle-ci ne vous embêtera plus.', 0, '', 'PuceV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (150, 'smolB', 'Schmoll bleu', 'C''est un Schmoll bleu malpoli qui tire la langue.', 0, '', 'SchmollB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (151, 'schC', 'Schmoll cyan', 'Un nouveau Schmoll, il doit faire partie d''une nouvelle collection. Il est vraiment très cyan celui là.', 2, '', 'SchmollC.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (152, 'smolJ', 'Schmoll jaune', 'Quel beau sourire...', 2, '', 'SchmollJ.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (153, 'smolO', 'Schmoll orange', 'Un Schmoll orange. Il a l''air complètement débile.', 2, '', 'SchmollO.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (154, 'schF1', 'Schmoll phosphorescent', 'C''est le Schmoll vert version fluorescent.', 4, '', 'SchmollF1.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (155, 'schF2', 'Schmoll phosphorescent', 'Le Schmoll jaune version qui brille dans le noir.', 4, '', 'SchmollF2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (156, 'schF3', 'Schmoll phosphorescent', 'Un Schmoll phosphorescent, il brille dans le noir. Ils m''en ont fait voir de toutes les couleurs ces trucs là...', 4, '', 'SchmollF3.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (157, 'schF4', 'Schmoll phosphorescent', 'C''est le Schmoll orange débile, on le reconnait bien.', 4, '', 'SchmollF4.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (158, 'schF5', 'Schmoll phosphorescent', 'C''est le Schmoll rose. Sauf qu''il n''est pas rose et qu''il brille dans le noir.', 4, '', 'SchmollF5.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (159, 'schF6', 'Schmoll phosphorescent', 'Un Schmoll lumineux. Beurk, on dirait qu''il a truc sur la tête...', 4, '', 'SchmollF6.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (160, 'schF7', 'Schmoll phosphorescent', 'C''est la version fluo du Schmoll pourpre mystérieux qui ressemble à une tentacule. Mais où est-ce que je l''ai déjà vu ce truc ?', 4, '', 'SchmollF7.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (161, 'schF8', 'Schmoll phosphorescent', '... Il a un vraie tête d''illuminé celui-là.', 4, '', 'SchmollF8.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (162, 'schF9', 'Schmoll phosphorescent', 'Ce Schmoll est beaucoup moins cyan que son homologue coloré.', 4, '', 'SchmollF9.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (163, 'schP', 'Schmoll pourpre', 'Ce Schmoll me fait penser à quelque chose, mais je n''arrive pas à mettre le doigt dessus...', 2, '', 'SchmollP.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (164, 'smolR', 'Schmoll rose', 'C''est un truc rose sans cheveux avec un ruban dans les cheveux.', 0, '', 'SchmollR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (165, 'schR', 'Schmoll rouge', 'Un schmoll rouge. On dirait une espèce de bernard l''hermite débile. Un Schmollusque quoi.', 2, '', 'SchmollRg.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (166, 'smolV', 'Schmoll vert', 'Un petit truc vert qui tire la langue.', 0, '', 'SchmollV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (167, 'schV', 'Schmoll vert', 'Encore un Schmoll. Il a l''air d''avoir un sérieux problème mental celui-là.', 2, '', 'SchmollVr.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (168, 'scoub', 'Scoubidou', 'Un scoubidou rouge et jaune. Un classique de forme carrée avec deux fils.', 0, '', 'Scoubidou.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (169, 'scoubi2', 'Scoubidou bleu', 'Un scoubidou bleu et blanc.', 0, '', 'Scoubi2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (170, 'stunts', 'Stunts 5D', 'La disquette HD (haute densité) d''un jeu de course en 5 dimensions ! C''est incroyable ! En plus, on peut créer ses propres circuits avec des tremplins, des loopings, des virages levés... Par contre, la musique saoule rapidement... Surtout en PC Speaker.', 0, '', 'Stunts.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (171, 'superW', 'Super Warrior', 'La figurine de Super Warrior, une star du catch extrêmement célèbre.', 4, '', 'SuperW.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (172, 'taille', 'Taille crayon chat', 'C''est un taille crayon en forme de chat.', 3, '', 'Taille.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (173, 'talky', 'Talkie-walkie des Forces Spéciales', 'Un vrai talkie-walkie militaire. Il est lourd !', 2, '', 'Talkie.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (174, 'tamag', 'Tamagochi', 'C''est un vrai Tamagochi. Il sonne !... Il faut aller le promener. C''est le truc qu''il ne fallait surtout pas confisquer...', 0, '', 'Tamagochi.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (175, 'tanka', 'Tanka le barbare', 'Encore une figurine Labrute en latex. C''est Tanka le barbare, la mascotte du jeu.', 2, '', 'Tanka.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (176, 'telec', 'Télécran', 'C''est un écran rempli de sable. On peut dessiner des trucs en tournant les molettes !', 0, '', 'Telecran.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (177, 'phone', 'Téléphone portable', 'C''est un téléphone portable rose avec un petit troll accroché dessus.', 0, '', 'PinkPhone.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (178, 'barby', 'Tête de Barbibi', 'C''est une tête de poupée. Elle sourit encore.', 1, '', 'Barby.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (179, 'gortT', 'Tête de Gort', 'C''est la tête d''un robot. Il faudrait trouver le reste.', 5, '', 'GortTete.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (180, 'ken', 'Tête de Kon', 'La tête d''une poupée appelée Kon, le copain de la célèbre Barbibi.', 1, '', 'Ken.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (181, 'gortTete2', 'Tête Mark II', 'Quelqu''un a ajouté un bandeau en tissu avec un coeur dessiné... Ca ne va pas du tout avec le reste !', 2, '', 'GortTete2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (182, 'griffon', 'The Griffon', 'The Griffon, mon catcheur préféré ! Il était formidable dans son match contre Super Warrior pour le titre mondial en 1988.', 4, '', 'Griffon.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (183, 'tum', 'The Unbelievable Machine', 'C''est la disquette d''un jeu vidéo, une sorte de puzzle. On doit déclencher un mécanisme en plaçant différents objets aux effets divers pour qu''une réaction en chaine se produise jusqu''à l''objectif.', 1, '', 'Tum.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (184, 'totalin', 'Total Inhalation', 'C''est un formidable jeu de stratégie, à couper le souffle.', 2, '', 'Totalin.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (185, 'totoB', 'Totoche bleue', 'Une totoche bleue.', 1, '', 'TotocheB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (186, 'totoJ', 'Totoche jaune', 'Une totoche jaune. C''est la mode en ce moment, les totoches.', 1, '', 'TotocheJ.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (187, 'totoN', 'Totoche noire des Enfers', 'Une totoche noire des Enfers super rare ! Quelle chance !', 3, '', 'TotocheN.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (188, 'totoR', 'Totoche rose', 'Tiens, une totoche rose. Vous ne l''aviez pas celle-là...', 1, '', 'TotocheR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (189, 'totoV', 'Totoche verte', 'Une totoche verte. C''est joli le vert. Ca rappelle Frutiparc.', 1, '', 'TotocheV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (190, 'toupB', 'Toupie de combat bleue', 'Une toupie de combat bleue. Ça ne plaisante plus à la récré !', 0, '', 'ToupieB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (191, 'toupR', 'Toupie de combat Titan', 'Une grosse toupie de combat. Elle doit faire mal celle-là.', 2, '', 'ToupieR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (192, 'toupV', 'Toupie de combat verte', 'Une toupie de combat. Celle-ci est verte.', 0, '', 'ToupieV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (193, 'toup1', 'Toupie lumineuse', 'Une toupie de combat. Elle est petite, mais elle génère de la lumière quand elle tourne.', 2, '', 'ToupieL1.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (194, 'toup2', 'Toupie Nébuleuse', 'La légendaire toupie Nébuleuse. La puissance de l''Univers entre vos mains !', 3, '', 'ToupieL2.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (195, 'trolB', 'Troll aux cheveux bleus', 'Un petit troll en plastique avec des cheveux bleus.', 1, '', 'TrollB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (196, 'trolJ', 'Troll aux cheveux jaunes', 'Un petit troll en plastique avec des cheveux jaunes.', 1, '', 'TrollJ.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (197, 'trolM', 'Troll aux cheveux mauves', 'Un petit troll en plastique avec des cheveux mauves.', 2, '', 'TrollM.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (198, 'trolO', 'Troll aux cheveux orange', 'Un petit troll en plastique avec des cheveux orange.', 1, '', 'TrollO.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (199, 'trolR', 'Troll aux cheveux roses', 'Un petit troll en plastique avec des cheveux roses. Il a une sale tête celui-là...', 1, '', 'TrollR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (200, 'trolV', 'Troll aux cheveux verts', 'Un petit troll en plastique avec des cheveux verts.', 1, '', 'TrollV.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (201, 'tdc', 'Tube de colle', 'La colle liquide des travaux de bricolage. Ils s''en mettent volontairement sur les doigts pour ensuite la décoller comme de la peau... N''importe quoi.', 2, '', 'Tdc.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (202, 'yoyoB', 'Yoyo bleu', 'Un yoyo bleu. Il fonctionne bien, et ne s''emmêle pas.', 1, '', 'YoyoB.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (203, 'yoyoR', 'Yoyo sonore', 'Un yoyo rouge et jaune. Il fait un son bizarre quand il remonte.', 2, '', 'YoyoR.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (204, 'choco', 'Boite de chocolats', 'Une boite de Boules Praliné.', 2, 'xmas', 'Choco.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (205, 'snowBall', 'Boule de neige', 'Une boule de neige. Ça va pas être facile de la restituer à la fin de l''année scolaire...', 0, 'xmas', 'SnowBall.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (206, 'xmasBall', 'Boule de Noël', 'Une boule de Noël. Elle a l''air fragile, c''est étonnant qu''elle en soit arrivée là en vie.', 1, 'xmas', 'XmasBall.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (207, 'treemas', 'Branche de sapin', 'Une arme redoutable ! Une fois plantées, les épines se détachent de la branche, comme le dard d''une abeille.', 2, 'xmas', 'Treemas.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (208, 'gift', 'Cadeau', 'Un cadeau. Pas de bruit, pas de tic-tac suspect... Mais alors, pourquoi est-il arrivé jusque ici sans avoir été ouvert ? Il faut noter qu''il est très laid avec son ruban adhésif marron pour cartons...', 0, 'xmas', 'Gift.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (209, 'starmas', 'Etoile de Noël', 'Une étoile de sapin de Noël qu''on place en haut du sapin. C''est une réprsentation de l''étoile Sirius que les rois mages ont suivi. Eux, ils représentent les trois étoiles de la ceinture d''Orion.', 2, 'xmas', 'Starmas.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (210, 'jesus', 'Peluche de Jésus', 'Une peluche du petit Jésus. Quand on appuie dessus, il crie. Pour une fois, la position raide des bras d''une peluche est justifiée.', 1, 'xmas', 'Jesus.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (211, 'moise', 'Peluche de Moïse', 'La peluche de Moïse, un des premiers X-Man de l''humanité.', 2, 'xmas', 'Moise.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (212, 'freemas', 'Franc Masson', 'L''équerre et le compas en or, enfin réunis. Il ne manque plus qu''une loge.', 4, 'craft', 'Freemasson.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (213, 'fullapn', 'Appareil photo numérique', 'Le boîtier, le flash et l''objectif P-Skool enfin assemblés : l''appareil photo est complet.', 4, 'craft', 'FullAPN.png');", _
        "INSERT INTO collection_items (id, code, name, desc, rarity, event, asset) VALUES (214, 'chupcol', 'Collection de Chupi Chupa', 'Les cinq parfums réunis : chocolat, coca, fraise, orange et pomme.', 4, 'craft', 'Sucre.png');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion collection_items")
EndFunc

; Elements des objets assembles (issue #1401) : une ligne par element, codes de
; `collection_items`. L'objet `item_code` se debloque quand le joueur possede
; tous ses `part_code` (CollectionCraftRules.au3).
Func Save_EnsureCollectionItemParts()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS collection_item_parts (" & _
            "item_code TEXT NOT NULL, " & _
            "part_code TEXT NOT NULL, " & _
            "PRIMARY KEY (item_code, part_code))")

    Local $aSql[10] = [ _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('freemas', 'equer');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('freemas', 'compa');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('fullapn', 'boitier');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('fullapn', 'Flash');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('fullapn', 'objec');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('chupcol', 'chuC');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('chupcol', 'chuCo');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('chupcol', 'chuF');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('chupcol', 'chuO');", _
        "INSERT INTO collection_item_parts (item_code, part_code) VALUES ('chupcol', 'chuP');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion collection_item_parts")
EndFunc

; Valeurs du passe (tableaux affiches au clic sur un cadre de la chambre, issue
; #429). id = numero du tableau (1..9). metier/description vides pour l'id 8
; (James Norray, "valeur du present"). L'id 9 (valeur de l'eternel, issue
; #1373) n'a ni metier ni chapeau : grade 10 sans nouveau chapeau.
Func Save_EnsureValeurs()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS valeurs (" & _
            "id INTEGER PRIMARY KEY, " & _
            "metier TEXT NOT NULL, " & _
            "nom TEXT NOT NULL, " & _
            "titre TEXT NOT NULL, " & _
            "description TEXT NOT NULL, " & _
            "chapeau TEXT NOT NULL DEFAULT '')")

    ; Colonne `chapeau` : cle du chapeau debloque au grade id+1 (issue #444).
    ; La valeur d'id i correspond au chapeau du grade i+1 (grade 1 = tete nue).
    Local $aSql[9] = [ _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (1, 'shérif', 'John Norray', 'L''autorité', 'Né en 1864, disparu à cheval le 21 décembre 1901 à Groom Lake.', 'cowboy');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (2, 'capitaine', 'Jack Mc Norroy', 'La découverte', 'Né en 1702, disparu en mer le 21 décembre 1740 au nord-ouest de Porto Rico.', 'tricorne');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (3, 'templier', 'Jean de Nauret', 'Le devoir', 'Né en 1410, disparu mystérieusement le 21 décembre 1482 au pic de Bugarach.', 'templier');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (4, 'général', 'Julius Norius', 'Le respect', 'Né en -52 av JC, disparu la nuit du 21 décembre en 0 pendant JC dans l''archipel de Santorin.', 'centurion');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (5, 'architecte', 'Noris', 'Le savoir', 'Né aux environs de -7000 av JC, disparu mystérieusement un 21 décembre sur le plateau de Gizeh.', 'egyptien');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (6, 'grand prêtre', 'Naruhatl', 'La loyauté', 'Né aux environs de -12000 av JC, disparu mystérieusement un 21 décembre à Puma Punku.', 'peruvien');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (7, 'chasseur', 'Noru''k', 'Le partage', 'Apparu mystérieusement au Crétacé il y a 65 millions d''années dans le Yucatan.', 'trex');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (8, '', 'James Norray', 'La patience', '', 'tizoc');", _
        "INSERT INTO valeurs (id, metier, nom, titre, description, chapeau) VALUES (9, '', 'Séleste', 'L''amour', 'Tu resteras à jamais gravée dans mon coeur <3', '');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion valeurs")
EndFunc

; Chapeaux de Noel (issue #1268) : id = case de l'encart « Chapeaux » (icone
; hats/hatN.png), suite des 8 chapeaux de grade de `valeurs` ; lieu = sapin dont
; l'etoile le debloque (home, staff, class).
Func Save_EnsureXmasHats()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS xmas_hats (" & _
            "id INTEGER PRIMARY KEY, " & _
            "chapeau TEXT NOT NULL, " & _
            "lieu TEXT NOT NULL)")

    Local $aSql[3] = [ _
        "INSERT INTO xmas_hats (id, chapeau, lieu) VALUES (9, 'noel', 'home');", _
        "INSERT INTO xmas_hats (id, chapeau, lieu) VALUES (10, 'renne', 'staff');", _
        "INSERT INTO xmas_hats (id, chapeau, lieu) VALUES (11, 'bonhomme_neige', 'class');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion xmas_hats")
EndFunc

; Personnalisation de l'appartement (issue #1378), d'apres le XML de l'original
; (`_xml_customizer`) et le SWF :
;   - home_levels : niveau d'appartement -> missions terminees cumulees requises.
;     Le niveau de l'original venait du serveur (`cinit._home._l`) ; il est
;     remplace par les paliers de missions releves dans le jeu original (spec
;     #301). Les niveaux 13 (mur SdB) et 14 (murs exterieurs) y tombent au meme
;     palier de 48 missions.
;   - home_custom : une ligne <l> du XML. Frame 0 = pas de frame (jamais le cas
;     ici) ; couleur = attribut colors ; texte = cle L10n du message de deblocage
;     ('' au niveau 1). L'ordre des id est celui du XML : il fixe l'ordre de
;     defilement des frames (getAvailableValues).
;   - home_custom_frames : frames teintables (le clip de la frame porte un
;     `_colorize`, skinnableCanBeColored). Toute frame absente est non teintable.
;   - Ecart voulu : le parquet fonce (sol chambre frame 4), present dans le clip
;     mais jamais donne par le XML, est debloque avec le parquet clair (niveau
;     21, ligne 42 sans texte propre).
Func Save_EnsureHomeCustom()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS home_levels (" & _
            "niveau INTEGER PRIMARY KEY, " & _
            "missions INTEGER NOT NULL)")
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS home_custom (" & _
            "id INTEGER PRIMARY KEY, " & _
            "niveau INTEGER NOT NULL, " & _
            "element TEXT NOT NULL, " & _
            "frame INTEGER NOT NULL, " & _
            "couleur INTEGER NOT NULL, " & _
            "texte TEXT NOT NULL)")
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS home_custom_frames (" & _
            "element TEXT NOT NULL, " & _
            "frame INTEGER NOT NULL, " & _
            "PRIMARY KEY (element, frame))")

    Local $aSql[86] = [ _
        "INSERT INTO home_levels (niveau, missions) VALUES (1, 0);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (2, 1);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (3, 3);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (4, 5);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (5, 8);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (6, 11);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (7, 15);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (8, 19);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (9, 24);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (10, 29);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (11, 35);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (12, 41);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (13, 48);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (14, 48);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (15, 55);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (16, 63);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (17, 71);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (18, 80);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (19, 89);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (20, 99);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (21, 109);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (22, 120);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (23, 131);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (24, 143);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (25, 155);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (26, 168);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (27, 181);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (28, 195);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (29, 209);", _
        "INSERT INTO home_levels (niveau, missions) VALUES (30, 224);", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (1, 1, 'roomWall', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (2, 1, 'roomGround', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (3, 1, 'bathGround', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (4, 1, 'bathWall', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (5, 1, 'sofa', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (6, 1, 'bed', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (7, 1, 'smallTable', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (8, 1, 'desk', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (9, 1, 'bath', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (10, 1, 'sink', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (11, 1, 'base', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (12, 1, 'wc', 1, 0, '');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (13, 2, 'wc', 2, 0, 'CustUnlock_wc_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (14, 3, 'bed', 2, 0, 'CustUnlock_bed_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (15, 4, 'bath', 2, 0, 'CustUnlock_bath_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (16, 5, 'roomGround', 2, 1, 'CustUnlock_roomGround_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (17, 6, 'roomWall', 2, 0, 'CustUnlock_roomWall_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (18, 7, 'sink', 2, 0, 'CustUnlock_sink_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (19, 8, 'roomWall', 3, 1, 'CustUnlock_roomWall_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (20, 9, 'bed', 3, 0, 'CustUnlock_bed_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (21, 10, 'bathGround', 2, 1, 'CustUnlock_bathGround_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (22, 11, 'smallTable', 2, 0, 'CustUnlock_smallTable_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (23, 12, 'sofa', 2, 0, 'CustUnlock_sofa_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (24, 13, 'bathWall', 2, 1, 'CustUnlock_bathWall_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (25, 14, 'base', 2, 1, 'CustUnlock_base_1');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (26, 15, 'roomWall', 4, 1, 'CustUnlock_roomWall_3');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (27, 16, 'sofa', 3, 1, 'CustUnlock_sofa_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (28, 17, 'roomWall', 5, 1, 'CustUnlock_roomWall_4');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (29, 18, 'bath', 3, 0, 'CustUnlock_bath_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (30, 19, 'bed', 4, 0, 'CustUnlock_bed_3');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (31, 20, 'roomWall', 6, 1, 'CustUnlock_roomWall_5');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (32, 21, 'roomGround', 3, 0, 'CustUnlock_roomGround_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (33, 22, 'smallTable', 3, 0, 'CustUnlock_smallTable_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (34, 23, 'roomWall', 7, 1, 'CustUnlock_roomWall_6');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (35, 24, 'bed', 5, 0, 'CustUnlock_bed_4');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (36, 25, 'sofa', 4, 0, 'CustUnlock_sofa_3');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (37, 26, 'smallTable', 4, 0, 'CustUnlock_smallTable_3');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (38, 27, 'roomWall', 9, 0, 'CustUnlock_roomWall_7');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (39, 28, 'bathGround', 3, 0, 'CustUnlock_bathGround_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (40, 29, 'bed', 6, 0, 'CustUnlock_bed_5');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (41, 30, 'wc', 3, 0, 'CustUnlock_wc_2');", _
        "INSERT INTO home_custom (id, niveau, element, frame, couleur, texte) VALUES (42, 21, 'roomGround', 4, 0, '');", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomWall', 3);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomWall', 4);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomWall', 5);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomWall', 6);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomWall', 7);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomWall', 8);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomGround', 2);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomGround', 3);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('roomGround', 4);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('bathGround', 2);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('bathWall', 2);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('base', 2);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('sofa', 3);", _
        "INSERT INTO home_custom_frames (element, frame) VALUES ('sofa', 4);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion personnalisation appartement")
EndFunc

; Collegues du classement « professeur du mois » (issue #1264). A chaque mission
; validee, un collegue gagne l'XP pleine de la mission x un facteur (en %) tire
; entre factor_min et factor_max, decales de `trend` par periode close et bornes
; a [factor_floor, factor_ceil] ; avec jackpot_pct % de chances, le facteur est
; multiplie par jackpot_mult %. Cf. RankingRules.au3.
; Equilibrage (issue #1319) : James marque l'XP de la mission (100 % dans les
; temps). Aucun collegue n'est durablement au-dessus de 100 % : a XP pleine,
; James gagne un peu plus d'un mois sur deux sur la duree, M. Nuke environ un sur
; six (simulation dans tests	est_ranking_rules.au3).
; `sprite` : portrait du forum. `character_key` : personnage du bestiaire
; (BestiaryRules) dessine a la place du portrait dans le classement, s'il est
; renseigne (sprite du jeu plutot que l'encart de convocation, issue #1319).
Func Save_EnsureRankingTeachers()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS ranking_teachers (" & _
            "id INTEGER PRIMARY KEY, " & _
            "sort_order INTEGER NOT NULL, " & _
            "name TEXT NOT NULL, " & _
            "profile TEXT NOT NULL, " & _
            "sprite TEXT NOT NULL, " & _
            "character_key TEXT NOT NULL DEFAULT '', " & _
            "factor_min INTEGER NOT NULL, " & _
            "factor_max INTEGER NOT NULL, " & _
            "trend INTEGER NOT NULL DEFAULT 0, " & _
            "factor_floor INTEGER NOT NULL, " & _
            "factor_ceil INTEGER NOT NULL, " & _
            "jackpot_pct INTEGER NOT NULL DEFAULT 0, " & _
            "jackpot_mult INTEGER NOT NULL DEFAULT 100)")

    Local $aSql[5] = [ _
        "INSERT INTO ranking_teachers (id, sort_order, name, profile, sprite, character_key, factor_min, factor_max, trend, factor_floor, factor_ceil, jackpot_pct, jackpot_mult) VALUES (1, 1, 'Einstein', 'En fin de carrière', 'assets/images/www/ranking/einstein.png', '', 92, 108, -2, 70, 108, 0, 100);", _
        "INSERT INTO ranking_teachers (id, sort_order, name, profile, sprite, character_key, factor_min, factor_max, trend, factor_floor, factor_ceil, jackpot_pct, jackpot_mult) VALUES (2, 2, 'Monsieur Ledru', 'Régulier', 'assets/images/www/ranking/prof_couloir.png', '', 87, 108, 0, 87, 108, 0, 100);", _
        "INSERT INTO ranking_teachers (id, sort_order, name, profile, sprite, character_key, factor_min, factor_max, trend, factor_floor, factor_ceil, jackpot_pct, jackpot_mult) VALUES (3, 3, 'Peggy Douz', 'Jeune ambitieuse', 'assets/images/assistants/assist_peggy.png', 'AssistPeggy', 60, 80, 2, 60, 99, 0, 100);", _
        "INSERT INTO ranking_teachers (id, sort_order, name, profile, sprite, character_key, factor_min, factor_max, trend, factor_floor, factor_ceil, jackpot_pct, jackpot_mult) VALUES (4, 4, 'Monsieur Nuke', 'En dents de scie', 'assets/images/assistants/assist_nuke.png', 'AssistNuke', 40, 130, 0, 40, 130, 0, 100);", _
        "INSERT INTO ranking_teachers (id, sort_order, name, profile, sprite, character_key, factor_min, factor_max, trend, factor_floor, factor_ceil, jackpot_pct, jackpot_mult) VALUES (5, 5, 'Eddy Throttle', 'Fumiste', 'assets/images/assistants/assist_eddy.png', 'AssistEddy', 30, 90, 0, 30, 90, 10, 200);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion ranking_teachers")
EndFunc

; Forum de l'ecole (issue #1265) : poids des evenements de partie, modeles de
; fils et leurs messages, astuces. Les textes sont des cles i18n (lang/fr/ui.txt,
; placeholders ::nom:: resolus avec les valeurs du fil) ; les auteurs sont les
; collegues de `ranking_teachers` (0 = James). Un modele a cle d'evenement vide
; vaut pour tout evenement de son type ; sinon seulement pour cette cle (record
; battu, place gagnee). Cf. ForumRules.au3.
Func Save_EnsureForum()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS forum_events (" & _
            "event TEXT PRIMARY KEY, " & _
            "weight INTEGER NOT NULL)")
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS forum_templates (" & _
            "id INTEGER PRIMARY KEY, " & _
            "event TEXT NOT NULL, " & _
            "event_key TEXT NOT NULL DEFAULT '', " & _
            "title_key TEXT NOT NULL)")
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS forum_template_posts (" & _
            "template_id INTEGER NOT NULL, " & _
            "post_order INTEGER NOT NULL, " & _
            "author_id INTEGER NOT NULL, " & _
            "text_key TEXT NOT NULL, " & _
            "PRIMARY KEY (template_id, post_order))")
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS forum_tips (" & _
            "id INTEGER PRIMARY KEY, " & _
            "sort_order INTEGER NOT NULL, " & _
            "author_id INTEGER NOT NULL, " & _
            "title_key TEXT NOT NULL, " & _
            "text_key TEXT NOT NULL, " & _
            "min_level INTEGER NOT NULL DEFAULT 0, " & _
            "min_missions INTEGER NOT NULL DEFAULT 0)")

    Local $aSql[71] = [ _
        "INSERT INTO forum_events (event, weight) VALUES ('month_won', 100);", _
        "INSERT INTO forum_events (event, weight) VALUES ('month_lost', 40);", _
        "INSERT INTO forum_events (event, weight) VALUES ('ranking_place', 30);", _
        "INSERT INTO forum_events (event, weight) VALUES ('record_beaten', 25);", _
        "INSERT INTO forum_events (event, weight) VALUES ('level_up', 20);", _
        "INSERT INTO forum_events (event, weight) VALUES ('item_unlocked', 20);", _
        "INSERT INTO forum_events (event, weight) VALUES ('mission_late', 10);", _
        "INSERT INTO forum_events (event, weight) VALUES ('mission_done', 6);", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (1, 'mission_done', '', 'Forum_T1_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (1, 1, 2, 'Forum_T1_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (1, 2, 5, 'Forum_T1_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (2, 'mission_done', '', 'Forum_T2_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (2, 1, 3, 'Forum_T2_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (2, 2, 1, 'Forum_T2_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (3, 'mission_done', '', 'Forum_T3_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (3, 1, 4, 'Forum_T3_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (4, 'mission_done', '', 'Forum_T4_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (4, 1, 1, 'Forum_T4_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (4, 2, 3, 'Forum_T4_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (5, 'mission_done', '', 'Forum_T5_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (5, 1, 5, 'Forum_T5_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (5, 2, 4, 'Forum_T5_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (6, 'mission_late', '', 'Forum_T6_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (6, 1, 5, 'Forum_T6_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (6, 2, 2, 'Forum_T6_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (7, 'mission_late', '', 'Forum_T7_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (7, 1, 2, 'Forum_T7_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (8, 'level_up', '', 'Forum_T8_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (8, 1, 3, 'Forum_T8_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (8, 2, 4, 'Forum_T8_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (9, 'level_up', '', 'Forum_T9_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (9, 1, 1, 'Forum_T9_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (10, 'item_unlocked', '', 'Forum_T10_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (10, 1, 2, 'Forum_T10_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (10, 2, 5, 'Forum_T10_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (11, 'item_unlocked', '', 'Forum_T11_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (11, 1, 4, 'Forum_T11_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (12, 'record_beaten', 'in_time_streak', 'Forum_T12_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (12, 1, 3, 'Forum_T12_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (13, 'record_beaten', 'shortest_mission', 'Forum_T13_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (13, 1, 1, 'Forum_T13_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (14, 'record_beaten', 'best_class_average', 'Forum_T14_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (14, 1, 2, 'Forum_T14_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (14, 2, 5, 'Forum_T14_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (15, 'record_beaten', 'max_beaten', 'Forum_T15_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (15, 1, 4, 'Forum_T15_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (16, 'record_beaten', 'max_asleep', 'Forum_T16_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (16, 1, 5, 'Forum_T16_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (16, 2, 1, 'Forum_T16_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (17, 'ranking_place', 'up', 'Forum_T17_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (17, 1, 3, 'Forum_T17_P1');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (18, 'ranking_place', 'first', 'Forum_T18_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (18, 1, 4, 'Forum_T18_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (18, 2, 5, 'Forum_T18_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (19, 'month_won', '', 'Forum_T19_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (19, 1, 1, 'Forum_T19_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (19, 2, 3, 'Forum_T19_P2');", _
        "INSERT INTO forum_templates (id, event, event_key, title_key) VALUES (20, 'month_lost', '', 'Forum_T20_Title');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (20, 1, 2, 'Forum_T20_P1');", _
        "INSERT INTO forum_template_posts (template_id, post_order, author_id, text_key) VALUES (20, 2, 5, 'Forum_T20_P2');", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (1, 1, 2, 'Forum_Tip1_Title', 'Forum_Tip1_Text', 0, 0);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (2, 2, 1, 'Forum_Tip2_Title', 'Forum_Tip2_Text', 0, 0);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (3, 3, 3, 'Forum_Tip3_Title', 'Forum_Tip3_Text', 0, 1);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (4, 4, 4, 'Forum_Tip4_Title', 'Forum_Tip4_Text', 0, 1);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (5, 5, 2, 'Forum_Tip5_Title', 'Forum_Tip5_Text', 0, 1);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (6, 6, 5, 'Forum_Tip6_Title', 'Forum_Tip6_Text', 0, 2);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (7, 7, 2, 'Forum_Tip7_Title', 'Forum_Tip7_Text', 0, 2);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (8, 8, 1, 'Forum_Tip8_Title', 'Forum_Tip8_Text', 0, 3);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (9, 9, 3, 'Forum_Tip9_Title', 'Forum_Tip9_Text', 0, 3);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (10, 10, 4, 'Forum_Tip10_Title', 'Forum_Tip10_Text', 0, 4);", _
        "INSERT INTO forum_tips (id, sort_order, author_id, title_key, text_key, min_level, min_missions) VALUES (11, 11, 5, 'Forum_Tip11_Title', 'Forum_Tip11_Text', 0, 5);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion forum")
EndFunc

Func Save_EnsureAssistants()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS assistants (" & _
            "roster_index INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "short_name TEXT NOT NULL, " & _
            "description TEXT NOT NULL)")

    Local $aSql[8] = [ _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (0, 'Monsieur Dwayne', 'le surveillant', 'Surveille une table tirée au hasard. Les élèves assis là gagnent +1 à leur note quand ils sont battus.');", _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (1, 'Eddy Throttle', 'Eddy', 'Chances de résister aux dégâts des élèves améliorée de 15%.');", _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (2, 'Mme Muzot, directrice', 'Mme Muzot', 'Avance dans les rangs à chaque tour. Quand elle arrive, la directrice supprime un état négatif sur un élève du rang.');", _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (3, 'Monsieur Nuke', 'M. Nuke', 'Si vous battez plusieurs élèves en même temps, +1 {life} à votre prochaine action de dégâts directs.');", _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (4, 'Peggy Douz', 'Peggy', 'Si vous battez plusieurs élèves en même temps, vous gagnez 2 points d''xp au lieu d''un par élève.');", _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (5, 'L''inspecteur d''académie', 'l''inspecteur', 'Avance dans les rangs à chaque tour. Les élèves battus dans le rang de l''inspecteur gagnent +0.5 à leur note.');", _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (6, 'Tippex le chien', 'Tippex', 'Avance dans les rangs à chaque tour. +20% de chances d''obtenir un coup critique dans le rang de Tippex le chien.');", _
        "INSERT INTO assistants (roster_index, name, short_name, description) VALUES (7, 'Tizoc le pigeon trilingue', 'Tizoc', 'Si vous perdez tout votre self-control, Tizoc le pigeon vous en rend 3 points pour vous sauver. Il quitte ensuite la classe.');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion assistants")
EndFunc

Func Save_EnsureAssistantUnlocks()
    ; Paliers de deblocage (issue #367). roster_index >= 0 : assistant fixe
    ; debloque a ce palier. roster_index = -1 : tirage aleatoire d'un assistant
    ; verrouille restant, fige une seule fois en sauvegarde.
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS assistant_unlocks (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "threshold INTEGER NOT NULL, " & _
            "roster_index INTEGER NOT NULL)")

    ; Palier 10 : Eddy (1), Peggy (4), Tizoc (7) fixes.
    ; Paliers 25/80/260/800/2200 : un assistant aleatoire chacun.
    Local $aSql[8] = [ _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (10, 1);", _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (10, 4);", _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (10, 7);", _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (25, -1);", _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (80, -1);", _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (260, -1);", _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (800, -1);", _
        "INSERT INTO assistant_unlocks (threshold, roster_index) VALUES (2200, -1);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion assistant_unlocks")
EndFunc

Func Save_EnsureCourseTypes()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS course_types (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL)")

    Local $aSql[3] = [ _
        "INSERT INTO course_types (id, name) VALUES (0, 'Histoire/Géo');", _
        "INSERT INTO course_types (id, name) VALUES (1, 'Maths');", _
        "INSERT INTO course_types (id, name) VALUES (2, 'Sciences');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion course_types")
EndFunc

Func Save_EnsureTeacherProgression()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS teacher_progression (" & _
            "level INTEGER PRIMARY KEY, " & _
            "xp_required INTEGER NOT NULL, " & _
            "reward_type TEXT NOT NULL, " & _
            "grade_cap INTEGER NOT NULL DEFAULT 0)")

    Local $aSql[40] = [ _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (1, 10, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (2, 40, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (3, 52, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (4, 68, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (5, 88, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (6, 114, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (7, 148, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (8, 178, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (9, 214, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (10, 257, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (11, 308, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (12, 370, 'Passive', 1);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (13, 425, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (14, 489, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (15, 562, 'Passive', 2);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (16, 646, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (17, 743, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (18, 854, 'Passive', 3);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (19, 982, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (20, 1080, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (21, 1188, 'Passive', 4);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (22, 1307, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (23, 1438, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (24, 1582, 'Passive', 5);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (25, 1740, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (26, 1914, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (27, 2105, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (28, 2315, 'Active', 6);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (29, 2548, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (30, 2650, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (31, 2756, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (32, 2866, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (33, 2981, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (34, 3100, 'Active', 7);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (35, 3224, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (36, 3353, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (37, 3487, 'Active', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (38, 3626, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (39, 3771, 'Passive', 0);", _
        "INSERT INTO teacher_progression (level, xp_required, reward_type, grade_cap) VALUES (40, -1, 'Passive', 8);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion teacher_progression")
EndFunc

Func Save_EnsureMissionClassSizeRules()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS mission_class_size_rules (" & _
            "level_min INTEGER NOT NULL, " & _
            "level_max INTEGER NOT NULL, " & _
            "student_min INTEGER NOT NULL, " & _
            "student_max INTEGER NOT NULL, " & _
            "PRIMARY KEY(level_min, level_max))")

    ; Les plages de niveaux doivent rester DISJOINTES et couvrir 1..40 sans trou :
    ; Mission_GetClassSizeRuleIndex renvoie la PREMIERE plage qui contient le
    ; niveau, donc deux plages qui se chevauchent rendent la seconde inatteignable
    ; sur la partie commune (cf. tests\test_seed_db.au3).
    Local $aSql[5] = [ _
        "INSERT INTO mission_class_size_rules (level_min, level_max, student_min, student_max) VALUES (1, 1, 5, 5);", _
        "INSERT INTO mission_class_size_rules (level_min, level_max, student_min, student_max) VALUES (2, 8, 5, 6);", _
        "INSERT INTO mission_class_size_rules (level_min, level_max, student_min, student_max) VALUES (9, 10, 5, 7);", _
        "INSERT INTO mission_class_size_rules (level_min, level_max, student_min, student_max) VALUES (11, 29, 6, 7);", _
        "INSERT INTO mission_class_size_rules (level_min, level_max, student_min, student_max) VALUES (30, 40, 6, 8);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion mission_class_size_rules")
EndFunc

Func Save_EnsureMissionBaseGradeWeights()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS mission_base_grade_weights (" & _
            "note_min INTEGER NOT NULL, " & _
            "note_max INTEGER NOT NULL, " & _
            "weight INTEGER NOT NULL, " & _
            "PRIMARY KEY(note_min, note_max))")

    Local $aSql[9] = [ _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (2, 3, 5);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (4, 5, 12);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (6, 6, 20);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (7, 8, 30);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (9, 9, 20);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (10, 10, 8);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (11, 11, 2);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (12, 12, 2);", _
        "INSERT INTO mission_base_grade_weights (note_min, note_max, weight) VALUES (13, 13, 1);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion mission_base_grade_weights")
EndFunc

Func Save_EnsureEtats()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS etats (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "desc TEXT NOT NULL, " & _
            "type INTEGER NOT NULL, " & _
            "logic_mode TEXT NOT NULL, " & _
            "logic_key TEXT NULL" & _
            ")")

    Local $aSql[41] = [ _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (0, 'Endormi', 'Insensible à tout. On ne peut pas intéragir avec l''élève tant qu''il est endormi.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (1, 'Mort de rire', 'Tant qu''il rigole, vous perdez un point de self-control par tour.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (2, 'Dissipé', 'A chaque gain de savoir, l''élève dissipé vous fait perdre du self-control.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (3, 'Débile', 'Les dégâts reçus par l''élève sont réduits de 1 point.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (4, 'Accélération', 'L''élève agit plus souvent.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (5, 'Tétanisé', 'Etat critique ! Insensible à tout.', -1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (6, 'KO', 'Etat critique ! Insensible à tout.', -1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (7, 'Enervé', '+1 aux dégâts de l''élève. Agit plus souvent.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (8, 'Boude', '+1 {boredom} à chaque tour.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (9, 'Invisible', 'Impossible à cibler. Peut se déplacer sans être vu.', -1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (10, 'Mastication', 'Tant qu''il mâche, vous perdez un point de self-control par tour.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (11, 'Clone', 'Etat critique ! L''élève reproduit les actions d''un autre élève.', -1, 'scripted', 'clone');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (12, 'Copiage', 'L''élève prend le même caractère qu''un autre élève. Il peut agir comme lui.', 0, 'scripted', 'copiage');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (13, 'Amoureux', 'Etat critique ! S''il est à côté de son amoureux, l''élève est insensible à l''enseignement. S''il n''est pas à côté, il s''ennuie..', -1, 'scripted', 'amoureux');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (14, 'Coeur brisé', 'Etat critique ! L''élève résiste énormément à l''enseignement.', -1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (15, 'Note +1', '+1 à sa note quand cet élève sera battu.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (16, 'Note +1', '+1 à sa note quand cet élève sera battu.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (17, 'Inoffensif', 'Les dégâts de l''élève sont réduits à 0.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (18, 'Largué', 'Ne comprend rien. Les dégâts reçus sont inversés !', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (19, 'Chouchou', 'Votre chouchou vous fait profiter de son action spéciale tant qu''il est actif.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (20, 'Illumination', 'Le prochain gain de savoir de cet élève sera doublé.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (21, 'Discute', 'Tant qu''il discute, l''élève résiste beaucoup à l''enseignement.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (22, 'Attentif', '+1 {life} au prochain gain de savoir de cet élève.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (23, 'Très attentif', '+2 {life} au prochain gain de savoir de cet élève.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (24, 'Dans la lune', '+1 {boredom} à chaque tour.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (25, 'Travail personnel', 'Pris dans son travail, l''élève perd 1 {life} par tour et ne peut plus être ciblé.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (26, 'Critérium', '""Tic tic tic tic..."" Vous perdez 1 point de self-control à chaque tour.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (27, 'Chantonne', 'Chantonne le dernier refrain à la mode. Vous perdez 1 point de self-control à chaque tour.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (28, 'Supplice vaudou', 'Une poupée pleine d''aiguilles ! ? Vous perdez 2 points de self-control à chaque tour. Aïe !', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (29, 'Démotivant', 'A chaque tour, cet élève ajoute 1 {boredom} à un de ses camarades.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (30, 'Bombe 3', 'L''élève perd 1 {life} pendant 3 tours. S''il est battu par la bombe, tous les élèves autour de lui perdent 2 {life}.', 1, 'scripted', 'bombe');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (31, 'Bombe 2', 'L''élève perd 1 {life} pendant 3 tours. S''il est battu par la bombe, tous les élèves autour de lui perdent 2 {life}.', 1, 'scripted', 'bombe');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (32, 'Bombe 1', 'L''élève perd 1 {life} pendant 3 tours. S''il est battu par la bombe, tous les élèves autour de lui perdent 2 {life}.', 1, 'scripted', 'bombe');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (33, 'Transfert vital', 'A chaque tour, cet élève vous fait gagner un point de self-control par élève actif autour de lui.', 1, 'scripted', 'transfert_vital');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (34, 'Enragé', 'Va vous agresser violemment au prochain tour.', 0, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (35, 'Mal au crâne', 'L''élève n''agit plus. Le mal au crâne disparait en 4 tours, ou avant si l''élève reçoit des dégâts.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (36, 'Ramollo', 'Les dégâts de l''élève sont réduits de 1.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (37, 'Au coin', 'L''élève est envoyé au coin pendant 3 tours. Il ne peut plus agir ni être ciblé, puis revient inoffensif.', 1, 'scripted', 'corner');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (38, 'Exercice', 'L''élève passe les 2 prochains tours à faire un exercice et perd 1 {life} par tour.', 1, 'simple', NULL);", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (39, 'Réflexion', 'L''élève réfléchit pendant 3 tours, perd 1 {boredom} par tour puis devient ''Très attentif''.', 1, 'scripted', 'reflection');", _
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (40, 'Réconfort', 'James gagne 1 point de self-control à chaque tour pendant 3 tours.', 1, 'simple', NULL);" _
  ]

    Save_ExecuteSqlArray($aSql, "insertion etat")
EndFunc

Func Save_EnsureEtatsEffets()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS etat_effets (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "etat_id INTEGER NOT NULL, " & _
            "timing TEXT NOT NULL, " & _
            "effect_type TEXT NOT NULL, " & _
            "target TEXT NOT NULL, " & _
            "stat TEXT NULL, " & _
            "operator TEXT NULL, " & _
            "value INTEGER NULL, " & _
            "duration INTEGER NULL, " & _
            "condition_key TEXT NULL, " & _
            "extra TEXT NULL, " & _
            "FOREIGN KEY(etat_id) REFERENCES etats(id)" & _
            ")")

    ; Ce que joue un etat A CHAQUE TOUR (attaque sur James, tirage de chute, duree
    ; fixe) n'est pas ici : c'est la table etat_turn_rules (issue #1196). Ce qu'un
    ; etat fait a un coup (Débile, Largué, Attentif, Illumination, Coeur brisé,
    ; Discute, Amoureux, Mal au crâne cote eleve touche ; Enervé, Ramollo,
    ; Inoffensif cote attaquant) non plus : c'est HitRules.au3 (issue #1213).
    Local $aSql[31] = [ _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (0, 'passive', 'flag', 'self', 'untargetable', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (0, 'passive', 'flag', 'self', 'insensible', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (0, 'passive', 'flag', 'self', 'cannot_act', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (4, 'passive', 'flag', 'self', 'fast_turn_rate', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (5, 'passive', 'flag', 'self', 'untargetable', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (5, 'passive', 'flag', 'self', 'insensible', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (5, 'passive', 'flag', 'self', 'cannot_act', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (6, 'passive', 'flag', 'self', 'untargetable', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (6, 'passive', 'flag', 'self', 'insensible', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (6, 'passive', 'flag', 'self', 'cannot_act', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (7, 'passive', 'flag', 'self', 'fast_turn_rate', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (8, 'turn_start', 'periodic_stat', 'self', 'boredom', 'add', 1, -1, 'if_active', NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (9, 'passive', 'flag', 'self', 'untargetable', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (15, 'on_defeat', 'trigger_bonus', 'self', 'grade', 'add', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (16, 'on_defeat', 'trigger_bonus', 'self', 'grade', 'add', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (19, 'passive', 'flag', 'self', 'grant_special_action', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (24, 'turn_start', 'periodic_stat', 'self', 'boredom', 'add', 1, -1, 'if_active', NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (25, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (25, 'passive', 'flag', 'self', 'untargetable', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (25, 'passive', 'flag', 'self', 'cannot_act', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (35, 'passive', 'flag', 'self', 'cannot_act', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (30, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, 3, NULL, 'scripted_payload_bombe');", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (31, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, 2, NULL, 'scripted_payload_bombe');", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (32, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, 1, NULL, 'scripted_payload_bombe');", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (30, 'on_defeat', 'trigger_bonus', 'neighbors', 'life', 'sub', 2, -1, 'if_defeated_by_bomb', NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (31, 'on_defeat', 'trigger_bonus', 'neighbors', 'life', 'sub', 2, -1, 'if_defeated_by_bomb', NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (32, 'on_defeat', 'trigger_bonus', 'neighbors', 'life', 'sub', 2, -1, 'if_defeated_by_bomb', NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (37, 'passive', 'flag', 'self', 'cannot_act', 'set', 1, 3, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (37, 'passive', 'flag', 'self', 'untargetable', 'set', 1, 3, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (38, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, 2, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (40, 'turn_start', 'periodic_stat', 'self', 'self_control', 'add', 1, 3, NULL, NULL);" _
  ]

  Save_ExecuteSqlArray($aSql, "insertion etat_effets")
EndFunc

; Ce qu'un etat d'eleve joue a chaque tour (issue #1196), lu par StateTurn.au3 :
;   - rule        : regle particuliere ('' = regle generale), cf. $SDR_RULE_* ;
;   - stay        : poids « rester » du tirage de chute -- l'etat tombe avec un
;                   poids egal a son anciennete en tours. 0 = jamais de tirage ;
;   - stay_fear   : le meme poids quand James a le passif Crainte (0 = inchange) ;
;   - fixed_turns : l'etat tombe quand son anciennete atteint ce nombre (0 = non) ;
;   - turn_attack : attaque d'eleve (student_attacks.id) que l'etat porte sur
;                   James, turn_damage points par tour (-1 = aucune). Pour les
;                   regles 'reflect' et 'rage' elle ne part pas a chaque tour ;
;   - turn_word   : cle du mot qui s'affiche sur l'eleve avant le coup ;
;   - inactive    : 1 si l'eleve qui le porte n'est plus en etat d'agir.
Func Save_EnsureEtatTurnRules()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS etat_turn_rules (" & _
            "etat_id INTEGER PRIMARY KEY, " & _
            "rule TEXT NOT NULL DEFAULT '', " & _
            "stay INTEGER NOT NULL DEFAULT 0, " & _
            "stay_fear INTEGER NOT NULL DEFAULT 0, " & _
            "fixed_turns INTEGER NOT NULL DEFAULT 0, " & _
            "turn_attack INTEGER NOT NULL DEFAULT -1, " & _
            "turn_damage INTEGER NOT NULL DEFAULT 0, " & _
            "turn_word TEXT NOT NULL DEFAULT '', " & _
            "inactive INTEGER NOT NULL DEFAULT 0, " & _
            "FOREIGN KEY(etat_id) REFERENCES etats(id)" & _
            ")")

    Local $aSql[22] = [ _
        "INSERT INTO etat_turn_rules (etat_id, inactive) VALUES (0, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, rule, stay, stay_fear, turn_attack, turn_damage) VALUES (1, 'laugh', 5, 2, 0, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, rule, stay, stay_fear, turn_attack) VALUES (2, 'reflect', 8, 4, 27);", _
        "INSERT INTO etat_turn_rules (etat_id, stay, inactive) VALUES (5, 100, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, stay, inactive) VALUES (6, 5, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, stay) VALUES (7, 7);", _
        "INSERT INTO etat_turn_rules (etat_id, rule, stay, inactive) VALUES (9, 'invisible', 5, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, stay, turn_attack, turn_damage, turn_word) VALUES (10, 2, 46, 1, 'S_Chomp');", _
        "INSERT INTO etat_turn_rules (etat_id, stay) VALUES (11, 10);", _
        "INSERT INTO etat_turn_rules (etat_id, rule, stay) VALUES (14, 'heartbreak', 8);", _
        "INSERT INTO etat_turn_rules (etat_id, fixed_turns) VALUES (17, 3);", _
        "INSERT INTO etat_turn_rules (etat_id, stay, stay_fear) VALUES (18, 8, 4);", _
        "INSERT INTO etat_turn_rules (etat_id, rule) VALUES (21, 'chat');", _
        "INSERT INTO etat_turn_rules (etat_id, inactive) VALUES (25, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, turn_attack, turn_damage) VALUES (26, 78, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, turn_attack, turn_damage) VALUES (27, 82, 1);", _
        "INSERT INTO etat_turn_rules (etat_id, turn_attack, turn_damage) VALUES (28, 61, 2);", _
        "INSERT INTO etat_turn_rules (etat_id, rule) VALUES (29, 'demotivate');", _
        "INSERT INTO etat_turn_rules (etat_id, fixed_turns) VALUES (33, 3);", _
        "INSERT INTO etat_turn_rules (etat_id, rule, turn_attack) VALUES (34, 'rage', 68);", _
        "INSERT INTO etat_turn_rules (etat_id, fixed_turns) VALUES (35, 4);", _
        "INSERT INTO etat_turn_rules (etat_id, inactive) VALUES (37, 1);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion etat_turn_rules")
EndFunc

; Etats qu'un etat retire a l'eleve quand il lui est POSE (issue #1217, St
; methode 4869), lu par StateLinks.au3. Endormi (0) et KO (6) font taire l'eleve ;
; Travail personnel (25) aussi, mais il peut encore macher, et il n'est plus
; Débile. La main levee retombe en plus (RaiseHand_OnStudentStateAdded). Aucun
; autre etat n'en retire.
Func Save_EnsureEtatPoseRemoves()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS etat_pose_removes (" & _
            "etat_id INTEGER NOT NULL, " & _
            "removed_etat_id INTEGER NOT NULL, " & _
            "PRIMARY KEY(etat_id, removed_etat_id), " & _
            "FOREIGN KEY(etat_id) REFERENCES etats(id), " & _
            "FOREIGN KEY(removed_etat_id) REFERENCES etats(id)" & _
            ")")

    Local $aSql[3] = [ _
        "INSERT INTO etat_pose_removes (etat_id, removed_etat_id) VALUES (0, 1), (0, 21), (0, 10), (0, 26), (0, 27), (0, 28), (0, 29);", _
        "INSERT INTO etat_pose_removes (etat_id, removed_etat_id) VALUES (6, 1), (6, 21), (6, 10), (6, 26), (6, 27), (6, 28), (6, 29);", _
        "INSERT INTO etat_pose_removes (etat_id, removed_etat_id) VALUES (25, 1), (25, 21), (25, 26), (25, 27), (25, 28), (25, 29), (25, 3);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion etat_pose_removes")
EndFunc

Func Save_EnsureSkills()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS skills (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "desc TEXT NOT NULL, " & _
            "cost INTEGER NOT NULL, " & _
            "cd INTEGER NOT NULL, " & _
            "quick INTEGER NOT NULL, " & _
            "target_type TEXT NOT NULL DEFAULT 'none',            " & _
            "effect_mode TEXT NOT NULL DEFAULT 'direct',   " & _
            "logic_key TEXT NULL, " & _
            "asset_path TEXT NULL, " & _
            "target_rule TEXT NOT NULL DEFAULT 'active', " & _
            "area_rule TEXT NOT NULL DEFAULT 'active', " & _
            "hand_group TEXT NULL" & _
            ")")

    ; Les UPDATE de fin de tableau disent qui chaque skill peut viser et qui
    ; son effet touche (issue #1212, Solver methode 4783) : 'active' par defaut,
    ; cf. $SKILL_RULE_* (SkillsModel.au3). Les nettoyages visent un eleve
    ; ciblable -- on reveille un endormi avec Rappel a l'ordre. Un skill de
    ; colonne ou de rang vise la ligne, pas un eleve : son ancre n'a qu'a etre
    ; presente. Grand nettoyage et Grand menage touchent tout eleve present de la
    ; colonne ou du rang, Hyper concentration et Transfert les voisins de table
    ; ciblables. Gros cerveau et
    ; Electrochoc n'ont aucune condition sur l'eleve. Demenageur vise une place
    ; ('seat'), occupee ou non.
    ; `hand_group` classe les actions de la main aleatoire pour le tirage au poids
    ; (issue #1218, Teacher methode 4894) : 'base' pour les actions de depart et
    ; leurs variantes, 'learned' pour les skills choisis au passage de niveau.
    ; Le poids de chacune depend du nombre de skills 'learned' de James (cf.
    ; HandDrawRules.au3). NULL = hors tirage au poids.
    Local $aSql[92] = [ _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (0, 'Enseigner',                      1, 0, 0, 'table',           'direct',   NULL,                           'images/skills/active/1.png',               'Tous les élèves de la table perdent 2 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (1, 'Donner la parole',               0, 0, 1, 'student',         'scripted', 'event_hand_raise',             NULL,                                       'Donne la parole à l''élève ciblé qui lève le doigt.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (2, 'Répondre',                       0, 0, 1, 'student',         'scripted', 'event_answer',                 NULL,                                       'Répondre à l''élève.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (3, 'Concentration !',                1, 4, 0, 'table',           'direct',   NULL,                           'images/skills/active/0.png',               'Retire 5 {boredom} aux élèves de la table. Si un seul élève ciblé a des {boredom}, il reçoit l''état ''Attentif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (4, 'Pointe de sagesse',              1, 4, 0, 'student',         'direct',   NULL,                           'images/skills/active/3.png',               'L''élève ciblé perd 2 {life2}. Ce savoir passe à travers ses points d''ennui {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (5, 'Hurler le cours',                1, 3, 0, 'column',          'direct',   NULL,                           'images/skills/active/2.png',               'Les élèves de la colonne ciblée perdent 2 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (6, 'Objets',                         0, 0, 1, 'none',            'scripted', 'use_item_menu',                NULL,                                       'Utilise un objet.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (7, 'Changement de place',            0, 2, 1, 'student_pair',    'scripted', 'swap_students',                'images/special_actions/swap.png',          'Deux élèves ciblés changent de place.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (8, 'Rappel à l''ordre',              1, 2, 0, 'student',         'direct',   NULL,                           'images/skills/active/4.png',               'L''élève perd un état négatif et 1 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (9, 'Interroger',                     1, 3, 0, 'student',         'direct',   NULL,                           'images/skills/active/5.png',               'L''élève ciblé perd 4 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (10, 'Ramasser',                      1, 0, 0, 'none',            'scripted', 'pick_up',                      NULL,                                       'Ramasser un objet par terre.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (11, 'Acheter',                       0, 0, 0, 'none',            'scripted', 'buy',                          NULL,                                       'Acheter un objet');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (12, 'Choisir un chouchou',           0, 2, 1, 'student',         'scripted', 'select_favorite',              'images/special_actions/ChoosePet.png',     'Choisissez un élève pour récupérer son action spéciale. Vous pourrez l''utiliser tant que l''élève est disponible.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (13, 'Plus de choix',                 0, 0, 1, 'none',            'scripted', 'more_choices',                 'images/skills/active/add.png',             'Débloque 2 actions supplémentaires pour ce tour de jeu.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (14, 'Interroger',                    1, 3, 0, 'student',         'direct',   NULL,                           'images/skills/active/5.png',               'L''élève ciblé perd 5 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (15, 'Interroger',                    1, 3, 0, 'student',         'direct',   NULL,                           'images/skills/active/5.png',               'L''élève ciblé perd 4 {life}. S''il est battu, ses voisins de table deviennent ''attentifs''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (16, 'Concentration !',               1, 3, 0, 'table',           'direct',   NULL,                           'images/skills/active/0.png',               'Retire 5 {boredom} aux élèves de la table. Si un seul élève ciblé a des {boredom}, il reçoit l''état ''Attentif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (17, 'Concentration !',               1, 4, 0, 'table',           'direct',   NULL,                           'images/skills/active/0.png',               'Retire 5 {boredom} aux élèves de la table et leur donne l''état ''Attentif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (18, 'Hurler le cours',               1, 2, 0, 'column',          'direct',   NULL,                           'images/skills/active/2.png',               'Les élèves de la colonne ciblée perdent 2 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (19, 'Hurler le cours',               1, 3, 0, 'column',          'direct',   NULL,                           'images/skills/active/2.png',               'Les élèves de la colonne ciblée perdent 2 {life}. Le premier élève touché en perd 3 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (20, 'Rappel à l''ordre',             1, 1, 0, 'student',         'direct',   NULL,                           'images/skills/active/4.png',               'L''élève perd un état négatif et 1 {boredom}. Vous gagnez 3 points de self-control.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (21, 'Rappel à l''ordre',             1, 2, 0, 'table',           'direct',   NULL,                           'images/skills/active/4.png',               'Chaque élève de la table perd un état négatif et 1 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (22, 'Au tableau !',                  1, 4, 0, 'student',         'direct',   NULL,                           'images/skills/active/20.png',              'L''élève ciblé perd tous ses {boredom}. Il perd ensuite 2 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (23, 'Exercice',                      1, 6, 0, 'all_students',    'direct',   NULL,                           'images/skills/active/23.png',              'Tous les élèves passent les 2 prochains tours à faire un exercice. Chaque élève perd 1 {life} à chaque tour.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (24, 'Réfléchis un peu !',            1, 4, 0, 'student',         'direct',   NULL,                           'images/skills/active/19.png',              'L''élève ciblé perd 1 {boredom} pendant les 3 prochains tours. Il reçoit ensuite l''état ''très attentif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (25, 'Punition générale',             1, 5, 0, 'all_students',    'direct',   NULL,                           'images/skills/active/6.png',               'Tous les élèves perdent un état négatif. Chaque élève a 25% de chance de gagner 1 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (26, 'Un peu de sérieux !',           1, 4, 0, 'table',           'direct',   NULL,                           'images/skills/active/12.png',              'Les élèves de la table perdent 3 {life}. Si un élève a un état négatif, le savoir passe à travers ses points d''ennui {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (27, 'Contre attaque',                1, 6, 0, 'student',         'scripted', 'counter_attack',               'images/skills/active/8.png',               'Si l''élève ciblé vient de vous faire des dégâts, vous lui infligez le double des dégâts reçus.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (28, 'Sacrifice',                     1, 4, 0, 'student',         'direct',   NULL,                           'images/skills/active/14.png',              'L''élève ciblé perd 3 {life}. Ce savoir passe au travers des points d''ennui {boredom} pour un point de self-control par {boredom} traversé.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (29, 'Travail personnel',             1, 4, 0, 'student',         'direct',   NULL,                           'images/skills/active/16.png',              'L''élève ciblé travaille seul jusqu''à la fin du cours. Il perd 1 {life} à chaque tour et ne peut plus être ciblé.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (30, 'Assistant étranger',            1, 8, 0, 'none',            'scripted', 'assistant',                    'images/skills/active/18.png',              'L''assistant étranger prend les dégâts à votre place. Sa résistance physique dépend des jours...');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (31, 'Anecdote captivante',           1, 3, 0, 'table',           'direct',   NULL,                           'images/skills/active/27.png',              'Chaque élève de la table ciblée perd 2 {life}. Ce savoir passe au travers des points d''ennui.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (32, 'La bosse des maths',            1, 5, 0, 'student',         'direct',   NULL,                           'images/skills/active/9.png',               'L''élève ciblé devient KO. Pour chacun de ses points d''ennui {boredom}, un élève de la classe reçoit l''état ''attentif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (33, 'Grand nettoyage',               1, 3, 0, 'column',          'direct',   NULL,                           'images/skills/active/10.png',              'Les élèves de la colonne ciblée perdent un état négatif et 1 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (34, 'Documentaire',                  1, 5, 0, 'all_students',    'direct',   NULL,                           'images/skills/active/11.png',              'Tous les élèves de la classe perdent 2 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (35, 'Debout là-dedans !',            1, 5, 0, 'row',             'direct',   NULL,                           'images/skills/active/30.png',              'Tous les élèves de la rangée ciblée deviennent ''attentifs''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (36, 'Coup de pouce',                 1, 3, 0, 'student',         'direct',   NULL,                           'images/skills/active/13.png',              'L''élève ciblé perd 3 {life}. S''il est battu, il reçoit +0.5 point à sa note.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (37, 'Apprentissage avancé',          1, 4, 0, 'table',           'direct',   NULL,                           'images/skills/active/24.png',              'Tous les élèves de la table perdent 3 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (38, 'Inculquer',                     1, 4, 0, 'column',          'direct',   NULL,                           'images/skills/active/25.png',              'Les élèves de la colonne ciblée perdent 3 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (39, 'Rafale de savoir',              1, 4, 0, 'row',             'direct',   NULL,                           'images/skills/active/22.png',              'Tous les élèves de la rangée ciblée perdent 2 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (40, 'Hypnotisme',                    1, 3, 0, 'student',         'direct',   NULL,                           'images/skills/active/21.png',              'L''élève ciblé perd 4 {boredom} et reçoit l''état ""Très attentif"".');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (41, 'Explication apaisante',         1, 5, 0, 'student',         'direct',   NULL,                           'images/skills/active/15.png',              'L''élève ciblé perd 3 {life}. Pour chaque {life2} perdu vous gagnez 1 point de self-control.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (42, 'Grand ménage',                  1, 3, 0, 'row',             'direct',   NULL,                           'images/skills/active/26.png',              'Chaque élève du rang ciblé perd un état négatif et 1 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (43, 'Pichenette éducative',          1, 3, 0, 'student',         'direct',   NULL,                           'images/skills/active/7.png',               'L''élève ciblé perd 1 {life}. S''il est battu, il gagne +1.5 à sa note.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (44, 'Bombe académique',              1, 5, 0, 'student',         'direct',   NULL,                           'images/skills/active/17.png',              'L''élève ciblé perd 1 {life} pendant les 3 prochains tours. S''il est battu par la bombe, tous les élèves autour de lui perdent 2 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (45, 'Transfert vital',               1, 5, 0, 'student',         'direct',   NULL,                           'images/skills/active/31.png',              'Pendant 3 tours, l''élève ciblé vous fait gagner 1 point de self-control par élève actif de sa table.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (46, 'Question vicieuse',             1, 4, 0, 'student',         'direct',   NULL,                           'images/skills/active/28.png',              'L''élève ciblé perd 4 {life}. S''il est battu, ses voisins de table deviennent ''attentifs''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (47, 'Hyper concentration',           1, 5, 0, 'table',           'direct',   NULL,                           'images/skills/active/29.png',              'Retire 5 {boredom} aux élèves de la table. Chaque élève qui avait des {boredom} reçoit l''état ''attentif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (48, 'Volonté de fer',                0, 3, 1, 'self',            'direct',   NULL,                           'images/skills/chouchou/9.png',             'Vous gagnez 1 point de self-control.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (49, 'Coup de coude',                 0, 2, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/15.png',            'L''élève ciblé perd 1 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (50, 'Méditation',                    0, 3, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/4.png',             'L''élève ciblé reçoit 1 {boredom}, vous gagnez 2 points de self-control.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (51, 'Explications',                  0, 4, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/2.png',             'L''élève ciblé perd 1 {life}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (52, 'Valium',                        0, 4, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/11.png',            'L''élève ciblé reçoit l''état ''Inoffensif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (53, 'Fusil hypodermique',            0, 4, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/16.png',            'L''élève ciblé reçoit l''état ''Ramollo''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (54, 'Alzheimer',                     0, 3, 1, 'none',            'direct',   NULL,                           'images/skills/chouchou/10.png',            'Nouveau tirage des actions.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (55, 'Gourdin',                       0, 3, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/14.png',            'L''élève ciblé reçoit l''état ''Mal au crâne''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (56, 'Sonnerie',                      0, 3, 1, 'all_students',    'direct',   NULL,                           'images/skills/chouchou/13.png',            'Réveille tous les élèves endormis et les rend ''attentifs''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (57, 'Gros cerveau',                  0, 4, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/5.png',             'L''élève ciblé reçoit l''état ''Très attentif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (58, 'Electrochoc',                   0, 2, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/19.png',            'L''élève ciblé perd tous ses états critiques.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (59, 'Meneur',                        0, 2, 1, 'all_students',    'direct',   NULL,                           'images/skills/chouchou/8.png',             'Les élèves se déplacent jusqu''à occuper toutes les places vides devant.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (60, 'Antisèche',                     0, 5, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/6.png',             'L''élève ciblé obtiendra +1 à sa note quand il sera battu.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (61, 'Synergie',                      0, 4, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/7.png',             'L''élève ciblé perd 2 {life}. S''il est battu, vous recevez 1 point d''xp supplémentaire.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (62, 'Chatouilles',                   0, 3, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/18.png',            'L''élève ciblé perd tous ses points d''ennui. Il reçoit l''état ''énervé''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (63, 'Déménageur',                    0, 2, 1, 'seat',            'scripted', 'move_table',                   'images/skills/chouchou/12.png',            'La table ciblée est avancée d''un cran s''il y a une place libre.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (64, 'Réconfort',                     0, 5, 1, 'self',            'direct',   NULL,                           'images/skills/chouchou/0.png',             'Vous gagnez 1 point de self-control à chaque tour. Dure 3 tours.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (65, 'Exclusion',                     0, 5, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/3.png',             'L''élève est exclu. Le cours peut se finir sans lui.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (66, 'Transfert',                     0, 2, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/1.png',             'L''élève ciblé perd ses {boredom}. La moitié est partagée entre ses voisins de table.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (67, 'Même pas drôle',                0, 4, 1, 'table',           'direct',   NULL,                           'images/skills/chouchou/20.png',            'Les élèves de la table ciblée perdent l''état ''Mort de rire''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (68, 'Chut !',                        0, 2, 1, 'table',           'direct',   NULL,                           'images/skills/chouchou/17.png',            'Les élèves de la table ciblée perdent 2 états négatifs mais gagnent 1 {boredom}.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (69, 'Au coin !',                     0, 3, 1, 'student',         'direct',   NULL,                           'images/skills/chouchou/21.png',            'L''élève ciblé va au coin pendant 3 tours. Il perd tous ses {boredom} et revient avec l''état ''Inoffensif''.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (70, 'Se détendre un peu',            1, 0, 0, 'self',            'scripted', 'offclass_rest',                'images/skills/off_class/repos.png',        'Récupérer ::FREEHEAL:: points de self-control.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (71, 'Partager son expérience',       1, 0, 0, 'self',            'scripted', 'offclass_share_experience',    'images/skills/off_class/redigerCours2.png','Gagner ::XPBONUS:: xp.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (72, 'Aller en cours',                0, 0, 0, 'none',            'scripted', 'offclass_go_to_class',         NULL,                                       'Commencer le cours suivant.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (73, 'Corriger des exercices',        1, 0, 0, 'self',            'scripted', 'offclass_correct_copies',      'images/skills/off_class/correct.png',      'La note des élèves vaincus au cours précédent augmente de 0.5 point immédiatement.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (74, 'Action supplémentaire',         1, 0, 0, 'none',            'scripted', 'add_actions',                  'images/skills/active/unlock.png',          'Débloquez cet emplacement grâce à votre première dépense de budget. Il sera acquis à vie !');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (75, 'Changer les assistants',        0, 0, 1, 'none',            'scripted', 'offclass_change_assistants',   NULL,                                       'Nouveau tirage des assistants disponibles pour ce cours.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (76, 'Changer les assistants',        0, 0, 1, 'none',            'scripted', 'offclass_change_assistants',   NULL,                                       'Nouveau tirage des assistants disponibles pour ce cours.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (77, 'Choisir un assistant',          0, 0, 1, 'none',            'scripted', 'offclass_choose_assistants',   NULL,                                       'Choisir un assistant pour le prochain cours.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (78, 'Partager son expérience',       1, 0, 0, 'self',            'scripted', 'offclass_share_experience',    'images/skills/off_class/redigerCours2.png','Gagner ::XPBONUS:: xp.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (79, 'Corriger des exercices',        1, 0, 0, 'self',            'scripted', 'offclass_correct_copies',      'images/skills/off_class/correct.png',      'La note des élèves vaincus au cours précédent augmente de 0.5 point immédiatement.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (80, 'Se détendre un peu',            1, 0, 0, 'self',            'scripted', 'offclass_rest',                'images/skills/off_class/repos.png',        'Récupérer ::FREEHEAL:: points de self-control.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (81, 'Aller en cours',                0, 0, 0, 'none',            'scripted', 'offclass_go_to_class',         NULL,                                       'Commencer le cours suivant.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (82, 'Se mettre en arrêt-maladie',    1, 0, 0, 'self',            'scripted', 'offclass_sick_leave',          'images/skills/off_class/maladie.png',      'Récupérer jusqu''à deux tiers de son self-control en 15 heures de repos maximum. Remplace le prochain cours.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (83, 'Se mettre en arrêt-maladie',    1, 0, 0, 'self',            'scripted', 'offclass_sick_leave',          'images/skills/off_class/maladie.png',      'Récupérer jusqu''à deux tiers de son self-control en 15 heures de repos maximum. Remplace le prochain cours.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (84, 'Ouvrir un cadeau',              0, 0, 1, 'none',            'scripted', 'offclass_open_gift',           NULL,                                       'Ouvrir un de vos cadeaux de Noël. Terminez une mission pour gagner un cadeau.');", _
        "INSERT INTO skills (id, name, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, desc) VALUES (85, 'Ouvrir un cadeau',              0, 0, 1, 'none',            'scripted', 'offclass_open_gift',           NULL,                                       'Ouvrir un de vos cadeaux de Noël. Terminez une mission pour gagner un cadeau.');", _
        "UPDATE skills SET target_rule = 'targetable' WHERE id IN (8, 20, 21);", _
        "UPDATE skills SET target_rule = 'present' WHERE id IN (5, 18, 19, 33, 35, 38, 39, 42, 57, 58, 63, 67, 68);", _
        "UPDATE skills SET area_rule = 'targetable' WHERE id IN (21, 47, 66, 67, 68);", _
        "UPDATE skills SET area_rule = 'present' WHERE id IN (33, 42);", _
        "UPDATE skills SET hand_group = 'base' WHERE id IN (0, 3, 4, 5, 8, 9, 14, 15, 16, 17, 18, 19, 20, 21);", _
        "UPDATE skills SET hand_group = 'learned' WHERE id BETWEEN 22 AND 47;" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion skills")
EndFunc

Func Save_EnsureCharacters()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS characters (" & _
            "id INTEGER PRIMARY KEY, " & _
            "level INTEGER NOT NULL," & _
            "hostility INTEGER NOT NULL," & _
            "rare INTEGER NOT NULL," & _
            "uniqu INTEGER NOT NULL," & _
            "mod_know INTEGER NOT NULL DEFAULT 0," & _
            "mod_iq INTEGER NOT NULL DEFAULT 0," & _
            "name TEXT NOT NULL," & _
            "desc TEXT NOT NULL)")

    Local $aSql[43] = [ _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (0,  0, 1, -1, 1, 0, -1, 'Appareil dentaire',   'Elocution difficile.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (1,  0, 1, -1, 1, 0,  0, 'Appliqué',            'Bon élève.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (2, 20, 5,  3, 2, 0,  0, 'Brutal',              'Pulsions destructrices. Prudence.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (3, 10, 4,  1, 1, 0,  0, 'Bruyant',             'Fait beaucoup de bruit en classe.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (4,  0, 2,  0, 1, 0,  0, 'Casse-pied',          'Fait du bruit.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (5, 12, 4,  3, 2, 0,  0, 'Coeur tendre',        'Tombe amoureux en sursaut.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (6, 12, 4,  4, 1, 0,  0, 'Collectionneur',      'Adore apporter des trucs à l''école.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (7,  1, 3,  3, 1, 0,  0, 'Cruel',               'Aime faire souffrir.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (8,  0, 2,  0, 1, 0,  0, 'Curieux',             'Aime poser des questions.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (9, 20, 5,  3, 2, 0,  0, 'Démoniaque',          'Pouvoirs surnaturels probables.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (10,  0, 1, -1, 1, 0,  0, 'Energique',           'Doit faire des efforts de comportement.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (11,  7, 5,  3, 2, 0,  0, 'Farceur',             'Obsédé des farces et attrapes. Elève dangereux !');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (12,  0, 3, -1, 1, 1,  0, 'Fourbe',              'Elève retors.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (13,  0, 1,  1, 1, 0,  0, 'Fragile',             'Pas très solide.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (14,  2, 3,  2, 2, 0,  0, 'Gourmand',            'Excellent appétit.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (15,  0, 2,  2, 2, 0,  0, 'Gros dormeur',        'Dort tout le temps.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (16, 10, 3,  4, 1, 0,  0, 'Gros fan',            'Connait toutes les chansons, a tous les goodies.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (17, 12, 5,  0, 1, 0,  1, 'Hyperactif',          'Elève très actif, difficulté à se concentrer.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (18,  8, 3,  2, 1, 0,  0, 'Incontinent',         'Va souvent aux toilettes.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (19, 17, 3,  3, 1, 0,  0, 'Influençable',        'Copie le caractère de ses voisins.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (20,  0, 2,  1, 1, 0,  0, 'Insolent',            'Toujours sur la corde raide.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (21,  0, 3,  3, 1, 1,  1, 'Insomniaque',         'Ne dort jamais. Ses notes s''en ressentent.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (22, 20, 5,  2, 2, 0,  0, 'Insupportable',       'On n''entend que lui.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (23,  0, 2,  2, 2, 0, -1, 'Intello',             'Comprend vite et bien. Attention à l''ego.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (24,  0, 2, -1, 1, 0,  0, 'Intéressé',           'Elève sérieux... la plupart du temps.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (25,  0, 1, -1, 1, 0,  0, 'Jovial',              'Content d''être là.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (26,  0, 2, -1, 1, 2,  0, 'Lent',                'Apprend trèèès lentement.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (27,  0, 1, -1, 1, 0, -1, 'Loquace',             'Sérieux dans l''ensemble, se dissipe vite.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (28, 10, 4,  2, 1, 0,  0, 'Manipulateur',        'Esprit tortueux, apprécie la torture mentale.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (29,  0, 3,  4, 1, 0,  0, 'Musqué',              'Cet élève sent parfois bizarre.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (30,  0, 2, -1, 1, 0,  2, 'Nul',                 'Beaucoup de travail en perspective.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (31,  0, 3, -1, 1, 0,  0, 'Oeil de lynx',        'Bon tireur. Prudence.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (32,  3, 3,  1, 1, 1,  1, 'Pas doué',            'Des difficultés d''apprentissage');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (33,  3, 5,  1, 2, 1,  1, 'Rêveur',              'Toujours dans la lune.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (34,  1, 4,  2, 2, 0,  0, 'Rigolo',              'Toujours prêt pour la rigolade.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (35,  0, 3,  3, 2, 0,  0, 'Sans gêne',           'Aucune considération pour les autres.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (36, 15, 5,  4, 2, 0,  0, 'Sorcier',             'Elève étrange. A surveiller.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (37,  0, 2,  1, 1, 0,  0, 'Tapageur',            'Aime mettre le bazar.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (38,  0, 2,  1, 2, 0,  0, 'Timide',              'Qui ça ?');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (39,  4, 4,  0, 1, 1,  1, 'Tout mou',            'Manque d''entrain, capacités mal exploitées.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (40,  0, 4,  1, 2, 1,  1, 'Très bavard',         'Bavarde tout le temps.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (41,  0, 2,  1, 1, 0, -1, 'Très sérieux',        'Ne rit pas.');", _
        "INSERT INTO characters (id, level, hostility, rare, uniqu, mod_know, mod_iq, name, desc) VALUES (42, 10, 4,  2, 1, 0,  0, 'Violent',             'Elève à surveiller.');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion characters")
EndFunc

; Liste des skills de chouchou possibles par caractere (US #822), dans le sens du
; tirage au sort : un caractere -> ses skills possibles.
;
; La liste est ORDONNEE (colonne `position`, issue #1197) : le tirage est pondere
; par la position, la derniere action d'un caractere etant sa rarete
; (PetSkillRules.au3). Changer l'ordre change donc les chances.
;
; Le skill 69 "Au coin !" n'est donne par aucun caractere dans l'original
; (Data, methode 4725) : il y etait inatteignable. Ecart voulu (issue #1228) :
; l'Applique, l'Intello et le Tres serieux le portent, en derniere position
; -- la plus rare.
Func Save_EnsureCharacterPetSkills()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS character_pet_skills (" & _
            "character_id INTEGER NOT NULL, " & _
            "position INTEGER NOT NULL, " & _
            "skill_id INTEGER NOT NULL, " & _
            "PRIMARY KEY (character_id, skill_id), " & _
            "UNIQUE (character_id, position))")

    Local $aSql[43] = [ _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (0, 0, 50), (0, 1, 52), (0, 2, 61);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (1, 0, 68), (1, 1, 69);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (2, 0, 63), (2, 1, 49);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (3, 0, 56), (3, 1, 51);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (4, 0, 59);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (5, 0, 64), (5, 1, 60);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (6, 0, 59), (6, 1, 49);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (7, 0, 52), (7, 1, 62);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (8, 0, 57);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (9, 0, 66), (9, 1, 57);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (10, 0, 49), (10, 1, 58), (10, 2, 63);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (11, 0, 62);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (12, 0, 62), (12, 1, 65), (12, 2, 60);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (13, 0, 68), (13, 1, 50);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (14, 0, 64), (14, 1, 57);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (15, 0, 48);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (16, 0, 68), (16, 1, 56);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (17, 0, 54);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (18, 0, 48), (18, 1, 65);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (19, 0, 58);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (20, 0, 65);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (21, 0, 53);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (22, 0, 65), (22, 1, 54);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (23, 0, 51), (23, 1, 69);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (24, 0, 68), (24, 1, 55), (24, 2, 57);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (25, 0, 59), (25, 1, 67), (25, 2, 48);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (26, 0, 50), (26, 1, 53), (26, 2, 66);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (27, 0, 51), (27, 1, 48), (27, 2, 64);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (28, 0, 60);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (29, 0, 63), (29, 1, 62);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (30, 0, 56), (30, 1, 52), (30, 2, 60);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (31, 0, 53), (31, 1, 55), (31, 2, 54);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (32, 0, 66);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (33, 0, 52);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (34, 0, 58), (34, 1, 61);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (35, 0, 56);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (36, 0, 61);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (37, 0, 55);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (38, 0, 50);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (39, 0, 50), (39, 1, 52);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (40, 0, 49);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (41, 0, 67), (41, 1, 69);", _
        "INSERT INTO character_pet_skills (character_id, position, skill_id) VALUES (42, 0, 63);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion character_pet_skills")
EndFunc

Func Save_EnsureStudentAttacks()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS student_attacks (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "level INTEGER NOT NULL DEFAULT 0, " & _
            "ultima INTEGER NOT NULL DEFAULT 0, " & _
            "target TEXT NOT NULL DEFAULT '', " & _
            "type TEXT NOT NULL DEFAULT 'simple', " & _
            "damages_formula TEXT NOT NULL DEFAULT '', " & _
            "damages_value INTEGER NOT NULL DEFAULT 0, " & _
            "boredom INTEGER NOT NULL DEFAULT 0, " & _
            "etat INTEGER NOT NULL DEFAULT -1, " & _
            "logic_key TEXT NULL, " & _
            "calm INTEGER NOT NULL DEFAULT 0, " & _
            "cooldown INTEGER NOT NULL DEFAULT -1, " & _
            "target_not_etat INTEGER NOT NULL DEFAULT -1, " & _
            "cast_condition TEXT NOT NULL DEFAULT '')")

    Local $aSql[88] = [ _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (0, 'Ahahah', 0, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (1, 'Ardoise de l''au-delà', 3, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (2, 'Aura de débilité', 0, 35, 'teacher', 'simple', 'x', 0, 0, 3, 'attack_aura_debilite', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (3, 'Avion en papier', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (4, 'Bagarre', 0, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (5, 'Bâillement', 0, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (6, 'Berceuse', 0, 0, 'any_active', 'simple', '', 0, 0, 0, NULL, 0, 2, 0, 'asleep');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (7, 'Bombe', 0, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (8, 'Bonne blague', 0, 0, 'closest', 'simple', '', 0, 0, 1, NULL, 0, 2, 1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (9, 'Boude', 0, 0, 'self', 'simple', '', 0, 0, 8, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (10, 'Boulette en papier', 0, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (11, 'Bruit strident', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (12, 'Calomnie', 3, 35, 'any_active_calm', 'simple', 'x', 0, 0, 7, 'attack_calomnie', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (13, 'Cape d''invisibilité', 0, 0, 'self', 'simple', '', 0, 0, 9, NULL, 0, 2, 9, 'several_active');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (14, 'Chuchotement', 0, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (15, 'Clonage', 0, 0, 'closest', 'scripted', '', 0, 0, 11, 'attack_clone', 0, 2, 11, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (16, 'Concert privé', 2, 50, 'teacher', 'simple', 'x', 0, 0, 2, 'attack_concert', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (17, 'Coup de foudre', 0, 0, 'closest_other_sex', 'simple', 'x', 0, 0, 13, 'attack_coup_de_foudre', 0, 1, -1, 'no_love');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (18, 'Coussin péteur', 1, 0, 'any_active', 'simple', 'x', 0, 0, 5, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (19, 'Craquements de doigts', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (20, 'Crise de timidité', 1, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (21, 'Critérium de l''enfer', 0, 0, 'self', 'simple', '', 0, 0, 26, NULL, 0, 2, 26, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (22, 'Dans la lune', 0, 0, 'closest', 'simple', '', 0, 0, 24, NULL, 0, 2, 24, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (23, 'Débile', 0, 0, 'any_active', 'simple', '', 0, 0, 3, NULL, 0, 3, 3, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (24, 'Dégâts collatéraux', 0, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (25, 'Démotivation', 1, 0, 'self', 'simple', 'fixed', 2, 2, 29, NULL, 0, 2, 29, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (26, 'Disparition !', 0, 0, 'any', 'simple', '', 0, 0, 9, NULL, 0, 2, 9, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (27, 'Dissipé', 0, 0, 'self', 'simple', '', 0, 0, 2, NULL, 0, 2, 2, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (28, 'Eclair', 3, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (29, 'Effluves', 0, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (30, 'Elastique meurtrier', 2, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (31, 'Endormi', 0, 0, 'self', 'simple', '', 0, 0, 0, NULL, 0, 2, 0, 'several_active');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (32, 'Enervé', 0, 0, 'self', 'simple', '', 0, 0, 7, NULL, 0, 2, 7, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (33, 'Ennui', 0, 0, 'self', 'simple', '', 0, 1, -1, NULL, 1, 0, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (34, 'Ennui', 0, 0, 'self', 'simple', '', 0, 2, -1, NULL, 0, 0, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (35, 'Explosion', 0, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (36, 'Fredonne', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (37, 'Gaz hilarant', 1, 50, 'any', 'simple', 'x', 0, 0, 1, 'attack_gaz_hilarant', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (38, 'Grimace', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (39, 'Harpon', 4, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (40, 'Insulte', 3, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (41, 'La barbe...', 0, 0, 'self', 'simple', '', 0, 2, -1, NULL, 0, 3, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (42, 'Lancé de voisin', 4, 50, 'neighbour_any', 'simple', 'x', 0, 0, 6, 'attack_ko', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (43, 'Lance-pierre', 2, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (44, 'Largué', 0, 0, 'self', 'simple', '', 0, 0, 18, NULL, 0, 2, 18, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (45, 'Lève la main', 1, 0, 'self', 'scripted', '', 0, 0, -1, 'attack_raise_hand_out', 1, 2, -1, 'several_active');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (46, 'Mâchouillage', 0, 0, 'self', 'simple', '', 0, 0, 10, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (47, 'Malaise vagal', 1, 50, 'teacher', 'simple', 'x', 0, 0, -1, 'malaise_vagal', 0, -1, -1, 'several_active');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (48, 'Missile téléguidé', 3, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (49, 'Morphée', 1, 50, 'teacher', 'simple', '', 0, 0, -1, 'attack_morphee', 0, -1, -1, 'asleep');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (50, 'Mort de rire', 0, 0, 'self', 'simple', '', 0, 0, 1, NULL, 0, 2, 1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (51, 'Nuage gazeux', 1, 50, 'teacher', 'simple', 'x', 0, 0, 6, 'attack_nuage_gazeux', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (52, 'Odeur déplaisante', 1, 0, 'teacher', 'simple', 'x', 0, 0, 3, 'attack_odeur_deplaisante', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (53, 'Odeurs de cantine', 1, 50, 'teacher', 'simple', 'x', 0, 1, -1, 'attack_odeurs_cantine', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (54, 'Ouin !', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (55, 'Papote', 0, 0, 'neighbour', 'simple', '', 0, 0, 21, 'attack_papote', 0, 2, 21, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (56, 'Passe un truc', 0, 0, 'pass_object', 'scripted', '', 0, 0, -1, 'attack_pass_object', 0, 2, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (57, 'Pavé de la Sorbonne', 3, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (58, 'Pétard super mammouth', 4, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (59, 'Petit creux', 0, 0, 'self', 'simple', '', 0, 0, 10, NULL, 0, 2, 10, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (60, 'Petit génie', 1, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (61, '''pique''', 1, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (62, 'Postillons', 0, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (63, 'Prendre exemple', 0, 0, 'closest', 'simple', '', 0, 0, -1, 'attack_prendre_exemple', 0, 2, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (64, 'Prête son goûter', 0, 0, 'closest', 'simple', '', 0, 0, 10, NULL, 0, 2, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (65, 'Punaises', 1, 0, 'any_active', 'simple', 'x', 0, 0, -1, 'attack_punaises', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (66, 'Question de l''enfer', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (67, 'Raclement de chaise', 2, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (68, 'Rage', 3, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (69, 'Redoublants tourmenteurs', 4, 50, 'teacher', 'simple', '', 0, 0, -1, 'attack_redoublants', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (70, 'Regard obsédant', 0, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (71, 'Rire sardonique', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (72, 'Ronflement', 1, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, 'asleep');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (73, 'Rupture', 0, 0, 'lover', 'scripted', 'x', 0, 0, -1, 'attack_rupture', 0, 1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (74, 'Sale Chouchou', 2, 40, 'any_active', 'simple', 'x', 0, 0, 6, 'attack_sale_chouchou', 0, -1, -1, 'pet_other');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (75, 'Sonnerie de la mort', 2, 0, 'teacher', 'simple', 'x', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (76, 'Supersonique', 0, 35, 'teacher', 'scripted', '', 0, 0, -1, 'attack_supersonic', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (77, 'Supplice vaudou', 2, 0, 'self', 'simple', '', 0, 0, 28, NULL, 0, 2, 28, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (78, 'Tic tic tic', 0, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (79, 'Tornade', 1, 50, 'teacher', 'scripted', 'x', 0, 0, -1, 'attack_tornado', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (80, 'Tu m''expliques ?', 4, 50, 'neighbour', 'simple', '', 0, 0, -1, 'attack_tu_m_expliques', 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (81, 'Tube de l''été', 1, 0, 'self', 'simple', '', 0, 0, 27, NULL, 0, 2, 27, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (82, 'Vaninahahaaah !', 1, 0, '', 'simple', '', 0, 0, -1, NULL, 0, -1, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (83, 'Lève la main', 1, 0, 'self', 'scripted', '', 0, 0, -1, 'attack_raise_hand_question', 1, 2, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (84, 'Lève la main', 1, 0, 'self', 'scripted', '', 0, 0, -1, 'attack_raise_hand_heal', 1, 2, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (85, 'Lève la main', 1, 0, 'self', 'scripted', '', 0, 0, -1, 'attack_raise_hand_note', 1, 2, -1, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (86, 'Débile', 0, 0, 'self', 'simple', '', 0, 0, 3, NULL, 0, 3, 3, '');", _
        "INSERT INTO student_attacks (id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, cooldown, target_not_etat, cast_condition) VALUES (87, 'Dans la lune', 0, 0, 'self', 'simple', '', 0, 0, 24, NULL, 0, 2, 24, '');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion student_attacks")
EndFunc

Func Save_EnsureCharacterAttacks()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS character_attacks (" & _
            "character_id INTEGER NOT NULL, " & _
            "attack_id INTEGER NOT NULL, " & _
            "weight INTEGER NOT NULL, " & _
            "PRIMARY KEY(character_id, attack_id))")
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS common_attacks (" & _
            "attack_id INTEGER PRIMARY KEY, " & _
            "weight INTEGER NOT NULL)")
    ; Attaques qu'un etat donne a l'eleve qui le porte (Data, methode 4723) :
    ; Endormi donne Ronflement, Discute donne Papote. Elles s'ajoutent a sa table
    ; tant que l'etat tient, sauf s'il a deja l'attaque (issue #1214).
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS etat_attacks (" & _
            "etat_id INTEGER NOT NULL, " & _
            "attack_id INTEGER NOT NULL, " & _
            "weight INTEGER NOT NULL, " & _
            "PRIMARY KEY(etat_id, attack_id))")
    _SQLite_Exec($g_hSaveDb, "INSERT INTO etat_attacks (etat_id, attack_id, weight) VALUES (0, 72, 16), (21, 55, 14);")

    Local $aSql[44] = [ _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (0, 45, 2), (0, 83, 3), (0, 62, 8);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (1, 83, 4), (1, 84, 1), (1, 70, 10);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (2, 30, 4), (2, 57, 16), (2, 48, 10), (2, 42, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (3, 71, 4), (3, 11, 12), (3, 75, 16), (3, 1, 10), (3, 21, 10);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (4, 14, 16), (4, 71, 11), (4, 11, 8), (4, 5, 4);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (5, 17, 14), (5, 55, 8), (5, 10, 7), (5, 87, 2), (5, 84, 4);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (6, 77, 8), (6, 14, 10);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (7, 65, 16), (7, 70, 8), (7, 32, 10), (7, 73, 20), (7, 12, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (8, 83, 14), (8, 44, 10), (8, 85, 3), (8, 55, 6);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (9, 67, 12), (9, 40, 16), (9, 39, 5), (9, 69, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (10, 10, 6), (10, 50, 6), (10, 27, 4);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (11, 18, 20), (11, 43, 12), (11, 48, 6), (11, 65, 20);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (12, 83, 5), (12, 84, 2), (12, 57, 1), (12, 19, 12), (12, 41, 8);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (13, 54, 15);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (14, 59, 12), (14, 64, 8), (14, 62, 10), (14, 53, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (15, 31, 14), (15, 6, 12), (15, 5, 10), (15, 49, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (16, 81, 12), (16, 36, 18), (16, 84, 4), (16, 16, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (17, 70, 10), (17, 11, 10), (17, 27, 12), (17, 76, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (18, 45, 12), (18, 70, 6), (18, 52, 8);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (19, 63, 6), (19, 15, 16);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (20, 70, 16), (20, 19, 12), (20, 38, 8);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (21, 1, 6), (21, 5, 14);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (22, 1, 12), (22, 58, 5), (22, 18, 8), (22, 21, 10), (22, 81, 4);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (23, 83, 12), (23, 70, 10), (23, 67, 6), (23, 74, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (24, 27, 14), (24, 38, 14), (24, 45, 5);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (25, 55, 3), (25, 50, 8), (25, 83, 3), (25, 84, 2), (25, 62, 12);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (26, 5, 16), (26, 23, 4), (26, 84, 3), (26, 3, 10);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (27, 55, 6), (27, 83, 3), (27, 84, 1), (27, 14, 7);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (28, 19, 4), (28, 38, 14), (28, 67, 18), (28, 25, 6), (28, 77, 12);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (29, 52, 8), (29, 29, 16), (29, 51, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (30, 45, 3), (30, 25, 1), (30, 55, 5), (30, 11, 14);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (31, 10, 16), (31, 48, 2), (31, 45, 3);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (32, 44, 14), (32, 25, 14), (32, 11, 8), (32, 80, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (33, 5, 10), (33, 41, 12), (33, 22, 12);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (34, 38, 8), (34, 8, 16), (34, 50, 14), (34, 37, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (35, 75, 14), (35, 5, 10), (35, 55, 6), (35, 79, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (36, 13, 8), (36, 26, 6), (36, 70, 8), (36, 28, 14);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (37, 10, 16), (37, 30, 12), (37, 3, 8);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (38, 45, 7), (38, 21, 12), (38, 70, 6), (38, 47, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (39, 23, 10), (39, 86, 10), (39, 38, 6), (39, 25, 4), (39, 2, -1);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (40, 14, 12), (40, 11, 8), (40, 67, 6), (40, 55, 12);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (41, 21, 14), (41, 67, 10), (41, 83, 6);", _
        "INSERT INTO character_attacks (character_id, attack_id, weight) VALUES (42, 30, 10), (42, 3, 16), (42, 57, 6), (42, 65, 4);", _
        "INSERT INTO common_attacks (attack_id, weight) VALUES (73, 1), (83, 3), (85, 1), (33, 8);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion character_attacks")
EndFunc

Func Save_EnsureStudentFirstNames()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS prenoms (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "sexe INTEGER NOT NULL" & _
            ")")

    Local $aSql = [ _
        "INSERT INTO prenoms (id, name, sexe) VALUES (0,   'Adam', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (1,   'Adele', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (2,   'Agathe', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (3,   'Aïcha', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (4,   'Alexandre', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (5,   'Alexis', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (6,   'Alice', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (7,   'Alizée', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (8,   'Amandine', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (9,   'Anaïs', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (10,  'Andress', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (11,  'Angélique', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (12,  'Anna', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (13,  'Antoine', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (14,  'Apolline', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (15,  'Arthur', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (16,  'Athanase', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (17,  'Aurélien', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (18,  'Barbara', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (19,  'Barnabé', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (20,  'Béatrice', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (21,  'Benjamin', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (22,  'Caïn', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (23,  'Camille', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (24,  'Céleste', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (25,  'Chaima', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (26,  'Charles-Edouard', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (27,  'Charlotte', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (28,  'Chloe', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (29,  'Claire', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (30,  'Clara', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (31,  'Clément', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (32,  'Constance', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (33,  'David', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (34,  'Diego', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (35,  'Domitille', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (36,  'Eglantine', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (37,  'Eleonore', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (38,  'Eliott', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (39,  'Elise', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (40,  'Elsa', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (41,  'Emilie', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (42,  'Emma', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (43,  'Enzo', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (44,  'Esteban', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (45,  'Fanchon', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (46,  'Fanny', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (47,  'Félicie', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (48,  'Félix', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (49,  'François', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (50,  'Gaetan', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (51,  'Georgette', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (52,  'Henri', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (53,  'Hugo', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (54,  'Imane', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (55,  'Inaya', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (56,  'Inès', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (57,  'Jean', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (58,  'Jean-Baptiste', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (59,  'Jeanne', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (60,  'Joachim', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (61,  'Jonathan', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (62,  'Joseph', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (63,  'Joshua', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (64,  'Judas', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (65,  'Julie', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (66,  'Justin', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (67,  'Kenza', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (68,  'Kevin', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (69,  'Kimberley', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (70,  'Lenny', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (71,  'Léon', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (72,  'Lili', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (73,  'Loïc', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (74,  'Lou', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (75,  'Louis', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (76,  'Louise', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (77,  'Louna', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (78,  'Lucas', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (79,  'Maélys', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (80,  'Margot', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (81,  'Marie', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (82,  'Marie-Charlotte', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (83,  'Marie-Lou', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (84,  'Marine', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (85,  'Marius', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (86,  'Mathieu', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (87,  'Mathilde', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (88,  'Maxime', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (89,  'Maya', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (90,  'Mehdi', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (91,  'Melinda', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (92,  'Mélissa', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (93,  'Mia', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (94,  'Mohamed', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (95,  'Myriam', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (96,  'Naomie', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (97,  'Nathan', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (98,  'Nicolas', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (99,  'Oscar', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (100, 'Paul', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (101, 'Pauline', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (102, 'Philippine', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (103, 'Pierre', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (104, 'Raoul', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (105, 'Raphael', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (106, 'Rémi', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (107, 'Robin', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (108, 'Romeo', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (109, 'Rose', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (110, 'Samuel', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (111, 'Sébastien', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (112, 'Sofia', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (113, 'Stella', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (114, 'Suzette', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (115, 'Tess', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (116, 'Théo', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (117, 'Thomas', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (118, 'Tiago', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (119, 'Tom', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (120, 'Valentin', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (121, 'Valentine', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (122, 'Victoria', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (123, 'Vincent', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (124, 'Violette', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (125, 'Yann', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (126, 'Yasmine', 1);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (127, 'Yassine', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (128, 'Zlatan', 0);", _
        "INSERT INTO prenoms (id, name, sexe) VALUES (129, 'Zoé', 1);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion prenoms")
EndFunc

Func Save_EnsureStudentLastNames()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS noms (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL" & _
            ")")

    Local $aSql[57] = [ _
        "INSERT INTO noms (id, name) VALUES (0, 'Allanzot');", _
        "INSERT INTO noms (id, name) VALUES (1, 'Barichet');", _
        "INSERT INTO noms (id, name) VALUES (2, 'Béluchon');", _
        "INSERT INTO noms (id, name) VALUES (3, 'Blake');", _
        "INSERT INTO noms (id, name) VALUES (4, 'Blondin');", _
        "INSERT INTO noms (id, name) VALUES (5, 'Boulagne');", _
        "INSERT INTO noms (id, name) VALUES (6, 'Boulanger');", _
        "INSERT INTO noms (id, name) VALUES (7, 'Boulay');", _
        "INSERT INTO noms (id, name) VALUES (8, 'Boulet');", _
        "INSERT INTO noms (id, name) VALUES (9, 'Boulon');", _
        "INSERT INTO noms (id, name) VALUES (10, 'Boussion');", _
        "INSERT INTO noms (id, name) VALUES (11, 'Bragoche');", _
        "INSERT INTO noms (id, name) VALUES (12, 'Breloque');", _
        "INSERT INTO noms (id, name) VALUES (13, 'Cajoux');", _
        "INSERT INTO noms (id, name) VALUES (14, 'Carmack');", _
        "INSERT INTO noms (id, name) VALUES (15, 'Chelou');", _
        "INSERT INTO noms (id, name) VALUES (16, 'Chérasse');", _
        "INSERT INTO noms (id, name) VALUES (17, 'Chikiboum');", _
        "INSERT INTO noms (id, name) VALUES (18, 'Collet');", _
        "INSERT INTO noms (id, name) VALUES (19, 'D''Argentot');", _
        "INSERT INTO noms (id, name) VALUES (20, 'Dechavalle');", _
        "INSERT INTO noms (id, name) VALUES (21, 'Delaporte');", _
        "INSERT INTO noms (id, name) VALUES (22, 'Dervoire');", _
        "INSERT INTO noms (id, name) VALUES (23, 'Duflot');", _
        "INSERT INTO noms (id, name) VALUES (24, 'Dugenoux');", _
        "INSERT INTO noms (id, name) VALUES (25, 'Dugland');", _
        "INSERT INTO noms (id, name) VALUES (26, 'Du Gouellec');", _
        "INSERT INTO noms (id, name) VALUES (27, 'Dulnet');", _
        "INSERT INTO noms (id, name) VALUES (28, 'Dumas');", _
        "INSERT INTO noms (id, name) VALUES (29, 'Farinoux');", _
        "INSERT INTO noms (id, name) VALUES (30, 'Fasol');", _
        "INSERT INTO noms (id, name) VALUES (31, 'Glandu');", _
        "INSERT INTO noms (id, name) VALUES (32, 'Gordon');", _
        "INSERT INTO noms (id, name) VALUES (33, 'Grolard');", _
        "INSERT INTO noms (id, name) VALUES (34, 'Gromeau');", _
        "INSERT INTO noms (id, name) VALUES (35, 'Gromelin');", _
        "INSERT INTO noms (id, name) VALUES (36, 'Gromollard');", _
        "INSERT INTO noms (id, name) VALUES (37, 'Humbert');", _
        "INSERT INTO noms (id, name) VALUES (38, 'Ingénu');", _
        "INSERT INTO noms (id, name) VALUES (39, 'Labute');", _
        "INSERT INTO noms (id, name) VALUES (40, 'Lebrun');", _
        "INSERT INTO noms (id, name) VALUES (41, 'Legaffeur');", _
        "INSERT INTO noms (id, name) VALUES (42, 'Lemol');", _
        "INSERT INTO noms (id, name) VALUES (43, 'Leroux');", _
        "INSERT INTO noms (id, name) VALUES (44, 'Malfait');", _
        "INSERT INTO noms (id, name) VALUES (45, 'Marcelin');", _
        "INSERT INTO noms (id, name) VALUES (46, 'Molart');", _
        "INSERT INTO noms (id, name) VALUES (47, 'Molasse');", _
        "INSERT INTO noms (id, name) VALUES (48, 'Monsallot');", _
        "INSERT INTO noms (id, name) VALUES (49, 'Pagny');", _
        "INSERT INTO noms (id, name) VALUES (50, 'Poulolo');", _
        "INSERT INTO noms (id, name) VALUES (51, 'Ratinier');", _
        "INSERT INTO noms (id, name) VALUES (52, 'Renaud');", _
        "INSERT INTO noms (id, name) VALUES (53, 'Soulard');", _
        "INSERT INTO noms (id, name) VALUES (54, 'Strauss');", _
        "INSERT INTO noms (id, name) VALUES (55, 'Van Damme');", _
        "INSERT INTO noms (id, name) VALUES (56, 'Yahiaoui');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion noms")
EndFunc

Func Save_EnsureSkillAvailability()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS skill_availability (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "skill_id INTEGER NOT NULL, " & _
            "context TEXT NOT NULL, " & _
            "availability_mode TEXT NOT NULL, " & _
            "slot_group TEXT NOT NULL, " & _
            "trigger_key TEXT NULL, " & _
            "condition_key TEXT NULL, " & _
            "priority INTEGER NOT NULL DEFAULT 0, " & _
            "enabled INTEGER NOT NULL DEFAULT 1" & _
            ")")

    Local $aSql[86] = [ _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (1,  'event',          'event_triggered', 'event_actions',      'student_hand_raised', 'teacher_turn',       10, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (2,  'event',          'event_triggered', 'event_actions',      'student_answer_requested', 'teacher_turn',       20, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (10, 'event',          'event_triggered', 'event_actions',      'object_on_ground', 'teacher_turn',       30, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (6,  'in_class',       'fixed_every_turn', 'course_actions',     NULL, 'teacher_turn',       10, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (7,  'in_class',       'fixed_every_turn', 'course_actions',     NULL, 'teacher_turn',       20, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (11, 'in_class',       'fixed_every_turn', 'course_actions',     NULL, 'no_item_stock',      30, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (12, 'in_class',       'fixed_every_turn', 'course_actions',     NULL, 'teacher_turn',       40, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (13, 'in_class',       'fixed_every_turn', 'course_actions',     NULL, 'teacher_turn',       50, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (0,  'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       10, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (3,  'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       20, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (4,  'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       30, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (5,  'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       40, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (8,  'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       50, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (9,  'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       60, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (14, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       70, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (15, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       80, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (16, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',       90, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (17, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      100, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (18, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      110, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (19, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      120, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (20, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      130, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (21, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      140, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (22, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      150, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (23, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      160, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (24, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      170, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (25, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      180, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (26, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      190, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (27, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      200, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (28, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      210, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (29, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      220, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (30, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      230, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (31, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      240, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (32, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      250, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (33, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      260, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (34, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      270, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (35, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      280, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (36, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      290, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (37, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      300, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (38, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      310, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (39, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      320, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (40, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      330, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (41, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      340, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (42, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      350, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (43, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      360, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (44, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      370, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (45, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      380, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (46, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      390, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (47, 'in_class',       'random_hand',      'course_skills',      NULL, 'teacher_turn',      400, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (48, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       10, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (49, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       20, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (50, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       30, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (51, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       40, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (52, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       50, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (53, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       60, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (54, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       70, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (55, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       80, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (56, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',       90, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (57, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      100, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (58, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      110, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (59, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      120, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (60, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      130, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (61, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      140, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (62, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      150, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (63, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      160, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (64, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      170, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (65, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      180, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (66, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      190, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (67, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      200, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (68, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      210, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (69, 'in_class',       'favorite_granted', 'favorite_actions',   'favorite_selected', 'has_favorite',      220, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (70, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, 'teacher_lounge',     10, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (71, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, 'teacher_lounge',     20, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (72, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, 'teacher_lounge',     30, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (73, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, 'teacher_lounge',     40, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (75, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, 'teacher_lounge',     50, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (77, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, 'teacher_lounge',     60, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (82, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, NULL,                 70, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (84, 'teacher_lounge', 'fixed_every_turn', 'offclass_skills',    NULL, 'has_xmas_gift',      80, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (80, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, 'home',               10, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (78, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, 'home',               20, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (81, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, 'home',               30, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (79, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, 'home',               40, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (76, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, 'home',               50, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (77, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, 'home',               60, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (83, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, NULL,                 70, 1);", _
		"INSERT INTO skill_availability (skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled) VALUES (85, 'home',           'fixed_every_turn', 'offclass_skills',    NULL, 'has_xmas_gift',      80, 1);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion skill_availability")
EndFunc

Func Save_EnsureSkillUnlocks()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS skill_unlocks (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "skill_id INTEGER NOT NULL, " & _
            "unlock_type TEXT NOT NULL, " & _
            "unlock_value INTEGER NOT NULL DEFAULT 1, " & _
            "enabled INTEGER NOT NULL DEFAULT 1" & _
            ")")

    Local $aSql[53] = [ _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (0, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (3, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (4, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (5, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (8, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (9, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (6, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (7, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (10, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (11, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (12, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (13, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (1, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (2, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (70, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (71, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (72, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (73, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (82, 'default', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (14, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (15, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (16, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (17, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (18, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (19, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (20, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (21, 'variant', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (22, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (23, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (24, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (25, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (26, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (27, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (28, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (29, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (30, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (31, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (32, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (33, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (34, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (35, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (36, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (37, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (38, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (39, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (40, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (41, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (42, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (43, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (44, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (45, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (46, 'choice', 1, 1);", _
        "INSERT INTO skill_unlocks (skill_id, unlock_type, unlock_value, enabled) VALUES (47, 'choice', 1, 1);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion skill_unlocks")
EndFunc

Func Save_EnsureSkillEffects()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS skill_effects (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "skill_id INTEGER NOT NULL, " & _
            "timing TEXT NOT NULL, " & _
            "target TEXT NOT NULL, " & _
            "effect_type TEXT NOT NULL, " & _
            "stat TEXT NULL, " & _
            "operator TEXT NULL, " & _
            "value INTEGER NOT NULL DEFAULT 0, " & _
            "duration INTEGER NOT NULL DEFAULT -1, " & _
            "condition_key TEXT NULL, " & _
            "extra TEXT NULL" & _
            ")")

    Local $aSql[77] = [ _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (0, 'on_use', 'selected', 'stat', 'life', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (3, 'on_use', 'selected', 'stat', 'boredom', 'sub', 5, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (4, 'on_use', 'selected', 'stat', 'life2', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (5, 'on_use', 'selected', 'stat', 'life', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (8, 'on_use', 'selected', 'remove_recent_negative', NULL, NULL, 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (8, 'on_use', 'selected', 'stat', 'boredom', 'sub', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (9, 'on_use', 'selected', 'stat', 'life', 'sub', 4, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (14, 'on_use', 'selected', 'stat', 'life', 'sub', 5, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (15, 'on_use', 'selected', 'defeat_neighbors_state', NULL, NULL, 4, -1, NULL, '22');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (16, 'on_use', 'selected', 'stat', 'boredom', 'sub', 5, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (17, 'on_use', 'selected', 'stat', 'boredom', 'sub', 5, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (17, 'on_use', 'selected', 'add_state', 'state_id', 'set', 22, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (18, 'on_use', 'selected', 'stat', 'life', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (19, 'on_use', 'selected', 'stat', 'life', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (19, 'on_use', 'anchor', 'anchor_life', NULL, NULL, 3, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (20, 'on_use', 'selected', 'remove_recent_negative', NULL, NULL, 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (20, 'on_use', 'selected', 'stat', 'boredom', 'sub', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (20, 'on_use', 'self', 'stat', 'self_control', 'add', 3, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (21, 'on_use', 'selected', 'remove_recent_negative', NULL, NULL, 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (21, 'on_use', 'selected', 'stat', 'boredom', 'sub', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (22, 'on_use', 'selected', 'stat', 'boredom', 'set', 0, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (22, 'on_use', 'selected', 'stat', 'life', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (23, 'on_use', 'all_students', 'add_state', 'state_id', 'set', 38, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (24, 'on_use', 'selected', 'add_state', 'state_id', 'set', 39, 3, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (25, 'on_use', 'all_students', 'clear_negative_then_random_boredom', NULL, NULL, 25, -1, NULL, '1');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (26, 'on_use', 'selected', 'negative_life2_else_life', NULL, NULL, 3, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (28, 'on_use', 'selected', 'life2_to_self_control_from_boredom', NULL, NULL, 3, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (29, 'on_use', 'selected', 'add_state', 'state_id', 'set', 25, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (31, 'on_use', 'selected', 'stat', 'life2', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (32, 'on_use', 'selected', 'math_whiz', NULL, NULL, 0, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (33, 'on_use', 'selected', 'remove_recent_negative', NULL, NULL, 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (33, 'on_use', 'selected', 'stat', 'boredom', 'sub', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (34, 'on_use', 'all_students', 'stat', 'boredom', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (35, 'on_use', 'selected', 'add_state', 'state_id', 'set', 22, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (36, 'on_use', 'selected', 'defeat_grade_bonus', NULL, NULL, 3, -1, NULL, '0.5');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (37, 'on_use', 'selected', 'stat', 'life', 'sub', 3, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (38, 'on_use', 'selected', 'stat', 'life', 'sub', 3, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (39, 'on_use', 'selected', 'stat', 'life', 'sub', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (40, 'on_use', 'selected', 'add_state', 'state_id', 'set', 23, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (40, 'on_use', 'selected', 'stat', 'boredom', 'sub', 4, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (41, 'on_use', 'selected', 'life2_to_self_control', NULL, NULL, 3, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (42, 'on_use', 'selected', 'remove_recent_negative', NULL, NULL, 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (42, 'on_use', 'selected', 'stat', 'boredom', 'sub', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (43, 'on_use', 'selected', 'defeat_grade_bonus', NULL, NULL, 1, -1, NULL, '1.5');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (44, 'on_use', 'selected', 'add_state', 'state_id', 'set', 30, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (45, 'on_use', 'selected', 'add_state', 'state_id', 'set', 33, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (46, 'on_use', 'selected', 'defeat_neighbors_state', NULL, NULL, 4, -1, NULL, '22');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (47, 'on_use', 'selected', 'boredom_state_if_had', NULL, NULL, 5, -1, NULL, '22');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (48, 'on_use', 'self', 'stat', 'self_control', 'add', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (49, 'on_use', 'selected', 'stat', 'boredom', 'sub', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (50, 'on_use', 'selected', 'stat', 'boredom', 'add', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (50, 'on_use', 'self', 'stat', 'self_control', 'add', 2, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (51, 'on_use', 'selected', 'stat', 'life', 'sub', 1, -1, NULL, 'no_bonus');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (52, 'on_use', 'selected', 'add_state', 'state_id', 'set', 17, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (53, 'on_use', 'selected', 'add_state', 'state_id', 'set', 36, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (54, 'on_use', 'self', 'reroll_hand', NULL, NULL, 0, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (55, 'on_use', 'selected', 'add_state', 'state_id', 'set', 35, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (56, 'on_use', 'all_students', 'wake_sleeping_students', NULL, NULL, 22, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (57, 'on_use', 'selected', 'add_state', 'state_id', 'set', 23, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (58, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 6, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (58, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 5, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (58, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 14, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (58, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 13, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (58, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 11, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (59, 'on_use', 'all_students', 'advance_to_front', NULL, NULL, 0, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (60, 'on_use', 'selected', 'add_state', 'state_id', 'set', 15, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (61, 'on_use', 'selected', 'defeat_xp_bonus', NULL, NULL, 2, -1, NULL, '1');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (62, 'on_use', 'selected', 'stat', 'boredom', 'set', 0, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (62, 'on_use', 'selected', 'add_state', 'state_id', 'set', 7, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (64, 'on_use', 'self', 'add_state', 'state_id', 'set', 40, 3, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (65, 'on_use', 'selected', 'exclude', NULL, NULL, 0, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (66, 'on_use', 'selected', 'transfer_boredom', NULL, NULL, 0, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (67, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (68, 'on_use', 'selected', 'remove_recent_negative_then_boredom', NULL, NULL, 2, -1, NULL, '1');", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (69, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 21, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (69, 'on_use', 'selected', 'remove_state', 'state_id', 'set', 1, -1, NULL, NULL);", _
        "INSERT INTO skill_effects (skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra) VALUES (69, 'on_use', 'selected', 'add_state', 'state_id', 'set', 37, -1, NULL, NULL);" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion skill_effects")
EndFunc

Func Save_EnsurePassiveSkills()
    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS passive_skills (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "desc TEXT NOT NULL, " & _
            "logic_key TEXT NOT NULL, " & _
            "value INTEGER NOT NULL DEFAULT 0, " & _
            "asset_path TEXT NOT NULL" & _
            ")")

    Local $aSql[39] = [ _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (0,  'Coup critique amélioré',              'crit_chance_up',         2, 'images/skills/passive/0.png',  'Chances d''obtenir un coup critique améliorées (les dégâts de votre action sont doublés).');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (1,  'Coup critique amélioré niv 2',        'crit_chance_up',         2, 'images/skills/passive/1.png',  'Chances d''obtenir un coup critique améliorées (les dégâts de votre action sont doublés).');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (2,  'Coup critique amélioré niv 3',        'crit_chance_up',         2, 'images/skills/passive/2.png',  'Chances d''obtenir un coup critique améliorées (les dégâts de votre action sont doublés).');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (3,  'Self-control amélioré',               'self_control_max_add',   3, 'images/skills/passive/3.png',  'Votre total de self-control augmente de 3 points.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (4,  'Self-control amélioré niv 2',         'self_control_max_add',   3, 'images/skills/passive/4.png',  'Votre total de self-control augmente de 3 points.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (5,  'Self-control amélioré niv 3',         'self_control_max_add',   3, 'images/skills/passive/5.png',  'Votre total de self-control augmente de 3 points.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (6,  'Self-control amélioré niv 4',         'self_control_max_add',   3, 'images/skills/passive/6.png',  'Votre total de self-control augmente de 3 points.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (7,  'Self-control amélioré niv 5',         'self_control_max_add',   3, 'images/skills/passive/7.png',  'Votre total de self-control augmente de 3 points.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (9,  'Crainte',                             'negative_state_fade_up', 1, 'images/skills/passive/9.png',  'Les états ''Mort de rire'', ''Dissipé'' et ''Largué'' ont plus de chance de disparaître à chaque tour.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (10, 'Fin gourmet',                         'heal_item_boost_pct',   10, 'images/skills/passive/10.png', 'Vos objets de soin sont 10% plus efficaces.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (11, 'Fin gourmet niv 2',                   'heal_item_boost_pct',   10, 'images/skills/passive/11.png', 'Vos objets de soin sont 10% plus efficaces.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (12, 'Orateur',                             'answer_cost_reduction',  1, 'images/skills/passive/12.png', 'Répondre à une question d''un élève vous coûte 1 point de self-control en moins (avec un minimum de 1).');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (13, 'Acheteur redouté',                    'buy_price_discount_pct', 5, 'images/skills/passive/13.png', 'Le prix d''achat des objets est réduit de 5%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (14, 'Acheteur redouté niv 2',              'buy_price_discount_pct', 5, 'images/skills/passive/14.png', 'Le prix d''achat des objets est réduit de 5%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (15, 'Détente améliorée',                   'offclass_gain_up',       2, 'images/skills/passive/15.png', 'Vous gagnez plus de self-control et d''expérience avec vos actions d''inter-cours.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (16, 'Détente améliorée niv 2',             'offclass_gain_up',       2, 'images/skills/passive/16.png', 'Vous gagnez plus de self-control et d''expérience avec vos actions d''inter-cours.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (17, 'Détente améliorée niv 3',             'offclass_gain_up',       2, 'images/skills/passive/17.png', 'Vous gagnez plus de self-control et d''expérience avec vos actions d''inter-cours.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (18, 'Twinoïde vitaminée',                  'twinoid_upgrade',        1, 'images/skills/passive/18.png', 'Vos Twinoïdes agissent pendant 2 tours : +2 points de dégâts le premier tour, +1 point de dégât le second.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (19, 'Potion de soin améliorée',            'batoit_upgrade',         1, 'images/skills/passive/19.png', 'Vos verres de Batoit deviennent des bouteilles de Batoit, plus efficaces.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (20, 'Potion de soin améliorée niv 2',      'batoit_upgrade',         2, 'images/skills/passive/20.png', 'Vos bouteilles de Batoit deviennent des jerrycans de Batoit, plus efficaces.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (21, 'Horloge trafiquée',                   'extra_turn',             1, 'images/skills/passive/21.png', 'Un tour de jeu supplémentaire à chaque cours.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (22, 'Horloge trafiquée niv 2',             'extra_turn',             1, 'images/skills/passive/22.png', 'Un tour de jeu supplémentaire à chaque cours.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (23, 'Bonne mémoire',                       'extra_action_draw',      1, 'images/skills/passive/23.png', 'Une action supplémentaire tirée au hasard à chaque tour.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (24, 'Bonne mémoire niv 2',                 'extra_action_draw',      1, 'images/skills/passive/24.png', 'Une action supplémentaire tirée au hasard à chaque tour.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (25, 'Classe supplémentaire',               'extra_class_choice',     1, 'images/skills/passive/25.png', '+1 classe disponible quand vous choisissez une nouvelle mission');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (26, 'Classe supplémentaire niv 2',         'extra_class_choice',     1, 'images/skills/passive/26.png', '+1 classe disponible quand vous choisissez une nouvelle mission');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (27, 'Dossiers du psy',                     'reveal_students',        2, 'images/skills/passive/27.png', 'Les informations de 2 élèves sont révélées lors de la sélection de mission.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (28, 'Dossiers du psy niv 2',               'reveal_students',        3, 'images/skills/passive/28.png', 'Les informations de 3 élèves supplémentaires sont révélées lors de la sélection de mission.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (29, 'Dossiers du psy niv 3',               'reveal_students',        3, 'images/skills/passive/29.png', 'Les informations de 3 élèves supplémentaires sont révélées lors de la sélection de mission.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (30, 'Dossiers du psy niv 4',               'reveal_students',       -1, 'images/skills/passive/30.png', 'Les informations de tous les " & @LF & "élèves sont révélées lors de la sélection de mission.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (31, 'Résistance améliorée',                'damage_resist_pct',      2, 'images/skills/passive/31.png', 'Votre chance de résister aux dégâts des élèves augmente de 2%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (32, 'Résistance améliorée niv 2',          'damage_resist_pct',      2, 'images/skills/passive/32.png', 'Votre chance de résister aux dégâts des élèves augmente de 2%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (33, 'Résistance améliorée niv 3',          'damage_resist_pct',      2, 'images/skills/passive/33.png', 'Votre chance de résister aux dégâts des élèves augmente de 2%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (34, 'Résistance améliorée niv 4',          'damage_resist_pct',      2, 'images/skills/passive/34.png', 'Votre chance de résister aux dégâts des élèves augmente de 2%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (35, 'Résistance améliorée niv 5',          'damage_resist_pct',      2, 'images/skills/passive/35.png', 'Votre chance de résister aux dégâts des élèves augmente de 2%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (36, 'Résistance améliorée niv 6',          'damage_resist_pct',      2, 'images/skills/passive/36.png', 'Votre chance de résister aux dégâts des élèves augmente de 2%.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (37, 'Magnétisme',                          'item_bring_chance_pct', 15, 'images/skills/passive/37.png', '+15% de chance que les élèves apportent des objets en cours.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (38, 'Magnétisme niv 2',                    'item_bring_chance_pct', 15, 'images/skills/passive/38.png', '+15% de chance que les élèves apportent des objets en cours.');", _
        "INSERT INTO passive_skills (id, name, logic_key, value, asset_path, desc) VALUES (39, 'Assistant bonus',                     'extra_assistant',        1, 'images/skills/passive/39.png', 'Un assistant supplémentaire disponible en inter-cours.');" _
    ]

    Save_ExecuteSqlArray($aSql, "insertion passive_skills")
EndFunc

Func Save_ExecuteSqlArray(ByRef $aSql, $sContext = "execution SQL")
    _SQLite_Exec($g_hSaveDb, "BEGIN TRANSACTION;")

    For $i = 0 To UBound($aSql) - 1
        Local $iRet = _SQLite_Exec($g_hSaveDb, $aSql[$i])
        If $iRet <> $SQLITE_OK Then
            ConsoleWrite("Erreur " & $sContext & " index=" & $i & " code=" & $iRet & @CRLF)
            _SQLite_Exec($g_hSaveDb, "ROLLBACK;")
            Exit 1
        EndIf
    Next

    _SQLite_Exec($g_hSaveDb, "COMMIT;")
EndFunc

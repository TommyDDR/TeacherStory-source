#include-once
#include "SaveDb.au3"

Func Save_EnsureSchema()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS teacher (" & _
            "slot INTEGER PRIMARY KEY, " & _
            "level INTEGER NOT NULL, " & _
            "skill_count INTEGER NOT NULL, " & _
            "hp INTEGER NOT NULL, " & _
            "hp_max INTEGER NOT NULL, " & _
            "drink_type INTEGER NOT NULL DEFAULT 0, " & _
            "prof_glow_active INTEGER NOT NULL DEFAULT 0, " & _
            "pill_count INTEGER NOT NULL DEFAULT 0, " & _
            "swap_action_cooldown INTEGER NOT NULL DEFAULT 0, " & _
            "turn_elapsed INTEGER NOT NULL, " & _
            "turn_max INTEGER NOT NULL, " & _
            "prof_x REAL NOT NULL, " & _
            "prof_y REAL NOT NULL, " & _
            "item_heal INTEGER NOT NULL, " & _
            "item_eponge INTEGER NOT NULL, " & _
            "item_twinoide INTEGER NOT NULL, " & _
            "skill_unlocks TEXT NOT NULL, " & _
            "skill_hand TEXT NOT NULL DEFAULT '-1,-1,-1', " & _
            "collectibles TEXT NOT NULL, " & _
            "staff_room_deadline TEXT NOT NULL DEFAULT '')")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS classroom_tables (" & _
            "save_index INTEGER PRIMARY KEY, " & _
            "row_idx INTEGER NOT NULL, " & _
            "col_idx INTEGER NOT NULL, " & _
            "occupant INTEGER NOT NULL)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS classroom_students (" & _
            "save_index INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "character TEXT NOT NULL, " & _
            "skill TEXT NOT NULL, " & _
            "skill_desc TEXT NOT NULL, " & _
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
            "top_tint INTEGER NOT NULL)")

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS classroom_student_states (" & _
            "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
            "student_index INTEGER NOT NULL, " & _
            "etat_id INTEGER NOT NULL, " & _
            "source_id INTEGER NOT NULL DEFAULT -1, " & _
            "remaining_turns INTEGER NOT NULL DEFAULT -1, " & _
            "stacks INTEGER NOT NULL DEFAULT 1, " & _
            "flags TEXT NOT NULL DEFAULT '')")
    Save_EnsureBasicDatas()
EndFunc

Func Save_EnsureBasicDatas()
    Save_EnsureEtats()
    Save_EnsureEtatsEffets()
EndFunc

Func Save_EnsureEtats()
    If Save_TableExists("etats") Then Return

    _SQLite_Exec($g_hSaveDb, "CREATE TABLE IF NOT EXISTS etats (" & _
            "id INTEGER PRIMARY KEY, " & _
            "name TEXT NOT NULL, " & _
            "desc TEXT NOT NULL, " & _
            "type INTEGER NOT NULL, " & _
            "logic_mode TEXT NOT NULL, " & _
            "logic_key TEXT NULL" & _
            ")")

    Local $aSql[37] = [ _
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
        "INSERT INTO etats (id, name, desc, type, logic_mode, logic_key) VALUES (36, 'Ramollo', 'Les dégâts de l''élève sont réduits de 1.', 1, 'simple', NULL);" _
  ]

    Save_ExecuteSqlArray($aSql, "insertion etat")
EndFunc

Func Save_EnsureEtatsEffets()
    If Save_TableExists("etat_effets") Then Return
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

    Local $aSql[43] = [ _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (0, 'passive', 'flag', 'self', 'untargetable', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (0, 'passive', 'flag', 'self', 'insensible', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (1, 'turn_start', 'periodic_stat', 'teacher', 'self_control', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (2, 'on_knowledge_gain', 'periodic_stat', 'teacher', 'self_control', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (3, 'passive', 'stat_flat', 'self', 'damage_taken', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (4, 'passive', 'flag', 'self', 'fast_turn_rate', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (5, 'passive', 'flag', 'self', 'untargetable', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (5, 'passive', 'flag', 'self', 'insensible', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (6, 'passive', 'flag', 'self', 'untargetable', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (6, 'passive', 'flag', 'self', 'insensible', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (7, 'passive', 'stat_flat', 'self', 'damage_dealt', 'add', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (7, 'passive', 'flag', 'self', 'fast_turn_rate', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (8, 'turn_start', 'periodic_stat', 'self', 'boredom', 'add', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (9, 'passive', 'flag', 'self', 'untargetable', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (9, 'passive', 'flag', 'self', 'hidden_move', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (10, 'turn_start', 'periodic_stat', 'teacher', 'self_control', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (14, 'passive', 'stat_mult', 'self', 'knowledge_resist', 'mul', 2, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (15, 'on_defeat', 'trigger_bonus', 'self', 'grade', 'add', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (16, 'on_defeat', 'trigger_bonus', 'self', 'grade', 'add', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (17, 'passive', 'stat_flat', 'self', 'damage_dealt', 'set', 0, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (18, 'passive', 'redirect', 'self', 'damage_taken', 'invert', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (19, 'passive', 'flag', 'self', 'grant_special_action', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (20, 'next_knowledge_gain', 'trigger_bonus', 'self', 'knowledge_gain', 'mul', 2, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (21, 'passive', 'stat_mult', 'self', 'knowledge_resist', 'mul', 2, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (22, 'next_knowledge_gain', 'trigger_bonus', 'self', 'life', 'add', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (23, 'next_knowledge_gain', 'trigger_bonus', 'self', 'life', 'add', 2, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (24, 'turn_start', 'periodic_stat', 'self', 'boredom', 'add', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (25, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (25, 'passive', 'flag', 'self', 'untargetable', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (26, 'turn_start', 'periodic_stat', 'teacher', 'self_control', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (27, 'turn_start', 'periodic_stat', 'teacher', 'self_control', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (28, 'turn_start', 'periodic_stat', 'teacher', 'self_control', 'sub', 2, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (29, 'turn_start', 'periodic_stat', 'neighbors', 'boredom', 'add', 1, NULL, NULL, 'random_one');", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (34, 'next_turn', 'flag', 'self', 'violent_attack', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (35, 'passive', 'flag', 'self', 'cannot_act', 'set', 1, 4, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (35, 'on_damage_taken', 'flag', 'self', 'remove_state', 'set', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (36, 'passive', 'stat_flat', 'self', 'damage_dealt', 'sub', 1, NULL, NULL, NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (30, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, 3, NULL, 'scripted_payload_bombe');", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (31, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, 2, NULL, 'scripted_payload_bombe');", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (32, 'turn_start', 'periodic_stat', 'self', 'life', 'sub', 1, 1, NULL, 'scripted_payload_bombe');", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (30, 'on_defeat', 'trigger_bonus', 'neighbors', 'life', 'sub', 2, NULL, 'if_defeated_by_bomb', NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (31, 'on_defeat', 'trigger_bonus', 'neighbors', 'life', 'sub', 2, NULL, 'if_defeated_by_bomb', NULL);", _
        "INSERT INTO etat_effets (etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra) VALUES (32, 'on_defeat', 'trigger_bonus', 'neighbors', 'life', 'sub', 2, NULL, 'if_defeated_by_bomb', NULL);" _
  ]

  Save_ExecuteSqlArray($aSql, "insertion etat_effets")
EndFunc

Func Save_TableExists($sTableName)
    Local $aResult = 0, $iRows = 0, $iCols = 0
    Local $sSql = "SELECT name FROM sqlite_master WHERE type='table' AND name='" & $sTableName & "';"
    Local $iRet = _SQLite_GetTable2d($g_hSaveDb, $sSql, $aResult, $iRows, $iCols)

    If $iRet <> $SQLITE_OK Then
        ConsoleWrite("Erreur verification table: " & $iRet & @CRLF)
        Exit 1
    EndIf

    Return ($iRows > 0)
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

Func Save_QueryHasColumn($sTableName, $sColumnName)
    Local $hQuery = 0
    Local $aRow

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    If _SQLite_Query($g_hSaveDb, "PRAGMA table_info(" & $sTableName & ")", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        If UBound($aRow) > 1 And StringLower(String($aRow[1])) = StringLower($sColumnName) Then
            _SQLite_QueryFinalize($hQuery)
            Return True
        EndIf
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return False
EndFunc

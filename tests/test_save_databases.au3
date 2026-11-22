#include-once
#include "..\src\SaveDb.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests de la separation reference / sauvegarde (issue #1088).
;
; Contrat teste :
;   1. LA REPARTITION : les tables de reference vivent dans la base memoire
;      (main), les tables de progression dans la sauvegarde attachee (save), et
;      aucun nom n'existe dans les deux -- sinon une requete non qualifiee lirait
;      l'une des deux copies sans rien signaler.
;   2. LA PERSISTANCE : une ecriture de progression survit a la fermeture et a
;      la reouverture ; la reference est resemee, sans doublon, a chaque ouverture
;      et n'est jamais ecrite dans la sauvegarde.
;   3. LE CHEMIN : une sauvegarde dans un dossier avec accents et apostrophe
;      s'attache (litteral SQL echappe).
;   4. LA GARDE STATIQUE : toute ecriture SQL du jeu (INSERT, REPLACE, UPDATE,
;      DELETE) vise une table de la sauvegarde. Une ecriture dans une table de
;      reference fonctionnerait le temps d'une partie, puis serait perdue au
;      relancement, en silence.

; Repartition attendue, triee par nom. Ajouter une table = la declarer ici
; aussi : son placement est une decision, pas un detail.
Global Const $TEST_SAVEDB_REFERENCE_TABLES = "assistant_unlocks,assistants,character_attacks,character_pet_skills," & _
        "characters,collection_item_parts,collection_items,common_attacks,course_types,etat_attacks,etat_effets,etat_pose_removes,etat_turn_rules,etats,forum_events,forum_template_posts,forum_templates,forum_tips,home_custom,home_custom_frames,home_levels,items,mission_base_grade_weights," & _
        "mission_class_size_rules,noms,passive_skills,prenoms,ranking_teachers,skill_availability,skill_effects,skill_unlocks," & _
        "skills,student_attacks,teacher_progression,valeurs,xmas_hats"
Global Const $TEST_SAVEDB_PLAYER_TABLES = "app_settings,character_pet_draws,classroom_student_states," & _
        "classroom_students,classroom_tables,collection_items_unlocked,forum_pending,forum_threads,forum_tips_read,hats_unlocked,honor_roll,integrity,mission_bonus_students,mission_objectives," & _
        "mission_offer_objectives,mission_offer_students,mission_offers,mission_students,missions,ranking_scores,ranking_state,records," & _
        "skill_cooldowns,teacher,teacher_active_states,teacher_skill_choices,tutorial_seen"

; Tables du schema $sSchema (hors tables internes sqlite_*), triees, jointes par ",".
Func _Test_SaveDbTables($sSchema)
    Local $aNames[0]
    If _Test_ColumnValues("SELECT name FROM " & $sSchema & ".sqlite_master WHERE type = 'table'" & _
            " AND name NOT LIKE 'sqlite_%' ORDER BY name", $aNames) < 0 Then
        Return "<erreur SQL>"
    EndIf
    Local $sOut = ""
    For $i = 0 To UBound($aNames) - 1
        $sOut &= ($i > 0 ? "," : "") & $aNames[$i]
    Next
    Return $sOut
EndFunc

; Ajoute a $aOut les cibles des ecritures SQL trouvees dans les litteraux de
; chaine de $sCode, au format "fichier:table". Une table vide signale une cible
; construite dynamiquement ("DELETE FROM " & $sTable), donc non verifiable.
Func _Test_SqlWriteTargets($sCode, $sFile, ByRef $aOut)
    Local $aLiterals = StringRegExp($sCode, '"([^"\r\n]*)"', 3)
    If @error Then Return
    For $i = 0 To UBound($aLiterals) - 1
        Local $aHits = StringRegExp($aLiterals[$i], _
                '\b(?:INSERT(?:\s+OR\s+[A-Z]+)?\s+INTO|REPLACE\s+INTO|UPDATE|DELETE\s+FROM)\s*([a-z_.]*)', 3)
        If @error Then ContinueLoop
        For $j = 0 To UBound($aHits) - 1
            ReDim $aOut[UBound($aOut) + 1]
            $aOut[UBound($aOut) - 1] = $sFile & ":" & $aHits[$j]
        Next
    Next
EndFunc

; Parcourt recursivement $sDir et collecte les ecritures SQL de chaque .au3,
; lignes de commentaire exclues. $sSkip : nom de fichier ignore (les seeds).
Func _Test_CollectSqlWrites($sDir, $sRelative, $sSkip, ByRef $aOut)
    Local $hSearch = FileFindFirstFile($sDir & "*")
    If $hSearch = -1 Then Return
    While 1
        Local $sName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        If @extended Then
            _Test_CollectSqlWrites($sDir & $sName & "\", $sRelative & $sName & "\", $sSkip, $aOut)
            ContinueLoop
        EndIf
        If StringRight($sName, 4) <> ".au3" Or $sName = $sSkip Then ContinueLoop

        Local $aLines = StringSplit(StringReplace(FileRead($sDir & $sName), @CRLF, @LF), @LF, 2)
        Local $sCode = ""
        For $i = 0 To UBound($aLines) - 1
            Local $sLine = StringStripWS($aLines[$i], 1)
            If StringLeft($sLine, 1) = ";" Then ContinueLoop
            $sCode &= $sLine & @LF
        Next
        _Test_SqlWriteTargets($sCode, $sRelative & $sName, $aOut)
    WEnd
    FileClose($hSearch)
EndFunc

Func Test_SaveDatabases()
    _Test_Section("Bases reference / sauvegarde (#1088)")
    _Test_OpenSharedSeededDb()

    ; --- 1. Repartition --------------------------------------------------------
    _eq(_Test_SaveDbTables("main"), $TEST_SAVEDB_REFERENCE_TABLES, "main (memoire) = tables de reference")
    _eq(_Test_SaveDbTables("save"), $TEST_SAVEDB_PLAYER_TABLES, "save (savegame.db) = tables de progression")
    ; sqlite_sequence (compteurs AUTOINCREMENT) existe dans chaque base qui en a
    ; besoin : table interne propre a sa base, jamais visee par le jeu.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM main.sqlite_master m JOIN save.sqlite_master s" & _
            " ON s.name = m.name WHERE m.type = 'table' AND m.name NOT LIKE 'sqlite_%'"), 0, "aucune table dans les deux bases")

    ; --- 2/3. Persistance, depuis un chemin avec accents et apostrophe ----------
    ; Connexion dediee : la base partagee est mise de cote puis restauree.
    Local $hShared = $g_hSaveDb
    Local $sDir = @TempDir & "\TeacherStory test " & ChrW(0xC9) & "l" & ChrW(0xE8) & "ve l'" & ChrW(0xE9) & "t" & ChrW(0xE9)
    DirRemove($sDir, 1)
    DirCreate($sDir)
    Local $sSave = $sDir & "\savegame.db"

    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "sauvegarde attachee depuis un dossier avec accents et apostrophe")
    _ok(FileExists($sSave), "savegame.db cree a l'attache")
    Local $iSkills = _Test_Count("skills")
    _ok($iSkills > 0, "reference semee a l'ouverture")
    _SQLite_Exec($g_hSaveDb, "INSERT OR REPLACE INTO app_settings (key, value) VALUES ('test_1088', 'ok');")
    _SQLite_Close($g_hSaveDb)

    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "sauvegarde rouverte")
    _eq(_Test_ScalarText("SELECT value FROM app_settings WHERE key = 'test_1088'"), "ok", "la progression survit a la reouverture")
    _eq(_Test_Count("skills"), $iSkills, "reference resemee sans doublon")
    _eq(_Test_SaveDbTables("save"), $TEST_SAVEDB_PLAYER_TABLES, "rien d'autre que la progression dans le fichier")
    _SQLite_Close($g_hSaveDb)
    $g_hSaveDb = $hShared
    DirRemove($sDir, 1)

    ; --- 4. Garde statique -----------------------------------------------------
    Local $aProbe[0]
    _Test_SqlWriteTargets('$s = "INSERT OR REPLACE INTO skills (id) VALUES (1)" & "DELETE FROM " & $sTable', "sonde", $aProbe)
    _eq(UBound($aProbe) = 2 ? $aProbe[0] & "|" & $aProbe[1] : "", "sonde:skills|sonde:", _
            "la garde detecte une table nommee et une table dynamique")

    Local $aWrites[0]
    _Test_CollectSqlWrites(@ScriptDir & "\..\src\", "", "SaveSchema.au3", $aWrites)
    _ok(UBound($aWrites) > 20, "ecritures SQL du jeu trouvees (" & UBound($aWrites) & ")")
    Local $sPlayer = "," & $TEST_SAVEDB_PLAYER_TABLES & ","
    Local $sBad = ""
    For $i = 0 To UBound($aWrites) - 1
        Local $sTable = StringRegExpReplace(StringMid($aWrites[$i], StringInStr($aWrites[$i], ":", 0, -1) + 1), "^save\.", "")
        If $sTable <> "" And StringInStr($sPlayer, "," & $sTable & ",") Then ContinueLoop
        $sBad &= ($sBad = "" ? "" : ", ") & $aWrites[$i]
    Next
    _eq($sBad, "", "toute ecriture SQL du jeu vise une table de la sauvegarde")
EndFunc

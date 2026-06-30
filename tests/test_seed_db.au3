#include-once
#include "..\src\SaveSchema.au3"
#include "..\src\ProgressionModel.au3"
#include "_assert.au3"

; Tests d'integration sur les donnees de seed : on cree une base temporaire
; fraiche (Save_EnsureSchema), puis on verifie l'integrite des tables seedees et
; la logique de progression. Couvre ce qui n'etait valide qu'en jouant (1139
; INSERT). Necessite sqlite3.dll (cf. _Test_SqliteDllPath, demarre par run_all).

; Chemin de la DLL SQLite (x86/x64) cote src.
Func _Test_SqliteDllPath()
    Return @ScriptDir & "\..\src\" & (@AutoItX64 ? "sqlite3_x64.dll" : "sqlite3.dll")
EndFunc

; Ouvre une base temporaire fraiche et la seed. Retourne son chemin.
Func _Test_OpenSeededDb()
    Local $sDb = @ScriptDir & "\_test_seed.db"
    FileDelete($sDb)
    $g_hSaveDb = _SQLite_Open($sDb)
    Save_EnsureSchema()
    Return $sDb
EndFunc

Func _Test_Count($sTable)
    Local $aRes, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, "SELECT COUNT(*) FROM " & $sTable, $aRes, $iRows, $iCols) <> $SQLITE_OK Then
        Return -1
    EndIf
    Return Int($aRes[1][0])
EndFunc

; Nombre de lignes orphelines : $sChild.$sFk ne correspond a aucun $sParent.id.
Func _Test_Orphans($sChild, $sFk, $sParent)
    Local $aRes, $iRows, $iCols
    Local $sSql = "SELECT COUNT(*) FROM " & $sChild & " WHERE " & $sFk & " NOT IN (SELECT id FROM " & $sParent & ")"
    If _SQLite_GetTable2d($g_hSaveDb, $sSql, $aRes, $iRows, $iCols) <> $SQLITE_OK Then
        Return -1
    EndIf
    Return Int($aRes[1][0])
EndFunc

Func Test_SeedDb()
    _Test_Section("Seed DB")
    Local $sDb = _Test_OpenSeededDb()

    ; Integrite du seed : les tables de donnees sont peuplees.
    _ok(_Test_Count("teacher_progression") >= 40, "teacher_progression >= 40 niveaux")
    _ok(_Test_Count("characters") >= 40, "characters >= 40")
    _ok(_Test_Count("items") > 0, "items peuples")
    _ok(_Test_Count("skills") > 0, "skills peuples")
    _ok(_Test_Count("passive_skills") > 0, "passive_skills peuples")
    _ok(_Test_Count("etats") > 0, "etats peuples")
    _ok(_Test_Count("etat_effets") > 0, "etat_effets peuples")
    _ok(_Test_Count("prenoms") > 0, "prenoms peuples")
    _ok(_Test_Count("noms") > 0, "noms peuples")
    _ok(_Test_Count("valeurs") > 0, "valeurs peuples")
    _ok(_Test_Count("student_attacks") > 0, "student_attacks peuples")
    _ok(_Test_Count("character_attacks") > 0, "character_attacks peuples")
    _ok(_Test_Count("assistants") > 0, "assistants peuples")
    _ok(_Test_Count("course_types") > 0, "course_types peuples")

    ; Progression : valeur connue + monotonie de la courbe d'XP.
    _eq(Progression_GetXpRequiredForLevel(1), 10, "xp requis niveau 1 = 10")
    Local $bMono = True, $iPrev = -1, $iBadLvl = 0
    For $lvl = 1 To 20
        Local $iXp = Progression_GetXpRequiredForLevel($lvl)
        If $iXp <= 0 Then ContinueLoop ; -1 = cap / pas de niveau
        If $iPrev >= 0 And $iXp < $iPrev Then
            $bMono = False
            $iBadLvl = $lvl
        EndIf
        $iPrev = $iXp
    Next
    _ok($bMono, "courbe d'XP croissante (niv 1..20)" & ($bMono ? "" : " cassee au niv " & $iBadLvl))
    _ok(Progression_GetHighestLevel() >= 40, "highest level >= 40")

    ; Integrite referentielle du seed : aucun orphelin (FK pointant vers un parent absent).
    _ok(_Test_Orphans("skill_effects", "skill_id", "skills") = 0, "skill_effects.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("skill_unlocks", "skill_id", "skills") = 0, "skill_unlocks.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("skill_availability", "skill_id", "skills") = 0, "skill_availability.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("character_attacks", "character_id", "characters") = 0, "character_attacks.character_id -> characters (0 orphelin)")
    _ok(_Test_Orphans("character_attacks", "attack_id", "student_attacks") = 0, "character_attacks.attack_id -> student_attacks (0 orphelin)")
    _ok(_Test_Orphans("etat_effets", "etat_id", "etats") = 0, "etat_effets.etat_id -> etats (0 orphelin)")

    ; Nettoyage
    _SQLite_Close($g_hSaveDb)
    $g_hSaveDb = 0
    FileDelete($sDb)
EndFunc

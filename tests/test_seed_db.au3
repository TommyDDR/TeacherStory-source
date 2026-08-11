#include-once
#include "..\src\SaveSchema.au3"
#include "..\src\ProgressionModel.au3"
#include "..\src\CollectionItemsDb.au3"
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

; Premiere colonne de la premiere ligne d'une requete scalaire (-1 si erreur).
Func _Test_Scalar($sSql)
    Local $aRes, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, $sSql, $aRes, $iRows, $iCols) <> $SQLITE_OK Then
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

; Nombre d'objets de collection dont le PNG (colonne `asset`) manque sur le
; disque : une faute de frappe laisserait sinon un bilan de cours sans image.
Func _Test_CountMissingItemAssets()
    Local $aRes, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, "SELECT asset FROM collection_items ORDER BY id", $aRes, $iRows, $iCols) <> $SQLITE_OK Then
        Return -1
    EndIf

    Local $iMissing = 0
    For $i = 1 To $iRows
        Local $sPath = @ScriptDir & "\..\" & StringReplace($COLLECTION_ITEM_ASSET_DIR & $aRes[$i][0], "/", "\")
        If Not FileExists($sPath) Then
            $iMissing += 1
        EndIf
    Next
    Return $iMissing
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

    ; Objets de collection (issue #743) : catalogue complet, codes uniques,
    ; raretes bornees et etiquettes d'evenement connues.
    _eq(_Test_Count("collection_items"), 211, "collection_items = 211 objets")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT code) FROM collection_items"), 211, "collection_items : codes uniques")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE rarity < 0 OR rarity > 5"), 0, "collection_items : raretes dans 0..5")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE event NOT IN ('', 'xmas')"), 0, "collection_items : etiquettes event valides")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE name = '' OR desc = ''"), 0, "collection_items : nom et description non vides")
    ; Images (US #781) : chaque objet en a une, aucune n'est partagee, et le
    ; fichier existe reellement sous assets/images/items.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE asset = ''"), 0, "collection_items : asset renseigne partout")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT asset) FROM collection_items"), 211, "collection_items : assets uniques")
    _eq(_Test_CountMissingItemAssets(), 0, "collection_items : images presentes sur le disque")

    ; Modele charge en memoire : meme volume que la table + lookups id/code.
    _ok(CollectionItems_LoadDefinitions(), "CollectionItems_LoadDefinitions() OK")
    _eq(CollectionItems_GetCount(), 211, "modele collection = 211 objets")
    _eq(CollectionItems_GetIdByCode("dundee"), 1, "lookup par code : dundee -> id 1")
    _eq(CollectionItems_GetIdByCode("code_inexistant"), -1, "lookup par code inconnu -> -1")
    _eq(CollectionItems_GetRarityById(CollectionItems_GetIdByCode("gortT")), 5, "rarete de gortT = 5")
    _eq(CollectionItems_GetEventById(CollectionItems_GetIdByCode("snowBall")), "xmas", "snowBall marque xmas")
    ; Lignes source a tabulation cassee, recollees a la main : le nom ne doit pas
    ; deborder sur la description (cf. issue #743).
    _eq(StringLeft(CollectionItems_GetNameById(CollectionItems_GetIdByCode("mars")), 14), "Barre chocolat", "nom de mars sans debordement")
    _eq(StringLeft(CollectionItems_GetDescById(CollectionItems_GetIdByCode("dollPVT")), 20), "Quand on ouvre cette", "description de dollPVT recollee")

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

    ; Pool des skills de chouchou par caractere (US #822) : transcription de
    ; docs/caracteres.csv. Chaque caractere doit avoir au moins un skill possible
    ; (sinon la designation d'un chouchou n'a rien a tirer), et tous les skills du
    ; pool doivent etre des skills de chouchou.
    _eq(_Test_Count("character_pet_skills"), 73, "character_pet_skills = 73 couples")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE id NOT IN (SELECT character_id FROM character_pet_skills)"), 0, "character_pet_skills : tout caractere a un pool")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM character_pet_skills WHERE skill_id NOT IN (SELECT id FROM skills WHERE asset_path LIKE 'images/skills/chouchou/%')"), 0, "character_pet_skills : uniquement des skills de chouchou")

    ; Integrite referentielle du seed : aucun orphelin (FK pointant vers un parent absent).
    _ok(_Test_Orphans("skill_effects", "skill_id", "skills") = 0, "skill_effects.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("skill_unlocks", "skill_id", "skills") = 0, "skill_unlocks.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("skill_availability", "skill_id", "skills") = 0, "skill_availability.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("character_attacks", "character_id", "characters") = 0, "character_attacks.character_id -> characters (0 orphelin)")
    _ok(_Test_Orphans("character_attacks", "attack_id", "student_attacks") = 0, "character_attacks.attack_id -> student_attacks (0 orphelin)")
    _ok(_Test_Orphans("character_pet_skills", "character_id", "characters") = 0, "character_pet_skills.character_id -> characters (0 orphelin)")
    _ok(_Test_Orphans("character_pet_skills", "skill_id", "skills") = 0, "character_pet_skills.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("etat_effets", "etat_id", "etats") = 0, "etat_effets.etat_id -> etats (0 orphelin)")

    ; Nettoyage
    _SQLite_Close($g_hSaveDb)
    $g_hSaveDb = 0
    FileDelete($sDb)
EndFunc

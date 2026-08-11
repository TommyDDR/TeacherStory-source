#include-once

; Acces aux donnees chargees depuis la base (issue #493). Fonctions Data_*
; (chargement des tables de reference + lookups personnages / noms / grades)
; extraites de main.au3 sans modification. Les globals ($g_aCharacters,
; $g_aStudentFirstNames, $g_aCharacterIdToIndex...) et constantes ($CHARACTER_DEF_*
; ...) restent declares dans main.au3 (references aussi ailleurs) et sont vus
; au runtime par les fonctions deplacees.

Func Data_LoadReferenceData()
    If $g_bReferenceDataLoaded Then Return

    Data_LoadCharacters()
    Data_LoadCharacterPetSkills()
    Data_LoadStudentAttacks()
    Data_LoadCharacterAttacks()
    Data_LoadStudentNames()
    Data_LoadMissionClassSizeRules()
    Data_LoadMissionBaseGradeWeights()
    Data_ValidateReferenceData()
    $g_bReferenceDataLoaded = True
EndFunc

Func Data_ValidateReferenceData()
    If UBound($g_aCharacters) = 0 Then
        Game_FatalStartupError("Aucun caractere n'a ete charge depuis la base.")
    EndIf
    If UBound($g_aStudentFirstNames) = 0 Then
        Game_FatalStartupError("Aucun prenom d'eleve n'a ete charge depuis la base.")
    EndIf
    If UBound($g_aStudentLastNames) = 0 Then
        Game_FatalStartupError("Aucun nom d'eleve n'a ete charge depuis la base.")
    EndIf
    If UBound($g_aMissionClassSizeRules) = 0 Then
        Game_FatalStartupError("Aucune regle de taille de classe n'a ete chargee depuis la base.")
    EndIf
    If UBound($g_aMissionBaseGradeWeights) = 0 Then
        Game_FatalStartupError("Aucune regle de note de base n'a ete chargee depuis la base.")
    EndIf
    If UBound($g_aItemDefs) = 0 Then
        Game_FatalStartupError("Aucun objet n'a ete charge depuis la base.")
    EndIf
    If Not Data_AreBaseGradeWeightsValid() Then
        Game_FatalStartupError("Les regles de note de base chargees depuis la base sont invalides.")
    EndIf
    If Data_GetBaseGradeTotalWeight() <= 0 Then
        Game_FatalStartupError("Les regles de note de base chargees depuis la base sont invalides.")
    EndIf
    If Mission_GetClassSizeRuleIndex(1) < 0 Or Mission_GetClassSizeRuleIndex(40) < 0 Then
        Game_FatalStartupError("Les regles de taille de classe chargees depuis la base sont incompletes.")
    EndIf

    Local $aCharacterIndexPool[0]
    Data_BuildAvailableCharacterIndexPool(1, $aCharacterIndexPool)
    If UBound($aCharacterIndexPool) = 0 Then
        Game_FatalStartupError("Aucun caractere de niveau 1 n'a ete charge depuis la base.")
    EndIf

    Data_ValidateCharacterPetSkills()
EndFunc

; Le tirage du skill de chouchou (US #822) suppose que chaque caractere a au moins
; un skill possible, et que ce skill existe. Sans ce controle, une derive entre
; characters et character_pet_skills ne se verrait qu'a la designation d'un
; chouchou, en pleine partie.
Func Data_ValidateCharacterPetSkills()
    Local $aSkillIds[0]
    For $i = 0 To UBound($g_aCharacters) - 1
        Local $iCharacterId = Int($g_aCharacters[$i][$CHARACTER_DEF_ID])
        If Data_BuildCharacterPetSkillPool($iCharacterId, $aSkillIds) = 0 Then
            Game_FatalStartupError("Le caractere " & $iCharacterId & " n'a aucun skill de chouchou possible dans la base.")
        EndIf
        For $j = 0 To UBound($aSkillIds) - 1
            If Skills_GetIndexById(Int($aSkillIds[$j])) < 0 Then
                Game_FatalStartupError("Le skill de chouchou " & Int($aSkillIds[$j]) & " du caractere " & $iCharacterId & " est inconnu.")
            EndIf
        Next
    Next
EndFunc

Func Data_LoadMissionClassSizeRules()
    ReDim $g_aMissionClassSizeRules[0][4]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT level_min, level_max, student_min, student_max FROM mission_class_size_rules ORDER BY level_min", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aMissionClassSizeRules[$iCount + 1][4]
        $g_aMissionClassSizeRules[$iCount][0] = Int(Number($aRow[0]))
        $g_aMissionClassSizeRules[$iCount][1] = Int(Number($aRow[1]))
        $g_aMissionClassSizeRules[$iCount][2] = Int(Number($aRow[2]))
        $g_aMissionClassSizeRules[$iCount][3] = Int(Number($aRow[3]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_LoadMissionBaseGradeWeights()
    ReDim $g_aMissionBaseGradeWeights[0][3]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT note_min, note_max, weight FROM mission_base_grade_weights ORDER BY note_min, note_max", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aMissionBaseGradeWeights[$iCount + 1][3]
        $g_aMissionBaseGradeWeights[$iCount][$BASE_GRADE_RULE_NOTE_MIN] = Int(Number($aRow[0]))
        $g_aMissionBaseGradeWeights[$iCount][$BASE_GRADE_RULE_NOTE_MAX] = Int(Number($aRow[1]))
        $g_aMissionBaseGradeWeights[$iCount][$BASE_GRADE_RULE_WEIGHT] = Int(Number($aRow[2]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_GetBaseGradeTotalWeight()
    Local $iTotalWeight = 0
    For $i = 0 To UBound($g_aMissionBaseGradeWeights) - 1
        $iTotalWeight += Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_WEIGHT])
    Next
    Return $iTotalWeight
EndFunc

Func Data_AreBaseGradeWeightsValid()
    For $i = 0 To UBound($g_aMissionBaseGradeWeights) - 1
        Local $iNoteMin = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MIN])
        Local $iNoteMax = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MAX])
        Local $iWeight = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_WEIGHT])
        If $iNoteMin < 0 Or $iNoteMax > 20 Or $iNoteMax < $iNoteMin Or $iWeight <= 0 Then
            Return False
        EndIf
    Next
    Return True
EndFunc

Func Data_GetRandomBaseGrade()
    Local $iTotalWeight = Data_GetBaseGradeTotalWeight()
    If $iTotalWeight <= 0 Then
        Game_FatalStartupError("Impossible de tirer une note de base : regles invalides.")
    EndIf

    Local $iRoll = Random(1, $iTotalWeight, 1)
    Local $iCumulativeWeight = 0
    For $i = 0 To UBound($g_aMissionBaseGradeWeights) - 1
        $iCumulativeWeight += Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_WEIGHT])
        If $iRoll <= $iCumulativeWeight Then
            Local $iNoteMin = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MIN])
            Local $iNoteMax = Int($g_aMissionBaseGradeWeights[$i][$BASE_GRADE_RULE_NOTE_MAX])
            If $iNoteMax < $iNoteMin Then $iNoteMax = $iNoteMin
            Return Random($iNoteMin, $iNoteMax, 1)
        EndIf
    Next

    Game_FatalStartupError("Impossible de tirer une note de base : regles invalides.")
    Return 0
EndFunc

Func Data_LoadStudentNames()
    If $g_hSaveDb = 0 Then Return

    Data_LoadStudentFirstNames()
    Data_LoadStudentNameTable("noms", $g_aStudentLastNames)
EndFunc

; Charge les prenoms ET leur sexe associe (table prenoms) dans deux tableaux
; paralleles, afin que le sexe d'un eleve soit determine par son prenom.
Func Data_LoadStudentFirstNames()
    ReDim $g_aStudentFirstNames[0]
    ReDim $g_aStudentFirstNameSexes[0]

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT name, sexe FROM prenoms ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aStudentFirstNames[$iCount + 1]
        ReDim $g_aStudentFirstNameSexes[$iCount + 1]
        $g_aStudentFirstNames[$iCount] = String($aRow[0])
        $g_aStudentFirstNameSexes[$iCount] = Int(Number($aRow[1]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

; Renvoie le sexe (0 = garcon, 1 = fille) associe a un prenom. Defaut garcon si
; le prenom est introuvable (ne devrait pas arriver, les prenoms venant de la table).
Func Data_GetSexForFirstName($sName)
    For $i = 0 To UBound($g_aStudentFirstNames) - 1
        If $g_aStudentFirstNames[$i] = $sName Then
            Return Int($g_aStudentFirstNameSexes[$i])
        EndIf
    Next
    Return $STUDENT_SEX_MALE
EndFunc

Func Data_LoadStudentNameTable($sTableName, ByRef $aNames)
    ReDim $aNames[0]

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT name FROM " & $sTableName & " ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aNames[$iCount + 1]
        $aNames[$iCount] = String($aRow[0])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_AddStudentFirstName($sName)
    Local $iCount = UBound($g_aStudentFirstNames)
    ReDim $g_aStudentFirstNames[$iCount + 1]
    $g_aStudentFirstNames[$iCount] = $sName
EndFunc

Func Data_AddStudentLastName($sName)
    Local $iCount = UBound($g_aStudentLastNames)
    ReDim $g_aStudentLastNames[$iCount + 1]
    $g_aStudentLastNames[$iCount] = $sName
EndFunc

Func Data_GetRandomStudentFirstName()
    Return $g_aStudentFirstNames[Random(0, UBound($g_aStudentFirstNames) - 1, 1)]
EndFunc

Func Data_GetRandomStudentLastName()
    Return $g_aStudentLastNames[Random(0, UBound($g_aStudentLastNames) - 1, 1)]
EndFunc

Func Data_BuildShuffledNamePool(ByRef $aSourceNames, ByRef $aShuffledNames)
    Local $iCount = UBound($aSourceNames)
    ReDim $aShuffledNames[$iCount]

    For $i = 0 To $iCount - 1
        $aShuffledNames[$i] = $aSourceNames[$i]
    Next

    For $i = $iCount - 1 To 1 Step -1
        Local $iSwapIndex = Random(0, $i, 1)
        Local $sTempName = $aShuffledNames[$i]
        $aShuffledNames[$i] = $aShuffledNames[$iSwapIndex]
        $aShuffledNames[$iSwapIndex] = $sTempName
    Next
EndFunc

Func Data_LoadCharacters()
    ReDim $g_aCharacters[0][$CHARACTER_DEF_MAX]
    ; Vide la map id->index des le debut : si on sort en avance (db absente,
    ; requete en echec), elle reste coherente avec un tableau personnages vide.
    ReDim $g_aCharacterIdToIndex[0]
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, name, level, hostility, rare, uniqu FROM characters ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aCharacters[$iCount + 1][$CHARACTER_DEF_MAX]
        $g_aCharacters[$iCount][$CHARACTER_DEF_ID] = Int(Number($aRow[0]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_NAME] = String($aRow[1])
        $g_aCharacters[$iCount][$CHARACTER_DEF_LEVEL] = Int(Number($aRow[2]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_HOSTILITY] = Int(Number($aRow[3]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_RARE] = Int(Number($aRow[4]))
        $g_aCharacters[$iCount][$CHARACTER_DEF_UNIQUE] = Int(Number($aRow[5]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)

    Data_BuildCharacterIdIndex()
EndFunc

; Construit la map id -> index consultee par Data_GetCharacterIndexById
; (issue #488), sur le modele de Skills_BuildStaticIndexes. Tableau creux
; indexe par id ; -1 pour les ids absents.
Func Data_BuildCharacterIdIndex()
    Local $iMaxId = -1
    For $i = 0 To UBound($g_aCharacters) - 1
        Local $iId = Int($g_aCharacters[$i][$CHARACTER_DEF_ID])
        If $iId > $iMaxId Then
            $iMaxId = $iId
        EndIf
    Next

    If $iMaxId < 0 Then
        ReDim $g_aCharacterIdToIndex[0]
        Return
    EndIf

    ReDim $g_aCharacterIdToIndex[$iMaxId + 1]
    For $i = 0 To $iMaxId
        $g_aCharacterIdToIndex[$i] = -1
    Next
    For $i = 0 To UBound($g_aCharacters) - 1
        $g_aCharacterIdToIndex[Int($g_aCharacters[$i][$CHARACTER_DEF_ID])] = $i
    Next
EndFunc

; Pool des skills de chouchou possibles par caractere (US #822). Charge tel quel :
; le tirage au sort (CharacterPet_EnsureDrawnSkillId) parcourt le pool a la
; designation d'un chouchou, operation rare, donc pas d'index par caractere.
Func Data_LoadCharacterPetSkills()
    ReDim $g_aCharacterPetSkillPool[0][$CHARACTER_PET_POOL_MAX]
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT character_id, skill_id FROM character_pet_skills ORDER BY character_id, skill_id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aCharacterPetSkillPool[$iCount + 1][$CHARACTER_PET_POOL_MAX]
        $g_aCharacterPetSkillPool[$iCount][$CHARACTER_PET_POOL_CHARACTER_ID] = Int(Number($aRow[0]))
        $g_aCharacterPetSkillPool[$iCount][$CHARACTER_PET_POOL_SKILL_ID] = Int(Number($aRow[1]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

; Remplit $aSkillIds avec les skills de chouchou possibles du caractere et
; retourne leur nombre.
Func Data_BuildCharacterPetSkillPool($iCharacterId, ByRef $aSkillIds)
    ReDim $aSkillIds[0]
    For $i = 0 To UBound($g_aCharacterPetSkillPool) - 1
        If Int($g_aCharacterPetSkillPool[$i][$CHARACTER_PET_POOL_CHARACTER_ID]) = Int($iCharacterId) Then
            Local $iCount = UBound($aSkillIds)
            ReDim $aSkillIds[$iCount + 1]
            $aSkillIds[$iCount] = Int($g_aCharacterPetSkillPool[$i][$CHARACTER_PET_POOL_SKILL_ID])
        EndIf
    Next
    Return UBound($aSkillIds)
EndFunc

Func Data_BuildAvailableCharacterIndexPool($iTeacherLevel, ByRef $aCharacterIndexes)
    If $iTeacherLevel < 1 Then $iTeacherLevel = 1
    ReDim $aCharacterIndexes[0]
    For $i = 0 To UBound($g_aCharacters) - 1
        If Int($g_aCharacters[$i][$CHARACTER_DEF_LEVEL]) <= Int($iTeacherLevel) Then
            Local $iCount = UBound($aCharacterIndexes)
            ReDim $aCharacterIndexes[$iCount + 1]
            $aCharacterIndexes[$iCount] = $i
        EndIf
    Next
EndFunc

Func Data_GetCharacterDrawWeightByRare($iRare)
    Switch Int($iRare)
        Case -1
            Return 12
        Case 0
            Return 8
        Case 1
            Return 5
        Case 2
            Return 3
        Case 3
            Return 2
        Case 4
            Return 1
    EndSwitch
    Return 1
EndFunc

Func Data_IsCharacterUnique($iCharacterIndex)
    If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
        Return False
    EndIf
    Return (Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_UNIQUE]) >= 2)
EndFunc

Func Data_IsCharacterAlreadyUsed(ByRef $aUsedUniqueCharacterIds, $iCharacterId)
    For $i = 0 To UBound($aUsedUniqueCharacterIds) - 1
        If Int($aUsedUniqueCharacterIds[$i]) = Int($iCharacterId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func Data_RegisterUniqueCharacterUse(ByRef $aUsedUniqueCharacterIds, $iCharacterIndex)
    If Not Data_IsCharacterUnique($iCharacterIndex) Then
        Return
    EndIf

    Local $iCharacterId = Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_ID])
    If Data_IsCharacterAlreadyUsed($aUsedUniqueCharacterIds, $iCharacterId) Then
        Return
    EndIf

    Local $iCount = UBound($aUsedUniqueCharacterIds)
    ReDim $aUsedUniqueCharacterIds[$iCount + 1]
    $aUsedUniqueCharacterIds[$iCount] = $iCharacterId
EndFunc

Func Data_GetWeightedRandomCharacterIndex(ByRef $aCharacterIndexes)
    If UBound($aCharacterIndexes) = 0 Then
        Return -1
    EndIf

    Local $iTotalWeight = 0
    For $i = 0 To UBound($aCharacterIndexes) - 1
        Local $iCharacterIndex = Int($aCharacterIndexes[$i])
        If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
            ContinueLoop
        EndIf
        $iTotalWeight += Data_GetCharacterDrawWeightByRare($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_RARE])
    Next

    If $iTotalWeight <= 0 Then
        Return Int($aCharacterIndexes[Random(0, UBound($aCharacterIndexes) - 1, 1)])
    EndIf

    Local $iRoll = Random(1, $iTotalWeight, 1)
    Local $iAccumulatedWeight = 0
    For $i = 0 To UBound($aCharacterIndexes) - 1
        Local $iCharacterIndex = Int($aCharacterIndexes[$i])
        If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
            ContinueLoop
        EndIf

        $iAccumulatedWeight += Data_GetCharacterDrawWeightByRare($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_RARE])
        If $iRoll <= $iAccumulatedWeight Then
            Return $iCharacterIndex
        EndIf
    Next

    Return Int($aCharacterIndexes[UBound($aCharacterIndexes) - 1])
EndFunc

Func Data_GetRandomCharacterIndexFromPool(ByRef $aCharacterIndexes, ByRef $aUsedUniqueCharacterIds)
    If UBound($aCharacterIndexes) = 0 Then Return -1

    Local $aCandidateIndexes[0]
    For $i = 0 To UBound($aCharacterIndexes) - 1
        Local $iCharacterIndex = Int($aCharacterIndexes[$i])
        If $iCharacterIndex < 0 Or $iCharacterIndex >= UBound($g_aCharacters) Then
            ContinueLoop
        EndIf

        Local $iCharacterId = Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_ID])
        If Data_IsCharacterUnique($iCharacterIndex) And Data_IsCharacterAlreadyUsed($aUsedUniqueCharacterIds, $iCharacterId) Then
            ContinueLoop
        EndIf

        ReDim $aCandidateIndexes[UBound($aCandidateIndexes) + 1]
        $aCandidateIndexes[UBound($aCandidateIndexes) - 1] = $iCharacterIndex
    Next

    Local $iSelectedCharacterIndex = Data_GetWeightedRandomCharacterIndex($aCandidateIndexes)
    If $iSelectedCharacterIndex >= 0 Then
        Data_RegisterUniqueCharacterUse($aUsedUniqueCharacterIds, $iSelectedCharacterIndex)
    EndIf
    Return $iSelectedCharacterIndex
EndFunc

Func Data_GetCharacterIndexById($iCharacterId)
    ; Lookup O(1) via la map id -> index (issue #488), tenue coherente avec
    ; $g_aCharacters par Data_BuildCharacterIdIndex. Memes bornes que
    ; Skills_GetIndexById : id hors plage => -1.
    $iCharacterId = Int($iCharacterId)
    If $iCharacterId < 0 Or $iCharacterId >= UBound($g_aCharacterIdToIndex) Then
        Return -1
    EndIf
    Return Int($g_aCharacterIdToIndex[$iCharacterId])
EndFunc

Func Data_GetCharacterNameById($iCharacterId)
    Local $iIndex = Data_GetCharacterIndexById($iCharacterId)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Return String($g_aCharacters[$iIndex][$CHARACTER_DEF_NAME])
EndFunc

; Skill de chouchou effectif du caractere : ce n'est plus la colonne
; characters.special_action (US #822) mais le skill tire au sort dans son pool a la
; designation du premier chouchou de ce caractere sur le grade. -1 = pas encore
; tire, donc caractere inconnu.
Func Data_GetCharacterSpecialActionId($iCharacterId)
    Local $iIndex = Data_GetCharacterIndexById($iCharacterId)
    If $iIndex < 0 Then
        Return -1
    EndIf
    Return CharacterPet_GetDrawnSkillId($iCharacterId)
EndFunc

Func Data_GetCharacterSpecialActionNameById($iCharacterId)
    Local $iSkillId = Data_GetCharacterSpecialActionId($iCharacterId)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_NAME, ""))
EndFunc

Func Data_GetCharacterSpecialActionDescById($iCharacterId)
    Local $iSkillId = Data_GetCharacterSpecialActionId($iCharacterId)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_DESC, ""))
EndFunc

Func Data_GetCharacterHostilityById($iCharacterId)
    Local $iIndex = Data_GetCharacterIndexById($iCharacterId)
    If $iIndex < 0 Then
        Return 1
    EndIf
    Return Int($g_aCharacters[$iIndex][$CHARACTER_DEF_HOSTILITY])
EndFunc

Func Data_GetStudentCharacterName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf
    Return Data_GetCharacterNameById($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

Func Data_GetStudentSpecialActionId($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return -1
    EndIf
    Return Data_GetCharacterSpecialActionId($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

Func Data_GetStudentSpecialActionName($iStudent)
    Local $iSkillId = Data_GetStudentSpecialActionId($iStudent)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_NAME, ""))
EndFunc

Func Data_GetStudentSpecialActionDesc($iStudent)
    Local $iSkillId = Data_GetStudentSpecialActionId($iStudent)
    If $iSkillId < 0 Then
        Return ""
    EndIf
    Return String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_DESC, ""))
EndFunc

; --- Action de chouchou revelee ou non (issue #761) -------------------------
; Un caractere se debloque en designant un eleve qui le porte comme Chouchou
; (cf. Skills_HandleSelectFavorite). Tant qu'il ne l'est pas, toute l'UI montre
; What.png + DetailsUnknownPetTitle/Desc a la place de l'icone, du nom et de la
; description du skill. Ces helpers sont la source de verite unique des trois
; ecrans concernes : popup de caractere du choix de mission, carte d'eleve
; survole et overlay de detail d'un eleve.
; Depuis l'US #822 le deblocage n'est plus cumulatif sur la partie mais vaut pour
; le grade courant : le tirage du skill est remis a zero aux vacances scolaires,
; le caractere redevient donc inconnu (et "new") jusqu'au prochain tirage.
Func Data_IsCharacterPetKnown($iCharacterId)
    Return (CharacterPet_GetDrawnSkillId(Int($iCharacterId)) >= 0)
EndFunc

Func Data_GetCharacterPetAsset($iCharacterId)
    If Not Data_IsCharacterPetKnown($iCharacterId) Then
        Return $ASSET_WWW_ICON_WHAT
    EndIf
    Local $iSkillId = Data_GetCharacterSpecialActionId($iCharacterId)
    If $iSkillId < 0 Then
        Return -1
    EndIf
    Return Int(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_ASSET_ID, -1))
EndFunc

Func Data_GetCharacterPetName($iCharacterId)
    If Not Data_IsCharacterPetKnown($iCharacterId) Then
        Return L10n_Get("DetailsUnknownPetTitle")
    EndIf
    Return Data_GetCharacterSpecialActionNameById($iCharacterId)
EndFunc

Func Data_GetCharacterPetDesc($iCharacterId)
    If Not Data_IsCharacterPetKnown($iCharacterId) Then
        Return L10n_Get("DetailsUnknownPetDesc")
    EndIf
    Return Data_GetCharacterSpecialActionDescById($iCharacterId)
EndFunc

Func Data_IsStudentPetKnown($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    Return Data_IsCharacterPetKnown($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

Func Data_GetStudentPetAsset($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return -1
    EndIf
    Return Data_GetCharacterPetAsset($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

Func Data_GetStudentPetName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf
    Return Data_GetCharacterPetName($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

Func Data_GetStudentPetDesc($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf
    Return Data_GetCharacterPetDesc($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
EndFunc

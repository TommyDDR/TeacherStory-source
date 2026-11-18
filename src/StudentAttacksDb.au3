#include-once
#include "SaveDb.au3"
#include "StateClassroom.au3"
#include "StateEngine.au3"

Global Enum _
    $STUDENT_ATTACK_DEF_ID = 0, _
    $STUDENT_ATTACK_DEF_NAME, _
    $STUDENT_ATTACK_DEF_LEVEL, _
    $STUDENT_ATTACK_DEF_ULTIMA, _
    $STUDENT_ATTACK_DEF_TARGET, _
    $STUDENT_ATTACK_DEF_TYPE, _
    $STUDENT_ATTACK_DEF_DAMAGES_FORMULA, _
    $STUDENT_ATTACK_DEF_DAMAGES_VALUE, _
    $STUDENT_ATTACK_DEF_BOREDOM, _
    $STUDENT_ATTACK_DEF_CONDITION_ETAT, _
    $STUDENT_ATTACK_DEF_ETAT, _
    $STUDENT_ATTACK_DEF_LOGIC_KEY, _
    $STUDENT_ATTACK_DEF_CALM, _
    $STUDENT_ATTACK_DEF_MAX

Global $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]
; Tables d'actions (issue #1195). Une ligne = (caractere, attaque, poids) ; un
; poids de $STUDENT_ATTACK_WEIGHT_ULTIMA designe l'attaque ultime du caractere,
; qui ne sort jamais du tirage au poids (StudentTurn_TryUltima la lance).
Global Enum $CHARACTER_ATTACK_CHARACTER_ID = 0, $CHARACTER_ATTACK_ATTACK_ID, $CHARACTER_ATTACK_WEIGHT, $CHARACTER_ATTACK_MAX
Global $g_aCharacterAttacks[0][$CHARACTER_ATTACK_MAX]
; Table commune a tous les eleves, quel que soit leur caractere : (attaque, poids).
Global $g_aCommonAttacks[0][2]
Global Const $STUDENT_ATTACK_WEIGHT_ULTIMA = -1
; Poids d'une action qu'un ETAT donne a l'eleve (condition_etat), hors de la
; table de son caractere.
Global Const $STUDENT_ATTACK_STATE_WEIGHT = 10
; Les demandes de la main levee partagent ce debut de cle logique.
Global Const $STUDENT_ATTACK_RAISE_HAND_PREFIX = "attack_raise_hand_"
; Etat « Amoureux », que vise l'attaque Rupture.
Global Const $STUDENT_ATTACK_ETAT_IN_LOVE = 13

Func Data_LoadStudentAttacks()
    ReDim $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, name, level, ultima, target, type, damages_formula, damages_value, boredom, condition_etat, etat, logic_key, calm FROM student_attacks WHERE target <> '' ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aStudentAttacks[$iCount + 1][$STUDENT_ATTACK_DEF_MAX]
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_ID] = Int(Number($aRow[0]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_NAME] = String($aRow[1])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_LEVEL] = Int(Number($aRow[2]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_ULTIMA] = Int(Number($aRow[3]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_TARGET] = String($aRow[4])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_TYPE] = String($aRow[5])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_DAMAGES_FORMULA] = String($aRow[6])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_DAMAGES_VALUE] = Int(Number($aRow[7]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_BOREDOM] = Int(Number($aRow[8]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_CONDITION_ETAT] = Int(Number($aRow[9]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_ETAT] = Int(Number($aRow[10]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_LOGIC_KEY] = StudentAttacks_NormalizeNullableText($aRow[11], "")
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_CALM] = (Int(Number($aRow[12])) <> 0)
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_LoadCharacterAttacks()
    ReDim $g_aCharacterAttacks[0][$CHARACTER_ATTACK_MAX]
    ReDim $g_aCommonAttacks[0][2]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0
    ; rowid : l'ordre du seed, celui de la liste du caractere.
    If _SQLite_Query($g_hSaveDb, "SELECT character_id, attack_id, weight FROM character_attacks ORDER BY character_id, rowid", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aCharacterAttacks[$iCount + 1][$CHARACTER_ATTACK_MAX]
            $g_aCharacterAttacks[$iCount][$CHARACTER_ATTACK_CHARACTER_ID] = Int(Number($aRow[0]))
            $g_aCharacterAttacks[$iCount][$CHARACTER_ATTACK_ATTACK_ID] = Int(Number($aRow[1]))
            $g_aCharacterAttacks[$iCount][$CHARACTER_ATTACK_WEIGHT] = Int(Number($aRow[2]))
            $iCount += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT attack_id, weight FROM common_attacks ORDER BY rowid", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aCommonAttacks[$iCount + 1][2]
            $g_aCommonAttacks[$iCount][0] = Int(Number($aRow[0]))
            $g_aCommonAttacks[$iCount][1] = Int(Number($aRow[1]))
            $iCount += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf
EndFunc

Func StudentAttacks_NormalizeNullableText($vValue, $sDefault = "")
    If IsKeyword($vValue) Then Return $sDefault
    If VarGetType($vValue) = "Null" Then Return $sDefault
    Local $sValue = String($vValue)
    If StringLower($sValue) = "null" Then Return $sDefault
    Return $sValue
EndFunc

; Poids de table d'une attaque pour un caractere (issue #1195) : le plus grand
; de son poids dans la table du caractere et dans la table commune.
; $STUDENT_ATTACK_WEIGHT_ULTIMA pour l'ultime du caractere, 0 si elle n'est dans
; aucune des deux.
Func StudentAttacks_GetTableWeight($iCharacterId, $iAttackId)
    Local $iWeight = 0
    For $i = 0 To UBound($g_aCharacterAttacks) - 1
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_CHARACTER_ID]) <> Int($iCharacterId) Then ContinueLoop
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_ATTACK_ID]) <> Int($iAttackId) Then ContinueLoop
        $iWeight = Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_WEIGHT])
        ExitLoop
    Next
    If $iWeight = $STUDENT_ATTACK_WEIGHT_ULTIMA Then Return $iWeight

    For $i = 0 To UBound($g_aCommonAttacks) - 1
        If Int($g_aCommonAttacks[$i][0]) <> Int($iAttackId) Then ContinueLoop
        If Int($g_aCommonAttacks[$i][1]) > $iWeight Then $iWeight = Int($g_aCommonAttacks[$i][1])
        ExitLoop
    Next
    Return $iWeight
EndFunc

; Actions que l'eleve peut tirer ce tour-ci, et leur poids (issue #1195) :
;   - celles de son caractere et de la table commune, au poids de la table ;
;   - celles que lui donne un etat qu'il porte (condition_etat) ;
;   - jamais son ultime, lancee a part (StudentTurn_TryUltima) ;
;   - s'il n'est ni hostile ni Enerve, les seules actions calmes : lever la main
;     ou s'ennuyer ;
;   - sans celles qui ne peuvent pas se jouer maintenant ;
;   - moitie moins de poids pour celle qu'il vient de faire.
; $aAttackIndexes recoit des index de $g_aStudentAttacks, $aWeights leurs poids.
; Renvoie leur nombre.
Func StudentAttacks_BuildWeightedPool($iStudent, ByRef $aAttackIndexes, ByRef $aWeights)
    ReDim $aAttackIndexes[0]
    ReDim $aWeights[0]
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return 0

    Local $iCharacterId = Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
    Local $iLastAttackId = Int($g_aStudents[$iStudent][$STUDENT_LAST_ATTACK])
    Local $bAggressive = StudentTurn_IsAggressive($iStudent)
    Local $iCount = 0

    For $i = 0 To UBound($g_aStudentAttacks) - 1
        Local $iAttackId = Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_ID])
        Local $iWeight = StudentAttacks_GetTableWeight($iCharacterId, $iAttackId)
        If $iWeight = $STUDENT_ATTACK_WEIGHT_ULTIMA Then ContinueLoop
        If $iWeight <= 0 Then
            Local $iCondEtat = Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_CONDITION_ETAT])
            If $iCondEtat < 0 Then ContinueLoop
            If Not StudentAttacks_StudentHasEtat($iStudent, $iCondEtat) Then ContinueLoop
            $iWeight = $STUDENT_ATTACK_STATE_WEIGHT
        EndIf
        If Not $bAggressive And Not $g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_CALM] Then ContinueLoop
        If Not StudentAttacks_IsAttackFeasible($iStudent, $i) Then ContinueLoop

        ReDim $aAttackIndexes[$iCount + 1]
        ReDim $aWeights[$iCount + 1]
        $aAttackIndexes[$iCount] = $i
        $aWeights[$iCount] = StudentTurnRules_AttackWeight($iWeight, ($iAttackId = $iLastAttackId))
        $iCount += 1
    Next
    Return $iCount
EndFunc

; L'attaque peut-elle se jouer maintenant ? Une action qui ne le peut pas sort du
; tirage au lieu de consommer le tour pour rien.
Func StudentAttacks_IsAttackFeasible($iStudent, $iAttackIndex)
    Local $sLogicKey = StringLower(String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_LOGIC_KEY]))
    ; Une main levee par eleve, sans limite dans la classe (issue #1215). La
    ; demande « note » n'est pas tirable si l'eleve porte deja son « Note +1 ».
    If StringLeft($sLogicKey, StringLen($STUDENT_ATTACK_RAISE_HAND_PREFIX)) = $STUDENT_ATTACK_RAISE_HAND_PREFIX Then
        If RaiseHand_HasHandUp($iStudent) Then Return False
        If $sLogicKey = "attack_raise_hand_note" And RaiseHand_HasNoteBonus($iStudent) Then Return False
        Return True
    EndIf
    Switch $sLogicKey
        Case "attack_pass_object"
            ; « Passe un truc » (US #745) : une seule fois par cours, et seulement
            ; si un eleve bordant un couloir peut recevoir l'objet.
            If ClassroomObject_IsAttackUsedThisCourse() Then Return False
            Return ClassroomObject_HasEligibleTarget($iStudent)
        Case "attack_rupture"
            ; Rupture vise un eleve amoureux.
            Return (StudentAttacks_FindStudentWithEtat($STUDENT_ATTACK_ETAT_IN_LOVE) >= 0)
    EndSwitch
    Return True
EndFunc

; Index (dans $g_aStudentAttacks) de l'attaque ultime du caractere de l'eleve,
; -1 s'il n'en a pas.
Func StudentAttacks_GetUltimaIndex($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return -1
    Local $iCharacterId = Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
    For $i = 0 To UBound($g_aCharacterAttacks) - 1
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_CHARACTER_ID]) <> $iCharacterId Then ContinueLoop
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_WEIGHT]) <> $STUDENT_ATTACK_WEIGHT_ULTIMA Then ContinueLoop
        Return StudentAttacks_GetIndexById(Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_ATTACK_ID]))
    Next
    Return -1
EndFunc

; Index (dans $g_aStudentAttacks) de l'attaque d'id $iAttackId, -1 si inconnue.
Func StudentAttacks_GetIndexById($iAttackId)
    For $i = 0 To UBound($g_aStudentAttacks) - 1
        If Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_ID]) = Int($iAttackId) Then Return $i
    Next
    Return -1
EndFunc

; Index de la premiere attaque portant cette cle logique, -1 si aucune.
Func StudentAttacks_GetIndexByLogicKey($sLogicKey)
    For $i = 0 To UBound($g_aStudentAttacks) - 1
        If StringLower(String($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_LOGIC_KEY])) = StringLower($sLogicKey) Then Return $i
    Next
    Return -1
EndFunc

Func StudentAttacks_CharacterHasAttack($iCharacterId, $iAttackId)
    For $i = 0 To UBound($g_aCharacterAttacks) - 1
        If Int($g_aCharacterAttacks[$i][0]) = Int($iCharacterId) And Int($g_aCharacterAttacks[$i][1]) = Int($iAttackId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Lecture O(1) via l'index de presence (issue #1031) : cette fonction tombe par
; eleve et par frame dans le rendu de la classe (KO, objet au sol...).
Func StudentAttacks_StudentHasEtat($iStudent, $iEtatId)
    Return State_StudentHasEtat($iStudent, $iEtatId)
EndFunc


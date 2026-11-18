#include-once
#include "SaveDb.au3"
#include "StateClassroom.au3"
#include "StateEngine.au3"
#include "StudentAttackRules.au3"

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
    $STUDENT_ATTACK_DEF_ETAT, _
    $STUDENT_ATTACK_DEF_LOGIC_KEY, _
    $STUDENT_ATTACK_DEF_CALM, _
    $STUDENT_ATTACK_DEF_COOLDOWN, _
    $STUDENT_ATTACK_DEF_TARGET_NOT_ETAT, _
    $STUDENT_ATTACK_DEF_CAST_CONDITION, _
    $STUDENT_ATTACK_DEF_MAX

Global $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]
; Tables d'actions (issue #1195). Une ligne = (caractere, attaque, poids) ; un
; poids de $STUDENT_ATTACK_WEIGHT_ULTIMA designe l'attaque ultime du caractere,
; qui ne sort jamais du tirage au poids (StudentTurn_TryUltima la lance).
Global Enum $CHARACTER_ATTACK_CHARACTER_ID = 0, $CHARACTER_ATTACK_ATTACK_ID, $CHARACTER_ATTACK_WEIGHT, $CHARACTER_ATTACK_MAX
Global $g_aCharacterAttacks[0][$CHARACTER_ATTACK_MAX]
; Table commune a tous les eleves, quel que soit leur caractere : (attaque, poids).
Global $g_aCommonAttacks[0][2]
; Attaques qu'un etat donne a l'eleve qui le porte (issue #1214) : (etat,
; attaque, poids). Endormi donne Ronflement, Discute donne Papote.
Global $g_aEtatAttacks[0][3]
Global Const $STUDENT_ATTACK_WEIGHT_ULTIMA = -1
; Les demandes de la main levee partagent ce debut de cle logique.
Global Const $STUDENT_ATTACK_RAISE_HAND_PREFIX = "attack_raise_hand_"

; Etats que lisent les attaques d'eleves (ids de la table `etats`, ceux de
; l'original).
Global Const $SATK_ETAT_ASLEEP = 0
Global Const $SATK_ETAT_LAUGHING = 1
Global Const $SATK_ETAT_DISSIPATED = 2
Global Const $SATK_ETAT_DUMB = 3
Global Const $SATK_ETAT_TETANIZED = 5
Global Const $SATK_ETAT_KO = 6
Global Const $SATK_ETAT_ANGRY = 7
Global Const $SATK_ETAT_SULKING = 8
Global Const $SATK_ETAT_CLONE = 11
Global Const $SATK_ETAT_COPYING = 12
Global Const $SATK_ETAT_IN_LOVE = 13
Global Const $SATK_ETAT_HEARTBROKEN = 14
Global Const $SATK_ETAT_FAVORITE = 19
Global Const $SATK_ETAT_CHATTING = 21
Global Const $SATK_ETAT_HEADACHE = 35
; Caractere « Gros dormeur » : il lance Morphee endormi (ecart voulu, #1214).
Global Const $SATK_CHARACTER_BIG_SLEEPER = 15

Func Data_LoadStudentAttacks()
    ReDim $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, name, level, ultima, target, type, damages_formula, damages_value, boredom, etat, logic_key, calm, " & _
            "cooldown, target_not_etat, cast_condition FROM student_attacks WHERE target <> '' ORDER BY id", $hQuery) <> $SQLITE_OK Then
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
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_ETAT] = Int(Number($aRow[9]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_LOGIC_KEY] = StudentAttacks_NormalizeNullableText($aRow[10], "")
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_CALM] = (Int(Number($aRow[11])) <> 0)
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_COOLDOWN] = Int(Number($aRow[12]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_TARGET_NOT_ETAT] = Int(Number($aRow[13]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_CAST_CONDITION] = StringLower(StudentAttacks_NormalizeNullableText($aRow[14], ""))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_LoadCharacterAttacks()
    ReDim $g_aCharacterAttacks[0][$CHARACTER_ATTACK_MAX]
    ReDim $g_aCommonAttacks[0][2]
    ReDim $g_aEtatAttacks[0][3]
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

    $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT etat_id, attack_id, weight FROM etat_attacks ORDER BY rowid", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aEtatAttacks[$iCount + 1][3]
            $g_aEtatAttacks[$iCount][0] = Int(Number($aRow[0]))
            $g_aEtatAttacks[$iCount][1] = Int(Number($aRow[1]))
            $g_aEtatAttacks[$iCount][2] = Int(Number($aRow[2]))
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
Func StudentAttacks_GetTableWeight($iCharacterId, $iAttackId, $bWithCommon = True)
    Local $iWeight = 0
    For $i = 0 To UBound($g_aCharacterAttacks) - 1
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_CHARACTER_ID]) <> Int($iCharacterId) Then ContinueLoop
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_ATTACK_ID]) <> Int($iAttackId) Then ContinueLoop
        $iWeight = Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_WEIGHT])
        ExitLoop
    Next
    If $iWeight = $STUDENT_ATTACK_WEIGHT_ULTIMA Or Not $bWithCommon Then Return $iWeight

    For $i = 0 To UBound($g_aCommonAttacks) - 1
        If Int($g_aCommonAttacks[$i][0]) <> Int($iAttackId) Then ContinueLoop
        If Int($g_aCommonAttacks[$i][1]) > $iWeight Then $iWeight = Int($g_aCommonAttacks[$i][1])
        ExitLoop
    Next
    Return $iWeight
EndFunc

; Caractere dont l'eleve copie la table, sous Copiage (« Prendre exemple »,
; issue #1214 ; St 4858) : celui de l'eleve copie, source de l'etat. -1 sans
; copie, ou quand l'eleve copie a le meme caractere.
Func StudentAttacks_GetCopiedCharacterId($iStudent)
    If Not State_StudentHasEtat($iStudent, $SATK_ETAT_COPYING) Then Return -1
    Local $iSource = State_GetActiveStateSourceId($iStudent, $SATK_ETAT_COPYING)
    If $iSource < 0 Or $iSource >= UBound($g_aStudents) Or $iSource = $iStudent Then Return -1
    Local $iCharacterId = Int($g_aStudents[$iSource][$STUDENT_CHARACTER_ID])
    If $iCharacterId = Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID]) Then Return -1
    Return $iCharacterId
EndFunc

; Poids d'une attaque dans la liste de l'eleve (St, `z&Kw`) : sa table de
; caractere et la table commune, puis -- si elle n'y est pas deja -- ce que lui
; donnent ses etats (Data 4723) et la table du caractere qu'il copie (St 4871 :
; une attaque deja dans la liste n'est jamais ajoutee une seconde fois).
; $STUDENT_ATTACK_WEIGHT_ULTIMA pour une ultime, 0 si l'eleve ne l'a pas.
Func StudentAttacks_GetStudentWeight($iStudent, $iAttackId)
    Local $iCharacterId = Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
    Local $iWeight = StudentAttacks_GetTableWeight($iCharacterId, $iAttackId)
    If $iWeight <> 0 Then Return $iWeight

    For $i = 0 To UBound($g_aEtatAttacks) - 1
        If Int($g_aEtatAttacks[$i][1]) <> Int($iAttackId) Then ContinueLoop
        If Not State_StudentHasEtat($iStudent, Int($g_aEtatAttacks[$i][0])) Then ContinueLoop
        Return Int($g_aEtatAttacks[$i][2])
    Next

    Local $iCopied = StudentAttacks_GetCopiedCharacterId($iStudent)
    If $iCopied >= 0 Then Return StudentAttacks_GetTableWeight($iCopied, $iAttackId, False)
    Return 0
EndFunc

; Actions que l'eleve peut tirer ce tour-ci, et leur poids (St, methode 4852) :
;   - celles de sa liste (StudentAttacks_GetStudentWeight), au poids de la table ;
;   - jamais une ultime, lancee a part (StudentTurn_TryUltima) ;
;   - s'il n'est ni hostile ni Enerve, les seules actions calmes : lever la main
;     ou s'ennuyer ;
;   - une attaque a recharge seulement si son compteur est a 0 ;
;   - moitie moins de poids pour celle qu'il vient de faire.
; La condition de lancement (StudentAttacks_IsAttackFeasible) n'est PAS testee
; ici : l'original tire d'abord, puis ecarte l'attaque impossible et retire
; (StudentTurn_DrawFeasibleAttack).
; $aAttackIndexes recoit des index de $g_aStudentAttacks, $aWeights leurs poids.
; Renvoie leur nombre.
Func StudentAttacks_BuildWeightedPool($iStudent, ByRef $aAttackIndexes, ByRef $aWeights)
    ReDim $aAttackIndexes[0]
    ReDim $aWeights[0]
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return 0

    Local $iLastAttackId = Int($g_aStudents[$iStudent][$STUDENT_LAST_ATTACK])
    Local $iCounter = Int($g_aStudents[$iStudent][$STUDENT_ATTACK_COOLDOWN])
    Local $bAggressive = StudentTurn_IsAggressive($iStudent)
    Local $iCount = 0

    For $i = 0 To UBound($g_aStudentAttacks) - 1
        Local $iAttackId = Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_ID])
        Local $iWeight = StudentAttacks_GetStudentWeight($iStudent, $iAttackId)
        If $iWeight <= 0 Then ContinueLoop
        If Not $bAggressive And Not $g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_CALM] Then ContinueLoop
        If Not StudentAttackRules_IsCooldownReady($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_COOLDOWN], $iCounter) Then ContinueLoop

        ReDim $aAttackIndexes[$iCount + 1]
        ReDim $aWeights[$iCount + 1]
        $aAttackIndexes[$iCount] = $i
        $aWeights[$iCount] = StudentTurnRules_AttackWeight($iWeight, ($iAttackId = $iLastAttackId))
        $iCount += 1
    Next
    Return $iCount
EndFunc

; L'attaque est-elle possible pour cet eleve, maintenant ? (St, methode 4866.)
;   - Mal au crane : aucune ;
;   - par defaut, l'eleve doit etre actif, main levee admise ;
;   - « asleep » (Ronflement, Berceuse, Morphee) : il doit etre endormi ;
;   - « no_love » (Coup de foudre) : ni lui ni personne dans la classe n'est
;     amoureux ;
;   - « pet_other » (Sale Chouchou) : il y a un chouchou, et ce n'est pas lui ;
;   - « several_active » (Cape d'invisibilite, Endormi, sortir, Malaise vagal) :
;     il reste plus d'un eleve actif.
; S'y ajoutent les regles du jeu : une main levee par eleve (#1215), un objet
; par cours (#745).
Func StudentAttacks_IsAttackFeasible($iStudent, $iAttackIndex)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If State_StudentHasEtat($iStudent, $SATK_ETAT_HEADACHE) Then Return False

    Local $sLogicKey = StringLower(String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_LOGIC_KEY]))
    If StringLeft($sLogicKey, StringLen($STUDENT_ATTACK_RAISE_HAND_PREFIX)) = $STUDENT_ATTACK_RAISE_HAND_PREFIX Then
        If RaiseHand_HasHandUp($iStudent) Then Return False
        If $sLogicKey = "attack_raise_hand_note" And RaiseHand_HasNoteBonus($iStudent) Then Return False
    EndIf
    If $sLogicKey = "attack_pass_object" And ClassroomObject_IsAttackUsedThisCourse() Then Return False

    Switch String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_CAST_CONDITION])
        Case "asleep"
            Return State_StudentHasEtat($iStudent, $SATK_ETAT_ASLEEP)
        Case "no_love"
            If StudentAttacks_GetLover($iStudent) >= 0 Then Return False
            If Not StudentAttacks_IsActive($iStudent, True) Then Return False
            Return Not StudentAttacks_IsAnyoneInLove()
        Case "pet_other"
            Local $iPet = StudentAttacks_FindPet()
            If $iPet < 0 Or $iPet = $iStudent Then Return False
        Case "several_active"
            If StudentAttacks_CountActive() <= 1 Then Return False
    EndSwitch
    Return StudentAttacks_IsActive($iStudent, True)
EndFunc

; Actif au sens de l'original (St, methode 4833) : present, pas battu, ni
; Endormi, Tetanise, KO, Invisible ou en Travail personnel (les etats qui portent
; le drapeau « untargetable »). Main levee : actif seulement si $bHandAllowed.
Func StudentAttacks_IsActive($iStudent, $bHandAllowed = False)
    If Not State_IsStudentActive($iStudent) Then Return False
    If State_StudentHasFlag($iStudent, "untargetable") Then Return False
    If Not $bHandAllowed And RaiseHand_HasHandUp($iStudent) Then Return False
    Return True
EndFunc

; Nombre d'eleves actifs, main levee admise (Solver, methode 4786).
Func StudentAttacks_CountActive()
    Local $iCount = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If StudentAttacks_IsActive($i, True) Then $iCount += 1
    Next
    Return $iCount
EndFunc

; Quelqu'un est-il amoureux dans la classe ? (Solver, methode 4762.)
Func StudentAttacks_IsAnyoneInLove()
    For $i = 0 To UBound($g_aStudents) - 1
        If State_StudentHasEtat($i, $SATK_ETAT_IN_LOVE) Then Return True
    Next
    Return False
EndFunc

; L'amoureux de l'eleve : la source de son etat Amoureux. -1 s'il n'en a pas.
Func StudentAttacks_GetLover($iStudent)
    If Not State_StudentHasEtat($iStudent, $SATK_ETAT_IN_LOVE) Then Return -1
    Local $iLover = State_GetActiveStateSourceId($iStudent, $SATK_ETAT_IN_LOVE)
    If $iLover < 0 Or $iLover >= UBound($g_aStudents) Or $iLover = $iStudent Then Return -1
    Return $iLover
EndFunc

; Le chouchou de la classe, -1 s'il n'y en a pas.
Func StudentAttacks_FindPet()
    For $i = 0 To UBound($g_aStudents) - 1
        If State_StudentHasEtat($i, $SATK_ETAT_FAVORITE) Then Return $i
    Next
    Return -1
EndFunc

; Index (dans $g_aStudentAttacks) des ultimes de l'eleve (St, `i;\`) : celle de
; son caractere, et celle du caractere qu'il copie (Prendre exemple). Renvoie
; leur nombre.
Func StudentAttacks_GetUltimaIndexes($iStudent, ByRef $aOut)
    ReDim $aOut[0]
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return 0
    StudentAttacks_AppendCharacterUltima(Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID]), $aOut)
    Local $iCopied = StudentAttacks_GetCopiedCharacterId($iStudent)
    If $iCopied >= 0 Then StudentAttacks_AppendCharacterUltima($iCopied, $aOut)
    Return UBound($aOut)
EndFunc

Func StudentAttacks_AppendCharacterUltima($iCharacterId, ByRef $aOut)
    For $i = 0 To UBound($g_aCharacterAttacks) - 1
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_CHARACTER_ID]) <> Int($iCharacterId) Then ContinueLoop
        If Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_WEIGHT]) <> $STUDENT_ATTACK_WEIGHT_ULTIMA Then ContinueLoop
        Local $iIndex = StudentAttacks_GetIndexById(Int($g_aCharacterAttacks[$i][$CHARACTER_ATTACK_ATTACK_ID]))
        If $iIndex < 0 Then ContinueLoop
        For $j = 0 To UBound($aOut) - 1
            If $aOut[$j] = $iIndex Then Return
        Next
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $iIndex
    Next
EndFunc

; Index de l'ultime du CARACTERE de l'eleve, -1 s'il n'en a pas.
Func StudentAttacks_GetUltimaIndex($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return -1
    Local $aOut[0]
    StudentAttacks_AppendCharacterUltima(Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID]), $aOut)
    If UBound($aOut) = 0 Then Return -1
    Return $aOut[0]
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

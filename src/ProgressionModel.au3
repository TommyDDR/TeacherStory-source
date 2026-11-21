#include-once
#include "SaveDb.au3"
#include "StateScene.au3"

Global Const $PROGRESSION_XP_MAX = -1

; Table teacher_progression prechargee en memoire (issue #737). C'etait le
; DERNIER modele a interroger SQLite a la LECTURE : tous les autres
; (ItemsModel, SkillsModel, ValeursModel, HatsModel, StudentAttacksDb...)
; chargent leurs definitions une fois au demarrage.
; Or Progression_GetXpRequiredForLevel et Progression_IsTeacherAtGradeCap sont
; appelees depuis RenderOutGameUi_DrawXpPopup et MissionEnd_DrawXpPopup, qui
; sont dessinees HORS cache : survoler la barre d'XP declenchait deux requetes
; SQLite (query + fetch + finalize) a chaque frame.
; Indexe par niveau : xp requis, type de recompense, plafond de grade.
Global Enum _
    $PROGRESSION_DEF_LEVEL = 0, _
    $PROGRESSION_DEF_XP_REQUIRED, _
    $PROGRESSION_DEF_REWARD_TYPE, _
    $PROGRESSION_DEF_GRADE_CAP, _
    $PROGRESSION_DEF_MAX

Global $g_aProgressionDefs[0][$PROGRESSION_DEF_MAX]
Global $g_bProgressionDefsLoaded = False

; Chargement paresseux : appele au demarrage (Game_Init) mais aussi par chaque
; accesseur, pour rester correct si la base est ouverte plus tard ou recreee.
Func Progression_EnsureDefinitions()
    If $g_bProgressionDefsLoaded Then
        Return (UBound($g_aProgressionDefs) > 0)
    EndIf
    Return Progression_LoadDefinitions()
EndFunc

Func Progression_LoadDefinitions()
    ReDim $g_aProgressionDefs[0][$PROGRESSION_DEF_MAX]
    $g_bProgressionDefsLoaded = False

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT level, xp_required, reward_type, grade_cap FROM teacher_progression ORDER BY level", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aProgressionDefs[$iCount + 1][$PROGRESSION_DEF_MAX]
        $g_aProgressionDefs[$iCount][$PROGRESSION_DEF_LEVEL] = Int(Number($aRow[0]))
        $g_aProgressionDefs[$iCount][$PROGRESSION_DEF_XP_REQUIRED] = Int(Number($aRow[1]))
        $g_aProgressionDefs[$iCount][$PROGRESSION_DEF_REWARD_TYPE] = String($aRow[2])
        $g_aProgressionDefs[$iCount][$PROGRESSION_DEF_GRADE_CAP] = Int(Number($aRow[3]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    $g_bProgressionDefsLoaded = True
    Return ($iCount > 0)
EndFunc

; A appeler si la base de sauvegarde est recreee (workflow de reset explicite,
; cf. AGENTS.md) : le prochain accesseur rechargera la table.
Func Progression_InvalidateDefinitions()
    $g_bProgressionDefsLoaded = False
    ReDim $g_aProgressionDefs[0][$PROGRESSION_DEF_MAX]
EndFunc

Func Progression_FindIndexByLevel($iLevel)
    If Not Progression_EnsureDefinitions() Then
        Return -1
    EndIf
    $iLevel = Int($iLevel)
    For $i = 0 To UBound($g_aProgressionDefs) - 1
        If $g_aProgressionDefs[$i][$PROGRESSION_DEF_LEVEL] = $iLevel Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Progression_GetXpRequiredForLevel($iLevel)
    Local $iIndex = Progression_FindIndexByLevel($iLevel)
    If $iIndex < 0 Then
        Return $PROGRESSION_XP_MAX
    EndIf
    Return Int($g_aProgressionDefs[$iIndex][$PROGRESSION_DEF_XP_REQUIRED])
EndFunc

Func Progression_GetRewardTypeForLevel($iLevel)
    Local $iIndex = Progression_FindIndexByLevel($iLevel)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Return String($g_aProgressionDefs[$iIndex][$PROGRESSION_DEF_REWARD_TYPE])
EndFunc

; Plus petit niveau dont grade_cap vaut $iGrade (les lignes sont triees par
; niveau au chargement, le premier trouve est donc le bon).
Func Progression_GetMaxLevelForGrade($iGrade)
    If Not Progression_EnsureDefinitions() Then
        Return 1
    EndIf

    $iGrade = Int($iGrade)
    For $i = 0 To UBound($g_aProgressionDefs) - 1
        If $g_aProgressionDefs[$i][$PROGRESSION_DEF_GRADE_CAP] = $iGrade Then
            Return Int($g_aProgressionDefs[$i][$PROGRESSION_DEF_LEVEL])
        EndIf
    Next

    Return Progression_GetHighestLevel()
EndFunc

Func Progression_GetHighestLevel()
    If Not Progression_EnsureDefinitions() Then
        Return 1
    EndIf

    Local $iLevel = 1
    For $i = 0 To UBound($g_aProgressionDefs) - 1
        Local $iCandidate = Int($g_aProgressionDefs[$i][$PROGRESSION_DEF_LEVEL])
        If $iCandidate > $iLevel Then
            $iLevel = $iCandidate
        EndIf
    Next
    Return $iLevel
EndFunc

Func Progression_IsTeacherAtGradeCap()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then $iGrade = 1

    Return (Int($g_tScene[$SCENE_PROF_LEVEL]) >= Progression_GetMaxLevelForGrade($iGrade))
EndFunc

; Sous le plafond de grade, l'XP s'accumule sans limite (au-dela du requis, en
; attendant le choix de skill, issue #379). Au niveau maximum du grade, elle
; monte comme dans l'original jusqu'au requis du niveau, puis la jauge reste
; pleine : « Une fois votre jauge d'experience pleine, vous resterez au niveau
; actuel » (ecran des vacances, issue #1365).
Func Progression_CanTeacherGainExperience()
    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    If $iRequired <= 0 Then
        Return False
    EndIf
    If Progression_IsTeacherAtGradeCap() Then
        Return (Int($g_tScene[$SCENE_PROF_XP]) < $iRequired)
    EndIf
    Return True
EndFunc

; Part d'un gain de $iXpDelta que James recoit vraiment : tout sous le plafond
; de grade, le reste a remplir de la jauge au niveau maximum, 0 jauge pleine.
Func Progression_GetGainableXp($iXpDelta)
    $iXpDelta = Int($iXpDelta)
    If $iXpDelta <= 0 Or Not Progression_CanTeacherGainExperience() Then
        Return 0
    EndIf
    If Not Progression_IsTeacherAtGradeCap() Then
        Return $iXpDelta
    EndIf
    Local $iRoom = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL])) - Int($g_tScene[$SCENE_PROF_XP])
    If $iXpDelta > $iRoom Then
        Return $iRoom
    EndIf
    Return $iXpDelta
EndFunc

; Jauge pleine : XP au moins egale au requis du niveau (choix de skill en
; attente, ou niveau maximum du grade rempli), ou dernier niveau sans requis.
; C'est l'etat ou la jauge clignote entre ses deux couleurs (issue #1365).
Func Progression_IsTeacherXpBarFull()
    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    If $iRequired <= 0 Then
        Return True
    EndIf
    Return (Int($g_tScene[$SCENE_PROF_XP]) >= $iRequired)
EndFunc

; Jauge affichee pleine, avec son animation (issue #1365) : jauge pleine, ou
; niveau maximum du grade, ou elle reste toujours pleine quelle que soit l'XP.
Func Progression_IsTeacherXpBarShownFull()
    Return Progression_IsTeacherAtGradeCap() Or Progression_IsTeacherXpBarFull()
EndFunc

; Au niveau maximum du grade, l'XP ne depasse jamais le requis du niveau
; (jauge pleine) : l'excedent d'un passage de niveau ou d'une sauvegarde est
; perdu.
Func Progression_ClampXpAtGradeCap()
    If Not Progression_IsTeacherAtGradeCap() Then
        Return
    EndIf
    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    If $iRequired <= 0 Then
        $g_tScene[$SCENE_PROF_XP] = 0
    ElseIf Int($g_tScene[$SCENE_PROF_XP]) > $iRequired Then
        $g_tScene[$SCENE_PROF_XP] = $iRequired
    EndIf
EndFunc

Func Progression_NormalizeTeacherState()
    If Int($g_tScene[$SCENE_PROF_GRADE]) < 1 Then
        $g_tScene[$SCENE_PROF_GRADE] = 1
    EndIf

    If Int($g_tScene[$SCENE_PROF_LEVEL]) < 1 Then
        $g_tScene[$SCENE_PROF_LEVEL] = 1
    EndIf

    If Int($g_tScene[$SCENE_PROF_XP]) < 0 Then
        $g_tScene[$SCENE_PROF_XP] = 0
    EndIf

    Local $iMaxLevel = Progression_GetMaxLevelForGrade(Int($g_tScene[$SCENE_PROF_GRADE]))
    If Int($g_tScene[$SCENE_PROF_LEVEL]) >= $iMaxLevel Then
        $g_tScene[$SCENE_PROF_LEVEL] = $iMaxLevel
        Progression_ClampXpAtGradeCap()
    EndIf
EndFunc

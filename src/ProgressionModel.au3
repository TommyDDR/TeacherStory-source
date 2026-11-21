#include-once
#include "SaveDb.au3"
#include "StateScene.au3"

Global Const $PROGRESSION_XP_MAX = -1
; Dernier grade avec son icone (grade9.png). Au-dela, James monte toujours de
; grade aux grandes vacances (et garde une competence de plus), mais tout se
; passe comme s'il rejouait ce grade en boucle : icone, nom, prime du professeur
; du mois (issue #1365).
Global Const $PROGRESSION_LOOP_GRADE = 9
; Toutes les competences possedees (issue #1367) : plus de niveau maximum de
; grade, James monte de niveau a l'infini. Pose par SkillChoice (qui seul sait ce
; que James possede) a chaque changement de ses competences.
Global $g_bProgressionEndless = False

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

Func Progression_SetEndless($bEndless)
    $g_bProgressionEndless = ($bEndless = True)
EndFunc

Func Progression_IsEndless()
    Return $g_bProgressionEndless
EndFunc

; XP requise de chaque niveau au-dela du dernier de la table, en progression
; infinie (issue #1367) : celle du niveau qui precede le dernier (3771).
Func Progression_GetEndlessXpRequired()
    Return Progression_GetXpRequiredForLevel(Progression_GetHighestLevel() - 1)
EndFunc

Func Progression_GetXpRequiredForLevel($iLevel)
    If $g_bProgressionEndless And Int($iLevel) >= Progression_GetHighestLevel() And Progression_GetHighestLevel() > 1 Then
        Return Progression_GetEndlessXpRequired()
    EndIf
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

; Grade du prof tel qu'il se voit et compte : borne a 1..$PROGRESSION_LOOP_GRADE.
Func Progression_GetEffectiveGrade()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then Return 1
    If $iGrade > $PROGRESSION_LOOP_GRADE Then Return $PROGRESSION_LOOP_GRADE
    Return $iGrade
EndFunc

; Grade reel du prof, sans plafond (minimum 1) : numero affiche dans la popup
; du grade, au-dela du grade 9 qui borne icone et nom (issue #1371).
Func Progression_GetRealGrade()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then Return 1
    Return $iGrade
EndFunc

Func Progression_IsTeacherAtGradeCap()
    ; Progression infinie : plus de niveau maximum (issue #1367).
    If $g_bProgressionEndless Then Return False
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then $iGrade = 1

    Return (Int($g_tScene[$SCENE_PROF_LEVEL]) >= Progression_GetMaxLevelForGrade($iGrade))
EndFunc

; Sous le plafond de grade, l'XP s'accumule sans limite (au-dela du requis, en
; attendant le choix de skill, issue #379). Au niveau maximum du grade, tout est
; fige : jauge toujours pleine, plus d'XP ni de points au classement (« vous
; resterez au niveau actuel et ne gagnerez plus de points pour le classement »,
; ecran des vacances, issue #1365).
Func Progression_CanTeacherGainExperience()
    If Progression_IsTeacherAtGradeCap() Then
        Return False
    EndIf
    Return (Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL])) > 0)
EndFunc

; Part d'un gain de $iXpDelta que James recoit vraiment : tout sous le plafond
; de grade, rien au niveau maximum.
Func Progression_GetGainableXp($iXpDelta)
    $iXpDelta = Int($iXpDelta)
    If $iXpDelta <= 0 Or Not Progression_CanTeacherGainExperience() Then
        Return 0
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

; Au niveau maximum du grade, l'XP est figee a 0 (jauge affichee pleine) :
; l'excedent d'un passage de niveau ou d'une sauvegarde est perdu.
Func Progression_ClampXpAtGradeCap()
    If Progression_IsTeacherAtGradeCap() Then
        $g_tScene[$SCENE_PROF_XP] = 0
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

    ; Progression infinie (issue #1367) : un niveau au-dela du maximum est permis.
    If $g_bProgressionEndless Then Return
    Local $iMaxLevel = Progression_GetMaxLevelForGrade(Int($g_tScene[$SCENE_PROF_GRADE]))
    If Int($g_tScene[$SCENE_PROF_LEVEL]) >= $iMaxLevel Then
        $g_tScene[$SCENE_PROF_LEVEL] = $iMaxLevel
        Progression_ClampXpAtGradeCap()
    EndIf
EndFunc

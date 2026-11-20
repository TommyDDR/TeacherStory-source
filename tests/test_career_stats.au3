#include-once
#include "..\src\CareerStats.au3"
#include "..\src\Localization.au3"
#include "_assert.au3"
#include "_db.au3"

; Statistiques de carriere sous les records du classement (issue #1317).
;
; Contrat teste :
;
;   1. LE FORMAT : temps de jeu en « jjjj hh:mm:ss » (secondes tronquees, duree
;      negative a zero), entier pour les autres statistiques.
;   2. LES COMPTEURS : un ajout nul ou negatif ne change rien ; cles prefixees
;      « stat_ », uniques, toutes libellees en francais.
;   3. LA BASE : les compteurs ecrits par CareerStats_Flush dans save.records se
;      relisent au chargement, le temps de jeu y est ajoute, les records n'y
;      sont pas pris pour des statistiques.
;   4. LE BUDGET : Budget_Earn est le seul point d'entree des gains (le budget
;      gagne de la carriere n'en oublie aucun).

Func Test_CareerStats()
    _Test_Section("Statistiques de carriere (#1317)")

    ; --- 1. Format ------------------------------------------------------------
    _eq(CareerStatsRules_FormatDuration(0), "0000 00:00:00", "duree nulle")
    _eq(CareerStatsRules_FormatDuration(59.9), "0000 00:00:59", "secondes tronquees")
    _eq(CareerStatsRules_FormatDuration(3661), "0000 01:01:01", "une heure, une minute, une seconde")
    _eq(CareerStatsRules_FormatDuration(86399), "0000 23:59:59", "veille du premier jour")
    _eq(CareerStatsRules_FormatDuration(90061), "0001 01:01:01", "un jour passe")
    _eq(CareerStatsRules_FormatDuration(9999 * 86400 + 3599), "9999 00:59:59", "9999 jours")
    _eq(CareerStatsRules_FormatDuration(-5), "0000 00:00:00", "duree negative a zero")
    _eq(CareerStatsRules_FormatValue($CAREER_STAT_PLAY_SECONDS, 3600), "0000 01:00:00", "temps de jeu mis en forme")
    _eq(CareerStatsRules_FormatValue($CAREER_STAT_BUDGET_EARNED, 125), "125", "autre statistique : entier")

    ; --- 2. Compteurs ---------------------------------------------------------
    _eq(CareerStatsRules_Accumulate(10, 5), 15, "ajout positif")
    _eq(CareerStatsRules_Accumulate(10, 0), 10, "ajout nul ignore")
    _eq(CareerStatsRules_Accumulate(10, -3), 10, "ajout negatif ignore")
    _ok(Not CareerStatsRules_IsStatKey("max_beaten"), "un record n'est pas une statistique")

    L10n_Init("fr")
    Local $aKeys = CareerStatsRules_GetDisplayKeys()
    _eq(UBound($aKeys), 15, "quinze statistiques affichees")
    Local $mSeen[], $sBad = ""
    For $i = 0 To UBound($aKeys) - 1
        If Not CareerStatsRules_IsStatKey($aKeys[$i]) Then $sBad &= $aKeys[$i] & "(prefixe) "
        If MapExists($mSeen, $aKeys[$i]) Then $sBad &= $aKeys[$i] & "(doublon) "
        $mSeen[$aKeys[$i]] = True
        Local $sLabelKey = "Ranking_Stat_" & $aKeys[$i]
        If L10n_Get($sLabelKey) = $sLabelKey Or L10n_Get($sLabelKey) = "" Then $sBad &= $aKeys[$i] & "(libelle) "
    Next
    _eq($sBad, "", "cles prefixees, uniques et libellees")

    ; --- 3. Base --------------------------------------------------------------
    _Test_OpenSharedSeededDb()
    _SQLite_Exec($g_hSaveDb, "DELETE FROM records")
    _SQLite_Exec($g_hSaveDb, "INSERT INTO records (record_key, value) VALUES ('max_beaten', 7)")
    CareerStats_Load()
    _eq(CareerStats_Get($CAREER_STAT_STUDENTS_BEATEN), 0, "partie neuve : compteur a zero")
    _eq(CareerStats_Get("max_beaten"), 0, "un record n'est pas charge comme statistique")

    CareerStats_Add($CAREER_STAT_STUDENTS_BEATEN)
    CareerStats_Add($CAREER_STAT_STUDENTS_BEATEN)
    CareerStats_Add($CAREER_STAT_BOREDOM_REMOVED, 4)
    CareerStats_Add($CAREER_STAT_BOREDOM_REMOVED, -2)
    _eq(CareerStats_Get($CAREER_STAT_STUDENTS_BEATEN), 2, "deux eleves battus en memoire")
    _eq(CareerStats_Get($CAREER_STAT_BOREDOM_REMOVED), 4, "un retrait negatif ne decompte pas")
    _ok(CareerStats_Flush(), "ecriture des compteurs")
    _eq(_Test_Scalar("SELECT value FROM records WHERE record_key = '" & $CAREER_STAT_STUDENTS_BEATEN & "'"), 2, "compteur ecrit dans save.records")
    _eq(_Test_Scalar("SELECT value FROM records WHERE record_key = 'max_beaten'"), 7, "les records sont intacts")
    _ok(_Test_Scalar("SELECT COUNT(*) FROM records WHERE record_key = '" & $CAREER_STAT_PLAY_SECONDS & "'") = 1, "temps de jeu ecrit")

    ; Temps de jeu deja enregistre : relu puis prolonge par l'horloge.
    _SQLite_Exec($g_hSaveDb, "UPDATE records SET value = 3600 WHERE record_key = '" & $CAREER_STAT_PLAY_SECONDS & "'")
    CareerStats_Load()
    _eq(CareerStats_Get($CAREER_STAT_STUDENTS_BEATEN), 2, "compteur relu au chargement")
    Local $fPlay = CareerStats_Get($CAREER_STAT_PLAY_SECONDS)
    _ok($fPlay >= 3600 And $fPlay < 3610, "temps de jeu relu et prolonge (" & $fPlay & ")")
    CareerStats_Add($CAREER_STAT_STUDENTS_BEATEN)
    CareerStats_Flush()
    _eq(_Test_Scalar("SELECT value FROM records WHERE record_key = '" & $CAREER_STAT_STUDENTS_BEATEN & "'"), 3, "cumul sur plusieurs sessions")
    _ok(Number(_Test_Scalar("SELECT value FROM records WHERE record_key = '" & $CAREER_STAT_PLAY_SECONDS & "'")) >= 3600, "le temps de jeu ne recule pas")
    _SQLite_Exec($g_hSaveDb, "DELETE FROM records")

    ; --- 4. Budget ------------------------------------------------------------
    _Test_CareerStats_SingleEarnEntry()
EndFunc

; Balayage des sources, lignes de commentaire exclues : aucun ajout direct au
; budget hors de Budget_Earn (SkillsLogic.au3).
Func _Test_CareerStats_SingleEarnEntry()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then
        _ok(False, "sources introuvables")
        Return
    EndIf

    Local $sDirectGains = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop

        Local $aLines = StringSplit(StringReplace(FileRead($sDir & $sFile), @CRLF, @LF), @LF, 2)
        For $i = 0 To UBound($aLines) - 1
            Local $sLine = StringStripWS($aLines[$i], 1)
            If StringLeft($sLine, 1) = ";" Then ContinueLoop
            ; Ajout direct : « BUDGET] = ... + x » ou « BUDGET] += x ».
            If StringRegExp($sLine, "SCENE_PROF_BUDGET\]\s*(\+=|=[^=].*\+\s*\S)") Then
                $sDirectGains &= $sFile & " "
            EndIf
        Next
    WEnd
    FileClose($hSearch)

    _eq(StringStripWS($sDirectGains, 3), "SkillsLogic.au3", "seul Budget_Earn ajoute du budget")
EndFunc

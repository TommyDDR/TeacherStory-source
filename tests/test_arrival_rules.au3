#include-once
#include "..\src\ArrivalRules.au3"
#include "_assert.au3"

; Arrivee en classe, variantes matin et apres-midi de l'original (issue #1199) :
; tirage du crash du scooter, replique de debut de cours selon la matiere,
; teinte de l'apres-midi.

Func Test_ArrivalRules()
    _Test_Section("Arrivee en classe : matin et apres-midi (#1199)")

    ; --- Crash du scooter : Std.random(100) < 4 ------------------------------
    Local $iCrashes = 0
    For $iRoll = 0 To 99
        If ArrivalRules_IsCrash($iRoll) Then $iCrashes += 1
    Next
    _eq($iCrashes, 4, "crash : 4 tirages sur 100")
    _ok(ArrivalRules_IsCrash(0) And ArrivalRules_IsCrash(3), "crash : tirages 0 a 3")
    _ok(Not ArrivalRules_IsCrash(4) And Not ArrivalRules_IsCrash(99), "pas de crash de 4 a 99")

    ; --- Replique de debut de cours ------------------------------------------
    _eq(ArrivalRules_StartSayGroup($COURSE_TYPE_MATHS), "m_start_maths", "maths : m_start_maths")
    _eq(ArrivalRules_StartSayGroup($COURSE_TYPE_SCIENCES), "m_start_science", "sciences : m_start_science")
    _eq(ArrivalRules_StartSayGroup($COURSE_TYPE_HISTORY_GEO), "m_start_history", "histoire-geo : m_start_history")
    _eq(ArrivalRules_StartSayGroup(99), "m_start_native", "matiere inconnue : repli m_start_native")

    ; --- Teinte de l'apres-midi : colorize(0xFFC600, 0.07, 0.93) --------------
    _eq(Hex($ARRIVAL_AFTERNOON_TINT_RGB, 6), "FFC600", "teinte : 0xFFC600")
    _eq($ARRIVAL_AFTERNOON_TINT_RATIO, 0.07, "teinte : 7 %")

    ; --- Sons et « Fight » ---------------------------------------------------
    _eq($ARRIVAL_CRASH_VOLUME & "," & $ARRIVAL_CRASH_PAN, "0.4,-0.8", "crash : play(0.4, -0.8)")
    _eq($ARRIVAL_CRASH_SHAKE_DELAY_MS & "," & $ARRIVAL_CRASH_SHAKE_POW & "," & $ARRIVAL_CRASH_SHAKE_MS & "," & $ARRIVAL_CRASH_WAIT_MS, _
            "800,1,1000,2000", "crash : 800 >> shake(1, 1000) ; 2000")
    _eq($ARRIVAL_BUILDING_DOOR_OPEN_VOLUME & "," & $ARRIVAL_BUILDING_DOOR_CREEK_VOLUME & "," & $ARRIVAL_BUILDING_DOOR_PAN, _
            "0.2,0.1,-1", "porte de l'ecole : doorOpen(0.2, -1), doorCreek(0.1, -1)")
    _eq($ARRIVAL_SUITCASE_DROP_VOLUME, 0.2, "mallette posee : drop01(0.2)")
    _eq(Hex(BitAND($ARRIVAL_FIGHT_TEXT_COLOR, 0xFFFFFF), 6), "D70000", "Fight : texte 0xD70000")
    _eq($ARRIVAL_FIGHT_DELAY_MS & "," & $ARRIVAL_FIGHT_FLASH_ALPHA & "," & $ARRIVAL_FIGHT_FLASH_MS, "200,0.5,1700", _
            "Fight : 200 >> flashBang(0.5, 1700)")

    ; --- La cinematique lit le moment de la journee --------------------------
    Local $sSource = FileRead(@ScriptDir & "\..\src\RoomCutscenes.au3")
    Local $aBuild = StringRegExp($sSource, "(?is)Func\s+School_BuildArrivalCutscene\s*\(.*?\r?\nEndFunc", 3)
    _eq(UBound($aBuild), 1, "School_BuildArrivalCutscene est definie une fois")
    If UBound($aBuild) = 1 Then
        _ok(StringInStr($aBuild[0], "Mission_IsMorningCourse(") > 0, "la variante est choisie par Mission_IsMorningCourse")
        _ok(StringInStr($aBuild[0], "ArrivalRules_StartSayGroup(") > 0, "la replique suit la matiere du cours")
        _ok(StringInStr($aBuild[0], "TeacherSuitcase_Set(") > 0, "la mallette suit le moment de la journee")
    EndIf
    ; --- Couleurs de la banniere (issue #1292) -------------------------------
    _eq(Hex(ArrivalRules_BannerSubjectRgb($COURSE_TYPE_HISTORY_GEO), 6), "99BD09", "banniere : histoire-geo")
    _eq(Hex(ArrivalRules_BannerSubjectRgb($COURSE_TYPE_SCIENCES), 6), "5EEACA", "banniere : sciences")
    _eq(Hex(ArrivalRules_BannerSubjectRgb($COURSE_TYPE_MATHS), 6), "EFB358", "banniere : maths")
    _eq(Hex(ArrivalRules_BannerSubjectRgb(99), 6), "FFFFFF", "banniere : matiere inconnue en blanc")
    _eq(Hex(ArrivalRules_BannerGlowRgb(0xFFFFFF), 6), "666666", "contour : blanc a 40 %")
    _eq(Hex(ArrivalRules_BannerGlowRgb(0x99BD09), 6), "526604", "contour : la plus forte composante vaut 0x66")
    _eq(Hex(ArrivalRules_BannerGlowRgb(0xB7C5D5), 6), "575E66", "contour : ligne de la salle")
    _eq(ArrivalRules_BannerGlowRgb(0x000000), 0, "contour : noir reste noir")

    Local $aBegin = StringRegExp($sSource, "(?is)Func\s+School_BeginCourseArrival\s*\(.*?\r?\nEndFunc", 3)
    _eq(UBound($aBegin), 1, "School_BeginCourseArrival est definie une fois")
    If UBound($aBegin) = 1 Then
        _ok(StringInStr($aBegin[0], "StudentAttacks_ClearPendingTurns(") > 0, _
                "l'arrivee en classe vide la file des tours d'eleves du cours precedent")
    EndIf
EndFunc

#include-once
#include "..\src\HitRules.au3"
#include "_assert.au3"

; Tests du jet d'un coup : critique, resistance, degats, soins (issue #1197).
;
; Contrat teste : UN jet de 0 a 99 decide a la fois du critique (haut de la
; plage) et de la resistance (bas de la plage), jamais les deux ; les chances de
; base et les arrondis sont ceux de l'original. Une derive ici est muette en jeu :
; 1 % ou 5 % de critique ne se distinguent qu'en comptant des centaines de coups.

Func _Test_HitRulesReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Nombre de jets (0 a 99) qui donnent la nature $iType.
Func _Test_HitRulesCount($iType, $iDamage, $iCritPct, $iResistPct, $bZeroIsResist = False)
    Local $iCount = 0
    For $iRoll = 0 To $HIT_ROLL_SIDES - 1
        If HitRules_Resolve($iRoll, $iDamage, $iCritPct, $iResistPct, $bZeroIsResist) = $iType Then $iCount += 1
    Next
    Return $iCount
EndFunc

Func Test_HitRules()
    _Test_Section("HitRules (critique et resistance #1197)")

    ; --- Chances de base -----------------------------------------------------
    _eq($HIT_TEACHER_CRIT_PCT, 1, "critique de James : 1 % de base")
    _eq($HIT_STUDENT_CRIT_PCT, 1, "critique d'un eleve sur James : 1 %")
    _eq($HIT_TEACHER_RESIST_PCT, 2, "resistance de James : 2 % de base")
    _eq($HIT_STUDENT_RESIST_PCT, 0, "resistance d'un eleve : 0 % de base")
    _eq(HitRules_TeacherCritChance(0), 1, "critique de James sans passif : 1 %")
    _eq(HitRules_TeacherCritChance(6), 7, "critique de James, 3 niveaux a +2 : 7 %")
    _eq(HitRules_TeacherCritChance(6, 20), 27, "critique de James dans le rang de Tippex : +20")
    _eq(HitRules_TeacherResistChance(0), 2, "resistance de James sans passif : 2 %")
    _eq(HitRules_TeacherResistChance(12), 14, "resistance de James, 6 niveaux a +2 : 14 %")
    _eq(HitRules_TeacherResistChance(12, 15), 29, "resistance de James avec Eddy : +15")

    ; --- Un seul jet : critique en haut, resistance en bas -------------------
    _eq(HitRules_Resolve(99, 3, 1, 2), $GFB_HIT_CRITIC, "jet 99 a 1 % de critique : critique")
    _eq(HitRules_Resolve(98, 3, 1, 2), $GFB_HIT_NORMAL, "jet 98 a 1 % de critique : coup ordinaire")
    _eq(HitRules_Resolve(0, 3, 1, 2), $GFB_HIT_RESIST, "jet 0 a 2 % de resistance : resiste")
    _eq(HitRules_Resolve(1, 3, 1, 2), $GFB_HIT_RESIST, "jet 1 a 2 % de resistance : resiste")
    _eq(HitRules_Resolve(2, 3, 1, 2), $GFB_HIT_NORMAL, "jet 2 a 2 % de resistance : coup ordinaire")
    _eq(_Test_HitRulesCount($GFB_HIT_CRITIC, 3, 7, 14), 7, "7 % de critique : 7 jets sur 100")
    _eq(_Test_HitRulesCount($GFB_HIT_RESIST, 3, 7, 14), 14, "14 % de resistance : 14 jets sur 100")
    _eq(_Test_HitRulesCount($GFB_HIT_NORMAL, 3, 7, 14), 79, "le reste : 79 coups ordinaires")
    _eq(_Test_HitRulesCount($GFB_HIT_CRITIC, 3, 0, 0), 0, "0 % de critique : jamais")
    _eq(_Test_HitRulesCount($GFB_HIT_RESIST, 3, 0, 0), 0, "0 % de resistance : jamais")
    ; Plages qui se recouvrent : le critique passe en premier.
    _eq(_Test_HitRulesCount($GFB_HIT_CRITIC, 3, 60, 60), 60, "plages recouvrantes : le critique garde ses 60 jets")
    _eq(_Test_HitRulesCount($GFB_HIT_RESIST, 3, 60, 60), 40, "plages recouvrantes : la resistance n'a que le reste")

    ; --- Coup nul ------------------------------------------------------------
    _eq(_Test_HitRulesCount($GFB_HIT_CRITIC, 0, 100, 0, True), 0, "un coup nul n'est jamais critique")
    _eq(_Test_HitRulesCount($GFB_HIT_RESIST, 0, 1, 2, True), 100, "un coup nul sur James est toujours resiste")
    _eq(_Test_HitRulesCount($GFB_HIT_RESIST, 0, 1, 0, False), 0, "un coup nul de James n'est pas un coup resiste")

    ; --- Degats --------------------------------------------------------------
    _eq(HitRules_TeacherDamage(3, $GFB_HIT_NORMAL), 3, "James, coup ordinaire : degats inchanges")
    _eq(HitRules_TeacherDamage(3, $GFB_HIT_CRITIC), 6, "James, critique : degats doubles")
    _eq(HitRules_TeacherDamage(3, $GFB_HIT_RESIST), 0, "James, coup resiste : aucun degat")
    _eq(HitRules_StudentDamage(4, $GFB_HIT_NORMAL), 4, "eleve, coup ordinaire : degats inchanges")
    _eq(HitRules_StudentDamage(4, $GFB_HIT_CRITIC), 6, "eleve, critique : 4 x 1,5 = 6")
    _eq(HitRules_StudentDamage(1, $GFB_HIT_CRITIC), 2, "eleve, critique : 1,5 arrondi a 2")
    _eq(HitRules_StudentDamage(3, $GFB_HIT_CRITIC), 5, "eleve, critique : 4,5 arrondi a 5")
    _eq(HitRules_StudentDamage(5, $GFB_HIT_CRITIC), 8, "eleve, critique : 7,5 arrondi a 8")
    _eq(HitRules_StudentDamage(4, $GFB_HIT_RESIST), 0, "eleve, coup resiste : aucun degat")

    ; --- Jet tire ------------------------------------------------------------
    SRandom(1197)
    Local $bInRange = True
    For $i = 1 To 500
        Local $iRoll = HitRules_Roll()
        If $iRoll < 0 Or $iRoll > 99 Or $iRoll <> Int($iRoll) Then $bInRange = False
    Next
    _ok($bInRange, "le jet est un entier de 0 a 99")

    ; --- Soins ---------------------------------------------------------------
    _eq(HitRules_HealAmount(15, 0), 15, "verre sans Fin gourmet : 15")
    _eq(HitRules_HealAmount(15, 10), 17, "verre, Fin gourmet niv 1 : 16,5 arrondi a 17")
    _eq(HitRules_HealAmount(15, 20), 18, "verre, Fin gourmet niv 2 : 18")
    _eq(HitRules_HealAmount(20, 10), 22, "bouteille, Fin gourmet niv 1 : 22")
    _eq(HitRules_HealAmount(20, 20), 24, "bouteille, Fin gourmet niv 2 : 24")
    _eq(HitRules_HealAmount(30, 10), 33, "jerrican, Fin gourmet niv 1 : 33")
    _eq(HitRules_HealAmount(30, 20), 36, "jerrican, Fin gourmet niv 2 : 36")
    _eq(HitRules_HealAmount(0, 20), 0, "objet sans soin : 0")

    ; --- Cablage (lecture de src\) --------------------------------------------
    ; Les deux points de degats tirent leur coup par le jet unique, et plus aucun
    ; jet a part ne decide d'un critique ou d'une resistance.
    Local $sStudent = _Test_HitRulesReadSrc("StudentAttacksLogic.au3")
    Local $sSkills = _Test_HitRulesReadSrc("SkillsLogic.au3")
    Local $sMain = _Test_HitRulesReadSrc("main.au3")
    _ok(StringRegExp($sStudent, "(?s)Func StudentAttacks_DealTeacherDamage\(.*?HitRules_Resolve\(HitRules_Roll\(\).*?EndFunc") = 1, _
            "le coup d'un eleve sur James passe par le jet unique")
    _ok(StringRegExp($sSkills, "(?s)Func Skills_GetTeacherDirectDamageValue\(.*?HitRules_Resolve\(HitRules_Roll\(\).*?EndFunc") = 1, _
            "le coup de James sur un eleve passe par le jet unique")
    _ok(StringInStr($sMain, "$TEACHER_BASE_CRIT_CHANCE") = 0 And StringInStr($sMain, "$TEACHER_BASE_DAMAGE_RESIST_CHANCE") = 0, _
            "les anciennes chances de base (5 %) sont retirees")
    _ok(StringInStr(_Test_HitRulesReadSrc("CourseAssistant.au3"), 'Teacher_ShowFloatingText("TIPPEX"') = 0, _
            "Tippex n'ajoute plus un point de degat a part")
    ; Assistant etranger : 4 a 6 points de vie.
    _ok(StringRegExp($sMain, "(?m)^Global Const \$FOREIGN_ASSISTANT_MIN_HP = 4\s*$") = 1, "assistant etranger : 4 points de vie au moins")
    _ok(StringRegExp($sMain, "(?m)^Global Const \$FOREIGN_ASSISTANT_MAX_HP = 6\s*$") = 1, "assistant etranger : 6 points de vie au plus")
EndFunc

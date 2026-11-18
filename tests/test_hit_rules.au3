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

; Coup de base $iBase sur un eleve aux etats $sEtats (ids separes par des
; virgules, dans l'ordre de pose), critique 1 %, resistance 0 % : rend
; « degats/critique/resistance/etats consommes ».
Func _Test_HitRulesTarget($sEtats, $iBase, $bLoverNear = False)
    Local $aEtats[0]
    If $sEtats <> "" Then $aEtats = StringSplit($sEtats, ",", 2)
    Local $iDamage = $iBase, $iCrit = 1, $iResist = 0
    Local $aConsumed[0]
    HitRules_ApplyTargetStates($aEtats, $iBase, $bLoverNear, $iDamage, $iCrit, $iResist, $aConsumed)
    Local $sConsumed = ""
    For $i = 0 To UBound($aConsumed) - 1
        $sConsumed &= ($i > 0 ? "," : "") & $aConsumed[$i]
    Next
    Return $iDamage & "/" & $iCrit & "/" & $iResist & "/" & $sConsumed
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

    ; --- Attaque d'un eleve : niveau de James (#1213) --------------------------
    Local $aLvl10[5] = [1, 3, 4, 5, 6]
    Local $aLvl20[5] = [2, 3, 5, 6, 8]
    For $iLevel = 0 To 4
        _eq(HitRules_StudentAttackDamage($iLevel + 1, 1), $iLevel + 1, "James niveau 1 : attaque de niveau " & $iLevel & " inchangee")
        _eq(HitRules_StudentAttackDamage($iLevel + 1, 10), $aLvl10[$iLevel], "James niveau 10 : attaque de niveau " & $iLevel)
        _eq(HitRules_StudentAttackDamage($iLevel + 1, 20), $aLvl20[$iLevel], "James niveau 20 : attaque de niveau " & $iLevel)
    Next
    _eq(HitRules_StudentAttackDamage(0, 20), 0, "attaque a 0 : reste a 0 quel que soit le niveau")

    ; --- Attaque d'un eleve : ses etats --------------------------------------
    Local $iDmg = 2, $iCrit = 1
    HitRules_ApplyAttackerStates($iDmg, $iCrit, True, False, False)
    _eq($iDmg & "/" & $iCrit, "3/4", "Enervé : +1 degat, +3 % de critique")
    $iDmg = 0
    $iCrit = 1
    HitRules_ApplyAttackerStates($iDmg, $iCrit, True, False, False)
    _eq($iDmg, 1, "Enervé : une attaque a 0 degat fait 1")
    $iDmg = 0
    HitRules_ApplyAttackerStates($iDmg, $iCrit, False, True, False)
    _eq($iDmg, 0, "Ramollo : jamais sous 0")
    $iDmg = 3
    HitRules_ApplyAttackerStates($iDmg, $iCrit, False, True, False)
    _eq($iDmg, 2, "Ramollo : -1")
    $iDmg = 3
    HitRules_ApplyAttackerStates($iDmg, $iCrit, True, True, False)
    _eq($iDmg, 3, "Enervé et Ramollo : +1 puis -1")
    $iDmg = 3
    HitRules_ApplyAttackerStates($iDmg, $iCrit, True, False, True)
    _eq($iDmg, 0, "Inoffensif : 0, apres Enervé")

    ; --- Coup recu par un eleve : ses etats ----------------------------------
    _eq(_Test_HitRulesTarget("", 2), "2/1/0/", "sans etat : coup inchange")
    _eq(_Test_HitRulesTarget("3", 2), "1/1/0/", "Débile : -1")
    _eq(_Test_HitRulesTarget("3", 0), "0/1/0/", "Débile : jamais sous 0")
    _eq(_Test_HitRulesTarget("3,18", 3), "-2/1/0/", "Débile puis Largué : -(3 - 1)")
    _eq(_Test_HitRulesTarget("18,3", 3), "0/1/0/", "Largué puis Débile : 0")
    _eq(_Test_HitRulesTarget("22", 2), "3/1/0/22", "Attentif : +1, consomme")
    _eq(_Test_HitRulesTarget("23", 2), "4/1/0/23", "Très attentif : +2, consomme")
    _eq(_Test_HitRulesTarget("22", 0), "0/1/0/", "Attentif sur un coup nul : rien, garde")
    _eq(_Test_HitRulesTarget("18,22", 2), "-1/1/0/22", "Largué puis Attentif : la base porte, -2 + 1")
    _eq(_Test_HitRulesTarget("14", 2), "2/1/80/", "Coeur brisé : +80 % de resistance")
    _eq(_Test_HitRulesTarget("21", 2), "2/1/30/", "Discute : +30 % de resistance")
    _eq(_Test_HitRulesTarget("13", 2, True), "2/1/200/", "Amoureux tout pres : +200 % de resistance")
    _eq(_Test_HitRulesTarget("13", 2, False), "2/1/0/", "Amoureux loin : rien")
    _eq(_Test_HitRulesTarget("21,20", 2), "2/200/0/20", "Illumination : critique force, resistance annulee")
    _eq(_Test_HitRulesTarget("20,21", 2), "2/200/30/20", "resistance posee apres l'Illumination : elle compte")
    _eq(_Test_HitRulesTarget("22,23", 1), "4/1/0/22,23", "Attentif et Très attentif : +3")

    ; --- Coup recu par un eleve : le jet -------------------------------------
    _eq(HitRules_ResolveStudentHit(0, 2, 1, 80), $GFB_HIT_RESIST, "resistance d'etat : le coup est annule")
    _eq(HitRules_ResolveStudentHit(0, 2, 1, 80, True), $GFB_HIT_NORMAL, "coup sans resistance (Exercice) : jamais annule")
    _eq(HitRules_ResolveStudentHit(0, 2, 200, 0), $GFB_HIT_CRITIC, "Illumination : toujours critique")
    _eq(HitRules_ResolveStudentHit(99, -2, 200, 0), $GFB_HIT_NORMAL, "coup negatif : jamais critique")
    _eq(HitRules_ResolveStudentHit(0, -2, 1, 30), $GFB_HIT_RESIST, "coup negatif : la resistance peut l'annuler")
    _eq(HitRules_ResolveStudentHit(99, 0, 1, 0), $GFB_HIT_NORMAL, "coup nul : ni critique ni resiste")
    _eq(HitRules_TeacherDamage(4, $GFB_HIT_CRITIC), 8, "Attentif puis critique : 2 x (3 + 1)")
    _eq(HitRules_TeacherDamage(-2, $GFB_HIT_NORMAL), -2, "Largué : le coup reste negatif")

    ; --- Cablage (lecture de src\) --------------------------------------------
    ; Les deux points de degats tirent leur coup par le jet unique, et plus aucun
    ; jet a part ne decide d'un critique ou d'une resistance.
    Local $sStudent = _Test_HitRulesReadSrc("StudentAttacksLogic.au3")
    Local $sSkills = _Test_HitRulesReadSrc("SkillsLogic.au3")
    Local $sMain = _Test_HitRulesReadSrc("main.au3")
    _ok(StringRegExp($sStudent, "(?s)Func StudentAttacks_DealTeacherDamage\(.*?HitRules_Resolve\(HitRules_Roll\(\).*?EndFunc") = 1, _
            "le coup d'un eleve sur James passe par le jet unique")
    Local $sStudentLogic = _Test_HitRulesReadSrc("StudentLogic.au3")
    _ok(StringRegExp($sStudentLogic, "(?s)Func Student_TakeHit\(.*?HitRules_ApplyTargetStates\(.*?HitRules_ResolveStudentHit\(HitRules_Roll\(\).*?EndFunc") = 1, _
            "le coup recu par un eleve : ses etats, puis le jet unique (#1213)")
    _ok(StringRegExp($sSkills, "(?s)Func Skills_ApplyTeacherDirectLifeDamage\(.*?Student_TakeHit\(.*?EndFunc") = 1, _
            "le coup de James sur un eleve passe par Student_TakeHit")
    _ok(StringRegExp($sSkills, "(?s)Func Skills_ApplyTeacherDirectLife2Damage\(.*?Student_TakeHit\(.*?EndFunc") = 1, _
            "le coup de James a travers l'ennui passe par Student_TakeHit")
    _ok(StringRegExp($sSkills, "(?s)Func Skills_ResolveSequencedEntry\(.*?\$SEQUENCED_KIND_LIFE_LOSS Then.*?Student_TakeHit\(.*?\$SEQUENCED_KIND_BOMB_BLAST Then.*?Student_TakeHit\(.*?EndFunc") = 1, _
            "ticks d'Exercice / Travail personnel et souffle de la bombe : des coups ordinaires")
    _ok(StringRegExp(_Test_HitRulesReadSrc("StateScripted.au3"), "(?s)Func State_ScriptBombe\(.*?Student_TakeHit\(.*?EndFunc") = 1, _
            "tick de la bombe : un coup ordinaire")
    _ok(StringRegExp(_Test_HitRulesReadSrc("RaiseHand.au3"), "(?s)\$RH_ANS_HIT.*?Student_TakeHit\(") = 1, _
            "reponse a une main levee : un coup ordinaire")
    _ok(StringRegExp($sStudentLogic, "(?s)Func Student_ApplyBoredomDelta\((?:(?!EndFunc).)*State_") = 0, _
            "aucun etat ne modifie un retrait d'ennui")
    _ok(StringRegExp($sStudent, "(?s)Func StudentAttacks_ResolveDamages\(.*?HitRules_StudentAttackDamage\(.*?EndFunc") = 1, _
            "attaque par niveau : multiplicateur du niveau de James")
    _ok(StringRegExp($sStudent, "(?s)Func StudentAttacks_HitTeacher\(.*?StudentAttacks_ApplyAttackerStates\(.*?StudentAttacks_DealTeacherDamage\(.*?EndFunc") = 1, _
            "attaque d'un eleve : ses etats avant le jet")
    _ok(StringRegExp(_Test_HitRulesReadSrc("StateTurn.au3"), "(?s)Func StateTurn_HitTeacher\(.*?StudentAttacks_ApplyAttackerStates\(.*?EndFunc") = 1, _
            "coup porte par un etat : les etats de l'attaquant y jouent")
    Local $sSchema = _Test_HitRulesReadSrc("SaveSchema.au3")
    _ok(StringRegExp($sSchema, "'(knowledge_resist|damage_taken|damage_dealt|next_knowledge_gain|on_damage_taken)'") = 0, _
            "plus aucune regle de coup dans etat_effets : HitRules.au3 les porte")
    _ok(StringInStr($sMain, "$TEACHER_BASE_CRIT_CHANCE") = 0 And StringInStr($sMain, "$TEACHER_BASE_DAMAGE_RESIST_CHANCE") = 0, _
            "les anciennes chances de base (5 %) sont retirees")
    _ok(StringInStr(_Test_HitRulesReadSrc("CourseAssistant.au3"), 'Teacher_ShowFloatingText("TIPPEX"') = 0, _
            "Tippex n'ajoute plus un point de degat a part")
    ; Assistant etranger : 4 a 6 points de vie.
    _ok(StringRegExp($sMain, "(?m)^Global Const \$FOREIGN_ASSISTANT_MIN_HP = 4\s*$") = 1, "assistant etranger : 4 points de vie au moins")
    _ok(StringRegExp($sMain, "(?m)^Global Const \$FOREIGN_ASSISTANT_MAX_HP = 6\s*$") = 1, "assistant etranger : 6 points de vie au plus")
EndFunc

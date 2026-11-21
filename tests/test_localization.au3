#include-once
#include "..\src\Localization.au3"
#include "_assert.au3"

; Tests du socle de localisation (issue #469) : chargement + API, sans lancer le
; jeu. Migre depuis tools\test_localization.au3 vers le runner unifie.
Func Test_Localization()
    _Test_Section("Localization")

    _ok(L10n_Init("fr"), "L10n_Init('fr') retourne True")
    _eq(L10n_Locale(), "fr", "locale active = fr")

    ; Lookups UI simples
    _eq(L10n_Get("T_GoodMorning"), "Bonjour.", "T_GoodMorning")
    _eq(L10n_Get("Cust_roomWall"), "Mur chambre", "Cust_roomWall")
    _ok(StringInStr(L10n_Get("CustUnlock_sofa_1"), "canap") > 0, "CustUnlock_sofa_1 present")

    ; Cle manquante
    _eq(L10n_Get("CleInexistante"), "[CleInexistante]", "cle absente -> [cle]")
    _ok(Not L10n_Has("CleInexistante"), "L10n_Has(absente) = False")
    _ok(L10n_Has("T_GoodMorning"), "L10n_Has(presente) = True")

    ; Substitution de parametres ::x::
    _eq(L10n_Get("T_What", __L10n_P("name", "Charlotte")), "Oui Charlotte ?", "T_What + name")
    Local $mP[]
    $mP["name1"] = "Eddy"
    $mP["name2"] = "Peggy"
    _eq(L10n_Get("T_SwapTwoStudents", $mP), "Eddy et Peggy vous échangez vos places !", "T_SwapTwoStudents")
    _ok(StringInStr(L10n_Get("T_What"), "::name::") > 0, "T_What sans params garde ::name::")

    ; Random : groupe simple
    Local $sSit = L10n_Random("m_sit")
    _ok($sSit = "Asseyez-vous." Or $sSit = "Vous pouvez vous assoir.", "m_sit tire une des 2 (" & $sSit & ")")
    _eq(L10n_Random("groupe_inexistant"), "", "random groupe absent -> ''")

    ; Random : expansion de grammaire %...% (aucun token residuel sur 200 tirages)
    Local $aDeep[4] = ["m_start_native", "m_maths", "m_history", "m_science"]
    Local $bLeftover = False, $sSample = ""
    For $g = 0 To UBound($aDeep) - 1
        For $iter = 1 To 200
            Local $s = L10n_Random($aDeep[$g])
            If StringRegExp($s, "%\w+%") Then
                $bLeftover = True
                $sSample = $aDeep[$g] & " -> " & $s
                ExitLoop
            EndIf
        Next
    Next
    _ok(Not $bLeftover, "aucun %token% residuel apres expansion" & ($bLeftover ? " (" & $sSample & ")" : ""))

    ; Random + param ::pupil::
    _ok(StringInStr(L10n_Random("stock", __L10n_P("pupil", "Robert")), "::pupil::") = 0, "stock : ::pupil:: substitue")

    ; --- US #587 : phrases fixes (ui.txt) -> tirages random + marqueur budget ---
    ; Anciennes cles manuelles retirees de ui.txt (remplacees par des tirages).
    _ok(Not L10n_Has("T_LetsGo"), "T_LetsGo retiree de ui.txt")
    _ok(Not L10n_Has("T_SickLeaveGetUp"), "T_SickLeaveGetUp retiree de ui.txt")
    _ok(Not L10n_Has("BuyItemLine"), "BuyItemLine retiree de ui.txt")

    ; m_superjames : chaque replique nomme James Norray.
    _ok(StringInStr(L10n_Random("m_superjames"), "James") > 0, "m_superjames cite James")

    ; BuyTip : ::param:: substitues, marqueur _{budget} conserve pour le rendu du cochon.
    Local $mBuy[]
    $mBuy["n"] = 2
    $mBuy["cost"] = 12
    Local $sBuy = L10n_Get("BuyTip", $mBuy)
    _ok(StringInStr($sBuy, "_{budget}") > 0, "BuyTip garde le marqueur _{budget}")
    _ok(StringInStr($sBuy, "::") = 0, "BuyTip : tous les ::param:: substitues (" & $sBuy & ")")

    ; Marque de pluriel ::s:: : "s" au-dela de un seulement.
    _eq(L10n_PluralMark(0), "", "PluralMark(0) -> ''")
    _eq(L10n_PluralMark(1), "", "PluralMark(1) -> ''")
    _eq(L10n_PluralMark(2), "s", "PluralMark(2) -> 's'")
    Local $mPts[]
    $mPts["point"] = 3
    $mPts["s"] = L10n_PluralMark(3)
    _eq(L10n_Get("MissionEnd_ConfiscatedPoints", $mPts), "+3 pts", "MissionEnd_ConfiscatedPoints au pluriel")
    $mPts["point"] = 1
    $mPts["s"] = L10n_PluralMark(1)
    _eq(L10n_Get("MissionEnd_ConfiscatedPoints", $mPts), "+1 pt", "MissionEnd_ConfiscatedPoints au singulier")

    ; Meme regle pour l'objectif « redoublants » : zero et un au singulier.
    Local $mRep[]
    $mRep["n"] = 0
    $mRep["s"] = L10n_PluralMark(0)
    _eq(L10n_Get("Objective_MaxRepeaters", $mRep), "0 redoublant maximum", "Objective_MaxRepeaters a zero")
    $mRep["n"] = 2
    $mRep["s"] = L10n_PluralMark(2)
    _eq(L10n_Get("Objective_MaxRepeaters", $mRep), "2 redoublants maximum", "Objective_MaxRepeaters au pluriel")

    ; --- Tirage sans remise (issue #1344) ---------------------------------------
    ; Les trois premieres repliques d'Eddy et de Peggy ne se repetent jamais
    ; (usedReplicas de l'original).
    Local $aGroups[2] = ["m_eddy", "m_peggy"]
    Local $aUsed[0]
    For $g = 0 To UBound($aGroups) - 1
        Local $bDistinct = True, $bRecorded = True
        For $iter = 1 To 100
            ReDim $aUsed[0]
            Local $s1 = L10n_RandomDistinct($aGroups[$g], $aUsed)
            Local $s2 = L10n_RandomDistinct($aGroups[$g], $aUsed)
            Local $s3 = L10n_RandomDistinct($aGroups[$g], $aUsed)
            If $s1 = "" Or $s1 == $s2 Or $s1 == $s3 Or $s2 == $s3 Then $bDistinct = False
            If UBound($aUsed) <> 3 Then $bRecorded = False
        Next
        _ok($bDistinct, $aGroups[$g] & " : trois tirages sans remise, trois repliques differentes")
        _ok($bRecorded, $aGroups[$g] & " : chaque replique tiree est retenue")
    Next
    ReDim $aUsed[0]
    _eq(L10n_RandomDistinct("groupe_inexistant", $aUsed), "", "tirage sans remise d'un groupe absent -> ''")
    _eq(UBound($aUsed), 0, "un groupe absent ne retient rien")
    ; Groupe epuise : le tirage rend la main avec une ligne deja dite.
    ReDim $aUsed[0]
    Local $sSit1 = L10n_RandomDistinct("m_sit", $aUsed)
    Local $sSit2 = L10n_RandomDistinct("m_sit", $aUsed)
    Local $sSit3 = L10n_RandomDistinct("m_sit", $aUsed)
    _ok($sSit1 <> $sSit2, "m_sit : les deux repliques du groupe sortent d'abord")
    _ok($sSit3 = $sSit1 Or $sSit3 = $sSit2, "m_sit epuise : une replique deja dite revient")
    Local $sRoom = FileRead(@ScriptDir & "\..\src\RoomCutscenes.au3")
    _ok(StringInStr($sRoom, 'L10n_RandomDistinct("m_eddy", $g_aStaffRoomEddyUsedLines)') > 0, "Eddy tire ses repliques sans remise")
    _ok(StringInStr($sRoom, 'L10n_RandomDistinct("m_peggy", $g_aStaffRoomPeggyUsedLines)') > 0, "Peggy tire ses repliques sans remise")

    ; --- Texte de la note gagnee (issue #1344) ----------------------------------
    ; Tx.LevelUp de l'original : « Note: +n ».
    _eq(L10n_Get("LevelUp", __L10n_P("gain", "0.5")), "Note: +0.5", "LevelUp : le texte de l'original")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\SkillScore.au3"), 'L10n_Get("LevelUp", __L10n_P("gain", Fx_FormatGain(') > 0, _
            "la note gagnee affiche la cle LevelUp")
    _ok(StringRegExp(FileRead(@ScriptDir & "\..\src\gfx\Utils.au3"), '(?m)^Global Const \$CFG_GRADE_TEXT_PREFIX = "Note: \+"') = 1, _
            "le libelle de repli du moteur est celui de l'original")

    ; --- Action en attente de cible (issue #1344) -------------------------------
    Local $sHud = FileRead(@ScriptDir & "\..\src\RenderHud.au3")
    Local $iCancel = StringInStr($sHud, "Func Hud_CancelPendingAction()", 1)
    _ok($iCancel > 0, "Hud_CancelPendingAction existe")
    Local $sCancelBody = StringMid($sHud, $iCancel, StringInStr($sHud, @LF & "EndFunc", 1, 1, $iCancel) - $iCancel)
    _ok(StringInStr($sCancelBody, 'Sound_PlaySfxEx("assets/sounds/sfx/74__SFX_cancel.wav", 0.5)') > 0, "l'abandon joue cancel a 0.5")
    _ok(StringInStr($sCancelBody, "Hud_ClearSelection()") > 0, "l'abandon vide la selection")
    Local $aCalls = StringRegExp(FileRead(@ScriptDir & "\..\src\main.au3"), 'Hud_CancelPendingAction\(\)', 3)
    _eq((@error ? 0 : UBound($aCalls)), 2, "clic dans le vide et clic droit hors eleve abandonnent l'action")
    Local $sSkills = FileRead(@ScriptDir & "\..\src\SkillsLogic.au3")
    _ok(StringInStr($sSkills, "74__SFX_cancel.wav") = 0, "une cible retiree ne joue plus cancel")
EndFunc

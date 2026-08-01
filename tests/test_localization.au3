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
EndFunc

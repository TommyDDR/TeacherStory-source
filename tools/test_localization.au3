; Test standalone du socle de localisation (issue #469).
; Valide le chargement et l'API sans lancer le jeu.
;   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tools\test_localization.au3
; Resultats ecrits dans tools\loc_test_result.txt (+ code de sortie 0/1).

#include "..\src\Localization.au3"

Global $g_iFails = 0
Global $g_sLog = ""

Func _check($bCond, $sLabel)
    If $bCond Then
        $g_sLog &= "  OK   " & $sLabel & @CRLF
    Else
        $g_sLog &= "  FAIL " & $sLabel & @CRLF
        $g_iFails += 1
    EndIf
EndFunc

; --- Init -------------------------------------------------------------------
Local $bInit = L10n_Init("fr")
_check($bInit, "L10n_Init('fr') retourne True")
_check(L10n_Locale() = "fr", "locale active = fr")

; --- Lookups UI simples -----------------------------------------------------
_check(L10n_Get("T_GoodMorning") = "Bonjour.", "T_GoodMorning = Bonjour.")
_check(L10n_Get("Cust_roomWall") = "Mur chambre", "Cust_roomWall = Mur chambre")
_check(StringInStr(L10n_Get("CustUnlock_sofa_1"), "canap") > 0, "CustUnlock_sofa_1 present")

; --- Cle manquante ----------------------------------------------------------
_check(L10n_Get("CleInexistante") = "[CleInexistante]", "cle absente -> [cle]")
_check(Not L10n_Has("CleInexistante"), "L10n_Has(absente) = False")
_check(L10n_Has("T_GoodMorning"), "L10n_Has(presente) = True")

; --- Substitution de parametres ::x:: --------------------------------------
_check(L10n_Get("T_What", __L10n_P("name", "Charlotte")) = "Oui Charlotte ?", _
        "T_What + name -> Oui Charlotte ?")
Local $mP[]
$mP["name1"] = "Eddy"
$mP["name2"] = "Peggy"
_check(L10n_Get("T_SwapTwoStudents", $mP) = "Eddy et Peggy vous échangez vos places !", _
        "T_SwapTwoStudents + name1/name2")
; Sans params, le ::name:: reste visible (pas de plantage).
_check(StringInStr(L10n_Get("T_What"), "::name::") > 0, "T_What sans params garde ::name::")

; --- Random : groupe simple -------------------------------------------------
Local $sSit = L10n_Random("m_sit")
_check($sSit = "Asseyez-vous." Or $sSit = "Vous pouvez vous assoir.", _
        "m_sit tire une des 2 entrees (" & $sSit & ")")
_check(L10n_Random("groupe_inexistant") = "", "random groupe absent -> ''")

; --- Random : expansion de grammaire %...% ---------------------------------
; Sur de nombreux tirages, aucun %token% ne doit subsister (expansion complete)
; pour des groupes a forte imbrication.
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
_check(Not $bLeftover, "aucun %token% residuel apres expansion" & ($bLeftover ? " (" & $sSample & ")" : ""))

; --- Random + param ::pupil:: ----------------------------------------------
Local $sStock = L10n_Random("stock", __L10n_P("pupil", "Robert"))
_check(StringInStr($sStock, "::pupil::") = 0, "stock : ::pupil:: substitue")

; --- Exemples lisibles dans le log ------------------------------------------
$g_sLog &= "--- exemples ---" & @CRLF
$g_sLog &= "  m_start_maths : " & L10n_Random("m_start_maths") & @CRLF
$g_sLog &= "  m_eddy        : " & L10n_Random("m_eddy") & @CRLF
$g_sLog &= "  m_retard      : " & L10n_Random("m_retard", __L10n_P("name", "Charlotte")) & @CRLF

; --- Sortie -----------------------------------------------------------------
Local $sHeader = ($g_iFails = 0 ? "TOUS LES TESTS PASSENT" : $g_iFails & " ECHEC(S)") & @CRLF
Local $sOut = $sHeader & $g_sLog
FileDelete(@ScriptDir & "\loc_test_result.txt")
FileWrite(@ScriptDir & "\loc_test_result.txt", $sOut)
ConsoleWrite($sOut)
Exit ($g_iFails = 0 ? 0 : 1)

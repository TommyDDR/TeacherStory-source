#include-once
#include "..\src\StudentVisibilityRules.au3"
#include "_assert.au3"

; Tests de la visibilite d'un eleve (issue #1483) : son interface le suit dans toutes
; ses marches et s'eteint a la porte, ou elle ne revient pas.

Func Test_StudentVisibilityRules()
    _Test_Section("Visibilite d'un eleve (issue #1483)")
    ; Arguments : assis, marcheur, fondu a la porte, acteur d'entree.
    _ok(StudentVisibilityRules_IsVisible(True, False, False, False), "assis a sa table : visible")
    _ok(StudentVisibilityRules_IsVisible(1, False, False, False), "assis, valeur relue de la sauvegarde : visible")
    _ok(StudentVisibilityRules_IsVisible(False, True, False, False), "en marche ou debout : visible")
    _ok(Not StudentVisibilityRules_IsVisible(False, True, True, False), "arrive a la porte, en fondu : interface eteinte")
    _ok(Not StudentVisibilityRules_IsVisible(False, False, False, False), "sorti, marcheur retire : reste eteinte")
    _ok(StudentVisibilityRules_IsVisible(False, False, False, True), "entre en classe : visible")

    ; Les passes d'interface par eleve suivent toutes cette regle : une passe qui se
    ; remettrait a tester la sortie en cours reapparaitrait apres elle.
    _Test_VisibilityUses("PetAureole.au3", "PetAureole_Draw")
    _Test_VisibilityUses("StudentStateVfx.au3", "StateVfx_IsVisibleFor")
    _Test_VisibilityUses("RenderStudents.au3", "Render_DrawWalkingStudent")
EndFunc

Func _Test_VisibilityUses($sFile, $sFunc)
    Local $sSource = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $aBody = StringRegExp($sSource, "(?ms)^Func " & $sFunc & "\(.*?^EndFunc", 3)
    _ok(IsArray($aBody), $sFunc & " trouvee dans " & $sFile)
    If Not IsArray($aBody) Then Return
    _ok(StringInStr($aBody[0], "StudentWalk_IsVisible(") > 0, $sFunc & " suit StudentWalk_IsVisible")
EndFunc

#include-once
#include "_assert.au3"

; Filet de securite du prefiltre des glows clignotants (issue #1033).
;
; POURQUOI CE TEST EXISTE : les glows de sequence (contours clignotants des
; partitions de James, lanceur d'une attaque d'eleve) sont resolus par eleve dans
; Render_GetStudentGlowKind, mais leurs tests ne sont plus consultes que si la
; garde de frame $bGlowSequenceActive est vraie -- une seule disjonction, montee
; une fois par frame dans Render_DrawDepthSortedClassroom.
;
; Ajouter un quatrieme glow clignotant sans ajouter sa garde a cette disjonction
; ne casse rien de visible dans le code : le test par eleve est bien ecrit, il
; n'est simplement JAMAIS atteint, et le glow ne s'allume plus jamais. Personne
; ne le verrait avant de jouer le skill concerne.
;
; Le test est STATIQUE (il lit src\) : main.au3 demarre le jeu des qu'on l'inclut.
;
; Il verifie, pour chaque module qui declare un glow par eleve :
;   1. qu'il declare aussi sa garde de frame, SANS parametre ;
;   2. que cette garde figure bien dans la disjonction de la passe de classe ;
;   3. que son test par eleve est bien consulte dans Render_GetStudentGlowKind
;      (l'inverse : une garde montee pour rien).

Func _Test_GlowGateReadSources()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then Return ""

    Local $sAll = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        $sAll &= FileRead($sDir & $sFile) & @LF
    WEnd
    FileClose($hSearch)
    Return $sAll
EndFunc

; Corps d'une fonction de src\RenderStudents.au3, de sa signature a son EndFunc.
Func _Test_GlowGateFuncBody($sRender, $sFunc)
    Local $iStart = StringInStr($sRender, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sRender, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sRender, $iStart, $iEnd - $iStart)
EndFunc

Func Test_StudentGlowGate()
    _Test_Section("Prefiltre des glows clignotants (#1033)")

    Local $sSources = _Test_GlowGateReadSources()
    _ok(StringLen($sSources) > 0, "les sources src\*.au3 sont lisibles")
    If $sSources = "" Then Return

    Local $sRender = FileRead(@ScriptDir & "\..\src\RenderStudents.au3")
    Local $sHoist = _Test_GlowGateFuncBody($sRender, "Render_DrawDepthSortedClassroom")
    Local $sGlowKind = _Test_GlowGateFuncBody($sRender, "Render_GetStudentGlowKind")
    _ok($sHoist <> "", "Render_DrawDepthSortedClassroom est lisible")
    _ok($sGlowKind <> "", "Render_GetStudentGlowKind est lisible")
    If $sHoist = "" Or $sGlowKind = "" Then Return

    ; Modules qui declarent un glow clignotant par eleve.
    Local $aPrefixes = StringRegExp($sSources, "(?m)^Func (\w+)_IsStudentGlowing\(", 3)
    If @error Then
        _ok(False, "des modules declarent un glow par eleve")
        Return
    EndIf
    ; Un seul depuis l'issue #1136 : les attaques d'eleves jouent leurs contours
    ; par le moteur des partitions de James (SkillScore).
    _ok(UBound($aPrefixes) >= 1, "au moins 1 glow clignotant (" & UBound($aPrefixes) & ")")

    Local $sNoGate = ""
    Local $sGateTakesArg = ""
    Local $sNotHoisted = ""
    Local $sNotConsulted = ""
    For $i = 0 To UBound($aPrefixes) - 1
        Local $sPrefix = $aPrefixes[$i]
        Local $sGate = $sPrefix & "_IsGlowSequenceActive"
        If Not StringRegExp($sSources, "(?m)^Func " & $sGate & "\(") Then
            $sNoGate &= " " & $sPrefix
            ContinueLoop
        EndIf
        ; Sans parametre : la garde ne parle pas d'un eleve en particulier.
        If Not StringRegExp($sSources, "(?m)^Func " & $sGate & "\(\)") Then
            $sGateTakesArg &= " " & $sGate
        EndIf
        If Not StringInStr($sHoist, $sGate & "(", 1) Then
            $sNotHoisted &= " " & $sGate
        EndIf
        If Not StringInStr($sGlowKind, $sPrefix & "_IsStudentGlowing(", 1) Then
            $sNotConsulted &= " " & $sPrefix
        EndIf
    Next
    _eq($sNoGate, "", "tout glow clignotant declare sa garde de frame (sans :" & $sNoGate & ")")
    _eq($sGateTakesArg, "", "toute garde s'ecrit sans parametre (fautives :" & $sGateTakesArg & ")")
    _eq($sNotHoisted, "", "toute garde entre dans la disjonction de la passe (absentes :" & $sNotHoisted & ")")
    _eq($sNotConsulted, "", "tout glow declare est consulte par eleve (absents :" & $sNotConsulted & ")")

    ; L'inverse du point 2 : aucun test par eleve consulte dans la resolution du
    ; glow sans que sa garde soit montee dans la passe -- sinon il ne s'allumerait
    ; jamais, la garde etant fausse en permanence.
    Local $aConsulted = StringRegExp($sGlowKind, "(\w+)_IsStudentGlowing\(", 3)
    If Not @error Then
        Local $sUngated = ""
        For $i = 0 To UBound($aConsulted) - 1
            If Not StringInStr($sHoist, $aConsulted[$i] & "_IsGlowSequenceActive(", 1) Then
                $sUngated &= " " & $aConsulted[$i]
            EndIf
        Next
        _eq($sUngated, "", "tout glow consulte a sa garde dans la passe (orphelins :" & $sUngated & ")")
    EndIf
EndFunc

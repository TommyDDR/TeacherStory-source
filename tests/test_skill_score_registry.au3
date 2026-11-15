#include-once
#include "_assert.au3"

; Filet de securite des partitions de skill de James (issue #1133).
;
; Meme raison d'etre que test_skill_anim_registry.au3 : les partitions sont
; trouvees par NOM DE FONCTION (Call), et une coquille y meurt en silence -- le
; skill tomberait sur la partition de repli, sans geste. Le test est STATIQUE : il
; lit src\, SkillScore.au3 n'etant pas incluable hors du jeu.
;
; Il verifie :
;   1. chaque constructeur enregistre (SkillAnim_RegisterScore) existe ;
;   2. chaque tableau d'ids n'est enregistre qu'une fois comme partition ;
;   3. chaque partition a au moins un pas SYNCHRONE (sans quoi elle se deroule
;      d'un bloc dans la frame, et le skill tombe avant ses effets) et applique le
;      skill ($SKS_RESOLVE) ;
;   4. chaque sous-partition $SKS_EACH existe et ne contient que des pas
;      instantanes et des $SKS_AFTER (elle est jouee d'un bloc par eleve) ;
;   5. chaque verbe $SKS_* est traite par le module (un Case ou un test de nature).

Func _Test_ScoreReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Corps d'une fonction de $sText, "" si elle n'existe pas.
Func _Test_ScoreFuncBody(ByRef $sText, $sFunc)
    Local $iStart = StringInStr($sText, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sText, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sText, $iStart, $iEnd - $iStart)
EndFunc

; Lignes de pas d'un constructeur : [verbe, colonne SYNC] par ligne.
Func _Test_ScoreRows($sBody)
    Local $aRows = StringRegExp($sBody, '\[\$SKS_(\w+),[^\r\n]*?,\s*(\d+)\]', 3)
    If @error Then
        Local $aEmpty[0]
        Return $aEmpty
    EndIf
    Return $aRows
EndFunc

Func Test_SkillScoreRegistry()
    _Test_Section("Partitions de skill de James (#1133)")

    Local $sKit = _Test_ScoreReadSrc("SkillAnimKit.au3")
    Local $sScore = _Test_ScoreReadSrc("SkillScore.au3")
    _ok($sScore <> "", "src\SkillScore.au3 est lisible")
    Local $sRegister = _Test_ScoreFuncBody($sKit, "SkillAnim_RegisterAll")
    _ok($sRegister <> "", "SkillAnim_RegisterAll() est lisible")
    If $sScore = "" Or $sRegister = "" Then Return

    Local $aRegs = StringRegExp($sRegister, 'SkillAnim_RegisterScore\((\$g_a\w+),\s*"(\w+)"\)', 3)
    If @error Then
        _ok(False, "des partitions sont enregistrees")
        Return
    EndIf
    _ok(UBound($aRegs) >= 4, "au moins deux partitions sont enregistrees (" & UBound($aRegs) / 2 & ")")

    Local $mArray[]
    Local $sMissing = "", $sDupArray = "", $sNoSync = "", $sNoResolve = ""
    Local $sSubMissing = "", $sSubBlocking = ""
    For $i = 0 To UBound($aRegs) - 1 Step 2
        Local $sArray = $aRegs[$i]
        Local $sBuilder = $aRegs[$i + 1]

        ; --- 2. Un tableau d'ids, une partition ------------------------------
        If MapExists($mArray, $sArray) Then $sDupArray &= " " & $sArray
        $mArray[$sArray] = 1

        ; --- 1. Le constructeur existe ---------------------------------------
        Local $sBody = _Test_ScoreFuncBody($sScore, $sBuilder)
        If $sBody = "" Then
            $sMissing &= " " & $sBuilder
            ContinueLoop
        EndIf

        ; --- 3. Un pas synchrone, et la resolution ---------------------------
        Local $aRows = _Test_ScoreRows($sBody)
        Local $bSync = False, $bResolve = False
        For $r = 0 To UBound($aRows) - 1 Step 2
            If $aRows[$r] = "WAIT" Or $aRows[$r + 1] = "1" Then $bSync = True
            If $aRows[$r] = "RESOLVE" Then $bResolve = True
        Next
        If Not $bSync Then $sNoSync &= " " & $sBuilder
        If Not $bResolve Then $sNoResolve &= " " & $sBuilder

        ; --- 4. Les sous-partitions ------------------------------------------
        Local $aSubs = StringRegExp($sBody, '\[\$SKS_EACH,\s*"(\w+)"', 3)
        If @error Then ContinueLoop
        For $s = 0 To UBound($aSubs) - 1
            Local $sSubBody = _Test_ScoreFuncBody($sScore, $aSubs[$s])
            If $sSubBody = "" Then
                $sSubMissing &= " " & $aSubs[$s]
                ContinueLoop
            EndIf
            Local $aSubRows = _Test_ScoreRows($sSubBody)
            For $r = 0 To UBound($aSubRows) - 1 Step 2
                If $aSubRows[$r] = "WAIT" Or $aSubRows[$r] = "EACH" Or $aSubRows[$r + 1] = "1" Then
                    $sSubBlocking &= " " & $aSubs[$s] & "/" & $aSubRows[$r]
                EndIf
            Next
        Next
    Next
    _eq($sMissing, "", "tout constructeur de partition existe (introuvables :" & $sMissing & ")")
    _eq($sDupArray, "", "aucun tableau d'ids n'a deux partitions (doublons :" & $sDupArray & ")")
    _eq($sNoSync, "", "toute partition a un pas synchrone (sans :" & $sNoSync & ")")
    _eq($sNoResolve, "", "toute partition applique le skill (sans $SKS_RESOLVE :" & $sNoResolve & ")")
    _eq($sSubMissing, "", "toute sous-partition existe (introuvables :" & $sSubMissing & ")")
    _eq($sSubBlocking, "", "les sous-partitions ne bloquent jamais (fautifs :" & $sSubBlocking & ")")

    ; --- 5. Chaque verbe est traite ------------------------------------------
    Local $aEnum = StringRegExp($sScore, '(?s)Global Enum \$SKS_END = 0,(.*?)\$SKS_VERB_COUNT', 1)
    If @error Then
        _ok(False, "l'enum des verbes $SKS_* est lisible")
        Return
    EndIf
    Local $aVerbs = StringRegExp("$SKS_END," & $aEnum[0], '\$SKS_(\w+)', 3)
    _ok(UBound($aVerbs) >= 20, "au moins 20 verbes (" & UBound($aVerbs) & ")")
    Local $sUnhandled = ""
    For $v = 0 To UBound($aVerbs) - 1
        Local $sVerb = $aVerbs[$v]
        If Not StringRegExp($sScore, '(?m)^\s*(Case\s.*\$SKS_' & $sVerb & '\b|.*\$iKind\s*=\s*\$SKS_' & $sVerb & '\b)') Then
            $sUnhandled &= " " & $sVerb
        EndIf
    Next
    _eq($sUnhandled, "", "tout verbe $SKS_* est traite (orphelins :" & $sUnhandled & ")")
EndFunc

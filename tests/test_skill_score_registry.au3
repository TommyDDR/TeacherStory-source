#include-once
#include "_assert.au3"

; Filet de securite des partitions de skill de James (issues #1133, #1134).
;
; Meme raison d'etre que test_skill_anim_registry.au3 : les partitions sont
; trouvees par NOM DE FONCTION (Call), et une coquille y meurt en silence -- le
; skill tomberait sur la partition de repli, sans geste. Le test est STATIQUE : il
; lit src\, SkillScore.au3 (le moteur) et SkillScoreBook.au3 (les partitions)
; n'etant pas incluables hors du jeu.
;
; Il verifie :
;   0. les skills des issues #1134 et #1135 sont tous joues par une partition ;
;   1. chaque constructeur enregistre (SkillAnim_RegisterScore) existe ;
;   2. chaque tableau d'ids n'est enregistre qu'une fois comme partition ;
;   3. chaque partition a au moins un pas SYNCHRONE (sans quoi elle se deroule
;      d'un bloc dans la frame, et le skill tombe avant ses effets) et applique le
;      skill ($SKS_RESOLVE) ;
;   4. chaque sous-partition $SKS_EACH existe et ne contient que des pas
;      instantanes et des $SKS_AFTER (elle est jouee d'un bloc par eleve) ;
;   5. chaque verbe $SKS_* est traite par le module (un Case ou un test de nature) ;
;   6. un skill sans partition joue le repli de l'original (Manager.hx:7551) :
;      SkillCast le confie a la cinematique des partitions, le constructeur de
;      repli existe et suit les pas d'origine.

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
    _Test_Section("Partitions de skill de James (#1133, #1134)")

    Local $sKit = _Test_ScoreReadSrc("SkillAnimKit.au3")
    Local $sEngine = _Test_ScoreReadSrc("SkillScore.au3")
    Local $sScore = $sEngine & @LF & _Test_ScoreReadSrc("SkillScoreBook.au3")
    _ok($sEngine <> "", "src\SkillScore.au3 est lisible")
    _ok(StringInStr($sScore, "Func SkillScore_BuildTeach(") > 0, "src\SkillScoreBook.au3 est lisible")
    Local $sRegister = _Test_ScoreFuncBody($sKit, "SkillAnim_RegisterAll")
    _ok($sRegister <> "", "SkillAnim_RegisterAll() est lisible")
    If $sEngine = "" Or $sRegister = "" Then Return

    Local $aRegs = StringRegExp($sRegister, 'SkillAnim_RegisterScore\((\$g_a\w+),\s*"(\w+)"(?:,\s*\$SKS_APPROACH_\w+)?\)', 3)
    If @error Then
        _ok(False, "des partitions sont enregistrees")
        Return
    EndIf

    ; --- 0. Les skills de l'issue #1134 ----------------------------------------
    ; Plus ceux de l'issue #1135 : Rafale de savoir, Au coin ! et Contre attaque (Smite).
    Local $aExpected[32] = ["$g_aExtensiveTeachSkillIds", "$g_aToTheCornerSkillIds", "$g_aCounterAttackSkillIds", _
            "$g_aExclusionSkillIds","$g_aTeachAttackSkillIds", "$g_aMathWhizSkillIds", "$g_aSwapSkillIds", _
            "$g_aConcentrationSkillIds", "$g_aToTheBoardSkillIds", "$g_aShoutAttackSkillIds", _
            "$g_aOrderRecallSkillIds", "$g_aBigCleanupSkillIds", "$g_aSpringCleaningSkillIds", _
            "$g_aThinkSkillIds", "$g_aChoosePetSkillIds", "$g_aVitalTransferSkillIds", _
            "$g_aExerciseSkillIds", "$g_aDocumentarySkillIds", "$g_aGeneralPunishmentSkillIds", _
            "$g_aHelpingHandSkillIds", "$g_aQuestionAttackSkillIds", "$g_aHypoGunSkillIds", _
            "$g_aSonnerieSkillIds", "$g_aElbowNudgeSkillIds", "$g_aFlickSkillIds", _
            "$g_aHypnosisSkillIds", "$g_aSoothingSkillIds", "$g_aOldStorySkillIds", _
            "$g_aSacrificeSkillIds", "$g_aSeriousSkillIds", "$g_aTrickQuestionSkillIds", _
            "$g_aExplanationsSkillIds"]
    Local $sNotScored = ""
    For $e = 0 To UBound($aExpected) - 1
        Local $bFound = False
        For $i = 0 To UBound($aRegs) - 1 Step 2
            If $aRegs[$i] = $aExpected[$e] Then $bFound = True
        Next
        If Not $bFound Then $sNotScored &= " " & $aExpected[$e]
    Next
    _eq($sNotScored, "", "chaque skill de l'issue a sa partition (sans :" & $sNotScored & ")")
    ; Les approches nommees existent.
    Local $aApproaches = StringRegExp($sRegister, '\$(SKS_APPROACH_\w+)', 3)
    Local $sMain = _Test_ScoreReadSrc("main.au3")
    Local $sBadApproach = ""
    If Not @error Then
        For $a = 0 To UBound($aApproaches) - 1
            If Not StringRegExp($sMain, '\$' & $aApproaches[$a] & '\b') Then $sBadApproach &= " " & $aApproaches[$a]
        Next
    EndIf
    _eq($sBadApproach, "", "toute approche enregistree est declaree (inconnues :" & $sBadApproach & ")")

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
    Local $aEnum = StringRegExp($sEngine, '(?s)Global Enum \$SKS_END = 0,(.*?)\$SKS_VERB_COUNT', 1)
    If @error Then
        _ok(False, "l'enum des verbes $SKS_* est lisible")
        Return
    EndIf
    Local $aVerbs = StringRegExp("$SKS_END," & $aEnum[0], '\$SKS_(\w+)', 3)
    _ok(UBound($aVerbs) >= 20, "au moins 20 verbes (" & UBound($aVerbs) & ")")
    Local $sUnhandled = ""
    For $v = 0 To UBound($aVerbs) - 1
        Local $sVerb = $aVerbs[$v]
        If Not StringRegExp($sEngine, '(?m)^\s*(Case\s.*\$SKS_' & $sVerb & '\b|.*\$iKind\s*=\s*\$SKS_' & $sVerb & '\b)') Then
            $sUnhandled &= " " & $sVerb
        EndIf
    Next
    _eq($sUnhandled, "", "tout verbe $SKS_* est traite (orphelins :" & $sUnhandled & ")")

    ; --- 6. Le repli des skills sans partition -------------------------------
    Local $aFallback = StringRegExp($sEngine, 'Global Const \$SKS_MISSING_ANIM_BUILDER = "(\w+)"', 1)
    If @error Then
        _ok(False, "$SKS_MISSING_ANIM_BUILDER est declare")
        Return
    EndIf
    Local $sFallbackBody = _Test_ScoreFuncBody($sScore, $aFallback[0])
    _ok($sFallbackBody <> "", "le constructeur de repli " & $aFallback[0] & " existe")
    Local $aFallbackRows = _Test_ScoreRows($sFallbackBody)
    Local $sFallbackVerbs = ""
    For $r = 0 To UBound($aFallbackRows) - 1 Step 2
        $sFallbackVerbs &= $aFallbackRows[$r] & " "
    Next
    ; t.setDir(1)>100 ; t.setDir(0)>500 ; t.gotoXY(cx, cy-1)>end ; t.event(a) ;
    ; t.setAnim(TA_Palm)>500, puis l'application du skill.
    _eq(StringStripWS($sFallbackVerbs, 2), "FACE WAIT FACE WAIT STEP EVENT POSE WAIT RESOLVE END", _
            "le repli suit les pas de l'original")
    _ok(StringRegExp($sFallbackBody, '\[\$SKS_STEP,\s*0,\s*-1,[^\r\n]*,\s*1\]'), _
            "le repli avance d'une case (t.cy - 1) et attend l'arrivee")
    _ok(StringInStr($sFallbackBody, "$SKS_TA_PALM") > 0, "le repli finit sur la pose TA_Palm")

    Local $sCast = _Test_ScoreReadSrc("SkillCast.au3")
    Local $sBuildCast = _Test_ScoreFuncBody($sCast, "SkillCast_BuildCutscene")
    _ok(StringInStr($sBuildCast, "Return SkillScore_BuildCutscene(") > 0, _
            "un skill sans proprietaire passe par la cinematique des partitions")
    _ok(StringInStr(_Test_ScoreFuncBody($sEngine, "SkillScore_Start"), "$SKS_MISSING_ANIM_BUILDER") > 0, _
            "SkillScore_Start retombe sur le repli sans partition enregistree")
EndFunc

#include-once
#include "_assert.au3"

; Filet de securite des mises en scene d'attaques d'eleves (US #1006, fidelite a
; l'original #1136).
;
; POURQUOI CE TEST EXISTE : le registre branche ses partitions par NOM DE FONCTION,
; appelees par Call(). Or Call() sur un nom inexistant retourne "" avec @error =
; 0xDEAD, sans rien lever, et Au3Check, qui ne voit qu'une chaine, ne dit rien non
; plus. Une coquille dans StudentAttackAnim_RegisterAll() ferait donc retomber
; l'attaque sur la partition par defaut, en silence.
;
; Le test est STATIQUE : il lit src\. StudentAttackAnim.au3, SkillScore.au3 et
; StudentAttackScoreBook.au3 jouent des sons, des particules et du rendu, ils ne
; sont pas incluables depuis tests\.
;
; Il verifie :
;   1. le registre : chaque constructeur existe, chaque id est au seed et n'est
;      enregistre qu'une fois, les attaques de l'issue #1136 sont toutes jouees ;
;   2. chaque partition : sa taille declaree, $SKS_RESOLVE, des verbes connus,
;      des fonctions CALL / WAIT_UNTIL et des sous-partitions qui existent, des
;      sous-partitions qui ne bloquent jamais ;
;   3. les projectiles : l'impact est ATTENDU (« end("projEnd") ») avant le solde,
;      et sonne projHit ;
;   4. le cadre commun : l'annonce (studentAttack a 50 %), la fin commune (1000 ms
;      puis la pose rendue), le filet de solde de Stop, James tenu quand la
;      partition le fait changer de pose, l'eclair qui debraye la reaction commune.

Func _Test_SatkReadFile($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Corps d'une fonction de $sText, "" si elle n'existe pas.
Func _Test_SatkFuncBody(ByRef $sText, $sFunc)
    Local $iStart = StringInStr($sText, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sText, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sText, $iStart, $iEnd - $iStart)
EndFunc

; Lignes de pas d'un constructeur : [verbe, A1, colonne SYNC] par ligne.
Func _Test_SatkRows($sBody)
    Local $aRows = StringRegExp($sBody, '\[\$SKS_(\w+),\s*([^,\]]*)[^\r\n]*?,\s*(\d+)\]', 3)
    If @error Then
        Local $aEmpty[0]
        Return $aEmpty
    EndIf
    Return $aRows
EndFunc

; Taille declaree du tableau de pas, -1 si illisible.
Func _Test_SatkDeclaredRows($sBody)
    Local $aDecl = StringRegExp($sBody, 'Local \$aSteps\[(\d+)\]\[\$SAT_COLS\]', 1)
    If @error Then Return -1
    Return Int($aDecl[0])
EndFunc

Func Test_StudentAttackRegistry()
    _Test_Section("Mises en scene des attaques d'eleves (#1006, #1136)")

    Local $sAnim = _Test_SatkReadFile("StudentAttackAnim.au3")
    Local $sBook = _Test_SatkReadFile("StudentAttackScoreBook.au3")
    Local $sEngine = _Test_SatkReadFile("SkillScore.au3")
    Local $sSchema = _Test_SatkReadFile("SaveSchema.au3")
    _ok($sAnim <> "" And $sBook <> "" And $sEngine <> "", "les sources des mises en scene sont lisibles")
    If $sAnim = "" Or $sBook = "" Or $sEngine = "" Then Return

    Local $sRegisterAll = _Test_SatkFuncBody($sAnim, "StudentAttackAnim_RegisterAll")
    _ok($sRegisterAll <> "", "StudentAttackAnim_RegisterAll() est lisible")
    Local $aRegs = StringRegExp($sRegisterAll, 'StudentAttackAnim_Register\(\s*(\d+)\s*,\s*"(\w+)"', 3)
    If @error Then
        _ok(False, "des mises en scene sont enregistrees")
        Return
    EndIf
    _ok(UBound($aRegs) / 2 >= 30, "au moins 30 attaques enregistrees (" & UBound($aRegs) / 2 & ")")

    ; Les verbes connus du moteur.
    Local $aEnum = StringRegExp($sEngine, '(?s)Global Enum \$SKS_END = 0,(.*?)\$SKS_VERB_COUNT', 1)
    If @error Then
        _ok(False, "l'enum des verbes $SKS_* est lisible")
        Return
    EndIf
    Local $mVerbs[]
    Local $aVerbs = StringRegExp("$SKS_END," & $aEnum[0], '\$SKS_(\w+)', 3)
    For $v = 0 To UBound($aVerbs) - 1
        $mVerbs[$aVerbs[$v]] = 1
    Next

    ; --- 1. Le registre ------------------------------------------------------
    Local $mIds[]
    Local $mBuilders[]
    Local $sDupId = "", $sNotSeeded = ""
    For $i = 0 To UBound($aRegs) - 1 Step 2
        Local $sId = $aRegs[$i]
        If MapExists($mIds, $sId) Then $sDupId &= " " & $sId
        $mIds[$sId] = $aRegs[$i + 1]
        $mBuilders[$aRegs[$i + 1]] = 1
        If Not StringRegExp($sSchema, "VALUES \(" & $sId & ", '") Then $sNotSeeded &= " " & $sId
    Next
    _eq($sDupId, "", "aucun id d'attaque enregistre deux fois (doublons :" & $sDupId & ")")
    _eq($sNotSeeded, "", "chaque id enregistre existe dans le seed de student_attacks (absents :" & $sNotSeeded & ")")

    ; Les attaques de l'issue #1136 : les trois sans partition (Petard, Ouin !,
    ; Enerve), Machouillage, les sept projectiles et les ajustements.
    Local $aExpected[31] = [58, 54, 32, 46, 10, 30, 3, 57, 62, 43, 65, 11, 75, 71, 14, 5, 36, 70, 40, 38, 52, 37, _
            47, 33, 34, 25, 13, 31, 28, 50, 67]
    Local $sMissingId = ""
    For $e = 0 To UBound($aExpected) - 1
        If Not MapExists($mIds, String($aExpected[$e])) Then $sMissingId &= " " & $aExpected[$e]
    Next
    _eq($sMissingId, "", "chaque attaque de l'issue a sa partition (sans :" & $sMissingId & ")")
    _ok(StringInStr($sAnim, '$sBuilder = "StudentAttackScore_BuildDefault"') > 0, _
            "une attaque sans entree joue la partition par defaut de l'original")
    $mBuilders["StudentAttackScore_BuildDefault"] = 1

    ; --- 2. Les partitions ---------------------------------------------------
    Local $sMissing = "", $sBadSize = "", $sNoResolve = "", $sUnknownVerb = ""
    Local $sBadCall = "", $sSubMissing = "", $sSubBlocking = ""
    Local $aKeys = MapKeys($mBuilders)
    For $b = 0 To UBound($aKeys) - 1
        Local $sBuilder = $aKeys[$b]
        Local $sBody = _Test_SatkFuncBody($sBook, $sBuilder)
        If $sBody = "" Then
            $sMissing &= " " & $sBuilder
            ContinueLoop
        EndIf

        ; La taille declaree egale le nombre de lignes litterales : une ligne de
        ; trop ne compile pas, une ligne de moins laisse un pas vide -- lu comme un
        ; $SKS_END, il couperait la partition.
        Local $aRows = _Test_SatkRows($sBody)
        If _Test_SatkDeclaredRows($sBody) <> UBound($aRows) / 3 Then $sBadSize &= " " & $sBuilder

        Local $bResolve = False
        For $r = 0 To UBound($aRows) - 1 Step 3
            Local $sVerb = $aRows[$r]
            If $sVerb = "RESOLVE" Then $bResolve = True
            If Not MapExists($mVerbs, $sVerb) Then $sUnknownVerb &= " " & $sBuilder & "/" & $sVerb
        Next
        If Not $bResolve Then $sNoResolve &= " " & $sBuilder

        ; Fonctions appelees par nom : CALL et WAIT_UNTIL.
        Local $aCalls = StringRegExp($sBody, '\[\$SKS_(?:CALL|WAIT_UNTIL),\s*"(\w+)"', 3)
        If Not @error Then
            For $c = 0 To UBound($aCalls) - 1
                If _Test_SatkFuncBody($sBook, $aCalls[$c]) = "" And _Test_SatkFuncBody($sEngine, $aCalls[$c]) = "" Then
                    $sBadCall &= " " & $sBuilder & "/" & $aCalls[$c]
                EndIf
            Next
        EndIf

        ; Sous-partitions : elles existent, et ne contiennent que des pas
        ; instantanes et des $SKS_AFTER (elles sont jouees d'un bloc par eleve).
        Local $aSubs = StringRegExp($sBody, '\[\$SKS_EACH,\s*"(\w+)"', 3)
        If @error Then ContinueLoop
        For $s = 0 To UBound($aSubs) - 1
            Local $sSubBody = _Test_SatkFuncBody($sBook, $aSubs[$s])
            If $sSubBody = "" Then
                $sSubMissing &= " " & $aSubs[$s]
                ContinueLoop
            EndIf
            Local $aSubRows = _Test_SatkRows($sSubBody)
            For $r = 0 To UBound($aSubRows) - 1 Step 3
                If $aSubRows[$r] = "WAIT" Or $aSubRows[$r] = "EACH" Or $aSubRows[$r + 2] = "1" Then
                    $sSubBlocking &= " " & $aSubs[$s] & "/" & $aSubRows[$r]
                EndIf
            Next
        Next
    Next
    _eq($sMissing, "", "tout constructeur enregistre existe (introuvables :" & $sMissing & ")")
    _eq($sBadSize, "", "toute partition declare exactement ses lignes (fautives :" & $sBadSize & ")")
    _eq($sNoResolve, "", "toute partition applique l'attaque (sans $SKS_RESOLVE :" & $sNoResolve & ")")
    _eq($sUnknownVerb, "", "toute partition n'emploie que des verbes du moteur (inconnus :" & $sUnknownVerb & ")")
    _eq($sBadCall, "", "toute fonction appelee par une partition existe (introuvables :" & $sBadCall & ")")
    _eq($sSubMissing, "", "toute sous-partition existe (introuvables :" & $sSubMissing & ")")
    _eq($sSubBlocking, "", "les sous-partitions ne bloquent jamais (fautifs :" & $sSubBlocking & ")")

    ; --- 3. Les projectiles --------------------------------------------------
    ; LE PAS QUI DATE LES DEGATS : « end("projEnd") » attend l'arrivee du premier
    ; projectile, et le solde vient APRES lui -- sinon James perd sa vie quand
    ; l'eleve lance, pas quand le projectile le touche.
    Local $aProj[6] = [10, 30, 3, 57, 62, 43]
    Local $sNoWait = "", $sNoHit = ""
    For $p = 0 To UBound($aProj) - 1
        Local $sProjBody = _Test_SatkFuncBody($sBook, $mIds[String($aProj[$p])])
        Local $iWait = StringInStr($sProjBody, '"SkillScore_IsProjEnded"')
        Local $iResolve = StringInStr($sProjBody, "[$SKS_RESOLVE")
        If $iWait = 0 Or $iResolve < $iWait Then $sNoWait &= " " & $aProj[$p]
        If StringInStr($sProjBody, "$SKS_SFX_PROJ_HIT") = 0 Then $sNoHit &= " " & $aProj[$p]
    Next
    _eq($sNoWait, "", "chaque projectile attend son impact avant le solde (fautifs :" & $sNoWait & ")")
    _eq($sNoHit, "", "chaque projectile sonne projHit a l'impact (sans :" & $sNoHit & ")")
    Local $sProjEnded = _Test_SatkFuncBody($sEngine, "SkillScore_IsProjEnded")
    _ok(StringInStr($sProjEnded, "If $g_fSkillScoreProjEndAtMs < 0 Then Return True") > 0, _
            "aucun projectile parti (animations coupees) : l'attente rend la main")

    ; --- 4. Le cadre commun --------------------------------------------------
    Local $sStart = _Test_SatkFuncBody($sAnim, "StudentAttackAnim_Start")
    _ok(StringInStr($sStart, "Sound_PlaySfxEx($SATK_SFX_STUDENT_ATTACK, $SATK_ANNOUNCE_VOLUME)") > 0, _
            "l'annonce joue studentAttack pour toute attaque")
    _ok(StringRegExp($sAnim, '(?m)^Global Const \$SATK_ANNOUNCE_VOLUME = 0\.5\s*$') = 1, _
            "l'annonce est a 50 % (« studentAttack().play(0.5) »)")
    Local $sBuild = _Test_SatkFuncBody($sAnim, "StudentAttackAnim_BuildSteps")
    _ok(StringInStr($sBuild, "$SKS_WAIT, $SATK_END_HOLD_MS, 0, 0, 0, 0, 1)") > 0 And _
            StringInStr($sBuild, "$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER)") > 0, _
            "la fin commune est ajoutee a toute partition : attente, puis pose rendue")
    _ok(StringRegExp($sAnim, '(?m)^Global Const \$SATK_END_HOLD_MS = 1000\s*$') = 1, _
            "la fin commune attend 1000 ms")
    _ok(StringInStr($sBuild, "If Not $bResolve Then") > 0, "une partition sans solde en recoit un")

    Local $sStop = _Test_SatkFuncBody($sAnim, "StudentAttackAnim_Stop")
    _ok(StringInStr($sStop, "StudentAttackAnim_Resolve()") > 0, _
            "Stop solde les effets d'une partition coupee avant son $SKS_RESOLVE")
    _ok(StringInStr($sStop, "StudentAttackAnim_ReleaseTeacher()") > 0, "Stop rend James a sa pose")
    _ok(StringInStr(_Test_SatkFuncBody($sAnim, "StudentAttackAnim_NeedsTeacherHold"), "$SKS_POSE Or $iKind = $SKS_FACE") > 0, _
            "James est tenu quand la partition change sa pose ou le tourne")
    _ok(StringRegExp($sRegisterAll, 'StudentAttackAnim_Register\(28,\s*"\w+",\s*True\)') = 1, _
            "l'eclair met lui-meme James en scene : la reaction commune est debrayee")

    ; Le moteur applique l'attaque dans son contexte, pas le skill de James.
    _ok(StringInStr(_Test_SatkFuncBody($sEngine, "SkillScore_EnsureResolved"), "StudentAttackAnim_Resolve()") > 0, _
            "$SKS_RESOLVE d'une attaque applique l'attaque")
EndFunc

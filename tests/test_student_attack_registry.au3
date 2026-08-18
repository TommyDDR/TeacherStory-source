#include-once
#include "_assert.au3"

; Filet de securite du registre des mises en scene d'attaque d'eleve (US #1006).
;
; POURQUOI CE TEST EXISTE : meme raison que pour le registre des animations de
; skill (tests\test_skill_anim_registry.au3). Le registre branche ses
; constructeurs de partition par NOM DE FONCTION, appeles par Call(). Or Call()
; sur un nom inexistant retourne "" avec @error = 0xDEAD, sans rien lever, et
; Au3Check, qui ne voit qu'une chaine, ne dit rien non plus.
;
; Une coquille dans StudentAttackAnim_RegisterAll() ferait donc silencieusement
; retomber l'attaque sur la partition generique : elle se jouerait, ses degats
; tomberaient, et RIEN ne signalerait que sa mise en scene dediee a disparu. Le
; garde-fou de StudentAttackAnim_Start est la pour que le jeu ne casse pas ; ce
; test est la pour qu'on l'apprenne.
;
; Le test est STATIQUE : il lit src\ au lieu de l'executer. StudentAttackAnim.au3
; joue des sons, des particules et du rendu, il n'est pas incluable depuis tests\.
;
; Il verifie trois choses :
;   1. chaque constructeur enregistre existe bien dans src\*.au3 ;
;   2. aucun id d'attaque n'est enregistre deux fois (le premier gagnerait au
;      hasard de l'ordre de parcours) ;
;   3. la partition generique -- le filet de TOUTES les attaques sans mise en
;      scene dediee -- existe et applique bien les effets.

Func _Test_SatkReadFile($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

Func _Test_SatkReadSources()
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

; Corps d'une fonction de StudentAttackAnim.au3, ou vivent ses litteraux.
Func _Test_SatkGetFuncBody($sFuncName)
    Local $sSrc = _Test_SatkReadFile("StudentAttackAnim.au3")
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

Func Test_StudentAttackRegistry()
    _Test_Section("Registre des mises en scene d'attaque d'eleve (#1006)")

    Local $sBody = _Test_SatkGetFuncBody("StudentAttackAnim_RegisterAll")
    _ok($sBody <> "", "StudentAttackAnim_RegisterAll() est lisible dans src\StudentAttackAnim.au3")
    If $sBody = "" Then Return

    Local $sSources = _Test_SatkReadSources()
    _ok(StringLen($sSources) > 0, "les sources src\*.au3 sont lisibles")

    ; --- 1. Tout constructeur enregistre designe une fonction qui existe ------
    Local $aCalls = StringRegExp($sBody, 'StudentAttackAnim_Register\(\s*([0-9]+)\s*,\s*"([A-Za-z0-9_]+)"', 3)
    Local $iRegistered = (@error ? 0 : UBound($aCalls) / 2)

    Local $sMissing = ""
    Local $sDuplicated = ""
    Local $mSeenId[]
    For $i = 0 To ($iRegistered * 2) - 1 Step 2
        Local $sId = $aCalls[$i]
        Local $sBuilder = $aCalls[$i + 1]

        If MapExists($mSeenId, $sId) Then
            $sDuplicated &= " " & $sId
        Else
            $mSeenId[$sId] = 1
        EndIf

        If Not StringRegExp($sSources, "(?m)^Func " & $sBuilder & "\(") Then
            $sMissing &= " " & $sBuilder
        EndIf
    Next

    _eq($sMissing, "", "tout constructeur enregistre existe dans src\ (introuvables :" & $sMissing & ")")
    _eq($sDuplicated, "", "aucun id d'attaque n'est enregistre deux fois (doublons :" & $sDuplicated & ")")

    ; --- 2. Le filet generique est en place -----------------------------------
    ; C'est LA garantie que le lot d'attaques est complet : une attaque sans
    ; entree au registre -- il y en a plus de 70 -- doit quand meme etre mise en
    ; scene, et surtout resoudre ses effets.
    _ok(StringRegExp($sSources, "(?m)^Func StudentAttackAnim_BuildGeneric\("), _
            "la partition generique existe")

    Local $sGeneric = _Test_SatkGetFuncBody("StudentAttackAnim_BuildGeneric")
    _ok(StringInStr($sGeneric, "$SATK_RESOLVE") > 0, _
            "la partition generique applique les effets de l'attaque")
    _ok(StringInStr($sGeneric, "$SATK_GLOW") > 0, _
            "la partition generique pose le contour clignotant")
    _ok(StringInStr($sGeneric, "$SATK_SFX") > 0, _
            "la partition generique joue le cri d'attaque")

    ; --- 3. Les effets ne sont plus appliques au declenchement -----------------
    ; La regression que ce test surveille : quelqu'un remet un appel direct aux
    ; effets dans StudentAttacks_ApplyAttack, et les degats retombent d'un coup
    ; a l'armement -- l'avion en papier blesse le prof avant de decoller.
    Local $sLogic = _Test_SatkReadFile("StudentAttacksLogic.au3")
    Local $iApply = StringInStr($sLogic, "Func StudentAttacks_ApplyAttack(", 1)
    Local $iApplyEnd = StringInStr($sLogic, @LF & "EndFunc", 1, 1, $iApply)
    Local $sApply = ($iApply > 0 And $iApplyEnd > 0) ? StringMid($sLogic, $iApply, $iApplyEnd - $iApply) : ""
    _ok($sApply <> "", "StudentAttacks_ApplyAttack() est lisible")
    _ok(StringInStr($sApply, "StudentAttacks_ApplySimpleEffects") = 0, _
            "StudentAttacks_ApplyAttack n'applique plus les effets elle-meme")
    _ok(StringInStr($sApply, "StudentAttackAnim_Start") > 0, _
            "StudentAttacks_ApplyAttack lance la mise en scene")

    ; --- 4. La mise en scene retient bien la phase des eleves -----------------
    ; Sans cette garde, le tour suivant part par-dessus la partition en cours et
    ; la solde a sa place : deux ripostes tombent en une.
    _ok(StringInStr($sLogic, "StudentAttackAnim_IsActive()") > 0, _
            "StudentAttacks_HasPendingAnimations attend la fin de la mise en scene")
EndFunc

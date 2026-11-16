#include-once
#include "..\src\GameFeedbackRules.au3"
#include "_assert.au3"

; Retours de jeu fideles a l'original (issue #1137).
;
; Deux choses sont verifiees ici :
;
;   1. LES CHOIX PURS (GameFeedbackRules.au3), en les executant : texte et couleur
;      d'un coup selon sa nature, mot d'un eleve touche, attente, son de l'ennui et
;      d'un etat, decalages du soin et de la jauge, delai du sable.
;
;   2. LE CABLAGE, en lisant src\ : oublis muets que la compilation ne voit pas --
;      un appel de fonction par CHAINE ($SKS_CALL) vers un nom qui n'existe pas, un
;      constructeur de partition introuvable, une couleur ajoutee a la palette sans
;      relever $CFG_PALETTE_BASES, l'ancienne reaction maison encore branchee.

Func _Test_GfbReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

Func _Test_GfbFuncBody($sFile, $sFuncName)
    Local $sSrc = _Test_GfbReadSrc($sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Vrai si une fonction de ce nom est definie dans l'un des modules de src\.
Func _Test_GfbFuncExists($sFuncName, ByRef $sAllSrc)
    Return (StringRegExp($sAllSrc, '(?m)^Func ' & $sFuncName & '\(') = 1)
EndFunc

Func Test_GameFeedback()
    _Test_Section("Retours de jeu fideles a l'original (#1137)")

    ; --- 1. James touche -----------------------------------------------------
    _eq(GameFeedbackRules_AddSign(3), "+3", "addSign(3) = +3")
    _eq(GameFeedbackRules_AddSign(-2), "-2", "addSign(-2) = -2")
    _eq(GameFeedbackRules_AddSign(0), "0", "addSign(0) = 0")
    _eq(GameFeedbackRules_TeacherHitText(3, $GFB_HIT_NORMAL, "Resiste"), "-3", "coup ordinaire : -3")
    _eq(GameFeedbackRules_TeacherHitText(3, $GFB_HIT_CRITIC, "Resiste"), "-3!!", "coup critique : -3!!")
    _eq(GameFeedbackRules_TeacherHitText(0, $GFB_HIT_RESIST, "Resiste"), "Resiste", "coup resiste : le mot")
    _eq(GameFeedbackRules_TeacherHitRgb(3), 0xEE1111, "un coup qui porte s'affiche en DMG_TXT_COLOR")
    _eq(GameFeedbackRules_TeacherHitRgb(0), 0xD9DDEA, "un coup sans degats s'affiche en BASE_TXT_COLOR")
    _ok(GameFeedbackRules_TeacherHitReacts(3, False), "James encaisse un coup qui porte")
    _ok(Not GameFeedbackRules_TeacherHitReacts(3, True), "pas de reaction quand l'attaque l'a mise en scene (hitSkip)")
    _ok(Not GameFeedbackRules_TeacherHitReacts(0, False), "pas de reaction sans degats")

    ; --- 2. Eleve touche -----------------------------------------------------
    _eq(GameFeedbackRules_StudentHitWordKey($GFB_HIT_NORMAL), "", "coup ordinaire : pas de mot")
    _eq(GameFeedbackRules_StudentHitWordKey($GFB_HIT_RESIST), "Resist", "coup resiste : [Resist]")
    _eq(GameFeedbackRules_StudentHitWordKey($GFB_HIT_CRITIC), "Critic", "coup critique : [Critic]")
    _eq(GameFeedbackRules_StudentHitHoldMs(2, 0), 350, "vie perdue : 350 ms")
    _eq(GameFeedbackRules_StudentHitHoldMs(0, 1), 350, "ennui perdu : 350 ms")
    _eq(GameFeedbackRules_StudentHitHoldMs(0, 0), 150, "rien perdu : 150 ms")
    _ok(Not GameFeedbackRules_StudentHitBlinks(-1), "un coup de James ne fait pas clignoter l'eleve")
    _ok(GameFeedbackRules_StudentHitBlinks(10), "un coup d'attaque d'eleve le fait clignoter")
    _ok(Not GameFeedbackRules_StudentHitBlinks($GFB_SMELL_ATTACK_ID), "« Odeur deplaisante » le teinte au lieu de clignoter")

    ; --- 3. Ennui et etats ---------------------------------------------------
    _eq(GameFeedbackRules_BoredomSfx(3, 2), $SFX_FAMILY_STUDENT_HIT, "ennui qui baisse : un coup d'eleve au hasard")
    _eq(GameFeedbackRules_BoredomSfx(2, 3), $GFB_SFX_DEBUFF03, "ennui qui monte : debuff03")
    _eq(GameFeedbackRules_BoredomSfx(2, 2), "", "ennui inchange : aucun son")
    _eq(GameFeedbackRules_StateSfx(True), $GFB_SFX_BUFF, "etat positif : buff")
    _eq(GameFeedbackRules_StateSfxVolume(True), 0.8, "buff a 0.8")
    _eq(GameFeedbackRules_StateSfx(False), $GFB_SFX_DEBUFF02, "etat negatif : debuff02")
    _eq(GameFeedbackRules_StateSfxVolume(False), 0.5, "debuff02 a 0.5")

    ; --- 4. Soin, self-control, jauge, sablier -------------------------------
    _eq(GameFeedbackRules_HealDx(True), -15, "James assis sur le canape : eclat decale de -15")
    _eq(GameFeedbackRules_HealDx(False), 0, "James debout : pas de decalage")
    _ok(GameFeedbackRules_ShowsSelfControlPop(-2, False), "self-control perdu hors classe : « -n »")
    _ok(Not GameFeedbackRules_ShowsSelfControlPop(-2, True), "en classe : la seule jauge")
    _ok(Not GameFeedbackRules_ShowsSelfControlPop(2, False), "un gain n'est pas un L_SelfControl affiche")
    Local $aDx[4] = [-10, -3, 4, 11]
    For $i = 0 To 3
        _eq(GameFeedbackRules_GaugeShineDx($i), $aDx[$i], "gerbe " & $i & " de la jauge a x " & $aDx[$i])
    Next
    _eq($GFB_GAUGE_SHINE_BURSTS, 4, "quatre gerbes")
    _eq($GFB_GAUGE_SHINE_COUNT, 10, "dix points par gerbe")
    _eq(GameFeedbackRules_SandDelayMs(True), 200, "temps perdu : grains a 25 % de 800 ms")
    _eq(GameFeedbackRules_SandDelayMs(False), 640, "temps rendu : grains a 80 % de 800 ms")

    ; --- 5. Les sons nommes existent ------------------------------------------
    Local $aSfx[13] = [$GFB_SFX_BIG_HIT, $GFB_SFX_HEAL01, $GFB_SFX_HEAL02, $GFB_SFX_FLUX, $GFB_SFX_XP, _
            $GFB_SFX_LEVEL_UP, $GFB_SFX_BUFF, $GFB_SFX_DEBUFF02, $GFB_SFX_DEBUFF03, $GFB_SFX_LAUGH02, _
            $GFB_SFX_LAUGH03, $GFB_SFX_POWER_UP05, $GFB_SFX_TEACHER_ATTACK02]
    Local $sMissingSfx = ""
    For $i = 0 To UBound($aSfx) - 1
        If Not FileExists(@ScriptDir & "\..\" & StringReplace($aSfx[$i], "/", "\")) Then $sMissingSfx &= " " & $aSfx[$i]
    Next
    _eq($sMissingSfx, "", "tous les sons des retours de jeu existent (absents :" & $sMissingSfx & ")")

    ; --- 6. Le cablage -------------------------------------------------------
    Local $sAllSrc = ""
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\src\*.au3")
    If $hSearch <> -1 Then
        While 1
            Local $sFile = FileFindNextFile($hSearch)
            If @error Then ExitLoop
            $sAllSrc &= _Test_GfbReadSrc($sFile) & @LF
        WEnd
        FileClose($hSearch)
    EndIf
    _ok($sAllSrc <> "", "les modules de src sont lisibles")

    ; Tout constructeur de partition appele par le moteur existe.
    Local $sEngine = _Test_GfbReadSrc("GameFeedback.au3")
    Local $aBuilders = StringRegExp($sEngine, 'GameFeedbackBook_(\w+)\(', 3)
    _ok(IsArray($aBuilders), "le moteur appelle des constructeurs de partition")
    Local $sMissingBuilder = ""
    If IsArray($aBuilders) Then
        For $i = 0 To UBound($aBuilders) - 1
            If Not _Test_GfbFuncExists("GameFeedbackBook_" & $aBuilders[$i], $sAllSrc) Then $sMissingBuilder &= " " & $aBuilders[$i]
        Next
    EndIf
    _eq($sMissingBuilder, "", "tout constructeur appele existe (introuvables :" & $sMissingBuilder & ")")

    ; Tout $SKS_CALL d'une partition vise une fonction qui existe : Call() sur un
    ; nom inconnu rend "" sans rien lever.
    Local $sBook = _Test_GfbReadSrc("GameFeedbackBook.au3")
    Local $aCalls = StringRegExp($sBook, '\$SKS_CALL, "(\w+)"', 3)
    _ok(IsArray($aCalls), "les partitions appellent des fonctions du jeu")
    Local $sMissingCall = ""
    If IsArray($aCalls) Then
        For $i = 0 To UBound($aCalls) - 1
            If Not _Test_GfbFuncExists($aCalls[$i], $sAllSrc) Then $sMissingCall &= " " & $aCalls[$i]
        Next
    EndIf
    _eq($sMissingCall, "", "tout $SKS_CALL existe (introuvables :" & $sMissingCall & ")")

    ; James touche : le retour de jeu sur les seuls degats d'eleve, plus de
    ; reaction maison (sursaut #898, particules et contour #1023).
    Local $sAdjust = _Test_GfbFuncBody("Scene.au3", "Scene_AdjustProfHp")
    _ok(StringRegExp($sAdjust, '(?s)ElseIf \$iAppliedDelta < 0 And \$bStudentSource Then\s+GameFeedback_PlayTeacherHit\(') = 1, _
            "James encaisse les seuls degats d'eleve reellement appliques")
    _ok(StringInStr($sAllSrc, "TeacherHitFx_") = 0 And StringInStr($sAllSrc, "Teacher_TriggerHitNudge") = 0, _
            "l'ancienne reaction de James touche est retiree")
    _ok(StringInStr($sAllSrc, "XpGainVfx_") = 0, "les etincelles d'XP maison sont retirees")

    ; L'attaque qui met le coup en scene (eclair) debraye la reaction : le
    ; debrayage se lit sur l'index de l'attaque, pas sur la partition active (le
    ; filet de StudentAttackAnim_Stop solde les effets APRES l'avoir arretee).
    _ok(StringInStr(_Test_GfbFuncBody("GameFeedback.au3", "GameFeedback_PlayTeacherHit"), _
            "StudentAttackAnim_SuppressesTeacherHitFx()") > 0, "le hitSkip vient du registre des attaques")
    Local $sSuppressor = _Test_GfbFuncBody("StudentAttackAnim.au3", "StudentAttackAnim_SuppressesTeacherHitFx")
    _ok(StringInStr($sSuppressor, "$g_iStudentAttackAnimIndex") > 0 And StringInStr($sSuppressor, "StudentAttackAnim_IsActive") = 0, _
            "le debrayage se lit sur l'index de l'attaque en cours")

    ; Les logs passent un par un : la file sequencee des degats attend la file des
    ; retours, et un coup sur un eleve est un lot (ce qu'il declenche le suit).
    _ok(StringInStr(_Test_GfbFuncBody("SkillsLogic.au3", "Skills_UpdatePendingSequencedAttacks"), _
            '"GameFeedback_IsQueueBusy"') > 0, "la file sequencee attend la file des retours")
    Local $aDeltaFuncs[3] = ["Student_ApplyHpDelta", "Student_ApplyLifeDelta", "Student_ApplyLife2Delta"]
    For $i = 0 To 2
        Local $sBody = _Test_GfbFuncBody("StudentLogic.au3", $aDeltaFuncs[$i])
        Local $iBegin = StringInStr($sBody, "GameFeedback_BeginStudentHit()")
        Local $iDefeat = StringInStr($sBody, "Student_HandleDefeat(")
        Local $iEnd = StringInStr($sBody, "GameFeedback_EndStudentHit(")
        _ok($iBegin > 0 And $iDefeat > $iBegin And $iEnd > $iDefeat, _
                $aDeltaFuncs[$i] & " ouvre le lot avant la defaite et le ferme apres")
    Next

    ; --- 7. Les couleurs dans la palette ---------------------------------------
    ; Les emetteurs ne prennent qu'un INDEX de palette : une teinte ajoutee sans
    ; relever $CFG_PALETTE_BASES est un acces hors bornes de $g_aPaletteBase.
    Local $sUtils = _Test_GfbReadSrc("gfx\Utils.au3")
    Local $aBases = StringRegExp($sUtils, '(?m)^Global Const \$CFG_PALETTE_BASES\s*=\s*([0-9]+)', 3)
    _ok(IsArray($aBases), "le nombre de couleurs de base de la palette est lisible")
    Local $aNames[2] = ["FX_COL_ORIG_XP_GREEN", "FX_COL_ORIG_CRITIC_CYAN"]
    For $i = 0 To 1
        Local $aIndex = StringRegExp($sUtils, '(?m)^Global Const \$' & $aNames[$i] & '\s*=\s*([0-9]+)', 3)
        _ok(IsArray($aIndex), $aNames[$i] & " est nommee dans la palette")
        If IsArray($aIndex) And IsArray($aBases) Then
            _ok(Int($aIndex[0]) < Int($aBases[0]), $aNames[$i] & " tient dans la palette")
        EndIf
    Next
    Local $aBaseList = StringRegExp($sUtils, '(?s)Global \$g_aPaletteBase\[\$CFG_PALETTE_BASES\] = \[(.*?)\]', 3)
    _ok(IsArray($aBaseList), "le tableau des couleurs de base est lisible")
    If IsArray($aBaseList) And IsArray($aBases) Then
        Local $sList = StringRegExpReplace($aBaseList[0], '[\r\n\t _]', "")
        Local $aEntries = StringSplit($sList, ",", 2)
        _eq(UBound($aEntries), Int($aBases[0]), _
                "le tableau des couleurs de base compte exactement $CFG_PALETTE_BASES entrees")
    EndIf
EndFunc

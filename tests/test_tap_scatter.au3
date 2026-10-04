#include-once
#include "..\src\TapScatter.au3"
#include "_assert.au3"

; Tests de l'eparpillement des rafales de textes "tap" (issue #1121).
;
; Contrat teste :
;
;   1. LE CYCLE. L'exemplaire de rang i est decale a droite de (i mod 3) pas :
;      0, 5, 10, puis 0, 5, 10... avec le pas de 5 px des rafales du jeu.
;   2. PAS DE PAS, PAS D'EPARPILLEMENT : un pas nul laisse tous les exemplaires au
;      point de depart (les taps uniques des cinematiques passent 0).
;   3. LES QUATRE RAFALES PASSENT PAR LE MODULE, et aucune ne tire plus au hasard
;      ni ne decale en Y : avant l'issue, chacune recopiait son Random() en X et Y.
;   4. LA MONTEE COMMUNE du tap de base est de 10 px.

; Corps d'une fonction d'un fichier de src\.
Func _Test_TapScatterFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

Func Test_TapScatter()
    _Test_Section("TapScatter")

    ; --- Cycle 0, 5, 10 --------------------------------------------------------
    Local $aiExpected[7] = [0, 5, 10, 0, 5, 10, 0]
    For $i = 0 To UBound($aiExpected) - 1
        _eq(TapScatter_OffsetX($i, 5), $aiExpected[$i], "rang " & $i & ", pas 5 -> x += " & $aiExpected[$i])
    Next
    ; Le pas est celui de l'appelant (Explications et Interroger passent 4).
    _eq(TapScatter_OffsetX(2, 4), 8, "rang 2, pas 4 -> x += 8")

    ; --- Sans pas, sans eparpillement ------------------------------------------
    _eq(TapScatter_OffsetX(0, 0), 0, "pas 0 : rang 0 au point de depart")
    _eq(TapScatter_OffsetX(2, 0), 0, "pas 0 : rang 2 au point de depart")
    _eq(TapScatter_OffsetX(2, -5), 0, "pas negatif : pas d'eparpillement")
    _eq(TapScatter_OffsetX(-1, 5), 0, "rang negatif : pas d'eparpillement")

    ; --- Les quatre rafales passent par le module ------------------------------
    Local $aSites[4][2] = [ _
            ["TeacherLogic.au3", "Teacher_SpawnTapTextBurst"], _
            ["TeacherLogic.au3", "Teacher_SpawnStudentTapText"], _
            ["ExplanationsAnim.au3", "Explanations_SpawnTalkTexts"], _
            ["QuestionAttackAnim.au3", "QuestionAttack_SpawnTalkTexts"] _
            ]
    For $i = 0 To UBound($aSites) - 1
        Local $sBody = _Test_TapScatterFuncBody($aSites[$i][0], $aSites[$i][1])
        _ok($sBody <> "", $aSites[$i][1] & " existe")
        _ok(StringInStr($sBody, "TapScatter_OffsetX(") > 0, _
                $aSites[$i][1] & " decale ses exemplaires par TapScatter_OffsetX")
        _ok(StringInStr($sBody, "Random(") = 0, _
                $aSites[$i][1] & " ne tire plus son eparpillement au hasard")
    Next

    ; Les rafales des attaques d'eleves transmettent le RANG de l'exemplaire :
    ; sans lui, toute la rafale retomberait au rang 0, au meme point.
    Local $sSay = _Test_TapScatterFuncBody("StudentAttackAnim.au3", "StudentAttackAnim_Say")
    _ok(StringRegExp($sSay, '\$TCS_TAP_TEXT_LIFE_MS,\s*\$i\)') = 1, _
            "la rafale d'une attaque d'eleve transmet le rang de chaque exemplaire")

    ; --- Montee commune du tap de base -----------------------------------------
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    _ok(StringRegExp($sMain, '(?m)^Global Const \$TCS_TAP_TEXT_RISE_PX = 10\s*$') = 1, _
            "le tap de base monte de 10 px")
EndFunc

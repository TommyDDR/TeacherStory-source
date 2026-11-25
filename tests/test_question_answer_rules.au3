#include-once
#include "..\src\QuestionAnswerRules.au3"
#include "_assert.au3"

; Mains levees et reponses aux questions comme dans l'original (issue #1215) :
; regles pures de QuestionAnswerRules.au3, puis cablage lu dans src\.

Func _Test_QarReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Lignes sous forme lisible : « cout:effet:valeur » separees par des espaces.
Func _Test_QarFormat(ByRef $aRows)
    Local $s = ""
    For $i = 0 To UBound($aRows) - 1
        If $i > 0 Then $s &= " "
        $s &= $aRows[$i][$QAR_COL_COST] & ":" & $aRows[$i][$QAR_COL_EFFECT] & ":" & $aRows[$i][$QAR_COL_VALUE]
    Next
    Return $s
EndFunc

Func Test_QuestionAnswerRules()
    _Test_Section("Reponses aux questions (QuestionAnswerRules, #1215)")

    ; --- Arrondi de Haxe ------------------------------------------------------
    _eq(QuestionAnswerRules_Round(0.5), 1, "Math.round(0.5) = 1")
    _eq(QuestionAnswerRules_Round(1.5), 2, "Math.round(1.5) = 2")
    _eq(QuestionAnswerRules_Round(-0.5), 0, "Math.round(-0.5) = 0")
    _eq(QuestionAnswerRules_Round(2.4), 2, "Math.round(2.4) = 2")

    ; --- Cout et degats pleins ------------------------------------------------
    Local $bCostInRange = True
    For $i = 1 To 200
        Local $iCost = QuestionAnswerRules_DrawCost()
        If $iCost < 2 Or $iCost > 5 Then $bCostInRange = False
    Next
    _ok($bCostInRange, "cout plein tire de 2 a 5")
    _eq(QuestionAnswerRules_DamageMin(2) & "-" & QuestionAnswerRules_DamageMax(2), "2-3", "c = 2 : 2 ou 3 degats")
    _eq(QuestionAnswerRules_DamageMin(3) & "-" & QuestionAnswerRules_DamageMax(3), "2-4", "c = 3 : 2 a 4 degats")
    _eq(QuestionAnswerRules_DamageMin(4) & "-" & QuestionAnswerRules_DamageMax(4), "3-5", "c = 4 : 3 a 5 degats")
    _eq(QuestionAnswerRules_DamageMin(5) & "-" & QuestionAnswerRules_DamageMax(5), "3-6", "c = 5 : 3 a 6 degats")
    Local $bDamageInRange = True
    For $i = 1 To 200
        Local $iDamage = QuestionAnswerRules_DrawDamage(5)
        If $iDamage < 3 Or $iDamage > 6 Then $bDamageInRange = False
    Next
    _ok($bDamageInRange, "degats tires dans leurs bornes")

    ; --- Couts complet et court, Orateur --------------------------------------
    _eq(QuestionAnswerRules_FullCost(2, False) & "," & QuestionAnswerRules_FullCost(3, False) & "," & _
            QuestionAnswerRules_FullCost(4, False) & "," & QuestionAnswerRules_FullCost(5, False), "2,3,4,5", "complete : cout c")
    _eq(QuestionAnswerRules_ShortCost(2, False) & "," & QuestionAnswerRules_ShortCost(3, False) & "," & _
            QuestionAnswerRules_ShortCost(4, False) & "," & QuestionAnswerRules_ShortCost(5, False), "1,2,2,3", "courte : c / 2 arrondi (1, 2, 2, 3)")
    _eq(QuestionAnswerRules_FullCost(2, True) & "," & QuestionAnswerRules_FullCost(5, True), "1,4", "Orateur : -1 sur la complete")
    _eq(QuestionAnswerRules_ShortCost(2, True) & "," & QuestionAnswerRules_ShortCost(3, True) & "," & _
            QuestionAnswerRules_ShortCost(5, True), "1,1,2", "Orateur : -1 sur la courte, jamais sous 1")
    _eq(QuestionAnswerRules_ShortDamage(3) & "," & QuestionAnswerRules_ShortDamage(5) & "," & QuestionAnswerRules_ShortDamage(2), _
            "2,3,1", "courte : degats / 2 arrondi")

    ; --- Construction sans echange --------------------------------------------
    Local $aRows[0][$QAR_COLS]
    QuestionAnswerRules_Build($aRows, 4, 5, False, False, 0, 1)
    _eq(_Test_QarFormat($aRows), "0:0:0 2:0:3 4:0:5", "c = 4 : ne pas repondre, courte, complete")
    QuestionAnswerRules_Build($aRows, 4, 5, False, False, 0, 0)
    _eq(UBound($aRows), 4, "reponse gratuite : une ligne de plus")
    _eq($aRows[1][$QAR_COL_COST] & ":" & $aRows[1][$QAR_COL_EFFECT], "0:" & $QAR_EFFECT_HEAL, "reponse gratuite en deuxieme ligne")
    _ok($aRows[1][$QAR_COL_VALUE] >= 2 And $aRows[1][$QAR_COL_VALUE] <= 4, "reponse gratuite : 2 a 4 points rendus")
    ; c = 2 avec Orateur : courte et complete coutent 1, la courte disparait.
    QuestionAnswerRules_Build($aRows, 2, 3, True, False, 0, 1)
    _eq(_Test_QarFormat($aRows), "0:0:0 1:0:3", "cout de la courte egal a la complete : pas de courte")

    ; --- Echanges contre un etat ----------------------------------------------
    _eq(QuestionAnswerRules_SwapOutcome(0) & QuestionAnswerRules_SwapOutcome(5) & QuestionAnswerRules_SwapOutcome(6) & _
            QuestionAnswerRules_SwapOutcome(7) & QuestionAnswerRules_SwapOutcome(8) & QuestionAnswerRules_SwapOutcome(9), _
            "001123", "tirage sur 10 : 6 rien, 2 un etat, 1 deux etats, 1 nettoyage")
    QuestionAnswerRules_Build($aRows, 4, 5, False, False, 8, 1)
    _ok($aRows[1][$QAR_COL_EFFECT] = $QAR_EFFECT_STATE And $aRows[2][$QAR_COL_EFFECT] = $QAR_EFFECT_STATE, "deux etats : les deux reponses payantes")
    _ok($aRows[1][$QAR_COL_VALUE] <> $aRows[2][$QAR_COL_VALUE], "deux etats : distincts")
    _eq($aRows[1][$QAR_COL_COST] & "," & $aRows[2][$QAR_COL_COST], "2,4", "un echange garde le cout de la reponse")
    QuestionAnswerRules_Build($aRows, 2, 3, True, False, 8, 1)
    _eq(UBound($aRows), 2, "deux etats mais une seule reponse payante : une seule ligne echangee")
    _eq($aRows[1][$QAR_COL_EFFECT], $QAR_EFFECT_STATE, "la seule reponse payante prend l'etat")
    QuestionAnswerRules_Build($aRows, 4, 5, False, False, 9, 1)
    Local $iCleans = 0
    For $i = 1 To 2
        If $aRows[$i][$QAR_COL_EFFECT] = $QAR_EFFECT_CLEAN Then $iCleans += 1
    Next
    _eq($iCleans, 1, "nettoyage : une des reponses payantes retire un etat negatif")
    QuestionAnswerRules_Build($aRows, 4, 5, False, False, 6, 1)
    Local $iStates = 0
    For $i = 1 To 2
        If $aRows[$i][$QAR_COL_EFFECT] = $QAR_EFFECT_STATE Then $iStates += 1
    Next
    _eq($iStates, 1, "un etat : une seule reponse echangee")

    ; --- Pot d'etats ------------------------------------------------------------
    Local $aIds[0], $aWeights[0]
    QuestionAnswerRules_StatePool(False, $aIds, $aWeights)
    _eq(_ArrayToStringQar($aIds) & "/" & _ArrayToStringQar($aWeights), "20,22,36,23/8,15,8,1", _
            "eleve calme : Illumination 8, Attentif 15, Ramollo 8, Tres attentif 1")
    QuestionAnswerRules_StatePool(True, $aIds, $aWeights)
    _eq(_ArrayToStringQar($aIds) & "/" & _ArrayToStringQar($aWeights), "20,22,36,23,17,35/8,15,8,1,3,3", _
            "hostile ou Enerve : plus Inoffensif 3 et Mal au crane 3")
    Local $bCalmPool = True
    For $i = 1 To 200
        QuestionAnswerRules_Build($aRows, 5, 4, False, False, 8, 1)
        For $r = 1 To UBound($aRows) - 1
            If $aRows[$r][$QAR_COL_VALUE] = $QAR_ETAT_INOFFENSIF Or $aRows[$r][$QAR_COL_VALUE] = $QAR_ETAT_MAL_AU_CRANE Then $bCalmPool = False
        Next
    Next
    _ok($bCalmPool, "eleve calme : jamais Inoffensif ni Mal au crane")

    ; --- Soin de la demande « soin » ------------------------------------------
    _eq(QuestionAnswerRules_HealRequestAmount(0) & QuestionAnswerRules_HealRequestAmount(3) & QuestionAnswerRules_HealRequestAmount(4) & _
            QuestionAnswerRules_HealRequestAmount(7) & QuestionAnswerRules_HealRequestAmount(8) & QuestionAnswerRules_HealRequestAmount(9), _
            "334456", "soin : +3 (40 %), +4 (40 %), +5 (10 %), +6 (10 %)")

    ; --- Cablage (lecture de src\) --------------------------------------------
    Local $sHand = _Test_QarReadSrc("RaiseHand.au3")
    _ok(StringInStr($sHand, "$RAISE_HAND_STATE_NOTE_PLUS_1 = 16") > 0, "la main levee « note » pose l'etat 16, pas celui d'Antiseche")
    _ok(StringInStr($sHand, "QuestionAnswerRules_Build(") > 0, "la popup de reponses passe par QuestionAnswerRules")
    _ok(StringInStr($sHand, "QuestionAnswerRules_DrawHealRequest()") > 0, "la demande « soin » tire dans la table de l'original")
    _ok(StringInStr($sHand, '($g_sSelectedHat <> "") ? L10n_Random("m_hat") : L10n_Get("HW_Heal")') > 0, _
            "demande « soin » : compliment sur le chapeau seulement si James en porte un")
    _ok(StringInStr($sHand, "$RH_REQ_QUESTION = 4") > 0, "valeur de la question inchangee dans les sauvegardes")
    _ok(StringInStr($sHand, "RAISE_HAND_STATE_BOUDE") = 0, "une sortie refusee ne fait plus bouder")
    _ok(StringRegExp($sHand, "(?s)Case \$RH_PHASE_REFUSE_SILENCE.*?RaiseHand_ApplyRefusal\(") = 1, "sortie refusee : comme une main ignoree")
    _ok(StringInStr($sHand, "RaiseHand_IsBusy") = 0, "plus de garde d'une seule main dans la classe")
    Local $sAttacks = _Test_QarReadSrc("StudentAttacksDb.au3")
    _ok(StringInStr($sAttacks, "RaiseHand_HasHandUp($iStudent)") > 0, "une seule main levee par eleve")
    _ok(StringInStr($sAttacks, "RaiseHand_HasNoteBonus($iStudent)") > 0, "pas de demande « note » sur un eleve qui a deja son Note +1")
    _ok(StringInStr(_Test_QarReadSrc("StateEngine.au3"), "RaiseHand_OnStudentStateAdded($iStudentId, $iEtatId)") > 0, _
            "endormi, KO, travail personnel ou exercice : la main retombe")
EndFunc

Func _ArrayToStringQar(ByRef $aValues)
    Local $s = ""
    For $i = 0 To UBound($aValues) - 1
        If $i > 0 Then $s &= ","
        $s &= $aValues[$i]
    Next
    Return $s
EndFunc

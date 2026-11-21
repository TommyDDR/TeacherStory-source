#include-once
#include "..\src\Localization.au3"
#include "_assert.au3"

; Balayage des sources : toute cle de localisation citee EN DUR dans src\*.au3
; doit exister dans lang\fr. Une coquille de cle ne casse rien au demarrage,
; elle s'affiche en jeu sous la forme "[MaCle]" (ou en texte vide pour un
; groupe de tirage) : ce test la fait remonter tout de suite, et couvre
; automatiquement les cles ajoutees plus tard.
;
; Sens inverse de tools\audit_loc_keys.py, qui cherche les textes affiches encore
; codes en dur : ici on part des cles citees par le code vers la locale.
;
; Les cles construites dynamiquement ("m_deliver" & $iGrade) ne sont pas
; detectables : les motifs n'acceptent que les litteraux qui forment TOUT
; l'argument (quote fermante suivie de ',' ou ')'), sinon on prendrait le prefixe
; d'une concatenation pour une cle complete.

; Concatene le contenu de tous les src\*.au3, lignes de commentaire exclues
; (un commentaire peut citer une cle d'exemple retiree depuis).
Func _Test_ReadAllSources()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then Return ""

    Local $sAll = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop

        Local $aLines = StringSplit(StringReplace(FileRead($sDir & $sFile), @CRLF, @LF), @LF, 2)
        For $i = 0 To UBound($aLines) - 1
            Local $sLine = StringStripWS($aLines[$i], 1)
            If StringLeft($sLine, 1) = ";" Then ContinueLoop
            $sAll &= $sLine & @LF
        Next
    WEnd
    FileClose($hSearch)
    Return $sAll
EndFunc

; Cles litterales capturees par $sPattern dans $sSource, dedoublonnees.
Func _Test_CollectKeys($sSource, $sPattern, ByRef $aOut)
    ReDim $aOut[0]
    Local $aMatches = StringRegExp($sSource, $sPattern, 3)
    If @error Then Return 0

    Local $mSeen[]
    For $i = 0 To UBound($aMatches) - 1
        Local $sKey = $aMatches[$i]
        If MapExists($mSeen, $sKey) Then ContinueLoop
        $mSeen[$sKey] = 1
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $sKey
    Next
    Return UBound($aOut)
EndFunc

; Liste (au plus 8) des cles de $aKeys absentes de la locale. $bRandom cible
; les groupes de random.txt plutot que les cles de ui.txt.
Func _Test_MissingKeys($aKeys, $bRandom = False)
    Local $sMissing = ""
    Local $iMissing = 0
    For $i = 0 To UBound($aKeys) - 1
        Local $bKnown = ($bRandom ? L10n_HasRandom($aKeys[$i]) : L10n_Has($aKeys[$i]))
        If $bKnown Then ContinueLoop
        $iMissing += 1
        If $iMissing <= 8 Then
            $sMissing &= ($sMissing = "" ? "" : ", ") & $aKeys[$i]
        EndIf
    Next
    If $iMissing > 8 Then $sMissing &= ", ... (" & $iMissing & " au total)"
    Return $sMissing
EndFunc

; Cles definies plusieurs fois dans ui.txt : la derniere ecrase les precedentes
; silencieusement au chargement.
Func _Test_DuplicateUiKeys()
    Local $sPath = @ScriptDir & "\..\lang\fr\ui.txt"
    Local $aLines = StringSplit(StringReplace(FileRead($sPath), @CRLF, @LF), @LF, 2)

    Local $mSeen[]
    Local $sDup = ""
    Local $iDup = 0
    For $i = 0 To UBound($aLines) - 1
        Local $sLine = $aLines[$i]
        If $sLine = "" Or StringLeft($sLine, 1) = "#" Then ContinueLoop
        Local $iEq = StringInStr($sLine, "=", 0, 1)
        If $iEq <= 1 Then ContinueLoop

        Local $sKey = StringStripWS(StringLeft($sLine, $iEq - 1), 3)
        If $sKey = "" Then ContinueLoop
        If MapExists($mSeen, $sKey) Then
            $iDup += 1
            If $iDup <= 8 Then $sDup &= ($sDup = "" ? "" : ", ") & $sKey
            ContinueLoop
        EndIf
        $mSeen[$sKey] = 1
    Next
    Return $sDup
EndFunc

Func Test_L10nUsage()
    _Test_Section("Cles i18n citees dans le code")
    L10n_Init("fr")

    Local $sSource = _Test_ReadAllSources()
    _ok(StringLen($sSource) > 100000, "sources src\*.au3 lues (" & StringLen($sSource) & " caracteres)")

    ; --- Cles UI passees a L10n_Get -----------------------------------------
    Local $aUiKeys[0]
    Local $iUiKeys = _Test_CollectKeys($sSource, 'L10n_Get\("([A-Za-z0-9_]+)"\s*[,)]', $aUiKeys)
    ; Garde-fou : si l'extraction casse, le test ne doit pas passer a vide.
    _ok($iUiKeys >= 150, "cles L10n_Get litterales extraites (" & $iUiKeys & ")")
    Local $sMissingUi = _Test_MissingKeys($aUiKeys)
    _ok($sMissingUi = "", "toutes les cles L10n_Get existent dans lang\fr" & ($sMissingUi = "" ? "" : " (absentes : " & $sMissingUi & ")"))

    ; --- Groupes de tirage passes a L10n_Random -----------------------------
    Local $aRandomKeys[0]
    Local $iRandomKeys = _Test_CollectKeys($sSource, 'L10n_Random\("([A-Za-z0-9_]+)"\s*[,)]', $aRandomKeys)
    _ok($iRandomKeys >= 8, "groupes L10n_Random litteraux extraits (" & $iRandomKeys & ")")
    Local $sMissingRandom = _Test_MissingKeys($aRandomKeys, True)
    _ok($sMissingRandom = "", "tous les groupes L10n_Random existent dans random.txt" & ($sMissingRandom = "" ? "" : " (absents : " & $sMissingRandom & ")"))

    ; --- Cles de message d'erreur (ErrorOverlay_Show) ------------------------
    ; ErrorOverlay_Show recoit une cle, resolue au rendu par L10n_Get.
    Local $aErrorKeys[0]
    Local $iErrorKeys = _Test_CollectKeys($sSource, 'ErrorOverlay_Show\("([A-Za-z0-9_]+)"\s*[,)]', $aErrorKeys)
    _ok($iErrorKeys >= 1, "cles ErrorOverlay_Show litterales extraites (" & $iErrorKeys & ")")
    Local $sMissingError = _Test_MissingKeys($aErrorKeys)
    _ok($sMissingError = "", "toutes les cles ErrorOverlay_Show existent dans lang\fr" & ($sMissingError = "" ? "" : " (absentes : " & $sMissingError & ")"))

    ; --- Cles rangees dans des tables de donnees ----------------------------
    ; Les libelles de deblocage du Home sont stockes comme cles dans la
    ; reference home_custom (seed SQL, resolus au rendu) : meme exigence.
    Local $aUnlockKeys[0]
    Local $iUnlockKeys = _Test_CollectKeys($sSource, '[''"](CustUnlock_[A-Za-z0-9_]+)[''"]', $aUnlockKeys)
    _ok($iUnlockKeys >= 20, "cles CustUnlock_* extraites (" & $iUnlockKeys & ")")
    Local $sMissingUnlock = _Test_MissingKeys($aUnlockKeys)
    _ok($sMissingUnlock = "", "toutes les cles CustUnlock_* existent dans lang\fr" & ($sMissingUnlock = "" ? "" : " (absentes : " & $sMissingUnlock & ")"))

    ; --- Cles citees dans une partition (issues #1133, #1136) ----------------
    ; Les verbes de texte des partitions ($SKS_WORD, $SKS_POP, $SKS_SYMBOLS,
    ; $SKS_WORDS, $SKS_SSAY) portent leur cle en colonne de partition, et le
    ; moteur la resout a l'execution : elle n'est JAMAIS passee litteralement a
    ; L10n_Get, le motif du haut ne la voit donc pas. Une coquille afficherait
    ; "[MaCle]" au-dessus d'une tete, ou rien du tout, sans que rien ne remonte.
    Local $aScoreKeys[0]
    Local $iScoreKeys = _Test_CollectKeys($sSource, _
            '\$SKS_(?:WORD|POP|SYMBOLS|WORDS)\s*,\s*\$\w+\s*,\s*"([A-Za-z0-9_]+)"', $aScoreKeys)
    _ok($iScoreKeys >= 8, "cles de texte des partitions extraites (" & $iScoreKeys & ")")
    Local $sMissingScore = _Test_MissingKeys($aScoreKeys)
    _ok($sMissingScore = "", "toutes les cles de texte des partitions existent dans lang\fr" & ($sMissingScore = "" ? "" : " (absentes : " & $sMissingScore & ")"))

    Local $aSayKeys[0]
    Local $iSayKeys = _Test_CollectKeys($sSource, '\$SKS_SSAY\s*,\s*\$\w+\s*,\s*"([A-Za-z0-9_]+)"\s*,\s*1\s*,', $aSayKeys)
    _ok($iSayKeys >= 5, "cles des repliques d'eleves des partitions extraites (" & $iSayKeys & ")")
    Local $sMissingSay = _Test_MissingKeys($aSayKeys)
    _ok($sMissingSay = "", "toutes les cles des repliques d'eleves existent dans lang\fr" & ($sMissingSay = "" ? "" : " (absentes : " & $sMissingSay & ")"))

    ; Meme angle mort pour une replique tiree au hasard ($SKS_SSAY mode 2,
    ; « tg.m_taunt() » d'« Insulte ») : un groupe inconnu rend une replique vide --
    ; la bulle ne s'affiche pas, en silence.
    Local $aSayRandomKeys[0]
    Local $iSayRandomKeys = _Test_CollectKeys($sSource, '\$SKS_SSAY\s*,\s*\$\w+\s*,\s*"([A-Za-z0-9_]+)"\s*,\s*2\s*,', $aSayRandomKeys)
    _ok($iSayRandomKeys >= 1, "groupes tires au hasard des partitions extraits (" & $iSayRandomKeys & ")")
    Local $sMissingSayRandom = _Test_MissingKeys($aSayRandomKeys, True)
    _ok($sMissingSayRandom = "", "tous les groupes tires au hasard existent dans random.txt" & ($sMissingSayRandom = "" ? "" : " (absents : " & $sMissingSayRandom & ")"))

    ; --- Doublons de definition dans ui.txt ---------------------------------
    Local $sDup = _Test_DuplicateUiKeys()
    _ok($sDup = "", "aucune cle definie deux fois dans ui.txt" & ($sDup = "" ? "" : " (doublons : " & $sDup & ")"))

    ; --- L10n_HasRandom (helper introduit pour ce balayage) -----------------
    _ok(L10n_HasRandom("m_sit"), "L10n_HasRandom(groupe existant) = True")
    _ok(Not L10n_HasRandom("groupe_inexistant"), "L10n_HasRandom(groupe absent) = False")
EndFunc

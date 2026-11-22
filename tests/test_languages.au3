#include-once
#include "..\src\Localization.au3"
#include "_assert.au3"
#include "_db.au3"

; Plusieurs langues (issue #1415) : locales jouables, detection de la langue de
; Windows, repli sur le francais, regles de grammaire par langue, coherence des
; fichiers lang\en et lang\es avec la reference francaise, et traduction des
; donnees de reference en base.

; Jetons ::param:: d'un texte, tries et dedoublonnes ("" si aucun).
Func _Test_LangParams($sText)
    Local $aHits = StringRegExp($sText, "::\w+::", 3)
    If @error Then Return ""
    Local $mSeen[], $sOut = ""
    For $i = 0 To UBound($aHits) - 1
        $mSeen[$aHits[$i]] = True
    Next
    Local $aKeys = MapKeys($mSeen)
    For $i = 0 To UBound($aKeys) - 1
        For $j = $i + 1 To UBound($aKeys) - 1
            If $aKeys[$j] < $aKeys[$i] Then
                Local $sSwap = $aKeys[$i]
                $aKeys[$i] = $aKeys[$j]
                $aKeys[$j] = $sSwap
            EndIf
        Next
        $sOut &= $aKeys[$i]
    Next
    Return $sOut
EndFunc

Func Test_Languages()
    _Test_Section("Langues (issue #1415)")

    ; --- Locales jouables -------------------------------------------------------
    Local $aLocales = L10n_GetLocales()
    _eq(UBound($aLocales) = 3 ? $aLocales[0] & "," & $aLocales[1] & "," & $aLocales[2] : "", "fr,en,es", _
            "trois langues jouables, le francais en premier")
    _ok(L10n_IsSupportedLocale("EN"), "EN est jouable (casse ignoree)")
    _ok(Not L10n_IsSupportedLocale("de"), "de n'est pas jouable")
    _ok(Not L10n_IsSupportedLocale(""), "une locale vide n'est pas jouable")
    _eq(L10n_NormalizeLocale(" ES "), "es", "locale nettoyee")
    _eq(L10n_NormalizeLocale("de"), "fr", "locale non jouable -> francais")

    ; --- Langue de Windows (@OSLang) ------------------------------------------
    _eq(L10n_LocaleFromOsLang("040C"), "fr", "fr-FR")
    _eq(L10n_LocaleFromOsLang("080C"), "fr", "fr-BE")
    _eq(L10n_LocaleFromOsLang("0409"), "en", "en-US")
    _eq(L10n_LocaleFromOsLang("0809"), "en", "en-GB")
    _eq(L10n_LocaleFromOsLang("0C0A"), "es", "es-ES")
    _eq(L10n_LocaleFromOsLang("080A"), "es", "es-MX")
    _eq(L10n_LocaleFromOsLang("0407"), "", "de-DE : pas jouable")
    _eq(L10n_LocaleFromOsLang("zz"), "", "code illisible")

    ; --- Anglais : textes de l'original, repli francais ------------------------
    _ok(L10n_Init("en"), "L10n_Init('en') charge lang\en\ui.txt")
    _eq(L10n_Locale(), "en", "locale active = en")
    _eq(L10n_Get("T_GoodMorning"), "Good day!", "texte anglais de l'original")
    _eq(L10n_Get("T_What", __L10n_P("name", "Charlotte")), "Yes, Charlotte?", "parametre substitue en anglais")
    _eq(L10n_Get("Language_Name_fr"), "Français", "cle absente de l'anglais -> texte francais")
    _eq(L10n_Get("CleInexistante"), "[CleInexistante]", "cle absente partout -> [cle]")
    Local $sSit = L10n_Random("m_sit")
    _ok($sSit <> "" And StringInStr($sSit, "Asseyez") = 0, "tirage anglais (" & $sSit & ")")
    _ok(L10n_HasRandom("einsteinOld"), "groupe absent de l'anglais -> groupe francais")
    _eq(L10n_PluralMark(0), "s", "anglais : zero au pluriel")
    _eq(L10n_PluralMark(1), "", "anglais : un au singulier")
    _eq(L10n_PluralMark(2), "s", "anglais : deux au pluriel")
    _eq(L10n_WithDefiniteArticle("sheriff"), "the sheriff", "article anglais")

    ; --- Espagnol --------------------------------------------------------------
    _ok(L10n_Init("es"), "L10n_Init('es') charge lang\es\ui.txt")
    _eq(L10n_Get("T_GoodMorning"), "Buenos días alumnos.", "texte espagnol de l'original")
    _eq(L10n_WithDefiniteArticle("sheriff"), "el sheriff", "article espagnol")
    _eq(L10n_PluralMark(0), "s", "espagnol : zero au pluriel")

    ; --- Locale inconnue : francais --------------------------------------------
    _ok(L10n_Init("de"), "L10n_Init('de') retombe sur le francais")
    _eq(L10n_Locale(), "fr", "locale inconnue -> fr")
    _eq(L10n_WithDefiniteArticle("architecte"), "l'architecte", "article francais avec elision")
    _eq(L10n_PluralMark(0), "", "francais : zero au singulier")

    ; --- Coherence des fichiers avec le francais -------------------------------
    Local $mFr[]
    __L10n_LoadUi("fr", $mFr)
    Local $aCheck[2] = ["en", "es"]
    For $l = 0 To UBound($aCheck) - 1
        Local $sLoc = $aCheck[$l]
        Local $mLoc[]
        _ok(__L10n_LoadUi($sLoc, $mLoc) > 250, $sLoc & " : textes de l'original charges")
        Local $sUnknown = "", $sParams = ""
        Local $aKeys = MapKeys($mLoc)
        For $i = 0 To UBound($aKeys) - 1
            If Not MapExists($mFr, $aKeys[$i]) Then
                $sUnknown &= " " & $aKeys[$i]
                ContinueLoop
            EndIf
            If _Test_LangParams($mLoc[$aKeys[$i]]) <> _Test_LangParams($mFr[$aKeys[$i]]) Then $sParams &= " " & $aKeys[$i]
        Next
        _eq($sUnknown, "", $sLoc & " : aucune cle inconnue du francais")
        _eq($sParams, "", $sLoc & " : memes ::parametres:: que le francais")

        ; Caracteres absents des polices du jeu : remplaces a la conversion.
        Local $sAll = FileRead(@ScriptDir & "\..\lang\" & $sLoc & "\ui.txt") & FileRead(@ScriptDir & "\..\lang\" & $sLoc & "\random.txt")
        _ok(StringRegExp($sAll, "[\x{2018}\x{2019}\x{201C}\x{201D}\x{2026}]") = 0, $sLoc & " : ni guillemets typographiques ni points de suspension")
        _ok(FileExists(@ScriptDir & "\..\lang\" & $sLoc & "\data.txt"), $sLoc & " : data.txt present")
    Next

    L10n_Init("fr")
EndFunc

; Traduction des donnees de reference en base (Save_ApplyReferenceTranslations).
Func Test_ReferenceTranslations()
    _Test_Section("Donnees de reference traduites (issue #1415)")
    _Test_OpenSharedSeededDb()

    Local $sFrName = _Test_ScalarText("SELECT name FROM skills WHERE id = 0")
    _ok($sFrName <> "", "nom francais du skill 0 lu (" & $sFrName & ")")
    _eq(Save_GetReferenceFrenchText("skills.0.name"), $sFrName, "texte francais releve")
    Local $iNullItem = Int(_Test_Scalar("SELECT id FROM items WHERE flavor IS NULL ORDER BY id LIMIT 1"))
    _ok($iNullItem >= 0, "un objet sans phrase d'ambiance existe")

    Local $mTr[]
    $mTr["skills.0.name"] = "L'essai"
    $mTr["items." & $iNullItem & ".flavor"] = "Flavor"
    _ok(Save_ApplyReferenceTranslations($mTr) >= 2, "traductions posees")
    _eq(_Test_ScalarText("SELECT name FROM skills WHERE id = 0"), "L'essai", "nom traduit (apostrophe comprise)")
    _eq(_Test_ScalarText("SELECT flavor FROM items WHERE id = " & $iNullItem), "Flavor", "colonne NULL traduite")
    _eq(Save_ApplyReferenceTranslations($mTr), 0, "deuxieme application identique : rien a reecrire")

    Local $mNone[]
    _ok(Save_ApplyReferenceTranslations($mNone) >= 2, "retour au francais")
    _eq(_Test_ScalarText("SELECT name FROM skills WHERE id = 0"), $sFrName, "nom francais restaure")
    _eq(_Test_Scalar("SELECT flavor IS NULL FROM items WHERE id = " & $iNullItem), 1, "NULL restaure")

    ; data.txt des autres langues a jour avec le seed (tools\dump_l10n_data.au3).
    Local $aCells = Save_GetReferenceL10nCells()
    _ok(UBound($aCells) > 500, "cellules traduisibles listees (" & UBound($aCells) & ")")
    Local $bNullListed = False
    For $i = 0 To UBound($aCells) - 1
        If $aCells[$i] = "items." & $iNullItem & ".flavor" Then $bNullListed = True
    Next
    _ok(Not $bNullListed, "une valeur NULL du seed n'est pas a traduire")
    Local $aCheck[2] = ["en", "es"]
    For $l = 0 To UBound($aCheck) - 1
        Local $mData[]
        Local $sData = FileRead(@ScriptDir & "\..\lang\" & $aCheck[$l] & "\data.txt")
        Local $aLines = StringSplit(StringReplace($sData, @CRLF, @LF), @LF, 2)
        For $i = 0 To UBound($aLines) - 1
            If $aLines[$i] = "" Or StringLeft($aLines[$i], 1) = "#" Or StringInStr($aLines[$i], "=") = 0 Then ContinueLoop
            $mData[StringLeft($aLines[$i], StringInStr($aLines[$i], "=") - 1)] = True
        Next
        Local $sMissing = ""
        For $i = 0 To UBound($aCells) - 1
            If Not MapExists($mData, $aCells[$i]) Then $sMissing &= " " & $aCells[$i]
        Next
        _eq(StringLeft($sMissing, 200), "", $aCheck[$l] & " : data.txt couvre tout le seed (sinon relancer tools\dump_l10n_data.au3)")
        _eq(UBound(MapKeys($mData)), UBound($aCells), $aCheck[$l] & " : aucune cellule en trop dans data.txt")
    Next
EndFunc

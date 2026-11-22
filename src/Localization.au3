#include-once
#include "engine\GamePaths.au3"

; Localisation (i18n) - socle (issue #469), plusieurs langues (issue #1415).
;
; Charge les fichiers de langue lang/<locale>/ UNE SEULE FOIS au demarrage dans
; des Maps natives (lookup O(1)) : aucun parsing par frame (cf. lecon perf #242).
;
;   L10n_Init("fr")                         ; a appeler une fois au demarrage
;   L10n_Get("T_GoodMorning")               ; -> "Bonjour."
;   L10n_Get("T_What", __L10n_P("name", "Charlotte"))  ; -> "Oui Charlotte ?"
;   L10n_Random("m_eddy")                   ; pioche + expansion de grammaire
;
; Trois familles de contenu par locale (lang/<locale>/) :
;   ui.txt     cle=valeur          (textes UI/dialogues, ::param:: runtime)
;   random.txt groupes nommes      (generation procedurale : %groupe% recursif)
;   data.txt   table.id.colonne=x  (textes des donnees de reference : noms et
;                                   descriptions des skills, objets, etats...)
;
; Le francais est la langue de reference : toute cle, tout groupe absent de la
; locale active retombe sur lang/fr/. Les donnees de reference sont semees en
; francais (SaveSchema.au3) ; data.txt ne contient que leurs traductions, posees
; par Save_ApplyReferenceTranslations (issue #1415).
;
; ::param:: = substitue a l'execution via le parametre $mParams (Map cle->valeur).
; %groupe%  = expanse recursivement depuis random.txt au moment du tirage.

Global $g_sL10nLocale = ""
Global $g_mL10nUi[]              ; locale active   : cle -> texte
Global $g_mL10nUiFallback[]      ; repli "fr"      : cle -> texte
Global $g_mL10nRandom[]          ; locale active   : groupe -> tableau d'entrees
Global $g_mL10nRandomFallback[]  ; repli "fr"      : groupe -> tableau d'entrees
Global $g_mL10nData[]            ; locale active   : table.id.colonne -> texte

Const $L10N_MAX_EXPAND_DEPTH = 12

; Langue de reference et langues jouables (issue #1415), dans l'ordre du
; selecteur de langue. Le francais doit rester la premiere : c'est le repli.
Global Const $L10N_DEFAULT_LOCALE = "fr"
Global Const $L10N_LOCALES = "fr|en|es"

; --- API publique -----------------------------------------------------------

; Charge la locale active (+ repli "fr" si differente). Retourne True si le
; fichier ui de la locale active a ete charge avec au moins une entree.
; Rappelable a chaud : un changement de langue en cours de partie recharge tout
; (issue #1415). Une locale non jouable est ramenee au francais.
Func L10n_Init($sLocale = $L10N_DEFAULT_LOCALE)
    $sLocale = L10n_NormalizeLocale($sLocale)
    $g_sL10nLocale = $sLocale

    Local $mU[], $mR[], $mUf[], $mRf[], $mD[]
    $g_mL10nUi = $mU
    $g_mL10nRandom = $mR
    $g_mL10nUiFallback = $mUf
    $g_mL10nRandomFallback = $mRf
    $g_mL10nData = $mD

    Local $iUi = __L10n_LoadUi($sLocale, $g_mL10nUi)
    __L10n_LoadRandom($sLocale, $g_mL10nRandom)
    __L10n_LoadUi($sLocale, $g_mL10nData, "data.txt")

    If $sLocale <> $L10N_DEFAULT_LOCALE Then
        __L10n_LoadUi($L10N_DEFAULT_LOCALE, $g_mL10nUiFallback)
        __L10n_LoadRandom($L10N_DEFAULT_LOCALE, $g_mL10nRandomFallback)
    EndIf

    Return ($iUi > 0)
EndFunc

; Langues jouables, dans l'ordre du selecteur.
Func L10n_GetLocales()
    Return StringSplit($L10N_LOCALES, "|", 2)
EndFunc

; True si $sLocale est une langue jouable.
Func L10n_IsSupportedLocale($sLocale)
    Local $sClean = StringLower(StringStripWS(String($sLocale), 3))
    If $sClean = "" Then Return False
    Return StringInStr("|" & $L10N_LOCALES & "|", "|" & $sClean & "|") > 0
EndFunc

; Code de locale nettoye (minuscules), ou le francais si la langue n'est pas jouable.
Func L10n_NormalizeLocale($sLocale)
    Local $sClean = StringLower(StringStripWS(String($sLocale), 3))
    If L10n_IsSupportedLocale($sClean) Then Return $sClean
    Return $L10N_DEFAULT_LOCALE
EndFunc

; Locale jouable deduite d'un code de langue Windows ($sOsLang au format de
; @OSLang, ex. "040C"), ou "" si la langue du systeme n'est pas jouable. Seul
; l'octet de poids faible compte : c'est la langue, l'autre octet est le pays
; (fr-FR 040C, fr-BE 080C, en-GB 0809, es-MX 080A...).
Func L10n_LocaleFromOsLang($sOsLang = @OSLang)
    Local $sHex = StringRight(StringStripWS(String($sOsLang), 3), 2)
    If Not StringRegExp($sHex, "^[0-9A-Fa-f]{2}$") Then Return ""
    Switch Dec($sHex)
        Case 0x0C
            Return "fr"
        Case 0x09
            Return "en"
        Case 0x0A
            Return "es"
    EndSwitch
    Return ""
EndFunc

; Traductions des donnees de reference de la locale active : Map
; "table.id.colonne" -> texte (entrees non vides de data.txt).
Func L10n_GetDataMap()
    Return $g_mL10nData
EndFunc

; Retourne le texte UI pour $sKey, parametres ::x:: substitues depuis $mParams.
; Repli : locale active -> "fr" -> "[cle]" (visible en dev, jamais un plantage).
Func L10n_Get($sKey, $mParams = Default)
    Local $sText
    If MapExists($g_mL10nUi, $sKey) Then
        $sText = $g_mL10nUi[$sKey]
    ElseIf MapExists($g_mL10nUiFallback, $sKey) Then
        $sText = $g_mL10nUiFallback[$sKey]
    Else
        Return "[" & $sKey & "]"
    EndIf
    Return __L10n_Format($sText, $mParams)
EndFunc

; True si la cle existe (locale active ou repli).
Func L10n_Has($sKey)
    Return MapExists($g_mL10nUi, $sKey) Or MapExists($g_mL10nUiFallback, $sKey)
EndFunc

; Tire une entree aleatoire du groupe $sKey, expanse la grammaire %...% puis
; substitue les ::param::. Retourne "" si le groupe est inconnu.
Func L10n_Random($sKey, $mParams = Default)
    Local $sText = __L10n_Expand($sKey, 0)
    Return __L10n_Format($sText, $mParams)
EndFunc

; Tire une entree du groupe $sKey qui n'est pas deja dans $aUsed, puis l'y
; ajoute : le « while( usedReplicas.exists(r) ) r = man.tg.m_eddy(); » de
; l'original (iso/Eddy.hx, iso/Peggy.hx, issue #1344). Un groupe epuise rend, au
; bout de $L10N_RANDOM_DISTINCT_TRIES tirages, une ligne deja dite plutot que de
; boucler sans fin. Retourne "" si le groupe est inconnu.
Global Const $L10N_RANDOM_DISTINCT_TRIES = 50

Func L10n_RandomDistinct($sKey, ByRef $aUsed, $mParams = Default)
    Local $sLine = ""
    For $iTry = 1 To $L10N_RANDOM_DISTINCT_TRIES
        $sLine = L10n_Random($sKey, $mParams)
        If $sLine = "" Then Return ""
        Local $bUsed = False
        For $i = 0 To UBound($aUsed) - 1
            If $aUsed[$i] == $sLine Then
                $bUsed = True
                ExitLoop
            EndIf
        Next
        If Not $bUsed Then ExitLoop
    Next
    ReDim $aUsed[UBound($aUsed) + 1]
    $aUsed[UBound($aUsed) - 1] = $sLine
    Return $sLine
EndFunc

; True si le groupe de tirage $sKey existe (locale active ou repli). Pendant de
; L10n_Has pour random.txt.
Func L10n_HasRandom($sKey)
    Return MapExists($g_mL10nRandom, $sKey) Or MapExists($g_mL10nRandomFallback, $sKey)
EndFunc

; Code de la locale active ("fr", "en", ...).
Func L10n_Locale()
    Return $g_sL10nLocale
EndFunc

; Petit helper pour construire un Map de parametres en une ligne :
;   L10n_Get("T_What", __L10n_P("name", "Charlotte"))
Func __L10n_P($sKey, $vValue)
    Local $m[]
    $m[$sKey] = $vValue
    Return $m
EndFunc

; Marque de pluriel a passer dans le placeholder ::s:: d'un libelle compte :
;   MissionEnd_ConfiscatedPoints=+::point:: pt::s::
; Renvoie "s" au pluriel, "" sinon. Le francais laisse zero au singulier ;
; l'anglais et l'espagnol mettent au pluriel tout ce qui n'est pas un.
Func L10n_PluralMark($iCount)
    If $g_sL10nLocale = "en" Or $g_sL10nLocale = "es" Then
        Return (Int($iCount) <> 1 ? "s" : "")
    EndIf
    Return (Int($iCount) > 1 ? "s" : "")
EndFunc

; Nom precede de l'article defini de la locale active :
;   fr  "le shérif" / "l'architecte" (elision devant une voyelle)
;   en  "the sheriff"
;   es  "el sheriff"
Func L10n_WithDefiniteArticle($sNoun)
    $sNoun = String($sNoun)
    If $sNoun = "" Then Return ""
    Switch $g_sL10nLocale
        Case "en"
            Return "the " & $sNoun
        Case "es"
            Return "el " & $sNoun
    EndSwitch
    Local $sFirst = StringLower(StringLeft($sNoun, 1))
    If StringInStr("aeiouyàâäéèêëîïôöûü", $sFirst, 2) > 0 Then
        Return "l'" & $sNoun
    EndIf
    Return "le " & $sNoun
EndFunc

; --- Interne : formatage et grammaire ---------------------------------------

; Substitue les jetons ::cle:: par les valeurs de $mParams (Map). Sans params,
; renvoie le texte tel quel (les ::cle:: restantes sont laissees visibles).
Func __L10n_Format($sText, $mParams)
    If $mParams == Default Then Return $sText
    If Not IsMap($mParams) Then Return $sText
    Local $aKeys = MapKeys($mParams)
    For $i = 0 To UBound($aKeys) - 1
        $sText = StringReplace($sText, "::" & $aKeys[$i] & "::", $mParams[$aKeys[$i]])
    Next
    Return $sText
EndFunc

; Tire une entree du groupe $sKey et expanse recursivement les %sousgroupe%.
Func __L10n_Expand($sKey, $iDepth)
    If $iDepth > $L10N_MAX_EXPAND_DEPTH Then Return ""

    Local $aList = __L10n_RandomList($sKey)
    If Not IsArray($aList) Then Return ""
    Local $iN = UBound($aList)
    If $iN = 0 Then Return ""

    Local $sText = $aList[Random(0, $iN - 1, 1)]

    ; Expansion : remplace chaque %groupe% par un tirage de ce groupe.
    ; La garde de profondeur ($iDepth) protege des references circulaires ;
    ; un %groupe% inconnu s'expanse en "" et disparait donc de la boucle.
    Local $aMatch
    While 1
        $aMatch = StringRegExp($sText, "%(\w+)%", 1)
        If @error Then ExitLoop
        Local $sSub = $aMatch[0]
        Local $sRep = __L10n_Expand($sSub, $iDepth + 1)
        $sText = StringReplace($sText, "%" & $sSub & "%", $sRep, 1)
    WEnd

    Return $sText
EndFunc

; Retourne le tableau d'entrees du groupe $sKey (locale active puis repli), "" sinon.
Func __L10n_RandomList($sKey)
    If MapExists($g_mL10nRandom, $sKey) Then Return $g_mL10nRandom[$sKey]
    If MapExists($g_mL10nRandomFallback, $sKey) Then Return $g_mL10nRandomFallback[$sKey]
    Return ""
EndFunc

; --- Interne : chargement des fichiers ---------------------------------------

Func __L10n_Path($sLocale, $sFile)
    Return Game_ProjectPath("lang/" & $sLocale & "/" & $sFile)
EndFunc

; Parse un fichier cle=valeur (ui.txt, data.txt) dans $mOut. Une valeur vide
; est ignoree : c'est une traduction pas encore faite, la cle retombe sur le
; francais. Retourne le nb d'entrees, -1 si le fichier est absent.
Func __L10n_LoadUi($sLocale, ByRef $mOut, $sFile = "ui.txt")
    Local $sPath = __L10n_Path($sLocale, $sFile)
    If Not FileExists($sPath) Then Return -1

    Local $aLines = __L10n_ReadLines($sPath)
    Local $iCount = 0
    For $i = 0 To UBound($aLines) - 1
        Local $sLine = $aLines[$i]
        If $sLine = "" Then ContinueLoop
        If StringLeft($sLine, 1) = "#" Then ContinueLoop

        Local $iEq = StringInStr($sLine, "=", 0, 1) ; 1er '='
        If $iEq <= 1 Then ContinueLoop

        Local $sKey = StringStripWS(StringLeft($sLine, $iEq - 1), 3)
        If $sKey = "" Then ContinueLoop
        Local $sValue = StringMid($sLine, $iEq + 1)
        If $sValue = "" Then ContinueLoop
        $mOut[$sKey] = $sValue
        $iCount += 1
    Next
    Return $iCount
EndFunc

; Parse random.txt (groupes indentes) dans $mOut. Retourne le nb de groupes.
Func __L10n_LoadRandom($sLocale, ByRef $mOut)
    Local $sPath = __L10n_Path($sLocale, "random.txt")
    If Not FileExists($sPath) Then Return -1

    Local $aLines = __L10n_ReadLines($sPath)
    Local $sCurKey = ""
    Local $aCur[64]
    Local $iCur = 0
    Local $iGroups = 0

    For $i = 0 To UBound($aLines) - 1
        Local $sLine = $aLines[$i]
        If $sLine = "" Then ContinueLoop

        Local $sFirst = StringLeft($sLine, 1)
        If $sFirst = "#" Then ContinueLoop

        ; Un en-tete de groupe n'est pas indente et a la forme "nom:".
        If $sFirst <> @TAB And $sFirst <> " " Then
            Local $aHead = StringRegExp($sLine, "^(\w+):\s*$", 1)
            If Not @error Then
                If $sCurKey <> "" Then
                    ReDim $aCur[$iCur]
                    $mOut[$sCurKey] = $aCur
                    $iGroups += 1
                EndIf
                $sCurKey = $aHead[0]
                Local $aFresh[64]
                $aCur = $aFresh
                $iCur = 0
                ContinueLoop
            EndIf
        EndIf

        ; Sinon : entree du groupe courant (espaces de tete retires).
        If $sCurKey = "" Then ContinueLoop
        Local $sEntry = StringStripWS($sLine, 1)
        If $sEntry = "" Then ContinueLoop

        If $iCur >= UBound($aCur) Then ReDim $aCur[UBound($aCur) * 2]
        $aCur[$iCur] = $sEntry
        $iCur += 1
    Next

    If $sCurKey <> "" Then
        ReDim $aCur[$iCur]
        $mOut[$sCurKey] = $aCur
        $iGroups += 1
    EndIf
    Return $iGroups
EndFunc

; Lit un fichier texte et le decoupe en lignes (BOM et CR neutralises).
; FileRead auto-detecte l'encodage UTF-8 BOM des fichiers de langue.
Func __L10n_ReadLines($sPath)
    Local $sData = FileRead($sPath)
    If StringLeft($sData, 1) = Chr(0xFEFF) Then $sData = StringTrimLeft($sData, 1)
    $sData = StringReplace($sData, @CRLF, @LF)
    $sData = StringReplace($sData, @CR, @LF)
    Return StringSplit($sData, @LF, 2) ; 2 = sans element de comptage
EndFunc

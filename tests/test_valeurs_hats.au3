#include-once
#include "..\src\ValeursDb.au3"
#include "..\src\Localization.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests des "valeurs du passe" (popup des cadres de la chambre, issue #429) et
; des chapeaux debloques par grade (issue #444).
; Les deux lignes d'en-tete de la popup sont construites a la main (numerotation
; a rebours + article contracte) : c'est de la mise en forme de texte, invisible
; en test manuel jusqu'a ce qu'on tombe sur le bon cadre. Les chapeaux sont
; charges par reconstruction du nom de fichier depuis la colonne `chapeau` : une
; coquille laisse James tete nue sans aucune erreur.

; Nombre de feuilles de James coiffe manquantes (une par cle non vide, issue
; #1099 : assets/images/james/james_<cle>.png, cf. Hats_GetBodySheetPath), en
; forme ($sSuffix = "") ou fatigue ("_fatigue", issue #1153 : la tete nue
; james_fatigue.png comptee aussi).
Func _Test_CountMissingHatSheets($sSuffix = "")
    Local $aKeys[0]
    If _Test_ColumnValues("SELECT chapeau FROM valeurs WHERE chapeau <> '' ORDER BY id", $aKeys) < 0 Then
        Return -1
    EndIf

    Local $iMissing = 0
    If $sSuffix <> "" And Not FileExists(_Test_RepoPath("assets/images/james/james" & $sSuffix & ".png")) Then $iMissing += 1
    For $i = 0 To UBound($aKeys) - 1
        If Not FileExists(_Test_RepoPath("assets/images/james/james_" & $aKeys[$i] & $sSuffix & ".png")) Then $iMissing += 1
    Next
    Return $iMissing
EndFunc

; Dimensions (largeur x hauteur) d'un PNG, lues dans son en-tete IHDR.
Func _Test_PngSize($sPath)
    Local $hFile = FileOpen($sPath, 16)
    If $hFile = -1 Then Return ""
    Local $bHead = FileRead($hFile, 24)
    FileClose($hFile)
    If BinaryLen($bHead) < 24 Then Return ""
    Local $iW = 0, $iH = 0
    For $i = 17 To 20
        $iW = $iW * 256 + Int(BinaryMid($bHead, $i, 1))
        $iH = $iH * 256 + Int(BinaryMid($bHead, $i + 4, 1))
    Next
    Return $iW & "x" & $iH
EndFunc

; Nombre de feuilles coiffees (et fatiguees si $sSuffix = "_fatigue", tete nue
; comprise) dont la taille differe de james.png : le jeu les substitue a la
; feuille tete nue, disposition comprise.
Func _Test_CountMisfitHatSheets($sSuffix = "")
    Local $aKeys[0]
    If _Test_ColumnValues("SELECT chapeau FROM valeurs WHERE chapeau <> '' ORDER BY id", $aKeys) < 0 Then
        Return -1
    EndIf

    Local $sBare = _Test_PngSize(_Test_RepoPath("assets/images/james/james.png"))
    Local $iMisfit = 0
    If $sSuffix <> "" And _Test_PngSize(_Test_RepoPath("assets/images/james/james" & $sSuffix & ".png")) <> $sBare Then $iMisfit += 1
    For $i = 0 To UBound($aKeys) - 1
        If _Test_PngSize(_Test_RepoPath("assets/images/james/james_" & $aKeys[$i] & $sSuffix & ".png")) <> $sBare Then $iMisfit += 1
    Next
    Return $iMisfit
EndFunc

Func Test_ValeursHats()
    _Test_Section("Valeurs / chapeaux")
    _Test_OpenSharedSeededDb()
    L10n_Init("fr")

    _ok(Valeurs_LoadDefinitions(), "Valeurs_LoadDefinitions() sur la base seedee")
    _eq(UBound($g_aValeurDefs), 9, "9 valeurs chargees (8 + valeur de l'eternel, issue #1373)")

    ; --- Index par id : bornes ----------------------------------------------
    _ok(Valeurs_GetIndexById(1) >= 0, "GetIndexById(1) trouve la premiere valeur")
    _ok(Valeurs_GetIndexById($VALEUR_PRESENT_ID) >= 0, "GetIndexById(valeur du present) trouve")
    _eq(Valeurs_GetIndexById(0), -1, "GetIndexById(0) -> -1 (les ids demarrent a 1)")
    _eq(Valeurs_GetIndexById(99), -1, "GetIndexById(hors table) -> -1")
    _eq(Valeurs_GetFieldById(99, $VALEUR_DEF_NOM), "", "GetFieldById(id inconnu) -> ''")

    ; --- Article contracte du metier ----------------------------------------
    _eq(Valeurs_MetierWithArticle("capitaine"), "le capitaine", "consonne -> 'le '")
    _eq(Valeurs_MetierWithArticle("architecte"), "l'architecte", "voyelle -> l'apostrophe")
    _eq(Valeurs_MetierWithArticle("instituteur"), "l'instituteur", "voyelle i -> l'apostrophe")
    ; Voyelle accentuee : la liste de voyelles couvre les accents (ChrW pour ne
    ; pas dependre de l'encodage de ce fichier de test).
    Local $sAccent = ChrW(0xE9) & "picier"
    _eq(Valeurs_MetierWithArticle($sAccent), "l'" & $sAccent, "voyelle accentuee (e aigu) -> l'apostrophe")
    ; Initiale en majuscule : la comparaison est faite en minuscules.
    _eq(Valeurs_MetierWithArticle("Architecte"), "l'Architecte", "majuscule voyelle -> l'apostrophe")
    _eq(Valeurs_MetierWithArticle("Capitaine"), "le Capitaine", "majuscule consonne -> 'le '")
    ; Le 'y' est traite comme une voyelle par la liste.
    _eq(Valeurs_MetierWithArticle("yogi"), "l'yogi", "y traite comme une voyelle")
    ; Metier vide (valeur du present) : pas d'article fantome.
    _eq(Valeurs_MetierWithArticle(""), "", "metier vide -> ''")

    ; --- Ligne d'en-tete : numerotation a rebours ----------------------------
    ; Le tableau 1 est le plus ancien debloque, donc la "Septieme" valeur.
    _eq(Valeurs_BuildHeaderLine(1), L10n_Get("Valeur_HeaderPast", __L10n_P("ordinal", L10n_Get("Ordinal_Septieme"))), "en-tete du tableau 1 = Septieme valeur")
    _eq(Valeurs_BuildHeaderLine(4), L10n_Get("Valeur_HeaderPast", __L10n_P("ordinal", L10n_Get("Ordinal_Quatrieme"))), "en-tete du tableau 4 = Quatrieme valeur")
    _eq(Valeurs_BuildHeaderLine(7), L10n_Get("Valeur_HeaderPast", __L10n_P("ordinal", L10n_Get("Ordinal_Premiere"))), "en-tete du tableau 7 = Premiere valeur")
    _eq(Valeurs_BuildHeaderLine($VALEUR_PRESENT_ID), L10n_Get("Valeur_HeaderPresent"), "en-tete du tableau 8 = valeur du present")
    _eq(Valeurs_BuildHeaderLine(0), "", "en-tete hors bornes (0) -> ''")
    _eq(Valeurs_BuildHeaderLine($VALEUR_ETERNAL_ID), "Voici la valeur de l'éternel :", "en-tete du tableau 9 = valeur de l'eternel")
    _eq(Valeurs_BuildHeaderLine(10), "", "en-tete hors bornes (10) -> ''")
    ; Aucun placeholder residuel dans les 8 en-tetes.
    Local $iHeaderLeftover = 0
    For $iId = 1 To 8
        If StringInStr(Valeurs_BuildHeaderLine($iId), "::") > 0 Then $iHeaderLeftover += 1
    Next
    _eq($iHeaderLeftover, 0, "en-tetes : aucun ::param:: residuel")

    ; --- Ligne "Representee par ..." ----------------------------------------
    Local $sLine1 = Valeurs_BuildRepresenteeLine(1)
    _ok(StringInStr($sLine1, "::") = 0, "ligne representee : ::param:: substitue (" & $sLine1 & ")")
    _ok(StringInStr($sLine1, Valeurs_GetFieldById(1, $VALEUR_DEF_NOM)) > 0, "ligne representee : contient le nom du personnage")
    _ok(StringInStr($sLine1, Valeurs_GetFieldById(1, $VALEUR_DEF_METIER)) > 0, "ligne representee : contient le metier")
    _eq(Valeurs_BuildRepresenteeLine($VALEUR_PRESENT_ID), L10n_Get("Valeur_RepresenteePresent"), "ligne representee du present = texte dedie")
    ; Valeur de l'eternel (issue #1373) : texte de la popup.
    _eq(Valeurs_BuildRepresenteeLine($VALEUR_ETERNAL_ID), "Représenté par Séleste", "ligne representee de l'eternel")
    _eq(StringUpper(Valeurs_GetFieldById($VALEUR_ETERNAL_ID, $VALEUR_DEF_TITRE)), "L'AMOUR", "titre de l'eternel en majuscules")
    _eq(Valeurs_GetFieldById($VALEUR_ETERNAL_ID, $VALEUR_DEF_DESC), "Tu resteras à jamais gravée dans mon coeur <3", "description de l'eternel")
    _eq(Valeurs_GetFieldById($VALEUR_ETERNAL_ID, $VALEUR_DEF_CHAPEAU), "", "valeur de l'eternel : pas de chapeau")
    ; Les 7 valeurs du passe donnent toutes une ligne complete.
    Local $iLineIssues = 0
    For $iId = 1 To 7
        Local $sLine = Valeurs_BuildRepresenteeLine($iId)
        If $sLine = "" Or StringInStr($sLine, "::") > 0 Or StringInStr($sLine, "[") = 1 Then $iLineIssues += 1
    Next
    _eq($iLineIssues, 0, "les 7 valeurs du passe ont une ligne representee complete")

    ; --- Donnees de la table ------------------------------------------------
    _eq(_Test_Scalar("SELECT MIN(id) FROM valeurs"), 1, "valeurs : ids demarrent a 1")
    _eq(_Test_Scalar("SELECT MAX(id) FROM valeurs"), 9, "valeurs : ids vont jusqu'a 9")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM valeurs WHERE nom = '' OR titre = ''"), 0, "valeurs : nom et titre non vides")
    ; Seules la valeur du present (id 8) et celle de l'eternel (id 9) echappent au
    ; metier et a la description obligatoires.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM valeurs WHERE (metier = '' OR description = '') AND id NOT IN (" & $VALEUR_PRESENT_ID & ", " & $VALEUR_ETERNAL_ID & ")"), 0, "valeurs : metier et description remplis pour le passe")

    ; --- Chapeaux -----------------------------------------------------------
    ; Un chapeau par valeur (sauf l'eternel), tous distincts : la cle sert de nom
    ; de fichier.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM valeurs WHERE chapeau = '' AND id <> " & $VALEUR_ETERNAL_ID), 0, "chapeaux : cle renseignee pour les 8 valeurs d'ancetres")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT chapeau) FROM valeurs WHERE chapeau <> ''"), 8, "chapeaux : cles uniques")
    _eq(_Test_CountMissingHatSheets(), 0, "chapeaux : feuille de James coiffe presente pour chaque cle")
    _eq(_Test_CountMisfitHatSheets(), 0, "chapeaux : feuilles coiffees a la taille de james.png")
    ; James fatigue (issue #1153) : une feuille fatiguee tete nue et par chapeau.
    _eq(_Test_CountMissingHatSheets("_fatigue"), 0, "fatigue : feuille de James fatigue presente tete nue et pour chaque cle")
    _eq(_Test_CountMisfitHatSheets("_fatigue"), 0, "fatigue : feuilles fatiguees a la taille de james.png")

    ; --- Encart « Chapeaux » de Chez soi (issue #1267) ----------------------
    ; La case N affiche hats/hatN.png et se debloque avec le chapeau d'id N : les
    ; icones de l'original suivent l'ordre des grades, une permutation des cles
    ; ferait afficher le mauvais chapeau sans aucune erreur.
    Local $iMissingIcons = 0
    For $iSlot = 1 To 11
        If Not FileExists(_Test_RepoPath("assets/images/hats/hat" & $iSlot & ".png")) Then $iMissingIcons += 1
    Next
    _eq($iMissingIcons, 0, "encart chapeaux : 11 icones hats/hatN.png presentes")
    Local $aIconKeys[8] = ["cowboy", "tricorne", "templier", "centurion", "egyptien", "peruvien", "trex", "tizoc"]
    Local $iKeyMismatch = 0
    For $iId = 1 To 8
        If Valeurs_GetFieldById($iId, $VALEUR_DEF_CHAPEAU) <> $aIconKeys[$iId - 1] Then $iKeyMismatch += 1
    Next
    _eq($iKeyMismatch, 0, "encart chapeaux : chapeau d'id N = icone hatN (ordre de l'original)")
EndFunc

#include-once
#include "_assert.au3"

; Balayage des sources : filet contre les noms de fonctions passes en CHAINE
; (issue #980). AutoIt resout ces noms au runtime via Call() ; un nom errone
; retourne "" avec @error = 0xDEAD, sans qu'Au3Check ne dise rien -- en jeu,
; l'acteur traverserait la rue sans animation, ou un cache GDI+ ne serait
; jamais libere. Ce test fait remonter la coquille tout de suite.
;
; Trois verifications :
;   1. les hooks de cycle de vie des acteurs de rue existent bien ;
;   2. les disposers enregistres par Render_RegisterDisposer existent bien ;
;   3. chaque acteur de la table est configure exactement une fois par
;      StreetActor_EnsureConfigured (un oubli laisserait une vitesse nulle).
;
; Meme approche que test_l10n_usage.au3 : on lit les sources plutot que de
; charger le jeu, qui ne demarre pas sans fenetre ni GDI+.

; Concatene le contenu de tous les *.au3 d'un dossier, lignes de commentaire
; exclues (un commentaire peut citer un nom de fonction supprime depuis).
Func _Test_StreetReadSourceDir($sDir)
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

; src\ et ses sous-dossiers de modules (engine\, gfx\) : les disposers du
; moteur y sont definis, alors qu'ils sont enregistres depuis main.au3.
Func _Test_StreetReadAllSources()
    Local $sRoot = @ScriptDir & "\..\src\"
    Local $sAll = _Test_StreetReadSourceDir($sRoot)

    Local $hSearch = FileFindFirstFile($sRoot & "*")
    If $hSearch = -1 Then Return $sAll
    While 1
        Local $sName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        If Not @extended Then ContinueLoop ; fichier, pas un dossier
        $sAll &= _Test_StreetReadSourceDir($sRoot & $sName & "\")
    WEnd
    FileClose($hSearch)
    Return $sAll
EndFunc

; Ensemble des noms de fonctions definies dans les sources (cle = nom en
; minuscules, AutoIt etant insensible a la casse sur les noms de fonctions).
Func _Test_StreetCollectDefinedFuncs($sSource)
    Local $mFuncs[]
    Local $aMatches = StringRegExp($sSource, "(?im)^\s*Func\s+(\w+)", 3)
    If @error Then Return $mFuncs
    For $i = 0 To UBound($aMatches) - 1
        $mFuncs[StringLower($aMatches[$i])] = 1
    Next
    Return $mFuncs
EndFunc

; Liste (au plus 8) des noms de $aNames absents de $mFuncs.
Func _Test_StreetMissingFuncs($aNames, ByRef $mFuncs)
    Local $sMissing = ""
    Local $iMissing = 0
    For $i = 0 To UBound($aNames) - 1
        If MapExists($mFuncs, StringLower($aNames[$i])) Then ContinueLoop
        $iMissing += 1
        If $iMissing <= 8 Then
            $sMissing &= ($sMissing = "" ? "" : ", ") & $aNames[$i]
        EndIf
    Next
    If $iMissing > 8 Then $sMissing &= ", ... (" & $iMissing & " au total)"
    Return $sMissing
EndFunc

Func Test_StreetActors()
    _Test_Section("Acteurs de rue")

    Local $sSource = _Test_StreetReadAllSources()
    _ok($sSource <> "", "sources src\*.au3 lues")
    If $sSource = "" Then Return

    Local $mFuncs = _Test_StreetCollectDefinedFuncs($sSource)
    _ok(MapExists($mFuncs, "streetactor_updatelifecycle"), "StreetActor_UpdateLifecycle est definie")

    ; 1. Hooks de cycle de vie : 2e et 3e arguments de StreetActor_UpdateLifecycle,
    ; 2e argument de StreetActor_TriggerManualPass.
    Local $aHooks = StringRegExp($sSource, _
            'StreetActor_(?:UpdateLifecycle|TriggerManualPass)\s*\(\s*\$\w+\s*,\s*"([^"]*)"(?:\s*,\s*"([^"]*)")?', 3)
    If @error Then
        Local $aNone[0]
        $aHooks = $aNone
    EndIf
    _ok(UBound($aHooks) >= 10, "au moins 10 hooks d'acteurs de rue releves (obtenu " & UBound($aHooks) & ")")

    Local $sMissingHooks = _Test_StreetMissingFuncs($aHooks, $mFuncs)
    _eq($sMissingHooks, "", "tous les hooks de cycle de vie existent")

    ; 2. Disposers GDI+ : Render_RegisterDisposer("...") sur tout le depot. Les
    ; enregistrements par variable (StreetActor_GetLazySheet) sont couverts par
    ; les litteraux passes a leurs appelants, releves ci-dessous.
    Local $aDisposers = StringRegExp($sSource, 'Render_RegisterDisposer\s*\(\s*"([^"]+)"', 3)
    If @error Then
        Local $aNoneD[0]
        $aDisposers = $aNoneD
    EndIf
    _ok(UBound($aDisposers) > 0, "des disposers litteraux sont releves")
    _eq(_Test_StreetMissingFuncs($aDisposers, $mFuncs), "", "tous les disposers enregistres existent")

    Local $aLazyDisposers = StringRegExp($sSource, 'StreetActor_GetLazySheet\s*\([^,]+,[^,]+,\s*"([^"]+)"', 3)
    If @error Then
        Local $aNoneL[0]
        $aLazyDisposers = $aNoneL
    EndIf
    _ok(UBound($aLazyDisposers) >= 4, "les feuilles paresseuses des acteurs de rue sont relevees (obtenu " & UBound($aLazyDisposers) & ")")
    _eq(_Test_StreetMissingFuncs($aLazyDisposers, $mFuncs), "", "tous les disposers de feuilles paresseuses existent")

    ; 3. Couverture de la table : un StreetActor_Configure par acteur, et un
    ; appel de configuration par acteur dans StreetActor_EnsureConfigured.
    Local $aConfigured = StringRegExp($sSource, 'StreetActor_Configure\s*\(\s*\$(STREET_ACTOR_\w+)', 3)
    If @error Then
        Local $aNoneC[0]
        $aConfigured = $aNoneC
    EndIf

    Local $aExpected[5] = ["STREET_ACTOR_PASSANT_DOG", "STREET_ACTOR_SKATER", _
            "STREET_ACTOR_VOLEUR", "STREET_ACTOR_VIEUX", "STREET_ACTOR_MOTO"]
    For $i = 0 To UBound($aExpected) - 1
        Local $iSeen = 0
        For $j = 0 To UBound($aConfigured) - 1
            If $aConfigured[$j] = $aExpected[$i] Then $iSeen += 1
        Next
        _eq($iSeen, 1, "$" & $aExpected[$i] & " configure exactement une fois")
    Next

    Local $aEnsureCalls = StringRegExp($sSource, "(\w+_ConfigureStreetActor)\s*\(\s*\)", 3)
    If @error Then
        Local $aNoneE[0]
        $aEnsureCalls = $aNoneE
    EndIf
    ; Une definition + un appel depuis StreetActor_EnsureConfigured pour chacun
    ; des cinq acteurs : le motif attrape les deux, d'ou 10 occurrences.
    _eq(UBound($aEnsureCalls), 10, "les 5 configurations d'acteurs sont definies et appelees")
    _eq(_Test_StreetMissingFuncs($aEnsureCalls, $mFuncs), "", "toutes les configurations appelees existent")

    ; 4. Rearmement des cadences a l'entree en cours (issue #1021). Les X_Update
    ; des acteurs de rue ne tournent que dans la scene ecole, alors que leurs
    ; timers de spawn sont des horloges murales : sans ce rearmement, une cadence
    ; armee avant un passage en salle des profs / a la maison est echue pour les
    ; cinq acteurs a la fois au retour, qui surgissent dans la meme frame.
    _ok(MapExists($mFuncs, "streetactor_resetall"), "StreetActor_ResetAll est definie")

    Local $aArrival = StringRegExp($sSource, "(?is)Func\s+School_BeginCourseArrival\s*\(.*?EndFunc", 3)
    If @error Then
        Local $aNoneA[0]
        $aArrival = $aNoneA
    EndIf
    _eq(UBound($aArrival), 1, "School_BeginCourseArrival est definie une fois")
    If UBound($aArrival) = 1 Then
        _ok(StringInStr($aArrival[0], "StreetActor_ResetAll(") > 0, "l'entree en cours rearme les cadences des acteurs de rue")
        _ok(StringInStr($aArrival[0], "JamesScooter_Reset(") > 0, "l'entree en cours remet le scooter de James au repos")
        _ok(StringInStr($aArrival[0], "Bus_ResetForCourse(") > 0, "l'entree en cours arme toujours le passage de bus")
    EndIf

    ; La remise au repos hors ecole n'a plus sa place dans les automates : ils ne
    ; sont appeles que depuis le bloc Scene_IsSchool de Game_Update, la branche y
    ; etait donc morte et donnait l'illusion que le cas etait couvert.
    Local $aLifecycle = StringRegExp($sSource, "(?is)Func\s+StreetActor_UpdateLifecycle\s*\(.*?EndFunc", 3)
    If @error Then
        Local $aNoneU[0]
        $aLifecycle = $aNoneU
    EndIf
    _eq(UBound($aLifecycle), 1, "StreetActor_UpdateLifecycle est definie une fois")
    If UBound($aLifecycle) = 1 Then
        _eq(StringInStr($aLifecycle[0], "Scene_IsSchool"), 0, "l'automate d'acteur de rue ne teste plus la scene lui-meme")
    EndIf
EndFunc

; Echelle unique des vitesses (issue #992) : les acteurs qui glissent le long de
; l'axe isometrique avancent en unites k/ms, mais cette unite est INTERNE. Leur
; constante doit etre derivee de l'echelle en px monde/s par Speed_ToAxisK ; un
; k pose a la main rouvrirait la double configuration que l'US a supprimee, et
; personne ne le verrait passer (0.02 ressemble a une valeur legitime).
Func Test_SpeedScale()
    _Test_Section("Echelle unique des vitesses (#992)")

    Local $sSource = _Test_StreetReadAllSources()
    _ok($sSource <> "", "sources src\*.au3 lues")
    If $sSource = "" Then Return

    Local $aDecls = StringRegExp($sSource, 'Global Const \$\w*SPEED_K\s*=\s*([^\r\n;]+)', 3)
    If @error Then
        Local $aNone[0]
        $aDecls = $aNone
    EndIf

    ; Neuf acteurs d'axe a ce jour : passant + chien, skateboarder, voleur,
    ; vieux, moto, bus, scooter de James, livreur, prof de couloir ; le bus a
    ; deux vitesses, a l'arrivee et au depart (US #1166).
    _eq(UBound($aDecls), 10, "les 10 vitesses d'axe sont declarees")

    Local $sHardcoded = ""
    For $i = 0 To UBound($aDecls) - 1
        If StringInStr($aDecls[$i], "Speed_ToAxisK(") = 0 Then
            $sHardcoded &= (($sHardcoded = "") ? "" : ", ") & StringStripWS($aDecls[$i], 3)
        EndIf
    Next
    _eq($sHardcoded, "", "aucune vitesse d'axe n'est posee a la main")

    ; Le facteur de conversion est une propriete de l'axe (2,-1), pas un reglage :
    ; une unite k vaut sqrt(5) px monde. Si l'axe changeait, tout le decor de rue
    ; bougerait avec, donc cette constante ne doit pas deriver en douce.
    Local $aPxPerK = StringRegExp($sSource, 'Global Const \$AXIS_PX_PER_K\s*=\s*([\d.]+)', 3)
    If @error Then
        Local $aNoneK[0]
        $aPxPerK = $aNoneK
    EndIf
    _eq(UBound($aPxPerK), 1, "$AXIS_PX_PER_K est declaree une fois")
    If UBound($aPxPerK) = 1 Then
        _ok(Abs(Number($aPxPerK[0]) - Sqrt(5)) < 0.000001, "$AXIS_PX_PER_K vaut sqrt(5) (obtenu " & $aPxPerK[0] & ")")
    EndIf
EndFunc

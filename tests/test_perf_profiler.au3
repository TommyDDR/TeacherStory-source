#include-once
#include "..\src\PerfProfiler.au3"
#include "_assert.au3"

; Profiler de frame et ses pages (issue #1191).
;
;   1. LES TABLES. Une section = un rang dans l'Enum et une case dans trois
;      tables paralleles (libelle, page, « compte dans le reste »). Une case
;      oubliee ne plante pas : elle decale ou vide un libelle du titre.
;   2. LES PAGES. F4 les fait defiler sans remettre la mesure a zero ; chaque
;      page n'affiche que ses sections et tient dans le titre de la fenetre.
;   3. LE RESTE (« au »). C'est lui qui dit s'il manque une section : il doit
;      valoir le total decoupe moins ce que la page mesure, sans compter deux
;      fois une section imbriquee (st/cl/fg sont deja dans sc).
;   4. LE CABLAGE (lecture statique de src\). Une section ouverte et jamais
;      refermee garde son horloge armee et ne compte rien ; une section que plus
;      personne n'ouvre affiche un zero trompeur.

; Remet le profiler a l'arret, tout a zero.
Func _Test_PerfOff()
    While Perf_GetPage() <> $PERF_PAGE_OFF
        Perf_Toggle()
    WEnd
EndFunc

; Publie une fenetre d'une frame ou chaque section vaut $fDefault ms, sauf
; celles donnees dans $aOverrides ([section, ms]).
Func _Test_PerfPublish($fDefault, $aOverrides)
    For $i = 0 To $PERF_SECTION_MAX - 1
        $g_aPerfSectionAccumMs[$i] = $fDefault
    Next
    For $i = 0 To UBound($aOverrides) - 1
        $g_aPerfSectionAccumMs[$aOverrides[$i][0]] = $aOverrides[$i][1]
    Next
    $g_iPerfFrameCount = 1
    Perf_PublishWindow()
EndFunc

Func Test_PerfProfiler()
    _Test_Section("Profiler de frame (#1191)")

    ; --- 1. Les tables ------------------------------------------------------------
    _eq(UBound($g_aPerfSectionLabels) & "/" & UBound($g_aPerfSectionPage) & "/" & UBound($g_aPerfSectionCounted), _
            $PERF_SECTION_MAX & "/" & $PERF_SECTION_MAX & "/" & $PERF_SECTION_MAX, "trois tables de la taille de l'Enum")
    Local $bLabels = True, $bPages = True, $bUnique = True
    Local $aPerPage[$PERF_PAGE_COUNT]
    For $i = 0 To $PERF_SECTION_MAX - 1
        If $g_aPerfSectionLabels[$i] = "" Then $bLabels = False
        Local $iPage = $g_aPerfSectionPage[$i]
        If $iPage <= $PERF_PAGE_OFF Or $iPage >= $PERF_PAGE_COUNT Then
            $bPages = False
            ContinueLoop
        EndIf
        ; Deux sections de meme libelle sur une page seraient indiscernables.
        If StringInStr($aPerPage[$iPage], "|" & $g_aPerfSectionLabels[$i] & "|", 1) > 0 Then $bUnique = False
        $aPerPage[$iPage] &= "|" & $g_aPerfSectionLabels[$i] & "|"
    Next
    _ok($bLabels, "chaque section a un libelle")
    _ok($bPages, "chaque section est rangee dans une page")
    _ok($bUnique, "pas deux fois le meme libelle sur une page")
    ; Reperes : une case decalee dans une table ferait tomber ces egalites.
    _eq($g_aPerfSectionLabels[$PERF_SECTION_TOTAL], "tot", "repere : total")
    _eq($g_aPerfSectionLabels[$PERF_SECTION_UP_SOUND], "son", "repere : premiere section de la mise a jour")
    _eq($g_aPerfSectionLabels[$PERF_SECTION_UP_TURN], "tour", "repere : derniere section de la mise a jour")
    _eq($g_aPerfSectionLabels[$PERF_SECTION_SC_TABLES], "tab", "repere : groupes de tables")
    _eq($g_aPerfSectionLabels[$PERF_SECTION_RE_TITLE], "ttl", "repere : derniere section")
    _eq($g_aPerfSectionPage[$PERF_SECTION_TOTAL], $PERF_PAGE_GLOBAL, "repere : le total est sur la page globale")
    _eq($g_aPerfSectionPage[$PERF_SECTION_UP_SOUND], $PERF_PAGE_UPDATE, "repere : debut de la page mise a jour")
    _eq($g_aPerfSectionPage[$PERF_SECTION_UP_TURN], $PERF_PAGE_UPDATE, "repere : fin de la page mise a jour")
    _eq($g_aPerfSectionPage[$PERF_SECTION_SC_STATIC_BLIT], $PERF_PAGE_SCENE, "repere : debut de la page scene")
    _eq($g_aPerfSectionPage[$PERF_SECTION_SC_FG_STREET], $PERF_PAGE_SCENE, "repere : fin de la page scene")
    _eq($g_aPerfSectionPage[$PERF_SECTION_RE_LAYOUT], $PERF_PAGE_REST, "repere : debut de la page reste")
    ; Sections imbriquees ou total : hors du reste de la page globale.
    _ok(Not $g_aPerfSectionCounted[$PERF_SECTION_STATIC] And Not $g_aPerfSectionCounted[$PERF_SECTION_CLASSROOM] _
            And Not $g_aPerfSectionCounted[$PERF_SECTION_FOREGROUND] And Not $g_aPerfSectionCounted[$PERF_SECTION_NAV_PATH] _
            And Not $g_aPerfSectionCounted[$PERF_SECTION_TOTAL], "st, cl, fg, nav et tot ne comptent pas dans le reste global")
    _ok($g_aPerfSectionCounted[$PERF_SECTION_SC_TABLES] And Not $g_aPerfSectionCounted[$PERF_SECTION_SC_TABLE_BLIT], _
            "tbb, deja dans tab, ne compte pas dans le reste de la page scene")
    _eq($g_aPerfSectionLabels[$PERF_SECTION_SC_TABLE_BLIT], "tbb", "repere : blit des groupes de tables")
    _eq($g_aPerfSectionLabels[$PERF_SECTION_SC_ACTORS], "prs", "repere : personnages, apres tbb")
    _ok($g_aPerfSectionCounted[$PERF_SECTION_SCENE] And $g_aPerfSectionCounted[$PERF_SECTION_UPDATE] _
            And $g_aPerfSectionCounted[$PERF_SECTION_PRESENT], "les sections de premier niveau y comptent")

    ; --- 2. Les pages -------------------------------------------------------------
    _Test_PerfOff()
    _ok(Not Perf_IsEnabled(), "eteint au depart")
    _eq(Perf_GetSummary(), "", "eteint : pas de resume")
    _eq(Perf_GetFullSummary(), "", "eteint : pas de resume complet")
    Perf_Toggle()
    _ok(Perf_IsEnabled() And Perf_GetPage() = $PERF_PAGE_GLOBAL, "F4 : page globale d'abord")
    _eq(Perf_GetSummary(), "...", "avant la premiere fenetre : la page repond tout de suite")
    Perf_Toggle()
    _eq(Perf_GetPage(), $PERF_PAGE_UPDATE, "F4 : page mise a jour")
    _eq(Perf_GetSummary(), "up: ...", "avant la premiere fenetre : le nom de la page")
    Perf_Toggle()
    _eq(Perf_GetPage(), $PERF_PAGE_SCENE, "F4 : page scene")
    Perf_Toggle()
    _eq(Perf_GetPage(), $PERF_PAGE_REST, "F4 : page reste")
    Perf_Toggle()
    _ok(Not Perf_IsEnabled() And Perf_GetPage() = $PERF_PAGE_OFF, "F4 : eteint apres la derniere page")

    ; Mesure : une section ouverte puis refermee accumule, eteint elle ne fait rien.
    Perf_Begin($PERF_SECTION_INPUT)
    _eq($g_aPerfSectionTimer[$PERF_SECTION_INPUT], 0, "eteint : Perf_Begin n'arme rien")
    Perf_Toggle()
    Perf_Begin($PERF_SECTION_INPUT)
    _ok($g_aPerfSectionTimer[$PERF_SECTION_INPUT] <> 0, "allume : Perf_Begin arme l'horloge de la section")
    Perf_End($PERF_SECTION_INPUT)
    _ok($g_aPerfSectionTimer[$PERF_SECTION_INPUT] = 0 And $g_aPerfSectionAccumMs[$PERF_SECTION_INPUT] >= 0, _
            "Perf_End desarme l'horloge et accumule")
    Perf_End($PERF_SECTION_HUD)
    _eq($g_aPerfSectionAccumMs[$PERF_SECTION_HUD], 0, "Perf_End sans Perf_Begin : sans effet")

    ; --- 3. Resumes et reste ------------------------------------------------------
    ; Toutes les sections a 0.10 ms, sauf les totaux decoupes.
    Local $aOverrides[3][2] = [[$PERF_SECTION_TOTAL, 5], [$PERF_SECTION_UPDATE, 2], [$PERF_SECTION_SCENE, 1.5]]
    _Test_PerfPublish(0.1, $aOverrides)
    _eq(Perf_GetSummary(), "in0.10 up2.00 ui0.10 sc1.50 st0.10 cl0.10 fg0.10 hd0.10 ov0.10 bl0.10 gc0.10 nav0.10 pr0.10 tot5.00 au0.80", _
            "page globale : ses sections, puis le reste")
    ; Premier niveau : in, ui, hd, ov, bl, gc, pr (7 x 0.10) + up 2.00 + sc 1.50 = 4.20.
    _eq(Round(Perf_GetPageRemainderMs($PERF_PAGE_GLOBAL), 6), 0.8, "reste global : total moins le premier niveau, st/cl/fg/nav non recomptes")

    Perf_Toggle()
    _eq(Perf_GetSummary(), "up2.00: son0.10 gfx0.10 prf0.10 hud0.10 fx0.10 amb0.10 ska0.10 rue0.10 elv0.10 act0.10 tour0.10 au0.90", _
            "page mise a jour : total decoupe, sous-sections, reste -- sans remise a zero")
    Perf_Toggle()
    ; tbb est une part de tab : affichee, mais pas recomptee dans le reste.
    _eq(Perf_GetSummary(), "sc1.50: stb0.10 cor0.10 mur0.10 dec0.10 tri0.10 tab0.10 tbb0.10 prs0.10 efx0.10 fgb0.10 fgr0.10 au0.50", _
            "page scene")
    Perf_Toggle()
    _eq(Perf_GetSummary(), "au0.80: lay0.10 eff0.10 shd0.10 ban0.10 pop0.10 vol0.10 ttl0.10 au0.10", _
            "page reste : decoupe le reste de la page globale")

    Local $sFull = Perf_GetFullSummary()
    _ok(StringInStr($sFull, "tot5.00", 1) > 0 And StringInStr($sFull, " | up2.00: ", 1) > 0 _
            And StringInStr($sFull, " | sc1.50: ", 1) > 0 And StringInStr($sFull, " | au0.80: ", 1) > 0, _
            "resume complet : les quatre pages a la suite")

    ; Un reste negatif (horloges lues a quelques microsecondes d'ecart) s'affiche 0.
    Local $aTight[1][2] = [[$PERF_SECTION_UPDATE, 0.5]]
    _Test_PerfPublish(0.1, $aTight)
    _eq(Perf_GetPageRemainderMs($PERF_PAGE_UPDATE), 0, "reste borne a zero")

    ; Chaque page tient dans le titre, meme avec des valeurs a deux chiffres.
    Local $aNone[0][2]
    _Test_PerfPublish(10.25, $aNone)
    Local $iLongest = 0
    For $iPage = $PERF_PAGE_GLOBAL To $PERF_PAGE_COUNT - 1
        Local $iLen = StringLen(Perf_BuildPageSummary($iPage))
        If $iLen > $iLongest Then $iLongest = $iLen
    Next
    _ok($iLongest <= 150, "chaque page tient dans le titre de la fenetre (" & $iLongest & " caracteres au plus)")
    _Test_PerfOff()

    ; --- 4. Le cablage ------------------------------------------------------------
    ; Sources qui ouvrent des sections (tout src\, hors le profiler lui-meme).
    Local $sSources = ""
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\src\*.au3")
    If $hSearch <> -1 Then
        While True
            Local $sFile = FileFindNextFile($hSearch)
            If @error Then ExitLoop
            If $sFile = "PerfProfiler.au3" Then ContinueLoop
            Local $sText = FileRead(@ScriptDir & "\..\src\" & $sFile)
            If StringInStr($sText, "Perf_Begin(", 1) > 0 Or StringInStr($sText, "Perf_End(", 1) > 0 Then $sSources &= $sText & @LF
        WEnd
        FileClose($hSearch)
    EndIf
    _ok($sSources <> "", "les sources qui mesurent sont lisibles")

    ; Noms des sections, relus dans l'Enum du profiler.
    Local $sProfiler = FileRead(@ScriptDir & "\..\src\PerfProfiler.au3")
    Local $aNames = StringRegExp($sProfiler, "(?m)^\s+\$(PERF_SECTION_\w+)(?: = 0)?, _", 3)
    _ok(IsArray($aNames) And UBound($aNames) = $PERF_SECTION_MAX, "l'Enum des sections est lisible")
    If Not IsArray($aNames) Then Return

    Local $sUnbalanced = "", $sUnused = ""
    For $i = 0 To UBound($aNames) - 1
        ; Le total n'est pas une section ouverte : Perf_OnFrameEnd le releve seul.
        If $aNames[$i] = "PERF_SECTION_TOTAL" Then ContinueLoop
        StringReplace($sSources, "Perf_Begin($" & $aNames[$i] & ")", "", 0, 1)
        Local $iBegin = @extended
        StringReplace($sSources, "Perf_End($" & $aNames[$i] & ")", "", 0, 1)
        Local $iEnd = @extended
        If $iBegin <> $iEnd Then $sUnbalanced &= " " & $aNames[$i] & "(" & $iBegin & "/" & $iEnd & ")"
        If $iBegin = 0 Then $sUnused &= " " & $aNames[$i]
    Next
    _eq($sUnbalanced, "", "chaque section ouverte est refermee autant de fois")
    _eq($sUnused, "", "chaque section est mesuree quelque part")
EndFunc

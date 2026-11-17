#include-once

; Profiler de frame leger (issue #225).
; F4 en jeu : accumule le temps passe dans chaque section de la boucle puis
; publie une moyenne par frame toutes les secondes, affichee dans le titre de la
; fenetre a cote des FPS. Profiler eteint, chaque appel Perf_* retourne
; immediatement (cout quasi nul).
;
; PAGES (issue #1191). Le titre de la fenetre est trop court pour porter toutes
; les sections : F4 fait defiler eteint -> global -> mise a jour -> scene ->
; reste -> eteint. Toutes les sections sont mesurees quelle que soit la page
; affichee ; changer de page ne remet pas la mesure a zero.
;
;   GLOBAL       "in0.12 up0.08 ui0.05 sc2.31 st0.84 cl1.22 fg0.18 ... tot3.10 au0.40"
;     st/cl/fg sont des sous-parties de sc ; tot est le temps de travail total de
;     la frame (hors sleep de Game_SyncFrame) ; au (autre) est ce que tot compte
;     et qu'aucune section de premier niveau ne mesure.
;     gc = composition de la couche du moteur de particules (Gfx_Composite), qui
;     ne coute quelque chose que moteur non idle (issue #946).
;     nav = recherches de chemin A* dans la grille de la classe (US #1160) : une
;     par deplacement lance, jamais par frame.
;   MISE A JOUR  "up1.03: son.. gfx.. prf.. hud.. fx.. amb.. ska.. rue.. elv.. act.. tour.. au.."
;     decoupe de Game_Update, dans l'ordre de ses appels.
;   SCENE        "sc3.19: stb.. cor.. mur.. dec.. tri.. tab.. tbb.. prs.. efx.. fgb.. fgr.. au.."
;     decoupe de Render_DrawScene : st = stb + cor + mur + dec, cl = tri + tab +
;     prs + efx, fg = fgb + fgr (+ mur dans les salles 2 et 3). tbb est la part
;     de tab passee dans le seul blit des groupes de tables (issue #1193) : le
;     reste de tab est leur logique de fraicheur.
;   RESTE        "au0.87: lay.. eff.. shd.. ban.. pop.. vol.. ttl.. au.."
;     decoupe du « au » de la page globale : ce qui tourne entre les sections.
;
; Dans les pages de detail, le premier nombre est le total decoupe et le « au »
; final ce qui en reste hors des sous-sections.
;
; AJOUTER UNE SECTION : une ligne dans l'Enum ET une case, au meme rang, dans
; chacune des trois tables ci-dessous (tests\test_perf_profiler.au3 verifie
; qu'elles restent alignees). Les sous-sections se gardent EN LIGNE,
;     If $g_bPerfEnabled Then Perf_Begin($PERF_SECTION_X)
; pour ne pas payer un appel de fonction par section profiler eteint.

Global Enum _
        $PERF_PAGE_OFF = 0, _
        $PERF_PAGE_GLOBAL, _
        $PERF_PAGE_UPDATE, _
        $PERF_PAGE_SCENE, _
        $PERF_PAGE_REST, _
        $PERF_PAGE_COUNT

Global Enum _
        $PERF_SECTION_INPUT = 0, _
        $PERF_SECTION_UPDATE, _
        $PERF_SECTION_OUTUI, _
        $PERF_SECTION_SCENE, _
        $PERF_SECTION_STATIC, _
        $PERF_SECTION_CLASSROOM, _
        $PERF_SECTION_FOREGROUND, _
        $PERF_SECTION_HUD, _
        $PERF_SECTION_OVERLAYS, _
        $PERF_SECTION_VIEW_BLIT, _
        $PERF_SECTION_GFX_COMPOSITE, _
        $PERF_SECTION_NAV_PATH, _
        $PERF_SECTION_PRESENT, _
        $PERF_SECTION_TOTAL, _
        $PERF_SECTION_UP_SOUND, _
        $PERF_SECTION_UP_GFX, _
        $PERF_SECTION_UP_TEACHER, _
        $PERF_SECTION_UP_HUD, _
        $PERF_SECTION_UP_FX, _
        $PERF_SECTION_UP_AMBIENCE, _
        $PERF_SECTION_UP_SKILL_ANIM, _
        $PERF_SECTION_UP_STREET, _
        $PERF_SECTION_UP_STUDENTS, _
        $PERF_SECTION_UP_ACTORS, _
        $PERF_SECTION_UP_TURN, _
        $PERF_SECTION_SC_STATIC_BLIT, _
        $PERF_SECTION_SC_CORRIDOR, _
        $PERF_SECTION_SC_MASKED_WALL, _
        $PERF_SECTION_SC_LIVE_DECOR, _
        $PERF_SECTION_SC_SORT, _
        $PERF_SECTION_SC_TABLES, _
        $PERF_SECTION_SC_TABLE_BLIT, _
        $PERF_SECTION_SC_ACTORS, _
        $PERF_SECTION_SC_CLASS_FX, _
        $PERF_SECTION_SC_FG_BLIT, _
        $PERF_SECTION_SC_FG_STREET, _
        $PERF_SECTION_RE_LAYOUT, _
        $PERF_SECTION_RE_CLEAR, _
        $PERF_SECTION_RE_UNDER_HUD, _
        $PERF_SECTION_RE_BANNERS, _
        $PERF_SECTION_RE_POPUPS, _
        $PERF_SECTION_RE_VOLUME, _
        $PERF_SECTION_RE_TITLE, _
        $PERF_SECTION_MAX

; Libelles courts pour tenir dans le titre de la fenetre.
Global $g_aPerfSectionLabels[$PERF_SECTION_MAX] = [ _
        "in", "up", "ui", "sc", "st", "cl", "fg", "hd", "ov", "bl", "gc", "nav", "pr", "tot", _
        "son", "gfx", "prf", "hud", "fx", "amb", "ska", "rue", "elv", "act", "tour", _
        "stb", "cor", "mur", "dec", "tri", "tab", "tbb", "prs", "efx", "fgb", "fgr", _
        "lay", "eff", "shd", "ban", "pop", "vol", "ttl"]

; Page qui affiche chaque section.
Global $g_aPerfSectionPage[$PERF_SECTION_MAX] = [ _
        $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, _
        $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, _
        $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, $PERF_PAGE_GLOBAL, _
        $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, _
        $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, $PERF_PAGE_UPDATE, _
        $PERF_PAGE_UPDATE, _
        $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, _
        $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, $PERF_PAGE_SCENE, _
        $PERF_PAGE_SCENE, _
        $PERF_PAGE_REST, $PERF_PAGE_REST, $PERF_PAGE_REST, $PERF_PAGE_REST, $PERF_PAGE_REST, _
        $PERF_PAGE_REST, $PERF_PAGE_REST]

; La section compte-t-elle dans le « au » de sa page ? Sur la page globale,
; seulement les sections de PREMIER NIVEAU : st/cl/fg sont deja dans sc, nav est
; deja dans in ou up, et tot est le total lui-meme. Sur les pages de detail,
; toutes sauf tbb, le blit des groupes de tables, deja compte dans tab.
Global $g_aPerfSectionCounted[$PERF_SECTION_MAX] = [ _
        True, True, True, True, False, False, False, True, True, True, True, False, True, False, _
        True, True, True, True, True, True, True, True, True, True, True, _
        True, True, True, True, True, True, False, True, True, True, True, _
        True, True, True, True, True, True, True]

Global $g_bPerfEnabled = False
Global $g_iPerfPage = $PERF_PAGE_OFF
Global $g_aPerfSectionTimer[$PERF_SECTION_MAX]
Global $g_aPerfSectionAccumMs[$PERF_SECTION_MAX]
; Moyenne par frame de la derniere fenetre publiee : c'est elle que lisent les
; pages, d'ou le changement de page sans remise a zero.
Global $g_aPerfSectionAvgMs[$PERF_SECTION_MAX]
Global $g_bPerfHasWindow = False
Global $g_iPerfFrameCount = 0
Global $g_hPerfWindowTimer = 0
Global $g_sPerfSummary = ""

; F4 : page suivante. La mesure demarre a la premiere page et s'arrete apres la
; derniere ; entre deux pages elle continue.
Func Perf_Toggle()
    $g_iPerfPage = Mod($g_iPerfPage + 1, $PERF_PAGE_COUNT)
    Local $bWasEnabled = $g_bPerfEnabled
    $g_bPerfEnabled = ($g_iPerfPage <> $PERF_PAGE_OFF)
    If $g_bPerfEnabled And Not $bWasEnabled Then
        Perf_Reset()
    EndIf
    $g_sPerfSummary = Perf_BuildPageSummary($g_iPerfPage)
EndFunc

Func Perf_IsEnabled()
    Return $g_bPerfEnabled
EndFunc

Func Perf_GetPage()
    Return $g_iPerfPage
EndFunc

Func Perf_Reset()
    For $i = 0 To $PERF_SECTION_MAX - 1
        $g_aPerfSectionTimer[$i] = 0
        $g_aPerfSectionAccumMs[$i] = 0
        $g_aPerfSectionAvgMs[$i] = 0
    Next
    $g_bPerfHasWindow = False
    $g_iPerfFrameCount = 0
    $g_hPerfWindowTimer = TimerInit()
    $g_sPerfSummary = Perf_BuildPageSummary($g_iPerfPage)
EndFunc

; Une section peut etre ouverte et refermee plusieurs fois par frame (une fois
; par table, par exemple) : ses durees s'additionnent.
Func Perf_Begin($iSection)
    If Not $g_bPerfEnabled Then
        Return
    EndIf
    $g_aPerfSectionTimer[$iSection] = TimerInit()
EndFunc

Func Perf_End($iSection)
    If Not $g_bPerfEnabled Then
        Return
    EndIf
    If $g_aPerfSectionTimer[$iSection] = 0 Then
        Return
    EndIf
    $g_aPerfSectionAccumMs[$iSection] += TimerDiff($g_aPerfSectionTimer[$iSection])
    $g_aPerfSectionTimer[$iSection] = 0
EndFunc

; A appeler une fois par frame, apres le rendu et avant le sleep de
; synchronisation : comptabilise le temps de travail total et publie le
; resume une fois par seconde.
Func Perf_OnFrameEnd($hFrameTimer)
    If Not $g_bPerfEnabled Then
        Return
    EndIf

    $g_aPerfSectionAccumMs[$PERF_SECTION_TOTAL] += TimerDiff($hFrameTimer)
    $g_iPerfFrameCount += 1

    If TimerDiff($g_hPerfWindowTimer) < 1000 Then
        Return
    EndIf

    Perf_PublishWindow()
    $g_hPerfWindowTimer = TimerInit()
EndFunc

; Cloture la fenetre de mesure : moyennes par frame, puis resume de la page
; affichee. Separee de Perf_OnFrameEnd pour etre testable sans horloge.
Func Perf_PublishWindow()
    If $g_iPerfFrameCount < 1 Then
        Return
    EndIf
    For $i = 0 To $PERF_SECTION_MAX - 1
        $g_aPerfSectionAvgMs[$i] = $g_aPerfSectionAccumMs[$i] / $g_iPerfFrameCount
        $g_aPerfSectionAccumMs[$i] = 0
    Next
    $g_iPerfFrameCount = 0
    $g_bPerfHasWindow = True
    $g_sPerfSummary = Perf_BuildPageSummary($g_iPerfPage)
EndFunc

; Somme des sections d'une page qui comptent dans son « au ».
Func Perf_GetPageCountedMs($iPage)
    Local $fSum = 0
    For $i = 0 To $PERF_SECTION_MAX - 1
        If $g_aPerfSectionPage[$i] = $iPage And $g_aPerfSectionCounted[$i] Then
            $fSum += $g_aPerfSectionAvgMs[$i]
        EndIf
    Next
    Return $fSum
EndFunc

; Temps que decoupe une page : le total de la frame pour la page globale, la
; section mere pour une page de detail, le « au » global pour la page reste.
Func Perf_GetPageParentMs($iPage)
    Switch $iPage
        Case $PERF_PAGE_GLOBAL
            Return $g_aPerfSectionAvgMs[$PERF_SECTION_TOTAL]
        Case $PERF_PAGE_UPDATE
            Return $g_aPerfSectionAvgMs[$PERF_SECTION_UPDATE]
        Case $PERF_PAGE_SCENE
            Return $g_aPerfSectionAvgMs[$PERF_SECTION_SCENE]
        Case $PERF_PAGE_REST
            Return Perf_GetPageRemainderMs($PERF_PAGE_GLOBAL)
    EndSwitch
    Return 0
EndFunc

; Le « au » d'une page : ce que son total compte et qu'aucune de ses sections
; ne mesure. Borne a zero : deux horloges lues a quelques microsecondes d'ecart
; peuvent donner un reste tres legerement negatif.
Func Perf_GetPageRemainderMs($iPage)
    Local $fRemainder = Perf_GetPageParentMs($iPage) - Perf_GetPageCountedMs($iPage)
    If $fRemainder < 0 Then
        Return 0
    EndIf
    Return $fRemainder
EndFunc

Func Perf_GetPagePrefix($iPage)
    Switch $iPage
        Case $PERF_PAGE_UPDATE
            Return "up"
        Case $PERF_PAGE_SCENE
            Return "sc"
        Case $PERF_PAGE_REST
            Return "au"
    EndSwitch
    Return ""
EndFunc

; Resume d'une page, depuis les moyennes de la derniere fenetre publiee. Avant
; la premiere fenetre, le seul nom de la page : F4 repond tout de suite.
Func Perf_BuildPageSummary($iPage)
    If $iPage <= $PERF_PAGE_OFF Or $iPage >= $PERF_PAGE_COUNT Then
        Return ""
    EndIf
    Local $sPrefix = Perf_GetPagePrefix($iPage)
    If Not $g_bPerfHasWindow Then
        Return ($sPrefix = "" ? "..." : $sPrefix & ": ...")
    EndIf

    Local $sSummary = ""
    If $sPrefix <> "" Then
        $sSummary = $sPrefix & StringFormat("%.2f", Perf_GetPageParentMs($iPage)) & ":"
    EndIf
    For $i = 0 To $PERF_SECTION_MAX - 1
        If $g_aPerfSectionPage[$i] <> $iPage Then
            ContinueLoop
        EndIf
        If $sSummary <> "" Then
            $sSummary &= " "
        EndIf
        $sSummary &= $g_aPerfSectionLabels[$i] & StringFormat("%.2f", $g_aPerfSectionAvgMs[$i])
    Next
    Return $sSummary & " au" & StringFormat("%.2f", Perf_GetPageRemainderMs($iPage))
EndFunc

; Page affichee (titre de la fenetre).
Func Perf_GetSummary()
    If Not $g_bPerfEnabled Then
        Return ""
    EndIf
    Return $g_sPerfSummary
EndFunc

; Toutes les pages a la suite (journal du harnais PerfAutopilot).
Func Perf_GetFullSummary()
    If Not $g_bPerfEnabled Then
        Return ""
    EndIf
    Local $sSummary = ""
    For $iPage = $PERF_PAGE_GLOBAL To $PERF_PAGE_COUNT - 1
        If $sSummary <> "" Then
            $sSummary &= " | "
        EndIf
        $sSummary &= Perf_BuildPageSummary($iPage)
    Next
    Return $sSummary
EndFunc

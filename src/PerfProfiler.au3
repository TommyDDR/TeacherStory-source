; Profiler de frame leger (issue #225).
; Toggle via F4 en jeu : accumule le temps passe dans chaque section de la
; boucle puis publie une moyenne par frame toutes les secondes, affichee dans
; le titre de la fenetre a cote des FPS. Quand le profiler est desactive,
; chaque appel Perf_* retourne immediatement (cout quasi nul).
;
; Lecture du resume : "in0.12 up0.08 ui0.05 sc2.31 st0.84 cl1.22 fg0.18 ...".
; Les sections st/cl/fg sont des sous-parties de sc, et tot est le temps de
; travail total de la frame (hors sleep de Game_SyncFrame).
; gc = composition de la couche du moteur de particules (Gfx_Composite), qui ne
; coute quelque chose que moteur non idle (issue #946).
; nav = recherches de chemin A* dans la grille de la classe (US #1160) : une par
; deplacement lance, jamais par frame.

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
        $PERF_SECTION_MAX

; Libelles courts pour tenir dans le titre de la fenetre.
Global $g_aPerfSectionLabels[$PERF_SECTION_MAX] = ["in", "up", "ui", "sc", "st", "cl", "fg", "hd", "ov", "bl", "gc", "nav", "pr", "tot"]

Global $g_bPerfEnabled = False
Global $g_aPerfSectionTimer[$PERF_SECTION_MAX]
Global $g_aPerfSectionAccumMs[$PERF_SECTION_MAX]
Global $g_iPerfFrameCount = 0
Global $g_hPerfWindowTimer = 0
Global $g_sPerfSummary = ""

Func Perf_Toggle()
    $g_bPerfEnabled = Not $g_bPerfEnabled
    Perf_Reset()
EndFunc

Func Perf_IsEnabled()
    Return $g_bPerfEnabled
EndFunc

Func Perf_Reset()
    For $i = 0 To $PERF_SECTION_MAX - 1
        $g_aPerfSectionTimer[$i] = 0
        $g_aPerfSectionAccumMs[$i] = 0
    Next
    $g_iPerfFrameCount = 0
    $g_hPerfWindowTimer = TimerInit()
    $g_sPerfSummary = ""
EndFunc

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

    Local $sSummary = ""
    For $i = 0 To $PERF_SECTION_MAX - 1
        If $i > 0 Then
            $sSummary &= " "
        EndIf
        $sSummary &= $g_aPerfSectionLabels[$i] & StringFormat("%.2f", $g_aPerfSectionAccumMs[$i] / $g_iPerfFrameCount)
        $g_aPerfSectionAccumMs[$i] = 0
    Next

    $g_sPerfSummary = $sSummary
    $g_iPerfFrameCount = 0
    $g_hPerfWindowTimer = TimerInit()
EndFunc

Func Perf_GetSummary()
    If Not $g_bPerfEnabled Then
        Return ""
    EndIf
    Return $g_sPerfSummary
EndFunc

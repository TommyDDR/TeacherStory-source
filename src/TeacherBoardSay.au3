#include-once

; ============================================================================
; TeacherBoardSay.au3 - James parle tout seul au tableau (issue #1179)
; ----------------------------------------------------------------------------
; Teacher.initAmbiantSaying de l'original : tant que James attend au tableau
; que le joueur agisse, il debite une phrase de cours tiree selon la matiere
; (m_maths, m_science, m_history), jamais deux fois la meme d'affilee. Premiere
; phrase 70 a 114 images apres le debut du tour, puis une toutes les 9 a 14 s.
; L'envoi d'une action coupe la parole (stopAmbiantSaying) : ici, des que James
; n'est plus au repos au tableau, le compte repart du delai de la premiere.
; La bulle est celle d'Iso.ambiant : 900 ms + 40 ms par caractere.
; ============================================================================

Global Const $BOARDSAY_FRAME_MS = 1000 / 30
Global Const $BOARDSAY_FIRST_MIN_FRAMES = 70
Global Const $BOARDSAY_FIRST_RANDOM_FRAMES = 45
Global Const $BOARDSAY_NEXT_MIN_S = 9
Global Const $BOARDSAY_NEXT_MAX_S = 14
Global Const $BOARDSAY_BUBBLE_BASE_MS = 900
Global Const $BOARDSAY_BUBBLE_MS_PER_CHAR = 40
Global Const $BOARDSAY_TRIES = 10

Global $g_bBoardSayArmed = False
Global $g_fBoardSayLeftMs = 0
Global $g_sBoardSayLast = ""

; Delai avant la premiere phrase d'un tour : 70 + random(45) images.
Func TeacherBoardSay_FirstDelayMs()
    Return ($BOARDSAY_FIRST_MIN_FRAMES + Random(0, $BOARDSAY_FIRST_RANDOM_FRAMES - 1, 1)) * $BOARDSAY_FRAME_MS
EndFunc

; Delai entre deux phrases : 30 x irnd(9, 14) images, soit 9 a 14 s.
Func TeacherBoardSay_NextDelayMs()
    Return Random($BOARDSAY_NEXT_MIN_S, $BOARDSAY_NEXT_MAX_S, 1) * 1000
EndFunc

; Groupe de random.txt de la matiere du cours.
Func TeacherBoardSay_GroupForCourse($iCourseType)
    Switch Int($iCourseType)
        Case $COURSE_TYPE_MATHS
            Return "m_maths"
        Case $COURSE_TYPE_SCIENCES
            Return "m_science"
    EndSwitch
    Return "m_history"
EndFunc

; James attend au tableau que le joueur agisse.
Func TeacherBoardSay_IsIdleAtBoard()
    If Not Scene_IsSchool() Then Return False
    If Not Teacher_IsAtSchoolBackboard() Then Return False
    If TeacherCutscene_IsActive() Or Game_IsMusicBlocked() Then Return False
    If Hud_AreInteractionsLocked() Then Return False
    Return True
EndFunc

; Chaque image (Game_Update).
Func TeacherBoardSay_Update()
    If Not TeacherBoardSay_IsIdleAtBoard() Then
        $g_bBoardSayArmed = False
        Return
    EndIf
    If Not $g_bBoardSayArmed Then
        $g_bBoardSayArmed = True
        $g_fBoardSayLeftMs = TeacherBoardSay_FirstDelayMs()
    EndIf
    $g_fBoardSayLeftMs -= $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fBoardSayLeftMs > 0 Then Return
    ; James parle deja (autre replique) : la phrase attend qu'il se taise.
    If TeacherCutscene_IsSaying() Then Return

    $g_fBoardSayLeftMs = TeacherBoardSay_NextDelayMs()
    Local $sGroup = TeacherBoardSay_GroupForCourse($g_tMission[$MISSION_COURSE_TYPE])
    Local $sLine = ""
    For $i = 1 To $BOARDSAY_TRIES
        $sLine = L10n_Random($sGroup)
        If $sLine <> $g_sBoardSayLast Then ExitLoop
    Next
    If $sLine = "" Then Return
    $g_sBoardSayLast = $sLine
    ; Iso.ambiant(str) : left = true par defaut, la bulle a gauche de James.
    TeacherCutscene_ShowSayBubble($sLine, $BOARDSAY_BUBBLE_BASE_MS + StringLen($sLine) * $BOARDSAY_BUBBLE_MS_PER_CHAR, False, True)
EndFunc

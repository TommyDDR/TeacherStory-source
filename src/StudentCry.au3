#include-once

; ============================================================================
; Eleve qui pleure en continu (issue #1485) : le cd "forceCry" de l'original
; ----------------------------------------------------------------------------
; Exclusion le pose a la fin de son action (Manager.hx l. 7532). L'eleve pleure
; alors assis, pendant son petit saut et en marchant jusqu'a la porte
; (iso/Student.hx l. 931) :
;
;     if( fl_visible && cd.has("forceCry") ) {
;         skin.eyes.setFrame(1);
;         skin.mouth.setFrame(8);
;         if( !cd.hasSet("cry", 4) )
;             man.fx.cry(this, 3);
;     }
;
; Le visage est reecrit a chaque image, apres tout le reste : il passe devant les
; etats et les expressions. Les larmes s'arretent avec le cd (90 images) ; le visage,
; lui, reste sur les dernieres images posees, aucun resetPose ne le relevant avant
; la porte.
; ============================================================================

; Ligne de l'eleve dans $g_aStudentCry (main.au3), -1 s'il ne pleure pas.
Func StudentCry_Find($iStudent)
    For $i = 0 To UBound($g_aStudentCry) - 1
        If Int($g_aStudentCry[$i][$STUDENT_CRY_STUDENT]) = Int($iStudent) Then Return $i
    Next
    Return -1
EndFunc

; s.cd.set("forceCry", 90).
Func StudentCry_Force($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    Local $iRow = StudentCry_Find($iStudent)
    If $iRow < 0 Then
        $iRow = UBound($g_aStudentCry)
        ReDim $g_aStudentCry[$iRow + 1][$STUDENT_CRY_COLS]
        $g_aStudentCry[$iRow][$STUDENT_CRY_STUDENT] = Int($iStudent)
    EndIf
    $g_aStudentCry[$iRow][$STUDENT_CRY_MS] = 0
EndFunc

; L'eleve est sorti de la classe : plus de pleurs, visage rendu.
Func StudentCry_Stop($iStudent)
    Local $iRow = StudentCry_Find($iStudent)
    If $iRow < 0 Then Return
    Local $iLast = UBound($g_aStudentCry) - 1
    For $c = 0 To $STUDENT_CRY_COLS - 1
        $g_aStudentCry[$iRow][$c] = $g_aStudentCry[$iLast][$c]
    Next
    ReDim $g_aStudentCry[$iLast][$STUDENT_CRY_COLS]
EndFunc

Func StudentCry_Reset()
    ReDim $g_aStudentCry[0][$STUDENT_CRY_COLS]
EndFunc

; L'eleve a-t-il le visage des pleurs ? Lu par eleve et par frame, derriere un test
; de $g_aStudentCry vide.
Func StudentCry_IsFaceHeld($iStudent)
    Return (StudentCry_Find($iStudent) >= 0)
EndFunc

; Passe par frame de la scene ecole, une fois les eleves deplaces.
Func StudentCry_Update($fDeltaMs)
    If UBound($g_aStudentCry) = 0 Then Return
    For $i = 0 To UBound($g_aStudentCry) - 1
        Local $fFromMs = Number($g_aStudentCry[$i][$STUDENT_CRY_MS])
        Local $fToMs = $fFromMs + $fDeltaMs
        $g_aStudentCry[$i][$STUDENT_CRY_MS] = $fToMs
        Local $iStudent = Int($g_aStudentCry[$i][$STUDENT_CRY_STUDENT])
        If Not StudentWalk_IsVisible($iStudent) Then ContinueLoop
        For $b = 1 To StudentCryRules_BurstsBetween($fFromMs, $fToMs)
            StudentCry_PlayTears($iStudent)
        Next
    Next
EndFunc

; fx.cry(this, 3), a la tete de l'eleve : elle suit sa marche et son saut.
Func StudentCry_PlayTears($iStudent)
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    Local $iX = 0, $iY = 0
    If Not Gfx_GetStudentAnchorWorldPoint($iStudent, $iX, $iY) Then Return
    $iY += SkillScore_GetStudentHopWorld($iStudent)
    Fx_Cry(Gfx_WorldToLayerX($iX), Gfx_WorldToLayerY($iY), $PAL_SOURCE, $CRY_TEARS_COUNT)
EndFunc

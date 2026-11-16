#include-once

; ============================================================================
; Bruits de pas et poussiere au sol des marcheurs (US #1163)
; ----------------------------------------------------------------------------
; Applique les regles de WalkFxRules.au3 : chaque marcheur fait un pas toutes
; les 6 images de l'original tant qu'il se deplace (son tire, volume et
; panoramique propres), et souleve la poussiere des qu'il va vite. Remplace la
; boucle de pas unique partagee par tous (issue #640, US #912).
;
; Marcheurs : James (en classe : sa vitesse dans la grille ; hors classe : la
; marche du graphe de nodes), les eleves en marche, le retardataire qui entre et,
; pour la poussiere, le livreur dans la salle.
; ============================================================================

; Horloge partagee des pas (temps de jeu ecoule, ms) : (image + uid) % 6.
Global $g_fWalkFxClockMs = 0
; Position de James a la frame precedente (marche hors grille).
Global $g_fWalkFxTeacherPrevX = -99999
Global $g_fWalkFxTeacherPrevY = -99999

Func WalkFx_Update()
    Local $fFrom = $g_fWalkFxClockMs
    $g_fWalkFxClockMs += NavClass_GetDeltaMs()
    Local $fTo = $g_fWalkFxClockMs
    ; Horloge bornee : elle ne sert qu'aux phases (periode de 200 ms).
    If $g_fWalkFxClockMs > 3600000 Then $g_fWalkFxClockMs = Mod($g_fWalkFxClockMs, 2000)

    WalkFx_UpdateTeacher($fFrom, $fTo)
    If Not Scene_IsSchool() Then Return

    ; Eleves en marche (uid = indice + 1 : James a l'uid 0).
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        Local $iStudent = Int($g_aStudentWalkers[$i][$SWALK_STUDENT])
        If StudentWalk_GetWalkStep($iStudent) < 0 Then ContinueLoop
        WalkFx_StudentStep($iStudent, NavMover_GetCurrentSpeed(Int($g_aStudentWalkers[$i][$SWALK_MOVER])), $fFrom, $fTo)
    Next
    ; Retardataire qui entre (acteur hors marcheurs).
    Local $iLate = LateStudent_GetEntranceStudent()
    If $iLate >= 0 And LateStudent_GetEntranceWalkStep($iLate) >= 0 Then
        WalkFx_StudentStep($iLate, LateStudent_GetEntranceSpeed(), $fFrom, $fTo)
    EndIf
    ; Livreur dans la salle (dans le couloir il est derriere le mur).
    Local $fLivreurSpeed = Livreur_GetRoomWalkSpeed()
    If $fLivreurSpeed > 0 Then
        Local $fFeetX = 0, $fFeetY = 0
        Livreur_GetFeetWorld($fFeetX, $fFeetY)
        WalkFx_Dust($fFeetX, $fFeetY, $fLivreurSpeed, $fFrom, $fTo)
    EndIf
EndFunc

; James : pas et poussiere. En classe, sa marche est celle de la grille (vitesse
; de l'image) ; ailleurs, il marche s'il a bouge sous une animation de marche.
Func WalkFx_UpdateTeacher($fFrom, $fTo)
    Local $fX = $g_tScene[$SCENE_PROF_X]
    Local $fY = $g_tScene[$SCENE_PROF_Y]
    Local $bMoved = (Abs($fX - $g_fWalkFxTeacherPrevX) > 0.01 Or Abs($fY - $g_fWalkFxTeacherPrevY) > 0.01)
    $g_fWalkFxTeacherPrevX = $fX
    $g_fWalkFxTeacherPrevY = $fY

    Local $fSpeed = 0
    Local $fDist = 0
    If Scene_IsSchool() And NavClass_TeacherIsMoving() Then
        $fSpeed = NavMover_GetCurrentSpeed(NavClass_GetTeacherMover())
        ; Distance au centre de la salle, en cases (le son s'eteint dans le couloir).
        Local $fCx = 0, $fCy = 0
        NavClass_GetTeacherCase($fCx, $fCy)
        Local $fDx = $fCx - $NAV_CLASS_RWID * 0.5
        Local $fDy = $fCy - $NAV_CLASS_RHEI * 0.5
        $fDist = Sqrt($fDx * $fDx + $fDy * $fDy)
    ElseIf Not ($bMoved And Teacher_IsWalkAnimation($g_tScene[$SCENE_PROF_ANIM])) Then
        Return
    EndIf

    If WalkFxRules_IsStepBetween($fFrom, $fTo, 0) Then
        WalkFx_PlayStep(WalkFxRules_TeacherVolume($fDist), $fX)
    EndIf
    If $fSpeed > 0 And $g_fTeacherCutsceneCharAlpha > 0 Then WalkFx_Dust($fX, $fY, $fSpeed, $fFrom, $fTo)
EndFunc

; Un eleve qui marche : son pas (volume 0.8, decale par eleve) et sa poussiere.
Func WalkFx_StudentStep($iStudent, $fSpeed, $fFrom, $fTo)
    Local $fFeetX = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X]) - $NAV_STUDENT_ANCHOR_FROM_FEET_X
    Local $fFeetY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) - $NAV_STUDENT_ANCHOR_FROM_FEET_Y
    If WalkFxRules_IsStepBetween($fFrom, $fTo, $iStudent + 1) Then
        WalkFx_PlayStep($WALKFX_STUDENT_VOLUME, $fFeetX)
    EndIf
    WalkFx_Dust($fFeetX, $fFeetY, $fSpeed, $fFrom, $fTo)
EndFunc

; Joue un pas a l'abscisse monde $fWorldX (panoramique selon l'ecran).
Func WalkFx_PlayStep($fVolume, $fWorldX)
    If $fVolume <= 0 Then Return
    Local $fPan = WalkFxRules_Pan(Render_WorldToScreenX($fWorldX), $g_tEngine[$ENGINE_LOGICAL_WIDTH])
    Sound_PlaySfxEx(WalkFxRules_PickFootstep(Random()), $fVolume, $fPan)
EndFunc

; Poussiere sous les pieds, une fois par image de l'original ecoulee.
Func WalkFx_Dust($fFeetX, $fFeetY, $fSpeed, $fFrom, $fTo)
    If $fSpeed < $WALKFX_DUST_MIN_SPEED Then Return
    If Not $g_bGfxReady Or Anim_IsMuted() Or Anim_IsDisabled() Then Return
    Local $iFrames = WalkFxRules_FramesBetween($fFrom, $fTo)
    For $i = 1 To $iFrames
        Local $iCount = WalkFxRules_DustCount($fSpeed, Random())
        If $iCount > 0 Then Fx_DustGround(Gfx_WorldToLayerX($fFeetX), Gfx_WorldToLayerY($fFeetY), -1, $iCount)
    Next
EndFunc

#include-once
#include "..\src\StudentCryRules.au3"
#include "..\src\DecorAnimRules.au3"
#include "_assert.au3"

; Tests des pleurs d'un eleve et de la sortie de l'exclu (issue #1485).

Func Test_StudentCryRules()
    _Test_Section("Pleurs et sortie de l'exclu (issue #1485)")

    ; --- SA_Cry : droite quatre images, puis deux a gauche, deux droite. --------
    Local $aLook[14] = [0, 0, 0, 0, -1, -1, 0, 0, -1, -1, 0, 0, -1, -1]
    For $i = 0 To UBound($aLook) - 1
        _eq(StudentCryRules_LookX(($i + 0.5) * $CRY_FRAME_MS), $aLook[$i], "regard de SA_Cry, image " & $i)
    Next
    _eq(StudentCryRules_LookX(-10), 0, "regard droit avant la pose")

    ; --- forceCry : une gerbe toutes les 4 images pendant 90 images. ------------
    _eq(StudentCryRules_BurstsBefore(0), 0, "aucune gerbe avant la premiere image")
    _eq(StudentCryRules_BurstsBetween(0, 0.5 * $CRY_FRAME_MS), 1, "premiere gerbe des la pose")
    _eq(StudentCryRules_BurstsBetween(0.5 * $CRY_FRAME_MS, 3.5 * $CRY_FRAME_MS), 0, "rien avant la quatrieme image")
    _eq(StudentCryRules_BurstsBetween(3.5 * $CRY_FRAME_MS, 4.5 * $CRY_FRAME_MS), 1, "gerbe suivante 4 images plus tard")
    Local $iTotal = 0
    Local $fMs = 0
    While $fMs < 10000
        $iTotal += StudentCryRules_BurstsBetween($fMs, $fMs + 7)
        $fMs += 7
    WEnd
    _eq($iTotal, 23, "23 gerbes sur 90 images, quelle que soit la cadence du jeu")
    _eq(StudentCryRules_BurstsBetween(3100, 20000), 0, "plus de larmes apres 3 s")

    ; --- lib.TableGlobe : le globe et sa feuille sautent quand la porte claque. --
    Local $aHop[6] = [-3, -5, -3, 0, 0, 0]
    For $i = 0 To UBound($aHop) - 1
        _eq(DecorAnimRules_GlobeHopY(($i + 0.5) * 1000 / 30), $aHop[$i], "saut du globe, image " & $i)
    Next
    _eq(DecorAnimRules_GlobeHopY(-1), 0, "globe au repos avant")
    _ok(Not DecorAnimRules_IsGlobeHopOver(100) And DecorAnimRules_IsGlobeHopOver(134), "saut de quatre images")

    _Test_ExcludeScore()

    ; --- Poses de rire (issue #1487) : animees, et rendues a leur place. --------
    Local $sPoses = FileRead(@ScriptDir & "\..\src\SkillScore.au3")
    _ok(StringInStr($sPoses, "[$STUDENT_MOUTH_OUVERTE, -1, -1, $SKS_SA_ANIM_LAUGH]") > 0, "SA_Laugh est animee")
    _ok(StringInStr($sPoses, "[$STUDENT_MOUTH_DENTS, $STUDENT_EYES_MECHANT, -1, $SKS_SA_ANIM_LAUGH]") > 0, "SA_EvilLaugh est animee")
    _ok(StringInStr(_Test_ExcludeBody("SkillScore.au3", "SkillScore_RemoveAnimPose"), "StateFx_ReleaseBob(") > 0, "fin de pose : la tete revient a sa place")
    _ok(StringInStr(_Test_ExcludeBody("SkillScore.au3", "SkillScore_SetStudentPose"), "StudentWalk_GetWalkStep($iStudent) >= 0 Then $iArms = $STUDENT_ARMS_IDLE_STAND") > 0, _
            "pose prise en marchant : bras immobiles")
EndFunc

; L'ordre de la partition et de la sortie, lu dans src\ (pas incluable hors du jeu).
Func _Test_ExcludeScore()
    Local $sBuild = _Test_ExcludeBody("SkillScoreBook.au3", "SkillScore_BuildExclusion")
    ; 700 ms, forceCry, etats perdus (RESOLVE), puis L_StudentGoOut : saut, 500 ms, depart.
    Local $aOrder[7] = ["[$SKS_WAIT, 700,", '"SkillScore_ForceTargetCry"', "[$SKS_RESOLVE,", _
            '"SkillScore_AreFeedbacksDone"', "[$SKS_JUMP, $SKS_WHO_TARGET, 1,", "[$SKS_WAIT, 500,", '"SkillScore_SendTargetOut"']
    Local $iPos = 0
    For $i = 0 To UBound($aOrder) - 1
        Local $iFound = StringInStr($sBuild, $aOrder[$i], 1, 1, $iPos + 1)
        _ok($iFound > $iPos, "partition d'Exclusion, dans l'ordre : " & $aOrder[$i])
        $iPos = $iFound
    Next

    ; James ne rentre qu'une fois la porte claquee.
    Local $sCut = _Test_ExcludeBody("SkillScore.au3", "SkillScore_BuildCutscene")
    Local $iWait = StringInStr($sCut, '"StudentExclude_IsOver"')
    _ok($iWait > StringInStr($sCut, '"SkillScore_EnsureResolved"') And StringInStr($sCut, '"SkillScore_OnEndPose"') > $iWait, _
            "James attend la sortie de l'exclu avant de se redresser")
    _ok(StringInStr(_Test_ExcludeBody("StudentAttacksLogic.au3", "StudentAttacks_HasPendingAnimations"), "StudentExclude_CountRunners()") > 0, _
            "la classe ne riposte pas pendant qu'un eleve sort")
    ; Une partition coupee fait quand meme sortir l'exclu.
    _ok(StringInStr(_Test_ExcludeBody("SkillScore.au3", "SkillScore_StopRuntime"), "StudentExclude_FlushLeaving()") > 0, _
            "partition coupee : l'exclu sort")
    _ok(StringInStr(_Test_ExcludeBody("StudentWalk.au3", "StudentWalk_FinishAll"), "$g_iStudentExcludeLeaving") > 0, _
            "sauvegarde pendant la sortie : l'exclu n'est plus assis")
    ; La poussiere de la porte claquee part de la case EXIT, devant la porte (27 px de
    ; large) : iso a (28, 7) du coin du dessin, puis (-5, +20).
    Local $sScene = FileRead(@ScriptDir & "\..\src\SceneScore.au3")
    _ok(StringRegExp($sScene, '(?m)^Global Const \$SCS_DOOR_ISO_DX = 28\b') And StringRegExp($sScene, '(?m)^Global Const \$SCS_DOOR_ISO_DY = 7\b'), _
            "iso de la porte, depuis le coin de son dessin")
    _ok(StringInStr($sScene, "$SCS_SLAM_DUST_DX = $SCS_DOOR_ISO_DX - 5") > 0 And StringInStr($sScene, "$SCS_SLAM_DUST_DY = $SCS_DOOR_ISO_DY + 20") > 0, _
            "poussiere devant la porte")
    ; closeDoor(true) fait sauter le globe ; scaleX = 1 a l'arrivee.
    _ok(StringInStr(_Test_ExcludeBody("SceneScore.au3", "SceneScore_CbDoor"), "DecorFx_TriggerGlobeHop()") > 0, "porte claquee : le globe saute")
    _ok(StringRegExp(_Test_ExcludeBody("StudentWalk.au3", "StudentWalk_AdvanceWalker"), '\[\$SWALK_EXCLUDE\]\) <> 0 Then\s+\$g_aStudentWalkers\[\$iWalker\]\[\$SWALK_FACING_RIGHT\] = 0'), _
            "arrive a la porte, l'eleve est tourne vers la gauche")
EndFunc

Func _Test_ExcludeBody($sFile, $sFunc)
    Local $aBody = StringRegExp(FileRead(@ScriptDir & "\..\src\" & $sFile), "(?ms)^Func " & $sFunc & "\(.*?^EndFunc", 3)
    _ok(IsArray($aBody), $sFunc & " trouvee dans " & $sFile)
    If Not IsArray($aBody) Then Return ""
    Return $aBody[0]
EndFunc

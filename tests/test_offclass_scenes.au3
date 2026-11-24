#include-once
#include "..\src\NavGrid.au3"
#include "..\src\SkillScoreUnits.au3"
#include "_assert.au3"

; Actions hors classe (issue #1343) : « Se detendre », « Corriger des exercices »
; et « Partager son experience » suivent les partitions de l'original
; (doTeacherAction, Manager.hx l. 6388 a 6526, et L_ExtraReward l. 5108).
;
; Les cinematiques vivent dans RoomCutscenes.au3, que main.au3 rend non incluable
; ici : la suite lit le source et verifie les clips, les attentes, les sons et
; leurs volumes.

; Corps d'une fonction d'un fichier de src\.
Func _Test_OffClassFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Vrai si $sSrc declare « Global Const $sName = $sValue ».
Func _Test_OffClassConst($sSrc, $sName, $sValue)
    Return StringRegExp($sSrc, '(?m)^Global Const \$' & $sName & ' = ' & $sValue & '\s*(;.*)?$') = 1
EndFunc

; Position de $sNeedle dans $sBody apres $iFrom, 0 si absent.
Func _Test_OffClassAfter($sBody, $sNeedle, $iFrom)
    If $iFrom <= 0 Then Return 0
    Return StringInStr($sBody, $sNeedle, 1, 1, $iFrom)
EndFunc

Func Test_OffClassScenes()
    _Test_Section("Actions hors classe (#1343)")

    Local $sRoom = FileRead(@ScriptDir & "\..\src\RoomCutscenes.au3")
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")

    ; --- Canape -----------------------------------------------------------------
    Local $sRest = _Test_OffClassFuncBody("RoomCutscenes.au3", "Room_BuildRestCutscene")
    _ok($sRest <> "", "la cinematique du canape existe")
    ; Montee : le clip « up » chez soi, puis « relax », puis l'ombre coupee.
    Local $iUp = StringInStr($sRest, "$TCS_ANIM, $JAMES_ANIM_FRONT_UP", 1)
    Local $iRelax = _Test_OffClassAfter($sRest, "$TCS_ANIM, $JAMES_ANIM_FRONT_RELAX", $iUp)
    Local $iShadowOff = _Test_OffClassAfter($sRest, '"Room_SetTeacherShadow", 0', $iRelax)
    Local $iHeal = _Test_OffClassAfter($sRest, '"Room_RestEffect"', $iShadowOff)
    Local $iUpOut = _Test_OffClassAfter($sRest, "$TCS_ANIM, $JAMES_ANIM_FRONT_UP", $iHeal)
    Local $iShadowOn = _Test_OffClassAfter($sRest, '"Room_SetTeacherShadow", 1', $iUpOut)
    _ok($iUp > 0 And $iRelax > 0, "James monte (clip up) puis s'assoit (clip relax)")
    _ok($iShadowOff > 0, "son ombre est coupee une fois assis")
    _ok($iHeal > 0, "le soin tombe apres l'installation, comme le log de l'original")
    _ok($iUpOut > 0 And $iShadowOn > 0, "il se releve par le clip up, puis son ombre revient")
    _ok(StringInStr($sRest, "$TCS_SOUND, $TCS_SOUND_SFX, $ROOM_REST_SFX_SIT, $ROOM_REST_SIT_VOLUME") > 0, _
            "en salle des profs, il s'assoit sur teacherHit01")
    _ok(_Test_OffClassConst($sRoom, "ROOM_REST_SIT_VOLUME", "0\.3"), "teacherHit01 a 0.3")
    _ok(_Test_OffClassConst($sRoom, "ROOM_REST_SFX_SIT", '"assets/sounds/sfx/64__SFX_teacherHit01\.wav"'), "le son du canape est teacherHit01")
    _ok(_Test_OffClassConst($sRoom, "ROOM_REST_HEAL_MS", "1000"), "le retour de soin dure 1000 ms")
    _ok(_Test_OffClassConst($sMain, "TEACHER_REST_DURATION_MS", "1000"), "James reste assis 1000 ms avant le soin")
    _ok(StringInStr($sRest, "$TCS_WAIT, 600") > 0, "la fin de l'action attend 600 ms")
    ; L'ombre est rendue par la fin de toute animation speciale.
    _ok(StringInStr(_Test_OffClassFuncBody("TeacherLogic.au3", "Teacher_StopSpecialAnimation"), "$g_bTeacherShadowHidden = False") > 0, _
            "la fin d'une animation speciale rend son ombre a James")
    _ok(StringInStr(_Test_OffClassFuncBody("RenderTeacher.au3", "Render_DrawTeacher"), "Not Teacher_IsShadowHidden()") > 0, _
            "le rendu coupe l'ombre de James sur demande")

    ; --- Correction des copies ----------------------------------------------------
    Local $sCorrect = _Test_OffClassFuncBody("RoomCutscenes.au3", "Room_BuildCorrectCutscene")
    _ok($sCorrect <> "", "la cinematique de la correction existe")
    Local $iPocketIn = StringInStr($sCorrect, "$TCS_ANIM, $JAMES_ANIM_FRONT_COLIS)", 1)
    Local $iWrite = _Test_OffClassAfter($sCorrect, "$TCS_SOUND, $TCS_SOUND_SFX, $TEACHER_CORRECT_WRITE_SFX, $ROOM_CORRECT_WRITE_VOLUME", $iPocketIn)
    Local $iEffect = _Test_OffClassAfter($sCorrect, '"Room_CorrectEffect"', $iWrite)
    Local $iPocketOut = _Test_OffClassAfter($sCorrect, "$TCS_ANIM, $JAMES_ANIM_FRONT_COLIS)", $iEffect)
    _ok($iPocketIn > 0, "James sort ses copies (clip colis)")
    _ok($iWrite > 0, "puis ecrit : write a son volume")
    _ok($iEffect > 0, "puis les notes montent")
    _ok($iPocketOut > 0, "puis il range ses copies (clip colis)")
    _ok(_Test_OffClassConst($sRoom, "ROOM_CORRECT_POCKET_IN_MS", "400"), "copies sorties en 400 ms")
    _ok(_Test_OffClassConst($sRoom, "ROOM_CORRECT_POCKET_OUT_MS", "800"), "copies rangees en 800 ms")
    _ok(_Test_OffClassConst($sRoom, "ROOM_CORRECT_WRITE_VOLUME", "0\.3"), "premier bruit d'ecriture a 0.3")
    _ok(_Test_OffClassConst($sMain, "TEACHER_CORRECT_NAME_STAGGER_MS", "900"), "un eleve toutes les 900 ms")
    ; Debut (issue #1355) : setDir(2), 100 ms, setDir(1) 200 ms plus tard, et les
    ; deux pull de la piece ; fin : pull(0, 0, 600), setDir(0) a 200 ms, sans marche.
    Local $sCPull = "$TCS_PULL, $iSceneType, $iChairNode, "
    Local $iDir2 = StringInStr($sCorrect, "$TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, 1")
    Local $iWait100 = _Test_OffClassAfter($sCorrect, "$TCS_WAIT, 100)", $iDir2)
    _ok($iDir2 > 0 And $iWait100 > 0 And $iDir2 < $iPocketIn, "setDir(2), puis 100 ms")
    _ok(StringInStr($sCorrect, $sCPull & "0.2, 0.8, 500") > $iWait100 And StringInStr($sCorrect, $sCPull & "0.4, 1, 150") > $iWait100, _
            "salle des profs : pull(0.2, 0.8, 500) puis pull(0.4, 1, 150)")
    _ok(StringInStr($sCorrect, $sCPull & "0.3, 1, 500") > $iWait100 And StringInStr($sCorrect, $sCPull & "0.5, 1.2, 200") > $iWait100, _
            "chez soi : pull(0.3, 1, 500) puis pull(0.5, 1.2, 200)")
    Local $iDir1 = StringInStr($sCorrect, "$TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, 0")
    _ok($iDir1 > $iWait100 And $iDir1 < $iPocketIn, "setDir(1) pendant la premiere glisse")
    Local $iLeave = _Test_OffClassAfter($sCorrect, "$TCS_PULL, $iSceneType, $iExitNode, 0, 0, $ROOM_CORRECT_LEAVE_MS", $iPocketOut)
    _ok($iLeave > 0, "fin : pull(0, 0, 600)")
    _ok(_Test_OffClassAfter($sCorrect, "$TCS_ANIM, $JAMES_ANIM_BACK_STAND", $iLeave) > 0, "puis setDir(0)")
    _ok(StringInStr($sCorrect, "$TCS_MOVE_NODE, $iSceneType, $iExitNode") = 0, "plus de marche vers un repere de sortie")
    _ok(_Test_OffClassConst($sRoom, "ROOM_CORRECT_LEAVE_MS", "600"), "retour en 600 ms")
    Local $sNavCorrect = FileRead(@ScriptDir & "\..\src\NavRoom.au3")
    _ok(StringRegExp($sNavCorrect, '\[2, 5, -999, -999, 0\], _\s*; CORRECT_CHAIR') = 1 _
            And StringRegExp($sNavCorrect, '\[5, 3, -999, -999, 0\], _\s*; CORRECT_CHAIR') = 1, "copies : la case seule, sans point de glisse")
    _ok(_Test_OffClassConst($sMain, "TEACHER_CORRECT_WRITE_DELAY_MS", "400"), "son bruit d'ecriture 400 ms apres son prenom")
    _ok(_Test_OffClassConst($sMain, "TEACHER_CORRECT_GRADE_VOLUME", "0\.5"), "levelUp a 0.5")
    Local $sGrades = _Test_OffClassFuncBody("TeacherLogic.au3", "Teacher_UpdateCorrectCopiesGrades")
    _ok(StringInStr($sGrades, "Sound_PlaySfxEx($TEACHER_CORRECT_GRADE_SFX, $TEACHER_CORRECT_GRADE_VOLUME)") > 0, "chaque note joue levelUp a son volume")
    _ok(StringInStr($sGrades, "Sound_PlaySfxAfter($TEACHER_CORRECT_WRITE_SFX, $TEACHER_CORRECT_WRITE_DELAY_MS") > 0 _
            And StringInStr($sGrades, "SfxVariants_PickVolumeIn($SFX_VOLUME_RANGE_WRITE)") > 0, _
            "puis write, au volume tire dans la plage de l'original")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\TeacherLogic.au3"), "Sound_PlaySfxLoop(") = 0, "plus de boucle d'ecriture")
    Local $sNames = _Test_OffClassFuncBody("TeacherLogic.au3", "Teacher_SpawnCorrectCopiesNames")
    _ok(StringInStr($sNames, "$BUBBLE_SPEECH_BOY_RGB") > 0 And StringInStr($sNames, "$BUBBLE_SPEECH_GIRL_RGB") > 0, _
            "les prenoms prennent la couleur de parole de l'eleve")

    ; --- Objectif atteint par la correction (#1464) ------------------------------
    ; Les notes encore en file sont appliquees avant le test de l'objectif.
    Local $sCorrectEnd = _Test_OffClassFuncBody("RoomCutscenes.au3", "Room_OnCorrectEnd")
    Local $iFlush = StringInStr($sCorrectEnd, "Teacher_FlushCorrectCopiesGrades()", 1)
    _ok($iFlush > 0 And $iFlush < StringInStr($sCorrectEnd, "Mission_IsObjectiveReached()", 1), "notes appliquees avant le test de l'objectif")
    Local $sGameInit = _Test_OffClassFuncBody("main.au3", "Game_Init")
    Local $iEnsure = StringInStr($sGameInit, "MissionEnd_EnsureObjectiveValidatedOnLoad()", 1)
    _ok($iEnsure > StringInStr($sGameInit, "MissionEnd_RestoreFromState()", 1) And $iEnsure > 0, "au chargement, apres le recap restaure")
    Local $sEnsure = _Test_OffClassFuncBody("RenderMissionEnd.au3", "MissionEnd_EnsureObjectiveValidatedOnLoad")
    _ok(StringInStr($sEnsure, "MissionEnd_IsActive()", 1) > 0 And StringInStr($sEnsure, "Not Scene_IsRestRoom()", 1) > 0, _
            "hors classe seulement, et jamais par-dessus un recap deja ouvert")

    ; --- Partage d'experience ---------------------------------------------------
    Local $sShare = _Test_OffClassFuncBody("RoomCutscenes.au3", "Room_BuildShareExperienceCutscene")
    _ok($sShare <> "", "la cinematique du partage existe")
    Local $aChairOut = StringRegExp($sShare, '\$ROOM_SHARE_SFX_CHAIR, \$ROOM_SHARE_CHAIR_OUT_VOLUME', 3)
    _eq((@error ? 0 : UBound($aChairOut)), 2, "la chaise recule deux fois sur windShort a 0.2")
    Local $aChairIn = StringRegExp($sShare, '\$ROOM_SHARE_SFX_CHAIR, \$ROOM_SHARE_CHAIR_IN_VOLUME', 3)
    _eq((@error ? 0 : UBound($aChairIn)), 2, "et revient deux fois sur windShort a 0.1")
    Local $aKeyboard = StringRegExp($sShare, '\$ROOM_SHARE_SFX_KEYBOARD, \$ROOM_SHARE_KEYBOARD_VOLUME', 3)
    _eq((@error ? 0 : UBound($aKeyboard)), 2, "deux bruits de clavier")
    _ok(StringInStr($sShare, "$ROOM_SHARE_KEYBOARD_VOLUME, $ROOM_SHARE_KEYBOARD_SECOND_MS") > 0, "le second part en differe")
    _ok(_Test_OffClassConst($sRoom, "ROOM_SHARE_CHAIR_OUT_VOLUME", "0\.2"), "windShort a 0.2")
    _ok(_Test_OffClassConst($sRoom, "ROOM_SHARE_CHAIR_IN_VOLUME", "0\.1"), "windShort a 0.1")
    _ok(_Test_OffClassConst($sRoom, "ROOM_SHARE_KEYBOARD_VOLUME", "0\.5"), "keyboard a 0.5")
    _ok(_Test_OffClassConst($sRoom, "ROOM_SHARE_KEYBOARD_SECOND_MS", "1200"), "second keyboard a 1200 ms")
    _ok(_Test_OffClassConst($sRoom, "ROOM_SHARE_TAP_COUNT", "8"), "huit symboles de frappe")
    _ok(_Test_OffClassConst($sMain, "TEACHER_SHARE_EXPERIENCE_HOLD_MS", "1800"), "1800 ms devant l'ecran")
    ; Fin (issue #1355) : James repart aussitot, a x 1.2 ; la chaise revient
    ; 500 ms plus tard, en 300 ms, pendant qu'il marche.
    _ok(StringInStr($sShare, "$ROOM_SHARE_CHAIR_IN_VOLUME, $SHARE_CHAIR_EXIT_HOLD_MS") > 0, "le second windShort part 500 ms apres la sortie de la chaise")
    _ok(StringInStr($sShare, "$SHARE_CHAIR_ANIM_DURATION_MS") = 0, "plus d'attente de la chaise avant de repartir")
    _ok(StringInStr($sShare, '"Room_ResolveShareExitPath", $iSceneType, $iComputerExitNode, $ROOM_SHARE_LEAVE_MUL') > 0, "il repart a x 1.2")
    _ok(_Test_OffClassConst($sRoom, "ROOM_SHARE_LEAVE_MUL", "1\.2"), "x 1.2")
    _ok(_Test_OffClassConst($sMain, "SHARE_CHAIR_EXIT_HOLD_MS", "500") And _Test_OffClassConst($sMain, "SHARE_CHAIR_EXIT_RETURN_MS", "300"), _
            "500 >> chair.pull(0,0, 300)")
    _ok(_Test_OffClassConst($sMain, "SHARE_CHAIR_EXIT_PULL_RATIO", "0\.5 / 0\.65"), "chair.pull(0, 0.5)")
    _ok(StringInStr(_Test_OffClassFuncBody("RoomCutscenes.au3", "Room_OnShareExperienceEnd"), "Room_IsShareChairLeaving()") > 0, _
            "la chaise finit son retour apres la cinematique")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\45__SFX_windShort.wav"), "windShort existe")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\41__SFX_keyboard.wav"), "keyboard existe")

    ; --- Retours de jeu (#1348) -------------------------------------------------
    _Test_Section("Actions hors classe : pull de l'original (#1348)")
    Local $sCutsceneSrc = FileRead(@ScriptDir & "\..\src\TeacherCutscene.au3")
    Local $sNav = FileRead(@ScriptDir & "\..\src\NavRoom.au3")

    ; Canape, chez soi : au pied du canape, pull(0, -0.3, 100), pose up, puis
    ; pull(0.2, -1.2, 300) en s'asseyant.
    Local $sPull = "$TCS_PULL, $iSceneType, $iCouchNode, "
    Local $iPullUp = StringInStr($sRest, $sPull & "0, -0.3, 100", 1)
    Local $iUpPose = _Test_OffClassAfter($sRest, "$TCS_ANIM, $JAMES_ANIM_FRONT_UP, 0, 0, 0, $iUpFlip", $iPullUp)
    Local $iSitPose = _Test_OffClassAfter($sRest, "$TCS_ANIM, $JAMES_ANIM_FRONT_RELAX, 0, 0, 0, $iSitFlip", $iUpPose)
    Local $iPullSit = _Test_OffClassAfter($sRest, $sPull & "0.2, -1.2, 300", $iSitPose)
    _ok($iPullUp > 0 And $iUpPose > 0, "chez soi, James recule d'un tiers de case puis prend la pose up")
    _ok($iSitPose > 0 And $iPullSit > 0, "puis glisse sur l'assise en s'asseyant")
    ; Descente : pull pose, pull anime pendant la pose up, retour au point d'arret.
    Local $iHealAt = _Test_OffClassAfter($sRest, '"Room_RestEffect"', $iPullSit)
    Local $iDownHome = _Test_OffClassAfter($sRest, $sPull & "-0.5, -0.7, 0", $iHealAt)
    Local $iDownHome2 = _Test_OffClassAfter($sRest, $sPull & "-0.1, -0.5, 200", $iDownHome)
    Local $iDownStaff = _Test_OffClassAfter($sRest, $sPull & "-0.5, 0.2, 0", $iHealAt)
    Local $iDownStaff2 = _Test_OffClassAfter($sRest, $sPull & "-0.1, 0.2, 200", $iDownStaff)
    Local $iDownUp = _Test_OffClassAfter($sRest, "$TCS_ANIM, $JAMES_ANIM_FRONT_UP, 0, 0, 0, $iUpFlip", $iDownStaff2)
    Local $iBack = _Test_OffClassAfter($sRest, $sPull & "0, 0, 100", $iDownUp)
    _ok($iDownHome > 0 And $iDownHome2 > 0, "chez soi, la descente part de pull(-0.5, -0.7) vers pull(-0.1, -0.5, 200)")
    _ok($iDownStaff > 0 And $iDownStaff2 > 0, "en salle des profs, de pull(-0.5, 0.2) vers pull(-0.1, 0.2, 200)")
    _ok($iDownUp > 0 And $iBack > 0, "la pose up, puis pull(0, 0, 100) le ramene sur son point d'arret")
    _ok(_Test_OffClassAfter($sRest, "$TCS_MOVE_NODE", $iHealAt) = 0, "plus de marche pour descendre du canape")
    ; Directions des poses de face : la feuille est le miroir du clip de l'original.
    ; Le miroir vient de la table des directions (issue #1350).
    _ok(Not SkillScoreUnits_DirIsFlipped(1), "dir 1 : feuille sans miroir")
    _ok(SkillScoreUnits_DirIsFlipped(2), "dir 2 : feuille retournee")
    _ok(StringInStr($sRest, "$iUpFlip = (SkillScoreUnits_DirIsFlipped($bHome ? 2 : 1) ? 1 : 0)") > 0, _
            "il monte en dir 2 chez soi, en dir 1 en salle des profs")
    _ok(StringInStr($sRest, "$iSitFlip = (SkillScoreUnits_DirIsFlipped(1) ? 1 : 0)") > 0, "assis en dir 1 dans les deux pieces")
    ; Les canapes n'ont plus de point de glisse : seule la cinematique y mene.
    _ok(StringRegExp($sNav, '\[1, 7, -999, -999, 0\], _\s*; REST_COUCH') = 1, "canape de la salle des profs : la case seule")
    _ok(StringRegExp($sNav, '\[6, 1, -999, -999, 0\], _\s*; REST_COUCH') = 1, "canape de la maison : la case seule")
    ; Geometrie : le point d'arret (6, 1) a (0.5, 0.9) puis pull(0.2, -1.2) tombe au
    ; milieu du canape de la maison, la ou James s'asseyait deja (166, 41).
    _ok(_Test_OffClassConst($sNav, "NAV_HOME_FLOOR_X0", "82") And _Test_OffClassConst($sNav, "NAV_HOME_FLOOR_Y0", "-4"), "calage de la grille de la maison")
    Local $fZeroX = 0, $fZeroY = 0, $fStandX = 0, $fStandY = 0
    NavGrid_CaseToFeet(0, 0, 0, 0, $fZeroX, $fZeroY)
    NavGrid_CaseToFeet(6 - 0.5 + 0.5, 1 - 0.5 + 0.9, 82 - $fZeroX, -4 - $fZeroY, $fStandX, $fStandY)
    _eq(Round($fStandX + SkillScoreUnits_CaseToWorldX(0.2, -1.2)), 166, "assise de la maison : x")
    _eq(Round($fStandY + SkillScoreUnits_CaseToWorldY(0.2, -1.2)), 41, "assise de la maison : y")
    _eq(Round($fStandX + SkillScoreUnits_CaseToWorldX(0, -0.3)), 151, "pose up de la maison : x")
    _eq(Round($fStandY + SkillScoreUnits_CaseToWorldY(0, -0.3)), 46, "pose up de la maison : y")

    ; Le step PULL : il ne retient pas la cinematique, et il est solde a sa cible
    ; quand elle est coupee, sautee ou arretee.
    Local $aPullCases = StringRegExp($sCutsceneSrc, '(?m)^\s+Case \$TCS_PULL\s*$', 3)
    _eq((@error ? 0 : UBound($aPullCases)), 3, "PULL : entree, animations coupees et avance rapide")
    _ok(StringInStr(_Test_OffClassFuncBody("TeacherCutscene.au3", "TeacherCutscene_Stop"), "TeacherCutscene_FinishPull()") > 0, _
            "l'arret d'une cinematique solde la glisse en cours")
    _ok(StringInStr(_Test_OffClassFuncBody("TeacherCutscene.au3", "TeacherCutscene_Update"), "TeacherCutscene_UpdatePull()") > 0, _
            "la glisse avance a chaque image, quel que soit le step")
    _ok(StringInStr(_Test_OffClassFuncBody("TeacherCutscene.au3", "TeacherCutscene_UpdatePull"), "SkillScoreUnits_BurnIn(") > 0, _
            "sur la courbe TBurnIn de l'original")

    ; Ordinateur : debout sur le point de la case de la chaise, la chaise revient en
    ; 100 ms, et James reste assis pendant le gain d'XP.
    _ok(StringRegExp($sNav, '\[3, 1, 161, 44, 1\], _\s*; COMPUTER') = 1, "salle des profs : point de la case de la chaise (2, 1)")
    _ok(StringRegExp($sNav, '\[5, 1, 120, 33, 1\], _\s*; COMPUTER') = 1, "maison : point de la case de la chaise (4, 1)")
    NavGrid_CaseToFeet(4 - 0.5 + 0.5, 1 - 0.5 + 0.8, 82 - $fZeroX, -4 - $fZeroY, $fStandX, $fStandY)
    _eq(Round($fStandX), 120, "case de la chaise de la maison : x")
    _eq(Round($fStandY), 33, "case de la chaise de la maison : y")
    _ok(_Test_OffClassConst($sMain, "SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_X", "0") _
            And _Test_OffClassConst($sMain, "SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_Y", "-2"), "le clip ordi garde sa place sur la chaise poussee")
    _ok(_Test_OffClassConst($sMain, "SHARE_CHAIR_RETURN_DURATION_MS", "100"), "la chaise revient sous James en 100 ms")
    _ok(StringInStr(_Test_OffClassFuncBody("RoomCutscenes.au3", "Room_StartShareChairReturn"), "$g_iShareChairAnimDurationMs = $SHARE_CHAIR_RETURN_DURATION_MS") > 0, _
            "le retour de la chaise prend sa duree")
    _ok(StringRegExp($sShare, '"Room_StartShareChairReturn", \$iSceneType, 0, 0, 0\], _\s+\[\$TCS_WAIT, \$SHARE_CHAIR_RETURN_DURATION_MS') = 1, _
            "James s'assoit des la chaise revenue")
    Local $iXpCall = StringInStr($sShare, '"Room_ShareExperienceEffect"', 1)
    Local $iXpWait = _Test_OffClassAfter($sShare, "$TCS_WAIT, $ROOM_SHARE_XP_FEEDBACK_MS", $iXpCall)
    _ok($iXpWait > 0 And _Test_OffClassAfter($sShare, "$TCS_WAIT, 600", $iXpWait) > 0, "le gain d'XP joue avant les 600 ms de la fin")
    _ok(_Test_OffClassConst($sRoom, "ROOM_SHARE_XP_FEEDBACK_MS", "1500"), "retour du gain d'XP : 800 + 700 ms")

    ; --- Jingle du depart en cours et du lever (partitions, issue #1354) ----------
    Local $sScsRules = FileRead(@ScriptDir & "\..\src\SceneScoreRules.au3")
    _ok(_Test_OffClassConst($sScsRules, "SCS_VOL_JINGLE", "0\.5"), "jingle a 0.5")
    Local $aJingle = StringRegExp(FileRead(@ScriptDir & "\..\src\SceneScoreBook.au3"), '\$SCS_SFX_JINGLE, \$SCS_VOL_JINGLE\)', 3)
    _eq((@error ? 0 : UBound($aJingle)), 2, "les deux jingles de piece jouent a leur volume")

    ; --- Volume et retard d'un son de cinematique ---------------------------------
    Local $sCutscene = FileRead(@ScriptDir & "\..\src\TeacherCutscene.au3")
    _ok(StringInStr($sCutscene, "Sound_PlaySfxAfter($sSfxPath, Int($g_aTeacherCutsceneSteps[$iIdx][4]), $fSfxVolume)") > 0, _
            "un step SOUND porte son volume et son retard")
EndFunc

#include-once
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
    Local $iPocketIn = StringInStr($sCorrect, "[$TCS_ANIM, $JAMES_ANIM_FRONT_COLIS", 1)
    Local $iWrite = _Test_OffClassAfter($sCorrect, "$TCS_SOUND, $TCS_SOUND_SFX, $TEACHER_CORRECT_WRITE_SFX, $ROOM_CORRECT_WRITE_VOLUME", $iPocketIn)
    Local $iEffect = _Test_OffClassAfter($sCorrect, '"Room_CorrectEffect"', $iWrite)
    Local $iPocketOut = _Test_OffClassAfter($sCorrect, "[$TCS_ANIM, $JAMES_ANIM_FRONT_COLIS", $iEffect)
    _ok($iPocketIn > 0, "James sort ses copies (clip colis)")
    _ok($iWrite > 0, "puis ecrit : write a son volume")
    _ok($iEffect > 0, "puis les notes montent")
    _ok($iPocketOut > 0, "puis il range ses copies (clip colis)")
    _ok(_Test_OffClassConst($sRoom, "ROOM_CORRECT_POCKET_IN_MS", "400"), "copies sorties en 400 ms")
    _ok(_Test_OffClassConst($sRoom, "ROOM_CORRECT_POCKET_OUT_MS", "800"), "copies rangees en 800 ms")
    _ok(_Test_OffClassConst($sRoom, "ROOM_CORRECT_WRITE_VOLUME", "0\.3"), "premier bruit d'ecriture a 0.3")
    _ok(_Test_OffClassConst($sMain, "TEACHER_CORRECT_NAME_STAGGER_MS", "900"), "un eleve toutes les 900 ms")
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
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\45__SFX_windShort.wav"), "windShort existe")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\41__SFX_keyboard.wav"), "keyboard existe")

    ; --- Jingle du depart en cours et du lever ------------------------------------
    _ok(_Test_OffClassConst($sRoom, "ROOM_JINGLE_VOLUME", "0\.5"), "jingle a 0.5")
    Local $aJingle = StringRegExp($sRoom, '27__SFX_jingle\.wav", \$ROOM_JINGLE_VOLUME', 3)
    _eq((@error ? 0 : UBound($aJingle)), 2, "les deux jingles de piece jouent a leur volume")

    ; --- Volume et retard d'un son de cinematique ---------------------------------
    Local $sCutscene = FileRead(@ScriptDir & "\..\src\TeacherCutscene.au3")
    _ok(StringInStr($sCutscene, "Sound_PlaySfxAfter($sSfxPath, Int($g_aTeacherCutsceneSteps[$iIdx][4]), $fSfxVolume)") > 0, _
            "un step SOUND porte son volume et son retard")
EndFunc

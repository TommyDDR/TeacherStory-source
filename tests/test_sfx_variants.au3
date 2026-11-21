#include-once
#include "..\src\SfxVariants.au3"
#include "_assert.au3"

; Tests des variantes de SFX tirees au hasard (issue #1130).
;
; Contrat teste :
;
;   1. LES FICHIERS EXISTENT : un chemin faux ne leverait rien, Sound_PlaySfx se
;      tairait simplement une fois sur deux ou trois.
;   2. LE TIRAGE reste dans la famille et finit par couvrir chaque variante.
;   3. AUCUN POINT DE JEU ne code plus en dur drop01 ou handUp01 : le jour ou l'un
;      revient en dur, sa famille cesse d'etre tiree a cet endroit. Seule
;      exception : les partitions de James (SkillScoreBook.au3, issue #1134), qui
;      jouent LE son que l'original nomme -- l'original prime sur les familles.
;   4. LES AUTRES SONS DE L'ISSUE : bus qui redemarre, deux tirs du fusil
;      hypodermique (gun02 tous les deux, comme l'original : issue #1134), soin
;      hors boisson.
;   5. SOCLE #1132 : familles teacherHit / studentHit, noms "@famille" resolus a
;      la lecture, volumes tires dans les plages de l'original.

; Corps d'une fonction d'un fichier de src\.
Func _Test_SfxVariantsFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Vrai si $sValue est l'un des chemins de $aVariants.
Func _Test_SfxVariantsContains($aVariants, $sValue)
    For $i = 0 To UBound($aVariants) - 1
        If $aVariants[$i] == $sValue Then Return True
    Next
    Return False
EndFunc

; Tire $iDraws fois et verifie que chaque tirage est de la famille, et que chaque
; variante est sortie au moins une fois.
Func _Test_SfxVariantsDraws($aVariants, $sPickFunc, $sLabel, $iDraws = 200)
    Local $aSeen[UBound($aVariants)]
    Local $bAllMembers = True
    For $i = 1 To $iDraws
        Local $sPick = Call($sPickFunc)
        If Not _Test_SfxVariantsContains($aVariants, $sPick) Then $bAllMembers = False
        For $j = 0 To UBound($aVariants) - 1
            If $aVariants[$j] == $sPick Then $aSeen[$j] = True
        Next
    Next
    _ok($bAllMembers, $sLabel & " : chaque tirage est une variante de la famille")
    For $j = 0 To UBound($aVariants) - 1
        _ok($aSeen[$j] = True, $sLabel & " : " & $aVariants[$j] & " sort au moins une fois")
    Next
EndFunc

Func Test_SfxVariants()
    _Test_Section("SfxVariants")

    ; --- Familles et fichiers --------------------------------------------------
    _eq(UBound($SFX_DROP_VARIANTS), 2, "deux variantes de chute")
    _eq(UBound($SFX_HAND_UP_VARIANTS), 3, "trois variantes de main levee")
    _eq(UBound($SFX_TEACHER_HIT_VARIANTS), 2, "deux variantes de coup recu par James")
    _eq(UBound($SFX_STUDENT_HIT_VARIANTS), 3, "trois variantes de coup recu par un eleve")
    Local $aFamilies[4] = [$SFX_DROP_VARIANTS, $SFX_HAND_UP_VARIANTS, $SFX_TEACHER_HIT_VARIANTS, $SFX_STUDENT_HIT_VARIANTS]
    For $iFamily = 0 To UBound($aFamilies) - 1
        Local $aVariants = $aFamilies[$iFamily]
        For $i = 0 To UBound($aVariants) - 1
            _ok(FileExists(@ScriptDir & "\..\" & StringReplace($aVariants[$i], "/", "\")), _
                    $aVariants[$i] & " existe")
        Next
    Next

    ; --- Tirage ----------------------------------------------------------------
    _Test_SfxVariantsDraws($SFX_DROP_VARIANTS, "SfxVariants_PickDrop", "chute")
    _Test_SfxVariantsDraws($SFX_HAND_UP_VARIANTS, "SfxVariants_PickHandUp", "main levee")
    _Test_SfxVariantsDraws($SFX_TEACHER_HIT_VARIANTS, "SfxVariants_PickTeacherHit", "James touche")
    _Test_SfxVariantsDraws($SFX_STUDENT_HIT_VARIANTS, "SfxVariants_PickStudentHit", "eleve touche")
    Local $aEmpty[0]
    _eq(SfxVariants_Pick($aEmpty), "", "famille vide : rien a jouer")
    _eq(SfxVariants_Pick("pas un tableau"), "", "pas de famille : rien a jouer")

    ; --- Noms de famille (issue #1132) -----------------------------------------
    _Test_SfxVariantsDraws($SFX_DROP_VARIANTS, "_Test_SfxVariantsResolveDrop", "@drop")
    _Test_SfxVariantsDraws($SFX_HAND_UP_VARIANTS, "_Test_SfxVariantsResolveHandUp", "@handUp")
    _Test_SfxVariantsDraws($SFX_TEACHER_HIT_VARIANTS, "_Test_SfxVariantsResolveTeacherHit", "@teacherHit")
    _Test_SfxVariantsDraws($SFX_STUDENT_HIT_VARIANTS, "_Test_SfxVariantsResolveStudentHit", "@studentHit")
    _eq(SfxVariants_Resolve("assets/sounds/sfx/95__SFX_bip02.wav"), "assets/sounds/sfx/95__SFX_bip02.wav", _
            "un chemin ordinaire passe tel quel")
    _eq(SfxVariants_Resolve(""), "", "chemin vide : rien a jouer")
    _eq(SfxVariants_Resolve("@inconnue"), "", "famille inconnue : rien a jouer, pas de chemin faux")

    ; --- Volumes au hasard (issue #1132) ---------------------------------------
    _Test_SfxVariantsVolumes($SFX_VOLUME_RANGE_WRITE, "write")
    _Test_SfxVariantsVolumes($SFX_VOLUME_RANGE_BIP02, "bip02")
    _eq($SFX_VOLUME_RANGE_WRITE[0], 0.1, "write : plage de l'original, minimum")
    _eq($SFX_VOLUME_RANGE_WRITE[1], 0.4, "write : plage de l'original, maximum")
    _eq($SFX_VOLUME_RANGE_BIP02[0], 0.05, "bip02 : plage de l'original, minimum")
    _eq($SFX_VOLUME_RANGE_BIP02[1], 0.12, "bip02 : plage de l'original, maximum")
    _eq(SfxVariants_PickVolume(0.3, 0.3), 0.3, "plage d'un seul point : ce point")
    Local $fSwapped = SfxVariants_PickVolume(0.4, 0.1)
    _ok($fSwapped >= 0.1 And $fSwapped <= 0.4, "bornes inversees : tirage dans la plage quand meme")
    _eq(SfxVariants_PickVolumeIn("pas une plage"), 1, "pas de plage : plein volume")

    ; --- James touche passe par la famille (retour de jeu, issue #1137) ----------
    Local $sHitBook = _Test_SfxVariantsFuncBody("GameFeedbackBook.au3", "GameFeedbackBook_TeacherHit")
    _ok(StringInStr($sHitBook, "$SKS_SFX, $SFX_FAMILY_TEACHER_HIT") > 0, _
            "le retour de James touche tire son coup dans sa famille")
    Local $sStudentHitBook = _Test_SfxVariantsFuncBody("GameFeedbackBook.au3", "GameFeedbackBook_StudentHit")
    _ok(StringInStr($sStudentHitBook, "$SKS_SFX, $SFX_FAMILY_STUDENT_HIT") > 0, _
            "le retour d'un eleve touche tire son coup dans sa famille")

    ; --- Plus aucun son de famille en dur --------------------------------------
    Local $sSrcFiles = _Test_SfxVariantsListAu3(@ScriptDir & "\..\src", "")
    _ok(StringInStr($sSrcFiles, "|main.au3|") > 0, "la liste des modules de src est lue")
    Local $aSrcFiles = StringSplit(StringTrimLeft(StringTrimRight($sSrcFiles, 1), 1), "|", 2)
    Local $sDropHard = "", $sHandUpHard = ""
    For $i = 0 To UBound($aSrcFiles) - 1
        If $aSrcFiles[$i] = "SfxVariants.au3" Then ContinueLoop
        ; Les partitions de l'original nomment leur son (issue #1134).
        If $aSrcFiles[$i] = "SkillScoreBook.au3" Then ContinueLoop
        ; Comme les scenes hors skills : l'appel d'un assistant joue handUp01 (#1138).
        If $aSrcFiles[$i] = "SceneScoreRules.au3" Then ContinueLoop
        ; Skully et Bonaparte : le handUp01 a 0.7 de l'original (#1342).
        If $aSrcFiles[$i] = "DecorFx.au3" Then ContinueLoop
        Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $aSrcFiles[$i])
        If StringInStr($sSrc, """assets/sounds/sfx/33__SFX_drop01.wav""") Then $sDropHard &= " " & $aSrcFiles[$i]
        If StringInStr($sSrc, """assets/sounds/sfx/47__SFX_handUp01.wav""") Then $sHandUpHard &= " " & $aSrcFiles[$i]
    Next
    _eq($sDropHard, "", "aucun module ne joue drop01 en dur")
    _eq($sHandUpHard, "", "aucun module ne joue handUp01 en dur")

    ; Les points de jeu de la famille des chutes tirent bien leur son ; Skully
    ; et Bonaparte jouent le son et le volume de l'original (#1342).
    Local $aSites[4][3] = [ _
            ["ClassroomObject.au3", "ClassroomObject_Land", "SfxVariants_PickDrop()"], _
            ["SceneScoreBook.au3", "SceneScoreBook_StaffCoffee", "$SFX_FAMILY_DROP"], _
            ["DecorFx.au3", "DecorFx_TriggerSkullyHop", "$DECORFX_SKULL_HOP_SFX, $DECORFX_SKULL_HOP_VOLUME"], _
            ["DecorFx.au3", "DecorFx_TriggerBonaparteHop", "$DECORFX_SKULL_HOP_SFX, $DECORFX_SKULL_HOP_VOLUME"] _
            ]
    For $i = 0 To UBound($aSites) - 1
        Local $sBody = _Test_SfxVariantsFuncBody($aSites[$i][0], $aSites[$i][1])
        _ok($sBody <> "", $aSites[$i][1] & " existe")
        _ok(StringInStr($sBody, $aSites[$i][2]) > 0, $aSites[$i][1] & " tire son son par " & $aSites[$i][2])
    Next

    ; --- Bus : le redemarrage sonne au passage arret -> depart -----------------
    Local $sBusUpdate = _Test_SfxVariantsFuncBody("Bus.au3", "Bus_Update")
    _ok(StringRegExp($sBusUpdate, '\$g_iBusPhase = \$BUS_PHASE_LEAVING\s+\$g_fBusAccelMul = 0\.0\s+Sound_PlaySfxEx\(\$BUS_START_SFX') = 1, _
            "le bus joue son redemarrage en quittant l'arret")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\102__SFX_busStart.wav"), "le son du redemarrage du bus existe")

    ; --- Fusil hypodermique : gun02 aux deux tirs, comme l'original (#1134) -----
    Local $sHypo = _Test_SfxVariantsFuncBody("SkillScoreBook.au3", "SkillScore_BuildHypoGun")
    _ok($sHypo <> "", "la partition du fusil hypodermique existe")
    Local $aGun = StringRegExp($sHypo, '\[\$SKS_SFX, \$SKS_SFX_GUN_02,', 3)
    _eq((@error ? 0 : UBound($aGun)), 2, "les deux tirs jouent gun02")
    _ok(StringInStr($sHypo, "gun01") = 0 And StringInStr($sHypo, "GUN_01") = 0, "aucun tir ne joue gun01")
    Local $sBook = FileRead(@ScriptDir & "\..\src\SkillScoreBook.au3")
    _ok(StringRegExp($sBook, '(?m)^Global Const \$SKS_SFX_GUN_02 = "assets/sounds/sfx/23__SFX_gun02\.wav"') = 1, _
            "le tir de l'original est gun02")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\23__SFX_gun02.wav"), "le son du tir existe")

    ; --- Soin : heal01 puis heal02 pour tout soin, comme l'original (#1137) -----
    Local $sHeal = _Test_SfxVariantsFuncBody("GameFeedbackBook.au3", "GameFeedbackBook_TeacherHeal")
    _ok($sHeal <> "", "la partition du soin de James existe")
    Local $iHeal01 = StringInStr($sHeal, "$GFB_SFX_HEAL01")
    Local $iHeal02 = StringInStr($sHeal, "$GFB_SFX_HEAL02")
    _ok($iHeal01 > 0 And $iHeal02 > $iHeal01, "le soin joue heal01 puis heal02")
    _ok(StringInStr(_Test_SfxVariantsFuncBody("Scene.au3", "Scene_AdjustProfHp"), "GameFeedback_PlayTeacherHeal(") > 0, _
            "Scene_AdjustProfHp joue le retour de soin")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\Scene.au3"), "$bDrinkHeal") = 0, _
            "la boisson n'a plus de son de soin a part")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\69__SFX_heal01.wav"), "heal01 existe")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\104__SFX_heal02.wav"), "heal02 existe")

    ; --- Volumes de l'original hors partitions (#1342) --------------------------
    ; Ces sons ne sortent jamais a plein volume dans l'original : aucun module ne
    ; les passe a Sound_PlaySfx, qui joue a 1.
    Local $sFullVolume = ""
    For $i = 0 To UBound($aSrcFiles) - 1
        Local $sVolSrc = FileRead(@ScriptDir & "\..\src\" & $aSrcFiles[$i])
        If StringRegExp($sVolSrc, 'Sound_PlaySfx\("[^"]*__SFX_(bip01|doorClose|doorCreek|shuffleEnd|moto|criterium)\.wav"\)') Then
            $sFullVolume &= " " & $aSrcFiles[$i]
        EndIf
    Next
    _eq($sFullVolume, "", "aucun son toujours attenue dans l'original n'est joue a plein volume")

    Local $sActionLock = FileRead(@ScriptDir & "\..\src\ActionLock.au3")
    _ok(StringRegExp($sActionLock, '(?m)^Global Const \$ACTION_LOCK_SEND_VOLUME = 0\.4\s*$') = 1, "sendAction joue actionSend a 0.4")
    _ok(StringRegExp($sActionLock, '(?m)^Global Const \$ACTION_LOCK_QUERY_CHOICE_VOLUME = 0\.5\s*$') = 1, "query joue actionSend a 0.5")
    _ok(StringInStr(_Test_SfxVariantsFuncBody("ActionLock.au3", "ActionLock_OnActionSent"), _
            "Sound_PlaySfxEx($ACTION_LOCK_SEND_SFX, $ACTION_LOCK_SEND_VOLUME)") > 0, "l'envoi d'action joue a son volume")
    _ok(StringInStr(_Test_SfxVariantsFuncBody("BuyPopup.au3", "BuyPopup_HandleClick"), "ActionLock_PlayQueryChoiceSfx()") > 0, _
            "une ligne choisie dans la popup d'achat joue le son de query")

    _ok(StringRegExp(FileRead(@ScriptDir & "\..\src\SoundSystem.au3"), '(?m)^Global Const \$SOUND_UI_BIP_VOLUME = 0\.5\s*$') = 1, _
            "le bip de l'interface joue a 0.5")
    _ok(StringInStr(_Test_SfxVariantsFuncBody("BuyPopup.au3", "BuyPopup_OpenKind"), "Sound_PlayUiBip()") > 0, _
            "la popup d'achat s'ouvre sur le bip de query")
    _ok(StringInStr(_Test_SfxVariantsFuncBody("RaiseHand.au3", "RaiseHand_CbReopenChoice"), "Sound_PlayUiBip()") > 0, _
            "la popup de reponses s'ouvre sur le bip de query")
    ; Un seul bip par clic sur un personnage de la salle des profs : au clic, pas
    ; quand il prend la parole.
    Local $aSpeakers[3] = ["Einstein", "Peggy", "Eddy"]
    For $i = 0 To UBound($aSpeakers) - 1
        _ok(StringInStr(_Test_SfxVariantsFuncBody("RoomCutscenes.au3", "StaffRoom_Start" & $aSpeakers[$i] & "Say"), "Sound_PlayUiBip()") > 0, _
                "le clic sur " & $aSpeakers[$i] & " joue le bip")
        _ok(StringInStr(_Test_SfxVariantsFuncBody("RoomCutscenes.au3", "StaffRoom_" & $aSpeakers[$i] & "Speak"), "Sound_Play") = 0, _
                $aSpeakers[$i] & " parle sans second bip")
    Next

    _ok(StringInStr(_Test_SfxVariantsFuncBody("TeacherCutscene.au3", "TeacherCutscene_PlayDoorSfx"), _
            "Sound_PlaySfxEx($SCHOOL_DOOR_CLOSE_SFX, $SCS_VOL_DOOR_CLOSE)") > 0, "la porte se ferme a 0.5")
    _ok(StringInStr(_Test_SfxVariantsFuncBody("Moto.au3", "Moto_OnSpawn"), "$STREET_MOTO_VOLUME, $STREET_MOTO_PAN") > 0, _
            "la moto joue a son volume et a son panoramique")
    Local $sRoulette = FileRead(@ScriptDir & "\..\src\SkillRoulette.au3")
    _ok(StringRegExp($sRoulette, '(?m)^Global Const \$SKILL_ROULETTE_LOOP_VOLUME_PER_REEL = 0\.1\s*$') = 1, "shuffleLoop a 0.1 par roue")
    _ok(StringRegExp($sRoulette, '(?m)^Global Const \$SKILL_ROULETTE_STOP_VOLUME = 0\.4\s*$') = 1, "shuffleEnd a 0.4")
    _ok(StringInStr($sRoulette, "Sound_PlaySfx($SKILL_ROULETTE_SFX_STOP)") = 0, "aucun arret de roue a plein volume")

    _Test_SfxVariantsVolumes($SFX_VOLUME_RANGE_CRITERIUM, "criterium")
    _Test_SfxVariantsVolumes($SFX_PAN_RANGE_CRITERIUM, "panoramique du criterium")
    _ok(StringInStr(_Test_SfxVariantsFuncBody("StudentStateFx.au3", "StateFx_UpdateCriteriumNoise"), _
            "SfxVariants_PickVolumeIn($SFX_VOLUME_RANGE_CRITERIUM)") > 0, "le criterium tire son volume")
EndFunc

; Fonctions de tirage par nom de famille, pour _Test_SfxVariantsDraws (Call).
Func _Test_SfxVariantsResolveDrop()
    Return SfxVariants_Resolve($SFX_FAMILY_DROP)
EndFunc

Func _Test_SfxVariantsResolveHandUp()
    Return SfxVariants_Resolve($SFX_FAMILY_HAND_UP)
EndFunc

Func _Test_SfxVariantsResolveTeacherHit()
    Return SfxVariants_Resolve($SFX_FAMILY_TEACHER_HIT)
EndFunc

Func _Test_SfxVariantsResolveStudentHit()
    Return SfxVariants_Resolve($SFX_FAMILY_STUDENT_HIT)
EndFunc

; Tire 200 volumes dans $aRange : tous dans la plage, et pas tous identiques.
Func _Test_SfxVariantsVolumes($aRange, $sLabel)
    Local $bInRange = True, $bVaries = False
    Local $fFirst = SfxVariants_PickVolumeIn($aRange)
    For $i = 1 To 200
        Local $f = SfxVariants_PickVolumeIn($aRange)
        If $f < $aRange[0] Or $f > $aRange[1] Then $bInRange = False
        If $f <> $fFirst Then $bVaries = True
    Next
    _ok($bInRange, $sLabel & " : chaque volume tire est dans la plage")
    _ok($bVaries, $sLabel & " : le volume varie d'un tirage a l'autre")
EndFunc

; Chemins relatifs des .au3 de $sDir et de ses sous-dossiers, sous la forme
; "|a.au3|engine\b.au3|" ($sPrefix = chemin relatif deja parcouru).
Func _Test_SfxVariantsListAu3($sDir, $sPrefix)
    Local $sOut = "|"
    Local $hSearch = FileFindFirstFile($sDir & "\*")
    If $hSearch = -1 Then Return $sOut
    While 1
        Local $sName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        If @extended = 1 Then
            $sOut &= StringTrimLeft(_Test_SfxVariantsListAu3($sDir & "\" & $sName, $sPrefix & $sName & "\"), 1)
        ElseIf StringRight($sName, 4) = ".au3" Then
            $sOut &= $sPrefix & $sName & "|"
        EndIf
    WEnd
    FileClose($hSearch)
    Return $sOut
EndFunc

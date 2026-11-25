#include-once
#include "..\src\SceneScoreRules.au3"
#include "_assert.au3"

; Scenes hors skills fideles a l'original (issue #1138).
;
; Deux choses sont verifiees ici :
;
;   1. LES CHOIX PURS (SceneScoreRules.au3), en les executant : ordre et delais de
;      la sortie des eleves, repliques, volumes, soulevement des eleves...
;
;   2. LE CABLAGE, en lisant src\ : oublis muets que la compilation ne voit pas --
;      un appel de fonction par CHAINE (morceau de partition, $SKS_CALL, $SKS_EACH)
;      vers un nom qui n'existe pas, une ancienne mise en scene encore branchee,
;      une couleur ajoutee a la palette sans relever $CFG_PALETTE_BASES.

Func _Test_ScsReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

Func _Test_ScsFuncBody($sFile, $sFuncName)
    Local $sSrc = _Test_ScsReadSrc($sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Les nombres captures par $sPattern dans $sBody, dans l'ordre, separes par une
; espace (« 200 1000 ») : la suite des attentes d'une partition.
Func _Test_ScsNumbers($sBody, $sPattern)
    Local $aFound = StringRegExp($sBody, $sPattern, 3)
    If Not IsArray($aFound) Then Return ""
    Local $sOut = ""
    For $i = 0 To UBound($aFound) - 1
        $sOut &= $aFound[$i] & " "
    Next
    Return $sOut
EndFunc

; Tous les modules de src\, concatenes.
Func _Test_ScsAllSrc()
    Local $sAll = ""
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\src\*.au3")
    If $hSearch = -1 Then Return ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        $sAll &= FileRead(@ScriptDir & "\..\src\" & $sFile) & @LF
    WEnd
    FileClose($hSearch)
    Return $sAll
EndFunc

Func Test_SceneScore()
    _Test_Section("Scenes hors skills fideles a l'original (#1138)")

    ; --- 1. Fin de cours (ring) ------------------------------------------------
    _eq(Hex(SceneScoreRules_RingVeilRgb(True), 6), "FFFF84", "voile jaune si le cours est gagne")
    _eq(Hex(SceneScoreRules_RingVeilRgb(False), 6), "FF0000", "voile rouge sinon")
    _eq(SceneScoreRules_RingVeilAlpha(True), 0.4, "voile gagne a 0.4")
    _eq(SceneScoreRules_RingVeilAlpha(False), 0.7, "voile perdu a 0.7")
    _eq(SceneScoreRules_RingBigTextKey(True), "Win", "bandeau [Win]")
    _eq(SceneScoreRules_RingBigTextKey(False), "TimeOut", "bandeau [TimeOut]")
    _ok(StringInStr(SceneScoreRules_RingBlastSfx(True), "explosion02") > 0, "explosion02 si gagne")
    _ok(StringInStr(SceneScoreRules_RingBlastSfx(False), "explosionLong") > 0, "explosionLong sinon")
    _eq(SceneScoreRules_RingFinalGroup(True), "m_endGameWin", "replique m_endGameWin")
    _eq(SceneScoreRules_RingFinalGroup(False), "m_endGameLose", "replique m_endGameLose")
    _eq($SCS_VOL_RING, 0.9, "cloche a 0.9")
    _eq($SCS_PAN_RING, -0.7, "cloche a gauche (-0.7)")
    _eq($SCS_VOL_CROWD, 0.4, "foule a 0.4")
    ; i x 100 + Std.random(200) : le premier part entre 0 et 199 ms, le quatrieme
    ; entre 300 et 499 ms.
    _eq(SceneScoreRules_RingExitDelayMs(0, 0), 0, "premier eleve, tirage nul : 0 ms")
    _eq(SceneScoreRules_RingExitDelayMs(0, 0.9999), 199, "premier eleve, tirage maximal : 199 ms")
    _eq(SceneScoreRules_RingExitDelayMs(3, 0), 300, "quatrieme eleve, tirage nul : 300 ms")
    _eq(SceneScoreRules_RingExitDelayMs(3, 0.5), 400, "quatrieme eleve, tirage moyen : 400 ms")
    _ok(SceneScoreRules_RingExitTalks(0.49), "Std.random(100) < 50 : il parle")
    _ok(Not SceneScoreRules_RingExitTalks(0.5), "Std.random(100) >= 50 : il rit")

    ; --- 2. Crise de nerfs (death) ---------------------------------------------
    _eq(Round(SceneScoreRules_DeathLiftDy(0), 3), -0.1, "soulevement minimal : 0.1 case")
    _eq(Round(SceneScoreRules_DeathLiftDy(1), 3), -0.3, "soulevement maximal : 0.3 case")
    _eq(SceneScoreRules_DeathLiftMs(0), 100, "soulevement le plus vif : 100 ms")
    _eq(SceneScoreRules_DeathLiftMs(0.99999), 300, "soulevement le plus lent : 300 ms (irnd inclusif)")
    _eq(Hex($SCS_SHADOW_RGB, 6), "281C3C", "fondu final en Const.SHADOW_COLOR")
    _eq(SceneScoreRules_RandomInt(5, 1), 4, "Std.random(n) ne rend jamais n")
    _eq(SceneScoreRules_RandomInt(0, 0.5), 0, "Std.random(0) rend 0")

    ; --- 3. Objets et assistant etranger ---------------------------------------
    _eq(SceneScoreRules_DrinkPose(0), $SCS_DRINK_GLASS, "le verre boit en TA_DrinkHeal1")
    _eq(SceneScoreRules_DrinkPose(1), $SCS_DRINK_BOTTLE, "la bouteille boit en TA_DrinkHeal2")
    _eq(SceneScoreRules_DrinkPose(2), $SCS_DRINK_JERRICAN, "le jerrican boit en TA_DrinkHeal3")
    _eq(SceneScoreRules_DrinkPose(7), $SCS_DRINK_JERRICAN, "au-dela du jerrican, le jerrican")
    _eq($SCS_DRINK_MS, 1700, "le geste de boisson dure 1700 ms")
    _eq($SCS_SPONGE_SPEED, 8.5, "l'eponge vole a la vitesse 8.5")
    _eq($SCS_SPONGE_BOX, "5,4,0.2", "l'eponge est une boite 5 x 4, courbe 0.2")
    _eq($SCS_VOL_SPLASH, 0.3, "splash a 0.3")
    _eq(SceneScoreRules_ForeignHitText(3), "-3", "l'assistant encaisse « -3 »")

    Local $sTeacher = _Test_ScsReadSrc("TeacherLogic.au3")
    _ok(StringInStr(_Test_ScsFuncBody("TeacherLogic.au3", "Teacher_StartSpongeAnimation"), "SceneScore_StartSponge(") > 0, _
            "l'eponge joue sa scene")
    _ok(StringInStr(_Test_ScsFuncBody("TeacherLogic.au3", "Teacher_StartPillAnimation"), "SceneScore_StartTwinoid(") > 0, _
            "le twinoide joue sa scene")
    _ok(StringInStr(_Test_ScsFuncBody("TeacherLogic.au3", "Teacher_StartDrinkAnimation"), "SceneScore_StartDrink(") > 0, _
            "la boisson joue sa scene")
    _ok(StringInStr($sTeacher, "$TEACHER_SPECIAL_ANIM_SPONGE") = 0 And StringInStr($sTeacher, "$TEACHER_SPECIAL_ANIM_PILL") = 0, _
            "l'eponge et le twinoide n'ont plus d'animation speciale maison")
    _ok(StringInStr(_Test_ScsReadSrc("RenderTeacher.au3"), "ASSET_ANIM_SPONGE") = 0, "l'eponge avec retour n'est plus dessinee")
    Local $sAbsorb = _Test_ScsFuncBody("Scene.au3", "Scene_AbsorbDamageWithForeignAssistant")
    _ok(StringInStr($sAbsorb, "SceneScoreBook_ForeignAssistantHit(") > 0, "le coup sur l'assistant joue sa partition")
    _ok(StringInStr($sAbsorb, '"Resist"') = 0 And StringInStr($sAbsorb, "ASSIST KO") = 0, _
            "l'assistant n'affiche plus « Resiste » ni « ASSIST KO »")
    Local $sForeign = _Test_ScsReadSrc("ForeignAssistant.au3")
    _ok(StringInStr($sForeign, "Particles_") = 0 And StringInStr($sForeign, "TRAIT") = 0, _
            "l'invocation n'a plus ses traits ni ses nuages (#686)")
    _ok(StringInStr(_Test_ScsReadSrc("SkillAnimKit.au3"), '$g_aForeignAssistantSkillIds, "SkillScore_BuildForeignAssistant"') > 0, _
            "l'invocation de l'assistant etranger est une partition")

    ; --- 4. Assistants de cours -------------------------------------------------
    _eq(SceneScoreRules_PhoneBipDelayMs(0, 0.7), 0, "le premier bip part tout de suite")
    _eq(SceneScoreRules_PhoneBipDelayMs(5, 0), 400, "sixieme bip : 5 x 80 ms au plus tot")
    _eq(SceneScoreRules_PhoneBipDelayMs(5, 1), 500, "sixieme bip : 5 x 100 ms au plus tard")
    ; Bips a Lib.rnd(0.05, 0.12), musique a son volume (issue #1356).
    _ok(StringInStr(_Test_ScsFuncBody("SceneScore.au3", "SceneScore_CbPhoneBips"), _
            "SfxVariants_PickVolumeIn($SFX_VOLUME_RANGE_BIP02)") > 0, "bip : volume tire dans la plage de l'original")
    Local $sHelperCall = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_HelperCall")
    _ok(StringInStr($sHelperCall, "$SKS_MUSIC_DUCK") = 0 And StringInStr($sHelperCall, "$SKS_MUSIC_RESTORE") = 0, _
            "l'appel d'un assistant ne baisse plus la musique")
    _ok(StringInStr($sHelperCall, "For $i = 1 To UBound($aCall) - 1") > 0, _
            "... et lit toutes ses repliques (bug de l'original corrige)")
    Local $aCall = SceneScoreRules_SplitCall("Peggy ? | Je vais avoir besoin de vous.")
    _eq(UBound($aCall), 2, "un appel en deux repliques")
    _eq($aCall[0], "Peggy ?", "premiere replique sans blanc")
    _eq($aCall[1], "Je vais avoir besoin de vous.", "seconde replique sans blanc")
    _eq(SceneScoreRules_PlusText(3), "+3", "Tizoc rend « +3 »")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "AssistantInvocation_StartPhoneCall"), _
            "SceneScore_StartHelperCall(") > 0, "l'appel d'un assistant joue sa scene")
    Local $sCourse = _Test_ScsReadSrc("CourseAssistant.au3")
    _ok(StringInStr($sCourse, "SceneScoreBook_PeggyTriggered(") > 0, "Peggy joue son declenchement")
    _ok(StringInStr($sCourse, "SceneScoreBook_DirectorTriggered(") > 0, "Mme Muzot joue celui du directeur")
    _ok(StringInStr($sCourse, "SceneScoreBook_DukeTriggered(") > 0, "Nuke joue celui de Duke")
    _ok(StringInStr($sCourse, '"MUZOT"') = 0 And StringInStr($sCourse, '"NUKE"') = 0, _
            "plus de textes flottants MUZOT / NUKE")
    Local $sAdjust = _Test_ScsFuncBody("Scene.au3", "Scene_AdjustProfHp")
    ; Eddy n'a plus son propre jet : il ajoute a la resistance de James, tiree
    ; avec le critique de l'eleve par l'attaque (issue #1197).
    Local $sDeal = _Test_ScsFuncBody("StudentAttacksLogic.au3", "StudentAttacks_DealTeacherDamage")
    _ok(StringInStr($sDeal, "SceneScoreBook_EddyTriggered(") > 0, "Eddy joue son declenchement")
    _ok(StringInStr($sAdjust, "SceneScoreBook_EddyTriggered(") = 0 And StringInStr($sAdjust, "Random(") = 0, _
            "plus de jet d'Eddy a part dans Scene_AdjustProfHp")
    _ok(StringInStr($sAdjust, "SceneScoreBook_TizocTriggered(") > 0, "Tizoc joue son sauvetage")
    _ok(StringInStr($sAdjust, '"TIZOC"') = 0 And StringInStr($sAdjust, '"Resist"') = 0, _
            "plus de texte TIZOC ni de « Resiste » d'Eddy")

    ; --- 5. Classe, couloir et chez soi ----------------------------------------
    _eq(SceneScoreRules_TableSlideRatio(0), 0, "la table part de sa place")
    _eq(SceneScoreRules_TableSlideRatio(1800), 1, "la table arrive en 1800 ms")
    _eq(SceneScoreRules_TableSlideRatio(5000), 1, "la table reste arrivee")
    _ok(SceneScoreRules_TableSlideRatio(900) > 0.8, "TBurnIn : depart franc (plus de 80 % a mi-temps)")
    _eq($SCS_TABLE_SETTLE_MS, 2000, "l'eleve reprend sa place a 2000 ms")
    _eq($SCS_VOL_KNOCK, 0.6, "on frappe a 0.6")
    _eq($SCS_PAN_KNOCK, -0.7, "on frappe a gauche (-0.7)")
    _eq($SCS_KNOCK_SYMBOLS, 3, "trois « toc »")
    _eq($SCS_GO_OUT_DOOR_MS, 500, "la porte reste ouverte 500 ms avant d'etre claquee")
    _ok(StringInStr(_Test_ScsFuncBody("LateStudent.au3", "LateStudent_StartEntranceCutscene"), _
            '"SceneScoreBook_StudentKnock"') > 0, "le retardataire frappe a la porte")
    _ok(StringInStr(_Test_ScsFuncBody("RaiseHand.au3", "RaiseHand_StartReturnCutscene"), _
            '"SceneScoreBook_StudentKnock"') > 0, "l'eleve qui revient frappe a la porte")
    _ok(StringInStr(_Test_ScsFuncBody("RaiseHand.au3", "RaiseHand_BeginToiletExit"), _
            "SceneScoreBook_StudentGoOut(") > 0, "l'eleve qui sort saute avant de partir")
    _ok(StringInStr(_Test_ScsFuncBody("Livreur.au3", "Livreur_BuildSteps"), '"SceneScoreBook_LivreurDeliver"') > 0, _
            "la remise du livreur suit l'original")
    ; Achats au budget mis en scene (issue #1211).
    Local $sBuySteps = _Test_ScsFuncBody("Livreur.au3", "Livreur_BuildSteps")
    _ok(StringInStr($sBuySteps, '"SceneScoreBook_Buy"') > 0, "l'achat commence par le geste de TAction.Buy")
    _ok(StringInStr($sBuySteps, '"SceneScoreBook_LivreurHome"') > 0, "le livreur livre a la maison")
    _ok(StringInStr($sBuySteps, '"SceneScoreBook_LivreurStaff"') > 0, "le livreur livre en salle des profs")
    ; L_TeacherAction : teacher.goto(ACT_SPOT) avant toute action sauf objet et
    ; Plus de choix (issue #1251), puis retour au tableau une fois le livreur parti.
    _ok(StringInStr($sBuySteps, "$NAV_SPOT_ACT_SPOT") > 0, "en classe, James achete devant le tableau (ACT_SPOT)")
    _ok(StringInStr($sBuySteps, '"Livreur_IsGone"') > 0 And StringInStr($sBuySteps, "$NAV_SPOT_BOARD") > 0, _
            "... et ne regagne le tableau qu'une fois le livreur reparti")
    _ok(StringInStr(_Test_ScsFuncBody("SceneScore.au3", "SceneScore_StartMoreSlots"), '"SceneScoreBook_MoreSlots"') > 0, _
            "Plus de choix joue le geste de TAction.MoreSlots")
    _ok(StringInStr(_Test_ScsFuncBody("SkillsLogic.au3", "Skills_HandleMoreChoicesAction"), "SceneScore_StartMoreSlots()") > 0, _
            "... a l'achat de Plus de choix")
    _ok(StringInStr(_Test_ScsFuncBody("StaffRoomLogic.au3", "StaffRoom_BuyAssistantReroll"), "SkillRoulette_StartSlots(") > 0, _
            "les nouveaux assistants tournent (L_RerollHelpers)")
    _ok(StringInStr(_Test_ScsFuncBody("Livreur.au3", "Livreur_CreditItems"), "SkillRoulette_StartSlots(") > 0, _
            "l'objet livre tourne (_onBuy)")
    _ok(StringInStr(_Test_ScsFuncBody("Livreur.au3", "Livreur_CreditItems"), "HudItemHighlight_Set(") > 0, _
            "... et reste surligne")
    Local $sRouletteSrc = _Test_ScsReadSrc("SkillRoulette.au3")
    _ok(StringRegExp($sRouletteSrc, '(?m)^Global Const \$SKILL_ROULETTE_SPIN_PHASE_MS = 500\b'), _
            "roulette : 500 ms de rotation (ActionBar.shuffleAnim)")
    _ok(StringRegExp($sRouletteSrc, '(?m)^Global Const \$SKILL_ROULETTE_STOP_INTERVAL_MS = 300\b'), _
            "roulette : un arret toutes les 300 ms (stopshuffleAnim)")
    _ok(StringInStr(_Test_ScsFuncBody("ClassroomObject.au3", "ClassroomObject_TryThrow"), _
            "SceneScoreBook_PassObjectThrow(") > 0, "le lanceur d'objet joue L_LaunchItem")
    _ok(StringInStr(_Test_ScsFuncBody("ClassroomObject.au3", "ClassroomObject_OnTurnAdvance"), _
            "SceneScoreBook_StudentGrabItem(") > 0, "l'eleve ramasse l'objet comme L_GrabItem")

    ; --- James ramasse l'objet (TAction.Grab, issue #1352) ----------------------
    ; t.event(nom, 0x3D2C5C) ; fx.blink(t, 0xFFD900, 4, 1000) ; SBANK.grabItem().
    _eq(Hex($SCS_ITEM_EVENT_RGB, 6), "3D2C5C", "bulle de l'objet obtenu sur fond 0x3D2C5C")
    _eq(Hex($SCS_ITEM_BLINK_RGB, 6), "FFD900", "James clignote en 0xFFD900")
    _eq($SCS_ITEM_BLINK_COUNT, 4, "... quatre pulsations")
    _eq($SCS_ITEM_BLINK_MS, 1000, "... sur 1000 ms")
    _ok(StringInStr($SCS_SFX_GRAB_ITEM, "grabItem") > 0, "le son du ramassage est grabItem")
    Local $sGrab = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_TeacherGrab")
    Local $iGrabPose = StringInStr($sGrab, "$SKS_TA_PICK_UP")
    Local $iGrabDestroy = StringInStr($sGrab, '"ClassroomObject_CbGrab"')
    Local $iGrabSfx = StringInStr($sGrab, "$SCS_SFX_GRAB_ITEM")
    Local $iGrabEvent = StringInStr($sGrab, "$SKS_EVENT")
    Local $iGrabBlink = StringInStr($sGrab, "$SKS_BLINK")
    _ok($iGrabPose > 0 And $iGrabDestroy > $iGrabPose, "l'objet quitte le sol apres le debut du geste")
    _eq(StringRegExpReplace(StringMid($sGrab, $iGrabPose, $iGrabDestroy - $iGrabPose), _
            "(?s).*SceneScoreBook_Wait\(\$aSteps, (\d+)\).*", "$1"), "200", "... 200 ms apres, James baisse")
    _ok($iGrabSfx > $iGrabDestroy And $iGrabEvent > $iGrabSfx And $iGrabBlink > $iGrabEvent, _
            "le son, la bulle et le clignotement suivent la disparition de l'objet")
    _ok(StringInStr(StringMid($sGrab, $iGrabDestroy, $iGrabBlink - $iGrabDestroy), "SceneScoreBook_Wait(") = 0, _
            "... dans le meme instant (aucune attente entre eux)")
    ; 200 ; 200 ; 1000 ; 100 ; 1000 ; 1000 : les attentes de l'original, dans l'ordre.
    _eq(_Test_ScsNumbers($sGrab, "SceneScoreBook_Wait\(\$aSteps, (\d+)\)"), "200 200 1000 100 1000 1000 ", _
            "le ramassage suit les attentes de TAction.Grab")
    _ok(StringInStr($sGrab, "$SKS_TA_POCKET") = 0, "pas de geste de poche au ramassage")
    _ok(StringInStr($sGrab, '"m_pickUpObject"') > $iGrabBlink, "James commente apres coup (m_pickUpObject)")
    Local $sGrabScene = _Test_ScsFuncBody("SceneScore.au3", "SceneScore_BuildTeacherGrab")
    Local $iGrabWalk = StringInStr($sGrabScene, "$SMR_TEACHER_GRAB_MUL")
    Local $iGrabPart = StringInStr($sGrabScene, '"SceneScoreBook_TeacherGrab"')
    _ok($iGrabWalk > 0 And $iGrabPart > $iGrabWalk, "James rejoint l'objet a x 1.5, puis le ramasse comme TAction.Grab")
    _ok(StringInStr($sGrabScene, "$NAV_SPOT_BOARD") > $iGrabPart, "... et regagne le tableau")
    Local $sGrabStart = _Test_ScsFuncBody("ClassroomObject.au3", "ClassroomObject_StartPickup")
    _ok(StringInStr($sGrabStart, "SceneScore_BuildTeacherGrab(") > 0, "le clic sur l'objet lance cette scene")
    _ok(StringInStr(_Test_ScsReadSrc("ClassroomObject.au3"), "$TCS_SOUND") = 0, "le ramassage n'a plus son step de son maison")
    _ok(StringInStr(_Test_ScsFuncBody("ClassroomObject.au3", "ClassroomObject_OnPickupCutsceneEnd"), "SceneScore_End()") > 0, _
            "le ramassage range sa scene")

    ; --- Ecarts volontaires retires (issue #1356) -------------------------------
    ; Corbeille du cafe : trash.pull(-0.02, 0.02) la decale d'un pixel a gauche.
    Local $iTrashX = 99, $iTrashY = 99
    SceneScoreRules_TrashPullPx($SCS_TRASH_PULL_X, $SCS_TRASH_PULL_Y, $iTrashX, $iTrashY)
    _eq($iTrashX, -1, "corbeille : pull(-0.02, 0.02) = un pixel vers la gauche")
    _eq($iTrashY, 0, "... sans bouger en hauteur")
    SceneScoreRules_TrashPullPx(0, 0, $iTrashX, $iTrashY)
    _ok($iTrashX = 0 And $iTrashY = 0, "corbeille : pull(0, 0) la remet en place")
    Local $sCoffee = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_StaffCoffee")
    Local $iCoffeeDrop = StringInStr($sCoffee, "SceneScoreBook_Sfx($aSteps, $SCS_SFX_DROP_01)")
    Local $iCoffeePull = StringInStr($sCoffee, '"StaffRoom_CbTrashPull", $SCS_TRASH_PULL_X, $SCS_TRASH_PULL_Y')
    Local $iCoffeeBack = StringInStr($sCoffee, '"StaffRoom_CbTrashPull", 0, 0')
    _ok($iCoffeeDrop > 0, "cafe : le gobelet tombe sur drop01, toujours le meme")
    _ok($iCoffeePull > $iCoffeeDrop And $iCoffeeBack > $iCoffeePull, "cafe : la corbeille tressaille puis revient")
    _eq(StringRight(_Test_ScsNumbers($sCoffee, "SceneScoreBook_Wait\(\$aSteps, (\d+)\)"), 7), "50 500 ", _
            "cafe : 50 ms de tressaillement, puis 500 ms")
    _ok(StringInStr(_Test_ScsFuncBody("RenderStaffRoom.au3", "Render_DrawStaffRoomToGraphics"), "$g_iStaffRoomTrashDx") > 0, _
            "la corbeille est dessinee a sa place du moment")
    _ok(StringInStr(_Test_ScsFuncBody("ClassroomObject.au3", "ClassroomObject_Land"), "Sound_PlaySfx($SCS_SFX_DROP_01)") > 0, _
            "l'objet passe tombe sur drop01")
    ; Infirmiere : elle marche 500 ms, s'efface, et disparait 500 ms plus tard.
    Local $sMedic = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_MedicVisit")
    Local $iMedicWalk = StringInStr($sMedic, '"HomeMedic_CbPull", -0.5, 0, 1000')
    Local $iMedicHide = StringInStr($sMedic, '"HomeMedic_CbHide"')
    Local $iMedicGone = StringInStr($sMedic, '"HomeMedic_CbDestroy"')
    _ok($iMedicWalk > 0 And $iMedicHide > $iMedicWalk And $iMedicGone > $iMedicHide, "infirmiere : part, s'efface, disparait")
    _eq(_Test_ScsNumbers(StringMid($sMedic, $iMedicWalk, $iMedicGone - $iMedicWalk), "SceneScoreBook_Wait\(\$aSteps, (\d+)\)"), _
            "500 500 ", "infirmiere : effacee 500 ms apres son depart, detruite 500 ms plus tard")
    ; Sa visite dure plus que l'ancien garde-fou fixe de 20 s, qui la rangeait 100 ms
    ; apres son premier pas : le garde-fou d'un morceau suit sa duree.
    Local $aMedicWaits = StringSplit(StringStripWS(_Test_ScsNumbers($sMedic, "SceneScoreBook_Wait\(\$aSteps, (\d+)\)"), 3), " ", 2)
    Local $iMedicMs = 0
    For $i = 0 To UBound($aMedicWaits) - 1
        $iMedicMs += Int($aMedicWaits[$i])
    Next
    _eq($iMedicMs, 20900, "la visite de l'infirmiere dure 20,9 s")
    Local $sPartStart = _Test_ScsFuncBody("SceneScore.au3", "SceneScore_StartPart")
    _ok(StringInStr($sPartStart, "SceneScore_PartPlannedMs($aSteps) + $SCS_PART_TIMEOUT_MS") > 0, _
            "garde-fou d'un morceau : sa duree prevue plus la marge")
    _ok(StringInStr(_Test_ScsFuncBody("SceneScore.au3", "SceneScore_AddPart"), '"SceneScore_IsPartDone", 0)') > 0, _
            "... et plus de delai fixe sur son attente")
    _ok(StringInStr(_Test_ScsFuncBody("SceneScore.au3", "SceneScore_IsPartDone"), "$g_iSceneScorePartGuardMs") > 0, _
            "... applique par SceneScore_IsPartDone")
    ; setDir sans changer de vue : le clip de la pose ne repart pas (coup de fil).
    Local $sFace = _Test_ScsFuncBody("SkillScore.au3", "SkillScore_Face")
    Local $iFaceGuard = StringInStr($sFace, "If SkillScore_IsPoseClipPlaying(")
    _ok($iFaceGuard > 0 And $iFaceGuard < StringInStr($sFace, "SkillScore_SetPose($g_iSkillScorePose)"), _
            "se tourner sans changer de vue ne relance pas le clip de la pose")
    _ok(StringInStr(_Test_ScsFuncBody("SkillScore.au3", "SkillScore_SetPose"), "$g_iSkillScoreAppliedClip = $iClip") > 0, _
            "... la partition retient le clip qu'elle a pose")
    ; fl_visible : fondu de 250 ms (Iso.setVisible), y compris pour James.
    _eq($SCS_VISIBILITY_MS, 250, "fl_visible : fondu de 250 ms")
    _ok(StringInStr(_Test_ScsFuncBody("SceneScore.au3", "SceneScore_CbTeacherVisible"), "$SCS_VISIBILITY_MS") > 0, _
            "James disparait en fondu, pas d'un coup")

    ; --- Fin de pause (skipChrono, issue #1354) ---------------------------------
    _eq($SCS_VOL_JINGLE, 0.5, "jingle de fin de pause a 0.5")
    _eq($SCS_SKIP_FADE_MS, 2000, "fondu de fin de pause : 2000 ms")
    _eq(Hex($SCS_SHADOW_RGB, 6), "281C3C", "... vers Const.SHADOW_COLOR")
    _ok(StringInStr($SCS_SFX_JINGLE, "jingle") > 0 And StringInStr($SCS_SFX_POWER_UP_04, "powerUp04") > 0, _
            "sons de fin de pause : jingle et powerUp04")

    ; Reveil de l'arret maladie (l. 1450).
    Local $sWake = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_SickWakeUp")
    _eq(_Test_ScsNumbers($sWake, "SceneScoreBook_Wait\(\$aSteps, (\d+)\)"), "700 4000 1300 ", "reveil : attentes de l'original")
    _eq(_Test_ScsNumbers($sWake, "SceneScoreBook_After\(\$aSteps, (\d+)\)"), "400 200 500 500 500 ", "reveil : retards de l'original")
    _ok(StringInStr($sWake, "$SKS_FLASH, 0.8, 1000") > 0 And StringInStr($sWake, "$SKS_SHAKE, 2, 500") > 0, _
            "reveil : flash 0.8 et tremblement 2 au depart")
    Local $iWakeJump = StringInStr($sWake, "$SKS_TJUMP, 5")
    Local $iWakeBlast = StringInStr($sWake, "$SCS_SFX_EXPLOSION_03")
    Local $iWakeSay = StringInStr($sWake, '"m_superjames"')
    Local $iWakePower = StringInStr($sWake, "$SCS_SFX_POWER_UP_04")
    Local $iWakePose = StringInStr($sWake, "$SKS_TA_SUPER_WAKE_UP")
    _ok($iWakeJump > 0 And $iWakeBlast > $iWakeJump And $iWakeSay > $iWakeBlast, "reveil : bond, explosion03, puis la replique")
    _ok($iWakePower > $iWakeSay And $iWakePose > $iWakePower, "reveil : powerUp04 et le clip superPij apres la replique")
    _ok(StringInStr($sWake, "$TCS_GFX_ILLUMINATE") > $iWakeSay And StringInStr($sWake, "$SKS_FLASH, 0.3, 3000") > $iWakeSay _
            And StringInStr($sWake, "$SCS_SFX_EXPLOSION_02") > $iWakeSay, "reveil : illuminate, flash 0.3 et explosion02")
    _ok(StringInStr($sWake, '"SickLeave_FullHeal"', 0, -1) > $iWakePose, "reveil : soin complet avec le clip")
    ; sickInfos.auto (arret volontaire) : rien apres la replique, sauf le soin du jeu.
    Local $iWakeAuto = StringInStr($sWake, "If Int($iAuto) <> 0 Then")
    Local $iWakeAutoEnd = StringInStr($sWake, "EndIf", 0, 1, $iWakeAuto)
    _ok($iWakeAuto > $iWakeSay And $iWakeAuto < $iWakePower, "reveil volontaire : la partition s'arrete apres la replique")
    _ok(StringInStr(StringMid($sWake, $iWakeAuto, $iWakeAutoEnd - $iWakeAuto), '"SickLeave_FullHeal"') > 0, _
            "... en gardant le soin complet")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_FullHeal"), "Sound_PlaySfx") = 0, _
            "... dont le son vient de la partition, pas du soin")
    Local $sWakeScene = _Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_BuildGetUpCutscene")
    Local $iWakePull1 = StringInStr($sWakeScene, "$NAV_HOME_SPOT_ENTER_BED, 0, -1, 0)")
    Local $iWakePull2 = StringInStr($sWakeScene, "$NAV_HOME_SPOT_ENTER_BED, 0, 0, 400)")
    Local $iWakePart = StringInStr($sWakeScene, '"SceneScoreBook_SickWakeUp"')
    _ok($iWakePull1 > 0 And $iWakePull2 > $iWakePull1 And $iWakePart > $iWakePull2, _
            "reveil : pull(0,-1) puis pull(0,0, 400), puis la partition")
    _ok(StringInStr($sWakeScene, "$TCS_SCENE_FADE, $TCS_FADE_OUT, $SCS_SKIP_FADE_MS, $SCS_SHADOW_RGB") > $iWakePart, _
            "reveil : fondu de 2000 ms a la fin")
    _ok(StringRegExp($sWakeScene, "If Not \$bAuto Then\s+SceneScore_AddStep\(\$aSteps, \$iRow, \$TCS_SCENE_FADE"), _
            "reveil volontaire : pas de fondu")
    Local $sWakeAction = _Test_ScsFuncBody("TeacherLogic.au3", "Teacher_StartSickLeaveGetUpAction")
    Local $iWakeRead = StringInStr($sWakeAction, "Mission_IsCurrentSceneVoluntarySickLeave()")
    _ok($iWakeRead > 0 And $iWakeRead < StringInStr($sWakeAction, "Mission_RecordConsumedSickLeaveCell("), _
            "l'arret volontaire est lu avant d'etre consomme")
    _ok(StringInStr($sWakeScene, "$TCS_JUMP_NODE") = 0 And StringInStr($sWakeScene, "$TCS_ANIM") = 0, _
            "reveil : plus de saut ni de clip maison")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_OnGetUpEnd"), "SceneScore_End()") > 0, "le reveil range sa scene")
    _ok(StringRegExp(_Test_ScsReadSrc("SkillScore.au3"), "\$SKS_TA_SUPER_WAKE_UP, \$SKS_TA_COUNT") _
            And StringInStr(_Test_ScsReadSrc("SkillScore.au3"), "[$SKS_NO_CLIP, $JAMES_ANIM_FRONT_SUPER_PIJ]]") > 0, _
            "TA_SuperWakeUp : derniere pose de la table, clip superPij de face")

    ; Depart en cours depuis la salle des profs (l. 1537).
    Local $sGoPoint = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_GoToClassPoint")
    _eq(_Test_ScsNumbers($sGoPoint, "SceneScoreBook_Wait\(\$aSteps, (\d+)\)"), "100 300 1500 ", "depart : attentes de l'original")
    Local $iGoPose = StringInStr($sGoPoint, "$SKS_TA_POINT)")
    Local $iGoJingle = StringInStr($sGoPoint, "$SCS_SFX_JINGLE, $SCS_VOL_JINGLE")
    _ok($iGoPose > 0 And StringInStr($sGoPoint, "$TCS_GFX_AIRWAVE") > $iGoPose And StringInStr($sGoPoint, "$SKS_FLASH, 0.3, 1000") > $iGoPose, _
            "depart : doigt pointe, airWave et flash 0.3")
    _ok($iGoJingle > $iGoPose And StringInStr($sGoPoint, '"m_skipStaffRoom"') > $iGoJingle, "depart : la replique apres le geste et le jingle")
    Local $sGoExit = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_GoToClassExit")
    Local $iGoOpen = StringInStr($sGoExit, '"SceneScore_CbStaffDoor", 1')
    Local $iGoHide = StringInStr($sGoExit, '"SceneScore_CbTeacherVisible", 0')
    Local $iGoWait = StringInStr($sGoExit, "SceneScoreBook_Wait($aSteps, 700)")
    Local $iGoClose = StringInStr($sGoExit, '"SceneScore_CbStaffDoor", 0')
    _ok($iGoOpen > 0 And $iGoHide > $iGoOpen And $iGoWait > $iGoHide And $iGoClose > $iGoWait, _
            "depart : porte ouverte, James disparait, 700 ms, porte fermee")
    Local $sGoScene = _Test_ScsFuncBody("RoomCutscenes.au3", "StaffRoom_BuildGoToClassCutscene")
    Local $iGoSpot = StringInStr($sGoScene, "$NAV_STAFF_SPOT_GO_TO_CLASS)")
    Local $iGoPartPoint = StringInStr($sGoScene, '"SceneScoreBook_GoToClassPoint"')
    Local $iGoSpotExit = StringInStr($sGoScene, "$NAV_STAFF_SPOT_GO_TO_CLASS_EXIT)")
    Local $iGoPartExit = StringInStr($sGoScene, '"SceneScoreBook_GoToClassExit"')
    _ok($iGoSpot > 0 And $iGoPartPoint > $iGoSpot And $iGoSpotExit > $iGoPartPoint And $iGoPartExit > $iGoSpotExit, _
            "depart : devant la porte, le geste, la porte, la sortie")
    _ok(StringInStr($sGoScene, "$TCS_SCENE_FADE, $TCS_FADE_OUT, $SCS_SKIP_FADE_MS, $SCS_SHADOW_RGB") > $iGoPartExit, _
            "depart : fondu de 2000 ms a la fin")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "StaffRoom_OnGoToClassEnd"), "SceneScore_End()") > 0, "le depart range sa scene")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "Home_BuildPyjamaTransitionCutscene"), _
            '"SceneScoreBook_Pyjama"') > 0, "le pyjama suit setPyjama")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_BuildVoluntaryFadeOutCutscene"), _
            '"SceneScoreBook_GoToIll"') > 0, "l'arret maladie suit L_GoToIll")

    ; --- Mise au lit (issues #1156, #1355) ---------------------------------------
    ; L_GoToIll chez soi et la fin de soiree couchent James de la meme facon :
    ; pull(0.65, -0.1, 250) anime, 250 ms, setDir(2) debout en pyjama, 250 ms,
    ; clip « bed ».
    Local $sLieDown = _Test_ScsFuncBody("RoomCutscenes.au3", "Home_AddLieDownSteps")
    Local $iLiePull = StringInStr($sLieDown, "$TCS_PULL, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_ENTER_BED")
    Local $iStandPij = StringInStr($sLieDown, "$JAMES_ANIM_FRONT_STAND_PIJ, 0, 0, 0, 1")
    Local $iBed = StringInStr($sLieDown, "$JAMES_ANIM_FRONT_BED")
    _ok($iLiePull > 0 And $iStandPij > $iLiePull, "James glisse sur le lit (pull anime), puis se tourne")
    _ok($iStandPij > 0 And $iBed > $iStandPij, "James se tourne debout en pyjama, puis se couche")
    Local $sRoomSrc = _Test_ScsReadSrc("RoomCutscenes.au3")
    _ok(StringRegExp($sRoomSrc, '(?m)^Global Const \$HOME_LIE_DOWN_PULL_X = 0\.65\b') _
            And StringRegExp($sRoomSrc, '(?m)^Global Const \$HOME_LIE_DOWN_PULL_Y = -0\.1\b') _
            And StringRegExp($sRoomSrc, '(?m)^Global Const \$HOME_LIE_DOWN_PULL_MS = 250\b'), _
            "pull(0.65, -0.1, 250), puis 250 ms avant setDir(2)")
    _ok(StringInStr($sLieDown, "$TCS_WAIT, $HOME_LIE_DOWN_PULL_MS") > $iLiePull, "250 ms apres le pull")
    ; setDir(1) avant la glisse : fin de soiree seulement.
    Local $sBedScene = _Test_ScsFuncBody("RoomCutscenes.au3", "Home_BuildGoToBedCutscene")
    _ok(StringInStr($sBedScene, "Home_AddLieDownSteps($aSteps, $iRow, True)") > 0, "fin de soiree : setDir(1) avant la glisse")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_BuildVoluntaryFadeOutCutscene"), _
            "Home_AddLieDownSteps($aSteps, $iRow)") > 0, "arret maladie : pas de setDir(1)")
    ; L'interrupteur et le lit sont la meme case : une seule marche, puis le
    ; saut jump(2) de la partition, et 400 ms.
    Local $aBedMoves = StringRegExp($sBedScene, '\$TCS_MOVE_NODE', 3)
    _eq((@error ? 0 : UBound($aBedMoves)), 1, "fin de soiree : une seule marche")
    _ok(StringInStr($sBedScene, "$TCS_HOP") = 0, "plus de saut maison")
    _ok(StringInStr($sBedScene, '"SceneScoreBook_GoToBedLight"') > 0, "l'interrupteur suit la partition de l'original")
    Local $sLight = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_GoToBedLight")
    _ok(StringInStr($sLight, "$SKS_TJUMP, 2") > 0, "jump(2)")
    _ok(StringInStr($sLight, '"HomeLight_CbSet", 0') > StringInStr($sLight, "$SKS_TJUMP, 2"), "setHomeLight(false) apres le saut")
    _ok(StringInStr($sLight, "SceneScoreBook_Wait($aSteps, 400)") > 0, "puis 400 ms")
    _ok(StringInStr(_Test_ScsFuncBody("HomeLight.au3", "HomeLight_StartSwitch"), "$TCS_HOP") = 0, _
            "l'interrupteur clique ne fait pas sauter James (gotoAndDo)")
    Local $sNavRoom = _Test_ScsReadSrc("NavRoom.au3")
    _ok(StringRegExp($sNavRoom, '\[1, 4, -999, -999, 0\], _\s*; ENTER_BED') = 1, "le lit : la case seule, sans point de glisse")
    _ok(StringRegExp($sRoomSrc, '(?m)^Global Const \$HOME_LIE_DOWN_TURN_MS = 250\b'), _
            "250 ms entre setDir(2) et le clip « bed »")
    Local $sIll = _Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_BuildVoluntaryFadeOutCutscene")
    Local $iIllLieDown = StringInStr($sIll, "Home_AddLieDownSteps(")
    Local $iIllAsleep = StringInStr($sIll, "$HOME_GO_TO_BED_ASLEEP_MS")
    _ok($iIllLieDown > 0, "l'arret maladie volontaire couche James chez lui")
    _ok($iIllAsleep > $iIllLieDown, "on le voit couche avant le fondu")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "Home_BuildGoToBedCutscene"), _
            "Home_AddLieDownSteps(") > 0, "la fin de soiree couche James de la meme facon")
    ; Le clip « bed » laisse en place decalerait James alite pendant le fondu
    ; d'entree (decalage du lit + celui de l'alitement).
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_OnVoluntaryFadeOutEnd"), _
            "Teacher_StopSpecialAnimation()") > 0, "James quitte le clip « bed » avant le fondu d'entree")
    ; Arrive au bout d'un trajet en pyjama, James s'arrete (« standPij ») au lieu
    ; de pietiner sur place.
    _ok(StringInStr(_Test_ScsFuncBody("TeacherCutscene.au3", "TeacherCutscene_StopWalkOnArrival"), _
            "$JAMES_ANIM_FRONT_STAND_PIJ") > 0, "en pyjama, James s'arrete sur la pose standPij")

    ; --- 6. Le cablage ---------------------------------------------------------
    Local $sAll = _Test_ScsAllSrc()
    _ok(StringLen($sAll) > 0, "les sources src\*.au3 sont lisibles")
    ; Toute fonction nommee par chaine dans les scenes (morceaux, CALL, EACH)
    ; existe.
    Local $aNames = StringRegExp($sAll, '"(SceneScore(?:Book)?_\w+)"', 3)
    _ok(IsArray($aNames) And UBound($aNames) >= 10, "les scenes nomment leurs morceaux et gestes par chaine")
    Local $sMissing = ""
    If IsArray($aNames) Then
        For $i = 0 To UBound($aNames) - 1
            If Not StringRegExp($sAll, '(?m)^Func ' & $aNames[$i] & '\(') Then $sMissing &= " " & $aNames[$i]
        Next
    EndIf
    _eq($sMissing, "", "toute fonction nommee par chaine existe (introuvables :" & $sMissing & ")")

    ; La fin de cours et la crise jouent leurs partitions, plus leurs anciens
    ; steps maison.
    Local $sRing = _Test_ScsFuncBody("RoomCutscenes.au3", "School_BuildCourseEndCutscene")
    _ok(StringInStr($sRing, '"SceneScoreBook_RingStart"') > 0 And StringInStr($sRing, '"SceneScoreBook_RingDismiss"') > 0, _
            "la fin de cours joue ring()")
    _ok(StringInStr($sRing, "TCS_SPLASH_SCREEN") = 0 And StringInStr($sRing, "StudentExit_AllGone") = 0, _
            "la fin de cours n'a plus son splash ni son attente de la classe vide")
    Local $sCrisis = _Test_ScsFuncBody("CrisisCutscene.au3", "CrisisCutscene_Start")
    _ok(StringInStr($sCrisis, '"SceneScoreBook_DeathBreakdown"') > 0, "la crise de nerfs joue death()")
    _ok(StringInStr($sCrisis, "TCS_SPLASH_SCREEN") = 0, "la crise de nerfs n'a plus son splash maison")
    _ok(StringInStr(_Test_ScsFuncBody("CrisisCutscene.au3", "CrisisCutscene_OnEnd"), "SceneScore_End()") > 0, _
            "la crise de nerfs range sa scene")
    _ok(StringInStr(_Test_ScsFuncBody("RoomCutscenes.au3", "School_OnCourseEndCutsceneEnd"), "SceneScore_End()") > 0, _
            "la fin de cours range sa scene")

    ; Le moteur est avance hors de la classe pour les scenes qui y jouent.
    _ok(StringInStr(_Test_ScsFuncBody("SkillAnimKit.au3", "SkillAnim_RegisterAll"), '"SceneScore_UpdateAway"') > 0, _
            "le module des scenes est enregistre (mise a jour hors classe)")

    ; --- Petits ecarts de mise en scene (issue #1355) ----------------------------
    ; fl_visible : 250 ms, apparition en TEaseOut, disparition lineaire.
    _eq(SceneScoreRules_VisibilityAlpha(1, 0, 0.5), 0.5, "disparition lineaire")
    _eq(SceneScoreRules_VisibilityAlpha(0, 1, 0.5), 0.6875, "apparition en TEaseOut (bezier 0, 0.5, 1, 1)")
    _eq(SceneScoreRules_VisibilityAlpha(0.2, 1, 1), 1, "fin du fondu : la cible")
    _eq(SceneScoreRules_VisibilityAlpha(0.2, 1, 0), 0.2, "depart du fondu : l'alpha courant")
    ; Arrivee en classe : fin au tableau, sans pose « scribe » ni attente.
    Local $sArrival = _Test_ScsFuncBody("RoomCutscenes.au3", "School_BuildArrivalCutscene")
    _ok(StringInStr($sArrival, "$JAMES_ANIM_FRONT_SCRIBE") = 0, "arrivee : plus de pose scribe")
    _ok(StringInStr($sArrival, "$TCS_FADE,") = 0, "arrivee : plus de disparition d'un coup")
    _ok(StringInStr($sArrival, '"SceneScore_CbTeacherVisible", 0') > 0 And StringInStr($sArrival, '"SceneScore_CbTeacherVisible", 1') > 0, _
            "arrivee : fondus fl_visible")
    Local $iArrBoard = StringInStr($sArrival, "$NAV_SPOT_BOARD)")
    _ok($iArrBoard > 0 And StringInStr($sArrival, "$TCS_WAIT", 1, 1, $iArrBoard) = 0, "arrivee : rien n'attend apres le retour au tableau")
    _ok(StringInStr($sRing, "$TCS_FADE,") = 0 And StringInStr($sCrisis, "$TCS_FADE,") = 0, _
            "fin de cours et crise de nerfs : fondus fl_visible")
    Local $sIllStaff = _Test_ScsFuncBody("RoomCutscenes.au3", "SickLeave_BuildVoluntaryFadeOutCutscene")
    _ok(StringInStr($sIllStaff, "$NAV_STAFF_SPOT_GO_TO_CLASS_EXIT") > 0 And StringInStr($sIllStaff, '"SceneScore_CbStaffDoor", 1') > 0 _
            And StringInStr($sIllStaff, '"SceneScore_CbStaffDoor", 0') > 0 And StringInStr($sIllStaff, "$TCS_FADE,") = 0, _
            "arret maladie en salle des profs : EXIT, porte ouverte, fondu, 500 ms, porte fermee")
    ; Passe un truc : 500 ms entre l'annonce et le saut, l'objet part avec _launch().
    Local $sThrow = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_PassObjectThrow")
    Local $iThrowWait = StringInStr($sThrow, "SceneScoreBook_Wait($aSteps, 500)")
    Local $iThrowJump = StringInStr($sThrow, "$SKS_JUMP")
    Local $iThrowLaunch = StringInStr($sThrow, '"ClassroomObject_CbLaunch"')
    _ok($iThrowWait > 0 And $iThrowJump > $iThrowWait, "passe un truc : 500 ms, puis le saut")
    _ok($iThrowLaunch > StringInStr($sThrow, "$SCS_SFX_WIND_SHORT"), "puis le vent et le lancer")
    _ok(StringInStr(_Test_ScsFuncBody("ClassroomObject.au3", "ClassroomObject_TryThrow"), "$CLASS_OBJECT_STATE_ARMED") > 0, _
            "l'objet attend _launch() avant de voler")
    ; Attrape au vol (essai #1357) : ni mine surprise ni « Oops! » pour le lanceur.
    Local $iThrowIfMissed = StringInStr($sThrow, "If Not $bCaught Then")
    _ok($iThrowIfMissed > $iThrowJump And StringInStr($sThrow, '"S_Oops"') > $iThrowIfMissed _
            And StringInStr($sThrow, "$SKS_SA_SURPRISE") > $iThrowIfMissed, "attrape au vol : le lanceur saute seulement")
    Local $sCatch = _Test_ScsFuncBody("SceneScoreBook.au3", "SceneScoreBook_PassObjectCatch")
    Local $iCatchFx = StringInStr($sCatch, "$TCS_GFX_SURPRISE")
    Local $iCatchHappy = StringInStr($sCatch, "$SKS_SA_HAPPY")
    Local $iCatchJump = StringInStr($sCatch, "$SKS_JUMP")
    Local $iCatchAfter = StringInStr($sCatch, "SceneScoreBook_After($aSteps, 600)")
    _ok($iCatchFx > 0 And $iCatchHappy > $iCatchFx And $iCatchJump > $iCatchHappy And $iCatchAfter > $iCatchJump _
            And StringInStr($sCatch, "$SKS_SPOSE_CLEAR") > $iCatchAfter, "attrape au vol : surprise, sourire, saut, pose 600 ms plus tard")
    Local $sCaught = _Test_ScsFuncBody("ClassroomObject.au3", "ClassroomObject_Catch")
    _ok(StringInStr($sCaught, "$SCS_SFX_DROP_01") > 0 And StringInStr($sCaught, "CollectionItems_Unlock") = 0, _
            "attrape au vol : drop01, objet perdu sans deblocage")
    ; Eleves, livreur : fondus de 250 ms.
    Local $sWalk = _Test_ScsReadSrc("StudentWalk.au3")
    _ok(StringRegExp($sWalk, '(?m)^Global Const \$STUDENT_EXIT_FADE_MS = 250\b') _
            And StringRegExp($sWalk, '(?m)^Global Const \$STUDENT_EXCLUDE_FADE_MS = 250\b'), "eleve qui sort : 250 ms")
    _ok(StringRegExp(_Test_ScsReadSrc("LateStudent.au3"), '(?m)^Global Const \$LATE_STUDENT_FADEIN_MS = 250\b'), "eleve qui entre : 250 ms")
    _ok(StringInStr(_Test_ScsReadSrc("LateStudent.au3"), '"LateStudent_BeginFadeIn")' & @CRLF & '    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL') = 0 _
            And StringInStr(_Test_ScsReadSrc("RaiseHand.au3"), '"LateStudent_BeginFadeIn")' & @CRLF & '    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL') = 0, _
            "l'eleve marche pendant qu'il apparait")
    Local $sLivreur = _Test_ScsReadSrc("Livreur.au3")
    _ok(StringRegExp($sLivreur, '(?m)^Global Const \$LIVREUR_VISIBILITY_MS = 250\b'), "livreur : 250 ms")
    _ok(StringInStr(_Test_ScsFuncBody("Livreur.au3", "Livreur_DrawCorridor"), "Livreur_GetAlpha()") > 0, "livreur : fondu aussi dans le couloir")

    ; --- Neons du debut de cours (issue #1494) : ni son, ni « Clic. » ----------
    Local $sNeonStart = _Test_ScsFuncBody("ClassLight.au3", "ClassLight_OnCourseStart")
    _ok(StringInStr($sNeonStart, "$g_bClassLightNeon = True") > 0, "debut de cours : neons allumes")
    _ok(StringInStr($sNeonStart, "ClassLight_SetNeon(") = 0 And StringInStr($sNeonStart, "Sound_") = 0, _
            "debut de cours : pas de clic d'interrupteur")
    _ok(StringInStr(_Test_ScsFuncBody("ClassLight.au3", "ClassLight_CbExitSwitchOff"), "ClassLight_SetNeon(False)") > 0 _
            And StringInStr(_Test_ScsFuncBody("ClassLight.au3", "ClassLight_HandleSwitchClick"), "ClassLight_SetNeon(") > 0, _
            "fin de cours et clic du joueur : le clic s'entend")

    ; --- Retour au tableau apres un objet (issue #1495) ------------------------
    Local $asBoardScenes[4] = ["SceneScore_StartTwinoid", "SceneScore_StartDrink", "SceneScore_StartSponge", "SceneScore_StartMoreSlots"]
    For $i = 0 To UBound($asBoardScenes) - 1
        Local $sBoardScene = _Test_ScsFuncBody("SceneScore.au3", $asBoardScenes[$i])
        Local $iBoardBack = StringInStr($sBoardScene, "SceneScore_AddBackToBoard($aSteps, $iRow)")
        _ok($iBoardBack > StringInStr($sBoardScene, "SceneScore_AddPart(", 0, -1) And $iBoardBack < StringInStr($sBoardScene, "SceneScore_AddEnd("), _
                $asBoardScenes[$i] & " finit par le retour au tableau")
    Next
    Local $sBoardSteps = _Test_ScsFuncBody("SceneScore.au3", "SceneScore_AddBackToBoard")
    Local $iBoardPose = StringInStr($sBoardSteps, '"SkillScore_OnEndPose"')
    Local $iBoardWait = StringInStr($sBoardSteps, "$TCS_WAIT, $SKS_END_POSE_HOLD_MS")
    Local $iBoardPull = StringInStr($sBoardSteps, '"SkillScore_OnEndPull"')
    _ok($iBoardPose > 0 And $iBoardWait > $iBoardPose And $iBoardPull > $iBoardWait _
            And StringInStr($sBoardSteps, "$NAV_SPOT_BOARD") > $iBoardPull, "setAnim, 300 ms, pull, retour au tableau")
    _ok(StringInStr($sBoardSteps, "If Not Scene_IsSchool() Then Return") > 0, "retour au tableau : en classe seulement")
    Local $sStopAnim = _Test_ScsFuncBody("TeacherLogic.au3", "Teacher_StopSpecialAnimation")
    _ok(StringInStr($sStopAnim, "Teacher_FaceBoard()") > 0 _
            And StringInStr($sStopAnim, "$JAMES_ANIM_FRONT_SCRIBE") > StringInStr($sStopAnim, "Teacher_FaceBoard()"), _
            "James se retourne avant d'ecrire")

    ; --- Accroches d'un eleve en mouvement (issue #1496) -----------------------
    Local $asAttached[3][2] = [["PetAureole.au3", "PetAureole_DrawForStudent"], _
            ["StudentSleepBubble.au3", "SleepBubble_DrawForStudent"], ["RaiseHand.au3", "RaiseHand_GetBubbleRect"]]
    For $i = 0 To UBound($asAttached) - 1
        _ok(StringInStr(_Test_ScsFuncBody($asAttached[$i][0], $asAttached[$i][1]), "Render_AddStudentDrawOffset(") > 0, _
                $asAttached[$i][1] & " suit le decalage de l'eleve")
    Next
    Local $sAureole = _Test_ScsFuncBody("PetAureole.au3", "PetAureole_DrawForStudent")
    _ok(StringInStr($sAureole, "Render_AddStudentDrawOffset(") < StringInStr($sAureole, "Render_DrawAssetScreenToGraphics(") _
            And StringInStr($sAureole, "Render_AddStudentDrawOffset(") < StringInStr($sAureole, "Render_DrawStudentBars("), _
            "aureole et points : decales avant d'etre dessines")
    _ok(StringInStr(_Test_ScsFuncBody("RenderStudents.au3", "Render_DrawDepthSortedClassroom"), "$g_iStudentDrawOffsetCount = 0") > 0, _
            "les decalages repartent de zero a chaque passe")
    _ok(StringInStr(_Test_ScsFuncBody("RenderStudents.au3", "Render_DrawTableGroup"), _
            "Render_NoteStudentDrawOffset($iStudentIndex, $g_iSkillAnimMoveDx, $g_iSkillAnimMoveDy)") > 0, _
            "le decalage retenu est celui du corps dessine")

    ; --- 7. Les couleurs dans la palette ---------------------------------------
    Local $sUtils = _Test_ScsReadSrc("gfx\Utils.au3")
    Local $aBases = StringRegExp($sUtils, '(?m)^Global Const \$CFG_PALETTE_BASES\s*=\s*([0-9]+)', 3)
    _ok(IsArray($aBases), "le nombre de couleurs de base de la palette est lisible")
    Local $aColors[3] = ["FX_COL_ORIG_TIMEOUT_RED", "FX_COL_ORIG_SPONGE_WATER", "FX_COL_ORIG_TIZOC_GREEN"]
    For $i = 0 To UBound($aColors) - 1
        Local $aIndex = StringRegExp($sUtils, '(?m)^Global Const \$' & $aColors[$i] & '\s*=\s*([0-9]+)', 3)
        _ok(IsArray($aIndex), $aColors[$i] & " est nommee dans la palette")
        If IsArray($aIndex) And IsArray($aBases) Then
            _ok(Int($aIndex[0]) < Int($aBases[0]), $aColors[$i] & " tient dans la palette")
        EndIf
    Next
EndFunc

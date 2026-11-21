#include-once
#include "..\src\BestiaryRules.au3"
#include "..\src\Localization.au3"
#include "_assert.au3"

; Bestiaire du forum (issue #1266).
;
; Contrat teste :
;
;   1. LE CATALOGUE : tous les PNJ, dont James, Bonaparte et Skully ; chacun a au
;      moins une animation ; James a autant d'animations que de clips ; chaque
;      nom et chaque animation a sa cle i18n.
;   2. LES ELEVES : poses de jeu puis StudentAnim de l'original, dans l'ordre de
;      $SKS_SA_TABLE (lu dans SkillScore.au3).
;   3. LA NAVIGATION ET LA CADENCE : boucle des selecteurs et des animations,
;      images d'un cycle, clin d'oeil, rejeu d'une animation jouee une fois.
;   4. L'EDITEUR : un selecteur par variante ; changer de sexe garde la couleur
;      du haut a son rang et la coiffure dans celles du sexe ; la cle des
;      calques ne bouge qu'avec ce qui les repeint.
;   5. LE CABLAGE : onglets du forum, personnages dessines par les fonctions de
;      leur module, couches d'eleve partagees avec la classe.

Func Test_BestiaryRules()
    _Test_Section("Bestiaire du forum (#1266)")
    L10n_Init("fr")

    ; --- 1. Catalogue -----------------------------------------------------------
    Local $iCount = BestiaryRules_NpcCount()
    _eq($iCount, 24, "24 PNJ")
    Local $mSeen[]
    Local $bUnique = True, $bAnims = True
    Local $sMissing = ""
    For $i = 0 To $iCount - 1
        Local $sKey = BestiaryRules_NpcKey($i)
        If MapExists($mSeen, $sKey) Then $bUnique = False
        $mSeen[$sKey] = 1
        If BestiaryRules_NpcAnimCount($i) < 1 Then $bAnims = False
        If Not L10n_Has(BestiaryRules_NpcNameKey($i)) Then $sMissing &= " " & BestiaryRules_NpcNameKey($i)
        If BestiaryRules_IsJames($i) Then ContinueLoop
        For $a = 0 To BestiaryRules_NpcAnimCount($i) - 1
            If Not L10n_Has(BestiaryRules_NpcAnimKey($i, $a)) Then $sMissing &= " " & BestiaryRules_NpcAnimKey($i, $a)
        Next
    Next
    _ok($bUnique, "cles de PNJ uniques")
    _ok($bAnims, "chaque PNJ a au moins une animation")
    _ok(MapExists($mSeen, "James") And MapExists($mSeen, "Bonaparte") And MapExists($mSeen, "Skully"), "James, Bonaparte et Skully sont au bestiaire")
    _ok(Not MapExists($mSeen, "Moto") And Not MapExists($mSeen, "Bus"), "ni la moto ni le bus")
    _eq(BestiaryRules_NpcAnimCount(0), $JAMES_CLIP_COUNT, "James : une animation par clip")
    _eq(BestiaryRules_NpcAnimKey(0, 0), "", "James : animations nommees par leur libelle du .fla")
    _eq(BestiaryRules_NpcAnimCount(-1), 0, "PNJ hors catalogue : aucune animation")
    _eq(BestiaryRules_NpcAnimId(1, 2), "Sleep", "Einstein : troisieme animation")
    _eq($sMissing, "", "cles i18n des PNJ et de leurs animations")

    ; --- 2. Eleves --------------------------------------------------------------
    _eq(BestiaryRules_StudentAnimCount(), $BEST_SANIM_FIXED_COUNT + 23, "poses de jeu + 23 StudentAnim")
    _eq(BestiaryRules_StudentAnimPose($BEST_SANIM_KO), -1, "KO : pose de jeu")
    _eq(BestiaryRules_StudentAnimPose($BEST_SANIM_FIXED_COUNT), 0, "premiere StudentAnim")
    _eq(BestiaryRules_StudentAnimPose(BestiaryRules_StudentAnimCount()), -1, "hors liste")
    Local $sSource = FileRead(@ScriptDir & "\..\src\SkillScore.au3")
    Local $aEnum = StringRegExp($sSource, "(?s)Global Enum \$SKS_SA_TALK = 0,(.*?)\$SKS_SA_COUNT", 1)
    Local $sOrder = "TALK"
    If Not @error Then
        Local $aNames = StringRegExp($aEnum[0], "\$SKS_SA_(\w+)", 3)
        For $i = 0 To UBound($aNames) - 1
            $sOrder &= "," & $aNames[$i]
        Next
    EndIf
    Local $sMine = ""
    For $i = 0 To UBound($BEST_SPOSE_IDS) - 1
        $sMine &= ($i > 0 ? "," : "") & $BEST_SPOSE_IDS[$i]
    Next
    _eq($sMine, $sOrder, "StudentAnim dans l'ordre de $SKS_SA_TABLE")
    $sMissing = ""
    For $i = 0 To BestiaryRules_StudentAnimCount() - 1
        If Not L10n_Has(BestiaryRules_StudentAnimKey($i)) Then $sMissing &= " " & BestiaryRules_StudentAnimKey($i)
    Next
    For $i = 0 To $BEST_SEL_COUNT - 1
        If Not L10n_Has(BestiaryRules_SelectorKey($i)) Then $sMissing &= " " & BestiaryRules_SelectorKey($i)
    Next
    _eq($sMissing, "", "cles i18n des animations d'eleve et des selecteurs")

    ; --- 3. Navigation et cadence ---------------------------------------------
    _eq(BestiaryRules_Wrap(2, 3, 1), 0, "suivant apres le dernier : le premier")
    _eq(BestiaryRules_Wrap(0, 3, -1), 2, "precedent avant le premier : le dernier")
    _eq(BestiaryRules_Wrap(1, 3, 7), 2, "pas de plusieurs tours")
    _eq(BestiaryRules_Wrap(5, 0, 1), 0, "aucune valeur")
    _eq(BestiaryRules_CycleFrame(250, 100, 2), 0, "cycle : 3e image d'un cycle de 2")
    _eq(BestiaryRules_CycleFrame(199, 100, 2), 1, "cycle : 2e image")
    _eq(BestiaryRules_CycleFrame(5000, 100, 1), 0, "cycle d'une image")
    _ok(Not BestiaryRules_IsBlinking(2000, 3000, 250), "yeux ouverts en debut de periode")
    _ok(BestiaryRules_IsBlinking(2900, 3000, 250), "clin en fin de periode")
    _eq(BestiaryRules_ReplayMs(1500, 1000, 800), 1500, "pause apres le passage")
    _eq(BestiaryRules_ReplayMs(1900, 1000, 800), 100, "passage suivant")
    _eq(BestiaryRules_GridColumns(560, 128, 8), 4, "4 cases de 128 sur 560")
    _eq(BestiaryRules_GridColumns(50, 128, 8), 1, "au moins une case par ligne")

    ; --- 4. Editeur -----------------------------------------------------------
    Local $aLook = StudentLook_Roll(0)
    $aLook[$SLOOK_HAIR] = StudentLook_HairMax(1)
    $aLook[$SLOOK_SEX] = 1
    $aLook[$SLOOK_TOP_TINT] = $LOOK_SHIRT_COLORS_F[3]
    BestiaryRules_StepLook($aLook, $BEST_SEL_SEX, 1)
    _eq($aLook[$SLOOK_SEX], 0, "sexe : fille puis garcon")
    _eq($aLook[$SLOOK_TOP_TINT], $LOOK_SHIRT_COLORS_M[3], "sexe : couleur du haut gardee a son rang")
    _eq($aLook[$SLOOK_HAIR], 0, "sexe : coiffure de fille hors des garcons ramenee a la premiere")
    _eq(BestiaryRules_SelectorCount($aLook, $BEST_SEL_HAIR), StudentLook_HairMax(0) + 1, "coiffures du sexe")
    $aLook[$SLOOK_HAIR_TINT] = $BONUS_HAIR_COLORS_SPECIAL[UBound($BONUS_HAIR_COLORS_SPECIAL) - 1]
    BestiaryRules_StepLook($aLook, $BEST_SEL_HAIR_COLOR, 1)
    _eq($aLook[$SLOOK_HAIR_TINT], $LOOK_HAIR_COLORS[0], "couleur de cheveux : boucle sur la palette")
    $aLook[$SLOOK_EYES] = 0
    BestiaryRules_StepLook($aLook, $BEST_SEL_EYES, -1)
    _eq($aLook[$SLOOK_EYES], $SLOOK_EYES_COUNT - 1, "yeux : precedent du premier = dernier")
    Local $sTint = BestiaryRules_TintKey($aLook)
    BestiaryRules_StepLook($aLook, $BEST_SEL_MOUTH, 1)
    _eq(BestiaryRules_TintKey($aLook), $sTint, "la bouche ne repeint pas les calques")
    BestiaryRules_StepLook($aLook, $BEST_SEL_SKIN, 1)
    _ok(BestiaryRules_TintKey($aLook) <> $sTint, "la peau repeint les cheveux")

    ; --- 5. Cablage -------------------------------------------------------------
    Local $sForum = FileRead(@ScriptDir & "\..\src\ForumScreen.au3")
    _ok(StringInStr($sForum, "$FORUM_TAB_NPCS, $FORUM_TAB_STUDENTS") > 0, "deux onglets de plus au forum")
    _ok(StringInStr($sForum, "BestiaryScreen_DrawAnimated(") > 0, "personnages dessines par-dessus la page en cache")
    Local $sScreen = FileRead(@ScriptDir & "\..\src\BestiaryScreen.au3")
    Local $aDrawers[13] = ["Render_DrawStaffRoomEinsteinAt(", "Render_DrawStaffRoomPeggyAt(", "Render_DrawStaffRoomEddyAt(", _
            "HomeMedic_DrawCellAt(", "Livreur_DrawSpriteAt(", "CorridorProf_DrawAt(", "Vieux_DrawAt(", "Skater_DrawAt(", _
            "PassantDog_DrawAt(", "Voleur_DrawAt(", "AssistVisual_DrawSpriteAt(", "ForeignAssistant_DrawAt(", _
            "Render_DrawBonaparteToGraphics("]
    Local $sNoDrawer = ""
    For $i = 0 To UBound($aDrawers) - 1
        If StringInStr($sScreen, $aDrawers[$i]) = 0 Then $sNoDrawer &= " " & $aDrawers[$i]
    Next
    _eq($sNoDrawer, "", "chaque PNJ dessine par la fonction de son module")
    Local $sCache = FileRead(@ScriptDir & "\..\src\StudentGraphicsCache.au3")
    _ok(StringInStr($sCache, "Student_DrawLookHeadToGraphics($hGraphics, $iSexRow") > 0 And _
            StringInStr($sCache, "Student_DrawLookBodyToGraphics($hGraphics, Student_GetSkinRgb($iIndex)") > 0, _
            "la classe dessine ses eleves par les couches d'un look")
    _ok(StringInStr($sScreen, "Student_DrawLookHeadToGraphics(") > 0, "l'editeur dessine par les memes couches")

    ; --- Buste des assistants (classement, forum, issue #1361) -----------------
    _Test_Section("Buste des assistants (#1361)")
    Local $aAlpha[5][3] = [[0, 0, 0], [0, 0, 0], [0, 255, 0], [255, 255, 255], [0, 0, 0]]
    _eq(BestiaryRules_FirstOpaqueRow($aAlpha, 3, 5), 2, "premiere ligne visible")
    Local $aEmpty[2][2] = [[0, 0], [0, 0]]
    _eq(BestiaryRules_FirstOpaqueRow($aEmpty, 2, 2), -1, "image vide")
    Local $iBx = 0, $iBy = 0, $iBs = 0
    BestiaryRules_BustRect(4, 26, 37, $iBx, $iBy, $iBs)
    _eq($iBs, 20, "carre de 20 px de la feuille (x 2 = 40 px)")
    _eq($iBx, 3, "centre en largeur dans l'image de 26 px")
    _eq($iBy, 3, "un pixel au-dessus de la tete")
    BestiaryRules_BustRect(0, 26, 37, $iBx, $iBy, $iBs)
    _eq($iBy, 0, "tete collee au bord : pas au-dessus de l'image")
    BestiaryRules_BustRect(30, 26, 37, $iBx, $iBy, $iBs)
    _eq($iBy, 17, "jamais sous le bas de l'image")
    BestiaryRules_BustRect(-1, 26, 37, $iBx, $iBy, $iBs)
    _eq($iBy, 0, "image vide : le haut")
    Local $sRankingScreen = FileRead(@ScriptDir & "\..\src\RankingScreen.au3")
    Local $sForumScreen = FileRead(@ScriptDir & "\..\src\ForumScreen.au3")
    _ok(StringInStr($sRankingScreen, "BestiaryScreen_DrawAssistantBust(") > 0, "le classement dessine le buste des assistants")
    _ok(StringInStr($sForumScreen, "BestiaryScreen_DrawAssistantBust(") > 0, "le forum dessine le buste des assistants")
    _ok(StringInStr($sScreen, "BestiaryScreen_DrawAssistantStill") = 0, "plus d'assistant en pied dans les portraits")
EndFunc

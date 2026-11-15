#include-once

; Logique du prof (issue #507) : texte flottant/tap text, correction des copies,
; gain d'XP et passage de niveau, type de boisson, changements de PV, animations
; speciales (pilule/boisson/repos), Teacher_Update. Fonctions Teacher_* extraites
; de main.au3 sans modification ; distinctes du rendu (RenderTeacher) et des
; cutscenes (TeacherCutscene). Globals/constantes restent declares dans main.au3.

Func Teacher_GetAssistantAssetByRosterIndex($iAssistantIndex)
    Local $aAssistantAssets[8] = [$ASSET_ASSIST_DWAYNE, $ASSET_ASSIST_EDDY, $ASSET_ASSIST_MUZOT, $ASSET_ASSIST_NUKE, $ASSET_ASSIST_PEGGY, $ASSET_ASSIST_SHERLOCK, $ASSET_ASSIST_TIPPEX, $ASSET_ASSIST_TIZOC]
    If $iAssistantIndex < 0 Or $iAssistantIndex >= UBound($aAssistantAssets) Then
        Return -1
    EndIf

    Return $aAssistantAssets[$iAssistantIndex]
EndFunc

Func Teacher_ShowFloatingText($sText, $iRgb, $iOutlineRgb = -1)
    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf
    Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $sText, $iRgb, $iOutlineRgb)
EndFunc

; Texte flottant "Twinoid" affiche a la fin de l'animation de prise de pilule :
; sommet de la tete, montee de 10px en fondu sur 1 seconde (constantes dediees).
Func Teacher_ShowTwinoidFloatingText()
    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf
    $iStartY -= 30
    Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $TWINOID_FLOAT_TEXT, $TWINOID_FLOAT_COLOR, _
            $TWINOID_FLOAT_OUTLINE, $TWINOID_FLOAT_RISE_PX, $TWINOID_FLOAT_DASH_MS, $TWINOID_FLOAT_FADE_MS, 0)
EndFunc

; Variante ancree sur l'assistant etranger (et non sur la tete de James), pour
; afficher les HP qu'il perd en absorbant des degats.
Func Teacher_ShowForeignAssistantFloatingText($sText, $iRgb, $iOutlineRgb = -1)
    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetForeignAssistantAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf
    Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $sText, $iRgb, $iOutlineRgb)
EndFunc

; $iRisePx / $iDashMs / $iFadeMs : montee verticale et duree de la courbe de
; fondu propres a CET item (defauts = comportement historique des pertes/gains HP),
; lus par item dans Render_DrawTeacherHpChanges (indices 11/12).
; $iDriftPx : derive horizontale (vers la gauche) pendant la phase de dash.
; Defaut = 18 (gains/pertes HP) ; passer 0 pour une montee strictement verticale.
; $iHoldMs : TENUE entre le dash et le fondu (issue #1047), le texte reste en place
; a pleine opacite. Defaut 0 = les deux phases historiques s'enchainent.
; $bEaseIn : le dash ENTRE en fondu (alpha 0 -> 1) et decelere (ease-out) au lieu
; de glisser lineairement a pleine opacite. Defaut False = dash historique.
Func Teacher_SpawnFloatingTextAt($iStartX, $iStartY, $sText, $iRgb, $iOutlineRgb = -1, _
        $iRisePx = 8, $iDashMs = $TEACHER_HP_CHANGE_DASH_MS, $iFadeMs = $TEACHER_HP_CHANGE_FADE_MS, _
        $iDriftPx = 18, $iHoldMs = 0, $bEaseIn = False)
    If $sText = "" Then
        Return
    EndIf

    Local $iBase = UBound($g_aTeacherHpChanges)
    ReDim $g_aTeacherHpChanges[$iBase + 1][$TEACHER_FLOAT_COLS]
    $g_aTeacherHpChanges[$iBase][0] = $iStartX
    $g_aTeacherHpChanges[$iBase][1] = $iStartY
    $g_aTeacherHpChanges[$iBase][2] = 0
    $g_aTeacherHpChanges[$iBase][3] = ($iDashMs + $iHoldMs + $iFadeMs) / 1000
    $g_aTeacherHpChanges[$iBase][4] = $g_aTeacherHpChanges[$iBase][3]
    $g_aTeacherHpChanges[$iBase][5] = $TEACHER_HP_CHANGE_TYPE_GAIN
    $g_aTeacherHpChanges[$iBase][6] = $iStartX - Render_ScaledOffset($iDriftPx)
    $g_aTeacherHpChanges[$iBase][7] = $iStartY - Render_ScaledOffset($iRisePx)
    $g_aTeacherHpChanges[$iBase][8] = $sText
    $g_aTeacherHpChanges[$iBase][9] = $iRgb
    $g_aTeacherHpChanges[$iBase][10] = $iOutlineRgb
    $g_aTeacherHpChanges[$iBase][11] = $iDashMs
    $g_aTeacherHpChanges[$iBase][12] = $iFadeMs
    $g_aTeacherHpChanges[$iBase][$TEACHER_FLOAT_HOLD_MS] = $iHoldMs
    $g_aTeacherHpChanges[$iBase][$TEACHER_FLOAT_EASE_IN] = $bEaseIn
EndFunc

; Sème un seul texte "tap" flottant a une position ecran donnee. $fDelaySeconds
; permet de differer son apparition (effet de frappe sequentielle). $iRisePx
; surcharge la hauteur de montee (-1 = $TCS_TAP_TEXT_RISE_PX) et $iLifeMs la
; duree de l'animation (-1 = $TCS_TAP_TEXT_LIFE_MS) ; la montee et le fondu
; restant exprimes en ratio de la duree de vie, ils suivent la surcharge.
Func Teacher_SpawnTapText($iScreenX, $iScreenY, $sText, $iRgb, $fDelaySeconds = 0, $iOutlineRgb = -1, $iFontSize = $TCS_TAP_TEXT_FONT_SIZE, $iRisePx = -1, $iLifeMs = -1)
    If $sText = "" Then
        Return
    EndIf
    If $iLifeMs < 0 Then
        $iLifeMs = $TCS_TAP_TEXT_LIFE_MS
    EndIf
    Local $iBase = UBound($g_aTeacherTapTexts)
    ReDim $g_aTeacherTapTexts[$iBase + 1][10]
    $g_aTeacherTapTexts[$iBase][0] = $iScreenX
    $g_aTeacherTapTexts[$iBase][1] = $iScreenY
    $g_aTeacherTapTexts[$iBase][2] = $sText
    $g_aTeacherTapTexts[$iBase][3] = $iRgb
    $g_aTeacherTapTexts[$iBase][4] = $iLifeMs / 1000
    $g_aTeacherTapTexts[$iBase][5] = $iLifeMs / 1000
    $g_aTeacherTapTexts[$iBase][6] = $fDelaySeconds
    $g_aTeacherTapTexts[$iBase][7] = $iOutlineRgb
    $g_aTeacherTapTexts[$iBase][8] = $iFontSize
    $g_aTeacherTapTexts[$iBase][9] = $iRisePx
EndFunc

; Sème une rafale de textes "tap" autour d'un node de la scene active.
; $iNode resolu en coord monde -> ecran, decale de ($iOffsetX, $iOffsetY).
; Chaque exemplaire est decale a droite de 0, 1 ou 2 pas de $iScatter selon son
; rang (TapScatter_OffsetX, issue #1121) et apparait avec un petit decalage
; temporel croissant (effet de frappe).
Func Teacher_SpawnTapTextBurst($iNode, $iOffsetX, $iOffsetY, $sText, $iRgb, $iRepeat, $iScatter)
    If $sText = "" Then
        Return
    EndIf
    If $iRgb = 0 Then
        $iRgb = 0xFFFFFF
    EndIf
    If $iRepeat < 1 Then
        $iRepeat = 1
    EndIf

    Local $iSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    Local $iWorldX = ScenePath_GetNodeWorldX($iSceneType, $iNode)
    Local $iWorldY = ScenePath_GetNodeWorldY($iSceneType, $iNode)
    Local $iBaseX = Render_WorldToScreenX($iWorldX) + Render_ScaledOffset($iOffsetX)
    Local $iBaseY = Render_WorldToScreenY($iWorldY) + Render_ScaledOffset($iOffsetY)

    For $i = 0 To $iRepeat - 1
        Local $iSpawnX = $iBaseX + Render_ScaledOffset(TapScatter_OffsetX($i, $iScatter))
        Local $fDelay = ($i * $TCS_TAP_TEXT_STAGGER_MS) / 1000
        Teacher_SpawnTapText($iSpawnX, $iBaseY, $sText, $iRgb, $fDelay)
    Next
EndFunc

; --- Onomatopee au-dessus de la tete d'un eleve (US #1008) -------------------
; ANCRAGE ET REGLAGES UNIQUES des textes "tap" semes sur un eleve : le nom d'un
; etat qui vient d'etre pose (State_NotifyStateApplied), le "Clic" du criterium,
; le "Oops" du lanceur d'objet et les onomatopees des mises en scene d'attaque.
; Les quatre sites recopiaient les memes cinq derniers arguments, deux d'entre eux
; sans aucune garde de borne sur l'eleve, et l'un avec un decalage horizontal
; divergent (le centre exact du composite, +7, contre le +6 de tous les autres).
;
; Unifie sur $STATE_APPLY_TAP_OFFSET_X : le feedback d'etat est visible plusieurs
; fois par cours, le deplacer de 2 px ecran n'a pas sa place dans une US de
; contenu. Aligner TOUS les habillages ancres sur un eleve sur le centre du
; composite -- y compris le Render_ScaledOffset(7) de Student_GetHeadScreenPoint
; -- merite son propre titre.
;
; Rafale EPARPILLEE (issue #1067) : $iScatter > 0 decale l'exemplaire de rang
; $iScatterIndex dans la rafale de 0, 1 ou 2 pas de $iScatter px de design vers la
; droite (TapScatter_OffsetX, issue #1121), et $iRisePx / $iLifeMs surchargent la
; montee et la duree de vie de la variante eleve. C'est le « tap » du reste du jeu
; (Teacher_SpawnTapTextBurst) pose sur la tete d'un eleve : l'ancrage reste ici,
; seul le semis change.
Func Teacher_SpawnStudentTapText($iStudent, $sText, $iRgb = $STATE_APPLY_TAP_RGB, $fDelaySeconds = 0, _
        $iScatter = 0, $iRisePx = $STUDENT_TAP_TEXT_RISE_PX, $iLifeMs = $STUDENT_TAP_TEXT_LIFE_MS, _
        $iScatterIndex = 0)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $sText = "" Then Return

    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X]) _
            + Render_ScaledOffset($STATE_APPLY_TAP_OFFSET_X + TapScatter_OffsetX($iScatterIndex, $iScatter))
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) _
            + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Teacher_SpawnTapText($iScreenX, $iScreenY, $sText, $iRgb, $fDelaySeconds, -1, _
            $TCS_TAP_TEXT_FONT_SIZE, $iRisePx, $iLifeMs)
EndFunc

Func Teacher_UpdateTapTexts()
    If UBound($g_aTeacherTapTexts) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $iWrite = 0
    Local $iCount = UBound($g_aTeacherTapTexts)
    For $i = 0 To $iCount - 1
        If $g_aTeacherTapTexts[$i][6] > 0 Then
            ; Encore en attente d'apparition : on consomme le delai sans vieillir.
            $g_aTeacherTapTexts[$i][6] -= $fDeltaSeconds
        Else
            $g_aTeacherTapTexts[$i][4] -= $fDeltaSeconds
        EndIf
        If $g_aTeacherTapTexts[$i][4] > 0 Then
            If $iWrite <> $i Then
                For $j = 0 To 9
                    $g_aTeacherTapTexts[$iWrite][$j] = $g_aTeacherTapTexts[$i][$j]
                Next
            EndIf
            $iWrite += 1
        EndIf
    Next

    If $iWrite <> $iCount Then
        ReDim $g_aTeacherTapTexts[$iWrite][10]
    EndIf
EndFunc

; Cinematique "correction des copies" : seme un "Prenom +0.5" flottant par
; eleve recompense (ceux de $g_aStudentsBeatenLastCourse), au-dessus de la tete
; de James, en apparition sequentielle. Couleurs texte + contour selon le genre.
Func Teacher_SpawnCorrectCopiesNames()
    Local $iCount = UBound($g_aStudentsBeatenLastCourse)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf

    Local $sBonus = " +" & Student_FormatGrade($GRADE_BONUS_PER_CORRECTED_COPY)
    Local $iShown = 0
    For $i = 0 To $iCount - 1
        Local $iStudent = $g_aStudentsBeatenLastCourse[$i]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        Local $iRgb = $TEACHER_CORRECT_NAME_BOY_COLOR
        Local $iOutline = $TEACHER_CORRECT_NAME_BOY_OUTLINE
        If Int($g_aStudents[$iStudent][$STUDENT_SEX]) = $STUDENT_SEX_FEMALE Then
            $iRgb = $TEACHER_CORRECT_NAME_GIRL_COLOR
            $iOutline = $TEACHER_CORRECT_NAME_GIRL_OUTLINE
        EndIf

        Local $sText = $g_aStudents[$iStudent][$STUDENT_NAME] & $sBonus
        Local $fDelay = ($iShown * $TEACHER_CORRECT_NAME_STAGGER_MS) / 1000
        Teacher_SpawnTapText($iStartX, $iStartY, $sText, $iRgb, $fDelay, $iOutline, $TEACHER_CORRECT_NAME_FONT_SIZE)
        $iShown += 1
    Next
EndFunc

; Prepare la montee sequentielle des notes (correction des copies) : une note par
; eleve recompense, appliquee avec le meme stagger que les prenoms flottants pour
; rester synchronisee. Demarre aussi le SFX d'ecriture en boucle (coupe en fin de
; correction par Room_OnCorrectEnd).
Func Teacher_StartCorrectCopiesGrades()
    ReDim $g_aCorrectCopiesGradeQueue[0][2]

    Local $iCount = UBound($g_aStudentsBeatenLastCourse)
    Local $iShown = 0
    For $i = 0 To $iCount - 1
        Local $iStudent = $g_aStudentsBeatenLastCourse[$i]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        Local $iBase = UBound($g_aCorrectCopiesGradeQueue)
        ReDim $g_aCorrectCopiesGradeQueue[$iBase + 1][2]
        $g_aCorrectCopiesGradeQueue[$iBase][0] = $iStudent
        $g_aCorrectCopiesGradeQueue[$iBase][1] = ($iShown * $TEACHER_CORRECT_NAME_STAGGER_MS) / 1000
        $iShown += 1
    Next

    If UBound($g_aCorrectCopiesGradeQueue) > 0 Then
        Sound_PlaySfxLoop($TEACHER_CORRECT_WRITE_SFX_LOOP)
    EndIf
EndFunc

; Applique chaque bonus de note quand son delai est ecoule (= apparition du prenom
; correspondant), et joue le SFX levelUp a ce moment-la.
Func Teacher_UpdateCorrectCopiesGrades()
    Local $iCount = UBound($g_aCorrectCopiesGradeQueue)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        $g_aCorrectCopiesGradeQueue[$i][1] -= $fDeltaSeconds
        If $g_aCorrectCopiesGradeQueue[$i][1] <= 0 Then
            Student_ApplyGradeDelta(Int($g_aCorrectCopiesGradeQueue[$i][0]), $GRADE_BONUS_PER_CORRECTED_COPY)
            Sound_PlaySfx($TEACHER_CORRECT_GRADE_SFX)
        Else
            If $iWrite <> $i Then
                $g_aCorrectCopiesGradeQueue[$iWrite][0] = $g_aCorrectCopiesGradeQueue[$i][0]
                $g_aCorrectCopiesGradeQueue[$iWrite][1] = $g_aCorrectCopiesGradeQueue[$i][1]
            EndIf
            $iWrite += 1
        EndIf
    Next

    If $iWrite <> $iCount Then
        ReDim $g_aCorrectCopiesGradeQueue[$iWrite][2]
    EndIf
EndFunc

; Applique immediatement tous les bonus de note encore en attente dans la file
; (normalement etales frame par frame par Teacher_UpdateCorrectCopiesGrades).
; Utilise par le fast-forward de fermeture (TeacherCutscene_SkipToEnd, issue
; #571) : la boucle de jeu ne tournera plus pour les drainer. Pas de SFX ni de
; coupure du loop d'ecriture ici : le callback de fin (Room_OnCorrectEnd) et la
; fermeture du son s'en chargent.
Func Teacher_FlushCorrectCopiesGrades()
    For $i = 0 To UBound($g_aCorrectCopiesGradeQueue) - 1
        Student_ApplyGradeDelta(Int($g_aCorrectCopiesGradeQueue[$i][0]), $GRADE_BONUS_PER_CORRECTED_COPY)
    Next
    ReDim $g_aCorrectCopiesGradeQueue[0][2]
EndFunc

Func Teacher_AnimateXpGain($iXpDelta)
    If $iXpDelta <= 0 Then
        Return
    EndIf

    Teacher_ShowFloatingText("+" & Int($iXpDelta) & "XP", $TEACHER_XP_CHANGE_COLOR, $TEACHER_XP_CHANGE_OUTLINE_COLOR)
    Sound_PlaySfx($TEACHER_XP_GAIN_SFX)
EndFunc

; $bSuppressAnimation (issue #682) : quand True, n'affiche pas immediatement le
; texte "+1 XP" - l'appelant (ex. Student_HandleDefeat/XpGainVfx_Trigger) gere
; lui-meme le declenchement, une fois son animation dediee terminee.
Func Teacher_AddExperience($iXpDelta, $bTrackInClass = True, $bSuppressAnimation = False)
    If $iXpDelta <= 0 Then
        Return False
    EndIf

    If Not Progression_CanTeacherGainExperience() Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_XP] += Int($iXpDelta)
    If $bTrackInClass And Scene_IsSchool() And Mission_HasActive() Then
        $g_tScene[$SCENE_PROF_XP_EARNED_IN_CLASS] += Int($iXpDelta)
    EndIf

    ; Le passage de niveau n'est plus appliqué ici (issue #379) : la barre d'XP
    ; reste pleine et un choix de skill est mis en attente. C'est le choix du
    ; skill (Teacher_ValidateLevelUp) qui validera le niveau et fera redescendre
    ; l'XP. L'XP continue de s'accumuler tant que le choix n'est pas fait.
    Teacher_RefreshPendingLevelUp()

    If Not $bSuppressAnimation Then
        Teacher_AnimateXpGain($iXpDelta)
    EndIf
    Return True
EndFunc

; Crée un choix de skill en attente quand la barre d'XP est pleine (XP >= requis)
; sans toucher au niveau ni à l'XP : la barre reste pleine jusqu'au choix. On ne
; crée qu'un seul choix à la fois ; les niveaux suivants s'enchaînent à la
; validation (Teacher_ValidateLevelUp).
;
; Cas particulier : si aucun skill n'est proposable (tous déjà débloqués),
; SkillChoice_OnLevelUp ne crée aucun choix. On valide alors le niveau
; immédiatement (comportement historique) pour ne jamais bloquer la progression
; — sans choix possible, la barre resterait pleine à l'infini.
Func Teacher_RefreshPendingLevelUp()
    While Not SkillChoice_HasPending()
        If Not Progression_CanTeacherGainExperience() Then
            Return
        EndIf

        Local $iXpRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
        If $iXpRequired <= 0 Or $g_tScene[$SCENE_PROF_XP] < $iXpRequired Then
            Return
        EndIf

        ; La ligne du niveau courant (celui quitté) porte le type de skill proposé.
        Local $iBefore = UBound($g_aSkillChoices)
        Local $sRewardType = Progression_GetRewardTypeForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
        SkillChoice_OnLevelUp(Int($g_tScene[$SCENE_PROF_LEVEL]) + 1, $sRewardType)
        If UBound($g_aSkillChoices) > $iBefore Then
            ; Choix créé : on attend que le joueur le valide (barre pleine).
            Return
        EndIf

        ; Aucun skill proposable : montée de niveau immédiate, puis on boucle
        ; pour enchaîner d'éventuels niveaux suivants.
        $g_tScene[$SCENE_PROF_XP] -= $iXpRequired
        $g_tScene[$SCENE_PROF_LEVEL] += 1
        If Progression_IsTeacherAtGradeCap() Then
            $g_tScene[$SCENE_PROF_XP] = 0
            Return
        EndIf
    WEnd
EndFunc

; Valide le passage de niveau au moment du choix du skill (issue #379) :
; incrémente le niveau, retire l'XP requise, gère le grade cap, puis ré-évalue
; pour enchaîner un éventuel niveau suivant (la barre reste pleine entre chaque
; choix tant que l'XP accumulée le permet).
Func Teacher_ValidateLevelUp()
    Local $iXpRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    If $iXpRequired <= 0 Or $g_tScene[$SCENE_PROF_XP] < $iXpRequired Then
        Return
    EndIf

    $g_tScene[$SCENE_PROF_XP] -= $iXpRequired
    $g_tScene[$SCENE_PROF_LEVEL] += 1

    If Progression_IsTeacherAtGradeCap() Then
        $g_tScene[$SCENE_PROF_XP] = 0
        Return
    EndIf

    Teacher_RefreshPendingLevelUp()
EndFunc

Func Teacher_GetDrinkTypeBase()
    Local $iDrinkType = Int($g_tScene[$SCENE_PROF_DRINK_TYPE])
    If $iDrinkType < $PROF_DRINK_TYPE_GLASS Then
        Return $PROF_DRINK_TYPE_GLASS
    EndIf
    If $iDrinkType > $PROF_DRINK_TYPE_JERRICAN Then
        Return $PROF_DRINK_TYPE_JERRICAN
    EndIf
    Return $iDrinkType
EndFunc

Func Teacher_GetDrinkType()
    ; batoit_upgrade : verre -> bouteille -> jerrican (cumul par niveau, plafonne au jerrican).
    Local $iDrinkType = Teacher_GetDrinkTypeBase() + SkillChoice_GetPassiveTotal("batoit_upgrade")
    If $iDrinkType > $PROF_DRINK_TYPE_JERRICAN Then
        Return $PROF_DRINK_TYPE_JERRICAN
    EndIf
    Return $iDrinkType
EndFunc

Func Teacher_GetDrinkHudAsset($iDrinkType = -1)
    If $iDrinkType < 0 Then
        $iDrinkType = Teacher_GetDrinkType()
    EndIf

    Switch $iDrinkType
        Case $PROF_DRINK_TYPE_BOTTLE
            Return $ASSET_HUD_ITEM_HEAL_1

        Case $PROF_DRINK_TYPE_JERRICAN
            Return $ASSET_HUD_ITEM_HEAL_2
    EndSwitch

    Return $ASSET_HUD_ITEM_HEAL
EndFunc

Func Teacher_GetDrinkAnimation($iDrinkType = -1)
    If $iDrinkType < 0 Then
        $iDrinkType = Teacher_GetDrinkType()
    EndIf

    Switch $iDrinkType
        Case $PROF_DRINK_TYPE_BOTTLE
            Return $JAMES_ANIM_FRONT_HEAL2

        Case $PROF_DRINK_TYPE_JERRICAN
            Return $JAMES_ANIM_FRONT_HEAL3
    EndSwitch

    Return $JAMES_ANIM_FRONT_HEAL1
EndFunc

Func Teacher_AnimateHpChange($iDelta)
    If $iDelta = 0 Then
        Return
    EndIf

    If $iDelta > 0 Then
        Local $iFeetX = 0
        Local $iFeetY = 0
        Local $iHeadX = 0
        Local $iHeadY = 0
        If Teacher_GetDrinkParticlePathPoints($iFeetX, $iFeetY, $iHeadX, $iHeadY) Then
            Particles_SpawnDrinkStream($iFeetX, $iFeetY, $iHeadX, $iHeadY)
        EndIf
    EndIf

    Local $iStartX = 0
    Local $iStartY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iStartX, $iStartY) Then
        Return
    EndIf

    Local $iBase = UBound($g_aTeacherHpChanges)
    ReDim $g_aTeacherHpChanges[$iBase + 1][$TEACHER_FLOAT_COLS]
    $g_aTeacherHpChanges[$iBase][0] = $iStartX
    $g_aTeacherHpChanges[$iBase][1] = $iStartY
    $g_aTeacherHpChanges[$iBase][2] = Abs($iDelta)
    $g_aTeacherHpChanges[$iBase][3] = ($TEACHER_HP_CHANGE_DASH_MS + $TEACHER_HP_CHANGE_FADE_MS) / 1000
    $g_aTeacherHpChanges[$iBase][4] = $g_aTeacherHpChanges[$iBase][3]
    If $iDelta > 0 Then
        $g_aTeacherHpChanges[$iBase][5] = $TEACHER_HP_CHANGE_TYPE_GAIN
    Else
        $g_aTeacherHpChanges[$iBase][5] = $TEACHER_HP_CHANGE_TYPE_LOSS
    EndIf
    $g_aTeacherHpChanges[$iBase][6] = $iStartX - Render_ScaledOffset(18)
    $g_aTeacherHpChanges[$iBase][7] = $iStartY - Render_ScaledOffset(8)
    If $iDelta > 0 Then
        $g_aTeacherHpChanges[$iBase][8] = "+" & Abs($iDelta)
        $g_aTeacherHpChanges[$iBase][9] = 0xFF8080
    Else
        $g_aTeacherHpChanges[$iBase][8] = "-" & Abs($iDelta)
        $g_aTeacherHpChanges[$iBase][9] = 0xFF5C5C
    EndIf
    $g_aTeacherHpChanges[$iBase][10] = -1
    $g_aTeacherHpChanges[$iBase][11] = $TEACHER_HP_CHANGE_DASH_MS
    $g_aTeacherHpChanges[$iBase][12] = $TEACHER_HP_CHANGE_FADE_MS
    $g_aTeacherHpChanges[$iBase][$TEACHER_FLOAT_HOLD_MS] = 0
    $g_aTeacherHpChanges[$iBase][$TEACHER_FLOAT_EASE_IN] = False
EndFunc

; Sursaut de James (issue #898). Un nouveau coup pendant le sursaut relance le
; compte a rebours plutot que d'en empiler un second.
Func Teacher_TriggerHitNudge()
    $g_hTeacherHitNudgeTimer = TimerInit()
EndFunc

Func Teacher_GetHitNudgeOffset(ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If $g_hTeacherHitNudgeTimer = 0 Then
        Return False
    EndIf

    If TimerDiff($g_hTeacherHitNudgeTimer) >= $TEACHER_HIT_NUDGE_DURATION_MS Then
        ; Retour instantane a la position d'origine, sans interpolation.
        $g_hTeacherHitNudgeTimer = 0
        Return False
    EndIf

    $iDx = $TEACHER_HIT_NUDGE_OFFSET_X
    $iDy = $TEACHER_HIT_NUDGE_OFFSET_Y
    Return True
EndFunc

Func Teacher_UpdateHpChanges()
    If UBound($g_aTeacherHpChanges) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    Local $iWrite = 0
    Local $iCount = UBound($g_aTeacherHpChanges)
    Local $iCols = UBound($g_aTeacherHpChanges, 2)
    For $i = 0 To $iCount - 1
        $g_aTeacherHpChanges[$i][3] -= $fDeltaSeconds
        If $g_aTeacherHpChanges[$i][3] > 0 Then
            If $iWrite <> $i Then
                For $j = 0 To $iCols - 1
                    $g_aTeacherHpChanges[$iWrite][$j] = $g_aTeacherHpChanges[$i][$j]
                Next
            EndIf
            $iWrite += 1
        EndIf
    Next

    If $iWrite <> $iCount Then
        ReDim $g_aTeacherHpChanges[$iWrite][$iCols]
    EndIf
EndFunc

; Aura du Twinoide (issue #832) : tant que le buff est actif, James porte, en plus
; de son glow permanent ($SCENE_PROF_GLOW_ACTIVE), une salve de particules Fx_Buff
; emise a cadence fixe. L'ancrage est celui attendu par l'emetteur (la tete) et il
; est pris en coordonnees MONDE : l'aura suit donc la camera comme les deplacements
; de James. Appele chaque frame ; hors buff, ne coute qu'un test de booleen.
Func Teacher_UpdateTwinoidAura()
    If Not $g_tScene[$SCENE_PROF_GLOW_ACTIVE] Or Not Scene_IsSchool() Then
        ; Remise a zero du timer : la premiere etincelle du prochain twinoide sort
        ; des la prise de pilule, sans attendre la fin d'un intervalle herite.
        $g_hTeacherTwinoidAuraFxTimer = 0
        Return
    EndIf

    If $g_hTeacherTwinoidAuraFxTimer <> 0 _
            And TimerDiff($g_hTeacherTwinoidAuraFxTimer) < $TWINOID_AURA_FX_INTERVAL_MS Then
        Return
    EndIf
    $g_hTeacherTwinoidAuraFxTimer = TimerInit()

    Local $iWorldX = 0
    Local $iWorldY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iWorldX, $iWorldY) Then
        Return
    EndIf
    Gfx_PlayAtWorld($TCS_GFX_BUFF, $iWorldX, $iWorldY)
EndFunc

Func Teacher_Update()
    If Teacher_UpdateSpecialAnimation() Then
        Return
    EndIf

    If NodeEditor_IsActive() And $g_iSceneMovePathCount > 0 Then
        If Teacher_FollowSceneMovePath() Then
            ScenePath_ClearCurrentPath()
        EndIf
        Teacher_UpdateAnimationFrame()
        Return
    EndIf

    ; Release (#1090) : deplacement au clavier (ZQSD), gel de James (Ctrl) et
    ; copie de ses coordonnees (²) sont des outils de developpement. La touche C
    ; (chapeaux), elle, reste aux joueurs.
    Local $bDevKeys = Not $GAME_IS_RELEASE
    Local $bMoveUpLeft = $bDevKeys And Input_IsKeyDown(0x51)
    Local $bMoveDownRight = $bDevKeys And Input_IsKeyDown(0x44)
    Local $bMoveUpRight = $bDevKeys And Input_IsKeyDown(0x5A)
    Local $bMoveDownLeft = $bDevKeys And Input_IsKeyDown(0x53)
    Local $fMoveX = 0
    Local $fMoveY = 0
    ; Pas pose AXE PAR AXE (et non sur la distance euclidienne comme les autres
    ; marcheurs) : au clavier, une diagonale iso doit avancer d'un pas plein en
    ; X et d'un demi-pas en Y, sinon les touches Q/D/Z/S ne se valent plus.
    Local $fDeltaSeconds = Engine_GetMoveDeltaSeconds()
    Local $fIsoStepX = $JAMES_MOVE_SPEED * $fDeltaSeconds
    Local $fIsoStepY = ($JAMES_MOVE_SPEED * 0.5) * $fDeltaSeconds
    Local $bCtrlNow = $bDevKeys And (Input_IsKeyDown(0x11) Or Input_IsKeyDown(0xA2) Or Input_IsKeyDown(0xA3))

    If $bCtrlNow Then
        Teacher_SetAnimation($JAMES_ANIM_FRONT_STAND)
        Teacher_UpdateAnimationFrame()
        Return
    EndIf

    ; James se leve du canape des qu'on le deplace au clavier. L'ancienne
    ; sortie de repos "au timer" ($SCENE_PROF_REST_TIMER), qui teleportait au
    ; node REST_EXIT et consommait le tour, a ete supprimee (issue #812) : le
    ; repos est une cinematique depuis longtemps, elle laisse ce timer a 0 et
    ; la consommation du tour appartient desormais au seul
    ; OffClass_FinishAction.
    If $g_tScene[$SCENE_PROF_RESTING] And ($bMoveUpLeft Or $bMoveDownRight Or $bMoveUpRight Or $bMoveDownLeft) Then
        $g_tScene[$SCENE_PROF_RESTING] = False
        $g_tScene[$SCENE_PROF_REST_TIMER] = 0
    EndIf

    If Engine_IsGameWindowActive() Then
        ; Touche « c » : change le chapeau porte (cycle nu + debloques, issue #444).
        Static Local $bHatKeyDown = False
        Local $bHatKeyNow = Input_IsKeyDown(0x43)
        If $bHatKeyNow And Not $bHatKeyDown Then
            Hats_CycleSelected()
        EndIf
        $bHatKeyDown = $bHatKeyNow

        If $bMoveUpLeft Then
            $fMoveX -= $fIsoStepX
            $fMoveY -= $fIsoStepY
            $g_tScene[$SCENE_PROF_FLIP_X] = True
            $g_tScene[$SCENE_PROF_FACING_BACK] = True
        EndIf
        If $bMoveDownRight Then
            $fMoveX += $fIsoStepX
            $fMoveY += $fIsoStepY
            $g_tScene[$SCENE_PROF_FLIP_X] = False
            $g_tScene[$SCENE_PROF_FACING_BACK] = False
        EndIf
        If $bMoveUpRight Then
            $fMoveX += $fIsoStepX
            $fMoveY -= $fIsoStepY
            $g_tScene[$SCENE_PROF_FACING_BACK] = True
            $g_tScene[$SCENE_PROF_FLIP_X] = False
        EndIf
        If $bMoveDownLeft Then
            $fMoveX -= $fIsoStepX
            $fMoveY += $fIsoStepY
            $g_tScene[$SCENE_PROF_FACING_BACK] = False
            $g_tScene[$SCENE_PROF_FLIP_X] = True
        EndIf

        $g_tScene[$SCENE_PROF_X] += $fMoveX
        $g_tScene[$SCENE_PROF_Y] += $fMoveY
        If($fMoveX <> 0 Or $fMoveY <> 0) Then
            ;ConsoleWrite("James : " & $g_tScene[$SCENE_PROF_X] + $g_tScene[$SCENE_ACTIVE_ROOM_X] & ", " & $g_tScene[$SCENE_PROF_Y] + $g_tScene[$SCENE_ACTIVE_ROOM_Y] & @CRLF)
        EndIf
        if($bDevKeys And Input_IsKeyDown(0xDE)) then
            ClipPut(Round($g_tScene[$SCENE_PROF_X]) & ", " & Round($g_tScene[$SCENE_PROF_Y]))
        EndIf

        If $g_tScene[$SCENE_PROF_X] < 0 Then
            $g_tScene[$SCENE_PROF_X] = 0
        EndIf
        If $g_tScene[$SCENE_PROF_Y] < 0 Then
            $g_tScene[$SCENE_PROF_Y] = 0
        EndIf
        If $g_tScene[$SCENE_PROF_X] > $g_tScene[$SCENE_WORLD_WIDTH] - $JAMES_FRAME_WIDTH Then
            $g_tScene[$SCENE_PROF_X] = $g_tScene[$SCENE_WORLD_WIDTH] - $JAMES_FRAME_WIDTH
        EndIf
        If $g_tScene[$SCENE_PROF_Y] > $g_tScene[$SCENE_WORLD_HEIGHT] - $JAMES_FRAME_HEIGHT Then
            $g_tScene[$SCENE_PROF_Y] = $g_tScene[$SCENE_WORLD_HEIGHT] - $JAMES_FRAME_HEIGHT
        EndIf
    EndIf

    ; En classe et pile sur le node tableau, James ecrit par defaut quand
    ; il ne fait rien. Ailleurs (dont en school hors-tableau), pose neutre.
    Local $iNextAnim
    If Teacher_IsAtSchoolBackboard() Then
        $iNextAnim = $JAMES_ANIM_FRONT_SCRIBE
    ElseIf $g_tScene[$SCENE_PROF_FACING_BACK] Then
        $iNextAnim = $JAMES_ANIM_BACK_STAND
    Else
        $iNextAnim = $JAMES_ANIM_FRONT_STAND
    EndIf

    If $fMoveX <> 0 Or $fMoveY <> 0 Then
        If $g_tScene[$SCENE_PROF_FACING_BACK] Then
            $iNextAnim = $JAMES_ANIM_BACK_WALK
        Else
            $iNextAnim = $JAMES_ANIM_FRONT_WALK
        EndIf
    ElseIf $g_tScene[$SCENE_PROF_RESTING] Then
        $iNextAnim = $JAMES_ANIM_FRONT_RELAX
        $g_tScene[$SCENE_PROF_FACING_BACK] = False
        $g_tScene[$SCENE_PROF_FLIP_X] = True
    EndIf

    ; Chez soi, apres une action, James est en pyjama : ses deplacements (et la
    ; pose immobile) basculent sur les poses pyjama de l'original (marche
    ; « pijama », arret « standPij », #1141). Le repos (RELAX) garde sa propre
    ; anim et n'est pas concerne.
    If $g_bHomePyjama And Scene_IsHome() And Not $g_tScene[$SCENE_PROF_RESTING] Then
        Local $bMovingNow = ($fMoveX <> 0 Or $fMoveY <> 0)
        If $g_tScene[$SCENE_PROF_FACING_BACK] Then
            $iNextAnim = ($bMovingNow ? $JAMES_ANIM_BACK_PIJAMA : $JAMES_ANIM_BACK_STAND_PIJ)
        Else
            $iNextAnim = ($bMovingNow ? $JAMES_ANIM_FRONT_PIJAMA : $JAMES_ANIM_FRONT_STAND_PIJ)
        EndIf
        Teacher_SetAnimation($iNextAnim)
        Teacher_UpdateAnimationFrame()
        Return
    EndIf
    Teacher_SetAnimation($iNextAnim)
    Teacher_UpdateAnimationFrame()
EndFunc

Func Teacher_HasSpecialAnimation()
    If TeacherCutscene_IsActive() Then Return True
    If CutsceneEditor_IsActive() Then Return True
    Return ($g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_NONE)
EndFunc

; ============================================================================
; Cote de la porte (US #830)
; ----------------------------------------------------------------------------
; Le mur de la classe qui porte la porte court le long de l'axe isometrique
; (2, -1) : les points d'un meme cote du mur partagent le signe de
; s = x + 2*y (en coordonnees RELATIVES a la salle active, comme les nodes
; ScenePath). Sur la ligne du couloir, DOOR_EXT (38, 64) et JAMES_COULOIR
; (-60, 113) donnent tous deux s = 166 ; cote salle, le node DOOR (63, 91)
; donne 245 et tous les postes de travail de James sont plus loin encore
; (BONJOUR 294, BACKBOARD 376). Le seuil est pose entre les deux.
;
; Sert au z-order : dans le couloir, James et le livreur doivent passer
; DEVANT le calque foreground (plans des salles voisines, dont leur
; mur-salle-X) au lieu d'etre recouverts par lui.
Global Const $SCHOOL_CORRIDOR_SIDE_THRESHOLD = 205

Func Teacher_IsPointInCorridor($fWorldX, $fWorldY)
    If Not Scene_IsSchool() Then
        Return False
    EndIf
    Local $fRelX = $fWorldX - $g_tScene[$SCENE_ACTIVE_ROOM_X]
    Local $fRelY = $fWorldY - $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    Return (($fRelX + (2 * $fRelY)) < $SCHOOL_CORRIDOR_SIDE_THRESHOLD)
EndFunc

; James est-il dans le couloir (au-dela de la porte) ? Vrai pendant l'arrivee
; en cours et la sortie de fin de cours.
Func Teacher_IsInCorridor()
    Return Teacher_IsPointInCorridor($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y])
EndFunc

Func Teacher_StartPillAnimation()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If $g_tScene[$SCENE_PROF_PILL_COUNT] <= 0 Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_PILL_COUNT] -= 1
    If $g_tScene[$SCENE_PROF_PILL_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_PILL_COUNT] = 0
    EndIf
    $g_aProfItemUsedThisTurn[2] = 1
    Hud_ClearSelection()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_PILL
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = False
    $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_FRONT_TWINOIDE
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
    Return True
EndFunc

Func Teacher_StartDrinkAnimation()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If $g_tScene[$SCENE_PROF_DRINK_COUNT] <= 0 Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_DRINK_COUNT] -= 1
    If $g_tScene[$SCENE_PROF_DRINK_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_DRINK_COUNT] = 0
    EndIf
    $g_aProfItemUsedThisTurn[0] = 1
    Hud_ClearSelection()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_DRINK
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = False
    $g_tScene[$SCENE_PROF_ANIM] = Teacher_GetDrinkAnimation()
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
    Return True
EndFunc

; Resout le triplet (scene_type, couch_node, exit_node) du REST pour la scene
; active. Renvoie True si la scene courante supporte REST (staff_room ou
; home), False sinon. Les nodes references sont initialises par
; ScenePath_EnsureGraphsInitialized (appele au boot via Game_Init).
Func Teacher_ResolveCurrentRestContext(ByRef $iSceneType, ByRef $iCouchNode, ByRef $iExitNode)
    If Scene_IsStaffRoom() Then
        $iSceneType = $SCENE_TYPE_STAFF_ROOM
        $iCouchNode = $STAFF_ROOM_PATH_NODE_REST_COUCH
        $iExitNode = $STAFF_ROOM_PATH_NODE_REST_EXIT
        Return True
    ElseIf Scene_IsHome() Then
        $iSceneType = $SCENE_TYPE_HOME
        $iCouchNode = $HOME_PATH_NODE_REST_COUCH
        $iExitNode = $HOME_PATH_NODE_REST_EXIT
        Return True
    EndIf
    Return False
EndFunc

; Action REPOS : clic sur le canape (staff_room ou home) et skill off-class
; offclass_rest. Le corps commun aux trois actions d'intercours (gardes, etat
; special anim, cinematique, SFX de validation, consommation du tour en fin
; d'animation) vit dans OffClassAction.au3 (issue #812).
Func Teacher_StartRestAction()
    Return OffClass_TryStartAction($OFFCLASS_ACTION_REST)
EndFunc

; Skill "Se mettre en arret-maladie" (offclass_sick_leave, salle des profs et
; home, disponible des que HP < 50% cf. condition "hp_below_half"). James part
; directement se coucher a home, malade : meme rendu que l'arret maladie
; forcee par un craquage nerveux (sprite ASSET_JAMES_MALADE). Le prochain
; cours est saute immediatement et marque "defaite" sur la timeline, exactement
; comme un cours perdu, pour atterrir directement a l'intercours suivant,
; toujours alite (cf. SickLeave_StartVoluntaryCutscene).
Func Teacher_StartSickLeaveAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Scene_IsRestRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    SickLeave_StartVoluntaryCutscene()
    Sound_PlaySfx("assets/sounds/sfx/21__SFX_actionSend.wav")
    Return True
EndFunc

; Resout (scene_type, chair_node, exit_node) pour CORRECT selon la scene active.
Func Teacher_ResolveCurrentCorrectContext(ByRef $iSceneType, ByRef $iChairNode, ByRef $iExitNode)
    If Scene_IsStaffRoom() Then
        $iSceneType = $SCENE_TYPE_STAFF_ROOM
        $iChairNode = $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR
        $iExitNode  = $STAFF_ROOM_PATH_NODE_CORRECT_EXIT
        Return True
    ElseIf Scene_IsHome() Then
        $iSceneType = $SCENE_TYPE_HOME
        $iChairNode = $HOME_PATH_NODE_CORRECT_CHAIR
        $iExitNode  = $HOME_PATH_NODE_CORRECT_CHAIR_EXIT
        Return True
    EndIf
    Return False
EndFunc

; Resout (scene_type, computer_exit_node, computer_node) pour
; SHARE_EXPERIENCE.
Func Teacher_ResolveCurrentShareContext(ByRef $iSceneType, ByRef $iComputerExitNode, ByRef $iComputerNode)
    If Scene_IsStaffRoom() Then
        $iSceneType = $SCENE_TYPE_STAFF_ROOM
        $iComputerExitNode = $STAFF_ROOM_PATH_NODE_COMPUTER_EXIT
        $iComputerNode = $STAFF_ROOM_PATH_NODE_COMPUTER
        Return True
    ElseIf Scene_IsHome() Then
        $iSceneType = $SCENE_TYPE_HOME
        $iComputerExitNode = $HOME_PATH_NODE_COMPUTER_EXIT
        $iComputerNode = $HOME_PATH_NODE_COMPUTER
        Return True
    EndIf
    Return False
EndFunc

; Action CORRECTION DES COPIES : clic sur les copies ou skill off-class
; offclass_correct_copies (corps commun dans OffClassAction.au3, issue #812).
Func Teacher_StartCorrectCopiesAction()
    Return OffClass_TryStartAction($OFFCLASS_ACTION_CORRECT)
EndFunc

; Action PARTAGE D'EXPERIENCE : clic sur l'ordinateur ou skill off-class
; offclass_share_experience (corps commun dans OffClassAction.au3, issue #812).
Func Teacher_StartShareExperienceAction()
    Return OffClass_TryStartAction($OFFCLASS_ACTION_SHARE)
EndFunc

; Valeur reelle du soin de l'action REPOS off-class : base + passif offclass_gain_up
; (cumul par niveau). Source unique partagee par le grant (RoomCutscenes) et par
; l'affichage des descriptions (token ::FREEHEAL::, issue #545).
Func Teacher_GetRestHealAmount()
    Return $TEACHER_REST_HEAL_AMOUNT + SkillChoice_GetPassiveTotal("offclass_gain_up")
EndFunc

; Valeur reelle du gain d'XP de l'action PARTAGE D'EXPERIENCE : base + passif
; offclass_gain_up. Source unique (grant + token ::XPBONUS::, issue #545).
Func Teacher_GetShareExperienceGain()
    Return $TEACHER_SHARE_EXPERIENCE_GAIN + SkillChoice_GetPassiveTotal("offclass_gain_up")
EndFunc

Func Teacher_StartGoToClassAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    ; Dispatch home -> goToBed cutscene (sleep -> next class).
    If Scene_IsHome() Then
        If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
            Return False
        EndIf
        Sound_PlaySfx("assets/sounds/sfx/21__SFX_actionSend.wav")
        ; Hub post-mission (mission validee) : le bouton « Nouvelle mission »
        ; joue la meme cinematique « aller au lit » que « Aller en cours »,
        ; puis ouvre l'ecran de choix de mission a la fin du fondu.
        If Not Mission_HasActive() Then
            Return Teacher_StartGoToBedAction(True)
        EndIf
        ; Level-up en inter-cours : le choix de skill s'intercale desormais
        ; APRES la cinematique (cf. Home_OnGoToBedEnd), pas au clic.
        Return Teacher_StartGoToBedAction()
    EndIf
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
        Return False
    EndIf
    Sound_PlaySfx("assets/sounds/sfx/21__SFX_actionSend.wav")

    ; Le choix de skill (level-up) s'intercale desormais APRES la cinematique
    ; (cf. StaffRoom_OnGoToClassEnd), pas au clic.
    Hud_ClearSelection()
    $g_bStaffRoomDoorOpen = False
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    StaffRoom_StartGoToClassCutscene()
    Return True
EndFunc

; $bNewMission = True : hub post-mission, le bouton « Nouvelle mission » joue la
; meme cinematique mais ouvre l'ecran de choix de mission a la fin (au lieu
; d'enchainer sur le prochain cours).
Func Teacher_StartGoToBedAction($bNewMission = False)
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Scene_IsHome() Then
        Return False
    EndIf

    Hud_ClearSelection()
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    Home_StartGoToBedCutscene($bNewMission)
    Return True
EndFunc

; Arret maladie (game over) : clic sur "Se lever !". Lance la cinematique de
; reveil "super James" (saut hors du lit, replique, gain de vie, cape super-pij)
; qui enchaine ensuite sur le prochain cours (cf. SickLeave_OnGetUpEnd).
Func Teacher_StartSickLeaveGetUpAction()
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If Not Mission_IsCurrentSceneSickLeave() Then
        Return False
    EndIf

    Hud_ClearSelection()
    ; Consomme l'arret maladie sur la cellule de pause courante : le home ne
    ; reaffichera plus le skin malade / "Se lever !" sur cette cellule, meme si
    ; le hub post-mission y est rendu apres validation (issue #403).
    Mission_RecordConsumedSickLeaveCell(RenderOutGameUi_GetActiveTimelineCell())
    $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = True
    SickLeave_StartGetUpCutscene()
    Return True
EndFunc

Func Teacher_StartSpongeAnimation($iStudent)
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $g_tScene[$SCENE_PROF_SPONGE_COUNT] <= 0 Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_SPONGE_COUNT] -= 1
    If $g_tScene[$SCENE_PROF_SPONGE_COUNT] < 0 Then
        $g_tScene[$SCENE_PROF_SPONGE_COUNT] = 0
    EndIf
    $g_aProfItemUsedThisTurn[1] = 1
    Hud_ClearSelection()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SPONGE
    $g_iTeacherSpecialTargetStudent = $iStudent
    $g_hTeacherSpecialAnimTimer = TimerInit()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = ($g_aStudents[$iStudent][$STUDENT_WORLD_X] < $g_tScene[$SCENE_PROF_X])
    $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_FRONT_LANCE
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    ReplayText_Request() ; action sans cout de tour : "Rejouez !" (#463)
    Return True
EndFunc

; True si James est en classe ET pile sur le node BACKBOARD. Sert a
; declencher l'animation WRITE par defaut quand il ne fait rien d'autre :
; si on a quitte le tableau, on retombe sur STAND_FACE/STAND_BACK normal.
Func Teacher_IsAtSchoolBackboard()
    If Not Scene_IsSchool() Then Return False
    Return Teacher_IsAtNode($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD)
EndFunc

Func Teacher_IsAtNode($iSceneType, $iNodeId)
    Local $iNodeX = ScenePath_GetNodeWorldX($iSceneType, $iNodeId)
    Local $iNodeY = ScenePath_GetNodeWorldY($iSceneType, $iNodeId)
    Return (Abs($g_tScene[$SCENE_PROF_X] - $iNodeX) < 1 _
            And Abs($g_tScene[$SCENE_PROF_Y] - $iNodeY) < 1)
EndFunc

Func Teacher_StopSpecialAnimation()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
    $g_bCorrectCopiesOverTable = False
    $g_hTeacherSpecialAnimTimer = 0
    $g_iTeacherSpecialTargetStudent = -1
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    ScenePath_ClearCurrentPath()
    If $g_tScene[$SCENE_PROF_RESTING] Then
        Teacher_SetAnimation($JAMES_ANIM_FRONT_RELAX)
        Return
    EndIf
    If Teacher_IsAtSchoolBackboard() Then
        Teacher_SetAnimation($JAMES_ANIM_FRONT_SCRIBE)
    ElseIf $g_tScene[$SCENE_PROF_FACING_BACK] Then
        Teacher_SetAnimation($JAMES_ANIM_BACK_STAND)
    Else
        Teacher_SetAnimation($JAMES_ANIM_FRONT_STAND)
    EndIf
EndFunc

Func Teacher_MoveTowardTarget($iTargetX, $iTargetY)
    Local $fSpeed = $JAMES_MOVE_SPEED * Engine_GetMoveDeltaSeconds()
    If TeacherCutscene_IsActive() Then
        $fSpeed *= TeacherCutscene_GetMoveSpeedMult()
    EndIf
    Local $fDeltaX = $iTargetX - $g_tScene[$SCENE_PROF_X]
    Local $fDeltaY = $iTargetY - $g_tScene[$SCENE_PROF_Y]
    Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))

    If $fDistance <= $fSpeed Or $fDistance < 1 Then
        $g_tScene[$SCENE_PROF_X] = $iTargetX
        $g_tScene[$SCENE_PROF_Y] = $iTargetY
        Return True
    EndIf

    Local $fStepRatio = $fSpeed / $fDistance
    $g_tScene[$SCENE_PROF_X] += $fDeltaX * $fStepRatio
    $g_tScene[$SCENE_PROF_Y] += $fDeltaY * $fStepRatio

    $g_tScene[$SCENE_PROF_FACING_BACK] = ($fDeltaY < 0)
    $g_tScene[$SCENE_PROF_FLIP_X] = ($fDeltaX <= 0)
    ; Hors cutscene on force toujours WALK_*. Pendant une cutscene, le step
    ; MOVE_* en cours decide (col 5 du step) de forcer ou non.
    Local $bForceWalkAnim = True
    If TeacherCutscene_IsActive() Then
        $bForceWalkAnim = $g_bTeacherCutsceneMoveUsesWalkAnim
    EndIf
    If $bForceWalkAnim Then
        ; Chez soi en pyjama (apres une action ou pendant l'aller-au-lit) : les
        ; deplacements pilotes par cutscene utilisent les anims de marche pyjama.
        ; Double garde Scene_IsHome() : le flag est deja vide en quittant home
        ; (Scene_SetActiveScene), mais on s'assure que le pyjama ne fuite jamais
        ; vers une autre scene.
        If $g_bHomePyjama And Scene_IsHome() Then
            If $g_tScene[$SCENE_PROF_FACING_BACK] Then
                $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_BACK_PIJAMA
            Else
                $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_FRONT_PIJAMA
            EndIf
        ElseIf $g_tScene[$SCENE_PROF_FACING_BACK] Then
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_BACK_WALK
        Else
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_FRONT_WALK
        EndIf
    EndIf
    Teacher_UpdateAnimationFrame()
    Return False
EndFunc

Func Teacher_FollowSceneMovePath()
    If $g_iSceneMovePathIndex >= $g_iSceneMovePathCount Then
        Return True
    EndIf

    Local $iTargetX = $g_aSceneMovePath[$g_iSceneMovePathIndex][0]
    Local $iTargetY = $g_aSceneMovePath[$g_iSceneMovePathIndex][1]
    $g_tScene[$SCENE_PROF_AUTO_TARGET_X] = $iTargetX
    $g_tScene[$SCENE_PROF_AUTO_TARGET_Y] = $iTargetY

    If Not Teacher_MoveTowardTarget($iTargetX, $iTargetY) Then
        Return False
    EndIf

    $g_iSceneMovePathIndex += 1
    Return ($g_iSceneMovePathIndex >= $g_iSceneMovePathCount)
EndFunc

Func Teacher_UpdateSpecialAnimation()
    If TeacherCutscene_IsActive() Then
        TeacherCutscene_Update()
        Return True
    EndIf
    ; Hors cutscene, une bulle SAY autonome peut etre affichee (replique decor,
    ; James reste en idle - issue #723). TeacherCutscene_Update ne tourne pas :
    ; on tick ici l'expiration de la bulle, sinon elle ne disparaitrait jamais.
    TeacherCutscene_UpdateAsyncOverlays()
    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE Then
        Return False
    EndIf

    Switch $g_iTeacherSpecialAnim
        Case $TEACHER_SPECIAL_ANIM_DRINK
            Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
            Local $iDrinkAnim = Teacher_GetDrinkAnimation()
            ; Le flux de soin part quand James porte la boisson a sa bouche = l'etape
            ; de "gorgee" de la sequence de l'original (la plus longue).
            Local $iParticlesStartMs = Teacher_GetDrinkStreamStartMs($iDrinkAnim)

            $g_tScene[$SCENE_PROF_ANIM] = $iDrinkAnim
            $g_tScene[$SCENE_PROF_FRAME] = JamesClip_GetColumnAtMs($iDrinkAnim, $iElapsedMs)

            If Not $g_bTeacherSpecialImpactTriggered And $iElapsedMs >= $iParticlesStartMs Then
                ; Regain d'un objet de boisson : il garde son propre SFX de soin.
                Scene_AdjustProfHp(Teacher_GetDrinkHealAmount($iDrinkAnim), False, False, False, True)
                $g_bTeacherSpecialImpactTriggered = True
            EndIf

            If $iElapsedMs >= Teacher_GetDrinkAnimationTotalDurationMs($iDrinkAnim) Then
                Teacher_StopSpecialAnimation()
            EndIf
            Return True

        Case $TEACHER_SPECIAL_ANIM_PILL
            Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
            ; Clip de l'original (twinoide, #1141) : James sort la pilule, la lance,
            ; elle tourne en l'air (interpolation de mouvement) et il l'avale. Le
            ; whoosh part avec le lancer, l'impact quand la pilule atteint la bouche.
            Local $iPillAnim = $JAMES_ANIM_FRONT_TWINOIDE
            Local $iThrowMs = 0, $iImpactMs = 0
            Teacher_GetPillTimings($iThrowMs, $iImpactMs)

            $g_tScene[$SCENE_PROF_ANIM] = $iPillAnim
            $g_tScene[$SCENE_PROF_FRAME] = JamesClip_GetColumnAtMs($iPillAnim, $iElapsedMs)

            ; Jet de la pilule en l'air (depart du projectile) : whoosh court.
            If Not $g_bTeacherSpecialThrowSoundTriggered And $iElapsedMs >= $iThrowMs Then
                Sound_PlaySfx("assets/sounds/sfx/45__SFX_windShort.wav")
                $g_bTeacherSpecialThrowSoundTriggered = True
            EndIf

            If Not $g_bTeacherSpecialImpactTriggered And $iElapsedMs >= $iImpactMs Then
                Local $iBurstX = 0
                Local $iBurstY = 0
                If Teacher_GetPillBurstScreenPoint($iBurstX, $iBurstY) Then
                    Particles_SpawnBurst($iBurstX, $iBurstY, $JAMES_GLOW_COLOR_RGB)
                EndIf
                Shockwaves_SpawnPillGroundWave($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y])
                Sound_PlaySfx("assets/sounds/sfx/103__SFX_explosion03.wav")
                $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = Not $g_tScene[$SCENE_PROF_GLOW_ACTIVE]
                $g_iTeacherTwinoidUsedActions = 0
                Teacher_ShowTwinoidFloatingText()
                $g_bTeacherSpecialImpactTriggered = True
            EndIf

            If $iElapsedMs >= JamesClip_GetDurationMs($iPillAnim) Then
                Teacher_StopSpecialAnimation()
            EndIf
            Return True

        Case $TEACHER_SPECIAL_ANIM_SPONGE
            Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
            ; Lancer de l'original (TA_Throw, #1141) : ses 3 images, puis le bras tendu
            ; (derniere) tenu pendant le vol de l'eponge.
            Local $iFrame = Int($iElapsedMs / $JAMES_SPONGE_THROW_FRAME_MS)
            If $iFrame > 2 Then
                $iFrame = 2
            EndIf

            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_FRONT_LANCE
            $g_tScene[$SCENE_PROF_FRAME] = $iFrame

            ; Jet de l'eponge (depart du projectile, fin des frames de lancer) : whoosh long.
            If Not $g_bTeacherSpecialThrowSoundTriggered And $iElapsedMs >= (3 * $JAMES_SPONGE_THROW_FRAME_MS) Then
                Sound_PlaySfx("assets/sounds/sfx/93__SFX_windLong.wav")
                $g_bTeacherSpecialThrowSoundTriggered = True
            EndIf

            If Not $g_bTeacherSpecialImpactTriggered And $iElapsedMs >= ((3 * $JAMES_SPONGE_THROW_FRAME_MS) + $JAMES_SPONGE_TO_TARGET_MS) Then
                Local $iImpactX = 0
                Local $iImpactY = 0
                If Student_GetHeadScreenPoint($g_iTeacherSpecialTargetStudent, $iImpactX, $iImpactY) Then
                    Particles_SpawnBurst($iImpactX, $iImpactY)
                EndIf
                Student_ApplySpongeEffect($g_iTeacherSpecialTargetStudent)
                $g_bTeacherSpecialImpactTriggered = True
            EndIf

            If $iElapsedMs >= ((3 * $JAMES_SPONGE_THROW_FRAME_MS) + $JAMES_SPONGE_TO_TARGET_MS + $JAMES_SPONGE_RETURN_MS) Then
                Teacher_StopSpecialAnimation()
            EndIf
            Return True

    EndSwitch

    Return False
EndFunc

Func Teacher_GetDrinkHealAmount($iAnim)
    Switch $iAnim
        Case $JAMES_ANIM_FRONT_HEAL2
            Return Items_GetDrinkHealAmountByDrinkType($PROF_DRINK_TYPE_BOTTLE)
        Case $JAMES_ANIM_FRONT_HEAL3
            Return Items_GetDrinkHealAmountByDrinkType($PROF_DRINK_TYPE_JERRICAN)
        Case Else
            Return Items_GetDrinkHealAmountByDrinkType($PROF_DRINK_TYPE_GLASS)
    EndSwitch
EndFunc

; Les boissons de soin jouent les clips de l'original (heal1/2/3 : verre,
; bouteille, jerrican), avec leur sequence et leurs durees (#1141). Une ETAPE de
; la sequence est une image tenue un temps donne ; plusieurs etapes peuvent
; montrer la meme colonne.
Func Teacher_GetDrinkFrameDurationMs($iAnim, $iStep)
    Return JamesClip_GetStepMs($iAnim, $iStep)
EndFunc

Func Teacher_GetDrinkAnimationTotalDurationMs($iAnim)
    Return JamesClip_GetDurationMs($iAnim)
EndFunc

; Delai (ms) avant le debut du flux de soin : debut de l'etape de "gorgee", la
; plus longue de la sequence (le verre reste a la bouche). Issue #593.
Func Teacher_GetDrinkStreamStartMs($iAnim)
    Local $iSteps = JamesClip_GetStepCount($iAnim)
    Local $iDrinkStep = 0
    Local $iMaxMs = -1
    For $i = 0 To $iSteps - 1
        Local $iMs = JamesClip_GetStepMs($iAnim, $i)
        If $iMs > $iMaxMs Then
            $iMaxMs = $iMs
            $iDrinkStep = $i
        EndIf
    Next

    Local $iStartMs = 0
    For $i = 0 To $iDrinkStep - 1
        $iStartMs += JamesClip_GetStepMs($iAnim, $i)
    Next
    Return $iStartMs
EndFunc

; Instants (ms depuis le debut du clip twinoide) du lancer de la pilule et de
; son arrivee a la bouche : debut de l'etape $JAMES_PILL_THROW_STEP, et debut de
; l'avant-derniere etape (fin de l'interpolation de mouvement de la pilule).
Func Teacher_GetPillTimings(ByRef $iThrowMs, ByRef $iImpactMs)
    Local $iAnim = $JAMES_ANIM_FRONT_TWINOIDE
    Local $iSteps = JamesClip_GetStepCount($iAnim)
    $iThrowMs = 0
    $iImpactMs = 0
    Local $iAcc = 0
    For $i = 0 To $iSteps - 1
        If $i = $JAMES_PILL_THROW_STEP Then $iThrowMs = $iAcc
        If $i = $iSteps - 2 Then $iImpactMs = $iAcc
        $iAcc += JamesClip_GetStepMs($iAnim, $i)
    Next
EndFunc

Func Teacher_GetDrinkParticlePathPoints(ByRef $iFeetX, ByRef $iFeetY, ByRef $iHeadX, ByRef $iHeadY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    Local $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)

    $iFeetX = $iDstX + Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    $iFeetY = $iDstY + Render_ScaledSize($JAMES_FRAME_HEIGHT) - Render_ScaledOffset(4)
    $iHeadX = $iFeetX
    $iHeadY = $iDstY + Render_ScaledOffset(7)
    Return True
EndFunc

; Clip vu au dernier tick : une animation posee directement dans
; $SCENE_PROF_ANIM, sans Teacher_SetAnimation, relance aussi son horloge.
Global $g_iTeacherClipAnimSeen = -1

Func Teacher_SetAnimation($iAnim)
    If $g_tScene[$SCENE_PROF_ANIM] = $iAnim Then
        Return
    EndIf

    $g_tScene[$SCENE_PROF_ANIM] = $iAnim
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    $g_iTeacherClipAnimSeen = $iAnim
EndFunc

; Fait avancer l'image de James (issue #1141). $SCENE_PROF_FRAME est une COLONNE
; de la feuille, c.-a-d. une image distincte du clip. Trois rythmes :
;   - marche : la sequence de l'original a cadence fixe ($WALK_FRAME_DEFAULT_MS par
;     etape) -- l'original la fait avancer au pas, pas a sa timeline ;
;   - cadence imposee par une cinematique ($g_iTeacherCutsceneAnimFrameMs) : les
;     colonnes en boucle a ce rythme, comme avant #1141 ;
;   - sinon : la sequence de l'original avec ses durees par image et son mode de
;     fin (boucle, une fois, reprise de boucle), depuis le debut du clip.
Func Teacher_UpdateAnimationFrame()
    ; Frame fige par une cinematique (TCS_JUMP_NODE / TCS_ANIM_ONCE) : on ne fait
    ; pas avancer le frame courant (le step le pilote lui-meme si besoin).
    If $g_bTeacherCutsceneAnimFrozen Then
        Return
    EndIf

    Local $iAnim = $g_tScene[$SCENE_PROF_ANIM]
    If $iAnim <> $g_iTeacherClipAnimSeen Then
        $g_iTeacherClipAnimSeen = $iAnim
        $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    EndIf
    Local $iElapsed = Int(TimerDiff($g_tScene[$SCENE_PROF_ANIM_TIMER]))

    If Teacher_IsWalkAnimation($iAnim) Then
        Local $iSteps = JamesClip_GetStepCount($iAnim)
        $g_tScene[$SCENE_PROF_FRAME] = JamesClip_GetStepColumn($iAnim, Mod(Int($iElapsed / $WALK_FRAME_DEFAULT_MS), $iSteps))
        Return
    EndIf

    If $g_iTeacherCutsceneAnimFrameMs > 0 Then
        Local $iFrameCount = Teacher_GetAnimationFrameCount($iAnim)
        If $iFrameCount <= 1 Then
            $g_tScene[$SCENE_PROF_FRAME] = 0
            Return
        EndIf
        If $iElapsed < $g_iTeacherCutsceneAnimFrameMs Then Return
        $g_tScene[$SCENE_PROF_FRAME] = Mod($g_tScene[$SCENE_PROF_FRAME] + 1, $iFrameCount)
        $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
        Return
    EndIf

    $g_tScene[$SCENE_PROF_FRAME] = JamesClip_GetColumnAtMs($iAnim, $iElapsed)
EndFunc


; True si l'anim est une des anims de marche de James (normale ou pyjama).
Func Teacher_IsWalkAnimation($iAnim)
    Switch $iAnim
        Case $JAMES_ANIM_FRONT_WALK, $JAMES_ANIM_BACK_WALK, _
                $JAMES_ANIM_FRONT_PIJAMA, $JAMES_ANIM_BACK_PIJAMA
            Return True
    EndSwitch
    Return False
EndFunc

; Boucle de pas de James liee physiquement au deplacement (issue #640). Appelee
; une fois par frame apres la mise a jour de James. On declenche les pas quand la
; position monde a reellement change cette frame ET que l'anim courante est une
; anim de marche. Comme tous les chemins de mouvement (clavier, chemin auto,
; cutscene) ecrivent $SCENE_PROF_X/Y et une anim WALK_*, le son suit sans qu'on
; ait a jumeler play/stop a chaque site. Le double critere ecarte deux faux pas :
;   - teleportation : grand saut d'1 frame, mais hors anim de marche ;
;   - anim de marche affichee a l'arret : anim de marche, mais position immobile.
Func Teacher_UpdateFootstepSound()
    Static Local $fPrevX = -99999, $fPrevY = -99999
    Local $fX = $g_tScene[$SCENE_PROF_X]
    Local $fY = $g_tScene[$SCENE_PROF_Y]
    Local $bMoved = (Abs($fX - $fPrevX) > 0.01 Or Abs($fY - $fPrevY) > 0.01)
    $fPrevX = $fX
    $fPrevY = $fY
    ; Boucle PARTAGEE avec les eleves (US #912) : un eleve qui traverse la salle
    ; (appel au tableau, changement de place, sortie de cours) fait des pas lui
    ; aussi, y compris quand James est immobile. Un seul alias sonore pour tout
    ; le monde : les pas tournent tant qu'au moins un marcheur avance.
    Sound_SetFootstepsActive(($bMoved And Teacher_IsWalkAnimation($g_tScene[$SCENE_PROF_ANIM])) _
            Or StudentWalk_IsAnyWalking())
EndFunc

; Nombre d'images distinctes (colonnes) d'un clip de James.
Func Teacher_GetAnimationFrameCount($iAnim)
    Return JamesClip_GetColumnCount($iAnim)
EndFunc

Func Teacher_GetSpongeAnimationProgress()
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_SPONGE Then
        Return -1
    EndIf

    Local $iStartMs = 3 * $JAMES_SPONGE_THROW_FRAME_MS
    Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
    If $iElapsedMs < $iStartMs Then
        Return -1
    EndIf

    Return ($iElapsedMs - $iStartMs)
EndFunc

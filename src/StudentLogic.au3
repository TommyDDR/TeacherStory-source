Global Const $STUDENT_EVENT_HAND_RAISE_CHANCE = 10
Global Const $STUDENT_EVENT_OBJECT_THROW_CHANCE = 5

; SFX joues quand un eleve subit des degats (perte d'ennui / de vie / mise KO).
Global Const $STUDENT_SFX_BOREDOM_LOSS = "assets/sounds/sfx/53__SFX_studentHit02.wav"
Global Const $STUDENT_SFX_HP_LOSS = "assets/sounds/sfx/106__SFX_studentHit01.wav"
Global Const $STUDENT_SFX_KO = "assets/sounds/sfx/20__SFX_studentHit03.wav"

; REGLE GENERALE (#808) : tout GAIN de point d'ennui sonne, d'ou qu'il vienne
; (skill, attaque d'eleve, moteur d'etats, debug). Le seul site de mutation de
; l'ennui etant Student_ApplyBoredomDelta, le son y est joue une fois par
; application -- pas une fois par point.
Global Const $STUDENT_SFX_BOREDOM_GAIN = "assets/sounds/sfx/73__SFX_debuff03.wav"

; Etincelles ($TCS_GFX_SHINE_MC) semees sur les points de betise/ennui d'un eleve
; qui vient d'encaisser une perte de BETISE sans y rester (#790) : un eleve mis KO
; par le coup ne les joue pas, il a deja sa mise en scene de defaite. La perte
; d'ennui seule ne les joue pas non plus.
;
; L'ancre reprend celle des barres de l'eleve (cf. Render_DrawStudentBars et ses
; sites d'appel : $iScrX + Render_ScaledSize(6), $iScrY - Render_ScaledSize(5)),
; mais en unites MONDE -- le calque gfx est a la resolution du monde, la mise a
; l'echelle ecran ne le concerne pas. C'est le milieu de la rangee de points :
; l'offset X des barres les centre sur cette ancre.
Global Const $STUDENT_HP_LOSS_SHINE_OFFSET_X = 6
Global Const $STUDENT_HP_LOSS_SHINE_OFFSET_Y = -5

Func Student_GetActiveCount()
    Local $iCount = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If State_IsStudentActive($i) Then
            $iCount += 1
        EndIf
    Next
    Return $iCount
EndFunc

; Texte flottant ancré au-dessus de la tête de l'élève $iStudent (même repère que
; le popup d'attaque : centre horizontal du composite, sommet du composite - 4).
; Délègue au sème générique Teacher_SpawnFloatingTextAt (coords écran).
Func Student_ShowFloatingText($iStudent, $sText, $iRgb, $iOutlineRgb = -1)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    Local $iAnchorX = $iScreenX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2))
    Local $iAnchorY = $iScreenY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP) - 4
    Teacher_SpawnFloatingTextAt($iAnchorX, $iAnchorY, $sText, $iRgb, $iOutlineRgb)
EndFunc

Func Student_TryTriggerSkillEvent($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If Skills_HasActiveEventTrigger() Then
        Return False
    EndIf

    Local $iRoll = Random(1, 100, 1)
    If $iRoll <= $STUDENT_EVENT_HAND_RAISE_CHANCE Then
        If Skills_QueueTeacherTurnEventForStudent("student_hand_raised", $iStudent, 1) Then
            Teacher_ShowFloatingText("Question", 0xFFCCE6FF)
            Return True
        EndIf
        Return False
    EndIf

    ; Chance d'apport d'objet augmentée par le passif item_bring_chance_pct
    ; (points de % cumulés par niveau).
    Local $iObjectChance = $STUDENT_EVENT_OBJECT_THROW_CHANCE + SkillChoice_GetPassiveTotal("item_bring_chance_pct")
    If Student_GetActiveCount() > 1 And $iRoll <= ($STUDENT_EVENT_HAND_RAISE_CHANCE + $iObjectChance) Then
        If Skills_QueueTeacherTurnEventForStudent("object_on_ground", $iStudent, 2) Then
            Teacher_ShowFloatingText("Objet au sol", $COLOR_FLOAT_PEACH)
            Return True
        EndIf
    EndIf

    Return False
EndFunc

Func Student_ResetForNewCourse()
    For $i = 0 To UBound($g_aStudents) - 1
        $g_aStudents[$i][$STUDENT_HP] = Int($g_aStudents[$i][$STUDENT_BASE_HP])
        $g_aStudents[$i][$STUDENT_BOREDOM] = Int($g_aStudents[$i][$STUDENT_BASE_BOREDOM])
        State_RemoveAllStudentStates($i)
        If $i < UBound($g_aStudentRuntimeFlags) Then
            $g_aStudentRuntimeFlags[$i] = ""
        EndIf
        Student_InvalidateStatusVisuals($i)
    Next

    ; Retard/exclusion (US #711) : remis a zero pour le nouveau cours (un exclu
    ; redevient disponible, un retardataire non arrive est oublie).
    LateStudent_ResetForNewCourse()
    ; Absence « toilettes » (US #735) : idem, personne ne reste dehors au
    ; changement de cours.
    RaiseHand_ResetForNewCourse()
    ; Objet lance (US #745) : rien ne traine au sol au debut d'un cours, et le
    ; lancer unique du cours redevient disponible.
    ClassroomObject_ResetForNewCourse()

    ReDim $g_aStudentPendingDefeatBoredomClears[0][4]
    ReDim $g_aStudentBoredomShiftIcons[0][14]
    ReDim $g_aStudentLossIcons[0][17]
    ReDim $g_aStudentPopIcons[0][10]
    ReDim $g_aStudentGradeFloats[0][5]
    ReDim $g_aStudentGradeFlashMs[0]
    ; Tours de tete (US #741) : etat visuel de la classe qui s'en va, personne ne
    ; doit demarrer le cours suivant avec la tete tournee.
    Student_ResetHeadTurns()
    ; File d'attaque sequencee (#609) : les entrees residuelles visent l'ancienne
    ; classe -> on les jette (sans appliquer) au demarrage d'un nouveau cours.
    Skills_ClearPendingSequencedAttacks()
    ; Idem pour un changement de tour reste en attente derriere elle (issue #810).
    Scene_ClearPendingTurnAdvance()
    ; Idem pour la reaction a « Enseigner » (US #785), purement visuelle.
    TeachAttack_ResetForNewCourse()
    ; Idem pour celle de « Concentration » (US #796).
    Concentration_ResetForNewCourse()
    ; Idem pour les craies de « Rappel a l'ordre » (US #802).
    OrderRecall_ResetForNewCourse()
    ; Idem pour la reaction d'« Interroger » (US #804).
    QuestionAttack_ResetForNewCourse()
    ; Idem pour la tirade du chouchou d'« Explications » (US #930).
    Explanations_ResetForNewCourse()
    ; Idem pour la vague de sursauts de « Fusil hypodermique » (US #940) -- et pour
    ; les visages etonnes, qui visent l'ancienne classe.
    HypoGun_ResetForNewCourse()
    ; Idem pour la vague de sursauts de « Sonnerie » (US #942) -- et pour ses coups
    ; d'alarme, qui ne doivent pas continuer a sonner sur la nouvelle classe.
    Sonnerie_ResetForNewCourse()
    ; Idem pour celle de « Punition generale » (US #806).
    GeneralPunishment_ResetForNewCourse()
    ; Idem pour celle de « Coup de pouce » (US #840).
    HelpingHand_ResetForNewCourse()
    ; Idem pour l'averse de « Grand nettoyage » (US #850).
    BigCleanup_ResetForNewCourse()
    ; Idem pour la reaction de « Reflechis un peu ! » (US #862).
    Think_ResetForNewCourse()
    ; Idem pour la vague de hops d'« Exercice » (US #878) -- et pour ses poses
    ; d'ecriture, qui tombent avec les etats de l'ancienne classe.
    Exercise_ResetForNewCourse()
    ; Idem pour la reaction d'« Explication apaisante » (US #883).
    Soothing_ResetForNewCourse()
    ; Idem pour l'averse de « Grand menage » (US #885).
    SpringCleaning_ResetForNewCourse()
    ; Idem pour la reaction d'« Hypnotisme » (US #891).
    Hypnosis_ResetForNewCourse()
    ; Idem pour la reaction de « Question vicieuse » (US #893).
    TrickQuestion_ResetForNewCourse()
    ; Idem pour la mise en scene du choix d'un chouchou (US #904) : jetee sans
    ; jouer, l'overlay de deblocage compris.
    PetSelect_ResetForNewCourse()
    ; Idem pour la reaction d'« Au tableau ! » (US #912).
    ToTheBoard_ResetForNewCourse()
    ; Idem pour la file d'entailles d'« Un peu de sérieux ! » (US #916).
    Serious_ResetForNewCourse()

    ; La liste des eleves battus au cours precedent (correction des copies) ne
    ; concerne que le cours qui vient de s'achever : on la vide des qu'un nouveau
    ; cours demarre (issue #537).
    ReDim $g_aStudentsBeatenLastCourse[0]
EndFunc

; Surbrillance de ligne au gain de note : 1 s pleine puis fondu de 500 ms.
Global Const $STUDENT_GRADE_FLASH_FADE_MS = 500
Global Const $STUDENT_GRADE_FLASH_TOTAL_MS = 1000 + $STUDENT_GRADE_FLASH_FADE_MS

; (Re)arme la surbrillance de la ligne de l'eleve : chaque gain repart de 1,5 s.
Func Student_TriggerGradeFlash($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    If UBound($g_aStudentGradeFlashMs) < UBound($g_aStudents) Then
        ReDim $g_aStudentGradeFlashMs[UBound($g_aStudents)]
    EndIf
    $g_aStudentGradeFlashMs[$iStudent] = $STUDENT_GRADE_FLASH_TOTAL_MS
EndFunc

Func Student_UpdateGradeFlashes()
    Local $iCount = UBound($g_aStudentGradeFlashMs)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $fDeltaMs <= 0 Then
        Return
    EndIf

    ; Un flash de note anime l'alpha d'une ligne de la liste de classe a chaque
    ; frame : on signale "au moins un actif" pour que RenderOutGameUi_ShouldRedraw
    ; reconstruise la cle complete chaque frame pendant l'anim (sinon le gate bon
    ; marche figerait l'estompage). Voir $g_bOutUiAnyGradeFlashActive.
    Local $bAnyFlashActive = False
    For $i = 0 To $iCount - 1
        If $g_aStudentGradeFlashMs[$i] > 0 Then
            $g_aStudentGradeFlashMs[$i] -= $fDeltaMs
            If $g_aStudentGradeFlashMs[$i] < 0 Then
                $g_aStudentGradeFlashMs[$i] = 0
            EndIf
            If $g_aStudentGradeFlashMs[$i] > 0 Then
                $bAnyFlashActive = True
            EndIf
        EndIf
    Next
    $g_bOutUiAnyGradeFlashActive = $bAnyFlashActive
EndFunc

; Alpha 0..255 de la surbrillance de la ligne (0 = pas de flash).
Func Student_GetGradeFlashAlpha($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudentGradeFlashMs) Then
        Return 0
    EndIf

    Local $fRemaining = $g_aStudentGradeFlashMs[$iStudent]
    If $fRemaining <= 0 Then
        Return 0
    EndIf
    If $fRemaining >= $STUDENT_GRADE_FLASH_FADE_MS Then
        Return 255
    EndIf
    Return Int(255 * ($fRemaining / $STUDENT_GRADE_FLASH_FADE_MS))
EndFunc

; Tours de tete des eleves assis (US #741) : toutes les 10 s chaque eleve a 5 %
; de chance de tourner la tete, qu'il soit en forme ou vaincu, et la remet droite
; entre 1 et 3 s plus tard. Micro-mouvement de vie : aucun impact gameplay, rien
; n'est sauvegarde. Le rendu ne fait pivoter que le groupe tete (tete, yeux,
; bouche, cheveux), comme le regard des eleves debout au passage du scooter
; (issue #707) ; cf. Student_DrawUpperHeadGroupMirroredToGraphics.
Global Const $STUDENT_HEAD_TURN_ROLL_PERIOD_MS = 10000
Global Const $STUDENT_HEAD_TURN_CHANCE_PERCENT = 5
Global Const $STUDENT_HEAD_TURN_MIN_MS = 1000
Global Const $STUDENT_HEAD_TURN_MAX_MS = 3000

Func Student_ResetHeadTurns()
    ReDim $g_aStudentHeadTurned[0]
    ReDim $g_aStudentHeadTurnNextRollMs[0]
    ReDim $g_aStudentHeadTurnEndMs[0]
EndFunc

Func Student_IsHeadTurned($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudentHeadTurned) Then
        Return False
    EndIf
    Return $g_aStudentHeadTurned[$iStudent]
EndFunc

; Le composite haut de l'eleve porte le tour de tete : le changement de valeur
; est vu par Student_EnsureCompositeUpper, qui recuit le bitmap et perime le
; composite de sa table (deux reconstructions par tour de tete, aucun cout par
; frame). Rien a bumper ici.
Func Student_SetHeadTurned($iStudent, $bTurned)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudentHeadTurned) Then
        Return
    EndIf
    $g_aStudentHeadTurned[$iStudent] = $bTurned
EndFunc

; Tirages et horloges par eleve : chaque eleve tourne la tete de son cote, aucun
; mouvement de groupe. Le premier tirage est reparti au hasard dans la periode
; pour que les 24 eleves ne testent pas leur chance a la meme frame.
Func Student_EnsureHeadTurnArrays()
    Local $iCount = UBound($g_aStudents)
    If UBound($g_aStudentHeadTurned) = $iCount Then
        Return
    EndIf

    Student_ResetHeadTurns()
    If $iCount = 0 Then
        Return
    EndIf
    ReDim $g_aStudentHeadTurned[$iCount]
    ReDim $g_aStudentHeadTurnNextRollMs[$iCount]
    ReDim $g_aStudentHeadTurnEndMs[$iCount]
    For $i = 0 To $iCount - 1
        $g_aStudentHeadTurned[$i] = False
        $g_aStudentHeadTurnNextRollMs[$i] = Random(0, $STUDENT_HEAD_TURN_ROLL_PERIOD_MS, 1)
        $g_aStudentHeadTurnEndMs[$i] = 0
    Next
EndFunc

Func Student_UpdateHeadTurns()
    Student_EnsureHeadTurnArrays()
    Local $iCount = UBound($g_aStudentHeadTurned)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $fDeltaMs <= 0 Then
        Return
    EndIf

    For $i = 0 To $iCount - 1
        ; Debout, en marche, exclu ou aux toilettes : le tour de tete ne vaut qu'a
        ; sa table. L'attente debout a son propre regard, pilote en groupe par la
        ; cinematique d'arrivee (issue #707).
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then
            Student_SetHeadTurned($i, False)
            ContinueLoop
        EndIf

        ; Eleve KO (US #856) : plus eligible au tour de tete, et une tete deja
        ; tournee au moment du KO est remise droite.
        If Student_IsKo($i) Then
            Student_SetHeadTurned($i, False)
            ContinueLoop
        EndIf

        If $g_aStudentHeadTurned[$i] Then
            $g_aStudentHeadTurnEndMs[$i] -= $fDeltaMs
            If $g_aStudentHeadTurnEndMs[$i] <= 0 Then
                Student_SetHeadTurned($i, False)
                ; Tete remise droite : la periode complete repart avant le
                ; prochain tirage (pas deux tours de tete qui s'enchainent).
                $g_aStudentHeadTurnNextRollMs[$i] = $STUDENT_HEAD_TURN_ROLL_PERIOD_MS
            EndIf
            ContinueLoop
        EndIf

        $g_aStudentHeadTurnNextRollMs[$i] -= $fDeltaMs
        If $g_aStudentHeadTurnNextRollMs[$i] > 0 Then
            ContinueLoop
        EndIf
        $g_aStudentHeadTurnNextRollMs[$i] = $STUDENT_HEAD_TURN_ROLL_PERIOD_MS
        If Random(1, 100, 1) > $STUDENT_HEAD_TURN_CHANCE_PERCENT Then
            ContinueLoop
        EndIf
        $g_aStudentHeadTurnEndMs[$i] = Random($STUDENT_HEAD_TURN_MIN_MS, $STUDENT_HEAD_TURN_MAX_MS, 1)
        Student_SetHeadTurned($i, True)
    Next
EndFunc

; Texte flottant "Note : +X" au-dessus de la tete de l'eleve : monte puis se stabilise et s'estompe.
Func Student_AnimateGradeFloat($iStudent, $iBonus)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $fAnimationLife = ($STUDENT_LOSS_ICON_MOVE_MS + $STUDENT_LOSS_ICON_FADE_MS) / 1000
    Local $iBase = UBound($g_aStudentGradeFloats)
    ReDim $g_aStudentGradeFloats[$iBase + 1][5]
    $g_aStudentGradeFloats[$iBase][0] = $iStudent
    $g_aStudentGradeFloats[$iBase][1] = $fAnimationLife
    $g_aStudentGradeFloats[$iBase][2] = $fAnimationLife
    Local $mGain[]
    $mGain["gain"] = Student_FormatGrade($iBonus)
    $g_aStudentGradeFloats[$iBase][3] = L10n_Get("LevelUp", $mGain)
    $g_aStudentGradeFloats[$iBase][4] = $GRADE_CHANGE_COLOR
EndFunc

Func Student_UpdateGradeFloats()
    If UBound($g_aStudentGradeFloats) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aStudentGradeFloats) - 1
        Local $fLife = $g_aStudentGradeFloats[$i][1] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        $g_aStudentGradeFloats[$i][1] = $fLife
        If $iWrite <> $i Then
            For $j = 0 To 4
                $g_aStudentGradeFloats[$iWrite][$j] = $g_aStudentGradeFloats[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentGradeFloats[$iWrite][5]
EndFunc

Func Student_CaptureBeatenLastCourse()
    ReDim $g_aStudentsBeatenLastCourse[0]

    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_HP]) > 0 Then
            ContinueLoop
        EndIf

        Local $iCount = UBound($g_aStudentsBeatenLastCourse)
        ReDim $g_aStudentsBeatenLastCourse[$iCount + 1]
        $g_aStudentsBeatenLastCourse[$iCount] = $i
    Next
EndFunc

Func Student_GetStateMask($iStudent)
    Return State_GetStudentStateMask($iStudent)
EndFunc

Func Student_ProcessDamageStateTimings($iStudent, $iEventValue)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iEventValue <= 0 Then
        Return
    EndIf

    Local $tDamageContext = State_CreateContext(-1, $iEventValue)
    State_ProcessStudentTiming($iStudent, "on_damage_taken", $tDamageContext)
EndFunc

Func Student_HandleDefeat($iStudent, $iEventValue, $sFlags = "", $iStateMask = -1)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    If $iStateMask < 0 Then
        $iStateMask = Student_GetStateMask($iStudent)
    EndIf

    ; On capture la note avant la defaite et le bonus de note eventuel apporte par le
    ; skill declencheur, afin que le texte flottant affiche la somme totale recue
    ; (bonus de rang + etats Note+1 + assistants + skill). On consomme le bonus en
    ; attente tout de suite pour qu'une defaite en chaine (voisins) ne le recupere pas.
    Local $fGradeBefore = Number($g_aStudents[$iStudent][$STUDENT_GRADE])
    Local $fSkillGradeBonus = $g_fPendingDefeatGradeBonus
    $g_fPendingDefeatGradeBonus = 0

    Local $tDefeatContext = State_CreateContext(-1, $iEventValue, $sFlags)
    State_ProcessStudentTiming($iStudent, "on_defeat", $tDefeatContext)
    State_RemoveAllStudentStates($iStudent)
    CourseAssistant_RegisterStudentDefeat($iStudent)
    ; L'animation "+1 XP" est differee : XpGainVfx_Trigger la declenchera une
    ; fois son animation dediee terminee (traits + etincelles vers James,
    ; issue #682).
    If Teacher_AddExperience(1, True, True) Then
        XpGainVfx_Trigger($iStudent, 1)
    EndIf
    Student_QueueDefeatBoredomClear($iStudent, $iStateMask)
    Student_AwardDefeatGradeByRow($iStudent)
    If $fSkillGradeBonus <> 0 Then
        Student_ApplyGradeDelta($iStudent, $fSkillGradeBonus)
    EndIf

    Local $fTotalGain = Number($g_aStudents[$iStudent][$STUDENT_GRADE]) - $fGradeBefore
    Student_AnimateGradeFloat($iStudent, $fTotalGain)

    ; Si c'etait le dernier eleve ciblable, un retardataire en attente entre
    ; immediatement (US #711), sans attendre le prochain tour.
    LateStudent_OnStudentDefeated()
    ; Idem pour un absent aux toilettes (US #735).
    RaiseHand_OnStudentDefeated()

    ; Dernier eleve battu (issue #810) : le cours se termine des la defaite, sans
    ; attendre un changement de tour qui n'arrivera peut-etre pas (action gratuite
    ; du chouchou) ou qui arriverait trop tard (cible differee d'une attaque
    ; sequencee). Place apres les deux entrees ci-dessus : un retardataire ou un
    ; absent qui revient repousse la victoire.
    Scene_CheckEndOfCourseAfterDefeat()
EndFunc

; A la defaite, la note de l'eleve augmente selon son rang dans la classe.
Func Student_AwardDefeatGradeByRow($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $iRow = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    Local $iBonus = 0
    If $iRow >= 0 And $iRow < UBound($g_aGradeBonusByRow) Then
        $iBonus = $g_aGradeBonusByRow[$iRow]
    EndIf

    If $iBonus > 0 Then
        Student_ApplyGradeDelta($iStudent, $iBonus)
    EndIf
EndFunc

Func Student_QueueDefeatBoredomClear($iStudent, $iStateMask)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $iBoredom = Int($g_aStudents[$iStudent][$STUDENT_BOREDOM])
    If $iBoredom <= 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aStudentPendingDefeatBoredomClears) - 1
        If Int($g_aStudentPendingDefeatBoredomClears[$i][0]) = $iStudent Then
            $g_aStudentPendingDefeatBoredomClears[$i][1] = $iBoredom
            $g_aStudentPendingDefeatBoredomClears[$i][2] = ($STUDENT_LOSS_ICON_MOVE_MS + $STUDENT_LOSS_ICON_FADE_MS) / 1000
            $g_aStudentPendingDefeatBoredomClears[$i][3] = $iStateMask
            Return
        EndIf
    Next

    Local $iCount = UBound($g_aStudentPendingDefeatBoredomClears)
    ReDim $g_aStudentPendingDefeatBoredomClears[$iCount + 1][4]
    $g_aStudentPendingDefeatBoredomClears[$iCount][0] = $iStudent
    $g_aStudentPendingDefeatBoredomClears[$iCount][1] = $iBoredom
    $g_aStudentPendingDefeatBoredomClears[$iCount][2] = ($STUDENT_LOSS_ICON_MOVE_MS + $STUDENT_LOSS_ICON_FADE_MS) / 1000
    $g_aStudentPendingDefeatBoredomClears[$iCount][3] = $iStateMask
EndFunc

Func Student_GetPendingDefeatBoredomStateMask($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return -1
    EndIf

    For $i = 0 To UBound($g_aStudentPendingDefeatBoredomClears) - 1
        If Int($g_aStudentPendingDefeatBoredomClears[$i][0]) = $iStudent Then
            Return Int($g_aStudentPendingDefeatBoredomClears[$i][3])
        EndIf
    Next

    Return -1
EndFunc

Func Student_UpdatePendingDefeatBoredomClears()
    If UBound($g_aStudentPendingDefeatBoredomClears) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aStudentPendingDefeatBoredomClears) - 1
        Local $iStudent = Int($g_aStudentPendingDefeatBoredomClears[$i][0])
        Local $iQueuedBoredom = Int($g_aStudentPendingDefeatBoredomClears[$i][1])
        Local $fDelay = Number($g_aStudentPendingDefeatBoredomClears[$i][2]) - $fDeltaSeconds
        Local $iQueuedStateMask = Int($g_aStudentPendingDefeatBoredomClears[$i][3])

        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        If $fDelay > 0 Then
            $g_aStudentPendingDefeatBoredomClears[$i][2] = $fDelay
            If $iWrite <> $i Then
                For $j = 0 To 3
                    $g_aStudentPendingDefeatBoredomClears[$iWrite][$j] = $g_aStudentPendingDefeatBoredomClears[$i][$j]
                Next
            EndIf
            $iWrite += 1
            ContinueLoop
        EndIf

        Local $iBoredom = Int($g_aStudents[$iStudent][$STUDENT_BOREDOM])
        If $iQueuedBoredom < $iBoredom Then
            $iBoredom = $iQueuedBoredom
        EndIf
        If $iBoredom > 0 Then
            Student_AnimateBoredomLoss($iStudent, $iBoredom, $iBoredom, 0, $iBoredom, $iQueuedStateMask)
            $g_aStudents[$iStudent][$STUDENT_BOREDOM] = 0
            Student_InvalidateStatusVisuals($iStudent)
        EndIf
    Next

    ReDim $g_aStudentPendingDefeatBoredomClears[$iWrite][4]
EndFunc

Func Student_InvalidateStatusVisuals($iStudent)
    ; Point de passage unique de toutes les mutations d'etats : c'est ici qu'on
    ; perime le memo du masque d'etats (issue #737). Avant le garde d'indice :
    ; un appel avec un indice hors bornes signale quand meme un changement.
    State_BumpStudentStateVersion()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    If $iStudent < UBound($g_aStudentBarsStatePacked) Then
        $g_aStudentBarsStatePacked[$iStudent] = -1
    EndIf
    If $g_tEngine[$ENGINE_HOVER_STUDENT] = $iStudent Then
        $g_sHoverCardCacheKey = ""
    EndIf
    If $g_tEngine[$ENGINE_DETAIL_STUDENT] = $iStudent Then
        $g_sDetailOverlayCacheKey = ""
    EndIf
EndFunc

Func Student_ClearNegativeAndCriticalEffects($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    Return State_RemoveNegativeAndCriticalStates($iStudent)
EndFunc

Func Student_CanAct($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If Not State_IsStudentActive($iStudent) Then
        Return False
    EndIf
    If State_StudentHasFlag($iStudent, "cannot_act") Then
        Return False
    EndIf
    Return True
EndFunc

Func Student_GetTurnActionCount($iStudent)
    If Not Student_CanAct($iStudent) Then
        Return 0
    EndIf

    Local $iCount = 1
    If State_StudentHasFlag($iStudent, "fast_turn_rate") Then
        $iCount += 1
    EndIf
    Return $iCount
EndFunc

Func Student_ResolveActionDamage($iStudent)
    Local $iDamage = 1
    State_ApplyPassiveScalarEffects($iStudent, "damage_dealt", $iDamage)
    If $iDamage < 0 Then
        $iDamage = 0
    EndIf

    If State_StudentHasRuntimeFlag($iStudent, "violent_attack") Then
        $iDamage += 1
        State_ClearStudentRuntimeFlag($iStudent, "violent_attack")
    EndIf

    Return Int($iDamage)
EndFunc

Func Student_ProcessTurnActions()
    If Not Scene_IsSchool() Then
        Return
    EndIf
    If $g_tScene[$SCENE_PROF_HP] <= 0 Then
        Return
    EndIf

    StudentAttacks_QueueTurn()
EndFunc

Func Student_FormatGrade($fGrade)
    Local $fRounded = Round(Number($fGrade) * 10) / 10
    If Abs($fRounded - Round($fRounded)) < 0.001 Then
        Return String(Int(Round($fRounded)))
    EndIf
    Return $fRounded
EndFunc

Func Student_ApplyGradeDelta($iStudent, $fDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $fDelta = 0 Then
        Return
    EndIf
    If $fDelta > 0 And State_StudentHasFlag($iStudent, "insensible") Then
        Return
    EndIf

    Local $fOldGrade = Number($g_aStudents[$iStudent][$STUDENT_GRADE])
    $g_aStudents[$iStudent][$STUDENT_GRADE] = Round(($fOldGrade + $fDelta) * 10) / 10
    If $g_aStudents[$iStudent][$STUDENT_GRADE] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_GRADE] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_GRADE] > 20 Then
        $g_aStudents[$iStudent][$STUDENT_GRADE] = 20
    EndIf

    Local $fActualDelta = Number($g_aStudents[$iStudent][$STUDENT_GRADE]) - $fOldGrade
    If $fActualDelta > 0 Then
        Student_TriggerGradeFlash($iStudent)
        If Mission_HasActive() Then
            $g_aStudents[$iStudent][$STUDENT_GRADE_GAINED_IN_CLASS] = _
                    Number($g_aStudents[$iStudent][$STUDENT_GRADE_GAINED_IN_CLASS]) + $fActualDelta
        EndIf
    EndIf
EndFunc

; Ajustement brut de la note en mode debug (F1) : +/- delta, clampe 0-20, sans
; flag insensible ni comptage GRADE_GAINED_IN_CLASS (pur outil debug, issue #343).
Func Student_ApplyDebugGradeDelta($iStudent, $iDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return False
    EndIf

    Local $iGrade = Number($g_aStudents[$iStudent][$STUDENT_GRADE]) + $iDelta
    If $iGrade < 0 Then
        $iGrade = 0
    ElseIf $iGrade > 20 Then
        $iGrade = 20
    EndIf
    $g_aStudents[$iStudent][$STUDENT_GRADE] = $iGrade
    Return True
EndFunc

Func Student_UpdateLossIcons()
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    If UBound($g_aStudentBoredomShiftIcons) > 0 Then
        Local $iShiftWrite = 0
        For $i = 0 To UBound($g_aStudentBoredomShiftIcons) - 1
            Local $fShiftLife = $g_aStudentBoredomShiftIcons[$i][3] - $fDeltaSeconds
            If $fShiftLife <= 0 Then
                ContinueLoop
            EndIf

            $g_aStudentBoredomShiftIcons[$i][3] = $fShiftLife
            If $iShiftWrite <> $i Then
                For $j = 0 To 13
                    $g_aStudentBoredomShiftIcons[$iShiftWrite][$j] = $g_aStudentBoredomShiftIcons[$i][$j]
                Next
            EndIf
            $iShiftWrite += 1
        Next

        ReDim $g_aStudentBoredomShiftIcons[$iShiftWrite][14]
    EndIf

    If UBound($g_aStudentLossIcons) > 0 Then
        Local $iWrite = 0
        For $i = 0 To UBound($g_aStudentLossIcons) - 1
            Local $fLife = $g_aStudentLossIcons[$i][3] - $fDeltaSeconds
            If $fLife <= 0 Then
                ContinueLoop
            EndIf

            $g_aStudentLossIcons[$i][3] = $fLife
            ; SFX joue au moment ou l'icone commence a bouger visuellement : tant
            ; que la vie restante depasse fLifeMax ([4]), l'icone est en phase de
            ; delai et reste immobile. Des qu'elle passe sous ce seuil, le son en
            ; attente ([15]) part une seule fois puis est efface. Les etincelles en
            ; attente ([16], #790) partent au meme instant, et pour la meme raison :
            ; sur une attaque mise en scene, l'appel a lieu $ATTACK_FX_TO_LOSS_MS
            ; avant que la perte ne se voie.
            If $fLife <= $g_aStudentLossIcons[$i][4] Then
                If $g_aStudentLossIcons[$i][15] <> "" Then
                    Sound_PlaySfx($g_aStudentLossIcons[$i][15])
                    $g_aStudentLossIcons[$i][15] = ""
                EndIf
                If $g_aStudentLossIcons[$i][16] Then
                    Student_PlayHpLossShine(Int($g_aStudentLossIcons[$i][0]))
                    $g_aStudentLossIcons[$i][16] = 0
                EndIf
            EndIf
            If $iWrite <> $i Then
                For $j = 0 To 16
                    $g_aStudentLossIcons[$iWrite][$j] = $g_aStudentLossIcons[$i][$j]
                Next
            EndIf
            $iWrite += 1
        Next

        ReDim $g_aStudentLossIcons[$iWrite][17]
    EndIf
EndFunc

; Etincelles sur la rangee de points de betise/ennui de l'eleve (#790). Armee par
; Student_AnimateHpLoss, jouee ici quand les icones perdues commencent a monter.
Func Student_PlayHpLossShine($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Gfx_PlayAtWorld($TCS_GFX_SHINE_MC, _
            Int($g_aStudents[$iStudent][$STUDENT_WORLD_X]) + $STUDENT_HP_LOSS_SHINE_OFFSET_X, _
            Int($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) + $STUDENT_HP_LOSS_SHINE_OFFSET_Y)
EndFunc

; Enregistre une icone "pop" d'apparition (#648) pour l'element $iAsset/$iSrcX qui
; vient d'apparaitre dans les barres de l'eleve. $iAnchorOffsetX/Y positionnent
; l'element (coin haut-gauche a taille normale) par rapport a l'ancre des barres
; ($iBaseX + Render_ScaledSize(6), $iBaseY - Render_ScaledSize(5)).
Func Student_QueuePopIcon($iStudent, $iAsset, $iSrcX, $iSrcW, $iSrcH, $iDrawW, $iDrawH, $iAnchorOffsetX, $iAnchorOffsetY)
    If $iDrawW <= 0 Or $iDrawH <= 0 Then
        Return
    EndIf

    Local $iBase = UBound($g_aStudentPopIcons)
    ReDim $g_aStudentPopIcons[$iBase + 1][10]
    $g_aStudentPopIcons[$iBase][0] = $iStudent
    $g_aStudentPopIcons[$iBase][1] = $iAsset
    $g_aStudentPopIcons[$iBase][2] = $iSrcX
    $g_aStudentPopIcons[$iBase][3] = $iSrcW
    $g_aStudentPopIcons[$iBase][4] = $iSrcH
    $g_aStudentPopIcons[$iBase][5] = $iDrawW
    $g_aStudentPopIcons[$iBase][6] = $iDrawH
    $g_aStudentPopIcons[$iBase][7] = $iAnchorOffsetX
    $g_aStudentPopIcons[$iBase][8] = $iAnchorOffsetY
    $g_aStudentPopIcons[$iBase][9] = $STUDENT_POP_ICON_MS / 1000
EndFunc

Func Student_UpdatePopIcons()
    If UBound($g_aStudentPopIcons) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aStudentPopIcons) - 1
        Local $fLife = $g_aStudentPopIcons[$i][9] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        $g_aStudentPopIcons[$i][9] = $fLife
        If $iWrite <> $i Then
            For $j = 0 To 9
                $g_aStudentPopIcons[$iWrite][$j] = $g_aStudentPopIcons[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentPopIcons[$iWrite][10]
EndFunc

Func Student_IsBoredomShiftActive($iStudent)
    If $iStudent < 0 Then
        Return False
    EndIf

    For $i = 0 To UBound($g_aStudentBoredomShiftIcons) - 1
        If $g_aStudentBoredomShiftIcons[$i][0] = $iStudent Then
            Return True
        EndIf
    Next

    Return False
EndFunc

Func Student_AnimateBoredomShift($iStudent, $iAmount, $iOldHp, $iNewHp, $iOldBoredom, $iOldStateMask)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iAmount <= 0 Then
        Return
    EndIf
    If $iOldBoredom <= 0 Or $iNewHp >= $iOldHp Then
        Return
    EndIf

    Local $iOldAsset = 0
    Local $iOldSpriteWidth = 0
    Local $iOldSpriteHeight = 0
    Local $iOldDrawSpriteWidth = 0
    Local $iOldDrawSpriteHeight = 0
    Local $iOldStepWidth = 0
    Local $iOldPadLeft = 0
    Local $iOldPadRight = 0
    Local $iOldStateWidth = 0
    Local $iOldTotalWidth = 0
    If Not Student_GetBarLayoutMetrics($iOldHp + $iOldBoredom, $iOldStateMask, $iOldAsset, $iOldSpriteWidth, $iOldSpriteHeight, $iOldDrawSpriteWidth, $iOldDrawSpriteHeight, $iOldStepWidth, $iOldPadLeft, $iOldPadRight, $iOldStateWidth, $iOldTotalWidth) Then
        Return
    EndIf

    Local $iNewAsset = 0
    Local $iNewSpriteWidth = 0
    Local $iNewSpriteHeight = 0
    Local $iNewDrawSpriteWidth = 0
    Local $iNewDrawSpriteHeight = 0
    Local $iNewStepWidth = 0
    Local $iNewPadLeft = 0
    Local $iNewPadRight = 0
    Local $iNewStateWidth = 0
    Local $iNewTotalWidth = 0
    Local $iNewStateMask = Student_GetStateMask($iStudent)
    Local $iLayoutStateMask = Student_GetPendingDefeatBoredomStateMask($iStudent)
    If $iLayoutStateMask >= 0 Then
        $iNewStateMask = $iLayoutStateMask
    EndIf
    If Not Student_GetBarLayoutMetrics($iNewHp + $iAmount, $iNewStateMask, $iNewAsset, $iNewSpriteWidth, $iNewSpriteHeight, $iNewDrawSpriteWidth, $iNewDrawSpriteHeight, $iNewStepWidth, $iNewPadLeft, $iNewPadRight, $iNewStateWidth, $iNewTotalWidth) Then
        Return
    EndIf

    If $iOldAsset < 0 Or $iOldAsset >= UBound($g_aAssets) Or $g_aAssets[$iOldAsset] = 0 Then
        Return
    EndIf

    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iBarX = $iBaseX + Render_ScaledSize(6)
    Local $iValuesStartX = $iBarX - $g_aStudentBarsValuesStartOffsetX[$iStudent]
    Local $iStartX = $iValuesStartX + ($iOldHp * $iOldStepWidth)
    Local $iEndX = $iValuesStartX + ($iNewHp * $iNewStepWidth)

    For $i = UBound($g_aStudentBoredomShiftIcons) - 1 To 0 Step -1
        If $g_aStudentBoredomShiftIcons[$i][0] <> $iStudent Then
            ContinueLoop
        EndIf

        For $j = $i To UBound($g_aStudentBoredomShiftIcons) - 2
            For $k = 0 To 13
                $g_aStudentBoredomShiftIcons[$j][$k] = $g_aStudentBoredomShiftIcons[$j + 1][$k]
            Next
        Next
        ReDim $g_aStudentBoredomShiftIcons[UBound($g_aStudentBoredomShiftIcons) - 1][14]
    Next

    Local $iBase = UBound($g_aStudentBoredomShiftIcons)
    ReDim $g_aStudentBoredomShiftIcons[$iBase + 1][14]
    $g_aStudentBoredomShiftIcons[$iBase][0] = $iStudent
    $g_aStudentBoredomShiftIcons[$iBase][1] = $iAmount
    $g_aStudentBoredomShiftIcons[$iBase][2] = $STUDENT_LOSS_ICON_MOVE_MS / 1000
    $g_aStudentBoredomShiftIcons[$iBase][3] = $g_aStudentBoredomShiftIcons[$iBase][2]
    $g_aStudentBoredomShiftIcons[$iBase][4] = $iOldAsset
    $g_aStudentBoredomShiftIcons[$iBase][5] = $iOldSpriteWidth
    $g_aStudentBoredomShiftIcons[$iBase][6] = $iOldSpriteHeight
    $g_aStudentBoredomShiftIcons[$iBase][7] = $iOldDrawSpriteWidth
    $g_aStudentBoredomShiftIcons[$iBase][8] = $iOldDrawSpriteHeight
    $g_aStudentBoredomShiftIcons[$iBase][9] = $iOldStepWidth
    $g_aStudentBoredomShiftIcons[$iBase][10] = $iNewStepWidth
    $g_aStudentBoredomShiftIcons[$iBase][11] = $iStartX
    $g_aStudentBoredomShiftIcons[$iBase][12] = $iEndX
    $g_aStudentBoredomShiftIcons[$iBase][13] = $iNewHp
EndFunc

Func Student_AnimateLossIcons($iStudent, $iType, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask, $iDelayMs = 0, $iHorizontalShiftSteps = 0, $sLossSfx = "", $bShine = False)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iAmount <= 0 Then
        Return
    EndIf

    Local $iAsset = $ASSET_LIFE_ENNUI
    If $iTotalBeforeLoss > 8 Then
        $iAsset = $ASSET_LIFE_ENNUI_SMALL1
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($iAsset)
    Local $iSheetHeight = Render_GetAssetHeight($iAsset)
    Local $iSpriteWidth = Int($iSheetWidth / 2)
    Local $iSrcX = 0
    If $iType = $STUDENT_LOSS_ICON_TYPE_BOREDOM Then
        $iSrcX = $iSpriteWidth
    EndIf

    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
    Local $iDrawSpriteWidth = Render_ScaledSize($iSpriteWidth) * $multi
    Local $iStepWidth = Render_ScaledSize($iSpriteWidth - 1) * $multi
    Local $iTotalWidth = ($iAmount * $iStepWidth) + ($iDrawSpriteWidth - $iStepWidth)
    Local $iOldAsset = 0
    Local $iOldSpriteWidth = 0
    Local $iOldSpriteHeight = 0
    Local $iOldDrawSpriteWidth = 0
    Local $iOldDrawSpriteHeight = 0
    Local $iOldStepWidth = 0
    Local $iOldPadLeft = 0
    Local $iOldPadRight = 0
    Local $iOldStateWidth = 0
    Local $iOldTotalWidth = 0
    If Not Student_GetBarLayoutMetrics($iOldHp + $iOldBoredom, $iOldStateMask, $iOldAsset, $iOldSpriteWidth, $iOldSpriteHeight, $iOldDrawSpriteWidth, $iOldDrawSpriteHeight, $iOldStepWidth, $iOldPadLeft, $iOldPadRight, $iOldStateWidth, $iOldTotalWidth) Then
        Return
    EndIf
    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iBarX = $iBaseX + Render_ScaledSize(6)
    Local $iStartX = $iBarX - $g_aStudentBarsValuesStartOffsetX[$iStudent]
    If $iType = $STUDENT_LOSS_ICON_TYPE_HP Then
        $iStartX += (($iOldHp - $iAmount) * $iOldStepWidth)
    Else
        $iStartX += (($iOldHp + $iOldBoredom - $iAmount) * $iOldStepWidth)
    EndIf

    Local $iBase = UBound($g_aStudentLossIcons)
    ReDim $g_aStudentLossIcons[$iBase + 1][17]
    Local $fAnimationLife = ($STUDENT_LOSS_ICON_MOVE_MS + $STUDENT_LOSS_ICON_FADE_MS) / 1000
    $g_aStudentLossIcons[$iBase][0] = $iStudent
    $g_aStudentLossIcons[$iBase][1] = $iType
    $g_aStudentLossIcons[$iBase][2] = $iAmount
    $g_aStudentLossIcons[$iBase][3] = $fAnimationLife + ($iDelayMs / 1000)
    $g_aStudentLossIcons[$iBase][4] = $fAnimationLife
    $g_aStudentLossIcons[$iBase][5] = $iAsset
    $g_aStudentLossIcons[$iBase][6] = $iSrcX
    $g_aStudentLossIcons[$iBase][7] = $iSpriteWidth
    $g_aStudentLossIcons[$iBase][8] = $iSheetHeight
    $g_aStudentLossIcons[$iBase][9] = $iTotalWidth
    $g_aStudentLossIcons[$iBase][10] = $iOldHp
    $g_aStudentLossIcons[$iBase][11] = $iOldBoredom
    $g_aStudentLossIcons[$iBase][12] = $iOldStateMask
    $g_aStudentLossIcons[$iBase][13] = $iStartX
    $g_aStudentLossIcons[$iBase][14] = $iHorizontalShiftSteps
    $g_aStudentLossIcons[$iBase][15] = $sLossSfx
    $g_aStudentLossIcons[$iBase][16] = $bShine ? 1 : 0
EndFunc

Func Student_AnimateHpLoss($iStudent, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask, $iDelayMs = 0)
    ; SFX de perte de vie, joue par Student_UpdateLossIcons quand l'icone commence
    ; a bouger. Les PV sont deja decrementes par l'appelant et cette fonction n'est
    ; appelee que sur une perte effective : PV <= 0 signifie donc que cette perte
    ; met l'eleve KO -> son dedie a la place du son standard.
    Local $bKo = (Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0)
    Local $sSfx = $bKo ? $STUDENT_SFX_KO : $STUDENT_SFX_HP_LOSS
    ; Meme distinction pour les etincelles (#790) : l'eleve qui survit au coup les
    ; joue sur ses points restants, celui qui tombe garde sa seule mise en scene de
    ; defaite.
    Student_AnimateLossIcons($iStudent, $STUDENT_LOSS_ICON_TYPE_HP, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask, $iDelayMs, 0, $sSfx, Not $bKo)
EndFunc

Func Student_AnimateBoredomLoss($iStudent, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask, $iHorizontalShiftSteps = 0)
    ; SFX de perte d'ennui, joue par Student_UpdateLossIcons au debut du mouvement.
    Student_AnimateLossIcons($iStudent, $STUDENT_LOSS_ICON_TYPE_BOREDOM, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask, 0, $iHorizontalShiftSteps, $STUDENT_SFX_BOREDOM_LOSS)
EndFunc

Func Student_ApplyHpDelta($iStudent, $iDelta, $bBypassStateModifiers = False, $sDefeatFlags = "", $iAnimationDelayMs = 0)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return
    EndIf

    If Not $bBypassStateModifiers Then
        $iDelta = State_ModifyStudentIncomingDelta($iStudent, $iDelta)
        If $iDelta = 0 Then
            Return
        EndIf
    EndIf

    Local $iOldHp = $g_aStudents[$iStudent][$STUDENT_HP]
    Local $iOldTotal = $iOldHp + $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldBoredom = $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldStateMask = Student_GetStateMask($iStudent)
    $g_aStudents[$iStudent][$STUDENT_HP] += $iDelta
    If $g_aStudents[$iStudent][$STUDENT_HP] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_HP] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_HP] > $g_aStudents[$iStudent][$STUDENT_HP_MAX] Then
        $g_aStudents[$iStudent][$STUDENT_HP] = $g_aStudents[$iStudent][$STUDENT_HP_MAX]
    EndIf

    If $g_aStudents[$iStudent][$STUDENT_HP] < $iOldHp Then
        Local $iDamageTaken = $iOldHp - $g_aStudents[$iStudent][$STUDENT_HP]
        Student_AnimateHpLoss($iStudent, $iDamageTaken, $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask, $iAnimationDelayMs)
        If $iOldBoredom > 0 And Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) > 0 Then
            Student_AnimateBoredomShift($iStudent, Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]), $iOldHp, Int($g_aStudents[$iStudent][$STUDENT_HP]), $iOldBoredom, $iOldStateMask)
        EndIf
        Student_ProcessDamageStateTimings($iStudent, $iDamageTaken)
        If $iOldHp > 0 And Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0 Then
            Student_HandleDefeat($iStudent, $iDamageTaken, $sDefeatFlags, $iOldStateMask)
        EndIf
    EndIf
EndFunc

Func Student_ApplyBoredomDelta($iStudent, $iDelta, $bBypassStateModifiers = False, $iFollowupHpLoss = 0)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return
    EndIf

    If Not $bBypassStateModifiers Then
        $iDelta = State_ModifyStudentIncomingDelta($iStudent, $iDelta)
        If $iDelta = 0 Then
            Return
        EndIf
    EndIf

    Local $iOldBoredom = $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldTotal = $g_aStudents[$iStudent][$STUDENT_HP] + $iOldBoredom
    Local $iOldHp = $g_aStudents[$iStudent][$STUDENT_HP]
    Local $iOldStateMask = Student_GetStateMask($iStudent)
    $g_aStudents[$iStudent][$STUDENT_BOREDOM] += $iDelta
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_BOREDOM] = 0
    EndIf

    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] < $iOldBoredom Then
        Local $iDamageTaken = $iOldBoredom - $g_aStudents[$iStudent][$STUDENT_BOREDOM]
        Student_AnimateBoredomLoss($iStudent, $iDamageTaken, $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask, $iFollowupHpLoss)
        Student_ProcessDamageStateTimings($iStudent, $iDamageTaken)
    ElseIf $g_aStudents[$iStudent][$STUDENT_BOREDOM] > $iOldBoredom Then
        ; Regle generale (#808) : un point d'ennui gagne sonne. Teste sur la valeur
        ; REELLEMENT posee, et non sur le delta demande : un modificateur d'etat a
        ; pu le ramener a rien. Plusieurs eleves servis dans la meme frame (effets
        ; 'all_students') n'ont qu'un alias MCI pour eux tous : les appels se
        ; rejouent l'un sur l'autre et s'entendent comme un seul son, c'est voulu.
        Sound_PlaySfx($STUDENT_SFX_BOREDOM_GAIN)
    EndIf
EndFunc

Func Student_ApplyLifeDelta($iStudent, $iDelta, $bBypassStateModifiers = False, $sDefeatFlags = "")
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return 0
    EndIf

    If $iDelta < 0 And Not $bBypassStateModifiers And State_StudentHasFlag($iStudent, "insensible") Then
        Return 0
    EndIf

    If Not $bBypassStateModifiers And $iDelta > 0 Then
        $iDelta = State_ModifyStudentIncomingDelta($iStudent, $iDelta)
        If $iDelta = 0 Then
            Return 0
        EndIf
    EndIf

    If $iDelta < 0 And Not $bBypassStateModifiers Then
        Local $iKnowledgeDamage = Abs(Int($iDelta))
        Local $tNextGainContext = State_CreateContext(-1, $iKnowledgeDamage, "|knowledge_gain_resolution|")
        State_ProcessStudentTiming($iStudent, "next_knowledge_gain", $tNextGainContext)
        $iKnowledgeDamage = Int(Number($tNextGainContext[$STATE_CONTEXT_EVENT_VALUE]))
        If $iKnowledgeDamage <= 0 Or Not State_IsStudentActive($iStudent) Then
            Return 0
        EndIf

        Local $iKnowledgeResist = State_GetStudentKnowledgeResistFactor($iStudent)
        If $iKnowledgeResist > 1 Then
            $iKnowledgeDamage = Int(Number($iKnowledgeDamage) / $iKnowledgeResist)
            If $iKnowledgeDamage <= 0 Then
                Return 0
            EndIf
        EndIf

        State_ApplyPassiveScalarEffects($iStudent, "damage_taken", $iKnowledgeDamage)
        If $iKnowledgeDamage <= 0 Then
            Return 0
        EndIf
        $iDelta = -Int($iKnowledgeDamage)
    EndIf

    Local $iOldHp = Int($g_aStudents[$iStudent][$STUDENT_HP])
    Local $iOldBoredom = Int($g_aStudents[$iStudent][$STUDENT_BOREDOM])

    If $iDelta < 0 Then
        Local $iRemainingDamage = Abs(Int($iDelta))
        Local $iBoredomDamage = 0
        Local $iHpDamage = 0
        Local $bKnowledgeGainProcessed = False
        Local $iOldTotal = $iOldHp + $iOldBoredom
        Local $iOldStateMask = Student_GetStateMask($iStudent)

        If $iRemainingDamage > 0 And $iOldBoredom > 0 Then
            $iBoredomDamage = $iRemainingDamage
            If $iBoredomDamage > $iOldBoredom Then
                $iBoredomDamage = $iOldBoredom
            EndIf
            $iRemainingDamage -= $iBoredomDamage
        EndIf

        If $iRemainingDamage > 0 And $iOldHp > 0 Then
            $iHpDamage = $iRemainingDamage
            If $iHpDamage > $iOldHp Then
                $iHpDamage = $iOldHp
            EndIf
            If Not $bBypassStateModifiers Then
                Local $tGainContext = State_CreateContext(-1, $iBoredomDamage + $iHpDamage, "|knowledge_gain_resolution|")
                State_ProcessStudentTiming($iStudent, "on_knowledge_gain", $tGainContext)
                $bKnowledgeGainProcessed = True
            EndIf
        EndIf

        Local $iAppliedDamage = $iBoredomDamage + $iHpDamage
        If $iAppliedDamage > 0 And Not $bBypassStateModifiers And Not $bKnowledgeGainProcessed Then
            Local $tPostGainContext = State_CreateContext(-1, $iAppliedDamage, "|knowledge_gain_resolution|")
            State_ProcessStudentTiming($iStudent, "on_knowledge_gain", $tPostGainContext)
        EndIf

        If $iBoredomDamage > 0 Then
            $g_aStudents[$iStudent][$STUDENT_BOREDOM] -= $iBoredomDamage
            If $g_aStudents[$iStudent][$STUDENT_BOREDOM] < 0 Then
                $g_aStudents[$iStudent][$STUDENT_BOREDOM] = 0
            EndIf
            Student_AnimateBoredomLoss($iStudent, $iBoredomDamage, $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask, $iHpDamage)
        EndIf

        If $iHpDamage > 0 Then
            $g_aStudents[$iStudent][$STUDENT_HP] -= $iHpDamage
            If $g_aStudents[$iStudent][$STUDENT_HP] < 0 Then
                $g_aStudents[$iStudent][$STUDENT_HP] = 0
            EndIf
            Local $iHpAnimationDelayMs = 0
            If $iBoredomDamage > 0 Then
                $iHpAnimationDelayMs = Int(($STUDENT_LOSS_ICON_MOVE_MS + $STUDENT_LOSS_ICON_FADE_MS) / 5)
            EndIf
            Student_AnimateHpLoss($iStudent, $iHpDamage, $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask, $iHpAnimationDelayMs)
            If $iOldBoredom > 0 And Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) > 0 Then
                Student_AnimateBoredomShift($iStudent, Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]), $iOldHp, Int($g_aStudents[$iStudent][$STUDENT_HP]), $iOldBoredom, $iOldStateMask)
            EndIf
        EndIf

        If $iAppliedDamage > 0 Then
            Student_ProcessDamageStateTimings($iStudent, $iAppliedDamage)
            If $iOldHp > 0 And Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0 Then
                Student_HandleDefeat($iStudent, $iAppliedDamage, $sDefeatFlags, $iOldStateMask)
            EndIf
            Student_InvalidateStatusVisuals($iStudent)
        EndIf

        Return -$iAppliedDamage
    EndIf

    Student_ApplyHpDelta($iStudent, $iDelta, True)
    Return Int($g_aStudents[$iStudent][$STUDENT_HP]) - $iOldHp
EndFunc

Func Student_ApplyLife2Delta($iStudent, $iDelta, $bBypassStateModifiers = False, $sDefeatFlags = "")
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return 0
    EndIf

    $iDelta = Int($iDelta)
    If $iDelta = 0 Then
        Return 0
    EndIf

    If $iDelta < 0 And Not $bBypassStateModifiers And State_StudentHasFlag($iStudent, "insensible") Then
        Return 0
    EndIf

    If Not $bBypassStateModifiers And $iDelta > 0 Then
        $iDelta = State_ModifyStudentIncomingDelta($iStudent, $iDelta)
        If $iDelta = 0 Then
            Return 0
        EndIf
    EndIf

    If $iDelta < 0 And Not $bBypassStateModifiers Then
        Local $iKnowledgeDamage = Abs(Int($iDelta))
        Local $tNextGainContext = State_CreateContext(-1, $iKnowledgeDamage, "|knowledge_gain_resolution|")
        State_ProcessStudentTiming($iStudent, "next_knowledge_gain", $tNextGainContext)
        $iKnowledgeDamage = Int(Number($tNextGainContext[$STATE_CONTEXT_EVENT_VALUE]))
        If $iKnowledgeDamage <= 0 Or Not State_IsStudentActive($iStudent) Then
            Return 0
        EndIf

        Local $iKnowledgeResist = State_GetStudentKnowledgeResistFactor($iStudent)
        If $iKnowledgeResist > 1 Then
            $iKnowledgeDamage = Int(Number($iKnowledgeDamage) / $iKnowledgeResist)
            If $iKnowledgeDamage <= 0 Then
                Return 0
            EndIf
        EndIf

        State_ApplyPassiveScalarEffects($iStudent, "damage_taken", $iKnowledgeDamage)
        If $iKnowledgeDamage <= 0 Then
            Return 0
        EndIf
        $iDelta = -Int($iKnowledgeDamage)
    EndIf

    Local $iOldHp = Int($g_aStudents[$iStudent][$STUDENT_HP])
    Local $iOldTotal = $iOldHp + Int($g_aStudents[$iStudent][$STUDENT_BOREDOM])
    Local $iOldBoredom = Int($g_aStudents[$iStudent][$STUDENT_BOREDOM])
    Local $iOldStateMask = Student_GetStateMask($iStudent)

    $g_aStudents[$iStudent][$STUDENT_HP] += $iDelta
    If $g_aStudents[$iStudent][$STUDENT_HP] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_HP] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_HP] > $g_aStudents[$iStudent][$STUDENT_HP_MAX] Then
        $g_aStudents[$iStudent][$STUDENT_HP] = $g_aStudents[$iStudent][$STUDENT_HP_MAX]
    EndIf

    If $g_aStudents[$iStudent][$STUDENT_HP] < $iOldHp Then
        Local $iDamageTaken = $iOldHp - $g_aStudents[$iStudent][$STUDENT_HP]
        If Not $bBypassStateModifiers Then
            Local $tGainContext = State_CreateContext(-1, $iDamageTaken, "|knowledge_gain_resolution|")
            State_ProcessStudentTiming($iStudent, "on_knowledge_gain", $tGainContext)
        EndIf
        Student_AnimateHpLoss($iStudent, $iDamageTaken, $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask)
        If $iOldBoredom > 0 And Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) > 0 Then
            Student_AnimateBoredomShift($iStudent, Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]), $iOldHp, Int($g_aStudents[$iStudent][$STUDENT_HP]), $iOldBoredom, $iOldStateMask)
        EndIf
        Student_ProcessDamageStateTimings($iStudent, $iDamageTaken)
        If $iOldHp > 0 And Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0 Then
            Student_HandleDefeat($iStudent, $iDamageTaken, $sDefeatFlags, $iOldStateMask)
        EndIf
    EndIf

    Return Int($g_aStudents[$iStudent][$STUDENT_HP]) - $iOldHp
EndFunc

Func Student_ApplySpongeEffect($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Student_ClearNegativeAndCriticalEffects($iStudent)
    Student_ApplyBoredomDelta($iStudent, -2)
EndFunc

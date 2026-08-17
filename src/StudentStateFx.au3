#include-once

; ============================================================================
; Effets d'etat TEMPORISES (US #1000)
; ----------------------------------------------------------------------------
; $STATE_VFX_TABLE (StudentStateVfx.au3) decrit le VISAGE qu'un etat porte : une
; colonne d'yeux, une de bouche, un effet de particules reseme a intervalle fixe.
; Trois etats demandent autre chose -- quelque chose qui EVOLUE :
;   - Enerve       : la tete rougit sur 500 ms puis se decolore sur 500 ms, UNE
;                    fois, a la pose de l'etat, avec nuage et papiers ;
;   - Mort de rire : la tete pompe d'1 px, en boucle, tant que l'etat tient ;
;   - Criterium    : un bruit de clic revient a intervalle ALEATOIRE.
; Ce module tient ces trois horloges. Les courbes elles-memes sont dans
; StateFxTiming.au3, sans dependance au jeu, pour etre couvertes depuis tests\.
;
; Le visage de l'enerve et du mort de rire, lui, reste dans la table : ce sont
; deux lignes de plus, rien a piloter. Seul ce qui bouge dans le temps vit ici.
;
; UN SEUL BALAYAGE des etats actifs par frame (comme StateVfx_DrawParticles) :
; les etats de tous les eleves sont dans un tableau a plat, une interrogation par
; eleve et par etat le reparcourrait en entier a chaque fois. Le balayage remplit
; des drapeaux par eleve, la passe suivante les consomme -- et c'est cette
; seconde passe qui remet a zero la tete des eleves qui ne rient PLUS, sans quoi
; leur bond resterait cuit dans leur composite.
; ============================================================================

Global Const $STATE_FX_CRITERIUM_SFX = "assets/sounds/sfx/100__SFX_criterium.wav"

; Horloge du module, demarree paresseusement au premier passage (meme convention
; que $g_hStateVfxTimer).
Global $g_hStateFxTimer = 0
; Debut du flash rouge de l'enerve, par indice d'eleve, en ms depuis
; $g_hStateFxTimer. -1 = pas de flash en cours.
Global $g_aStateFxAngerStartMs[0]
; Date du prochain bruit de criterium, meme unite. -1 = aucun bruit programme.
Global $g_aStateFxCriteriumNextMs[0]
; Drapeaux de la frame en cours, remplis par le balayage des etats actifs. Gardes
; d'une frame sur l'autre plutot que reconstruits : deux tableaux de la taille de
; la classe alloues 60 fois par seconde ne se justifient pas ici.
Global $g_aStateFxIsLaughing[0]
Global $g_aStateFxHasCriterium[0]

; Horloge du module en ms, demarree au premier appel.
Func StateFx_NowMs()
    If $g_hStateFxTimer = 0 Then
        $g_hStateFxTimer = TimerInit()
    EndIf
    Return TimerDiff($g_hStateFxTimer)
EndFunc

; Aligne les tableaux du module sur l'effectif courant. Les places ajoutees
; partent au repos ; celles deja tenues gardent leur echeance -- l'effectif ne
; bouge qu'entre deux cours.
Func StateFx_EnsureSchedule()
    Local $iOld = UBound($g_aStateFxAngerStartMs)
    Local $iNew = UBound($g_aStudents)
    If $iNew <= $iOld Then
        Return
    EndIf

    ReDim $g_aStateFxAngerStartMs[$iNew]
    ReDim $g_aStateFxCriteriumNextMs[$iNew]
    ReDim $g_aStateFxIsLaughing[$iNew]
    ReDim $g_aStateFxHasCriterium[$iNew]
    For $i = $iOld To $iNew - 1
        $g_aStateFxAngerStartMs[$i] = -1
        $g_aStateFxCriteriumNextMs[$i] = -1
        $g_aStateFxIsLaughing[$i] = False
        $g_aStateFxHasCriterium[$i] = False
    Next
EndFunc

; Remet le module a plat, effets compris : appele avec la reconstruction du cache
; graphique des eleves (nouvelle cohorte), sinon le chrono d'un enerve du cours
; precedent teindrait la tete de son remplacant.
Func StateFx_Reset()
    For $i = 0 To UBound($g_aStateFxAngerStartMs) - 1
        Student_SetHeadTintStep($i, 0)
        Student_SetHeadBobY($i, 0)
    Next
    ReDim $g_aStateFxAngerStartMs[0]
    ReDim $g_aStateFxCriteriumNextMs[0]
    ReDim $g_aStateFxIsLaughing[0]
    ReDim $g_aStateFxHasCriterium[0]
EndFunc

; Coup d'envoi du flash de l'enerve : la teinte de sa tete, son nuage et ses
; papiers. Appele a la POSE de l'etat (State_NotifyStateApplied), une seule fois
; -- l'etat peut ensuite tenir plusieurs tours sans que la tete re-rougisse.
; Les gardes de l'appelant (scene ecole, eleve present, feedback non supprime par
; un rechargement de sauvegarde) couvrent deja le cas ou rien n'est a l'ecran.
Func StateFx_BeginAngerFlash($iStudent)
    StateFx_EnsureSchedule()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxAngerStartMs) Then
        Return
    EndIf

    $g_aStateFxAngerStartMs[$iStudent] = StateFx_NowMs()
    Gfx_PlayAtStudent($TCS_GFX_CLOUD, $iStudent, $STATE_VFX_FX_OFFSET_X, $STATE_VFX_FX_OFFSET_Y)
    Gfx_PlayAtStudent($TCS_GFX_PAPERS, $iStudent, $STATE_VFX_FX_OFFSET_X, $STATE_VFX_FX_OFFSET_Y)
EndFunc

; Passe par frame de la scene ecole.
Func StateFx_Update()
    Local $iStudentCount = UBound($g_aStudents)
    If $iStudentCount = 0 Then
        Return
    EndIf
    StateFx_EnsureSchedule()

    For $i = 0 To $iStudentCount - 1
        $g_aStateFxIsLaughing[$i] = False
        $g_aStateFxHasCriterium[$i] = False
    Next

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $iStudent = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        If $iStudent < 0 Or $iStudent >= $iStudentCount Then
            ContinueLoop
        EndIf
        Switch Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
            Case $STUDENT_ETAT_ID_LAUGHING
                $g_aStateFxIsLaughing[$iStudent] = True
            Case $STUDENT_ETAT_ID_CRITERIUM
                $g_aStateFxHasCriterium[$iStudent] = True
        EndSwitch
    Next

    Local $fNowMs = StateFx_NowMs()
    For $i = 0 To $iStudentCount - 1
        Local $bVisible = StateVfx_IsVisibleFor($i)
        StateFx_UpdateAngerFlash($i, $fNowMs)
        StateFx_UpdateLaughBob($i, $fNowMs, $g_aStateFxIsLaughing[$i] And $bVisible)
        StateFx_UpdateCriteriumNoise($i, $fNowMs, $g_aStateFxHasCriterium[$i] And $bVisible)
    Next
EndFunc

; Teinte de la tete au fil du flash. La courbe repasse d'elle-meme par 0 a la fin
; (cf. StateFx_AngerTintStep) : le chrono est desarme APRES avoir pose ce 0, la
; tete retrouve donc sa couleur sans traitement particulier.
; Le flash n'est pas coupe si l'etat est retire entre-temps : c'est la reaction a
; la POSE de l'etat, une seconde de teinte, pas un marqueur de sa duree.
Func StateFx_UpdateAngerFlash($iStudent, $fNowMs)
    Local $fStartMs = $g_aStateFxAngerStartMs[$iStudent]
    If $fStartMs < 0 Then
        Return
    EndIf

    Local $fElapsedMs = $fNowMs - $fStartMs
    Student_SetHeadTintStep($iStudent, StateFx_AngerTintStep($fElapsedMs))
    If StateFx_IsAngerFlashOver($fElapsedMs) Then
        $g_aStateFxAngerStartMs[$iStudent] = -1
    EndIf
EndFunc

; Bond de la tete du mort de rire. Le dephasage par indice d'eleve evite que deux
; voisins pompent a l'unisson (meme intention que $STATE_VFX_FX_PHASE_STEP_MS
; pour les gerbes de particules).
Func StateFx_UpdateLaughBob($iStudent, $fNowMs, $bLaughing)
    If Not $bLaughing Then
        Student_SetHeadBobY($iStudent, 0)
        Return
    EndIf
    Student_SetHeadBobY($iStudent, StateFx_LaughBobY($fNowMs, $iStudent * $STATE_VFX_FX_PHASE_STEP_MS))
EndFunc

; Bruit de criterium : un clic plus une onomatopee, a intervalle aleatoire. La
; premiere echeance est tiree comme les suivantes -- un eleve qui vient de
; prendre l'etat n'attend donc jamais plus de $STATE_FX_CRITERIUM_MAX_MS.
Func StateFx_UpdateCriteriumNoise($iStudent, $fNowMs, $bHasCriterium)
    If Not $bHasCriterium Then
        $g_aStateFxCriteriumNextMs[$iStudent] = -1
        Return
    EndIf

    If $g_aStateFxCriteriumNextMs[$iStudent] < 0 Then
        $g_aStateFxCriteriumNextMs[$iStudent] = $fNowMs + Random($STATE_FX_CRITERIUM_MIN_MS, $STATE_FX_CRITERIUM_MAX_MS, 1)
        Return
    EndIf
    If $fNowMs < $g_aStateFxCriteriumNextMs[$iStudent] Then
        Return
    EndIf

    $g_aStateFxCriteriumNextMs[$iStudent] = $fNowMs + Random($STATE_FX_CRITERIUM_MIN_MS, $STATE_FX_CRITERIUM_MAX_MS, 1)
    Sound_PlaySfx($STATE_FX_CRITERIUM_SFX)
    ; Onomatopee au-dessus de la tete, meme ancrage et memes reglages que le nom
    ; d'un etat qui vient d'etre pose (State_NotifyStateApplied).
    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X]) + Render_ScaledSize($STATE_APPLY_TAP_OFFSET_X)
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Teacher_SpawnTapText($iScreenX, $iScreenY, L10n_Get("S_CriteriumNoise"), $STATE_APPLY_TAP_RGB, 0, -1, _
            $TCS_TAP_TEXT_FONT_SIZE, $STUDENT_TAP_TEXT_RISE_PX, $STUDENT_TAP_TEXT_LIFE_MS)
EndFunc

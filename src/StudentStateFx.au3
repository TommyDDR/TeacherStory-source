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
;   - Criterium    : un bruit de clic revient a intervalle ALEATOIRE ;
;   - Chantonne    : des notes s'envolent chaque seconde (issue #1201).
; Trois de plus depuis l'issue #1284, tous lus dans updatePose de l'original :
;   - Discute, Chantonne : a sa table, l'eleve PARLE (bouche qui s'ouvre et se
;                    ferme) ; celui qui discute regarde son interlocuteur ;
;   - Travail personnel : des etincelles jaillissent de sa copie.
; Et l'ATTENTE de l'eleve que rien n'occupe (issue #1285, Student.hx l. 905) : un
; regard tire toutes les 30 a 100 images parmi gauche, centre et droite, et un
; clignement a chaque tirage.
; Ce module tient ces horloges. Les courbes elles-memes sont dans
; StateFxTiming.au3, sans dependance au jeu, pour etre couvertes depuis tests\.
;
; Depuis l'US #1007, deux de ces mecaniques ne sont plus reservees aux etats :
; la teinte de tete (StateFx_BeginHeadTint, couleur et durees libres) et le bond
; (StateFx_SetBobOwnedByAnim, qui cede la main a une animation) servent aussi aux
; mises en scene d'attaque. Le flash de l'enerve n'est qu'un appelant parmi
; d'autres, et il n'y a toujours qu'UNE horloge de teinte par eleve.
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
; Debut de la teinte de tete en cours, par indice d'eleve, en ms depuis
; $g_hStateFxTimer. -1 = aucune teinte en cours. UNE SEULE horloge de teinte par
; eleve (US #1007) : le flash de l'enerve et la teinte d'une mise en scene
; ecrivent dans le meme palier, deux chronos concurrents s'y battraient.
Global $g_aStateFxTintStartMs[0]
; Couleur et durees de cette teinte, figees a l'armement.
Global $g_aStateFxTintRgb[0]
Global $g_aStateFxTintInMs[0]
Global $g_aStateFxTintOutMs[0]
; Date du prochain bruit de criterium, meme unite. -1 = aucun bruit programme.
Global $g_aStateFxCriteriumNextMs[0]
; Date de la prochaine gerbe de Chantonne, meme unite. -1 = eleve qui ne chante pas.
Global $g_aStateFxSingNextMs[0]
; Drapeaux de la frame en cours, remplis par le balayage des etats actifs. Gardes
; d'une frame sur l'autre plutot que reconstruits : deux tableaux de la taille de
; la classe alloues 60 fois par seconde ne se justifient pas ici.
Global $g_aStateFxIsLaughing[0]
Global $g_aStateFxHasCriterium[0]
Global $g_aStateFxIsSinging[0]
; Drapeaux de l'issue #1284, memes regles : l'eleve discute (et avec qui : la
; source de son etat, data.speakers.first() de l'original), il est en travail
; personnel, il porte un etat qui le fait taire (KO, endormi, tetanise).
Global $g_aStateFxIsChatting[0]
Global $g_aStateFxChatPartner[0]
Global $g_aStateFxHasBook[0]
Global $g_aStateFxIsSilenced[0]
; Bouche qui parle : l'eleve parle-t-il a cette frame, l'image de bouche ouverte
; en cours (-1 = bouche fermee, sa bouche au repos) et la date du prochain
; basculement, en ms depuis $g_hStateFxTimer.
Global $g_aStateFxIsTalking[0]
Global $g_aStateFxTalkMouth[0]
Global $g_aStateFxTalkNextMs[0]
; Date de la prochaine gerbe d'etincelles du travail personnel. -1 = aucune
; programmee : la premiere part des que l'eleve se met a ecrire.
Global $g_aStateFxBookNextMs[0]
; Attente de l'eleve (issue #1285) : son regard tire (-1, 0, +1), les ms qui
; restent avant le prochain tirage (waitingCpt de l'original, decompte seulement
; quand rien ne l'occupe), le depart de son clignement en ms depuis
; $g_hStateFxTimer (-1 = aucun) et les yeux que ce clignement lui donne a cette
; frame (-1 = les siens).
Global $g_aStateFxIdleLook[0]
Global $g_aStateFxIdleWaitMs[0]
Global $g_aStateFxBlinkStartMs[0]
Global $g_aStateFxBlinkEyes[0]
; Bond de tete tenu par une ANIMATION (US #1007). Tant qu'il l'est, la passe du
; rire ci-dessous ne touche plus au bond de cet eleve -- ni pour le poser, ni
; pour le remettre a 0, ce qu'elle fait par frame et qui ecraserait en silence
; le bond de l'animation. C'est l'animation qui rend la tete a sa place en
; sortant (StateFx_ReleaseBob).
Global $g_aStateFxBobAnimOwned[0]
; Debut du rire en cours de l'eleve mort de rire (horloge du module), -1 sinon.
Global $g_aStateFxLaughStartMs[0]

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
    Local $iOld = UBound($g_aStateFxTintStartMs)
    Local $iNew = UBound($g_aStudents)
    If $iNew <= $iOld Then
        Return
    EndIf

    ReDim $g_aStateFxTintStartMs[$iNew]
    ReDim $g_aStateFxTintRgb[$iNew]
    ReDim $g_aStateFxTintInMs[$iNew]
    ReDim $g_aStateFxTintOutMs[$iNew]
    ReDim $g_aStateFxCriteriumNextMs[$iNew]
    ReDim $g_aStateFxSingNextMs[$iNew]
    ReDim $g_aStateFxIsLaughing[$iNew]
    ReDim $g_aStateFxHasCriterium[$iNew]
    ReDim $g_aStateFxIsSinging[$iNew]
    ReDim $g_aStateFxBobAnimOwned[$iNew]
    ReDim $g_aStateFxLaughStartMs[$iNew]
    ReDim $g_aStateFxIsChatting[$iNew]
    ReDim $g_aStateFxChatPartner[$iNew]
    ReDim $g_aStateFxHasBook[$iNew]
    ReDim $g_aStateFxIsSilenced[$iNew]
    ReDim $g_aStateFxIsTalking[$iNew]
    ReDim $g_aStateFxTalkMouth[$iNew]
    ReDim $g_aStateFxTalkNextMs[$iNew]
    ReDim $g_aStateFxBookNextMs[$iNew]
    ReDim $g_aStudentRestLook[$iNew]
    ReDim $g_aStateFxIdleLook[$iNew]
    ReDim $g_aStateFxIdleWaitMs[$iNew]
    ReDim $g_aStateFxBlinkStartMs[$iNew]
    ReDim $g_aStateFxBlinkEyes[$iNew]
    For $i = $iOld To $iNew - 1
        $g_aStateFxTintStartMs[$i] = -1
        $g_aStateFxTintRgb[$i] = $COLOR_STUDENT_HEAD_ANGER_RGB
        $g_aStateFxTintInMs[$i] = $STATE_FX_ANGER_FLASH_IN_MS
        $g_aStateFxTintOutMs[$i] = $STATE_FX_ANGER_FLASH_OUT_MS
        $g_aStateFxCriteriumNextMs[$i] = -1
        $g_aStateFxSingNextMs[$i] = -1
        $g_aStateFxIsLaughing[$i] = False
        $g_aStateFxHasCriterium[$i] = False
        $g_aStateFxIsSinging[$i] = False
        $g_aStateFxBobAnimOwned[$i] = False
        $g_aStateFxLaughStartMs[$i] = -1
        $g_aStateFxIsChatting[$i] = False
        $g_aStateFxChatPartner[$i] = -1
        $g_aStateFxHasBook[$i] = False
        $g_aStateFxIsSilenced[$i] = False
        $g_aStateFxIsTalking[$i] = False
        $g_aStateFxTalkMouth[$i] = -1
        $g_aStateFxTalkNextMs[$i] = 0
        $g_aStateFxBookNextMs[$i] = -1
        $g_aStudentRestLook[$i] = 0
        ; Premier tirage reparti sur la plage : les eleves ne tournent pas tous
        ; la tete a la meme frame en debut de cours.
        $g_aStateFxIdleLook[$i] = 0
        $g_aStateFxIdleWaitMs[$i] = Random() * StateFx_IdleWaitMs(Random())
        $g_aStateFxBlinkStartMs[$i] = -1
        $g_aStateFxBlinkEyes[$i] = -1
    Next
EndFunc

; Remet le module a plat, effets compris : appele avec la reconstruction du cache
; graphique des eleves (nouvelle cohorte), sinon le chrono d'un enerve du cours
; precedent teindrait la tete de son remplacant.
Func StateFx_Reset()
    For $i = 0 To UBound($g_aStateFxTintStartMs) - 1
        Student_SetHeadTintStep($i, 0)
        Student_SetHeadBobY($i, 0)
        ; Decalage de tete pose par une animation (US #1007) : range ici aussi,
        ; sinon une mise en scene interrompue par un changement de cohorte
        ; laisserait la tete du remplacant de travers.
        Student_SetHeadOffset($i, 0, 0)
    Next
    ReDim $g_aStateFxTintStartMs[0]
    ReDim $g_aStateFxTintRgb[0]
    ReDim $g_aStateFxTintInMs[0]
    ReDim $g_aStateFxTintOutMs[0]
    ReDim $g_aStateFxCriteriumNextMs[0]
    ReDim $g_aStateFxSingNextMs[0]
    ReDim $g_aStateFxIsLaughing[0]
    ReDim $g_aStateFxHasCriterium[0]
    ReDim $g_aStateFxIsSinging[0]
    ReDim $g_aStateFxBobAnimOwned[0]
    ReDim $g_aStateFxLaughStartMs[0]
    ReDim $g_aStateFxIsChatting[0]
    ReDim $g_aStateFxChatPartner[0]
    ReDim $g_aStateFxHasBook[0]
    ReDim $g_aStateFxIsSilenced[0]
    ReDim $g_aStateFxIsTalking[0]
    ReDim $g_aStateFxTalkMouth[0]
    ReDim $g_aStateFxTalkNextMs[0]
    ReDim $g_aStateFxBookNextMs[0]
    ReDim $g_aStudentRestLook[0]
    ReDim $g_aStateFxIdleLook[0]
    ReDim $g_aStateFxIdleWaitMs[0]
    ReDim $g_aStateFxBlinkStartMs[0]
    ReDim $g_aStateFxBlinkEyes[0]
EndFunc

; Coup d'envoi du flash de l'enerve : la teinte de sa tete, son nuage et ses
; papiers. Appele a la POSE de l'etat (State_NotifyStateApplied), une seule fois
; -- l'etat peut ensuite tenir plusieurs tours sans que la tete re-rougisse.
; Les gardes de l'appelant (scene ecole, eleve present, feedback non supprime par
; un rechargement de sauvegarde) couvrent deja le cas ou rien n'est a l'ecran.
; Coup d'envoi d'une teinte de tete quelconque (US #1007) : couleur et durees de
; montee / descente libres. Le flash de l'enerve ci-dessus en est le premier
; client, le fx.teint des partitions le deuxieme ($SKS_TEINT, issue #1136).
; Une teinte deja en cours sur cet eleve est REMPLACEE : la derniere demande
; gagne, plutot que de melanger deux couleurs dans un seul palier.
Func StateFx_BeginHeadTint($iStudent, $iRgb, $iInMs, $iOutMs)
    StateFx_EnsureSchedule()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxTintStartMs) Then
        Return
    EndIf

    $g_aStateFxTintStartMs[$iStudent] = StateFx_NowMs()
    $g_aStateFxTintRgb[$iStudent] = Int($iRgb)
    $g_aStateFxTintInMs[$iStudent] = Int($iInMs)
    $g_aStateFxTintOutMs[$iStudent] = Int($iOutMs)
    ; La couleur est posee des maintenant, le palier suivra a la premiere passe :
    ; c'est lui qui ouvre l'effet, la couleur seule ne teinte rien.
    Student_SetHeadTintRgb($iStudent, Int($iRgb))
EndFunc

; La teinte de cet eleve est-elle encore en cours ? Ce que lit une animation qui
; attend la fin de sa propre teinte.
Func StateFx_IsHeadTintActive($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxTintStartMs) Then Return False
    Return ($g_aStateFxTintStartMs[$iStudent] >= 0)
EndFunc

; Prise et rendu de la main sur le bond de tete d'un eleve (US #1007) : tant
; qu'une animation la tient, la passe du rire laisse ce bond tranquille.
Func StateFx_SetBobOwnedByAnim($iStudent, $bOwned)
    StateFx_EnsureSchedule()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxBobAnimOwned) Then
        Return
    EndIf
    $g_aStateFxBobAnimOwned[$iStudent] = $bOwned
EndFunc

; Fin de la pose animee de l'eleve : sa tete est rendue a sa place (resetPose :
; skin.head.y = 0) et la passe du rire reprend la main.
Func StateFx_ReleaseBob($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxBobAnimOwned) Then Return
    If Not $g_aStateFxBobAnimOwned[$iStudent] Then Return
    $g_aStateFxBobAnimOwned[$iStudent] = False
    Student_SetHeadBobY($iStudent, 0)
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
        $g_aStateFxIsSinging[$i] = False
        $g_aStateFxIsChatting[$i] = False
        $g_aStateFxChatPartner[$i] = -1
        $g_aStateFxHasBook[$i] = False
        $g_aStateFxIsSilenced[$i] = False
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
            Case $STUDENT_ETAT_ID_SINGING
                $g_aStateFxIsSinging[$iStudent] = True
            Case $STUDENT_ETAT_ID_CHAT
                $g_aStateFxIsChatting[$iStudent] = True
                $g_aStateFxChatPartner[$iStudent] = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_SOURCE_ID])
            Case $STUDENT_ETAT_ID_PERSONAL_WORK
                $g_aStateFxHasBook[$iStudent] = True
            Case $STUDENT_ETAT_ID_KO, $STUDENT_ETAT_ID_ASLEEP, $STUDENT_ETAT_ID_TETANIZED
                $g_aStateFxIsSilenced[$iStudent] = True
        EndSwitch
    Next

    Local $fNowMs = StateFx_NowMs()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    For $i = 0 To $iStudentCount - 1
        Local $bVisible = StateVfx_IsVisibleFor($i)
        StateFx_UpdateHeadTint($i, $fNowMs)
        Local $bTalksAtSeat = ($g_aStudents[$i][$STUDENT_SEATED] And ($g_aStateFxIsChatting[$i] Or $g_aStateFxIsSinging[$i]))
        StateFx_UpdateLaughBob($i, $fNowMs, $g_aStateFxIsLaughing[$i] _
                And StateFx_IsLaughAnimated(True, $bVisible, Student_GetWalkStep($i) >= 0, Student_HasExpression($i), $bTalksAtSeat))
        StateFx_UpdateCriteriumNoise($i, $fNowMs, $g_aStateFxHasCriterium[$i] And $bVisible)
        StateFx_UpdateSingNotes($i, $fNowMs, $g_aStateFxIsSinging[$i] And $bVisible)
        ; Discute et Chantonne ne font parler l'eleve qu'a sa table (Student.hx
        ; l. 754 et 771 : if( atSeat() ) setAnim(SA_Talk)).
        Local $bTalking = ($bVisible And $g_aStudents[$i][$STUDENT_SEATED] And Not $g_aStateFxIsSilenced[$i] _
                And ($g_aStateFxIsChatting[$i] Or $g_aStateFxIsSinging[$i]))
        StateFx_UpdateTalk($i, $fNowMs, $bTalking, $g_aStateFxIsSinging[$i])
        StateFx_UpdateBookSparks($i, $fNowMs, $g_aStateFxHasBook[$i] And $bVisible And Exercise_IsStudentWriting($i))
        ; L'attente ne vaut que pour l'eleve que rien n'occupe : a sa table, ni
        ; hors d'etat (allowWaitAnim), ni pris par une animation d'etat
        ; (currentAnim : il parle, il ecrit, il rit).
        Local $bIdle = ($bVisible And $g_aStudents[$i][$STUDENT_SEATED] And Not $g_aStateFxIsSilenced[$i] _
                And Not $bTalking And Not $g_aStateFxIsLaughing[$i] And Not Exercise_IsStudentWriting($i))
        Student_SetRestLook($i, StateFx_ResolveRestLook($i, $bTalking And $g_aStateFxIsChatting[$i], $bIdle, $fNowMs, $fDeltaMs))
        StateFx_UpdateBlink($i, $fNowMs, $bIdle)
    Next
EndFunc

; Bouche qui parle (Student.hx l. 880, SA_Talk) : fermee deux images sur la
; bouche au repos, puis ouverte quatre a six images sur l'image 0 ou 1, tiree a
; chaque ouverture. L'eleve qui se met a chantonner part de la bouche 6, que
; l'original pose juste apres avoir lance l'animation (l. 773).
Func StateFx_UpdateTalk($iStudent, $fNowMs, $bTalking, $bSinging)
    If Not $bTalking Then
        $g_aStateFxIsTalking[$iStudent] = False
        Return
    EndIf

    If Not $g_aStateFxIsTalking[$iStudent] Then
        $g_aStateFxIsTalking[$iStudent] = True
        If $bSinging Then
            $g_aStateFxTalkMouth[$iStudent] = $STUDENT_MOUTH_O
            $g_aStateFxTalkNextMs[$iStudent] = $fNowMs + StateFx_TalkOpenMs(Random())
        Else
            $g_aStateFxTalkMouth[$iStudent] = -1
            $g_aStateFxTalkNextMs[$iStudent] = $fNowMs + StateFx_TalkClosedMs()
        EndIf
        Return
    EndIf
    If $fNowMs < $g_aStateFxTalkNextMs[$iStudent] Then
        Return
    EndIf

    If Int($g_aStateFxTalkMouth[$iStudent]) < 0 Then
        ; skin.mouth.setFrame(Std.random(2)) : « ooh » ou bouche ouverte.
        $g_aStateFxTalkMouth[$iStudent] = (Random(0, 1, 1) = 0) ? $STUDENT_MOUTH_OOH : $STUDENT_MOUTH_OUVERTE
        $g_aStateFxTalkNextMs[$iStudent] = $fNowMs + StateFx_TalkOpenMs(Random())
    Else
        $g_aStateFxTalkMouth[$iStudent] = -1
        $g_aStateFxTalkNextMs[$iStudent] = $fNowMs + StateFx_TalkClosedMs()
    EndIf
EndFunc

; L'eleve parle-t-il ? Lu par Student_GetCurrentMouthId, par eleve et par frame.
; Faux hors de la classe : le pilote n'y tourne plus, et les ecrans qui rejouent
; un sprite d'eleve ne doivent pas garder la bouche de la derniere frame du cours.
Func StateFx_IsStudentTalking($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxIsTalking) Then Return False
    If Not $g_aStateFxIsTalking[$iStudent] Then Return False
    Return Scene_IsSchool()
EndFunc

; Image de bouche ouverte de l'eleve qui parle, ou -1 quand sa bouche est fermee.
Func StateFx_GetTalkMouth($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxTalkMouth) Then Return -1
    Return Int($g_aStateFxTalkMouth[$iStudent])
EndFunc

; Etincelles du travail personnel (Student.hx l. 956) : une gerbe de 1 a 4
; etincelles des que l'eleve ecrit, puis une toutes les 10 a 20 images.
Func StateFx_UpdateBookSparks($iStudent, $fNowMs, $bWriting)
    If Not $bWriting Then
        $g_aStateFxBookNextMs[$iStudent] = -1
        Return
    EndIf
    If $g_aStateFxBookNextMs[$iStudent] >= 0 And $fNowMs < $g_aStateFxBookNextMs[$iStudent] Then
        Return
    EndIf

    $g_aStateFxBookNextMs[$iStudent] = $fNowMs + StateFx_BookSparksDelayMs(Random())
    Gfx_PlaySparksAtStudent($iStudent, Random($STATE_FX_BOOK_SPARKS_MIN, $STATE_FX_BOOK_SPARKS_MAX, 1))
EndFunc

; Regard au repos de l'eleve a cette frame (cf. $g_aStudentRestLook). Une
; animation qui tient son visage ou son regard passe devant. Sinon, celui qui
; discute a sa table regarde son interlocuteur si lui aussi est a la sienne
; (Student.hx l. 756 : atSeat() && with != null && with.atSeat()). Sinon encore,
; l'eleve que rien n'occupe promene son regard (issue #1285).
Func StateFx_ResolveRestLook($iStudent, $bChatTalking, $bIdle, $fNowMs, $fDeltaMs)
    If Student_IsPosedByAnimation($iStudent) Then
        ; Le regard pose par une animation remet celui de l'attente droit et
        ; repousse le prochain tirage (Student.hx l. 372 : waitingCpt += 32 * 3).
        $g_aStateFxIdleLook[$iStudent] = 0
        If $g_aStateFxIdleWaitMs[$iStudent] < StateFx_IdleLookHoldMs() Then
            $g_aStateFxIdleWaitMs[$iStudent] = StateFx_IdleLookHoldMs()
        EndIf
        Return 0
    EndIf

    If $bChatTalking Then
        Local $iPartner = Int($g_aStateFxChatPartner[$iStudent])
        If $iPartner < 0 Or $iPartner >= UBound($g_aStudents) Or $iPartner = $iStudent Then
            Return 0
        EndIf
        If Not $g_aStudents[$iPartner][$STUDENT_SEATED] Or Not StateVfx_IsVisibleFor($iPartner) Then
            Return 0
        EndIf
        Return StateFx_ChatLookDir($g_aStudents[$iPartner][$STUDENT_WORLD_X], $g_aStudents[$iStudent][$STUDENT_WORLD_X])
    EndIf

    If Not $bIdle Then
        ; Occupe ou hors d'etat : regard droit, et le decompte ne tourne pas.
        $g_aStateFxIdleLook[$iStudent] = 0
        Return 0
    EndIf

    $g_aStateFxIdleWaitMs[$iStudent] -= $fDeltaMs
    If $g_aStateFxIdleWaitMs[$iStudent] <= 0 Then
        $g_aStateFxIdleLook[$iStudent] = StateFx_IdleLook(Random())
        $g_aStateFxIdleWaitMs[$iStudent] = StateFx_IdleWaitMs(Random())
        ; Un clignement a chaque tirage. Il ne se VOIT que si l'eleve a les yeux
        ; au repos : c'est Student_GetCurrentEyesId qui en decide.
        $g_aStateFxBlinkStartMs[$iStudent] = $fNowMs
    EndIf
    Return Int($g_aStateFxIdleLook[$iStudent])
EndFunc

; Clignement en cours : les yeux qu'il donne a l'eleve a cette frame. Coupe net
; si l'eleve n'est plus au repos.
Func StateFx_UpdateBlink($iStudent, $fNowMs, $bIdle)
    If $g_aStateFxBlinkStartMs[$iStudent] < 0 Then
        Return
    EndIf
    Local $fElapsedMs = $fNowMs - $g_aStateFxBlinkStartMs[$iStudent]
    If Not $bIdle Or StateFx_IsBlinkOver($fElapsedMs) Then
        $g_aStateFxBlinkStartMs[$iStudent] = -1
        $g_aStateFxBlinkEyes[$iStudent] = -1
        Return
    EndIf
    $g_aStateFxBlinkEyes[$iStudent] = StateFx_BlinkEyes($fElapsedMs, $STUDENT_EYES_ASLEEP, $STUDENT_EYES_NEUTRE)
EndFunc

; Yeux du clignement de cet eleve, ou -1. Lu par Student_GetCurrentEyesId, par
; eleve et par frame. -1 hors de la classe, comme la bouche qui parle.
Func StateFx_GetBlinkEyes($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateFxBlinkEyes) Then Return -1
    If Int($g_aStateFxBlinkEyes[$iStudent]) < 0 Then Return -1
    If Not Scene_IsSchool() Then Return -1
    Return Int($g_aStateFxBlinkEyes[$iStudent])
EndFunc

; Teinte de la tete au fil de sa courbe. Celle-ci repasse d'elle-meme par 0 a la
; fin (cf. StateFx_TintStep) : le chrono est desarme APRES avoir pose ce 0, la
; tete retrouve donc sa couleur sans traitement particulier.
; La teinte n'est pas coupee si l'etat est retire entre-temps : le flash de
; l'enerve est la reaction a la POSE de l'etat, une seconde de teinte, pas un
; marqueur de sa duree -- et une teinte de mise en scene ne depend d'aucun etat.
Func StateFx_UpdateHeadTint($iStudent, $fNowMs)
    Local $fStartMs = $g_aStateFxTintStartMs[$iStudent]
    If $fStartMs < 0 Then
        Return
    EndIf

    Local $iInMs = Int($g_aStateFxTintInMs[$iStudent])
    Local $iOutMs = Int($g_aStateFxTintOutMs[$iStudent])
    Local $fElapsedMs = $fNowMs - $fStartMs
    ; Couleur reposee a chaque passe, et pas seulement a l'armement : elle est
    ; cuite dans le composite de l'eleve, donc remise a sa valeur de repli des que
    ; ce cache est reconstruit. La reecrire ne coute rien -- valeur identique, la
    ; cle de cache ne bouge pas -- et evite qu'une teinte en cours change de
    ; couleur en cours de route.
    Student_SetHeadTintRgb($iStudent, Int($g_aStateFxTintRgb[$iStudent]))
    Student_SetHeadTintStep($iStudent, StateFx_TintStep($fElapsedMs, $iInMs, $iOutMs))
    If StateFx_IsTintOver($fElapsedMs, $iInMs, $iOutMs) Then
        $g_aStateFxTintStartMs[$iStudent] = -1
    EndIf
EndFunc

; Bond de la tete du mort de rire, depuis la pose de son animation : il part tete
; droite (Student.hx l. 881).
Func StateFx_UpdateLaughBob($iStudent, $fNowMs, $bLaughing)
    ; Bond tenu par une animation (US #1007) : on ne touche a rien, PAS MEME au 0
    ; du cas « ne rit pas » -- ce 0 par frame est exactement ce qui ecrasait le
    ; bond d'une mise en scene.
    If $iStudent >= 0 And $iStudent < UBound($g_aStateFxBobAnimOwned) And $g_aStateFxBobAnimOwned[$iStudent] Then
        $g_aStateFxLaughStartMs[$iStudent] = -1
        Return
    EndIf
    If Not $bLaughing Then
        $g_aStateFxLaughStartMs[$iStudent] = -1
        Student_SetHeadBobY($iStudent, 0)
        Return
    EndIf
    If $g_aStateFxLaughStartMs[$iStudent] < 0 Then $g_aStateFxLaughStartMs[$iStudent] = $fNowMs
    Student_SetHeadBobY($iStudent, StateFx_LaughBobY($fNowMs - $g_aStateFxLaughStartMs[$iStudent]))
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
    Sound_PlaySfxEx($STATE_FX_CRITERIUM_SFX, SfxVariants_PickVolumeIn($SFX_VOLUME_RANGE_CRITERIUM), _
            SfxVariants_PickVolumeIn($SFX_PAN_RANGE_CRITERIUM))
    Teacher_SpawnStudentTapText($iStudent, L10n_Get("S_CriteriumNoise"))
EndFunc

; Notes de Chantonne (Student.hx l. 950, issue #1201) : une gerbe par seconde,
; dephasee par eleve, de 1 a 3 mots tires dans S_SingNoise, affiches en « tap »
; comme les autres fx.words (issue #1175).
Func StateFx_UpdateSingNotes($iStudent, $fNowMs, $bSinging)
    If Not $bSinging Then
        $g_aStateFxSingNextMs[$iStudent] = -1
        Return
    EndIf

    Local $iPhaseMs = $iStudent * $STATE_VFX_FX_PHASE_STEP_MS
    If $g_aStateFxSingNextMs[$iStudent] < 0 Then
        $g_aStateFxSingNextMs[$iStudent] = StateFx_NextSingMs($fNowMs, $iPhaseMs)
        Return
    EndIf
    If $fNowMs < $g_aStateFxSingNextMs[$iStudent] Then
        Return
    EndIf

    $g_aStateFxSingNextMs[$iStudent] = StateFx_NextSingMs($fNowMs, $iPhaseMs)
    If Anim_IsMuted() Then Return
    Local $aWords = StringSplit(L10n_Get("S_SingNoise"), ",", 2)
    Local $iRgb = BitAND(Gfx_ResolveTextRgb(-1, $FX_COL_WORDS), 0x00FFFFFF)
    Local $iCount = Random($STATE_FX_SING_WORDS_MIN, $STATE_FX_SING_WORDS_MAX, 1)
    For $i = 0 To $iCount - 1
        Teacher_SpawnStudentTapText($iStudent, $aWords[Random(0, UBound($aWords) - 1, 1)], $iRgb, _
                ($i * $TCS_TAP_TEXT_STAGGER_MS) / 1000, $TCS_TAP_TEXT_SCATTER_PX, $STUDENT_TAP_TEXT_RISE_PX, _
                $STUDENT_TAP_TEXT_LIFE_MS, $i)
    Next
EndFunc

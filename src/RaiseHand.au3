#include-once

; ============================================================================
; « Leve la main » (US #735)
; ----------------------------------------------------------------------------
; Attaques d'eleve « Leve la main » (logic_key "attack_raise_hand_*", une par
; nature de demande depuis l'issue #1195) : l'eleve dit une replique
; du groupe "m_mister" et une petite popup (fond gris, bordure sombre, SANS
; ancre) contenant l'animation de souris apparait A GAUCHE de lui. Elle oscille
; de bas en haut tant que le prof n'a pas clique dessus, et s'entoure d'un glow
; jaune au survol (meme teinte que le glow de James).
;
; Au clic, la popup part en fondu et une cinematique unique deroule tout
; l'echange (les repliques variables passent par des steps TCS_CALL qui posent
; la bulle SAY autonome, cf. TeacherCutscene_ShowSayBubble) :
;   James -> repere ACT_SPOT -> "T_What" -> l'eleve formule sa demande (tiree au
;   hasard) -> popup de choix eventuelle (meme UI que la popup d'achat) ->
;   application de l'effet + repliques -> retour au tableau.
;
; Demandes possibles (regles de l'original, issue #1215) :
;   m_out       : sortir (popup Yes/No). Yes -> l'eleve perd « Discute »,
;                 s'absente 2 a 4 tours, sa place reste INDISPONIBLE
;                 (contrairement au retardataire) et il revient avec l'etat
;                 « Attentif ». No -> comme une main ignoree : il s'enrage.
;   HW_Note     : etat 16 « Note +1 », distinct de celui d'Antiseche (15) :
;                 les deux se cumulent.
;   HW_Heal     : +3 (40 %), +4 (40 %), +5 (10 %) ou +6 (10 %) de self-control.
;   m_hat       : idem.
;   S_Question  : popup de reponses (QuestionAnswerRules.au3) ; chaque reponse
;                 payante affiche son cout a droite de la ligne.
;
; L'absence « toilettes » s'appuie sur la colonne $STUDENT_TOILET_TURNS : comme
; le retard, elle sort l'eleve de State_IsStudentActive (ni ciblable, ni
; attaquant) mais, elle, ne libere PAS sa table. Le retour reutilise l'acteur
; d'entree du retardataire (LateStudent_BeginFadeIn / _BeginWalkToSeat).
;
; PLUSIEURS MAINS (issue #1215) : comme dans l'original, chaque eleve peut lever
; la sienne, sans limite dans la classe ($g_aRaiseHands, une ligne par main). Un
; seul echange se joue a la fois : c'est une cinematique de James.
;
; MAIN QUI RETOMBE :
;   - ignoree (issue #1195) : chaque demande est tiree avec un nombre de tours ;
;     passe ce delai sans reponse, le bras retombe, l'eleve s'enrage -- et
;     devient hostile si sa demande l'etait (RaiseHand_TickTurn, regles dans
;     StudentTurnRules.au3) ;
;   - l'eleve s'endort, tombe KO, part en travail personnel ou en exercice : le
;     bras retombe sans penalite, comme si on lui avait repondu
;     (RaiseHand_OnStudentStateAdded).
;
; PERSISTANCE (US #770) : les demandes en attente survivent a la fermeture du
; jeu (colonne teacher.raise_hand, cf. _Serialize) :
;   - bulles pas encore cliquees : eleve, nature, hostilite, tours restants ;
;   - popup de choix ouverte : le joueur DOIT repondre, l'echange est donc mis
;     de cote a la fermeture (RaiseHand_FreezeForShutdown, avant le fast-forward
;     des cinematiques) puis REJOUE au chargement a partir de la demande de
;     l'eleve (RaiseHand_StartRestoredExchange) avec les memes lignes de choix.
; Les phases posterieures au choix (repliques, sortie aux toilettes) restent
; soldees par TeacherCutscene_SkipToEnd : leur effet est deja acquis.
; ============================================================================

;--- Popup « leve la main » (bulle souris) ----------------------------------

Global Const $RAISE_HAND_POPUP_BG_COLOR = 0xFFCCCCCC     ; fond de la bulle
Global Const $RAISE_HAND_POPUP_BORDER_COLOR = 0xFF302020 ; bordure de la bulle
Global Const $RAISE_HAND_POPUP_PADDING = 3               ; marge interne (px de design)
Global Const $RAISE_HAND_POPUP_RADIUS = 3                ; rayon des coins (px de design)
Global Const $RAISE_HAND_POPUP_GAP = 4                   ; ecart avec le bord gauche de l'eleve
; Oscillation verticale continue tant que le prof n'a pas clique.
Global Const $RAISE_HAND_BOB_PERIOD_MS = 900
Global Const $RAISE_HAND_BOB_AMPLITUDE = 3               ; amplitude (px de design)
Global Const $RAISE_HAND_FADE_OUT_MS = 200
; Glow de survol : meme jaune que le glow de James, dessine en anneaux
; concentriques derriere la bulle (elle n'est pas un sprite -> pas de kernel).
Global Const $RAISE_HAND_GLOW_COLOR_RGB = $JAMES_GLOW_COLOR_RGB
Global Const $RAISE_HAND_GLOW_RING_COUNT = 3
Global Const $RAISE_HAND_GLOW_RING_ALPHA = 0x44

;--- Souffle du lever de main (US #860) --------------------------------------

; Le souffle part de l'ancre de TETE de l'eleve (celle de Gfx_PlayAtStudent).
; airWaveVertical descend lui-meme son lot de $CFG_AIRWAVEV_OFFSET_Y : ses traits
; naitraient donc DANS l'eleve alors qu'ils doivent monter au-dessus de lui. On
; annule cette descente, puis on redescend de 14 unites monde : les traits partent
; alors a hauteur de la main levee, et non au-dessus du vide.
Global Const $RAISE_HAND_FX_OFFSET_Y = -$CFG_AIRWAVEV_OFFSET_Y + 14

;--- Popup de choix (meme chrome que la popup d'achat) ----------------------

Global Const $RAISE_HAND_CHOICE_BG_COLOR = $BUY_POPUP_BG_COLOR
Global Const $RAISE_HAND_CHOICE_HOVER_COLOR = $BUY_POPUP_HOVER_COLOR
Global Const $RAISE_HAND_CHOICE_TEXT_COLOR = $BUY_POPUP_TEXT_COLOR
Global Const $RAISE_HAND_CHOICE_BORDER_COLOR = $BUY_POPUP_BORDER_COLOR
Global Const $RAISE_HAND_COST_TEXT_COLOR = 0xFFFFE423   ; libelle de cout, a droite

;--- Rythme de la mise en scene ---------------------------------------------

; Le plancher de duree d'une replique d'eleve est parti avec la bulle, dans
; StudentSay.au3 ($STUDENT_SAY_MIN_MS) : il vaut pour tous ses locuteurs.
Global Const $RAISE_HAND_SIMPLE_PAUSE_MS = 700
; Filet des steps WAIT_CALL (hors attente du choix du joueur, sans timeout).
Global Const $RAISE_HAND_WAIT_TIMEOUT_MS = 12000
; « t.say(Tx.T_Accept); 700; » et « t.say(Tx.T_Refuse); 700; » (Manager.hx,
; TAction.Answer, l. 6559) : la replique de James tient 700 ms avant la suite.
Global Const $RAISE_HAND_ANSWER_SAY_MS = 700
; L_HandUpStart (l. 6020) : la replique « m_mister » part 400 ms apres le geste.
Global Const $RAISE_HAND_SAY_AFTER_GESTURE_MS = 400

;--- Absence « toilettes » ---------------------------------------------------

Global Const $RAISE_HAND_TOILET_MIN_TURNS = 2
Global Const $RAISE_HAND_TOILET_MAX_TURNS = 4

;--- Etats (ids de la table etats) ------------------------------------------

; « Note +1 » de la main levee : l'etat 16, pas le 15 d'Antiseche (issue #1215).
Global Const $RAISE_HAND_STATE_NOTE_PLUS_1 = 16
Global Const $RAISE_HAND_STATE_ATTENTIF = 22
Global Const $RAISE_HAND_STATE_CHAT = 21
Global Const $RAISE_HAND_STATE_ENRAGE = 34
; Etats dont la pose fait retomber la main sans penalite.
Global Const $RAISE_HAND_STATE_ENDORMI = 0
Global Const $RAISE_HAND_STATE_KO = 6
Global Const $RAISE_HAND_STATE_TRAVAIL_PERSO = 25
Global Const $RAISE_HAND_STATE_EXERCICE = 38

; Demande formulee par l'eleve.
Global Enum _
        $RH_REQ_OUT = 0, _
        $RH_REQ_NOTE, _
        $RH_REQ_HEAL, _
        $RH_REQ_HAT, _
        $RH_REQ_QUESTION

; Nature d'une ligne de la popup de choix.
Global Enum _
        $RH_ANS_YES = 0, _
        $RH_ANS_NO, _
        $RH_ANS_NO_EFFECT, _
        $RH_ANS_HEAL, _
        $RH_ANS_CLEAN, _
        $RH_ANS_HIT, _
        $RH_ANS_STATE

; Colonnes d'une ligne de la popup de choix.
Global Enum _
        $RH_ROW_KIND = 0, _
        $RH_ROW_VALUE, _      ; soin / degats / id d'etat selon la nature
        $RH_ROW_COST, _       ; cout en self-control (0 = pas de libelle)
        $RH_ROW_TEXT, _
        $RH_ROW_MAX

; Phases de la resolution (enchainement replique -> effet -> replique).
Global Enum _
        $RH_PHASE_IDLE = 0, _
        $RH_PHASE_ACCEPT_SAY, _     ; James a dit « d'accord » : l'eleve sort ensuite
        $RH_PHASE_REFUSE_SAY, _     ; James a dit « non » : l'eleve repond « ... »
        $RH_PHASE_REFUSE_SILENCE, _ ; « ... » affiche : l'etat tombe ensuite
        $RH_PHASE_SIMPLE_WAIT, _    ; effet deja applique, petite pause
        $RH_PHASE_LEAVING           ; l'eleve marche vers la porte

;--- Etat --------------------------------------------------------------------

; Mains levees en attente de clic (issue #1215 : une par eleve, sans limite).
; Une ligne par main ; la ligne d'une main qui retombe vit le temps de son fondu.
Global Enum _
        $RH_HAND_STUDENT = 0, _
        $RH_HAND_REQUEST, _   ; nature ($STR_HAND_*, -1 = tiree a l'echange)
        $RH_HAND_HOSTILE, _   ; l'eleve devient hostile si la main est ignoree
        $RH_HAND_TURNS, _     ; tours restants pour y repondre
        $RH_HAND_FADE_MS, _   ; > 0 = fondu de disparition en cours
        $RH_HAND_COLS
Global $g_aRaiseHands[0][$RH_HAND_COLS]
; Eleve dont la bulle est survolee (-1 = aucune).
Global $g_iRaiseHandHoverStudent = -1
; Horloge de l'oscillation, commune a toutes les bulles.
Global $g_fRaiseHandBobMs = 0

; Echange en cours (cinematique).
Global $g_bRaiseHandActive = False
Global $g_iRaiseHandTalker = -1
Global $g_iRaiseHandRequest = $RH_REQ_OUT
; La demande de l'echange rend-elle l'eleve hostile si elle est refusee ?
Global $g_bRaiseHandTalkerHostile = False

; La bulle de replique de l'eleve vit desormais dans StudentSay.au3 (US #893) :
; elle sert aussi aux mises en scene d'attaque, et son fond suit le sexe du
; locuteur. Les fonctions ci-dessous n'en sont plus que des facades.

; Popup de choix.
Global $g_aRaiseHandChoices[0][$RH_ROW_MAX]
Global $g_iRaiseHandChoiceHover = -1
Global $g_bRaiseHandChoiceOpen = False
Global $g_iRaiseHandChosenRow = -1

; Resolution differee (repliques enchainees).
Global $g_iRaiseHandPhase = $RH_PHASE_IDLE
Global $g_fRaiseHandPhaseMs = 0
; Vrai quand la reponse etait « je ne sais pas » : sa fin se joue une fois James
; revenu au tableau (RaiseHand_CbAfterReturn).
Global $g_bRaiseHandDontKnowBack = False

; Eleves absents prets a rentrer (leur compteur est tombe a 0). Un seul retour
; est mis en scene a la fois : les autres attendent leur tour dans cette file.
Global $g_aRaiseHandReturnQueue[0]
Global $g_iRaiseHandReturningStudent = -1

; Echange sauvegarde en attente de rejeu (US #770) : arme par la relecture de la
; sauvegarde et par le gel de fermeture, consomme par RaiseHand_UpdateRestore.
Global $g_bRaiseHandRestorePending = False
Global $g_iRaiseHandRestoreTalker = -1
Global $g_iRaiseHandRestoreRequest = $RH_REQ_OUT
Global $g_bRaiseHandRestoreHostile = False
Global $g_aRaiseHandRestoreChoices[0][$RH_ROW_MAX]

;--- API : declenchement -----------------------------------------------------

; Ligne de la main levee de cet eleve dans $g_aRaiseHands, -1 s'il n'en a pas.
Func RaiseHand_FindHand($iStudent)
    For $i = 0 To UBound($g_aRaiseHands) - 1
        If Int($g_aRaiseHands[$i][$RH_HAND_STUDENT]) = $iStudent Then Return $i
    Next
    Return -1
EndFunc

; L'eleve a-t-il une demande en cours : main levee (hors fondu de sortie),
; echange en train de se jouer, ou echange sauvegarde a rejouer ? L'original
; refuse une seconde main levee au meme eleve (« already hand up »).
Func RaiseHand_HasHandUp($iStudent)
    If $iStudent < 0 Then Return False
    If $g_bRaiseHandActive And $iStudent = $g_iRaiseHandTalker Then Return True
    If $g_bRaiseHandRestorePending And $iStudent = $g_iRaiseHandRestoreTalker Then Return True
    Return RaiseHand_IsStudentRaising($iStudent)
EndFunc

; L'eleve porte-t-il deja le « Note +1 » de la main levee ? La demande « note »
; n'est alors pas tirable (St methode 4814).
Func RaiseHand_HasNoteBonus($iStudent)
    Return State_StudentHasEtat($iStudent, $RAISE_HAND_STATE_NOTE_PLUS_1)
EndFunc

; Point d'entree de l'attaque « Leve la main ». Retourne False si la demande ne
; peut pas etre mise en scene (hors ecole, eleve inactif, main deja levee) :
; l'attaque est alors sans effet.
; $iRequest : nature de la demande ($STR_HAND_*), -1 pour la tirer au hasard au
; moment de l'echange.
Func RaiseHand_TryStart($iStudent, $iRequest = -1)
    If Not Scene_IsSchool() Then Return False
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If Not State_IsStudentActive($iStudent) Then Return False
    If RaiseHand_HasHandUp($iStudent) Then Return False

    ; Une main qui finit son fondu de sortie laisse la place a la nouvelle.
    Local $iOld = RaiseHand_FindHand($iStudent)
    If $iOld >= 0 Then RaiseHand_RemoveHandRow($iOld)

    ; Une demande sans nature se regle comme une question.
    Local $iRuleRequest = ($iRequest < 0) ? $STR_HAND_QUESTION : Int($iRequest)
    RaiseHand_AddHand($iStudent, Int($iRequest), StudentTurnRules_DrawHandHostile($iRuleRequest), _
            StudentTurnRules_DrawHandTurns($iRuleRequest))

    ; L_HandUpStart (issue #1137) : saut, son de main levee, souffle vertical, puis
    ; la replique 400 ms plus tard. Joue UNE fois : c'est le lever de bras qu'il
    ; ponctue, pas l'attente du clic (la bulle, elle, oscille jusqu'a la reponse).
    ; La popup du nom de l'attaque occupe le meme ancrage que la replique : celle-ci
    ; attend en plus ce qui reste de sa duree.
    Local $iSayDelayMs = $STUDENT_ATTACK_POPUP_DURATION_MS - $RAISE_HAND_SAY_AFTER_GESTURE_MS
    If $iSayDelayMs < 0 Then $iSayDelayMs = 0
    GameFeedback_PlayHandUpStart($iStudent, $iSayDelayMs)
    Return True
EndFunc

Func RaiseHand_AddHand($iStudent, $iRequest, $bHostile, $iTurns)
    Local $iRow = UBound($g_aRaiseHands)
    ReDim $g_aRaiseHands[$iRow + 1][$RH_HAND_COLS]
    $g_aRaiseHands[$iRow][$RH_HAND_STUDENT] = Int($iStudent)
    $g_aRaiseHands[$iRow][$RH_HAND_REQUEST] = Int($iRequest)
    $g_aRaiseHands[$iRow][$RH_HAND_HOSTILE] = ($bHostile ? True : False)
    $g_aRaiseHands[$iRow][$RH_HAND_TURNS] = Int($iTurns)
    $g_aRaiseHands[$iRow][$RH_HAND_FADE_MS] = 0
EndFunc

Func RaiseHand_RemoveHandRow($iRow)
    Local $iCount = UBound($g_aRaiseHands)
    If $iRow < 0 Or $iRow >= $iCount Then Return
    If Int($g_aRaiseHands[$iRow][$RH_HAND_STUDENT]) = $g_iRaiseHandHoverStudent Then $g_iRaiseHandHoverStudent = -1
    For $i = $iRow To $iCount - 2
        For $c = 0 To $RH_HAND_COLS - 1
            $g_aRaiseHands[$i][$c] = $g_aRaiseHands[$i + 1][$c]
        Next
    Next
    ReDim $g_aRaiseHands[$iCount - 1][$RH_HAND_COLS]
EndFunc

; Step CALL de la partition du lever de main : « s.say( tg.m_mister() ) ».
; L'eleve est passe par la partition (4e argument des steps CALL).
Func RaiseHand_CbSayMister($iDelayMs = 0, $iArg2 = 0, $iArg3 = 0, $iStudent = -1)
    If Not RaiseHand_IsStudentRaising($iStudent) Then Return
    StudentSay_Show($iStudent, L10n_Random("m_mister"), Int($iDelayMs))
EndFunc

; Vrai tant que l'eleve tient la main levee : la pose de bras en est deduite
; (Student_GetCurrentArmsIndex). Le bras retombe des le debut du fondu de la
; bulle, c'est-a-dire des que le prof repond ou que la demande tombe -- attendre
; la fin du fondu laisserait le bras leve alors que James est deja en marche.
Func RaiseHand_IsStudentRaising($iStudent)
    If $iStudent < 0 Then Return False
    Local $iRow = RaiseHand_FindHand($iStudent)
    If $iRow < 0 Then Return False
    Return ($g_aRaiseHands[$iRow][$RH_HAND_FADE_MS] <= 0)
EndFunc

; La main de l'eleve retombe : la bulle part en fondu (elle est retiree a la fin
; dans RaiseHand_UpdatePendingBubbles), ce qui libere la place pour une autre.
; $bAnswered (argument de l'original, St methode 4819) : faux pour une main
; ignoree, qui fait s'enrager l'eleve et le rend hostile si sa demande l'etait.
Func RaiseHand_DropHand($iStudent, $bAnswered)
    Local $iRow = RaiseHand_FindHand($iStudent)
    If $iRow < 0 Then Return
    If $g_aRaiseHands[$iRow][$RH_HAND_FADE_MS] > 0 Then Return

    Local $bHostile = $g_aRaiseHands[$iRow][$RH_HAND_HOSTILE]
    $g_aRaiseHands[$iRow][$RH_HAND_FADE_MS] = $RAISE_HAND_FADE_OUT_MS
    If $iStudent = $g_iRaiseHandHoverStudent Then $g_iRaiseHandHoverStudent = -1
    ; L_HandUpEnd (issue #1137) : le bras retombe, 350 ms.
    GameFeedback_PlayHandUpEnd($iStudent)
    If Not $bAnswered Then RaiseHand_ApplyRefusal($iStudent, $bHostile)
EndFunc

; Main ignoree ou sortie refusee : toujours « Enrage » (le tirage de l'original
; est random(1) : ses trois autres issues ne sortent jamais), et l'eleve devient
; hostile si sa demande l'etait.
Func RaiseHand_ApplyRefusal($iStudent, $bHostile)
    If Not State_IsStudentActive($iStudent) Then Return
    If $bHostile Then StudentTurn_SetHostile($iStudent, True)
    State_AddActiveState($iStudent, $RAISE_HAND_STATE_ENRAGE, $iStudent)
EndFunc

; Appele a chaque pose d'etat sur un eleve (State_AddActiveState) : endormi, KO,
; en travail personnel ou en exercice, il baisse la main, sans penalite.
Func RaiseHand_OnStudentStateAdded($iStudent, $iEtatId)
    Switch Int($iEtatId)
        Case $RAISE_HAND_STATE_ENDORMI, $RAISE_HAND_STATE_KO, $RAISE_HAND_STATE_TRAVAIL_PERSO, $RAISE_HAND_STATE_EXERCICE
            RaiseHand_DropHand($iStudent, True)
    EndSwitch
EndFunc

; Remise a zero de l'etat de SCENE (bulles, echange, retour en cours). La file
; des retours et les compteurs d'absence appartiennent au COURS : ils survivent
; a un aller-retour salle des profs / classe et ne sont vides que par
; RaiseHand_ResetForNewCourse.
Func RaiseHand_Reset()
    ; Retour interrompu : on solde l'assise tout de suite, sinon l'eleve resterait
    ; debout a la porte (son acteur d'entree n'est pas un marcheur).
    If $g_iRaiseHandReturningStudent >= 0 Then RaiseHand_CbReturnSeated()
    $g_iRaiseHandReturningStudent = -1

    RaiseHand_ClearHands()
    $g_bRaiseHandActive = False
    $g_iRaiseHandTalker = -1
    $g_bRaiseHandTalkerHostile = False
    StudentSay_Reset()
    ReDim $g_aRaiseHandChoices[0][$RH_ROW_MAX]
    $g_iRaiseHandChoiceHover = -1
    $g_bRaiseHandChoiceOpen = False
    $g_iRaiseHandChosenRow = -1
    $g_iRaiseHandPhase = $RH_PHASE_IDLE
    $g_fRaiseHandPhaseMs = 0
    $g_bRaiseHandDontKnowBack = False
    RaiseHand_ClearRestore()
EndFunc

Func RaiseHand_ClearHands()
    ReDim $g_aRaiseHands[0][$RH_HAND_COLS]
    $g_iRaiseHandHoverStudent = -1
    $g_fRaiseHandBobMs = 0
EndFunc

; Un tour de James passe (issue #1195) : chaque main levee qui attend encore le
; clic perd un tour. A zero, elle est ignoree : le bras retombe, l'eleve
; s'enrage, et devient hostile si sa demande l'etait.
Func RaiseHand_TickTurn()
    If $g_bRaiseHandRestorePending Then Return
    ; RaiseHand_DropHand ne retire pas la ligne (elle part en fondu) : les
    ; indices restent valides pendant le parcours.
    For $i = 0 To UBound($g_aRaiseHands) - 1
        If $g_aRaiseHands[$i][$RH_HAND_FADE_MS] > 0 Then ContinueLoop
        $g_aRaiseHands[$i][$RH_HAND_TURNS] -= 1
        If $g_aRaiseHands[$i][$RH_HAND_TURNS] > 0 Then ContinueLoop
        RaiseHand_DropHand(Int($g_aRaiseHands[$i][$RH_HAND_STUDENT]), False)
    Next
EndFunc

; Echange sauvegarde abandonne : il ne survit pas plus qu'une main levee a un
; changement de scene ni a un nouveau cours.
Func RaiseHand_ClearRestore()
    $g_bRaiseHandRestorePending = False
    $g_iRaiseHandRestoreTalker = -1
    $g_iRaiseHandRestoreRequest = $RH_REQ_OUT
    $g_bRaiseHandRestoreHostile = False
    ReDim $g_aRaiseHandRestoreChoices[0][$RH_ROW_MAX]
EndFunc

; Nouveau cours : plus personne aux toilettes (comme le retard / l'exclusion).
Func RaiseHand_ResetForNewCourse()
    For $i = 0 To UBound($g_aStudents) - 1
        $g_aStudents[$i][$STUDENT_TOILET_TURNS] = 0
    Next
    ReDim $g_aRaiseHandReturnQueue[0]
    RaiseHand_Reset()
EndFunc

;--- Bulle de replique de l'eleve (facades StudentSay) ----------------------

; Replique de l'eleve de l'echange en cours. $iDelayMs > 0 : la bulle
; n'apparait qu'apres ce delai.
Func RaiseHand_ShowStudentSay($sText, $iDelayMs = 0)
    StudentSay_Show($g_iRaiseHandTalker, $sText, $iDelayMs)
EndFunc

; Gardee sous ce nom : elle est referencee par CHAINE dans le $TCS_WAIT_CALL de
; l'echange, que le rejeu d'une sauvegarde reconstruit a l'identique.
Func RaiseHand_IsStudentSayDone()
    Return StudentSay_IsDone()
EndFunc

; Duree totale (delai compris) de la bulle qui vient d'etre posee.
Func RaiseHand_GetStudentSayRemainingMs()
    Return StudentSay_GetRemainingMs()
EndFunc

;--- Mise a jour par frame ---------------------------------------------------

Func RaiseHand_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]

    ; La bulle de replique de l'eleve vit meme hors echange (elle apparait des
    ; que la main se leve, avant tout clic) et meme hors « leve la main » depuis
    ; l'US #893 : son horloge est avancee ici, la scene d'ecole etant le seul
    ; endroit ou un eleve parle.
    StudentSay_Update($fDeltaMs)

    RaiseHand_UpdatePendingBubbles($fDeltaMs)
    RaiseHand_UpdatePhase($fDeltaMs)
    RaiseHand_UpdateReturns()
    RaiseHand_UpdateRestore()
EndFunc

; Rejeu differe de l'echange sauvegarde (US #770) : meme garde que les retours de
; toilettes (en classe, jamais par-dessus une autre cinematique). Le rejeu n'est
; tente qu'une fois : si l'eleve n'est plus la, la demande tombe.
Func RaiseHand_UpdateRestore()
    If Not $g_bRaiseHandRestorePending Then Return
    If Not Scene_IsSchool() Then Return
    If TeacherCutscene_IsActive() Then Return

    Local $iStudent = $g_iRaiseHandRestoreTalker
    Local $iRequest = $g_iRaiseHandRestoreRequest
    Local $bHostile = $g_bRaiseHandRestoreHostile
    Local $aChoices = $g_aRaiseHandRestoreChoices
    RaiseHand_ClearRestore()

    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not State_IsStudentActive($iStudent) Then Return
    RaiseHand_StartRestoredExchange($iStudent, $iRequest, $bHostile, $aChoices)
EndFunc

; Oscillation + fondu de disparition des bulles en attente de clic.
Func RaiseHand_UpdatePendingBubbles($fDeltaMs)
    If UBound($g_aRaiseHands) = 0 Then Return

    For $i = UBound($g_aRaiseHands) - 1 To 0 Step -1
        If $g_aRaiseHands[$i][$RH_HAND_FADE_MS] > 0 Then
            $g_aRaiseHands[$i][$RH_HAND_FADE_MS] -= $fDeltaMs
            If $g_aRaiseHands[$i][$RH_HAND_FADE_MS] <= 0 Then RaiseHand_RemoveHandRow($i)
            ContinueLoop
        EndIf
        ; L'eleve n'est plus la (battu, exclu, sorti) : la demande tombe.
        If Not State_IsStudentActive(Int($g_aRaiseHands[$i][$RH_HAND_STUDENT])) Then RaiseHand_RemoveHandRow($i)
    Next

    $g_fRaiseHandBobMs += $fDeltaMs
    If $g_fRaiseHandBobMs >= $RAISE_HAND_BOB_PERIOD_MS Then
        $g_fRaiseHandBobMs -= $RAISE_HAND_BOB_PERIOD_MS
    EndIf
EndFunc

; Enchainement des repliques / effets apres le choix du joueur.
Func RaiseHand_UpdatePhase($fDeltaMs)
    If $g_iRaiseHandPhase = $RH_PHASE_IDLE Then Return

    If $g_iRaiseHandPhase = $RH_PHASE_LEAVING Then
        ; L'eleve marche vers la porte : la phase se solde a sa disparition.
        If $g_iRaiseHandTalker < 0 Or Not StudentWalk_IsWalking($g_iRaiseHandTalker) Then
            $g_iRaiseHandPhase = $RH_PHASE_IDLE
        EndIf
        Return
    EndIf

    $g_fRaiseHandPhaseMs -= $fDeltaMs
    If $g_fRaiseHandPhaseMs > 0 Then Return

    Switch $g_iRaiseHandPhase
        Case $RH_PHASE_ACCEPT_SAY
            ; « s.setAnim(SA_Happy); SBANK.laugh03().play(0.5); » : l'eleve part
            ; content (issue #1137). Sa pose lui est rendue a son retour.
            GameFeedback_PlayAnswerAccept($g_iRaiseHandTalker)
            RaiseHand_BeginToiletExit($g_iRaiseHandTalker)
            $g_iRaiseHandPhase = $RH_PHASE_LEAVING

        Case $RH_PHASE_REFUSE_SAY
            RaiseHand_ShowStudentSay(L10n_Get("S_Silence"))
            $g_fRaiseHandPhaseMs = RaiseHand_GetStudentSayRemainingMs()
            $g_iRaiseHandPhase = $RH_PHASE_REFUSE_SILENCE

        Case $RH_PHASE_REFUSE_SILENCE
            ; Sortie refusee : comme une main ignoree (St methode 4819).
            RaiseHand_ApplyRefusal($g_iRaiseHandTalker, $g_bRaiseHandTalkerHostile)
            $g_iRaiseHandPhase = $RH_PHASE_IDLE

        Case Else ; $RH_PHASE_SIMPLE_WAIT
            $g_iRaiseHandPhase = $RH_PHASE_IDLE
    EndSwitch
EndFunc

;--- Geometrie / rendu des bulles en attente --------------------------------

; Rectangle ecran de la bulle de cet eleve (False si rien a dessiner). Geometrie
; partagee par le rendu, le survol et le clic.
Func RaiseHand_GetBubbleRect($iStudent, ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If $g_aAssets[$ASSET_MOUSE] = 0 Then Return False

    Local $iFrameW = Int(Render_GetAssetWidth($ASSET_MOUSE) / 5)
    Local $iFrameH = Render_GetAssetHeight($ASSET_MOUSE)
    If $iFrameW <= 0 Or $iFrameH <= 0 Then Return False

    Local $iPad = Render_ScaledOffset($RAISE_HAND_POPUP_PADDING)
    $iW = $iFrameW + ($iPad * 2)
    $iH = $iFrameH + ($iPad * 2)

    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    $iX = $iScreenX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT) - Render_ScaledOffset($RAISE_HAND_POPUP_GAP) - $iW
    $iY = $iScreenY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP) + RaiseHand_GetBobOffset()
    Return True
EndFunc

; Decalage vertical courant de l'oscillation.
Func RaiseHand_GetBobOffset()
    Local $fPhase = ($g_fRaiseHandBobMs / $RAISE_HAND_BOB_PERIOD_MS) * 2 * $ANIM_PI
    Return Int(Sin($fPhase) * Render_ScaledOffset($RAISE_HAND_BOB_AMPLITUDE))
EndFunc

; Candidats de hit-test (module HitTest, issue #721) : une boite par bulle
; cliquable, dans l'ordre de dessin. [$HT_COL_ID] = index de l'eleve.
Func RaiseHand_BuildHitCandidates()
    Local $aCandidates[0][$HT_COL_USER0]
    For $i = 0 To UBound($g_aRaiseHands) - 1
        If $g_aRaiseHands[$i][$RH_HAND_FADE_MS] > 0 Then ContinueLoop
        Local $iStudent = Int($g_aRaiseHands[$i][$RH_HAND_STUDENT])
        Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
        If Not RaiseHand_GetBubbleRect($iStudent, $iX, $iY, $iW, $iH) Then ContinueLoop
        Local $iRow = UBound($aCandidates)
        ReDim $aCandidates[$iRow + 1][$HT_COL_USER0]
        $aCandidates[$iRow][$HT_COL_TESTER] = ""
        $aCandidates[$iRow][$HT_COL_L] = $iX
        $aCandidates[$iRow][$HT_COL_T] = $iY
        ; Bornes inclusives : la boite couvre [x, x + w - 1].
        $aCandidates[$iRow][$HT_COL_R] = $iX + $iW - 1
        $aCandidates[$iRow][$HT_COL_B] = $iY + $iH - 1
        $aCandidates[$iRow][$HT_COL_ID] = $iStudent
    Next
    Return $aCandidates
EndFunc

; Eleve dont la bulle est sous le curseur (-1 = aucune).
Func RaiseHand_GetBubbleStudentAt($iMouseX, $iMouseY)
    If UBound($g_aRaiseHands) = 0 Then Return -1
    Return HitTest_ResolveTopmostId(RaiseHand_BuildHitCandidates(), $iMouseX, $iMouseY, -1)
EndFunc

Func RaiseHand_UpdateHover($iMouseX, $iMouseY)
    $g_iRaiseHandHoverStudent = -1
    If UBound($g_aRaiseHands) = 0 Then Return
    If Hud_AreInteractionsLocked() Then Return
    $g_iRaiseHandHoverStudent = RaiseHand_GetBubbleStudentAt($iMouseX, $iMouseY)
EndFunc

; Clic gauche sur une bulle : True si consomme (l'echange demarre).
Func RaiseHand_HandleClick($iMouseX, $iMouseY)
    If UBound($g_aRaiseHands) = 0 Then Return False
    If Hud_AreInteractionsLocked() Then Return False
    ; Un seul echange a la fois : c'est une cinematique de James.
    If $g_bRaiseHandActive Or TeacherCutscene_IsActive() Then Return False

    Local $iStudent = RaiseHand_GetBubbleStudentAt($iMouseX, $iMouseY)
    If $iStudent < 0 Then Return False
    Local $iRow = RaiseHand_FindHand($iStudent)
    If $iRow < 0 Then Return False

    Sound_PlaySfx("assets/sounds/sfx/21__SFX_actionSend.wav")
    Local $iRequest = Int($g_aRaiseHands[$iRow][$RH_HAND_REQUEST])
    Local $bHostile = $g_aRaiseHands[$iRow][$RH_HAND_HOSTILE]
    ; La bulle part en fondu pendant que James se met en marche.
    $g_aRaiseHands[$iRow][$RH_HAND_FADE_MS] = $RAISE_HAND_FADE_OUT_MS
    $g_iRaiseHandHoverStudent = -1
    RaiseHand_StartExchange($iStudent, $iRequest, $bHostile)
    Return True
EndFunc

; Bulle de replique de l'eleve. Dessinee au meme rang que les autres popups de
; classe (par-dessus l'overlay de detail), contrairement a la bulle souris.
Func RaiseHand_DrawBubbleOverlay($hGraphics)
    If $hGraphics = 0 Then Return
    StudentSay_Draw($hGraphics)
EndFunc

; Bulles souris en attente de clic. Dessinees AVANT l'overlay de detail (issue
; #826) : elle appartient a la classe, elle doit donc passer sous le voile et le
; panneau de detail, pas par-dessus.
Func RaiseHand_DrawPendingBubbleOverlay($hGraphics)
    If $hGraphics = 0 Then Return
    For $i = 0 To UBound($g_aRaiseHands) - 1
        Local $fAlpha = 1.0
        Local $fFadeMs = $g_aRaiseHands[$i][$RH_HAND_FADE_MS]
        If $fFadeMs > 0 Then
            $fAlpha = $fFadeMs / $RAISE_HAND_FADE_OUT_MS
            If $fAlpha < 0 Then $fAlpha = 0
        EndIf
        Local $iStudent = Int($g_aRaiseHands[$i][$RH_HAND_STUDENT])
        RaiseHand_DrawOneBubble($hGraphics, $iStudent, $fAlpha, ($iStudent = $g_iRaiseHandHoverStudent))
    Next
EndFunc

Func RaiseHand_DrawOneBubble($hGraphics, $iStudent, $fAlpha, $bHovered)
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    If Not RaiseHand_GetBubbleRect($iStudent, $iX, $iY, $iW, $iH) Then Return

    ; Les arcs des coins ont besoin de l'antialiasing : le moteur travaille en
    ; mode 0 (pixel art) partout ailleurs, on le retablit en sortie.
    Local $iRadius = Render_ScaledOffset($RAISE_HAND_POPUP_RADIUS)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 2)

    ; Glow de survol : anneaux jaunes concentriques derriere la bulle. Le rayon
    ; croit avec l'anneau pour que chaque contour reste parallele a la bulle.
    If $bHovered And $fAlpha >= 1.0 Then
        For $iRing = $RAISE_HAND_GLOW_RING_COUNT To 1 Step -1
            Local $iGrow = Render_ScaledOffset($iRing)
            Local $hGlow = Render_CreateSolidBrush(BitOR(BitShift($RAISE_HAND_GLOW_RING_ALPHA, -24), $RAISE_HAND_GLOW_COLOR_RGB))
            Render_FillRoundedRect($hGraphics, $iX - $iGrow, $iY - $iGrow, $iW + ($iGrow * 2), $iH + ($iGrow * 2), _
                    $iRadius + $iGrow, $hGlow)
            _GDIPlus_BrushDispose($hGlow)
        Next
    EndIf

    Local $iBgColor = RaiseHand_ApplyAlpha($RAISE_HAND_POPUP_BG_COLOR, $fAlpha)
    Local $hBg = Render_CreateSolidBrush($iBgColor)
    Render_FillRoundedRect($hGraphics, $iX, $iY, $iW, $iH, $iRadius, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Contour trace sur des demi-pixels (+0.5, rect reduit d'1px) avec un pen 1px
    ; centre : sur des coordonnees entieres, l'antialiasing etalerait le trait sur
    ; 2px a ~50% d'opacite (bordure epaisse et delavee).
    Local $hBorderPath = Render_CreateRoundedRectPath($iX + 0.5, $iY + 0.5, $iW - 1, $iH - 1, $iRadius)
    If $hBorderPath <> 0 Then
        Local $hPen = _GDIPlus_PenCreate(RaiseHand_ApplyAlpha($RAISE_HAND_POPUP_BORDER_COLOR, $fAlpha), 1)
        _GDIPlus_GraphicsDrawPath($hGraphics, $hBorderPath, $hPen)
        _GDIPlus_PenDispose($hPen)
        _GDIPlus_PathDispose($hBorderPath)
    EndIf

    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)

    ; Animation de souris (clic gauche), deja implementee par le moteur.
    Local $iPad = Render_ScaledOffset($RAISE_HAND_POPUP_PADDING)
    Render_DrawMouseHintToGraphics($hGraphics, $iX + $iPad, $iY + $iPad, False)
EndFunc

; Applique un facteur d'opacite au canal alpha d'une couleur 0xAARRGGBB.
Func RaiseHand_ApplyAlpha($iColor, $fAlpha)
    If $fAlpha >= 1.0 Then Return $iColor
    If $fAlpha < 0 Then $fAlpha = 0
    Local $iA = Int(BitAND(BitShift($iColor, 24), 0xFF) * $fAlpha)
    Return BitOR(BitShift($iA, -24), BitAND($iColor, 0x00FFFFFF))
EndFunc

;--- Cinematique de l'echange ------------------------------------------------

; $iHandRequest : nature portee par la main ($STR_HAND_*, -1 = au hasard).
Func RaiseHand_StartExchange($iStudent, $iHandRequest, $bHostile)
    $g_bRaiseHandActive = True
    $g_iRaiseHandTalker = $iStudent
    $g_iRaiseHandRequest = RaiseHand_ResolveRequest($iHandRequest)
    $g_bRaiseHandTalkerHostile = ($bHostile ? True : False)
    $g_iRaiseHandChosenRow = -1
    $g_bRaiseHandChoiceOpen = False
    $g_iRaiseHandPhase = $RH_PHASE_IDLE
    ReDim $g_aRaiseHandChoices[0][$RH_ROW_MAX]

    ; La selection HUD est soldee des le clic (comme SkillCast) : elle resterait
    ; sinon surlignee pendant tout l'aller-retour de James.
    Hud_ClearSelection()

    Local $bFlip = SkillCast_ShouldFlipTowardStudent($iStudent)
    ; Le step TCS_ANIM est indispensable : sans lui James garderait l'animation
    ; dans laquelle il etait avant le clic. Il tient la pose STAND_BACK pendant
    ; tout l'echange. Sa col 5 reecrit le flip : on y repasse celui du TCS_FACE.
    Local $aSteps[15][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_ACT_SPOT, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlip, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, $bFlip, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbTeacherWhat", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsTeacherSayDone", $RAISE_HAND_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbStudentRequest", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsStudentSayDone", $RAISE_HAND_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbOpenChoice", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsChoiceDone", 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbApplyOutcome", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsOutcomeDone", $RAISE_HAND_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbAfterReturn", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsAfterReturnDone", $RAISE_HAND_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "RaiseHand_OnCutsceneEnd")
EndFunc

; Rejeu d'un echange sauvegarde alors que la popup de choix etait ouverte
; (US #770). Le debut de l'echange (« Oui <nom> ? ») n'est pas rejoue : James
; repart au repere ACT_SPOT et l'eleve REFORMULE sa demande, pour que le joueur
; retrouve le contexte avant que la popup ne se repose a l'identique.
Func RaiseHand_StartRestoredExchange($iStudent, $iRequest, $bHostile, ByRef $aChoices)
    $g_bRaiseHandActive = True
    $g_iRaiseHandTalker = $iStudent
    $g_iRaiseHandRequest = $iRequest
    $g_bRaiseHandTalkerHostile = ($bHostile ? True : False)
    $g_iRaiseHandChosenRow = -1
    $g_bRaiseHandChoiceOpen = False
    $g_iRaiseHandChoiceHover = -1
    $g_iRaiseHandPhase = $RH_PHASE_IDLE
    $g_aRaiseHandChoices = $aChoices

    Hud_ClearSelection()

    Local $bFlip = SkillCast_ShouldFlipTowardStudent($iStudent)
    Local $aSteps[13][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_ACT_SPOT, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlip, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, $bFlip, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbRestoreStudentRequest", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsStudentSayDone", $RAISE_HAND_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbReopenChoice", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsChoiceDone", 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbApplyOutcome", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsOutcomeDone", $RAISE_HAND_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "RaiseHand_CbAfterReturn", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "RaiseHand_IsAfterReturnDone", $RAISE_HAND_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "RaiseHand_OnCutsceneEnd")
EndFunc

Func RaiseHand_OnCutsceneEnd()
    $g_bRaiseHandActive = False
    $g_bRaiseHandChoiceOpen = False
    $g_iRaiseHandPhase = $RH_PHASE_IDLE
    ; De retour au tableau : Teacher_StopSpecialAnimation retombe sur WRITE.
    Teacher_StopSpecialAnimation()
EndFunc

; Step CALL : « Oui <nom> ? »
Func RaiseHand_CbTeacherWhat($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $sName = ""
    If $g_iRaiseHandTalker >= 0 And $g_iRaiseHandTalker < UBound($g_aStudents) Then
        $sName = String($g_aStudents[$g_iRaiseHandTalker][$STUDENT_NAME])
    EndIf
    TeacherCutscene_ShowSayBubble(L10n_Get("T_What", __L10n_P("name", $sName)), 0)
EndFunc

Func RaiseHand_IsTeacherSayDone()
    Return (Not TeacherCutscene_IsSaying())
EndFunc

; Step CALL : l'eleve formule sa demande (fixee au clic, RaiseHand_StartExchange).
Func RaiseHand_CbStudentRequest($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    RaiseHand_SayRequestLine()
EndFunc

; Demande jouee ($RH_REQ_*) pour la nature portee par l'attaque ($STR_HAND_*,
; issue #1195). Le soin a deux formulations, tirees au hasard ; une demande sans
; nature est tiree parmi toutes.
Func RaiseHand_ResolveRequest($iHandRequest)
    Switch $iHandRequest
        Case $STR_HAND_QUESTION
            Return $RH_REQ_QUESTION
        Case $STR_HAND_OUT
            Return $RH_REQ_OUT
        Case $STR_HAND_NOTE
            Return $RH_REQ_NOTE
        Case $STR_HAND_HEAL
            Return (Random(0, 1, 1) = 0) ? $RH_REQ_HEAL : $RH_REQ_HAT
    EndSwitch
    Return Random($RH_REQ_OUT, $RH_REQ_QUESTION, 1)
EndFunc

; Step CALL du rejeu (US #770) : la NATURE de la demande vient de la sauvegarde
; et n'est pas re-tiree. Seule sa formulation l'est, pour les demandes portees
; par un groupe de repliques aleatoires ("m_out", "m_hat") : le sens de la
; demande et les lignes de choix, eux, ne bougent pas.
Func RaiseHand_CbRestoreStudentRequest($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    RaiseHand_SayRequestLine()
EndFunc

; Bulle de l'eleve correspondant a la demande courante.
Func RaiseHand_SayRequestLine()
    Switch $g_iRaiseHandRequest
        Case $RH_REQ_OUT
            RaiseHand_ShowStudentSay(L10n_Random("m_out"))
        Case $RH_REQ_NOTE
            RaiseHand_ShowStudentSay(L10n_Get("HW_Note"))
        Case $RH_REQ_HEAL
            RaiseHand_ShowStudentSay(L10n_Get("HW_Heal"))
        Case $RH_REQ_HAT
            RaiseHand_ShowStudentSay(L10n_Random("m_hat"))
        Case Else ; $RH_REQ_QUESTION
            RaiseHand_ShowStudentSay(L10n_Get("S_Question"))
    EndSwitch
EndFunc

; Step CALL : ouvre la popup de choix quand la demande en appelle une.
Func RaiseHand_CbOpenChoice($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iRaiseHandChosenRow = -1
    $g_iRaiseHandChoiceHover = -1

    Switch $g_iRaiseHandRequest
        Case $RH_REQ_OUT
            RaiseHand_BuildYesNoChoices()
        Case $RH_REQ_QUESTION
            RaiseHand_BuildQuestionChoices()
        Case Else
            Return ; demandes sans choix : effet applique directement
    EndSwitch

    If UBound($g_aRaiseHandChoices) = 0 Then Return
    $g_bRaiseHandChoiceOpen = True
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
EndFunc

; Step CALL du rejeu : les lignes viennent de la sauvegarde (deja recopiees dans
; $g_aRaiseHandChoices par RaiseHand_StartRestoredExchange), aucun nouveau
; tirage. Sans ligne relue, la popup est sautee et l'echange se solde comme une
; demande sans choix.
Func RaiseHand_CbReopenChoice($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iRaiseHandChosenRow = -1
    $g_iRaiseHandChoiceHover = -1
    If UBound($g_aRaiseHandChoices) = 0 Then Return
    $g_bRaiseHandChoiceOpen = True
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
EndFunc

Func RaiseHand_IsChoiceDone()
    Return (Not $g_bRaiseHandChoiceOpen)
EndFunc

; L'issue est jouee quand sa phase est soldee ET que ses retours de jeu (soin,
; etat pose, reponse de James, issue #1137) sont passes.
Func RaiseHand_IsOutcomeDone()
    Return ($g_iRaiseHandPhase = $RH_PHASE_IDLE And Not GameFeedback_IsQueueBusy())
EndFunc

; Step CALL, James revenu au tableau : la fin d'une reponse « je ne sais pas »
; (« t.setAnim(TA_WriteBoard); 400; s.say("..."); 1000; »).
Func RaiseHand_CbAfterReturn($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bRaiseHandDontKnowBack Then Return
    $g_bRaiseHandDontKnowBack = False
    GameFeedback_PlayAnswerDontKnowBack($g_iRaiseHandTalker)
EndFunc

Func RaiseHand_IsAfterReturnDone()
    Return Not GameFeedback_IsQueueBusy()
EndFunc

;--- Construction des choix --------------------------------------------------

; Libelle d'une ligne, DERIVE de sa nature et de sa valeur : une ligne ne
; contient donc rien d'irreproductible, ce qui permet a la sauvegarde (US #770)
; de ne stocker que (nature, valeur, cout) et de reconstruire le texte.
Func RaiseHand_BuildRowText($iKind, $iValue)
    Switch $iKind
        Case $RH_ANS_YES
            Return L10n_Get("Yes")
        Case $RH_ANS_NO
            Return L10n_Get("No")
        Case $RH_ANS_HEAL
            Return L10n_Get("QR_Heal", __L10n_P("n", $iValue))
        Case $RH_ANS_CLEAN
            Return L10n_Get("QR_Clean")
        Case $RH_ANS_HIT
            Return L10n_Get("QR_Hit", __L10n_P("n", $iValue))
        Case $RH_ANS_STATE
            Return L10n_Get("QR_State", __L10n_P("state", State_GetDefinitionName($iValue)))
        Case Else ; $RH_ANS_NO_EFFECT
            Return L10n_Get("QR_NoEffect")
    EndSwitch
EndFunc

Func RaiseHand_AppendChoice($iKind, $iValue, $iCost)
    Local $iRow = UBound($g_aRaiseHandChoices)
    ReDim $g_aRaiseHandChoices[$iRow + 1][$RH_ROW_MAX]
    $g_aRaiseHandChoices[$iRow][$RH_ROW_KIND] = $iKind
    $g_aRaiseHandChoices[$iRow][$RH_ROW_VALUE] = $iValue
    $g_aRaiseHandChoices[$iRow][$RH_ROW_COST] = $iCost
    $g_aRaiseHandChoices[$iRow][$RH_ROW_TEXT] = RaiseHand_BuildRowText($iKind, $iValue)
EndFunc

Func RaiseHand_BuildYesNoChoices()
    ReDim $g_aRaiseHandChoices[0][$RH_ROW_MAX]
    RaiseHand_AppendChoice($RH_ANS_YES, 0, 0)
    RaiseHand_AppendChoice($RH_ANS_NO, 0, 0)
EndFunc

; Popup de reponse a une question : les lignes de l'original (regles et ordre
; dans QuestionAnswerRules.au3, issue #1215) -- ne pas repondre, reponse
; gratuite (1 fois sur 4), reponse courte, reponse complete.
Func RaiseHand_BuildQuestionChoices()
    ReDim $g_aRaiseHandChoices[0][$RH_ROW_MAX]

    Local $iStudent = $g_iRaiseHandTalker
    Local $iCost = QuestionAnswerRules_DrawCost()
    Local $iDamage = QuestionAnswerRules_DrawDamage($iCost)
    ; Orateur : -1 sur les couts quel que soit son niveau (TComp de l'original).
    Local $bOrator = (SkillChoice_GetPassiveTotal("answer_cost_reduction") > 0)
    Local $aRows[0][$QAR_COLS]
    QuestionAnswerRules_Build($aRows, $iCost, $iDamage, $bOrator, StudentTurn_IsAggressive($iStudent))

    For $i = 0 To UBound($aRows) - 1
        Local $iValue = Int($aRows[$i][$QAR_COL_VALUE])
        RaiseHand_AppendChoice(RaiseHand_AnswerKindFromEffect(Int($aRows[$i][$QAR_COL_EFFECT]), $iValue), $iValue, _
                Int($aRows[$i][$QAR_COL_COST]))
    Next
EndFunc

; Nature de ligne ($RH_ANS_*) pour un effet de QuestionAnswerRules. Un coup a 0
; degat est « ne pas repondre ».
Func RaiseHand_AnswerKindFromEffect($iEffect, $iValue)
    Switch $iEffect
        Case $QAR_EFFECT_STATE
            Return $RH_ANS_STATE
        Case $QAR_EFFECT_CLEAN
            Return $RH_ANS_CLEAN
        Case $QAR_EFFECT_HEAL
            Return $RH_ANS_HEAL
    EndSwitch
    Return ($iValue > 0) ? $RH_ANS_HIT : $RH_ANS_NO_EFFECT
EndFunc

;--- Popup de choix : geometrie, survol, clic -------------------------------

; Largeur visuelle du libelle d'une ligne (tokens icone {life}... compris).
Func RaiseHand_MeasureRowTextWidth($hGfx, $sText)
    Local $aParts = StringRegExp($sText, "(\{life2\}|\{life\}|\{boredom\}|[^{}]+)", 3)
    If Not IsArray($aParts) Then
        Return SkillsUi_MeasureSmallTextWidth($hGfx, $sText, $FONT_SMALL)
    EndIf

    Local $iWidth = 0
    For $i = 0 To UBound($aParts) - 1
        Local $iTokenW = Render_GetInlineTokenIconWidth($aParts[$i])
        If $iTokenW > 0 Then
            $iWidth += $iTokenW
        Else
            $iWidth += SkillsUi_MeasureSmallTextWidth($hGfx, $aParts[$i], $FONT_SMALL)
        EndIf
    Next
    Return $iWidth
EndFunc

Func RaiseHand_GetRowCostText($iRow)
    If $iRow < 0 Or $iRow >= UBound($g_aRaiseHandChoices) Then Return ""
    Local $iCost = Int($g_aRaiseHandChoices[$iRow][$RH_ROW_COST])
    If $iCost <= 0 Then Return ""
    Return L10n_Get("Cost", __L10n_P("n", $iCost))
EndFunc

; Geometrie de la popup de choix, partagee par le rendu et les hit-tests.
; Placement identique a la popup d'achat : a droite de la tete de James, pointe
; a gauche (Render_ComputePopupLateralPlacement).
Func RaiseHand_ComputeChoiceLayout($hGfx, ByRef $iPanelX, ByRef $iPanelY, ByRef $iPanelW, ByRef $iPanelH, _
        ByRef $aRowY, ByRef $iRowH)
    Local $iCount = UBound($g_aRaiseHandChoices)
    If Not $g_bRaiseHandChoiceOpen Or $iCount = 0 Then Return False

    Local $iPad = Render_ScaledOffset(4)
    Local $iGap = Render_ScaledOffset(6)
    Local $iLineHeight = SkillsUi_GetTokenizedSmallLineHeight($hGfx, $FONT_SMALL)
    $iRowH = $iLineHeight + ($SMALL_TEXT_PADDING_Y * 2)

    Local $iHeartW = Render_GetAssetWidth($ASSET_COEUR)
    Local $iHeartH = Render_GetAssetHeight($ASSET_COEUR)
    If $iHeartW < 0 Then $iHeartW = 0
    If $iHeartH < 0 Then $iHeartH = 0
    If $iHeartH > $iRowH Then $iRowH = $iHeartH

    Local $iContentW = 0
    For $i = 0 To $iCount - 1
        ; Le rendu du texte decale le curseur de $SMALL_TEXT_PADDING_X : la
        ; largeur de contenu doit le prevoir des deux cotes.
        Local $iRowW = RaiseHand_MeasureRowTextWidth($hGfx, String($g_aRaiseHandChoices[$i][$RH_ROW_TEXT])) + ($SMALL_TEXT_PADDING_X * 2)
        Local $sCost = RaiseHand_GetRowCostText($i)
        If $sCost <> "" Then
            $iRowW += $iGap + SkillsUi_MeasureSmallTextWidth($hGfx, $sCost, $FONT_SMALL) + Render_ScaledOffset(2) + $iHeartW
        EndIf
        If $iRowW > $iContentW Then $iContentW = $iRowW
    Next

    $iPanelW = $iContentW + ($iPad * 2)
    $iPanelH = ($iRowH * $iCount) + ($iPad * 2)

    Local $iHeadX = 0, $iHeadY = 0
    Teacher_GetHeadAnchorScreenPoint($iHeadX, $iHeadY)
    Local $iAnchorX = $iHeadX + Render_ScaledOffset(13)   ; bord droit du sprite de James
    Local $iPointerY = 0
    Render_ComputePopupLateralPlacement($iAnchorX, $iHeadY, $iPanelW, $iPanelH, $POPUP_POINTER_LEFT, _
            $iPanelX, $iPanelY, $iPointerY)

    ReDim $aRowY[$iCount]
    For $i = 0 To $iCount - 1
        $aRowY[$i] = $iPanelY + $iPad + ($i * $iRowH)
    Next
    Return True
EndFunc

Func RaiseHand_GetChoiceRowAt($iMouseX, $iMouseY)
    Local $iCount = UBound($g_aRaiseHandChoices)
    If Not $g_bRaiseHandChoiceOpen Or $iCount = 0 Then Return -1

    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[1], $iRowH = 0
    If Not RaiseHand_ComputeChoiceLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, _
            $aRowY, $iRowH) Then
        Return -1
    EndIf
    If $iMouseX < $iPanelX Or $iMouseX > $iPanelX + $iPanelW Then Return -1
    For $i = 0 To $iCount - 1
        If $iMouseY >= $aRowY[$i] And $iMouseY < $aRowY[$i] + $iRowH Then Return $i
    Next
    Return -1
EndFunc

Func RaiseHand_IsChoiceOpen()
    Return $g_bRaiseHandChoiceOpen
EndFunc

Func RaiseHand_UpdateChoiceHover($iMouseX, $iMouseY)
    If Not $g_bRaiseHandChoiceOpen Then Return
    $g_iRaiseHandChoiceHover = RaiseHand_GetChoiceRowAt($iMouseX, $iMouseY)
EndFunc

; Clic modal : seul un clic sur une ligne resout. La popup n'a pas d'annulation
; (le prof DOIT repondre) : un clic ailleurs est consomme sans effet.
Func RaiseHand_HandleChoiceClick($iMouseX, $iMouseY)
    If Not $g_bRaiseHandChoiceOpen Then Return False

    Local $iRow = RaiseHand_GetChoiceRowAt($iMouseX, $iMouseY)
    If $iRow < 0 Then Return True

    ; Le cout ne doit jamais achever James : une reponse inabordable est refusee
    ; (la popup reste ouverte) au lieu de declencher la crise de nerfs.
    Local $iCost = Int($g_aRaiseHandChoices[$iRow][$RH_ROW_COST])
    If $iCost > 0 And $iCost >= Int($g_tScene[$SCENE_PROF_HP]) Then
        ErrorOverlay_Show("_Err_NotEnoughSelfControl")
        Return True
    EndIf

    $g_iRaiseHandChosenRow = $iRow
    $g_bRaiseHandChoiceOpen = False
    $g_iRaiseHandChoiceHover = -1
    Sound_PlaySfx("assets/sounds/sfx/21__SFX_actionSend.wav")
    Return True
EndFunc

Func RaiseHand_DrawChoicePopup($hGfx)
    If Not $g_bRaiseHandChoiceOpen Or $hGfx = 0 Then Return

    Local $iCount = UBound($g_aRaiseHandChoices)
    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[1], $iRowH = 0
    If Not RaiseHand_ComputeChoiceLayout($hGfx, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aRowY, $iRowH) Then Return

    Local $iPad = Render_ScaledOffset(4)

    ; Fond + pointe laterale via la chrome de popup partagee : la chrome
    ; recalcule le meme placement que RaiseHand_ComputeChoiceLayout.
    Local $iHeadX = 0, $iHeadY = 0
    Teacher_GetHeadAnchorScreenPoint($iHeadX, $iHeadY)
    Local $iAnchorX = $iHeadX + Render_ScaledOffset(13)
    Local $iOutX = 0, $iOutY = 0, $bBelow = False, $iPointerX = 0
    Render_DrawPopupChrome($hGfx, $iAnchorX, $iHeadY, $iPanelW, $iPanelH, $RAISE_HAND_CHOICE_BG_COLOR, _
            $iOutX, $iOutY, $bBelow, $iPointerX, $RAISE_HAND_CHOICE_BORDER_COLOR, False, 0, $POPUP_POINTER_LEFT)

    Local $iHeartW = Render_GetAssetWidth($ASSET_COEUR)
    Local $iHeartH = Render_GetAssetHeight($ASSET_COEUR)
    If $iHeartW < 0 Then $iHeartW = 0
    If $iHeartH < 0 Then $iHeartH = 0

    ; Le liseré (pen 1px aligne a l'interieur) occupe le pixel de bord du panneau :
    ; on inset le fond hover de cette epaisseur pour ne pas le recouvrir.
    Local $iBorder = 1

    For $i = 0 To $iCount - 1
        Local $iRowY = $aRowY[$i]
        If $i = $g_iRaiseHandChoiceHover Then
            Local $iHoverTop = $iRowY
            If $iHoverTop < $iPanelY + $iBorder Then $iHoverTop = $iPanelY + $iBorder
            Local $iHoverBottom = $iRowY + $iRowH
            If $iHoverBottom > $iPanelY + $iPanelH - $iBorder Then $iHoverBottom = $iPanelY + $iPanelH - $iBorder
            Local $hHover = Render_CreateSolidBrush($RAISE_HAND_CHOICE_HOVER_COLOR)
            _GDIPlus_GraphicsFillRect($hGfx, $iPanelX + $iBorder, $iHoverTop, $iPanelW - (2 * $iBorder), $iHoverBottom - $iHoverTop, $hHover)
            _GDIPlus_BrushDispose($hHover)
        EndIf

        Local $sText = String($g_aRaiseHandChoices[$i][$RH_ROW_TEXT])
        Local $iTextW = RaiseHand_MeasureRowTextWidth($hGfx, $sText)
        SkillsUi_DrawTokenizedSmallText($hGfx, $sText, $iPanelX + $iPad, $iRowY, $FONT_SMALL, _
                $RAISE_HAND_CHOICE_TEXT_COLOR, $iTextW + ($SMALL_TEXT_PADDING_X * 2))

        Local $sCost = RaiseHand_GetRowCostText($i)
        If $sCost = "" Then ContinueLoop

        Local $iCostW = SkillsUi_MeasureSmallTextWidth($hGfx, $sCost, $FONT_SMALL)
        Local $iHeartX = $iPanelX + $iPanelW - $iPad - $iHeartW
        Local $iCostX = $iHeartX - Render_ScaledOffset(2) - $iCostW
        Render_DrawSmallTextOnGraphics($hGfx, $sCost, $iCostX, $iRowY, $FONT_SMALL, $RAISE_HAND_COST_TEXT_COLOR, _
                $iCostW + ($SMALL_TEXT_PADDING_X * 2), $iRowH)
        If $iHeartW > 0 And $iHeartH > 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$ASSET_COEUR], $iHeartX, _
                    $iRowY + Int(($iRowH - $iHeartH) / 2), $iHeartW, $iHeartH)
        EndIf
    Next
EndFunc

;--- Application de la reponse ----------------------------------------------

; Step CALL : applique l'effet retenu et enchaine les repliques.
Func RaiseHand_CbApplyOutcome($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = $g_iRaiseHandTalker

    ; Les demandes sans choix (L_StudentSay, issue #1137) : leur mise en scene, puis
    ; leur effet, dont le retour de jeu suit dans la meme file (etat pose, soin).
    ; L'issue attend la fin de la file (RaiseHand_IsOutcomeDone).
    Switch $g_iRaiseHandRequest
        Case $RH_REQ_NOTE
            GameFeedback_PlayRequestNote($iStudent)
            State_AddActiveState($iStudent, $RAISE_HAND_STATE_NOTE_PLUS_1, $iStudent)
            $g_iRaiseHandPhase = $RH_PHASE_IDLE
            Return

        Case $RH_REQ_HEAL, $RH_REQ_HAT
            GameFeedback_PlayRequestHeal($iStudent)
            Scene_AdjustProfHp(QuestionAnswerRules_DrawHealRequest())
            $g_iRaiseHandPhase = $RH_PHASE_IDLE
            Return
    EndSwitch

    If $g_iRaiseHandChosenRow < 0 Or $g_iRaiseHandChosenRow >= UBound($g_aRaiseHandChoices) Then
        RaiseHand_BeginSimplePause()
        Return
    EndIf

    Local $iKind = Int($g_aRaiseHandChoices[$g_iRaiseHandChosenRow][$RH_ROW_KIND])
    Local $iValue = Int($g_aRaiseHandChoices[$g_iRaiseHandChosenRow][$RH_ROW_VALUE])
    Local $iCost = Int($g_aRaiseHandChoices[$g_iRaiseHandChosenRow][$RH_ROW_COST])

    ; Les reponses de James (TAction.Answer de l'original, issue #1137).
    Switch $iKind
        Case $RH_ANS_YES
            ; « t.say(Tx.T_Accept); 700; s.setAnim(SA_Happy); laugh03 » (cf.
            ; RaiseHand_UpdatePhase), puis l'eleve sort. Il cesse de discuter
            ; des l'accord (Solver methode 4779).
            RaiseHand_StopChat($iStudent)
            TeacherCutscene_ShowSayBubble(L10n_Get("T_Accept"), 0)
            $g_fRaiseHandPhaseMs = $RAISE_HAND_ANSWER_SAY_MS
            $g_iRaiseHandPhase = $RH_PHASE_ACCEPT_SAY

        Case $RH_ANS_NO
            ; « t.say(Tx.T_Refuse); 700; ».
            TeacherCutscene_ShowSayBubble(L10n_Get("T_Refuse"), 0)
            $g_fRaiseHandPhaseMs = $RAISE_HAND_ANSWER_SAY_MS
            $g_iRaiseHandPhase = $RH_PHASE_REFUSE_SAY

        Case $RH_ANS_NO_EFFECT
            ; « je ne sais pas » : [T_DontKnow], l'eleve se rassoit, James repart
            ; au tableau ou il ecrit, et l'eleve lache « ... » (RaiseHand_CbAfterReturn).
            GameFeedback_PlayAnswerDontKnow($iStudent)
            $g_bRaiseHandDontKnowBack = True
            $g_iRaiseHandPhase = $RH_PHASE_IDLE

        Case Else
            ; James explique, l'eleve ecrit, petite explosion. L'effet est
            ; applique dans la foulee -- il est donc acquis meme si le jeu se ferme
            ; -- mais ses retours de jeu (coup, etat, soin) passent APRES la
            ; partition de la reponse, dans la meme file, comme les logs de
            ; l'original.
            GameFeedback_PlayAnswerQuestion($iStudent)
            RaiseHand_ApplyAnswerEffect($iKind, $iValue, $iCost, $iStudent)
            $g_iRaiseHandPhase = $RH_PHASE_IDLE
    EndSwitch
EndFunc

Func RaiseHand_BeginSimplePause()
    $g_fRaiseHandPhaseMs = $RAISE_HAND_SIMPLE_PAUSE_MS
    $g_iRaiseHandPhase = $RH_PHASE_SIMPLE_WAIT
EndFunc

Func RaiseHand_ApplyAnswerEffect($iKind, $iValue, $iCost, $iStudent)
    If $iCost > 0 Then
        Scene_AdjustProfHp(-$iCost)
    EndIf

    Switch $iKind
        Case $RH_ANS_HEAL
            Scene_AdjustProfHp($iValue)
        Case $RH_ANS_CLEAN
            RaiseHand_RemoveOneNegativeState($iStudent)
        Case $RH_ANS_HIT
            ; Le coup de l'original sans critique ni resistance de base, ni bonus
            ; de James (Twinoide, assistants) : seuls les etats de l'eleve jouent,
            ; l'ennui absorbe d'abord (Student_TakeHit, issue #1213).
            If $iValue > 0 Then Student_TakeHit($iStudent, $iValue, 0, 0)
        Case $RH_ANS_STATE
            ; Un etat deja present est retire puis repose (St, l. 2545).
            If State_StudentHasEtat($iStudent, $iValue) Then State_RemoveActiveState($iStudent, $iValue)
            State_AddActiveState($iStudent, $iValue, $iStudent)
    EndSwitch
EndFunc

; L'eleve qui sort cesse de discuter, et son partenaire avec lui (l'original
; retire « Discute » au second quand il n'a plus personne a qui parler).
Func RaiseHand_StopChat($iStudent)
    If Not State_StudentHasEtat($iStudent, $RAISE_HAND_STATE_CHAT) Then Return
    Local $iPartner = StateTurn_FindChatPartner($iStudent)
    State_RemoveActiveState($iStudent, $RAISE_HAND_STATE_CHAT)
    If $iPartner >= 0 Then State_RemoveActiveState($iPartner, $RAISE_HAND_STATE_CHAT)
EndFunc

; Retire UN etat negatif / critique de l'eleve, tire au hasard parmi les siens.
Func RaiseHand_RemoveOneNegativeState($iStudent)
    Local $aCandidates[0]
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID]) <> $iStudent Then ContinueLoop
        Local $iEtat = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        If State_GetDefinitionType($iEtat) > 0 Then ContinueLoop
        ReDim $aCandidates[UBound($aCandidates) + 1]
        $aCandidates[UBound($aCandidates) - 1] = $iEtat
    Next
    If UBound($aCandidates) = 0 Then Return
    State_RemoveActiveState($iStudent, $aCandidates[Random(0, UBound($aCandidates) - 1, 1)])
EndFunc

;--- Absence « toilettes » : sortie, decompte, retour -----------------------

; Un eleve aux toilettes n'est ni ciblable ni attaquant (State_IsStudentActive)
; et, contrairement au retardataire, GARDE sa place (elle reste indisponible).
Func Student_IsAtToilet($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then Return False
    Return (Int($g_aStudents[$iStudentId][$STUDENT_TOILET_TURNS]) > 0)
EndFunc

Func RaiseHand_BeginToiletExit($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    $g_aStudents[$iStudent][$STUDENT_TOILET_TURNS] = Random($RAISE_HAND_TOILET_MIN_TURNS, $RAISE_HAND_TOILET_MAX_TURNS, 1)
    ; L_StudentGoOut de l'original (issue #1138) : saut, 500 ms, puis la meme
    ; sortie que l'exclusion (porte claquee) au pas presse ; sa table reste occupee.
    GameFeedback_Enqueue(SceneScoreBook_StudentGoOut(), $iStudent)
EndFunc

; Appele une fois par tour ecoule (Scene_ProcessTurnAdvance).
Func RaiseHand_OnTurnAdvance($iTurnCount)
    If $iTurnCount <= 0 Then Return

    ; Demande restee sans reponse (issue #826, delai depuis l'issue #1195) : elle
    ; perd un tour, et retombe quand son delai est ecoule. Sans risque pour la
    ; main levee du tour qui commence : Game_Update solde l'avance de tour AVANT
    ; de dispatcher la riposte des eleves qui la fera lever.
    For $i = 1 To $iTurnCount
        RaiseHand_TickTurn()
    Next

    For $i = 0 To UBound($g_aStudents) - 1
        If Not Student_IsAtToilet($i) Then ContinueLoop
        If RaiseHand_IsReturnQueued($i) Then ContinueLoop

        ; Forcage : plus aucun eleve ciblable en classe -> il rentre tout de suite.
        If RaiseHand_ShouldForceReturn($i) Then
            RaiseHand_QueueReturn($i)
            ContinueLoop
        EndIf

        Local $iRemaining = Int($g_aStudents[$i][$STUDENT_TOILET_TURNS]) - $iTurnCount
        If $iRemaining <= 0 Then
            ; Le compteur reste a 1 jusqu'a l'assise : l'eleve ne redevient pas
            ; ciblable tant qu'il n'est pas revenu.
            $g_aStudents[$i][$STUDENT_TOILET_TURNS] = 1
            RaiseHand_QueueReturn($i)
        Else
            $g_aStudents[$i][$STUDENT_TOILET_TURNS] = $iRemaining
        EndIf
    Next
EndFunc

; Appele apres la mise a 0 des PV d'un eleve (Student_HandleDefeat) : si un
; absent attend et que plus aucun eleve n'est ciblable, il rentre tout de suite.
Func RaiseHand_OnStudentDefeated()
    For $i = 0 To UBound($g_aStudents) - 1
        If Not Student_IsAtToilet($i) Then ContinueLoop
        If RaiseHand_IsReturnQueued($i) Then ContinueLoop
        If RaiseHand_ShouldForceReturn($i) Then RaiseHand_QueueReturn($i)
    Next
EndFunc

; True s'il ne reste plus aucun eleve ciblable hors l'absent lui-meme.
Func RaiseHand_ShouldForceReturn($iAbsent)
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iAbsent Then ContinueLoop
        If State_IsStudentActive($i) Then Return False
    Next
    Return True
EndFunc

Func RaiseHand_IsReturnQueued($iStudent)
    If $iStudent = $g_iRaiseHandReturningStudent Then Return True
    For $i = 0 To UBound($g_aRaiseHandReturnQueue) - 1
        If $g_aRaiseHandReturnQueue[$i] = $iStudent Then Return True
    Next
    Return False
EndFunc

Func RaiseHand_QueueReturn($iStudent)
    ; Il revient avec sa pose de jeu, pas l'air content de son depart.
    If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then SkillScore_ClearStudentPose($iStudent)
    ReDim $g_aRaiseHandReturnQueue[UBound($g_aRaiseHandReturnQueue) + 1]
    $g_aRaiseHandReturnQueue[UBound($g_aRaiseHandReturnQueue) - 1] = $iStudent
EndFunc

; Demarrage differe du retour : une seule rentree mise en scene a la fois, et
; jamais par-dessus une autre cinematique (meme garde que LateStudent_Update).
Func RaiseHand_UpdateReturns()
    If UBound($g_aRaiseHandReturnQueue) = 0 Then Return
    If Not Scene_IsSchool() Then Return
    If TeacherCutscene_IsActive() Then Return

    Local $iStudent = $g_aRaiseHandReturnQueue[0]
    For $i = 0 To UBound($g_aRaiseHandReturnQueue) - 2
        $g_aRaiseHandReturnQueue[$i] = $g_aRaiseHandReturnQueue[$i + 1]
    Next
    ReDim $g_aRaiseHandReturnQueue[UBound($g_aRaiseHandReturnQueue) - 1]

    RaiseHand_StartReturnCutscene($iStudent)
EndFunc

; Rentree de l'absent (L_StudentGoBack de l'original, issue #1138) : on frappe a
; la porte, James se tourne, la porte s'ouvre, l'eleve apparait, la porte se
; referme 200 ms plus tard et il rejoint sa place (reservee depuis son depart)
; via l'acteur d'entree du retardataire, puis 500 ms.
Func RaiseHand_StartReturnCutscene($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iRaiseHandReturningStudent = $iStudent
    $g_iLateStudentPendingSeatStudent = $iStudent
    $g_iLateStudentPendingSeatTable = Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), Int($g_aStudents[$iStudent][$STUDENT_COL]))
    ; Il redevient un eleve normal des l'apparition a la porte (comme le
    ; retardataire, dont le compteur tombe au declenchement de son arrivee).
    $g_aStudents[$iStudent][$STUDENT_TOILET_TURNS] = 0

    Local $aSteps[16][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_StudentKnock", 0, 0, $iStudent)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginFadeIn")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsEntranceStepDone", 3000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "LateStudent_BeginWalkToSeat")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbDoor", 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "LateStudent_IsSeatWalkDone", 8000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "RaiseHand_CbReturnSeated")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 500)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "RaiseHand_OnReturnCutsceneEnd")
EndFunc

; Step CALL : assoit l'eleve revenu et lui donne l'etat « Attentif ».
Func RaiseHand_CbReturnSeated($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = $g_iRaiseHandReturningStudent
    LateStudent_SeatArrivedCall()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    State_AddActiveState($iStudent, $RAISE_HAND_STATE_ATTENTIF, $iStudent)
EndFunc

Func RaiseHand_OnReturnCutsceneEnd()
    SceneScore_End()
    ; Filet : la porte ne reste pas ouverte si la cinematique a ete coupee.
    SceneScore_CbDoor(0, 0)
    ; Filet : si la cinematique a ete ecrasee avant le step d'assise.
    If $g_iRaiseHandReturningStudent >= 0 And $g_iLateStudentPendingSeatStudent = $g_iRaiseHandReturningStudent Then
        RaiseHand_CbReturnSeated()
    EndIf
    LateStudent_ClearEntranceActor()
    $g_iRaiseHandReturningStudent = -1
    Teacher_StopSpecialAnimation()
EndFunc

;--- Persistance (US #770) ---------------------------------------------------
; Format (issue #1215) : « H2 » | mains en attente | eleve d'un echange a rejouer
; | sa demande | lignes de choix | hostilite de l'echange.
;   - mains : « eleve,nature,hostile,tours » separees par des « ; » ;
;   - lignes : « nature,valeur,cout » separees par des « ; ».
; Le LIBELLE des lignes n'est pas stocke : il se rederive de la nature et de la
; valeur (RaiseHand_BuildRowText), ce qui evite tout probleme de separateur.
; L'ancien format (une seule main, champs « attente|eleve|demande|lignes|nature|
; hostile|tours ») est encore relu.
; La file des retours de toilettes n'est pas stockee : elle se reconstruit au
; tour suivant depuis $STUDENT_TOILET_TURNS, lui persiste.

Global Const $RAISE_HAND_SAVE_FORMAT = "H2"

Func RaiseHand_Serialize()
    ; Mains en attente : celles dont le fondu de sortie est lance sont soldees (le
    ; clic ou la retombee ont deja ete pris en compte).
    Local $sHands = ""
    For $i = 0 To UBound($g_aRaiseHands) - 1
        If $g_aRaiseHands[$i][$RH_HAND_FADE_MS] > 0 Then ContinueLoop
        If $sHands <> "" Then $sHands &= ";"
        $sHands &= Int($g_aRaiseHands[$i][$RH_HAND_STUDENT]) & "," & Int($g_aRaiseHands[$i][$RH_HAND_REQUEST]) & "," & _
                ($g_aRaiseHands[$i][$RH_HAND_HOSTILE] ? 1 : 0) & "," & Int($g_aRaiseHands[$i][$RH_HAND_TURNS])
    Next

    ; Echange : seul celui mis de cote par RaiseHand_FreezeForShutdown (popup de
    ; choix ouverte) est stocke ; les autres sont soldes avant la sauvegarde.
    Local $iTalker = -1
    Local $iRequest = $RH_REQ_OUT
    Local $sRows = ""
    Local $bHostile = False
    If $g_bRaiseHandRestorePending Then
        $iTalker = $g_iRaiseHandRestoreTalker
        $iRequest = $g_iRaiseHandRestoreRequest
        $sRows = RaiseHand_SerializeChoices($g_aRaiseHandRestoreChoices)
        $bHostile = $g_bRaiseHandRestoreHostile
    EndIf

    Return $RAISE_HAND_SAVE_FORMAT & "|" & $sHands & "|" & Int($iTalker) & "|" & Int($iRequest) & "|" & $sRows & "|" & _
            ($bHostile ? 1 : 0)
EndFunc

Func RaiseHand_SerializeChoices(ByRef $aChoices)
    Local $sRows = ""
    For $i = 0 To UBound($aChoices) - 1
        If $i > 0 Then $sRows &= ";"
        $sRows &= Int($aChoices[$i][$RH_ROW_KIND]) & "," & Int($aChoices[$i][$RH_ROW_VALUE]) & "," & _
                Int($aChoices[$i][$RH_ROW_COST])
    Next
    Return $sRows
EndFunc

; La validite des eleves n'est PAS verifiee ici : l'etat du prof est relu avant
; la classe et avant les etats actifs. Une bulle est lachee au premier update si
; l'eleve n'est plus actif (RaiseHand_UpdatePendingBubbles), et le rejeu verifie
; son eleve au declenchement (RaiseHand_UpdateRestore).
Func RaiseHand_Deserialize($sData)
    RaiseHand_ClearRestore()
    RaiseHand_ClearHands()

    Local $aFields = StringSplit(String($sData), "|", $STR_NOCOUNT)
    Local $iTalker = -1, $iRequest = $RH_REQ_OUT, $sRows = "", $bHostile = False

    If UBound($aFields) >= 6 And $aFields[0] = $RAISE_HAND_SAVE_FORMAT Then
        If $aFields[1] <> "" Then
            Local $aHands = StringSplit($aFields[1], ";", $STR_NOCOUNT)
            For $i = 0 To UBound($aHands) - 1
                Local $aCells = StringSplit($aHands[$i], ",", $STR_NOCOUNT)
                If UBound($aCells) < 4 Then ContinueLoop
                RaiseHand_AddLoadedHand(Int($aCells[0]), Int($aCells[1]), (Int($aCells[2]) <> 0), Int($aCells[3]))
            Next
        EndIf
        $iTalker = Int($aFields[2])
        $iRequest = Int($aFields[3])
        $sRows = $aFields[4]
        $bHostile = (Int($aFields[5]) <> 0)
    Else
        ; Ancien format : une seule main levee.
        If UBound($aFields) < 4 Then Return False
        Local $iPending = Int($aFields[0])
        If $iPending >= 0 Then
            If UBound($aFields) >= 7 Then
                RaiseHand_AddLoadedHand($iPending, Int($aFields[4]), (Int($aFields[5]) <> 0), Int($aFields[6]))
            Else
                RaiseHand_AddLoadedHand($iPending, -1, False, 0)
            EndIf
        EndIf
        $iTalker = Int($aFields[1])
        $iRequest = Int($aFields[2])
        $sRows = $aFields[3]
    EndIf

    If $iTalker < 0 Then Return True

    ; Un echange rejoue sans ligne de choix appliquerait son effet tout seul :
    ; une donnee tronquee est donc traitee comme « pas d'echange ».
    Local $aChoices[0][$RH_ROW_MAX]
    If RaiseHand_DeserializeChoices($sRows, $aChoices) = 0 Then Return False

    If $iRequest < $RH_REQ_OUT Or $iRequest > $RH_REQ_QUESTION Then $iRequest = $RH_REQ_OUT

    $g_iRaiseHandRestoreTalker = $iTalker
    $g_iRaiseHandRestoreRequest = $iRequest
    $g_bRaiseHandRestoreHostile = $bHostile
    $g_aRaiseHandRestoreChoices = $aChoices
    $g_bRaiseHandRestorePending = True
    Return True
EndFunc

; Main relue : un tour au moins pour y repondre, et une seule par eleve.
Func RaiseHand_AddLoadedHand($iStudent, $iRequest, $bHostile, $iTurns)
    If $iStudent < 0 Or RaiseHand_FindHand($iStudent) >= 0 Then Return
    If $iTurns < 1 Then $iTurns = 1
    RaiseHand_AddHand($iStudent, $iRequest, $bHostile, $iTurns)
EndFunc

; Retourne le nombre de lignes relues.
Func RaiseHand_DeserializeChoices($sRows, ByRef $aChoices)
    ReDim $aChoices[0][$RH_ROW_MAX]
    If $sRows = "" Then Return 0

    Local $aParts = StringSplit($sRows, ";", $STR_NOCOUNT)
    For $i = 0 To UBound($aParts) - 1
        Local $aCells = StringSplit($aParts[$i], ",", $STR_NOCOUNT)
        If UBound($aCells) < 3 Then ContinueLoop

        Local $iKind = Int($aCells[0])
        Local $iValue = Int($aCells[1])
        Local $iRow = UBound($aChoices)
        ReDim $aChoices[$iRow + 1][$RH_ROW_MAX]
        $aChoices[$iRow][$RH_ROW_KIND] = $iKind
        $aChoices[$iRow][$RH_ROW_VALUE] = $iValue
        $aChoices[$iRow][$RH_ROW_COST] = Int($aCells[2])
        $aChoices[$iRow][$RH_ROW_TEXT] = RaiseHand_BuildRowText($iKind, $iValue)
    Next
    Return UBound($aChoices)
EndFunc

; Fermeture du jeu, popup de choix ouverte : le prof DOIT repondre, la reponse
; ne peut donc pas etre prise a sa place. L'echange est mis de cote pour etre
; rejoue au prochain lancement, et sa cinematique coupee SANS callback de fin —
; sinon le fast-forward de fermeture (TeacherCutscene_SkipToEnd) enchainerait le
; step d'application avec « aucun choix » et la demande serait perdue.
; A appeler AVANT TeacherCutscene_SkipToEnd.
Func RaiseHand_FreezeForShutdown()
    If Not $g_bRaiseHandChoiceOpen Then Return

    $g_iRaiseHandRestoreTalker = $g_iRaiseHandTalker
    $g_iRaiseHandRestoreRequest = $g_iRaiseHandRequest
    $g_bRaiseHandRestoreHostile = $g_bRaiseHandTalkerHostile
    $g_aRaiseHandRestoreChoices = $g_aRaiseHandChoices
    $g_bRaiseHandRestorePending = True

    TeacherCutscene_Stop()
    $g_bRaiseHandActive = False
    $g_bRaiseHandChoiceOpen = False
    $g_iRaiseHandChoiceHover = -1
    $g_iRaiseHandChosenRow = -1
    $g_iRaiseHandPhase = $RH_PHASE_IDLE
    $g_fRaiseHandPhaseMs = 0
    StudentSay_Reset()
EndFunc

; Scene active definitive apres le chargement : hors classe, les mains levees ou
; l'echange relus sont abandonnes, comme a un changement de scene (RaiseHand_Reset).
Func RaiseHand_FinalizeLoadedState()
    If Scene_IsSchool() Then Return
    RaiseHand_ClearHands()
    RaiseHand_ClearRestore()
EndFunc

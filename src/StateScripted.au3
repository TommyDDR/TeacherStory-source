#include-once

; Les trois etats de la bombe (« Bombe académique », skill 44, US #868), du plus
; loin de l'explosion au plus proche. Le skill pose « Bombe 3 », et CHAQUE
; declenchement de l'effet (timing turn_start, -1 point de vie) fait descendre
; l'eleve d'un cran ; apres « Bombe 1 » il ne reste plus rien. C'est ce chapelet,
; et lui seul, qui donne a voir le compte a rebours : le nom du nouvel etat sort
; en texte tap a chaque pose (State_NotifyStateApplied) et l'icone d'etat suit.
; La mise en scene du skill, elle, ne joue aucun Fx : c'est le repli de
; l'original pour une action sans mise en scene (SkillScore_BuildMissingAnim).
Global Const $STATE_ETAT_ID_BOMB_3 = 30
Global Const $STATE_ETAT_ID_BOMB_2 = 31
Global Const $STATE_ETAT_ID_BOMB_1 = 32

Func State_IsBombEtat($iEtatId)
    Switch Int($iEtatId)
        Case $STATE_ETAT_ID_BOMB_3, $STATE_ETAT_ID_BOMB_2, $STATE_ETAT_ID_BOMB_1
            Return True
    EndSwitch
    Return False
EndFunc

; Le cran suivant du chapelet, ou -1 quand il n'y en a plus (« Bombe 1 » : le
; tick qui vient de tomber etait le dernier).
Func State_GetNextBombEtatId($iEtatId)
    Switch Int($iEtatId)
        Case $STATE_ETAT_ID_BOMB_3
            Return $STATE_ETAT_ID_BOMB_2
        Case $STATE_ETAT_ID_BOMB_2
            Return $STATE_ETAT_ID_BOMB_1
    EndSwitch
    Return -1
EndFunc

; Le cran de bombe que porte un eleve, ou -1 s'il n'en porte aucun. Les trois
; etats etant mutuellement exclusifs, il y en a au plus un.
Func State_FindStudentBombEtatId($iStudentId)
    If State_FindActiveStateIndex($iStudentId, $STATE_ETAT_ID_BOMB_3) >= 0 Then Return $STATE_ETAT_ID_BOMB_3
    If State_FindActiveStateIndex($iStudentId, $STATE_ETAT_ID_BOMB_2) >= 0 Then Return $STATE_ETAT_ID_BOMB_2
    If State_FindActiveStateIndex($iStudentId, $STATE_ETAT_ID_BOMB_1) >= 0 Then Return $STATE_ETAT_ID_BOMB_1
    Return -1
EndFunc

; Les trois etats de la bombe sont MUTUELLEMENT EXCLUSIFS : appele par
; State_AddActiveState avant toute pose de l'un d'eux, pour qu'une bombe relancee
; sur un eleve deja mine reparte de « Bombe 3 » au lieu de cumuler deux
; chapelets, qui lui couteraient 2 points de vie par tour.
Func State_ClearOtherBombStates($iStudentId, $iEtatId)
    If Int($iEtatId) <> $STATE_ETAT_ID_BOMB_3 Then
        State_RemoveActiveState($iStudentId, $STATE_ETAT_ID_BOMB_3)
    EndIf
    If Int($iEtatId) <> $STATE_ETAT_ID_BOMB_2 Then
        State_RemoveActiveState($iStudentId, $STATE_ETAT_ID_BOMB_2)
    EndIf
    If Int($iEtatId) <> $STATE_ETAT_ID_BOMB_1 Then
        State_RemoveActiveState($iStudentId, $STATE_ETAT_ID_BOMB_1)
    EndIf
EndFunc

; Delai entre la perte de point de vie d'un tick et le changement d'etat qu'elle
; declenche : les deux ne doivent pas tomber dans la meme frame, on doit voir
; l'eleve encaisser AVANT que sa bombe ne descende d'un cran. De l'ordre de la
; montee de l'icone de perte (520 ms).
Global Const $STATE_BOMB_LOSS_TO_STATE_MS = 500

; Points retires a chaque voisin par le souffle de l'explosion (US #868). Partage
; entre le voisin servi tout de suite et ceux qui partent en file (#964).
Global Const $STATE_BOMB_BLAST_DAMAGE = 2

; Points du tick de la bombe. Tick et souffle sont des coups ordinaires sur
; l'eleve (issue #1213, Solver 4753) : sans critique ni resistance de base, mais
; ses etats y jouent (Attentif +1, Débile -1, resistance d'etat).
Global Const $STATE_BOMB_TICK_DAMAGE = 1

; Le cran suivant du chapelet, arme par le tick puis resolu par la file
; sequencee : l'etat porte tombe et le suivant prend sa place. Apres « Bombe 1 »
; il ne reste plus rien. C'est le chapelet, et non le decompte de fin de tour, qui
; porte la duree de la bombe.
;
; POURQUOI PAS LA DUREE. Un tour joue turn_end AVANT turn_start
; (Scene_ProcessTurnAdvance) : la duree d'un etat est donc consommee avant son
; tick du meme tour. Les durees par defaut des trois etats (3, 2, 1) tuent ainsi
; « Bombe 1 » juste avant son dernier tick, et l'eleve ne perdrait que 2 points
; de vie au lieu des 3 tours annonces. Les trois etats sont donc poses SANS duree
; (cf. le pave de State_AddActiveState) et c'est le chapelet qui les solde :
; trois ticks, puis plus rien.
;
; POURQUOI DIFFERE. Le changement d'etat passe par la file sequencee des skills
; ($g_aPendingSequencedAttacks) au lieu de tomber ici : la perte de point de vie
; vient d'etre appliquee, elle doit se lire avant que « Bombe 3 » ne devienne
; « Bombe 2 ». La file apporte aussi le reste gratuitement -- resolution
; immediate a la sauvegarde et a la fermeture (Skills_FlushPendingSequencedAttacks),
; purge en changement de cours (Skills_ClearPendingSequencedAttacks).
;
; L'entree n'est PAS attachee a l'etat qui l'a armee mais au seul eleve : elle
; descend d'un cran l'etat qu'il porte AU MOMENT de la resolution. C'est ce qui
; tient si une avancee portait plusieurs tours d'un coup : la boucle de
; Scene_ProcessTurnAdvance accepte un compte > 1, les ticks tomberaient alors dans
; la meme frame, avant que la file n'ait tourne, et les deux entrees se
; resolveraient ensuite dans l'ordre -- « Bombe 3 » vers « Bombe 2 », puis
; « Bombe 2 » vers « Bombe 1 ». Aucun cout de tour ne depasse 1 aujourd'hui
; (skills comme actions hors classe), c'est donc un filet, pas un cas vecu.
;
; L'eleve peut n'avoir plus aucune bombe a la resolution : le tick l'a abattu et
; tous ses etats sont tombes avec lui (State_RemoveAllStudentStates, appele par
; Student_HandleDefeat). On ne touche alors a rien, l'entree est perdue.
Func State_ResolveBombAdvance($iStudentId)
    Local $iEtatId = State_FindStudentBombEtatId($iStudentId)
    If $iEtatId < 0 Then
        Return
    EndIf

    Local $iStateIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
    Local $iSourceId = Int($g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_SOURCE_ID])

    State_RemoveActiveState($iStudentId, $iEtatId)

    Local $iNextEtatId = State_GetNextBombEtatId($iEtatId)
    If $iNextEtatId < 0 Then
        Return
    EndIf

    State_AddActiveState($iStudentId, $iNextEtatId, $iSourceId)
EndFunc

; Les 8 cases autour vivaient ici sous le nom State_GetSurroundingStudentIndices
; (US #868, « les eleves autour » de la bombe), a cote d'un second voisinage a 4
; cases pour les skills. L'US #962 n'en a plus laisse qu'un :
; State_GetNeighborStudentIndices rend desormais ces memes 8 cases, la bombe
; l'appelle comme tout le monde.

; Clone et Copiage (issue #1214) : l'etat ne fait rien par lui-meme, il porte
; seulement l'eleve copie (sa source). Le clone rejoue les attaques de sa source
; (StudentAttacks_QueueCloneReplays) ; le copieur ajoute a sa table celle du
; caractere de sa source (StudentAttacks_GetStudentWeight). Ni l'un ni l'autre ne
; change de caractere, et la source n'est jamais remplacee : un clone dont la
; source est partie ne rejoue plus rien.
Func State_ScriptClone(ByRef $tEntity, $iEtatId, $sTiming, ByRef $tContext)
    #forceref $tEntity, $iEtatId, $sTiming, $tContext
EndFunc

Func State_ScriptCopiage(ByRef $tEntity, $iEtatId, $sTiming)
    #forceref $tEntity, $iEtatId, $sTiming
EndFunc

Func State_ScriptAmoureux(ByRef $tEntity, $iEtatId, $sTiming, ByRef $tContext)
    #forceref $iEtatId, $tContext
    If $sTiming <> "turn_start" Then Return
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])

    ; Loin de son amoureux -- hors des 8 cases autour, comme dans l'original
    ; (issue #1213) --, l'eleve s'ennuie. Tout pres, il resiste aux coups : c'est
    ; le coup recu qui le lit (HitRules_ApplyTargetStates, State_IsLoverNear).
    ; L'amoureux ne change jamais : absent, il est loin (issue #1217). Et seul un
    ; eleve actif, main levee non admise, s'ennuie (St, methode 4803).
    If Not StudentAttacks_IsActive($iStudentId, False) Then Return
    If Not State_IsLoverNear($iStudentId) Then
        $tEntity[$STATE_ENTITY_BOREDOM] += 1
    EndIf
EndFunc

; Cle de propagation du souffle : rangee (premier rang vers le fond), puis
; colonne (gauche vers la droite). Les places sont TIREES AU SORT a la
; construction de la classe (Scene_BuildStudents) : sans ce tri, la file suivrait
; l'ordre des indices d'eleve, qui ne dit rien de la geometrie, et la couronne
; s'allumerait dans le desordre au lieu de balayer.
Func State_GetBlastSortKey($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return 0
    EndIf
    Return Int($g_aStudents[$iStudentId][$STUDENT_ROW]) * $CLASSROOM_LAYOUT_COLS _
            + Int($g_aStudents[$iStudentId][$STUDENT_COL])
EndFunc

; Tri par insertion : au plus 8 voisins, la simplicite prime.
Func State_SortBlastTargets(ByRef $aTargets)
    For $i = 1 To UBound($aTargets) - 1
        Local $iCur = $aTargets[$i]
        Local $iKey = State_GetBlastSortKey($iCur)
        Local $j = $i - 1
        While $j >= 0 And State_GetBlastSortKey($aTargets[$j]) > $iKey
            $aTargets[$j + 1] = $aTargets[$j]
            $j -= 1
        WEnd
        $aTargets[$j + 1] = $iCur
    Next
EndFunc

Func State_ScriptBombe(ByRef $tEntity, $sTiming, ByRef $tContext)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])

    Switch $sTiming
        Case "turn_start"
            Local $sFlags = "|defeated_by_bomb|"
            If IsArray($tContext) Then
                $sFlags = String($tContext[$STATE_CONTEXT_FLAGS]) & "|defeated_by_bomb|"
            EndIf
            Student_TakeHit($iStudentId, $STATE_BOMB_TICK_DAMAGE, 0, 0, False, False, $sFlags)
            State_RefreshStudentEntity($tEntity)
            ; La meche descend d'un cran, mais seulement une fois la perte de
            ; point de vie encaissee : « Bombe 3 » devient « Bombe 2 », puis
            ; « Bombe 1 », puis plus rien (cf. State_ResolveBombAdvance).
            Skills_EnqueueSequencedBombAdvance($iStudentId, $STATE_BOMB_LOSS_TO_STATE_MS)

        Case "on_defeat"
            If Not State_ContextHasFlag($tContext, "defeated_by_bomb") Then
                Return
            EndIf

            ; Les 8 cases autour, diagonales comprises : allee ou table vide,
            ; il n'y a personne et on ne va pas plus loin.
            Local $aNeighbors = State_GetNeighborStudentIndices($iStudentId)
            Local $aActiveNeighbors[0]
            For $i = 0 To UBound($aNeighbors) - 1
                If Not State_IsStudentActive($aNeighbors[$i]) Then
                    ContinueLoop
                EndIf
                ReDim $aActiveNeighbors[UBound($aActiveNeighbors) + 1]
                $aActiveNeighbors[UBound($aActiveNeighbors) - 1] = $aNeighbors[$i]
            Next
            If UBound($aActiveNeighbors) = 0 Then
                Return
            EndIf
            State_SortBlastTargets($aActiveNeighbors)

            ; Le souffle atteint les voisins L'UN APRES L'AUTRE,
            ; $SEQUENCED_STEP_MS d'ecart (#964) : la perte mange l'ennui
            ; avant les points de vie, huit eleves qui se redressent dans la
            ; meme frame ne se lisent pas a l'ecran.
            ;
            ; AUCUN voisin n'est servi dans la fenetre synchrone, contrairement
            ; au patron de Skills_HandleDefeatTriggersAttentiveNeighbors : on est
            ; dans la defaite du porteur, et le premier voisin tomberait donc
            ; dans la meme frame que lui. Le porteur part seul, avec son
            ; animation d'XP ; la couronne suit derriere, un eleve a la fois.
            ; D'ou l'ouverture d'un lot ET la cadence pleine donnee a TOUTES les
            ; entrees, la premiere comprise : le premier voisin attend un delai
            ; plein a partir de cette defaite.
            Skills_BeginSequencedBatch()
            For $i = 0 To UBound($aActiveNeighbors) - 1
                Skills_EnqueueSequencedBombBlast($aActiveNeighbors[$i], $STATE_BOMB_BLAST_DAMAGE)
            Next
    EndSwitch
EndFunc

Func State_ScriptTransfertVital(ByRef $tEntity, $sTiming)
    If $sTiming <> "turn_start" Then
        Return
    EndIf

    ; « Transfert vital » compte LES ELEVES ACTIFS DE SA TABLE, LUI COMPRIS --
    ; ni endormis, ni KO, ni tetanises (Solver, methode 4753 ; issue #1212). La
    ; table est la suite contigue de sieges de sa rangee, arretee par les
    ; allees (St, methode 4844).
    Local $iGain = Skills_CountActiveTableStudents(Int($tEntity[$STATE_ENTITY_ID]))
    If $iGain > 0 Then
        Scene_AdjustProfHp($iGain)
    EndIf
EndFunc

Func State_ScriptCorner(ByRef $tEntity, $iEtatId, $sTiming)
    If $sTiming <> "turn_end" Then
        Return
    EndIf

    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    Local $iStateIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
    If $iStateIndex < 0 Then
        Return
    EndIf

    ; Fin de la punition (Solver, methode 4753 ; issue #1212) : l'eleve perd
    ; tout son ennui et revient Inoffensif.
    If Int($g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_REMAINING]) = 1 Then
        Student_ApplyBoredomDelta($iStudentId, -Int($g_aStudents[$iStudentId][$STUDENT_BOREDOM]))
        State_RefreshStudentEntity($tEntity)
        State_AddActiveState($iStudentId, 17)
    EndIf
EndFunc

Func State_ScriptReflection(ByRef $tEntity, $iEtatId, $sTiming)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    Switch $sTiming
        Case "turn_start"
            ; L'ennui ne baisse que chez un eleve actif (Solver, methode 4753 ;
            ; issue #1212) ; « Tres attentif » vient a la fin quoi qu'il arrive.
            If StudentAttacks_IsActive($iStudentId, True) Then
                Student_ApplyBoredomDelta($iStudentId, -1)
                State_RefreshStudentEntity($tEntity)
            EndIf

        Case "turn_end"
            Local $iStateIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
            If $iStateIndex < 0 Then
                Return
            EndIf
            If Int($g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_REMAINING]) = 1 Then
                State_AddActiveState($iStudentId, 23)
            EndIf
    EndSwitch
EndFunc

Func State_ApplyScriptedState(ByRef $tEntity, $iEtatId, $sLogicKey, $sTiming, ByRef $tContext)
    Switch StringLower($sLogicKey)
        Case "clone"
            State_ScriptClone($tEntity, $iEtatId, $sTiming, $tContext)
        Case "copiage"
            State_ScriptCopiage($tEntity, $iEtatId, $sTiming)
        Case "amoureux"
            State_ScriptAmoureux($tEntity, $iEtatId, $sTiming, $tContext)
        Case "bombe"
            State_ScriptBombe($tEntity, $sTiming, $tContext)
        Case "transfert_vital"
            State_ScriptTransfertVital($tEntity, $sTiming)
        Case "corner"
            State_ScriptCorner($tEntity, $iEtatId, $sTiming)
        Case "reflection"
            State_ScriptReflection($tEntity, $iEtatId, $sTiming)
    EndSwitch
EndFunc

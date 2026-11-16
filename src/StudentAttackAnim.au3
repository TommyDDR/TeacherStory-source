#include-once

; Mises en scene des attaques d'eleves (US #1006, fidelite a l'original #1136).
;
; Chaque attaque joue une PARTITION : la transcription du cm.create de
; doStudentAction (docs/client/src/Manager.hx:7594), deroulee par le moteur des
; partitions de James (SkillScore.au3). Les partitions vivent dans
; StudentAttackScoreBook.au3. Les degats ne tombent qu'au pas $SKS_RESOLVE : c'est
; ce qui permet a l'avion en papier de blesser le prof QUAND IL LE TOUCHE.
;
; CE MODULE NE JOUE RIEN LUI-MEME. Il tient :
;   - le registre id d'attaque -> constructeur de partition ;
;   - l'annonce commune (l. 8148) : le nom de l'attaque (la popup, posee par
;     StudentAttacks_ApplyAttack) et studentAttack a 50 % ;
;   - la fin commune (l. 8154), ajoutee a toute partition : 1000 ms, puis la pose
;     et le regard de l'eleve rendus ;
;   - James tenu en mini-cinematique quand la partition le fait changer de pose ou
;     se tourner (Teacher_Update le remettrait sinon a ecrire au tableau) ;
;   - le verrou de phase et les chemins d'abandon, qui soldent les effets.
;
; AJOUTER UNE MISE EN SCENE = une ligne dans StudentAttackAnim_RegisterAll(), plus
; la fonction qui construit sa partition. tests\test_student_attack_registry.au3
; verifie que tout nom enregistre existe -- Call() sur un nom inexistant rend ""
; avec @error = 0xDEAD sans rien lever, et Au3Check ne voit qu'une chaine.
;
; Une attaque sans entree au registre joue la partition PAR DEFAUT de l'original
; (l. 8139) : aucune ne peut se retrouver sans mise en scene, ni sans effets.
;
; ORDONNANCEMENT : tant qu'une partition tourne, StudentAttacks_HasPendingAnimations
; retient la phase des eleves. Le tour suivant ne peut donc pas partir par-dessus,
; et la main de skills du tour d'apres n'est pas tiree (regle de l'issue #448).

;--- Reglages ---------------------------------------------------------------

; Annonce commune : « SBANK.studentAttack().play(0.5) ».
Global Const $SATK_ANNOUNCE_VOLUME = 0.5

; Fin commune : « 1000; s.updatePose(); s.lookAt(0,0); ».
Global Const $SATK_END_HOLD_MS = 1000

; Garde-fou de la mini-cinematique qui tient James : la plus longue partition
; dure moins de dix secondes.
Global Const $SATK_TEACHER_HOLD_TIMEOUT_MS = 20000

;--- Etat -------------------------------------------------------------------

; Contexte de l'attaque en cours. $g_sStudentAttackAnimLogicKey est la cle logique
; a rejouer au pas $SKS_RESOLVE : elle aiguille vers le gestionnaire scripte de
; l'attaque, ou vers les effets simples.
Global $g_bStudentAttackAnimPlaying = False
Global $g_iStudentAttackAnimStudent = -1
Global $g_iStudentAttackAnimIndex = -1
Global $g_sStudentAttackAnimLogicKey = ""
Global $g_bStudentAttackAnimResolved = False

; Victime d'une attaque a cible 'other', tiree A L'ARMEMENT et non au pas
; $SKS_RESOLVE (#1049) : la partition doit savoir OU poser son effet avant que
; l'etat ne tombe, et l'etat doit tomber sur l'eleve qu'on a vu vise. -1 = cible
; d'un autre type, ou aucun autre eleve actif.
Global $g_iStudentAttackAnimVictim = -1

; James tenu par la partition : vue et miroir a lui rendre a la fin.
Global $g_bStudentAttackTeacherHeld = False
Global $g_bStudentAttackTeacherWasBack = False
Global $g_bStudentAttackTeacherWasFlipped = False

; Registre : id d'attaque -> nom de la fonction qui construit sa partition,
; debrayage de la reaction commune aux degats de James (US #1023), et de la figure
; que le jeu joue a la pose de l'etat (endormi, enerve).
Global Enum $SATKREG_ID = 0, $SATKREG_BUILDER, $SATKREG_OWN_HIT_FX, $SATKREG_OWN_STATE_FX, $SATKREG_COLS
Global $g_aStudentAttackAnimRegistry[0][$SATKREG_COLS]
Global $g_bStudentAttackAnimRegistered = False

;--- Registre ---------------------------------------------------------------

; Enregistrement paresseux, au premier usage : pas de point d'init a ne pas
; oublier au demarrage (meme choix que SkillAnim_EnsureRegistered, #978).
Func StudentAttackAnim_EnsureRegistered()
    If $g_bStudentAttackAnimRegistered Then Return
    $g_bStudentAttackAnimRegistered = True
    StudentAttackAnim_RegisterAll()
EndFunc

; $bOwnHitFx = cette attaque met l'impact sur James en scene ELLE-MEME ; la
; reaction commune aux degats (US #1023 : particules roses et contour en fondu)
; ne doit donc pas s'y ajouter -- le « teacher.cd.set("hitSkip", 30) » de
; l'eclair.
;
; $bOwnStateFx = la partition joue elle-meme la figure de l'etat qu'elle pose (la
; pose de l'etat Angry de l'original, les « z » de l'endormi) : la figure que le
; jeu joue a la pose de l'etat (State_NotifyStateApplied) ne s'y ajoute pas.
Func StudentAttackAnim_Register($iAttackId, $sBuilder, $bOwnHitFx = False, $bOwnStateFx = False)
    Local $iRow = UBound($g_aStudentAttackAnimRegistry)
    ReDim $g_aStudentAttackAnimRegistry[$iRow + 1][$SATKREG_COLS]
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_ID] = Int($iAttackId)
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_BUILDER] = $sBuilder
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_HIT_FX] = $bOwnHitFx
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_STATE_FX] = $bOwnStateFx
EndFunc

; LES MISES EN SCENE DEDIEES SE DECLARENT ICI, une ligne chacune. Les ids sont
; ceux de la table `student_attacks` (cf. Save_EnsureStudentAttacks), les lignes
; de Manager.hx celles du case de doStudentAction.
Func StudentAttackAnim_RegisterAll()
    ; --- Voix et bruits (Atk_N_*) ------------------------------------------
    StudentAttackAnim_Register(14, "StudentAttackScore_BuildWhisper")        ; Chuchotement, l. 7603
    StudentAttackAnim_Register(71, "StudentAttackScore_BuildSnigger")        ; Rire sardonique, l. 7614
    StudentAttackAnim_Register(11, "StudentAttackScore_BuildHorribleNoise")  ; Bruit strident, l. 7624
    StudentAttackAnim_Register(75, "StudentAttackScore_BuildPhoneRing")      ; Sonnerie de la mort, l. 7651
    StudentAttackAnim_Register(58, "StudentAttackScore_BuildFirecracker")    ; Petard super mammouth, l. 7690
    StudentAttackAnim_Register(5, "StudentAttackScore_BuildYawn")            ; Baillement, l. 7734
    StudentAttackAnim_Register(36, "StudentAttackScore_BuildHum")            ; Fredonne, l. 7746
    StudentAttackAnim_Register(54, "StudentAttackScore_BuildCry")            ; Ouin !, l. 7757

    ; --- Projectiles (Atk_Ph_*) --------------------------------------------
    StudentAttackAnim_Register(10, "StudentAttackScore_BuildPaperPellet")    ; Boulette en papier, l. 7771
    StudentAttackAnim_Register(30, "StudentAttackScore_BuildRubberBand")     ; Elastique meurtrier, l. 7788
    StudentAttackAnim_Register(3, "StudentAttackScore_BuildPaperPlane")      ; Avion en papier, l. 7809
    StudentAttackAnim_Register(57, "StudentAttackScore_BuildCobblestone")    ; Pave de la Sorbonne, l. 7843
    StudentAttackAnim_Register(65, "StudentAttackScore_BuildThumbtacks")     ; Punaises, l. 7867
    ; L'eclair met lui-meme James en scene (TA_Shock) : pas de reaction commune.
    StudentAttackAnim_Register(28, "StudentAttackScore_BuildLightning", True) ; Eclair, l. 7890
    StudentAttackAnim_Register(62, "StudentAttackScore_BuildSpit")           ; Postillons, l. 7914
    StudentAttackAnim_Register(43, "StudentAttackScore_BuildSlingshot")      ; Lance-pierre, l. 7945

    ; --- Attaques psychologiques (Atk_Ps_*) --------------------------------
    StudentAttackAnim_Register(70, "StudentAttackScore_BuildStare")          ; Regard obsedant, l. 7968
    StudentAttackAnim_Register(40, "StudentAttackScore_BuildInsult")         ; Insulte, l. 7988
    StudentAttackAnim_Register(38, "StudentAttackScore_BuildGrimace")        ; Grimace, l. 8008
    StudentAttackAnim_Register(52, "StudentAttackScore_BuildBadSmell")       ; Odeur deplaisante, l. 8019

    ; --- Attaques a etat ---------------------------------------------------
    StudentAttackAnim_Register(37, "StudentAttackScore_BuildLaughingGas")    ; Gaz hilarant, l. 8036
    StudentAttackAnim_Register(47, "StudentAttackScore_BuildFaint")          ; Malaise vagal, l. 8057
    ; « Ennui » porte DEUX lignes dans student_attacks (33 : +1 point d'ennui,
    ; 34 : +2). Deux ids, une seule partition.
    StudentAttackAnim_Register(33, "StudentAttackScore_BuildBoredom")        ; Ennui, l. 8075
    StudentAttackAnim_Register(34, "StudentAttackScore_BuildBoredom")
    StudentAttackAnim_Register(25, "StudentAttackScore_BuildDemotivation")   ; Demotivation, l. 8095
    StudentAttackAnim_Register(13, "StudentAttackScore_BuildInvisibility")   ; Cape d'invisibilite, l. 8113
    ; Les deux jouent la figure de leur etat : celle du jeu ne s'y ajoute pas.
    StudentAttackAnim_Register(31, "StudentAttackScore_BuildAsleep", False, True) ; Endormi, l. 8121
    StudentAttackAnim_Register(32, "StudentAttackScore_BuildAngry", False, True)  ; Enerve, l. 5526
    StudentAttackAnim_Register(46, "StudentAttackScore_BuildChewing")        ; Machouillage, l. 4996
    ; Add_Lol (l. 8137) : pas de branche « start », seule l'annonce.
    StudentAttackAnim_Register(50, "StudentAttackScore_BuildNone")           ; Mort de rire

    ; --- Propres au jeu ----------------------------------------------------
    StudentAttackAnim_Register(67, "StudentAttackScore_BuildChairScrape")    ; Raclement de chaise
EndFunc

; Ligne du registre de cette attaque, -1 si elle n'en a pas.
Func StudentAttackAnim_FindRegistryIndex($iAttackId)
    StudentAttackAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aStudentAttackAnimRegistry) - 1
        If Int($g_aStudentAttackAnimRegistry[$i][$SATKREG_ID]) = Int($iAttackId) Then Return $i
    Next
    Return -1
EndFunc

; Nom de la fonction qui construit la partition de cette attaque, "" si aucune.
Func StudentAttackAnim_FindBuilder($iAttackId)
    Local $iRow = StudentAttackAnim_FindRegistryIndex($iAttackId)
    If $iRow < 0 Then Return ""
    Return $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_BUILDER]
EndFunc

; Cette attaque met-elle l'impact sur James en scene elle-meme ? Seules celles qui
; le declarent au registre sont privees de la reaction commune (US #1023).
Func StudentAttackAnim_HasOwnHitFx($iAttackId)
    Local $iRow = StudentAttackAnim_FindRegistryIndex($iAttackId)
    If $iRow < 0 Then Return False
    Return ($g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_HIT_FX] = True)
EndFunc

; La MISE EN SCENE EN COURS debraye-t-elle la reaction commune aux degats ?
;
; Les degats d'une attaque tombent depuis sa propre partition (pas $SKS_RESOLVE) :
; quand James les encaisse, l'index de l'attaque jouee se lit encore ici. C'est LUI
; et non StudentAttackAnim_IsActive qui porte le test : le filet de solde de
; StudentAttackAnim_Stop applique les effets APRES avoir arrete la partition, et
; une attaque abandonnee en route recevrait sinon la reaction qu'elle debraye.
; Hors mise en scene -- degats d'un chemin scripte, d'une cinematique -- l'index
; vaut -1 et la reaction commune joue.
Func StudentAttackAnim_SuppressesTeacherHitFx()
    If $g_iStudentAttackAnimIndex < 0 Or $g_iStudentAttackAnimIndex >= UBound($g_aStudentAttacks) Then Return False

    Return StudentAttackAnim_HasOwnHitFx(Int($g_aStudentAttacks[$g_iStudentAttackAnimIndex][$STUDENT_ATTACK_DEF_ID]))
EndFunc

; La partition en cours joue-t-elle elle-meme la figure de l'etat que cet eleve
; recoit ? Vrai pendant le solde d'une attaque declaree $bOwnStateFx, sur son
; lanceur -- cible 'self' de « Endormi » et « Enerve ».
Func StudentAttackAnim_StagesStateFx($iStudent)
    If Not $g_bStudentAttackAnimPlaying Then Return False
    If Int($iStudent) <> $g_iStudentAttackAnimStudent Then Return False
    If $g_iStudentAttackAnimIndex < 0 Or $g_iStudentAttackAnimIndex >= UBound($g_aStudentAttacks) Then Return False
    Local $iRow = StudentAttackAnim_FindRegistryIndex(Int($g_aStudentAttacks[$g_iStudentAttackAnimIndex][$STUDENT_ATTACK_DEF_ID]))
    If $iRow < 0 Then Return False
    Return ($g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_STATE_FX] = True)
EndFunc

;--- Construction de la partition -------------------------------------------

; La partition de l'attaque, fin commune comprise. Le constructeur rend la branche
; « start », $SKS_RESOLVE et la branche « else » ; on y coupe tout ce qui suit un
; $SKS_END, on garantit un $SKS_RESOLVE, puis on ajoute la fin commune (l. 8154) :
; « 1000; s.updatePose(); s.lookAt(0,0); ».
Func StudentAttackAnim_BuildSteps($iStudent, $iAttackIndex, $iAttackId)
    Local $sBuilder = StudentAttackAnim_FindBuilder($iAttackId)
    If $sBuilder = "" Then $sBuilder = "StudentAttackScore_BuildDefault"

    Local $aBody = Call($sBuilder, $iStudent, $iAttackIndex)
    ; Un constructeur introuvable ou muet ne doit pas avaler l'attaque : on
    ; retombe sur la partition par defaut plutot que de ne rien jouer.
    If @error Or Not IsArray($aBody) Then $aBody = StudentAttackScore_BuildDefault($iStudent, $iAttackIndex)

    Local $iBody = 0
    Local $bResolve = False
    While $iBody < UBound($aBody)
        Local $iKind = Int($aBody[$iBody][$SAT_KIND])
        If $iKind = $SKS_END Then ExitLoop
        If $iKind = $SKS_RESOLVE Then $bResolve = True
        $iBody += 1
    WEnd

    Local $iRows = $iBody + 2 + ($bResolve ? 0 : 1)
    Local $aSteps[$iRows][$SAT_COLS]
    Local $iRow = 0
    For $i = 0 To $iBody - 1
        For $c = 0 To $SAT_COLS - 1
            $aSteps[$iRow][$c] = $aBody[$i][$c]
        Next
        $iRow += 1
    Next
    If Not $bResolve Then
        StudentAttackAnim_SetStep($aSteps, $iRow, $SKS_RESOLVE)
        $iRow += 1
    EndIf
    StudentAttackAnim_SetStep($aSteps, $iRow, $SKS_WAIT, $SATK_END_HOLD_MS, 0, 0, 0, 0, 1)
    StudentAttackAnim_SetStep($aSteps, $iRow + 1, $SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER)
    Return $aSteps
EndFunc

; Ecrit une ligne de pas, toutes ses colonnes.
Func StudentAttackAnim_SetStep(ByRef $aSteps, $iRow, $iKind, $v1 = 0, $v2 = 0, $v3 = 0, $v4 = 0, $v5 = 0, $iSync = 0)
    $aSteps[$iRow][$SAT_KIND] = $iKind
    $aSteps[$iRow][$SAT_A1] = $v1
    $aSteps[$iRow][$SAT_A2] = $v2
    $aSteps[$iRow][$SAT_A3] = $v3
    $aSteps[$iRow][$SAT_A4] = $v4
    $aSteps[$iRow][$SAT_A5] = $v5
    $aSteps[$iRow][$SAT_SYNC] = $iSync
EndFunc

; Vrai si la partition change la pose de James ou le fait se tourner : il doit
; alors etre tenu, sans quoi Teacher_Update le remet a sa pose de repos a la frame
; suivante. Un saut, une teinte ou un effet pose sur lui n'en demandent pas.
Func StudentAttackAnim_NeedsTeacherHold(ByRef $aSteps)
    For $i = 0 To UBound($aSteps) - 1
        Local $iKind = Int($aSteps[$i][$SAT_KIND])
        If $iKind = $SKS_POSE Or $iKind = $SKS_FACE Then Return True
    Next
    Return False
EndFunc

;--- Cycle de vie -----------------------------------------------------------

Func StudentAttackAnim_IsActive()
    Return $g_bStudentAttackAnimPlaying
EndFunc

; Arme la mise en scene de $iAttackIndex pour $iStudent. La cle logique est
; retenue telle quelle : c'est le pas $SKS_RESOLVE qui la rejouera.
;
; Une partition deja en cours est SOLDEE avant (ses effets appliques) plutot
; qu'abandonnee : une attaque ne doit jamais disparaitre sans avoir eu lieu. En
; pratique le verrou de StudentAttacks_HasPendingAnimations rend le cas
; impossible -- c'est une ceinture, pas un chemin nominal.
Func StudentAttackAnim_Start($iStudent, $iAttackIndex, $sLogicKey)
    If StudentAttackAnim_IsActive() Then StudentAttackAnim_SkipToEnd()

    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        StudentAttacks_ResolveEffects($iStudent, $iAttackIndex, $sLogicKey)
        Return
    EndIf

    $g_iStudentAttackAnimStudent = Int($iStudent)
    $g_iStudentAttackAnimIndex = Int($iAttackIndex)
    $g_sStudentAttackAnimLogicKey = $sLogicKey
    $g_bStudentAttackAnimResolved = False

    Local $iAttackId = -1
    Local $sTarget = ""
    $g_iStudentAttackAnimVictim = -1
    If $iAttackIndex >= 0 And $iAttackIndex < UBound($g_aStudentAttacks) Then
        $iAttackId = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ID])
        ; Cible 'other' : la victime est tiree ICI, une fois pour toutes (#1049).
        ; Tiree au pas $SKS_RESOLVE comme les autres cibles, elle tomberait apres
        ; l'effet qui la designe -- « Punaises » faisait pleuvoir sur le lanceur.
        $sTarget = String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_TARGET])
        If StringLower(StringStripWS($sTarget, 3)) = "other" Then
            $g_iStudentAttackAnimVictim = StudentAttacks_PickRandomOther($g_iStudentAttackAnimStudent)
        EndIf
    EndIf

    ; Les eleves que l'attaque touchera (« for(s in affected) ») : resolus avec la
    ; victime tiree ci-dessus, comme au pas $SKS_RESOLVE.
    Local $aAffected[0]
    Local $bTargetTeacher = False
    If $sTarget <> "" Then
        StudentAttacks_ResolveTargets($g_iStudentAttackAnimStudent, $sTarget, $aAffected, $bTargetTeacher, _
                $g_iStudentAttackAnimVictim)
    EndIf

    ; L'ANNONCE COMMUNE (l. 8148) : la popup du nom est deja posee par
    ; StudentAttacks_ApplyAttack, le cri part ici, pour toute attaque.
    Sound_PlaySfxEx($SATK_SFX_STUDENT_ATTACK, $SATK_ANNOUNCE_VOLUME)

    Local $aSteps = StudentAttackAnim_BuildSteps($g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex, $iAttackId)
    $g_bStudentAttackAnimPlaying = True
    If StudentAttackAnim_NeedsTeacherHold($aSteps) Then StudentAttackAnim_HoldTeacher()
    SkillScore_StartStudentAttack($aSteps, $g_iStudentAttackAnimStudent, $g_iStudentAttackAnimVictim, $aAffected)
EndFunc

; Range tout ce que la partition a pose et rend la main. Les effets non encore
; appliques le sont ici : c'est le filet qui garantit qu'AUCUNE attaque ne passe
; sans consequence, quelle que soit la partition ou la facon dont elle se termine.
Func StudentAttackAnim_Stop()
    If Not $g_bStudentAttackAnimResolved And $g_iStudentAttackAnimIndex >= 0 Then
        StudentAttackAnim_Resolve()
    EndIf

    ; Poses, regards, sauts, contours, musique attenuee, saut et teinte de James.
    SkillScore_StopStudentAttack()
    ; Avion en papier en vol : il a son horloge propre. Sur un chemin d'abandon il
    ; resterait fige en plein vol au-dessus de la classe.
    StudentPaperPlane_Reset()
    StudentAttackAnim_ReleaseTeacher()

    $g_bStudentAttackAnimPlaying = False
    $g_iStudentAttackAnimStudent = -1
    $g_iStudentAttackAnimIndex = -1
    $g_iStudentAttackAnimVictim = -1
    $g_sStudentAttackAnimLogicKey = ""
    $g_bStudentAttackAnimResolved = False
EndFunc

; Fermeture du jeu et changement de scene : la partition n'a plus de spectateur,
; ses effets sont appliques sur-le-champ. Meme role que TeacherCutscene_SkipToEnd
; pour les cinematiques de James.
Func StudentAttackAnim_SkipToEnd()
    ; Sons differes de la partition (issue #1132) : annules sur les chemins
    ; d'ABANDON seulement. Une partition qui finit normalement laisse partir ceux
    ; qu'elle a programmes juste avant sa fin, comme l'original -- son
    ; « 300>>SBANK.x() » ne depend pas de la fin de l'animation.
    Sound_CancelPendingSfx($SOUND_OWNER_STUDENT_ATTACK)
    If Not StudentAttackAnim_IsActive() Then Return
    StudentAttackAnim_Stop()
EndFunc

; Sortie de classe (issue #577 pour la popup, meme raison ici) : l'horloge de la
; partition n'avance qu'en classe, elle gelerait et la mise en scene ressurgirait
; au retour. Les effets sont donc soldes avant de partir.
Func StudentAttackAnim_Reset()
    StudentAttackAnim_SkipToEnd()
EndFunc

; Nouveau cours : la classe qui s'en va emporte sa riposte.
Func StudentAttackAnim_ResetForNewCourse()
    StudentAttackAnim_SkipToEnd()
EndFunc

; Par frame : la partition est deroulee par SkillScore_Update ; on range des
; qu'elle est finie, sauts et contours compris.
Func StudentAttackAnim_Update()
    If Not $g_bStudentAttackAnimPlaying Then Return
    If SkillScore_IsStudentAttackRunning() Then Return
    StudentAttackAnim_Stop()
EndFunc

; Application des degats, de l'ennui et des etats. Idempotente : le drapeau
; empeche un second passage si une partition posait deux fois le verbe.
Func StudentAttackAnim_Resolve()
    If $g_bStudentAttackAnimResolved Then Return
    $g_bStudentAttackAnimResolved = True
    StudentAttacks_ResolveEffects($g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex, _
            $g_sStudentAttackAnimLogicKey, $g_iStudentAttackAnimVictim)
EndFunc

;--- James tenu par la partition --------------------------------------------

; James est tenu par une MINI-CINEMATIQUE qui attend la fin de la partition :
; TeacherCutscene est le seul a suspendre Teacher_Update, qui le remettrait sinon
; a ecrire au tableau a la frame suivante. Les poses et les directions, elles,
; sont posees par la partition (SkillScore_SetPose, SkillScore_Face).
Func StudentAttackAnim_HoldTeacher()
    If TeacherCutscene_IsActive() Then Return
    $g_bStudentAttackTeacherWasBack = ($g_tScene[$SCENE_PROF_FACING_BACK] ? True : False)
    $g_bStudentAttackTeacherWasFlipped = ($g_tScene[$SCENE_PROF_FLIP_X] ? True : False)
    Local $aSteps[2][$TCS_COLS]
    SkillAnim_SetStep($aSteps, 0, $TCS_WAIT_CALL, "StudentAttackAnim_IsTeacherReleased", $SATK_TEACHER_HOLD_TIMEOUT_MS)
    SkillAnim_SetStep($aSteps, 1, $TCS_END)
    TeacherCutscene_Start($aSteps)
    $g_bStudentAttackTeacherHeld = True
EndFunc

; Step WAIT_CALL de la mini-cinematique.
Func StudentAttackAnim_IsTeacherReleased()
    Return Not $g_bStudentAttackAnimPlaying
EndFunc

; James reprend sa vue d'avant la partition ; Teacher_Update lui rend sa pose de
; repos des la frame suivante.
Func StudentAttackAnim_ReleaseTeacher()
    If Not $g_bStudentAttackTeacherHeld Then Return
    $g_bStudentAttackTeacherHeld = False
    If TeacherCutscene_IsActive() Then TeacherCutscene_Stop()
    $g_tScene[$SCENE_PROF_FACING_BACK] = $g_bStudentAttackTeacherWasBack
    $g_tScene[$SCENE_PROF_FLIP_X] = $g_bStudentAttackTeacherWasFlipped
EndFunc

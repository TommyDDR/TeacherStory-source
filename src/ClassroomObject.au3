#include-once

; ============================================================================
; « Passe un truc » : objet lance en classe (US #745)
; ----------------------------------------------------------------------------
; Attaque d'eleve 56 (logic_key "attack_pass_object") : le lanceur dit « Oops! »
; et envoie un objet en parabole vers un eleve tire au hasard PARMI CEUX QUI
; BORDENT UN COULOIR (un eleve entoure de deux tables collees ne peut pas etre
; choisi). L'objet atterrit dans le couloir, colle a la table de sa cible, y
; reste fige sur la derniere frame de son animation et emet des particules.
;
; Un seul objet est lance par cours : une fois le lancer joue, aucune autre
; attaque « Passe un truc » ne spawn quoi que ce soit, que l'objet ait ete
; ramasse ou non.
;
; Au tour de James, deux issues :
;   - le joueur CLIQUE l'objet : cela consomme son action du tour. Un objet de
;     collection est tire (rarete ponderee, cf. CollectionItems_RollRewardItemId),
;     James marche jusqu'a l'objet, joue RAMASSE puis POCKET, annonce l'objet et
;     le deblocage est persiste.
;   - le joueur joue AUTRE CHOSE : a l'avancee du tour, si l'eleve vise est
;     toujours disponible et a sa place, il ramasse l'objet (il disparait, les
;     particules cessent). Sinon l'objet reste au sol jusqu'a la fin du cours.
;
; Z-order : au sol, l'objet entre dans le tri de profondeur de la classe comme
; un acteur (indice -6, cf. Render_DrawDepthSortedClassroom). En vol il est
; dessine au-dessus de la scene, sans tri (l'US ne le demande pas).
; ============================================================================

;--- Etats -------------------------------------------------------------------

; Etats (table `etats`) qui empechent l'eleve vise de ramasser l'objet.
; Le KO est declare dans main.au3 ($STUDENT_ETAT_ID_KO) : il sert aussi au rendu.
Global Const $CLASS_OBJECT_STATE_ID_ASLEEP = 0   ; Endormi

Global Enum _
        $CLASS_OBJECT_STATE_NONE = 0, _
        $CLASS_OBJECT_STATE_FLYING, _
        $CLASS_OBJECT_STATE_GROUND

Global $g_iClassObjectState = $CLASS_OBJECT_STATE_NONE
; L'ACTION « Passe un truc » ne se joue qu'une fois par cours : une fois tiree,
; elle sort du pool d'attaques eligibles (cf. StudentAttacks_GetEligibleAttackIndexes),
; qu'elle ait produit un objet ou non.
Global $g_bClassObjectAttackUsedThisCourse = False
; Couleur de la feuille pour l'objet courant (indice dans $g_aClassObjectTintColors).
Global $g_iClassObjectColorIndex = 0

; Lanceur et cible pendant la mise en scene du lancer : ils portent une
; expression forcee (surprise) jusqu'a la fin de l'eventail de traits, apres quoi
; ils reprennent bouche / yeux / bras par defaut. -1 = plus rien a rendre.
Global $g_iClassObjectExprThrower = -1
Global $g_iClassObjectExprTarget = -1

; Eleve vise par le lancer (celui qui peut le ramasser en fin de tour) et la
; place qu'il occupait alors : s'il a bouge entre-temps, il ne ramasse rien.
Global $g_iClassObjectTargetStudent = -1
Global $g_iClassObjectTargetRow = -1
Global $g_iClassObjectTargetCol = -1
; Colonne ou l'objet a atterri (place de James pour le ramassage). Elle est
; libre dans la rangee de la cible, mais pas forcement sur toute la hauteur de
; la salle : ce n'est donc pas une allee praticable de bout en bout.
Global $g_iClassObjectObjectCol = -1

; Vol : depart / arrivee en coordonnees MONDE (coin haut-gauche du sprite).
Global $g_iClassObjectStartX = 0
Global $g_iClassObjectStartY = 0
Global $g_iClassObjectEndX = 0
Global $g_iClassObjectEndY = 0
Global $g_fClassObjectFlightMs = 0

; Position courante (monde) + animation.
Global $g_iClassObjectWorldX = 0
Global $g_iClassObjectWorldY = 0
; Cle de tri en profondeur de l'objet au sol (cf. ClassroomObject_GetDepthY).
Global $g_iClassObjectDepthY = 0
Global $g_iClassObjectFrame = 0
Global $g_fClassObjectFrameMs = 0

; Emission des particules au sol.
Global $g_hClassObjectParticleTimer = 0

; Survol / ramassage par James.
Global $g_bClassObjectHovered = False
Global $g_bClassObjectPickupActive = False
Global $g_iClassObjectPickupItemId = -1
; Clignotement du glow de confirmation (0 = aucun en cours).
Global $g_hClassObjectPickupBlinkTimer = 0

; Glow bleu de survol, construit a la demande sur la derniere frame de la
; feuille (la seule affichee au sol) puis mis en cache. Le retour visuel du
; ramassage, lui, est porte par James (halo clignotant).
Global $g_hClassObjectHoverGlow = 0

;--- API : cycle de vie ------------------------------------------------------

; Solde l'objet et son etat visuel (changement de scene : les minuteurs ne
; tournent qu'en classe). Ne touche pas au drapeau « deja lance ce cours ».
Func ClassroomObject_Reset()
    $g_iClassObjectState = $CLASS_OBJECT_STATE_NONE
    $g_iClassObjectTargetStudent = -1
    $g_iClassObjectTargetRow = -1
    $g_iClassObjectTargetCol = -1
    $g_iClassObjectObjectCol = -1
    $g_fClassObjectFlightMs = 0
    $g_iClassObjectFrame = 0
    $g_fClassObjectFrameMs = 0
    $g_hClassObjectParticleTimer = 0
    $g_bClassObjectHovered = False
    $g_bClassObjectPickupActive = False
    $g_iClassObjectPickupItemId = -1
    ClassroomObject_StopPickupBlink()
EndFunc

; Nouveau cours : plus d'objet au sol et le lancer redevient possible.
Func ClassroomObject_ResetForNewCourse()
    ClassroomObject_Reset()
    $g_bClassObjectAttackUsedThisCourse = False
    ; Le bilan de fin de cours ne doit pas reafficher l'objet du cours precedent.
    MissionEnd_ResetConfiscatedItem()
EndFunc

Func ClassroomObject_IsActive()
    Return ($g_iClassObjectState <> $CLASS_OBJECT_STATE_NONE)
EndFunc

Func ClassroomObject_IsOnGround()
    Return ($g_iClassObjectState = $CLASS_OBJECT_STATE_GROUND)
EndFunc

Func ClassroomObject_IsFlying()
    Return ($g_iClassObjectState = $CLASS_OBJECT_STATE_FLYING)
EndFunc

;--- API : lancer ------------------------------------------------------------

; Vrai quand l'action « Passe un truc » a deja ete jouee dans ce cours : elle
; sort alors du pool d'attaques des eleves.
Func ClassroomObject_IsAttackUsedThisCourse()
    Return $g_bClassObjectAttackUsedThisCourse
EndFunc

; Point d'entree de l'attaque « Passe un truc ». L'action est consommee pour le
; cours des qu'elle est tiree, meme si le lancer ne peut pas etre mis en scene
; (aucune cible bordant un couloir, objet deja au sol) : elle ne sera pas
; retentee. Retourne False dans ce cas.
Func ClassroomObject_TryThrow($iAttacker)
    If Not Scene_IsSchool() Then Return False

    $g_bClassObjectAttackUsedThisCourse = True
    If ClassroomObject_IsActive() Then Return False
    If $iAttacker < 0 Or $iAttacker >= UBound($g_aStudents) Then Return False

    Local $iTarget = ClassroomObject_PickTargetStudent($iAttacker)
    If $iTarget < 0 Then Return False

    Local $iTargetRow = Int($g_aStudents[$iTarget][$STUDENT_ROW])
    Local $iTargetCol = Int($g_aStudents[$iTarget][$STUDENT_COL])
    Local $iSide = ClassroomObject_GetFreeAisleSide($iTarget)
    Local $iLandX = 0
    Local $iLandY = 0
    Local $iLandDepthY = 0
    If Not ClassroomObject_ResolveLandingSpot($iTargetRow, $iTargetCol, $iSide, $iLandX, $iLandY, $iLandDepthY) Then Return False

    $g_iClassObjectTargetStudent = $iTarget
    $g_iClassObjectTargetRow = $iTargetRow
    $g_iClassObjectTargetCol = $iTargetCol
    $g_iClassObjectObjectCol = $iTargetCol + $iSide
    $g_iClassObjectStartX = Int($g_aStudents[$iAttacker][$STUDENT_WORLD_X]) + $CLASS_OBJECT_THROW_OFFSET_X
    $g_iClassObjectStartY = Int($g_aStudents[$iAttacker][$STUDENT_WORLD_Y]) + $CLASS_OBJECT_THROW_OFFSET_Y
    $g_iClassObjectEndX = $iLandX
    $g_iClassObjectEndY = $iLandY
    $g_iClassObjectDepthY = $iLandDepthY
    $g_iClassObjectWorldX = $g_iClassObjectStartX
    $g_iClassObjectWorldY = $g_iClassObjectStartY
    $g_fClassObjectFlightMs = 0
    $g_iClassObjectFrame = 0
    $g_fClassObjectFrameMs = 0
    $g_iClassObjectState = $CLASS_OBJECT_STATE_FLYING
    ; Couleur du sprite tiree a la creation de l'objet.
    $g_iClassObjectColorIndex = Random(0, UBound($g_aClassObjectTintColors) - 1, 1)

    ; Le lanceur se fige dans une mine surprise, bras croises, jusqu'a la fin de
    ; l'eventail de traits declenche a l'atterrissage.
    $g_iClassObjectExprThrower = $iAttacker
    Student_SetExpression($iAttacker, $STUDENT_MOUTH_OH, $STUDENT_EYES_ETONNE, $STUDENT_ARMS_CROSSED)

    ; Onomatopee du lanceur, en texte "tap" au-dessus de sa tete.
    ClassroomObject_ShowThrowerText($iAttacker)
    Sound_PlaySfx("assets/sounds/sfx/45__SFX_windShort.wav")
    Return True
EndFunc

; Eleve eligible : actif, assis, different du lanceur, et sa place borde un
; couloir (au moins un des deux cotes de la table est libre).
Func ClassroomObject_IsEligibleTarget($iStudent, $iAttacker)
    If $iStudent = $iAttacker Then Return False
    If Not State_IsStudentActive($iStudent) Then Return False
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return False
    Return (ClassroomObject_GetFreeAisleSide($iStudent) <> 0)
EndFunc

; Sans cible possible, l'attaque « Passe un truc » ne se joue pas du tout : elle
; est retiree du pool du lanceur (cf. StudentAttacks_GetEligibleAttackIndexes)
; au lieu d'etre tiree pour rien, ce qui la consommerait pour le cours.
Func ClassroomObject_HasEligibleTarget($iAttacker)
    For $i = 0 To UBound($g_aStudents) - 1
        If ClassroomObject_IsEligibleTarget($i, $iAttacker) Then Return True
    Next
    Return False
EndFunc

Func ClassroomObject_PickTargetStudent($iAttacker)
    Local $aPool[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not ClassroomObject_IsEligibleTarget($i, $iAttacker) Then ContinueLoop
        ReDim $aPool[UBound($aPool) + 1]
        $aPool[UBound($aPool) - 1] = $i
    Next
    If UBound($aPool) = 0 Then Return -1
    Return $aPool[Random(0, UBound($aPool) - 1, 1)]
EndFunc

; Cote libre autour de la table d'un eleve : -1 (couloir a gauche), +1 (couloir
; a droite), 0 (aucun couloir -> eleve ineligible). Quand les deux cotes sont
; libres, c'est celui de droite qui est retenu.
;
; La colonne voisine doit etre DANS la grille : Scene_FindTableIndex renvoie -1
; aussi bien pour « pas de table » que pour « hors bornes ». Sans ce test, un
; eleve colle a un mur (colonne 0 ou $CLASSROOM_LAYOUT_COLS - 1) avec une table
; de l'autre cote se voyait attribuer un couloir hors salle : l'objet atterrit
; sur une colonne inexistante, James ne peut pas y aller et la sauvegarde perd
; l'objet (issue #768).
Func ClassroomObject_GetFreeAisleSide($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return 0

    Local $iRow = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    Local $iCol = Int($g_aStudents[$iStudent][$STUDENT_COL])
    If $iCol + 1 < $CLASSROOM_LAYOUT_COLS And Scene_FindTableIndex($iRow, $iCol + 1) < 0 Then Return 1
    If $iCol - 1 >= 0 And Scene_FindTableIndex($iRow, $iCol - 1) < 0 Then Return -1
    Return 0
EndFunc

; Position d'atterrissage (coin haut-gauche du sprite, coords monde) : le centre
; de l'objet se pose dans le couloir, decale du centre du composite de l'eleve
; assis a cette place par le jeu d'offsets du cote concerne
; ($g_aClassObjectLandOffsetX/_Y). Calculee depuis l'ancre de la PLACE (pas depuis la position de
; l'eleve) : l'objet reste ou il est tombe meme si son occupant bouge, et la
; position se recalcule a l'identique au chargement d'une sauvegarde.
Func ClassroomObject_ResolveLandingSpot($iRow, $iCol, $iSide, ByRef $iWorldX, ByRef $iWorldY, ByRef $iDepthY)
    If $iSide = 0 Then Return False

    Local $iSeatX = 0
    Local $iSeatY = 0
    If Not Scene_GetSeatAnchor($iRow, $iCol, $iSeatX, $iSeatY) Then Return False

    Local $iSideIndex = (($iSide > 0) ? 1 : 0)
    Local $iCenterX = Int($iSeatX) + $STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2)
    Local $iCenterY = Int($iSeatY) + $STUDENT_COMPOSITE_TOP + Int($STUDENT_COMPOSITE_HEIGHT / 2)
    $iWorldX = $iCenterX + $g_aClassObjectLandOffsetX[$iSideIndex] - Int($CLASS_OBJECT_FRAME_WIDTH / 2)
    $iWorldY = $iCenterY + $g_aClassObjectLandOffsetY[$iSideIndex] - Int($CLASS_OBJECT_FRAME_HEIGHT / 2)
    $iDepthY = Int($iSeatY) + $g_aClassObjectDepthOffset[$iSideIndex]
    Return True
EndFunc

Func ClassroomObject_ShowThrowerText($iStudent)
    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X]) _
            + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2))
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) _
            + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Teacher_SpawnTapText($iScreenX, $iScreenY, L10n_Get("S_Oops"), $CLASS_OBJECT_PARTICLE_COLOR_RGB, 0, -1, _
            $TCS_TAP_TEXT_FONT_SIZE, $STUDENT_TAP_TEXT_RISE_PX, $STUDENT_TAP_TEXT_LIFE_MS)
EndFunc

;--- Mise a jour -------------------------------------------------------------

Func ClassroomObject_Update()
    If Not Scene_IsSchool() Then
        If ClassroomObject_IsActive() Then ClassroomObject_Reset()
        ClassroomObject_StopPickupBlink()
        ClassroomObject_ClearThrowExpressions()
        Return
    EndIf

    ; Clignotement de James : hors du switch, l'objet n'existe deja plus quand il
    ; se joue.
    ClassroomObject_UpdatePickupBlink()
    ; Idem pour les mines surprises : elles survivent a l'atterrissage, le temps
    ; que l'eventail de traits se dissipe.
    ClassroomObject_UpdateThrowExpressions()

    Switch $g_iClassObjectState
        Case $CLASS_OBJECT_STATE_FLYING
            ClassroomObject_UpdateFlight()

        Case $CLASS_OBJECT_STATE_GROUND
            ClassroomObject_UpdateGroundParticles()
    EndSwitch
EndFunc

Func ClassroomObject_UpdateFlight()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fClassObjectFlightMs += $fDeltaMs

    Local $fProgress = $g_fClassObjectFlightMs / $CLASS_OBJECT_FLIGHT_MS
    If $fProgress > 1 Then $fProgress = 1

    ; Parabole : interpolation lineaire + arc (meme formule que le lancer de
    ; pilule de James, cf. RenderTeacher).
    $g_iClassObjectWorldX = Int($g_iClassObjectStartX + (($g_iClassObjectEndX - $g_iClassObjectStartX) * $fProgress) + 0.5)
    Local $fY = $g_iClassObjectStartY + (($g_iClassObjectEndY - $g_iClassObjectStartY) * $fProgress) _
            - ((4 * $CLASS_OBJECT_FLIGHT_ARC) * $fProgress * (1 - $fProgress))
    $g_iClassObjectWorldY = Int($fY + 0.5)

    $g_fClassObjectFrameMs += $fDeltaMs
    While $g_fClassObjectFrameMs >= $CLASS_OBJECT_FLIGHT_FRAME_MS
        $g_fClassObjectFrameMs -= $CLASS_OBJECT_FLIGHT_FRAME_MS
        $g_iClassObjectFrame = Mod($g_iClassObjectFrame + 1, $CLASS_OBJECT_FRAME_COUNT)
    WEnd

    If $fProgress >= 1 Then
        ClassroomObject_Land()
    EndIf
EndFunc

Func ClassroomObject_Land()
    $g_iClassObjectWorldX = $g_iClassObjectEndX
    $g_iClassObjectWorldY = $g_iClassObjectEndY
    ; Au sol, l'affichage est fige sur la derniere frame de l'animation.
    $g_iClassObjectFrame = $CLASS_OBJECT_FRAME_COUNT - 1
    $g_fClassObjectFrameMs = 0
    $g_iClassObjectState = $CLASS_OBJECT_STATE_GROUND
    $g_hClassObjectParticleTimer = 0
    Sound_PlaySfx("assets/sounds/sfx/33__SFX_drop01.wav")

    ; Le lanceur retrouve ses yeux mais reste bouche bee ; la cible sursaute
    ; (mine surprise + eventail de traits au-dessus de sa tete).
    If $g_iClassObjectExprThrower >= 0 Then
        Student_SetExpression($g_iClassObjectExprThrower, $STUDENT_MOUTH_O, -1, $STUDENT_ARMS_CROSSED)
    EndIf
    If $g_iClassObjectTargetStudent >= 0 Then
        $g_iClassObjectExprTarget = $g_iClassObjectTargetStudent
        Student_SetExpression($g_iClassObjectExprTarget, $STUDENT_MOUTH_OH, $STUDENT_EYES_ETONNE, $STUDENT_ARMS_CROSSED)
        HeadTraits_Spawn($g_iClassObjectExprTarget)
    EndIf
EndFunc

; Les deux eleves reprennent leur apparence par defaut des que l'eventail de la
; cible s'est dissipe.
Func ClassroomObject_UpdateThrowExpressions()
    If $g_iClassObjectExprThrower < 0 And $g_iClassObjectExprTarget < 0 Then Return
    ; Tant que l'objet vole, l'eventail n'a pas encore ete emis.
    If ClassroomObject_IsFlying() Then Return
    If $g_iClassObjectExprTarget >= 0 And HeadTraits_IsActiveFor($g_iClassObjectExprTarget) Then Return

    ClassroomObject_ClearThrowExpressions()
EndFunc

Func ClassroomObject_ClearThrowExpressions()
    If $g_iClassObjectExprThrower >= 0 Then
        Student_ClearExpression($g_iClassObjectExprThrower)
        $g_iClassObjectExprThrower = -1
    EndIf
    If $g_iClassObjectExprTarget >= 0 Then
        Student_ClearExpression($g_iClassObjectExprTarget)
        $g_iClassObjectExprTarget = -1
    EndIf
EndFunc

; Emission continue tant que l'objet est au sol : une particule par intervalle.
Func ClassroomObject_UpdateGroundParticles()
    If $g_hClassObjectParticleTimer <> 0 And TimerDiff($g_hClassObjectParticleTimer) < $CLASS_OBJECT_PARTICLE_SPAWN_INTERVAL_MS Then
        Return
    EndIf
    $g_hClassObjectParticleTimer = TimerInit()

    Local $iX = Random($g_iClassObjectWorldX - $CLASS_OBJECT_PARTICLE_SPAWN_MARGIN_X, _
            $g_iClassObjectWorldX + $CLASS_OBJECT_FRAME_WIDTH + $CLASS_OBJECT_PARTICLE_SPAWN_MARGIN_X - 2, 1)
    ; Depart au pied de l'objet (son bord bas) : les particules montent de la.
    Particles_SpawnClassObjectGlow($iX, $g_iClassObjectWorldY + $CLASS_OBJECT_FRAME_HEIGHT - 4)
EndFunc

; Avancee d'un tour : si l'eleve vise est toujours disponible et a sa place, il
; ramasse l'objet (il disparait, les particules cessent). Sinon l'objet reste au
; sol. Sans effet quand James est deja en train de le ramasser.
Func ClassroomObject_OnTurnAdvance($iTurnCount)
    If $iTurnCount <= 0 Then Return
    If Not ClassroomObject_IsOnGround() Then Return
    If $g_bClassObjectPickupActive Then Return

    Local $iStudent = $g_iClassObjectTargetStudent
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not State_IsStudentActive($iStudent) Then Return
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return
    ; Assomme ou endormi : il ne se baisse pas pour ramasser.
    If StudentAttacks_StudentHasEtat($iStudent, $STUDENT_ETAT_ID_KO) Then Return
    If StudentAttacks_StudentHasEtat($iStudent, $CLASS_OBJECT_STATE_ID_ASLEEP) Then Return

    ; L'eleve doit toujours occuper la place visee : un deplacement (echange,
    ; tornade...) l'eloigne de l'objet, qui reste alors au sol.
    If Int($g_aStudents[$iStudent][$STUDENT_ROW]) <> $g_iClassObjectTargetRow Then Return
    If Int($g_aStudents[$iStudent][$STUDENT_COL]) <> $g_iClassObjectTargetCol Then Return

    ClassroomObject_Reset()
EndFunc

;--- Persistance -------------------------------------------------------------
; Champs : action deja jouee ce cours | objet au sol (0/1) | rangee | colonne |
; cote du couloir (-1 gauche, +1 droite) | eleve vise | index de couleur |
; objet confisque ce cours (-1 = aucun) | points rapportes.
; La POSITION MONDE n'est pas stockee : seule la place visee l'est, et la
; position est recalculee au chargement (la disposition de la salle donne
; l'ancre de la place). Un objet EN VOL est sauvegarde comme deja pose sur sa
; place d'arrivee : la parabole n'a pas de sens a la reprise.
; L'objet confisque voyage ici (et non dans une colonne dediee) : c'est un etat
; du cours en cours, au meme titre que l'action deja jouee (US #781).

Func ClassroomObject_Serialize()
    ; Cote du couloir = signe de l'ecart entre la colonne de l'objet et celle de
    ; la place visee. Un ecart nul n'est pas relisable (le chargement rejette
    ; side = 0) : l'objet est alors ecrit comme ABSENT plutot que pose sur un
    ; cote invalide, qui disparaissait en silence au rechargement (issue #768).
    Local $iSide = 0
    If $g_iClassObjectObjectCol > $g_iClassObjectTargetCol Then
        $iSide = 1
    ElseIf $g_iClassObjectObjectCol < $g_iClassObjectTargetCol Then
        $iSide = -1
    EndIf
    Local $bOnGround = ((ClassroomObject_IsActive() And $iSide <> 0) ? 1 : 0)

    Return Int($g_bClassObjectAttackUsedThisCourse <> 0) & "|" & $bOnGround & "|" & _
            Int($g_iClassObjectTargetRow) & "|" & Int($g_iClassObjectTargetCol) & "|" & _
            Int($iSide) & "|" & Int($g_iClassObjectTargetStudent) & "|" & _
            Int($g_iClassObjectColorIndex) & "|" & _
            Int($g_iMissionEndConfiscatedItemId) & "|" & Int($g_iMissionEndConfiscatedPoints)
EndFunc

Func ClassroomObject_Deserialize($sData)
    ClassroomObject_Reset()
    $g_bClassObjectAttackUsedThisCourse = False

    Local $aFields = StringSplit(String($sData), "|", $STR_NOCOUNT)
    If UBound($aFields) < 9 Then Return False

    $g_bClassObjectAttackUsedThisCourse = (Int($aFields[0]) <> 0)
    ; Objet confisque ce cours : le bilan doit le reafficher apres un
    ; relancement, y compris quand plus rien ne traine au sol (US #781).
    MissionEnd_SetConfiscatedItem(Int($aFields[7]), Int($aFields[8]))
    If Int($aFields[1]) = 0 Then Return True

    Local $iRow = Int($aFields[2])
    Local $iCol = Int($aFields[3])
    Local $iSide = Int($aFields[4])
    If $iSide = 0 Then Return False

    $g_iClassObjectTargetRow = $iRow
    $g_iClassObjectTargetCol = $iCol
    $g_iClassObjectObjectCol = $iCol + $iSide
    $g_iClassObjectTargetStudent = Int($aFields[5])
    $g_iClassObjectColorIndex = Int($aFields[6])
    ; Au sol : derniere frame figee, comme apres un atterrissage.
    $g_iClassObjectFrame = $CLASS_OBJECT_FRAME_COUNT - 1
    $g_iClassObjectState = $CLASS_OBJECT_STATE_GROUND
    Return True
EndFunc

; Recalcule la position monde depuis la place stockee : appele a chaque
; recalcul des places (Scene_RefreshStudentSeatWorldPositions), notamment quand
; le chargement d'une sauvegarde bascule enfin sur la salle du cours (l'etat du
; prof est lu bien avant, alors que la salle active vaut encore 0).
; Retourne False quand la place n'existe pas dans la salle courante.
Func ClassroomObject_RefreshWorldPosition()
    If Not ClassroomObject_IsOnGround() Then Return True

    Local $iSide = $g_iClassObjectObjectCol - $g_iClassObjectTargetCol
    Local $iWorldX = 0
    Local $iWorldY = 0
    Local $iDepthY = 0
    If Not ClassroomObject_ResolveLandingSpot($g_iClassObjectTargetRow, $g_iClassObjectTargetCol, $iSide, $iWorldX, $iWorldY, $iDepthY) Then Return False

    $g_iClassObjectWorldX = $iWorldX
    $g_iClassObjectWorldY = $iWorldY
    $g_iClassObjectEndX = $iWorldX
    $g_iClassObjectEndY = $iWorldY
    $g_iClassObjectDepthY = $iDepthY
    Return True
EndFunc

; Fin de chargement d'une sauvegarde : la salle active est definitive. Place
; introuvable (salle differente, table retiree) : l'objet est perdu, l'action
; reste consommee pour le cours.
Func ClassroomObject_FinalizeLoadedState()
    If Not ClassroomObject_RefreshWorldPosition() Then ClassroomObject_Reset()
EndFunc

;--- Survol / clic -----------------------------------------------------------

; Bornes ecran du sprite au sol. Retourne False si l'objet n'est pas au sol.
Func ClassroomObject_GetScreenRect(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    If Not ClassroomObject_IsOnGround() Then Return False

    $iLeft = Render_WorldToScreenX($g_iClassObjectWorldX)
    $iTop = Render_WorldToScreenY($g_iClassObjectWorldY)
    $iRight = $iLeft + Render_ScaledSize($CLASS_OBJECT_FRAME_WIDTH)
    $iBottom = $iTop + Render_ScaledSize($CLASS_OBJECT_FRAME_HEIGHT)
    Return True
EndFunc

; Survol pixel-perfect sur la frame affichee (module HitTest, issue #721).
Func ClassroomObject_IsPointOnObject($iMouseX, $iMouseY)
    If Not ClassroomObject_IsOnGround() Then Return False
    If $g_aAssets[$ASSET_ANIM_CLASS_OBJECT] = 0 Then Return False

    Return HitTest_PointOnBitmapOpaque($g_aAssets[$ASSET_ANIM_CLASS_OBJECT], _
            Render_WorldToScreenX($g_iClassObjectWorldX), Render_WorldToScreenY($g_iClassObjectWorldY), _
            Render_ScaledSize($CLASS_OBJECT_FRAME_WIDTH), Render_ScaledSize($CLASS_OBJECT_FRAME_HEIGHT), _
            $g_iClassObjectFrame * $CLASS_OBJECT_FRAME_WIDTH, 0, _
            $CLASS_OBJECT_FRAME_WIDTH, $CLASS_OBJECT_FRAME_HEIGHT, $WORLD_RENDER_SCALE, $iMouseX, $iMouseY)
EndFunc

Func ClassroomObject_UpdateHover($iMouseX, $iMouseY)
    If $iMouseX < 0 Or $iMouseY < 0 Or Not ClassroomObject_CanBePickedUp() Then
        $g_bClassObjectHovered = False
        Return
    EndIf
    $g_bClassObjectHovered = ClassroomObject_IsPointOnObject($iMouseX, $iMouseY)
EndFunc

Func ClassroomObject_IsHovered()
    Return $g_bClassObjectHovered
EndFunc

; L'objet n'est cliquable qu'au tour de James, hors mise en scene en cours.
Func ClassroomObject_CanBePickedUp()
    If Not ClassroomObject_IsOnGround() Then Return False
    If $g_bClassObjectPickupActive Then Return False
    If Hud_AreInteractionsLocked() Then Return False
    If StudentAttacks_IsTurnPending() Then Return False
    Return True
EndFunc

; Clic gauche : consomme l'action du tour et lance la mise en scene.
Func ClassroomObject_HandleClick($iMouseX, $iMouseY)
    If Not ClassroomObject_CanBePickedUp() Then Return False
    If Not ClassroomObject_IsPointOnObject($iMouseX, $iMouseY) Then Return False

    ClassroomObject_StartPickup()
    Return True
EndFunc

;--- Ramassage par James -----------------------------------------------------

Func ClassroomObject_StartPickup()
    $g_iClassObjectPickupItemId = CollectionItems_RollRewardItemId()
    $g_bClassObjectPickupActive = True
    $g_bClassObjectHovered = False
    Hud_ClearSelection()
    Sound_PlaySfx("assets/sounds/sfx/21__SFX_actionSend.wav")

    Local $aSteps = ClassroomObject_BuildPickupCutscene()
    TeacherCutscene_Start($aSteps, "ClassroomObject_OnPickupCutsceneEnd")
EndFunc

; James gagne d'abord le node FRONT_TABLES, longe la ligne des tables jusqu'a
; l'allee de l'objet puis la descend (cf. ClassroomObject_ResolveWalkPath), joue
; RAMASSE puis les 5 premieres frames de POCKET, affiche l'objet obtenu (bulle
; MUETTE : c'est une indication pour le joueur, pas une replique), puis
; commente le ramassage en repartant (SAY async : la bulle vit pendant que les
; steps de deplacement s'enchainent) et regagne le tableau. Le halo clignotant du ramassage est arme par le
; step CALL (ClassroomObject_CbGrab).
;
; Le retour repasse explicitement par FRONT_TABLES avant le MOVE_NODE final :
; $TCS_MOVE_NODE part du node du graphe le PLUS PROCHE de James
; (ScenePath_BuildTeacherPathToNode). Depuis le fond d'une allee, ce node peut
; etre a l'autre bout de la scene, et James partait alors en vrac au lieu de
; revenir au tableau (bug de tous ses retours suivants).
Func ClassroomObject_BuildPickupCutscene()
    Local $iStandX = 0
    Local $iStandY = 0
    ClassroomObject_GetPickupStandPoint($iStandX, $iStandY)
    Local $bFlipX = (($g_iClassObjectWorldX < $iStandX) ? 1 : 0)

    Local $sSayLine = L10n_Get("T_Exclamation", __L10n_P("word", CollectionItems_GetNameById($g_iClassObjectPickupItemId)))

    Local $aSteps[13][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES, 0, 0, 0], _
            [$TCS_MOVE_PATH, "ClassroomObject_ResolveWalkPath", $CLASS_OBJECT_WALK_TO_OBJECT, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0], _
            [$TCS_ANIM_ONCE, $JAMES_ANIM_RAMASSE, 0, $CLASS_OBJECT_PICKUP_ANIM_FRAME_MS, 0, $bFlipX], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/85__SFX_grabItem.wav", 0, 0, 0], _
            [$TCS_CALL, "ClassroomObject_CbGrab", 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_POCKET, 0, $CLASS_OBJECT_POCKET_LAST_FRAME, $CLASS_OBJECT_PICKUP_ANIM_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_SAY, $sSayLine, $CLASS_OBJECT_SAY_MS, 0, $COLOR_CLASS_OBJECT_SAY_BG, $COLOR_WHITE, $TCS_SAY_SILENT], _
            [$TCS_SAY, L10n_Random("m_pickUpObject"), $CLASS_OBJECT_SAY_COMMENT_MS, 1, 0, 0], _
            [$TCS_MOVE_PATH, "ClassroomObject_ResolveWalkPath", $CLASS_OBJECT_WALK_TO_FRONT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Resolveur de trajet du moteur de cinematique, en coordonnees PIEDS (le
; squelette est produit en espace ancre eleve, cf. $CLASS_OBJECT_JAMES_FEET_OFF_X/_Y).
;   $iArg1 = $CLASS_OBJECT_WALK_TO_OBJECT : aller
;   $iArg1 = $CLASS_OBJECT_WALK_TO_FRONT  : retour (le MOVE_NODE qui suit
;       ramene James sur le node FRONT_TABLES)
;
; Trajet, en 4 segments : ligne de circulation devant les tables -> allee libre
; (colonne SANS table sur toute la hauteur, la seule descendable) la plus proche
; de l'objet -> couloir de la rangee visee (« rangee + 0.25 ») -> colonne de
; l'objet. La colonne de l'objet n'est libre que dans SA rangee : la prendre
; comme allee faisait traverser les tables des rangees precedentes.
;
; Squelette explicite plutot que ClassroomWalk_BuildAnchorPath : ce dernier part
; du principe que le marcheur est DANS la grille (il ramene tout depart au
; couloir le plus proche). James, lui, part de devant le 1er rang.
Func ClassroomObject_ResolveWalkPath($iArg1, $iArg2)
    Local $aEmpty[0][2]
    If $g_iClassObjectTargetRow < 0 Or $g_iClassObjectObjectCol < 0 Then Return $aEmpty

    Local $fStartRow = 0
    Local $fStartCol = 0
    If Not StudentWalk_AnchorToGrid(Number($g_tScene[$SCENE_PROF_X]) - $CLASS_OBJECT_JAMES_FEET_OFF_X, _
            Number($g_tScene[$SCENE_PROF_Y]) - $CLASS_OBJECT_JAMES_FEET_OFF_Y, $fStartRow, $fStartCol) Then
        Return $aEmpty
    EndIf

    ; Ligne de circulation devant les tables : celle du node FRONT_TABLES, ou
    ; James se tient au depart et ou il revient a la fin.
    Local $fFrontRow = 0
    Local $fFrontCol = 0
    If Not StudentWalk_AnchorToGrid(ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES) - $CLASS_OBJECT_JAMES_FEET_OFF_X, _
            ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_FRONT_TABLES) - $CLASS_OBJECT_JAMES_FEET_OFF_Y, $fFrontRow, $fFrontCol) Then
        Return $aEmpty
    EndIf

    ; Allee empruntable : colonne libre sur toute la hauteur, la plus proche de
    ; l'objet. Sans allee (salle sans colonne libre), repli sur la colonne de
    ; l'objet, seul chemin restant.
    Local $iAisleCol = StudentWalk_FindAisleColumn($fStartCol, $g_iClassObjectObjectCol)
    If $iAisleCol < 0 Then $iAisleCol = $g_iClassObjectObjectCol
    ; Couloir de circulation de la rangee visee, emprunte lateralement pour
    ; rejoindre la colonne de l'objet depuis l'allee.
    Local $fTargetCorridor = $g_iClassObjectTargetRow + $STUDENT_WALK_CORRIDOR_ROW_OFFSET

    Local $aGridPath[6][2]
    Local $iGridCount = 0
    StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fStartRow, $fStartCol)
    If Int($iArg1) = $CLASS_OBJECT_WALK_TO_OBJECT Then
        ; Rejoindre la ligne de circulation sans changer de colonne (devant le
        ; 1er rang, rien a traverser), la longer jusqu'a l'allee, descendre
        ; l'allee jusqu'au couloir de la rangee, le longer jusqu'a l'objet.
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fFrontRow, $fStartCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fFrontRow, $iAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $iAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $g_iClassObjectObjectCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $g_iClassObjectTargetRow, $g_iClassObjectObjectCol)
    Else
        ; Retour par le meme chemin : couloir de la rangee, puis allee.
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $g_iClassObjectObjectCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $iAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fFrontRow, $iAisleCol)
    EndIf
    If $iGridCount < 2 Then Return $aEmpty

    Local $aAnchorPath[$STUDENT_WALK_MAX_POINTS][2]
    Local $iCount = 0
    StudentWalk_EmitWaypointsFromGrid($aGridPath, $iGridCount, $aAnchorPath, $iCount)
    If $iCount = 0 Then Return $aEmpty

    Local $aPath[$iCount][2]
    For $i = 0 To $iCount - 1
        $aPath[$i][0] = Int($aAnchorPath[$i][0] + $CLASS_OBJECT_JAMES_FEET_OFF_X)
        $aPath[$i][1] = Int($aAnchorPath[$i][1] + $CLASS_OBJECT_JAMES_FEET_OFF_Y)
    Next
    Return $aPath
EndFunc

; Point ou James s'arrete pour ramasser : la case de couloir ou gît l'objet,
; convertie de l'espace ancre eleve vers son espace pieds.
Func ClassroomObject_GetPickupStandPoint(ByRef $iStandX, ByRef $iStandY)
    Local $fAnchorX = 0
    Local $fAnchorY = 0
    StudentWalk_GridToAnchor($g_iClassObjectTargetRow, $g_iClassObjectObjectCol, $fAnchorX, $fAnchorY)
    $iStandX = Int($fAnchorX + $CLASS_OBJECT_JAMES_FEET_OFF_X)
    $iStandY = Int($fAnchorY + $CLASS_OBJECT_JAMES_FEET_OFF_Y)
EndFunc

; Step CALL : l'objet quitte le sol (les particules cessent avec lui), le
; deblocage est persiste et James se met a clignoter : c'est le retour visuel du
; ramassage. Le ramassage rapporte aussi des points d'assistant (US #781).
Func ClassroomObject_CbGrab($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iClassObjectPickupItemId >= 0 Then
        CollectionItems_Unlock($g_iClassObjectPickupItemId)
        ; Points de confiscation : rarete + 1 (commun = 1 pt, legendaire = 6).
        ; Credites tout de suite : un palier d'assistant peut donc tomber en
        ; plein cours, le bilan l'annonce alors dans « Prochain assistant ».
        Local $iPoints = CollectionItems_GetConfiscationPoints($g_iClassObjectPickupItemId)
        AssistantUnlock_AddPoints($iPoints)
        MissionEnd_SetConfiscatedItem($g_iClassObjectPickupItemId, $iPoints)
    EndIf
    $g_iClassObjectState = $CLASS_OBJECT_STATE_NONE
    $g_iClassObjectTargetStudent = -1
    $g_hClassObjectParticleTimer = 0
    $g_hClassObjectPickupBlinkTimer = TimerInit()
    ; Persiste tout de suite (objet confisque + points gagnes) : le bilan doit
    ; les retrouver meme si le joueur relance le jeu avant la prochaine
    ; sauvegarde complete.
    Save_PersistItemPickup()
EndFunc

; Clignotement de James apres le ramassage : $CLASS_OBJECT_PICKUP_BLINK_COUNT
; cycles allume/eteint sur $CLASS_OBJECT_PICKUP_BLINK_MS. Pilote chaque frame
; (independamment de l'etat de l'objet, deja retire du sol).
Func ClassroomObject_UpdatePickupBlink()
    If $g_hClassObjectPickupBlinkTimer = 0 Then Return

    Local $fElapsed = TimerDiff($g_hClassObjectPickupBlinkTimer)
    If $fElapsed >= $CLASS_OBJECT_PICKUP_BLINK_MS Then
        ClassroomObject_StopPickupBlink()
        Return
    EndIf

    Local $fCycleMs = $CLASS_OBJECT_PICKUP_BLINK_MS / $CLASS_OBJECT_PICKUP_BLINK_COUNT
    If Mod($fElapsed, $fCycleMs) < ($fCycleMs / 2) Then
        Teacher_SetGlowOverrideColor($CLASS_OBJECT_PICKUP_GLOW_COLOR_RGB)
    Else
        Teacher_SetGlowOverrideColor(0)
    EndIf
EndFunc

Func ClassroomObject_StopPickupBlink()
    $g_hClassObjectPickupBlinkTimer = 0
    Teacher_SetGlowOverrideColor(0)
EndFunc

; Fin de la mise en scene : James est revenu au tableau et le ramassage a
; consomme son action du tour.
Func ClassroomObject_OnPickupCutsceneEnd()
    $g_bClassObjectPickupActive = False
    $g_iClassObjectPickupItemId = -1
    ClassroomObject_StopPickupBlink()
    ClassroomObject_Reset()
    Teacher_StopSpecialAnimation()
    Scene_AdjustTurnElapsed(1)
EndFunc

;--- Rendu -------------------------------------------------------------------

; Profondeur de l'objet au sol : calee sur la table de la place visee (triee sur
; « ancre de la place + 29 »), devant ou derriere elle selon le cote du couloir
; (cf. $g_aClassObjectDepthOffset). Le sprite chevauche cette table : trie sur
; son propre bord bas, il passerait toujours derriere elle.
Func ClassroomObject_GetDepthY()
    Return $g_iClassObjectDepthY
EndFunc

Func ClassroomObject_GetWorldX()
    Return $g_iClassObjectWorldX
EndFunc

; Objet au sol, intercale dans le tri de profondeur de la classe (acteur -6).
Func ClassroomObject_Draw()
    If Not ClassroomObject_IsOnGround() Then Return

    ; L'objet ne reagit qu'au survol : au clic le glow disparait (le retour
    ; visuel passe alors sur James, cf. ClassroomObject_UpdatePickupBlink).
    If $g_bClassObjectHovered And Not $g_bClassObjectPickupActive Then
        ClassroomObject_DrawGlow($g_tEngine[$ENGINE_LOGICAL_GFX], ClassroomObject_GetHoverGlow())
    EndIf

    ClassroomObject_DrawSprite($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

; Objet en vol : dessine par-dessus la scene (pas de z-order pendant la
; parabole, cf. US #745).
Func ClassroomObject_DrawFlyingOverlay($hGraphics)
    If Not ClassroomObject_IsFlying() Then Return
    ClassroomObject_DrawSprite($hGraphics)
EndFunc

Func ClassroomObject_DrawSprite($hGraphics)
    If $hGraphics = 0 Then Return
    Local $hSheet = ClassroomObject_GetTintedSheet()
    If $hSheet = 0 Then Return

    Local $iScreenX = Render_WorldToScreenX($g_iClassObjectWorldX)
    Local $iScreenY = Render_WorldToScreenY($g_iClassObjectWorldY)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $g_iClassObjectFrame * $CLASS_OBJECT_FRAME_WIDTH, 0, $CLASS_OBJECT_FRAME_WIDTH, $CLASS_OBJECT_FRAME_HEIGHT, _
            $iScreenX, $iScreenY, Render_ScaledSize($CLASS_OBJECT_FRAME_WIDTH), Render_ScaledSize($CLASS_OBJECT_FRAME_HEIGHT))
EndFunc

; --- Teinte du sprite -------------------------------------------------------
; La feuille source est peinte en $CLASS_OBJECT_TINT_SOURCE_RGB : chaque objet
; lance en tire une couleur de $g_aClassObjectTintColors, qui remplace ces
; pixels (la bordure noire et la transparence sont conservees). Une feuille
; teintee est cuite par couleur puis reutilisee.
Global $g_mClassObjectTintedSheets[]

Func ClassroomObject_GetTintColor()
    If $g_iClassObjectColorIndex < 0 Or $g_iClassObjectColorIndex >= UBound($g_aClassObjectTintColors) Then
        Return $g_aClassObjectTintColors[0]
    EndIf
    Return $g_aClassObjectTintColors[$g_iClassObjectColorIndex]
EndFunc

Func ClassroomObject_GetTintedSheet()
    Local $iRgb = ClassroomObject_GetTintColor()
    Local $sKey = String($iRgb)
    If MapExists($g_mClassObjectTintedSheets, $sKey) Then
        Return $g_mClassObjectTintedSheets[$sKey]
    EndIf

    Local $hSheet = ClassroomObject_CreateTintedSheet($iRgb)
    If $hSheet = 0 Then Return 0

    $g_mClassObjectTintedSheets[$sKey] = $hSheet
    Render_RegisterDisposer("ClassroomObject_DisposeTintedSheets")
    Return $hSheet
EndFunc

Func ClassroomObject_CreateTintedSheet($iRgb)
    If $g_aAssets[$ASSET_ANIM_CLASS_OBJECT] = 0 Then Return 0

    Local $iWidth = Render_GetAssetWidth($ASSET_ANIM_CLASS_OBJECT)
    Local $iHeight = Render_GetAssetHeight($ASSET_ANIM_CLASS_OBJECT)
    If $iWidth < 1 Or $iHeight < 1 Then Return 0

    Local $hSheet = Render_CreateBitmapFromImageFrame($g_aAssets[$ASSET_ANIM_CLASS_OBJECT], 0, 0, $iWidth, $iHeight)
    If $hSheet = 0 Then Return 0

    Local $tData = _GDIPlus_BitmapLockBits($hSheet, 0, 0, $iWidth, $iHeight, BitOR($GDIP_ILMREAD, $GDIP_ILMWRITE), $GDIP_PXF32ARGB)
    If @error Then
        ; Sans acces aux pixels, on rend la feuille d'origine (vert) plutot que rien.
        Return $hSheet
    EndIf

    Local $iStride = Abs(DllStructGetData($tData, "Stride"))
    Local $pScan0 = DllStructGetData($tData, "Scan0")
    Local $iTint = BitAND($iRgb, 0x00FFFFFF)
    ; Arithmetique volontairement non bit-a-bit sur le canal alpha : les
    ; fonctions Bit* d'AutoIt travaillent en 32 bits SIGNES, et un pixel opaque
    ; recompose par BitOR ressort negatif. DllStructSetData n'ecrit alors pas la
    ; valeur attendue dans le dword (sprite entierement blanc).
    For $y = 0 To $iHeight - 1
        Local $tRow = DllStructCreate("dword[" & $iWidth & "]", $pScan0 + ($y * $iStride))
        For $x = 1 To $iWidth
            Local $iPixel = DllStructGetData($tRow, 1, $x)
            Local $iAlpha = Int($iPixel / 0x1000000)
            If $iAlpha = 0 Then ContinueLoop
            If Mod($iPixel, 0x1000000) <> $CLASS_OBJECT_TINT_SOURCE_RGB Then ContinueLoop
            DllStructSetData($tRow, 1, ($iAlpha * 0x1000000) + $iTint, $x)
        Next
    Next
    _GDIPlus_BitmapUnlockBits($hSheet, $tData)
    Return $hSheet
EndFunc

Func ClassroomObject_DisposeTintedSheets()
    Local $aKeys = MapKeys($g_mClassObjectTintedSheets)
    For $i = 0 To UBound($aKeys) - 1
        If $g_mClassObjectTintedSheets[$aKeys[$i]] <> 0 Then
            _GDIPlus_BitmapDispose($g_mClassObjectTintedSheets[$aKeys[$i]])
        EndIf
    Next
    Local $mEmpty[]
    $g_mClassObjectTintedSheets = $mEmpty
EndFunc

; Glow de 1 px monde autour de la frame au sol : bitmap pre-calcule (kernel
; partage du moteur), donc un seul DrawImage par frame.
Func ClassroomObject_DrawGlow($hGraphics, $hGlowBitmap)
    If $hGraphics = 0 Or $hGlowBitmap = 0 Then Return

    Local $iPad = Render_ScaledSize($CLASS_OBJECT_GLOW_RADIUS)
    Local $iScreenX = Render_WorldToScreenX($g_iClassObjectWorldX) - $iPad
    Local $iScreenY = Render_WorldToScreenY($g_iClassObjectWorldY) - $iPad
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGlowBitmap, $iScreenX, $iScreenY, _
            Render_ScaledSize($CLASS_OBJECT_FRAME_WIDTH + ($CLASS_OBJECT_GLOW_RADIUS * 2)), _
            Render_ScaledSize($CLASS_OBJECT_FRAME_HEIGHT + ($CLASS_OBJECT_GLOW_RADIUS * 2)))
EndFunc

Func ClassroomObject_GetHoverGlow()
    If $g_hClassObjectHoverGlow = 0 Then
        $g_hClassObjectHoverGlow = ClassroomObject_CreateGlowBitmap($CLASS_OBJECT_HOVER_GLOW_COLOR_RGB)
    EndIf
    Return $g_hClassObjectHoverGlow
EndFunc

; Glow construit sur la derniere frame (la seule affichee au sol).
Func ClassroomObject_CreateGlowBitmap($iGlowColorRGB)
    If $g_aAssets[$ASSET_ANIM_CLASS_OBJECT] = 0 Then Return 0

    Local $hFrame = Render_CreateBitmapFromImageFrame($g_aAssets[$ASSET_ANIM_CLASS_OBJECT], _
            ($CLASS_OBJECT_FRAME_COUNT - 1) * $CLASS_OBJECT_FRAME_WIDTH, 0, _
            $CLASS_OBJECT_FRAME_WIDTH, $CLASS_OBJECT_FRAME_HEIGHT)
    If $hFrame = 0 Then Return 0

    Local $aKernel = Render_BuildGlowKernelOffsets($CLASS_OBJECT_GLOW_RADIUS, $iGlowColorRGB, True)
    Local $hGlow = Render_CreateGlowBitmapFromSource($hFrame, $aKernel, $CLASS_OBJECT_GLOW_RADIUS)
    _GDIPlus_BitmapDispose($hFrame)

    Render_RegisterDisposer("ClassroomObject_DisposeGlowCache")
    Return $hGlow
EndFunc

Func ClassroomObject_DisposeGlowCache()
    If $g_hClassObjectHoverGlow <> 0 Then
        _GDIPlus_BitmapDispose($g_hClassObjectHoverGlow)
        $g_hClassObjectHoverGlow = 0
    EndIf
EndFunc

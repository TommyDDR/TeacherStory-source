#include-once

; ============================================================================
; « Passe un truc » : objet lance en classe (US #745)
; ----------------------------------------------------------------------------
; Attaque d'eleve 56 (logic_key "attack_pass_object") : le lanceur dit « Oops! »
; et envoie un objet en parabole vers sa cible, tiree au choix de l'attaque (une
; fois sur trois un eleve actif quelconque, sinon le plus proche ; issue #1214).
; Essai #1357 : la cible peut l'attraper au vol (StudentAttackRules_IsPassCaught) ;
; l'objet vise alors sa tete et disparait a l'arrivee (ClassroomObject_Catch).
; Sinon l'objet atterrit sur la premiere case libre autour de la cible (L_LaunchItem de
; l'original), y reste fige sur la derniere frame de son animation et emet des
; particules. L'objet de collection est tire AU LANCER (St, methode 4855).
;
; Un seul objet est lance par cours : une fois le lancer joue, aucune autre
; attaque « Passe un truc » ne spawn quoi que ce soit, que l'objet ait ete
; ramasse ou non.
;
; Au tour de James, deux issues :
;   - le joueur CLIQUE l'objet : cela consomme son action du tour. James marche
;     jusqu'a l'objet et le ramasse comme dans l'original (TAction.Grab,
;     partition SceneScoreBook_TeacherGrab) ; le deblocage est persiste.
;   - le joueur joue AUTRE CHOSE : a l'avancee du tour, si l'eleve vise est
;     actif, il va ramasser l'objet ou qu'il soit, meme s'il a change de place
;     (Solver, methode 4792). Sinon l'objet attend le tour suivant.
;
; Z-order : au sol, l'objet entre dans le tri de profondeur de la classe comme
; un acteur (indice -6, cf. Render_DrawDepthSortedClassroom). En vol il est
; dessine au-dessus de la scene, sans tri (l'US ne le demande pas).
; ============================================================================

;--- Etats -------------------------------------------------------------------

; Profondeur de l'objet au sol, relative aux pieds de sa case.
Global Const $CLASS_OBJECT_DEPTH_FEET_OFFSET = 3
; Point de l'objet dans sa case (xr, yr de iso.DroppedObject).
Global Const $CLASS_OBJECT_IN_CASE_XR = 0.8
Global Const $CLASS_OBJECT_IN_CASE_YR = 0.3
; Centre des pixels de l'objet : 2 px au-dessus des pieds du point (tuile
; « droppedObject » de l'original), et sa place dans une frame de la feuille
; (pixels opaques des colonnes 0 a 6, lignes 1 a 5).
Global Const $CLASS_OBJECT_CENTER_ABOVE_FEET = 2
Global Const $CLASS_OBJECT_CENTER_IN_FRAME_X = 3
Global Const $CLASS_OBJECT_CENTER_IN_FRAME_Y = 3
; Tete de l'eleve visee par un lancer attrape au vol (ts.getHead(), puis
; setTarget(x, y - 1)) : meme point que Student_GetHeadScreenPoint, en monde.
Global Const $CLASS_OBJECT_CATCH_HEAD_X = 7
Global Const $CLASS_OBJECT_CATCH_HEAD_Y = 0

Global Enum _
        $CLASS_OBJECT_STATE_NONE = 0, _
        $CLASS_OBJECT_STATE_ARMED, _ ; lancer decide, l'objet part avec _launch() (issue #1355)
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

; Eleve vise par le lancer : celui qui peut le ramasser en fin de tour.
Global $g_iClassObjectTargetStudent = -1
; Case de la grille de navigation ou git l'objet (-1 : aucun objet).
Global $g_iClassObjectCellX = -1
Global $g_iClassObjectCellY = -1
; Objet de collection passe, tire au lancer (-1 : aucun).
Global $g_iClassObjectItemId = -1
; La cible attrape l'objet au vol (essai #1357) : il vise sa tete et disparait a
; l'arrivee au lieu de se poser au sol. Tire au lancer.
Global $g_bClassObjectCaught = False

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

; Glow bleu de survol, construit a la demande sur la derniere frame de la
; feuille (la seule affichee au sol) puis mis en cache. Le retour visuel du
; ramassage, lui, est porte par James (contour clignotant de sa partition).
Global $g_hClassObjectHoverGlow = 0

;--- API : cycle de vie ------------------------------------------------------

; Solde l'objet et son etat visuel (changement de scene : les minuteurs ne
; tournent qu'en classe). Ne touche pas au drapeau « deja lance ce cours ».
Func ClassroomObject_Reset()
    $g_iClassObjectState = $CLASS_OBJECT_STATE_NONE
    $g_iClassObjectTargetStudent = -1
    $g_iClassObjectCellX = -1
    $g_iClassObjectCellY = -1
    $g_iClassObjectItemId = -1
    $g_bClassObjectCaught = False
    $g_fClassObjectFlightMs = 0
    $g_iClassObjectFrame = 0
    $g_fClassObjectFrameMs = 0
    $g_hClassObjectParticleTimer = 0
    $g_bClassObjectHovered = False
    $g_bClassObjectPickupActive = False
    $g_iClassObjectPickupItemId = -1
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

; Lancer decide, objet pas encore parti (les 500 ms de L_LaunchItem).
Func ClassroomObject_IsArmed()
    Return ($g_iClassObjectState = $CLASS_OBJECT_STATE_ARMED)
EndFunc

; _launch() de L_LaunchItem : l'objet quitte la main du lanceur ($SKS_CALL).
Func ClassroomObject_CbLaunch($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not ClassroomObject_IsArmed() Then Return
    $g_fClassObjectFlightMs = 0
    $g_iClassObjectState = $CLASS_OBJECT_STATE_FLYING
EndFunc

;--- API : lancer ------------------------------------------------------------

; Vrai quand l'action « Passe un truc » a deja ete jouee dans ce cours : elle
; sort alors du pool d'attaques des eleves.
Func ClassroomObject_IsAttackUsedThisCourse()
    Return $g_bClassObjectAttackUsedThisCourse
EndFunc

; Point d'entree de l'attaque « Passe un truc ». L'action est consommee pour le
; cours des qu'elle est jouee, meme si le lancer ne peut pas etre mis en scene
; (pas de cible, objet deja au sol, catalogue vide) : elle ne sera pas retentee.
; Retourne False dans ce cas.
Func ClassroomObject_TryThrow($iAttacker, $iTarget)
    If Not Scene_IsSchool() Then Return False

    $g_bClassObjectAttackUsedThisCourse = True
    If ClassroomObject_IsActive() Then Return False
    If $iAttacker < 0 Or $iAttacker >= UBound($g_aStudents) Then Return False
    If $iTarget < 0 Or $iTarget >= UBound($g_aStudents) Then Return False

    Local $iItemId = ClassroomObject_RollPassedItemId()
    If $iItemId < 0 Then Return False

    Local $iCellX = 0, $iCellY = 0
    ClassroomObject_FindDropCell($iTarget, $iCellX, $iCellY)

    $g_iClassObjectTargetStudent = $iTarget
    $g_iClassObjectCellX = $iCellX
    $g_iClassObjectCellY = $iCellY
    $g_iClassObjectItemId = $iItemId
    ClassroomObject_RefreshWorldPosition(True)
    ; Attrape au vol (essai #1357) : l'objet vise la tete de la cible, pas le sol.
    $g_bClassObjectCaught = StudentAttackRules_IsPassCaught(StudentAttacks_IsActive($iTarget, True), Random(0, 99, 1))
    If $g_bClassObjectCaught Then
        $g_iClassObjectEndX = Int($g_aStudents[$iTarget][$STUDENT_WORLD_X]) + $CLASS_OBJECT_CATCH_HEAD_X - $CLASS_OBJECT_CENTER_IN_FRAME_X
        $g_iClassObjectEndY = Int($g_aStudents[$iTarget][$STUDENT_WORLD_Y]) + $CLASS_OBJECT_CATCH_HEAD_Y - $CLASS_OBJECT_CENTER_IN_FRAME_Y
    EndIf
    $g_iClassObjectStartX = Int($g_aStudents[$iAttacker][$STUDENT_WORLD_X]) + $CLASS_OBJECT_THROW_OFFSET_X
    $g_iClassObjectStartY = Int($g_aStudents[$iAttacker][$STUDENT_WORLD_Y]) + $CLASS_OBJECT_THROW_OFFSET_Y
    $g_iClassObjectWorldX = $g_iClassObjectStartX
    $g_iClassObjectWorldY = $g_iClassObjectStartY
    $g_fClassObjectFlightMs = 0
    $g_iClassObjectFrame = 0
    $g_fClassObjectFrameMs = 0
    $g_iClassObjectState = $CLASS_OBJECT_STATE_ARMED
    ; Couleur du sprite tiree a la creation de l'objet.
    $g_iClassObjectColorIndex = Random(0, UBound($g_aClassObjectTintColors) - 1, 1)

    ; L_LaunchItem de l'original (issue #1138) : 500 ms apres l'annonce de
    ; l'attaque, le lanceur saute, prend une mine surprise, lache « Oops! », et
    ; le vent part avec l'objet (ClassroomObject_CbLaunch, issue #1355).
    ; Attrape au vol : ni mine surprise ni « Oops! ».
    ; Partition parallele des retours de jeu : elle ne retient rien.
    $g_iClassObjectExprThrower = $iAttacker
    GameFeedback_StartParallel(SceneScoreBook_PassObjectThrow($g_bClassObjectCaught), $iAttacker)
    Return True
EndFunc

; L'objet passe (St, methode 4855) : rarete 0 a 3 seulement, chacun au poids de
; sa rarete, triple pour un objet de l'evenement en cours, exclu hors de son
; evenement. Les doublons sont possibles. -1 si le catalogue ne fournit rien.
Func ClassroomObject_RollPassedItemId()
    Return CollectionItems_DrawWeighted($SAR_OBJECT_MIN_RARITY, $SAR_OBJECT_MAX_RARITY, Xmas_GetCurrentItemEvent())
EndFunc

; Case ou tombe l'objet : la premiere case libre autour de la place de la cible,
; dans l'ordre de l'original (L_LaunchItem), et sa propre case en dernier
; recours.
Func ClassroomObject_FindDropCell($iTarget, ByRef $iCellX, ByRef $iCellY)
    NavClass_EnsureGrid()
    Local $iSeatX = 0, $iSeatY = 0
    NavGrid_SeatCell(Int($g_aStudents[$iTarget][$STUDENT_ROW]), Int($g_aStudents[$iTarget][$STUDENT_COL]), $iSeatX, $iSeatY)
    For $i = 0 To $SAR_DROP_SPOT_COUNT - 1
        $iCellX = $iSeatX + $g_aSarDropSpots[$i][0]
        $iCellY = $iSeatY + $g_aSarDropSpots[$i][1]
        If $i = $SAR_DROP_SPOT_COUNT - 1 Then Return
        If Not NavGrid_IsBlocked($iCellX, $iCellY, $NAV_ACTOR_TEACHER) Then Return
    Next
EndFunc

;--- Mise a jour -------------------------------------------------------------

Func ClassroomObject_Update()
    If Not Scene_IsSchool() Then
        If ClassroomObject_IsActive() Then ClassroomObject_Reset()
        ClassroomObject_ClearThrowExpressions()
        Return
    EndIf

    ; Mines surprises : hors du switch, elles survivent a l'atterrissage, le
    ; temps que l'eventail de traits se dissipe.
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
    If $g_bClassObjectCaught Then
        ClassroomObject_Catch()
        Return
    EndIf
    $g_iClassObjectWorldX = $g_iClassObjectEndX
    $g_iClassObjectWorldY = $g_iClassObjectEndY
    ; Au sol, l'affichage est fige sur la derniere frame de l'animation.
    $g_iClassObjectFrame = $CLASS_OBJECT_FRAME_COUNT - 1
    $g_fClassObjectFrameMs = 0
    $g_iClassObjectState = $CLASS_OBJECT_STATE_GROUND
    $g_hClassObjectParticleTimer = 0
    ; p.onEnd de L_LaunchItem (l. 5638) : SBANK.drop01().play().
    Sound_PlaySfx($SCS_SFX_DROP_01)

    ; La cible sursaute (mine surprise, fx.surprise) et 600 ms plus tard tous deux
    ; reprennent leur pose (L_LaunchItem, issue #1138).
    If $g_iClassObjectTargetStudent >= 0 Then
        GameFeedback_StartParallel(SceneScoreBook_PassObjectLand($g_iClassObjectExprThrower), $g_iClassObjectTargetStudent)
    EndIf
    $g_iClassObjectExprThrower = -1
EndFunc

; Arrivee d'un objet attrape au vol (branche « success » de L_LaunchItem, essai
; #1357) : obj.destroy(), drop01 comme a l'atterrissage, puis la cible est
; surprise, sourit et saute. L'objet est perdu : ni deblocage, ni points, rien a
; ramasser ; l'action reste consommee pour le cours.
Func ClassroomObject_Catch()
    Local $iTarget = $g_iClassObjectTargetStudent
    Local $iThrower = $g_iClassObjectExprThrower
    $g_iClassObjectExprThrower = -1
    ClassroomObject_Reset()
    Sound_PlaySfx($SCS_SFX_DROP_01)
    If $iTarget >= 0 And $iTarget < UBound($g_aStudents) Then
        GameFeedback_StartParallel(SceneScoreBook_PassObjectCatch($iThrower), $iTarget)
    ElseIf $iThrower >= 0 Then
        Student_ClearExpression($iThrower)
    EndIf
EndFunc

; Les deux eleves reprennent leur apparence par defaut des que l'eventail de la
; cible s'est dissipe.
Func ClassroomObject_UpdateThrowExpressions()
    If $g_iClassObjectExprThrower < 0 And $g_iClassObjectExprTarget < 0 Then Return
    ; Tant que l'objet n'a pas atterri, l'eventail n'a pas encore ete emis.
    If ClassroomObject_IsFlying() Or ClassroomObject_IsArmed() Then Return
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

; Avancee d'un tour : si l'eleve vise est actif, il va ramasser l'objet ou qu'il
; soit -- meme s'il a change de place entre-temps (Solver, methode 4792). Sinon
; l'objet reste au sol jusqu'au tour suivant. Sans effet quand James est deja en
; train de le ramasser.
Func ClassroomObject_OnTurnAdvance($iTurnCount)
    If $iTurnCount <= 0 Then Return
    If Not ClassroomObject_IsOnGround() Then Return
    If $g_bClassObjectPickupActive Then Return

    Local $iStudent = $g_iClassObjectTargetStudent
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    ; Endormi, KO, Tétanisé, invisible : il ne se baisse pas pour ramasser.
    If Not StudentAttacks_IsActive($iStudent, True) Then Return
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return

    ; L_GrabItem de l'original (issue #1138) : il baisse les yeux, « Hop ! », et
    ; l'objet disparait (SceneScore_CbGrabObject). D'ici la, ni James ni un
    ; second tour ne le ramassent.
    $g_bClassObjectPickupActive = True
    GameFeedback_Enqueue(SceneScoreBook_StudentGrabItem(), $iStudent)
EndFunc

;--- Persistance -------------------------------------------------------------
; Champs : action deja jouee ce cours | objet au sol (0/1) | case X | case Y |
; objet de collection passe | eleve vise | index de couleur | objet confisque ce
; cours (-1 = aucun) | points rapportes.
; La POSITION MONDE n'est pas stockee : seule la case l'est, et la position est
; recalculee au chargement. Un objet EN VOL est sauvegarde comme deja pose sur sa
; case d'arrivee : la parabole n'a pas de sens a la reprise. S'il doit etre
; attrape au vol (essai #1357), il est sauvegarde comme absent.
; L'objet confisque voyage ici (et non dans une colonne dediee) : c'est un etat
; du cours en cours, au meme titre que l'action deja jouee (US #781).

Func ClassroomObject_Serialize()
    ; Un objet attrape au vol ne touchera jamais le sol : rien a reprendre.
    Local $bOnGround = ((ClassroomObject_IsActive() And $g_iClassObjectItemId >= 0 And Not $g_bClassObjectCaught) ? 1 : 0)

    Return Int($g_bClassObjectAttackUsedThisCourse <> 0) & "|" & $bOnGround & "|" & _
            Int($g_iClassObjectCellX) & "|" & Int($g_iClassObjectCellY) & "|" & _
            Int($g_iClassObjectItemId) & "|" & Int($g_iClassObjectTargetStudent) & "|" & _
            Int($g_iClassObjectColorIndex) & "|" & _
            Int($g_iMissionEndConfiscatedItemId) & "|" & Int($g_iMissionEndConfiscatedPoints) & "|" & _
            Int($g_iMissionEndCraftedItemId)
EndFunc

Func ClassroomObject_Deserialize($sData)
    ClassroomObject_Reset()
    $g_bClassObjectAttackUsedThisCourse = False

    Local $aFields = StringSplit(String($sData), "|", $STR_NOCOUNT)
    If UBound($aFields) < 9 Then Return False

    $g_bClassObjectAttackUsedThisCourse = (Int($aFields[0]) <> 0)
    ; Objet confisque ce cours : le bilan doit le reafficher apres un
    ; relancement, y compris quand plus rien ne traine au sol (US #781).
    ; 10e champ (objet assemble, issue #1401) absent des etats plus anciens.
    MissionEnd_SetConfiscatedItem(Int($aFields[7]), Int($aFields[8]), (UBound($aFields) > 9) ? Int($aFields[9]) : -1)
    If Int($aFields[1]) = 0 Then Return True
    If Int($aFields[4]) < 0 Then Return False

    $g_iClassObjectCellX = Int($aFields[2])
    $g_iClassObjectCellY = Int($aFields[3])
    $g_iClassObjectItemId = Int($aFields[4])
    $g_iClassObjectTargetStudent = Int($aFields[5])
    $g_iClassObjectColorIndex = Int($aFields[6])
    ; Au sol : derniere frame figee, comme apres un atterrissage.
    $g_iClassObjectFrame = $CLASS_OBJECT_FRAME_COUNT - 1
    $g_iClassObjectState = $CLASS_OBJECT_STATE_GROUND
    Return True
EndFunc

; Recalcule la position monde depuis la case stockee : appele a chaque recalcul
; des places (Scene_RefreshStudentSeatWorldPositions) et au lancer ($bForce : la
; position d'arrivee du vol). Comme l'original (iso.DroppedObject) : l'objet se
; pose en (0.8, 0.3) dans sa case, et son dessin est centre 2 px au-dessus des
; pieds de ce point (tuile 16 x 16 centree en x, posee 15 px sous le point iso,
; pieds a 24 px, pixels de l'objet centres sur la ligne 7). Il se trie en
; profondeur sur ce meme point.
Func ClassroomObject_RefreshWorldPosition($bForce = False)
    If Not $bForce And Not ClassroomObject_IsOnGround() Then Return True
    If $g_iClassObjectCellX < 0 And $g_iClassObjectCellY < 0 Then Return False

    NavClass_EnsureGrid()
    Local $fFeetX = 0, $fFeetY = 0
    NavClass_CaseToFeet($g_iClassObjectCellX - 0.5 + $CLASS_OBJECT_IN_CASE_XR, _
            $g_iClassObjectCellY - 0.5 + $CLASS_OBJECT_IN_CASE_YR, $fFeetX, $fFeetY)
    Local $iWorldX = Round($fFeetX) - $CLASS_OBJECT_CENTER_IN_FRAME_X
    Local $iWorldY = Round($fFeetY) - $CLASS_OBJECT_CENTER_ABOVE_FEET - $CLASS_OBJECT_CENTER_IN_FRAME_Y

    $g_iClassObjectEndX = $iWorldX
    $g_iClassObjectEndY = $iWorldY
    $g_iClassObjectDepthY = Round($fFeetY) + $CLASS_OBJECT_DEPTH_FEET_OFFSET
    If Not $bForce Then
        $g_iClassObjectWorldX = $iWorldX
        $g_iClassObjectWorldY = $iWorldY
    EndIf
    Return True
EndFunc

; Fin de chargement d'une sauvegarde : la salle active est definitive. Case
; introuvable : l'objet est perdu, l'action reste consommee pour le cours.
Func ClassroomObject_FinalizeLoadedState()
    If Not ClassroomObject_RefreshWorldPosition() Then ClassroomObject_Reset()
EndFunc

;--- Survol / clic -----------------------------------------------------------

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

; L'infobulle « Ramasser et confisquer » de l'original (setClick(..., Tx.PickUp),
; issue #1286) : tant que l'objet est survole et ramassable.
Func ClassroomObject_IsHoverTipVisible()
    Return ($g_bClassObjectHovered And Not $g_bClassObjectPickupActive)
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
    ; L'objet a ete tire au lancer (St, methode 4855, issue #1214).
    $g_iClassObjectPickupItemId = $g_iClassObjectItemId
    $g_bClassObjectPickupActive = True
    $g_bClassObjectHovered = False
    Hud_ClearSelection()
    ActionLock_OnActionSent()

    ; TAction.Grab de l'original (issue #1352) : la marche, le geste, l'objet qui
    ; quitte le sol (ClassroomObject_CbGrab), le commentaire, le retour au tableau.
    Local $aSteps = SceneScore_BuildTeacherGrab($g_iClassObjectPickupItemId)
    TeacherCutscene_Start($aSteps, "ClassroomObject_OnPickupCutsceneEnd")
EndFunc

; Resolveur du moteur de cinematique : le point d'arret de James sur la case de
; l'objet, en coordonnees PIEDS.
Func ClassroomObject_ResolveWalkPath($iArg1 = 0, $iArg2 = 0)
    #forceref $iArg1, $iArg2
    Local $aEmpty[0][2]
    If $g_iClassObjectCellX < 0 And $g_iClassObjectCellY < 0 Then Return $aEmpty
    Local $iStandX = 0, $iStandY = 0
    ClassroomObject_GetPickupStandPoint($iStandX, $iStandY)
    Local $aPath[1][2] = [[$iStandX, $iStandY]]
    Return $aPath
EndFunc

; Case ou git l'objet (obj.getPoint()). False sans objet au sol.
Func ClassroomObject_GetCell(ByRef $iX, ByRef $iY)
    If $g_iClassObjectCellX < 0 And $g_iClassObjectCellY < 0 Then Return False
    $iX = $g_iClassObjectCellX
    $iY = $g_iClassObjectCellY
    Return True
EndFunc

; Point ou James s'arrete pour ramasser : la case ou git l'objet, a sa position
; dans la case.
Func ClassroomObject_GetPickupStandPoint(ByRef $iStandX, ByRef $iStandY)
    Local $fWx = 0, $fWy = 0
    NavClass_TeacherCellFeet($g_iClassObjectCellX, $g_iClassObjectCellY, $fWx, $fWy)
    $iStandX = Round($fWx)
    $iStandY = Round($fWy)
EndFunc
; obj.destroy() de la partition du ramassage ($SKS_CALL, donc joue meme quand la
; cinematique est soldee d'un coup) : l'objet quitte le sol (les particules
; cessent avec lui) et le deblocage est persiste. Le ramassage rapporte aussi
; des points d'assistant (US #781).
Func ClassroomObject_CbGrab($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iClassObjectPickupItemId >= 0 Then
        CollectionItems_Unlock($g_iClassObjectPickupItemId)
        ; Points de confiscation : rarete + 1 (commun = 1 pt, legendaire = 6).
        ; Credites tout de suite : un palier d'assistant peut donc tomber en
        ; plein cours, le bilan l'annonce alors dans « Prochain assistant ».
        Local $iPoints = CollectionItems_GetConfiscationPoints($g_iClassObjectPickupItemId)
        AssistantUnlock_AddPoints($iPoints)
        ; Objet assemble complete par cette confiscation (issue #1401) : le
        ; bilan l'annonce sous l'objet confisque.
        MissionEnd_SetConfiscatedItem($g_iClassObjectPickupItemId, $iPoints, CollectionItems_GetLastCrafted())
    EndIf
    $g_iClassObjectState = $CLASS_OBJECT_STATE_NONE
    $g_iClassObjectTargetStudent = -1
    $g_hClassObjectParticleTimer = 0
    ; Persiste tout de suite (objet confisque + points gagnes) : le bilan doit
    ; les retrouver meme si le joueur relance le jeu avant la prochaine
    ; sauvegarde complete.
    Save_PersistItemPickup()
EndFunc

; Fin de la mise en scene : James est revenu au tableau et le ramassage a
; consomme son action du tour. La scene est rangee (pose, clignotement).
Func ClassroomObject_OnPickupCutsceneEnd()
    SceneScore_End()
    $g_bClassObjectPickupActive = False
    $g_iClassObjectPickupItemId = -1
    ClassroomObject_Reset()
    Teacher_StopSpecialAnimation()
    Scene_AdjustTurnElapsed(1)
EndFunc

;--- Rendu -------------------------------------------------------------------

; Profondeur de l'objet au sol : celle d'un acteur debout sur sa case (pieds +
; $CLASS_OBJECT_DEPTH_FEET_OFFSET), juste derriere James quand il vient le
; ramasser (Render_GetTeacherDepthY : pieds + 4).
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
    ; visuel passe alors sur James, le fx.blink de sa partition).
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
    ; Copie PARGB (issue #1039).
    _GDIPlus_GraphicsDrawImageRect($hGraphics, Render_GetGlowBlitBitmap($hGlowBitmap), $iScreenX, $iScreenY, _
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
        ; Glow passe par le cache des copies fondues (issue #1077).
        Render_DisposeGlowBitmap($g_hClassObjectHoverGlow)
        $g_hClassObjectHoverGlow = 0
    EndIf
EndFunc

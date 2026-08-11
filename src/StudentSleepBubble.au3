#include-once

; ============================================================================
; Bulle de sommeil des eleves endormis (US #818)
; ----------------------------------------------------------------------------
; Un eleve qui porte l'etat « Endormi » ($STUDENT_ETAT_ID_ASLEEP) affiche une
; bulle animee par-dessus sa bouche, sur le meme principe que celle d'Einstein
; en salle des profs (#687) : meme feuille de 3 frames de 12x8 et meme timeline.
;
; Deux points de conception :
;  - L'effet GAGNE SUR TOUT, comme l'etat KO : la bulle est dessinee APRES le
;    tri de profondeur de la classe, donc aucune table ni animation (hop de
;    « Enseigner », expression forcee, cinematique) ne peut la masquer. Seul le
;    KO l'emporte sur elle : un eleve KO n'affiche jamais de bulle.
;  - Elle n'est PAS cuite dans le composite de table (cache #226/#737) : elle
;    s'anime par frame et salirait sinon le composite de sa table a chaque
;    frame. Elle se dessine donc en direct, par-dessus le composite deja blitte.
;
; L'endormissement lui-meme (transition, cf. State_NotifyStateApplied) seme 6
; « z » en texte tap au-dessus de la tete et joue l'effet `bubbles` a hauteur
; des bras.
; ============================================================================

; Feuille assets/images/gfx/bulle.png : 3 frames de 12x8 ($ASSET_BUBBLE, et sa
; version pre-miroir $ASSET_BUBBLE_FLIP pour un eleve dont la tete est tournee).
Global Const $SLEEP_BUBBLE_FRAME_W = 12
Global Const $SLEEP_BUBBLE_FRAME_H = 8
Global Const $SLEEP_BUBBLE_FRAME_COUNT = 3
; --- Reglages d'ancrage (unites monde, relatives a l'ancre de l'eleve) -------
; L'eleve regarde a gauche par defaut : la bulle est calee sur le bord droit de
; sa bouche (couche dessinee en $STUDENT_LAYER_MOUTH_OFFSET_X/_Y, 7x5) et
; grossit vers l'exterieur du visage. Ces deux valeurs sont les seules a toucher
; pour recaler la bulle ; l'axe du miroir (tete tournee) est $STUDENT_HEAD_WIDTH.
Global Const $SLEEP_BUBBLE_OFFSET_X = -5
Global Const $SLEEP_BUBBLE_OFFSET_Y = 3

; Decalage de phase applique a l'animation, par indice d'eleve : deux dormeurs
; voisins ne pulsent pas en synchro (meme idee que les frames de pieds).
Global Const $SLEEP_BUBBLE_PHASE_STEP_MS = 370

; --- Endormissement : « z » en texte tap ------------------------------------
Global Const $SLEEP_BUBBLE_Z_COUNT = 6
Global Const $SLEEP_BUBBLE_Z_INTERVAL_MS = 150
Global Const $SLEEP_BUBBLE_Z_SCATTER = 3
Global Const $SLEEP_BUBBLE_Z_RGB = 0xFFFFFF ; cf. $COLOR_WHITE (les taps prennent du RGB)
Global Const $SLEEP_BUBBLE_Z_RISE_Y = -4    ; monde, au-dessus du point de tete

; --- Endormissement : effet `bubbles` a hauteur des bras --------------------
; Offsets monde ajoutes a l'ancre eleve de Gfx (tete, centree horizontalement) :
; les bras occupent (-3, 0)-(14, 19) dans le sprite, leur centre tombe donc ~8
; unites sous cette ancre.
Global Const $SLEEP_BUBBLE_FX_ARMS_OFFSET_X = 0
Global Const $SLEEP_BUBBLE_FX_ARMS_OFFSET_Y = 8

; Horloge de l'animation, demarree paresseusement au premier dessin : la bulle
; boucle sans fin tant que l'eleve dort, aucun etat par eleve n'est necessaire.
Global $g_hSleepBubbleTimer = 0

; Index de frame courant de la boucle, selon la meme timeline que la bulle
; d'Einstein (index de frame 0-based ; duree de maintien en ms) :
; 1|150, 2|150, 3|1500, 2|150, 1|500, puis boucle.
Func SleepBubble_GetFrameIndex($fElapsedMs)
    Local $aSeq[5][2] = [[0, 150], [1, 150], [2, 1500], [1, 150], [0, 500]]
    Local $iTotalMs = 0
    For $i = 0 To UBound($aSeq) - 1
        $iTotalMs += $aSeq[$i][1]
    Next
    If $iTotalMs <= 0 Then
        Return 0
    EndIf

    Local $iElapsed = Mod(Int($fElapsedMs), $iTotalMs)
    Local $iAcc = 0
    For $i = 0 To UBound($aSeq) - 1
        $iAcc += $aSeq[$i][1]
        If $iElapsed < $iAcc Then
            Return $aSeq[$i][0]
        EndIf
    Next
    Return 0
EndFunc

; Bulle visible pour cet eleve ? KO > endormi (« insensible a tout », cf.
; Student_GetCurrentEyesId), et un eleve qui n'est pas dans la salle (retard,
; exclusion, toilettes) n'est de toute facon pas dessine.
Func SleepBubble_IsVisibleFor($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If StudentAttacks_StudentHasEtat($iStudent, $STUDENT_ETAT_ID_KO) Then
        Return False
    EndIf
    If Student_IsLate($iStudent) Or Student_IsExcluded($iStudent) Or Student_IsAtToilet($iStudent) Then
        Return False
    EndIf
    Return True
EndFunc

; Passe de dessin des bulles, appelee une fois par frame apres le tri de
; profondeur de la classe. Un seul balayage de $g_aStudentActiveStates (etats de
; tous les eleves confondus) plutot qu'un State_FindActiveStateIndex par eleve :
; a ~24 eleves et 500 FPS vises, la difference est mesurable.
Func SleepBubble_Draw()
    If $g_aAssets[$ASSET_BUBBLE] = 0 Then
        Return
    EndIf
    Local $iCount = UBound($g_aStudentActiveStates)
    If $iCount = 0 Then
        Return
    EndIf

    If $g_hSleepBubbleTimer = 0 Then
        $g_hSleepBubbleTimer = TimerInit()
    EndIf
    Local $fNowMs = TimerDiff($g_hSleepBubbleTimer)

    For $i = 0 To $iCount - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) <> $STUDENT_ETAT_ID_ASLEEP Then
            ContinueLoop
        EndIf
        Local $iStudent = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        If Not SleepBubble_IsVisibleFor($iStudent) Then
            ContinueLoop
        EndIf
        SleepBubble_DrawForStudent($iStudent, $fNowMs + ($iStudent * $SLEEP_BUBBLE_PHASE_STEP_MS))
    Next
EndFunc

; Une bulle, ancree a la bouche de l'eleve. Tete tournee (US #741) : feuille
; pre-miroir et ancre symetrique autour du centre de la tete, la bulle grossit
; alors vers la droite.
Func SleepBubble_DrawForStudent($iStudent, $fElapsedMs)
    Local $iAsset = $ASSET_BUBBLE
    Local $iOffsetX = $SLEEP_BUBBLE_OFFSET_X
    If Student_IsHeadTurned($iStudent) Then
        If $g_aAssets[$ASSET_BUBBLE_FLIP] = 0 Then
            Return
        EndIf
        $iAsset = $ASSET_BUBBLE_FLIP
        $iOffsetX = $STUDENT_HEAD_WIDTH - $SLEEP_BUBBLE_OFFSET_X - $SLEEP_BUBBLE_FRAME_W
    EndIf

    Local $iWorldX = $g_aStudents[$iStudent][$STUDENT_WORLD_X] + $iOffsetX
    Local $iWorldY = $g_aStudents[$iStudent][$STUDENT_WORLD_Y] + $SLEEP_BUBBLE_OFFSET_Y
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf

    Local $iSrcX = SleepBubble_GetFrameIndex($fElapsedMs) * $SLEEP_BUBBLE_FRAME_W
    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], _
            $iSrcX, 0, $SLEEP_BUBBLE_FRAME_W, $SLEEP_BUBBLE_FRAME_H, _
            Render_WorldToScreenX($iWorldX), Render_WorldToScreenY($iWorldY), _
            Render_ScaledSize($SLEEP_BUBBLE_FRAME_W), Render_ScaledSize($SLEEP_BUBBLE_FRAME_H))
EndFunc

; Feedback d'endormissement, joue une seule fois a la POSE de l'etat (et non a
; chaque rafraichissement de sa duree, cf. State_AddActiveState) : 6 « z » en
; texte tap au-dessus de la tete, espaces de 150 ms comme le ronflement
; d'Einstein, et l'effet de particules `bubbles` a hauteur des bras.
Func SleepBubble_SpawnFallAsleepVfx($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Gfx_PlayAtStudent($TCS_GFX_BUBBLES, $iStudent, $SLEEP_BUBBLE_FX_ARMS_OFFSET_X, $SLEEP_BUBBLE_FX_ARMS_OFFSET_Y)

    Local $sText = L10n_Get("StudentSleepZ")
    If $sText = "" Then
        Return
    EndIf

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Student_GetHeadScreenPoint($iStudent, $iHeadX, $iHeadY) Then
        Return
    EndIf
    $iHeadY += Render_ScaledOffset($SLEEP_BUBBLE_Z_RISE_Y)

    For $i = 0 To $SLEEP_BUBBLE_Z_COUNT - 1
        Local $iX = $iHeadX + Render_ScaledOffset(Random(-$SLEEP_BUBBLE_Z_SCATTER, $SLEEP_BUBBLE_Z_SCATTER, 1))
        Local $iY = $iHeadY + Render_ScaledOffset(Random(-$SLEEP_BUBBLE_Z_SCATTER, $SLEEP_BUBBLE_Z_SCATTER, 1))
        Local $fDelay = ($i * $SLEEP_BUBBLE_Z_INTERVAL_MS) / 1000
        Teacher_SpawnTapText($iX, $iY, $sText, $SLEEP_BUBBLE_Z_RGB, $fDelay, -1, _
                $TCS_TAP_TEXT_FONT_SIZE, $STUDENT_TAP_TEXT_RISE_PX, $STUDENT_TAP_TEXT_LIFE_MS)
    Next
EndFunc

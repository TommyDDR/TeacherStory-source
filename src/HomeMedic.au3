#include-once
#include <GDIPlus.au3>

; ============================================================================
; Visite de l'infirmiere en arret maladie (issue #1151)
; ----------------------------------------------------------------------------
; Manager.hx l. 1277 (cas Home avec sick) : a chaque arrivee a la maison en
; arret maladie, apres une crise de nerfs comme apres un arret volontaire, une
; infirmiere (iso.Medic, lib.Infirmiere) vient prendre la temperature de James
; alite, lui prescrit du repos et repart. L'original la joue A CHAQUE FOIS (son
; « TODO gerer cinematique deja vue » est suivi d'un if( true )), donc aussi au
; rechargement d'une sauvegarde en arret maladie : la page maison se recharge.
;
; Pendant tout l'alitement, la boucle sick.wav (SndSickLoop) tourne sur le canal
; musique a la place de la musique. La musique de la maison ne repart qu'en fin
; de visite (music.playLoop()), PAR-DESSUS la boucle, que l'original ne coupe
; qu'au reveil (skipChrono, l. 1448 : music.stop(); ambiantLoop.stop()).
;
; Trois morceaux :
;   - la scene : une cinematique (TeacherCutscene) dont la partition vit dans
;     SceneScoreBook.au3 (SceneScoreBook_MedicVisit) et pilote l'infirmiere par
;     les $SKS_CALL HomeMedic_Cb* ci-dessous ;
;   - l'acteur : pose (feuille generee par tools/build_medic_sheet.au3), pull
;     animes, bouche qui parle, bulle, visibilite ;
;   - le thermometre de James (Teacher.setThermometer), lu par RenderTeacher.au3.
; Les choix purs sont dans HomeMedicRules.au3. Rien n'est persiste.
; ============================================================================

; Bulle de l'infirmiere : Iso.ambiant(str, left = true) de l'original, a GAUCHE
; d'elle, pointeur sur le bord droit. Pointe a 16 px a gauche du point de son
; Iso (spr.x = -w - 20, pointe 4 px plus loin) ; la bulle monte depuis la
; pointe, qui est a 10 px de son bas (ay = h - 10). Unites monde.
; Hauteur : a celle de sa tete sur la feuille (yeux a la ligne 10 de la case,
; origine a la ligne 6) ; le headY = 20 de iso/Medic.hx, pris tel quel, tombait
; au niveau de ses hanches (retour de jeu, issue #1179).
Global Const $MEDIC_BUBBLE_TIP_DX = -16
Global Const $MEDIC_BUBBLE_TIP_DY = 4
Global Const $MEDIC_BUBBLE_POINTER_FROM_BOTTOM = 10
; Calage de l'infirmiere sur le lit de James (retour de jeu, issue #1177).
Global Const $MEDIC_DRAW_NUDGE_X = -4
Global Const $MEDIC_DRAW_NUDGE_Y = 2
; m.fl_visible = false : Iso.applyVisibility fond l'alpha a 0 lineairement en
; 250 ms ; le pull en cours continue pendant le fondu.
Global Const $MEDIC_HIDE_FADE_MS = 250

;--- Etat de la scene ---------------------------------------------------------

; Visite jouee pour cette arrivee a la maison (remis a faux en quittant la
; maison ou l'arret maladie).
Global $g_bHomeMedicVisitDone = False
Global $g_bHomeMedicVisitRunning = False
; La musique de scene est retenue par la visite (de l'arrivee a music.playLoop).
Global $g_bHomeMedicHoldsMusic = False
; Le thermometre de James (calque _thermo du clip « malade ») : visible a
; l'arrivee, retire par l'infirmiere.
Global $g_bHomeMedicThermometer = True

;--- Etat de l'acteur ---------------------------------------------------------

Global $g_bHomeMedicActive = False      ; cree et pas encore detruit
Global $g_bHomeMedicVisible = False     ; fl_visible
; Fondu de disparition en cours (ms restantes, 0 = aucun).
Global $g_fHomeMedicHideLeftMs = 0
Global $g_iHomeMedicAnim = 0
Global $g_fHomeMedicAnimMs = 0
; Pull courant et son tween (Iso.pull, courbe TBurnIn).
Global $g_fHomeMedicPullX = 0
Global $g_fHomeMedicPullY = 0
Global $g_fHomeMedicPullFromX = 0
Global $g_fHomeMedicPullFromY = 0
Global $g_fHomeMedicPullToX = 0
Global $g_fHomeMedicPullToY = 0
Global $g_iHomeMedicPullMs = 0
Global $g_fHomeMedicPullElapsedMs = 0
; Parole : bulle, « talking » et bouche.
Global $g_sHomeMedicSayText = ""
Global $g_fHomeMedicSayLeftMs = 0
Global $g_fHomeMedicTalkLeftMs = 0
Global $g_iHomeMedicMouth = 0
Global $g_fHomeMedicMouthLeftMs = 0
; Etapes de chaque pose, lues une fois dans MedicClipsData.au3.
Global $g_aHomeMedicClipSteps[0]

;--- Scene ----------------------------------------------------------------------

; Avant Sound_UpdateSceneMusic, chaque frame : en arret maladie a la maison, la
; musique se tait tant que la visite n'a pas relance music.playLoop() -- des la
; premiere frame, pour qu'aucune mesure de la musique ne passe avant la scene.
Func HomeMedic_SyncMusic()
    Local $bSick = HomeMedic_IsSickAtHome()
    If $bSick And Not $g_bHomeMedicVisitDone Then
        If Not $g_bHomeMedicHoldsMusic Then
            $g_bHomeMedicHoldsMusic = True
            Sound_HoldSceneMusic()
        EndIf
        Return
    EndIf
    If $g_bHomeMedicHoldsMusic Then HomeMedic_ReleaseMusic()
EndFunc

; Chaque frame (Game_Update) : declenche la visite, avance l'acteur, et range
; tout en quittant la maison ou l'arret maladie.
Func HomeMedic_Update()
    If Not HomeMedic_IsSickAtHome() Then
        HomeMedic_Leave()
        Return
    EndIf
    If Not $g_bHomeMedicVisitDone And Not $g_bHomeMedicVisitRunning And HomeMedic_CanStartVisit() Then
        HomeMedic_StartVisit()
    EndIf
    HomeMedic_Tick($g_tEngine[$ENGINE_DELTA_MS])
EndFunc

Func HomeMedic_IsSickAtHome()
    Return Scene_IsHome() And Mission_IsCurrentSceneSickLeave()
EndFunc

; La scene attend que la maison soit montree : aucune autre cinematique (le fondu
; d'entree de l'arret volontaire), aucun ecran par-dessus (bilan de la crise).
Func HomeMedic_CanStartVisit()
    If TeacherCutscene_IsActive() Then Return False
    If Game_IsMusicBlocked() Then Return False
    Return True
EndFunc

; lockActions : de l'arrivee a la fin de la visite, « Se lever ! » attend.
Func HomeMedic_IsLockingActions()
    If Not HomeMedic_IsSickAtHome() Then Return False
    Return $g_bHomeMedicVisitRunning Or Not $g_bHomeMedicVisitDone
EndFunc

Func HomeMedic_StartVisit()
    $g_bHomeMedicVisitRunning = True
    $g_bHomeMedicThermometer = True
    HomeMedic_Spawn()
    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    ; James reste alite pendant la scene (la regle de rendu de l'arret maladie
    ; s'efface sous une cinematique, cf. Render_DrawTeacherSprite).
    SceneScore_AddStep($aSteps, $iRow, $TCS_SPRITE_OVERRIDE, $ASSET_JAMES_MALADE)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_MedicVisit")
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "HomeMedic_OnVisitEnd")
EndFunc

; Fin de la cinematique (lockActions = false). Filets : l'infirmiere detruite et
; la musique rendue, meme si la partition a ete coupee avant ses derniers pas.
Func HomeMedic_OnVisitEnd()
    SceneScore_End()
    Teacher_StopSpecialAnimation()
    $g_bHomeMedicVisitRunning = False
    $g_bHomeMedicVisitDone = True
    $g_bHomeMedicThermometer = False
    HomeMedic_Despawn()
    HomeMedic_ReleaseMusic()
EndFunc

; Hors de la maison en arret maladie : la scene et l'acteur sont ranges, la
; boucle sick.wav se tait et la prochaine arrivee rejouera la visite.
Func HomeMedic_Leave()
    If $g_bHomeMedicVisitRunning Then $g_bHomeMedicVisitRunning = False
    HomeMedic_Despawn()
    If $g_bHomeMedicHoldsMusic Then HomeMedic_ReleaseMusic()
    Sound_StopAmbientLoop()
    $g_bHomeMedicVisitDone = False
    $g_bHomeMedicThermometer = True
EndFunc

Func HomeMedic_ReleaseMusic()
    If Not $g_bHomeMedicHoldsMusic Then Return
    $g_bHomeMedicHoldsMusic = False
    Sound_ReleaseSceneMusic()
EndFunc

; Le thermometre de James : vrai tant que l'infirmiere ne l'a pas retire.
Func HomeMedic_IsThermometerShown()
    Return $g_bHomeMedicThermometer
EndFunc

;--- Cibles des $SKS_CALL de la partition (quatre arguments) -------------------

; ambiantLoop.playLoop() : sick.wav sur le canal musique.
Func HomeMedic_CbSickLoop($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlayAmbientLoop($MEDIC_SICK_LOOP)
EndFunc

; ambiantLoop.stop() du reveil (skipChrono).
Func HomeMedic_CbStopSickLoop($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_StopAmbientLoop()
EndFunc

; m.setAnim(k).
Func HomeMedic_CbAnim($iAnim = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    HomeMedic_SetAnim(Int($iAnim))
EndFunc

; t.setThermometer(b).
Func HomeMedic_CbThermometer($iShown = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bHomeMedicThermometer = (Int($iShown) <> 0)
EndFunc

; m.ambiant(tg.groupe()) : une replique tiree d'un groupe de random.txt
; ("" = m.ambiant() : la bulle s'efface).
Func HomeMedic_CbSayRandom($sGroup = "", $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If String($sGroup) = "" Then
        HomeMedic_Say("")
        Return
    EndIf
    HomeMedic_Say(L10n_Random(String($sGroup)))
EndFunc

; m.ambiant(str) avec un texte litteral (« ... »).
Func HomeMedic_CbSayText($sText = "", $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    HomeMedic_Say(String($sText))
EndFunc

; m.pull(dx, dy, ms).
Func HomeMedic_CbPull($fDx = 0, $fDy = 0, $iMs = 0, $iArg4 = 0)
    HomeMedic_Pull(Number($fDx), Number($fDy), Int($iMs))
EndFunc

; m.fl_visible = false : fondu lineaire de $MEDIC_HIDE_FADE_MS, la bulle part
; avec elle.
Func HomeMedic_CbHide($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bHomeMedicVisible Then Return
    If Anim_IsMuted() Then
        $g_bHomeMedicVisible = False
        Return
    EndIf
    $g_fHomeMedicHideLeftMs = $MEDIC_HIDE_FADE_MS
EndFunc

; m.destroy().
Func HomeMedic_CbDestroy($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    HomeMedic_Despawn()
EndFunc

; gameStarted = true; music.playLoop() : la musique de la maison repart,
; par-dessus la boucle sick.wav.
Func HomeMedic_CbMusicStart($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bHomeMedicVisitDone = True
    HomeMedic_ReleaseMusic()
EndFunc

;--- Acteur ---------------------------------------------------------------------

; new iso.Medic() ; m.setPos(1, 4) ; m.pull(0.2, -0.4) : pose « stand ».
Func HomeMedic_Spawn()
    HomeMedic_EnsureClipSteps()
    $g_bHomeMedicActive = True
    $g_bHomeMedicVisible = True
    $g_fHomeMedicHideLeftMs = 0
    $g_fHomeMedicPullX = $MEDIC_START_PULL_X
    $g_fHomeMedicPullY = $MEDIC_START_PULL_Y
    $g_iHomeMedicPullMs = 0
    $g_sHomeMedicSayText = ""
    $g_fHomeMedicSayLeftMs = 0
    $g_fHomeMedicTalkLeftMs = 0
    $g_iHomeMedicMouth = 0
    $g_fHomeMedicMouthLeftMs = 0
    HomeMedic_SetAnim($MEDIC_ANIM_STAND)
EndFunc

Func HomeMedic_Despawn()
    $g_bHomeMedicActive = False
    $g_bHomeMedicVisible = False
    $g_fHomeMedicHideLeftMs = 0
    $g_sHomeMedicSayText = ""
    $g_fHomeMedicTalkLeftMs = 0
    $g_iHomeMedicPullMs = 0
EndFunc

Func HomeMedic_IsActive()
    Return $g_bHomeMedicActive
EndFunc

; Un pull ou une bulle encore en cours : avances par Anim_StepStaging quand les
; animations sont coupees (touche A).
Func HomeMedic_IsBusy()
    If Not $g_bHomeMedicActive Then Return False
    Return ($g_iHomeMedicPullMs > 0) Or ($g_sHomeMedicSayText <> "") Or ($g_fHomeMedicHideLeftMs > 0)
EndFunc

; mc.gotoAndStop(k) : le clip de la pose repart de sa premiere image ; la bouche
; (_sub._sub) est arretee.
Func HomeMedic_SetAnim($iAnim)
    If $iAnim < 0 Or $iAnim >= $MEDIC_CLIP_COUNT Then Return
    $g_iHomeMedicAnim = $iAnim
    $g_fHomeMedicAnimMs = 0
EndFunc

; Iso.pull(dx, dy, ms) : le tween precedent est termine la ou il en est, le
; nouveau part de la valeur courante.
Func HomeMedic_Pull($fDx, $fDy, $iMs)
    If $iMs <= 0 Then
        $g_fHomeMedicPullX = $fDx
        $g_fHomeMedicPullY = $fDy
        $g_iHomeMedicPullMs = 0
        Return
    EndIf
    $g_fHomeMedicPullFromX = $g_fHomeMedicPullX
    $g_fHomeMedicPullFromY = $g_fHomeMedicPullY
    $g_fHomeMedicPullToX = $fDx
    $g_fHomeMedicPullToY = $fDy
    $g_iHomeMedicPullMs = $iMs
    $g_fHomeMedicPullElapsedMs = 0
EndFunc

; Iso.ambiant(str) : bulle et « talking » ; ambiant() les efface.
Func HomeMedic_Say($sText)
    If $sText = "" Or Anim_IsMuted() Then
        $g_sHomeMedicSayText = ""
        $g_fHomeMedicSayLeftMs = 0
        $g_fHomeMedicTalkLeftMs = 0
        Return
    EndIf
    $g_sHomeMedicSayText = $sText
    $g_fHomeMedicSayLeftMs = HomeMedicRules_BubbleMs($sText)
    $g_fHomeMedicTalkLeftMs = HomeMedicRules_TalkMs($sText)
EndFunc

; Avance l'acteur de $fDeltaMs : image de la pose, pull, bulle et bouche
; (Medic.update).
Func HomeMedic_Tick($fDeltaMs)
    If Not $g_bHomeMedicActive Then Return
    $g_fHomeMedicAnimMs += $fDeltaMs

    If $g_fHomeMedicHideLeftMs > 0 Then
        $g_fHomeMedicHideLeftMs -= $fDeltaMs
        If $g_fHomeMedicHideLeftMs <= 0 Then
            $g_fHomeMedicHideLeftMs = 0
            $g_bHomeMedicVisible = False
        EndIf
    EndIf

    If $g_iHomeMedicPullMs > 0 Then
        $g_fHomeMedicPullElapsedMs += $fDeltaMs
        $g_fHomeMedicPullX = HomeMedicRules_PullAt($g_fHomeMedicPullFromX, $g_fHomeMedicPullToX, $g_iHomeMedicPullMs, $g_fHomeMedicPullElapsedMs)
        $g_fHomeMedicPullY = HomeMedicRules_PullAt($g_fHomeMedicPullFromY, $g_fHomeMedicPullToY, $g_iHomeMedicPullMs, $g_fHomeMedicPullElapsedMs)
        If $g_fHomeMedicPullElapsedMs >= $g_iHomeMedicPullMs Then $g_iHomeMedicPullMs = 0
    EndIf

    If $g_sHomeMedicSayText <> "" Then
        $g_fHomeMedicSayLeftMs -= $fDeltaMs
        If $g_fHomeMedicSayLeftMs <= 0 Then $g_sHomeMedicSayText = ""
    EndIf

    ; La bouche : une image au hasard, jamais deux fois la meme, toutes les 3 ou
    ; 4 images de l'original tant que « talking » court ; fermee ensuite.
    If $g_fHomeMedicTalkLeftMs > 0 Then
        $g_fHomeMedicTalkLeftMs -= $fDeltaMs
        $g_fHomeMedicMouthLeftMs -= $fDeltaMs
        If $g_fHomeMedicMouthLeftMs <= 0 Then
            $g_iHomeMedicMouth = HomeMedicRules_NextMouthFrame($g_iHomeMedicMouth, $MEDIC_MOUTH_FRAME_COUNT, Random())
            $g_fHomeMedicMouthLeftMs = HomeMedicRules_MouthDelayMs(Random())
        EndIf
    Else
        $g_iHomeMedicMouth = 0
        $g_fHomeMedicMouthLeftMs = 0
    EndIf
EndFunc

Func HomeMedic_EnsureClipSteps()
    If UBound($g_aHomeMedicClipSteps) = $MEDIC_CLIP_COUNT Then Return
    ReDim $g_aHomeMedicClipSteps[$MEDIC_CLIP_COUNT]
    For $i = 0 To $MEDIC_CLIP_COUNT - 1
        $g_aHomeMedicClipSteps[$i] = HomeMedicRules_ParseSteps($g_aMedicClipDefs[$i][4])
    Next
EndFunc

; Case courante de la feuille.
Func HomeMedic_GetCell()
    Return HomeMedic_GetCellAt($g_iHomeMedicAnim, $g_fHomeMedicAnimMs, $g_iHomeMedicMouth)
EndFunc

; Case de la pose $iAnim, $fAnimMs apres son debut, bouche $iMouth.
Func HomeMedic_GetCellAt($iAnim, $fAnimMs, $iMouth)
    HomeMedic_EnsureClipSteps()
    Local $bLoop = ($g_aMedicClipDefs[$iAnim][2] = $MEDIC_CLIP_MODE_LOOP)
    Local $iCol = HomeMedicRules_ColumnAt($g_aHomeMedicClipSteps[$iAnim], $bLoop, $fAnimMs)
    Return HomeMedicRules_CellIndex($iCol, $g_aMedicClipDefs[$iAnim][3] = 1, $iMouth, $MEDIC_MOUTH_FRAME_COUNT)
EndFunc

; Point de l'Iso de l'infirmiere (sprite.x, sprite.y de l'original), en monde :
; celui de James dans son lit, plus l'ecart de leurs pull.
Func HomeMedic_GetIsoWorldPoint(ByRef $fX, ByRef $fY)
    Teacher_GetSickBedIsoWorldPoint($fX, $fY)
    $fX += HomeMedicRules_OffsetFromJamesX($g_fHomeMedicPullX, $g_fHomeMedicPullY) + $MEDIC_DRAW_NUDGE_X
    $fY += HomeMedicRules_OffsetFromJamesY($g_fHomeMedicPullX, $g_fHomeMedicPullY) + $MEDIC_DRAW_NUDGE_Y
EndFunc

; Opacite courante : 1, ou le fondu lineaire de m.fl_visible = false.
Func HomeMedic_GetAlpha()
    If $g_fHomeMedicHideLeftMs <= 0 Then Return 1.0
    Return $g_fHomeMedicHideLeftMs / $MEDIC_HIDE_FADE_MS
EndFunc

;--- Rendu ----------------------------------------------------------------------

; Juste apres James : sur la meme case que lui, creee apres lui, l'infirmiere
; passe devant (Iso.calcDepth departage par l'uid).
Func HomeMedic_Draw($hGraphics)
    If Not $g_bHomeMedicActive Or Not $g_bHomeMedicVisible Then Return
    Local $hSheet = $g_aAssets[$ASSET_MEDIC]
    If $hSheet = 0 Then Return
    Local $fX = 0, $fY = 0
    HomeMedic_GetIsoWorldPoint($fX, $fY)
    HomeMedic_DrawCellAt($hGraphics, $fX, $fY, $g_iHomeMedicAnim, HomeMedic_GetCell(), HomeMedic_GetAlpha())
EndFunc

; Case $iCell de la pose $iAnim, le point de l'Iso en ($fX, $fY) monde. Partage
; par la visite et le bestiaire du forum (issue #1266).
Func HomeMedic_DrawCellAt($hGraphics, $fX, $fY, $iAnim, $iCell, $fAlpha)
    Local $hSheet = $g_aAssets[$ASSET_MEDIC]
    If $hSheet = 0 Then Return
    Local $iDstX = Render_WorldToScreenX(Floor($fX) - $MEDIC_CELL_ORIGIN_X)
    Local $iDstY = Render_WorldToScreenY(Floor($fY) - $MEDIC_CELL_ORIGIN_Y)
    Local $hAttributes = 0
    ; Handle partage (issue #737), ne pas disposer.
    If $fAlpha < 0.995 Then $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iCell * $MEDIC_CELL_WIDTH, $iAnim * $MEDIC_CELL_HEIGHT, _
            $MEDIC_CELL_WIDTH, $MEDIC_CELL_HEIGHT, $iDstX, $iDstY, Render_ScaledSize($MEDIC_CELL_WIDTH), Render_ScaledSize($MEDIC_CELL_HEIGHT), _
            $hAttributes)
EndFunc

; La bulle, dans la couche des textes flottants : le cartouche des repliques du
; jeu (James, assistants, livreur), place comme Iso.ambiant(str, left = true) :
; a gauche de l'infirmiere, pointeur sur son bord droit. Comme dans l'original,
; la bulle vit hors du sprite : elle reste pendant le fondu, jusqu'a sa fin de
; vie ou la destruction de l'infirmiere.
Func HomeMedic_DrawOverlays($hGraphics)
    If $hGraphics = 0 Or $g_sHomeMedicSayText = "" Then Return
    If Not $g_bHomeMedicActive Then Return
    Local $fX = 0, $fY = 0
    HomeMedic_GetIsoWorldPoint($fX, $fY)
    Local $iAnchorX = Render_WorldToScreenX(Floor($fX) + $MEDIC_BUBBLE_TIP_DX)
    Local $iAnchorY = Render_WorldToScreenY(Floor($fY) + $MEDIC_BUBBLE_TIP_DY)
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $g_sHomeMedicSayText, _
            $TCS_SAY_BG_COLOR, True, $TCS_SAY_BORDER_COLOR, True, $TCS_SAY_TEXT_COLOR, 2, 0, 220, False, 0, _
            $POPUP_POINTER_RIGHT, Render_ScaledSize($MEDIC_BUBBLE_POINTER_FROM_BOTTOM))
EndFunc

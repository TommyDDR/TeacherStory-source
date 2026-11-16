#include-once

; ============================================================================
; « Avion en papier » : le seul projectile d'attaque qui soit un SPRITE (US #1009)
; ----------------------------------------------------------------------------
; Les six autres attaques a projectile passent par un emetteur du moteur de
; particules (Fx_ProjObject, Fx_ProjDots) : une boite de couleur qui tournoie.
; L'avion, lui, a un dessin -- assets/images/gfx/avion_papier.png -- et le moteur
; ne sait pas faire voler une image. Ce module est donc au sprite ce que
; Fx_ProjObject est aux boites : un vol de A vers B, une duree, et rien d'autre.
;
; L'ASSET CONTIENT L'AVION *ET SON OMBRE*, l'un au-dessus de l'autre, avec sept
; pixels de vide entre les deux : c'est cet ecart qui donne l'altitude a l'oeil.
; Il se dessine donc ENTIER, jamais rogne, jamais decompose.
;
; CONSEQUENCE DIRECTE : LA TRAJECTOIRE EST UNE DROITE, pas une parabole. Une
; parabole ferait monter l'ombre avec l'avion, ce qui ne veut rien dire -- une
; ombre reste au sol. L'altitude etant cuite dans l'image, l'avion plane a
; hauteur constante, et c'est exactement ce qu'un avion en papier fait.
;
; Z-order : dessine PAR-DESSUS la scene, sans tri de profondeur, comme l'objet en
; vol de « Passe un truc » (ClassroomObject_DrawFlyingOverlay, US #745).
;
; UN SEUL AVION A LA FOIS. La mise en scene qui le lance retient la phase des
; eleves jusqu'a l'impact (StudentAttacks_HasPendingAnimations) : deux vols
; simultanes sont impossibles, et un etat scalaire suffit.
; ============================================================================

;--- Reglages ----------------------------------------------------------------

; Dimensions de la feuille. Elle ne contient qu'UNE image (avion + ombre) : ce
; n'est pas une planche de frames, il n'y a rien a animer.
Global Const $PAPER_PLANE_WIDTH = 7
Global Const $PAPER_PLANE_HEIGHT = 19

; Ligne de l'image ou se trouve le CENTRE DE L'AVION (ses pixels occupent les six
; premieres lignes, son ombre les six dernieres). C'est ce point-la qu'on pose sur
; la trajectoire : l'avion vole a hauteur de tete et son ombre tombe plus bas,
; l'inverse mettrait l'avion au-dessus des tetes.
Global Const $PAPER_PLANE_BODY_CENTER_Y = 3

; Vitesse de vol, en unites monde par seconde : celle de la marche. C'est trois
; fois moins que la craie du rappel a l'ordre, et c'est voulu -- un avion en
; papier plane, il ne file pas (l'attaque porte le trait « Lent »).
Global Const $PAPER_PLANE_SPEED = $SPEED_WALK

;--- Etat --------------------------------------------------------------------

Global $g_bPaperPlaneFlying = False

; Depart et arrivee en coordonnees MONDE : le vol dure plus d'une seconde, un
; point de couche se perimerait au premier mouvement de camera.
Global $g_iPaperPlaneStartX = 0
Global $g_iPaperPlaneStartY = 0
Global $g_iPaperPlaneEndX = 0
Global $g_iPaperPlaneEndY = 0

Global $g_fPaperPlaneFlightMs = 0
Global $g_fPaperPlaneElapsedMs = 0

; Position courante (monde), celle du centre de l'avion.
Global $g_iPaperPlaneWorldX = 0
Global $g_iPaperPlaneWorldY = 0

;--- API ---------------------------------------------------------------------

Func StudentPaperPlane_IsFlying()
    Return $g_bPaperPlaneFlying
EndFunc

Func StudentPaperPlane_Reset()
    $g_bPaperPlaneFlying = False
    $g_fPaperPlaneFlightMs = 0
    $g_fPaperPlaneElapsedMs = 0
EndFunc

; Lance l'avion de la tete de $iStudent vers celle de James et rend la duree du
; vol en ms -- c'est elle que la partition attend avant d'appliquer les degats.
; 0 quand rien n'est parti (index invalide, hors classe, distance nulle) : la
; partition enchaine alors sans attendre plutot que de bloquer.
;
; $iFlightMs > 0 impose la duree du vol : celle du projObject de l'original
; (vitesse 2, issue #1136), calculee par la partition. 0 = vitesse de marche.
Func StudentPaperPlane_Launch($iStudent, $iFlightMs = 0)
    StudentPaperPlane_Reset()
    If Not Scene_IsSchool() Then Return 0

    Local $iFromX = 0
    Local $iFromY = 0
    If Not Gfx_GetStudentAnchorWorldPoint($iStudent, $iFromX, $iFromY) Then Return 0

    Local $iToX = 0
    Local $iToY = 0
    Teacher_GetHeadAnchorWorldPoint($iToX, $iToY)

    Local $fDist = Sqrt(($iToX - $iFromX) * ($iToX - $iFromX) + ($iToY - $iFromY) * ($iToY - $iFromY))
    If $fDist < 1 Then Return 0

    $g_iPaperPlaneStartX = $iFromX
    $g_iPaperPlaneStartY = $iFromY
    $g_iPaperPlaneEndX = $iToX
    $g_iPaperPlaneEndY = $iToY
    $g_iPaperPlaneWorldX = $iFromX
    $g_iPaperPlaneWorldY = $iFromY

    $g_fPaperPlaneFlightMs = Int($fDist * 1000 / $PAPER_PLANE_SPEED)
    If $iFlightMs > 0 Then $g_fPaperPlaneFlightMs = Int($iFlightMs)
    $g_fPaperPlaneElapsedMs = 0
    $g_bPaperPlaneFlying = True
    Return $g_fPaperPlaneFlightMs
EndFunc

;--- Deroulement -------------------------------------------------------------

Func StudentPaperPlane_Update()
    If Not $g_bPaperPlaneFlying Then Return
    ; Le vol n'avance qu'en classe : hors de la salle il n'a plus de spectateur, et
    ; sa mise en scene a deja ete soldee (StudentAttackAnim_Reset).
    If Not Scene_IsSchool() Then
        StudentPaperPlane_Reset()
        Return
    EndIf

    $g_fPaperPlaneElapsedMs += $g_tEngine[$ENGINE_DELTA_MS]

    Local $fProgress = 1
    If $g_fPaperPlaneFlightMs > 0 Then $fProgress = $g_fPaperPlaneElapsedMs / $g_fPaperPlaneFlightMs
    If $fProgress > 1 Then $fProgress = 1

    ; Interpolation lineaire pure : l'altitude est cuite dans l'image (cf. l'en-tete).
    ; Arrondi SIGNE -- Int() tronque vers zero, et une coordonnee monde negative
    ; (petite salle, camera de build) se decalerait d'un pixel (issue #591).
    $g_iPaperPlaneWorldX = SkillHop_RoundSigned($g_iPaperPlaneStartX + (($g_iPaperPlaneEndX - $g_iPaperPlaneStartX) * $fProgress))
    $g_iPaperPlaneWorldY = SkillHop_RoundSigned($g_iPaperPlaneStartY + (($g_iPaperPlaneEndY - $g_iPaperPlaneStartY) * $fProgress))

    ; Arrive : l'avion disparait. L'impact (perte de vie, effets) est joue par la
    ; partition, qui attend la duree que StudentPaperPlane_Launch lui a rendue.
    If $fProgress >= 1 Then StudentPaperPlane_Reset()
EndFunc

;--- Rendu -------------------------------------------------------------------

; Avion en vol : par-dessus la scene, sans tri de profondeur -- meme regime que
; l'objet en vol de « Passe un truc ».
Func StudentPaperPlane_DrawFlyingOverlay($hGraphics)
    If Not $g_bPaperPlaneFlying Then Return
    If $hGraphics = 0 Then Return
    If $g_aAssets[$ASSET_ANIM_PAPER_PLANE] = 0 Then Return

    ; L'avion est centre horizontalement sur la trajectoire, et c'est SON corps --
    ; pas le milieu de l'image -- qui s'y pose : l'ombre pend en dessous.
    Local $iScreenX = Render_WorldToScreenX($g_iPaperPlaneWorldX - Int($PAPER_PLANE_WIDTH / 2))
    Local $iScreenY = Render_WorldToScreenY($g_iPaperPlaneWorldY - $PAPER_PLANE_BODY_CENTER_Y)

    ; La feuille se dessine ENTIERE : l'ombre fait partie du dessin.
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ANIM_PAPER_PLANE], _
            0, 0, $PAPER_PLANE_WIDTH, $PAPER_PLANE_HEIGHT, _
            $iScreenX, $iScreenY, Render_ScaledSize($PAPER_PLANE_WIDTH), Render_ScaledSize($PAPER_PLANE_HEIGHT))
EndFunc

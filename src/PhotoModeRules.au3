#include-once

; Mode photo de developpement (issue #1413) : regles pures, testables sans le
; jeu (tests\test_photo_mode_rules.au3).
;
; Le mode photo met en place, l'une apres l'autre, les quatre scenes des photos
; polaroid des images de fond (assets/images/www/bg_top_left.png et
; bg_top_right.png), puis enregistre une rafale d'images de la scene, sans
; interface, dans photos\<dossier de la scene>\. tools/build_border_photos.py
; choisit dans chaque rafale l'image qui colle a l'ancienne photo et refait
; celle-ci : les noms de dossier ci-dessous sont aussi les siens.

; Scenes, dans l'ordre de la touche F7 (puis retour au jeu).
Global Enum _
        $PHOTO_SCENE_NONE = 0, _
        $PHOTO_SCENE_HOME_SOFA, _
        $PHOTO_SCENE_CLASS_BOARD, _
        $PHOTO_SCENE_STAFF_CHAIR, _
        $PHOTO_SCENE_SCOOTER, _
        $PHOTO_SCENE_COUNT

; Dossier des rafales, dans le dossier des donnees du joueur (racine du depot
; en dev).
Global Const $PHOTO_DIR_NAME = "photos"
; Images d'une rafale : de quoi couvrir les animations au repos de James.
Global Const $PHOTO_BURST_FRAMES = 40
; Delai entre la mise en place d'une scene et sa rafale automatique : le temps
; que le decor soit reconstruit et que la camera soit posee.
Global Const $PHOTO_SETTLE_MS = 1500
; Pose tenue par la cinematique du mode photo (une heure) : James ne bouge plus
; tant qu'on ne change pas de scene.
Global Const $PHOTO_HOLD_MS = 3600000

; Scene suivante de la touche F7 : les quatre photos, puis retour au jeu.
Func PhotoModeRules_NextScene($iScene)
    $iScene = Int($iScene) + 1
    If $iScene < $PHOTO_SCENE_HOME_SOFA Or $iScene >= $PHOTO_SCENE_COUNT Then Return $PHOTO_SCENE_NONE
    Return $iScene
EndFunc

; Sous-dossier de la rafale d'une scene ("" hors scene).
Func PhotoModeRules_SceneFolder($iScene)
    Switch Int($iScene)
        Case $PHOTO_SCENE_HOME_SOFA
            Return "1_canape"
        Case $PHOTO_SCENE_CLASS_BOARD
            Return "2_tableau"
        Case $PHOTO_SCENE_STAFF_CHAIR
            Return "3_salle_des_profs"
        Case $PHOTO_SCENE_SCOOTER
            Return "4_scooter"
    EndSwitch
    Return ""
EndFunc

; Nom de l'image numero $iIndex d'une rafale (ordre alphabetique = ordre de prise).
Func PhotoModeRules_FrameFileName($iIndex)
    Return "frame_" & StringFormat("%03d", Int($iIndex)) & ".png"
EndFunc

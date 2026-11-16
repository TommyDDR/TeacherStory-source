#include-once

; GENERE par tools\build_medic_sheet.au3 depuis le .fla de l'original (issue #1151).
; NE PAS EDITER A LA MAIN : relancer l'outil.
;
; Une rangee de assets/images/anim_events/infirmiere/infirmiere.png par pose
; (libelle de lib.Infirmiere) ; une case par image distincte du clip de la pose,
; et, pour une pose qui porte la bouche, 5 cases par image (une par image
; de bouche) : case = colonne x $MEDIC_MOUTH_FRAME_COUNT + image de bouche.
; Lecture : cf. src\HomeMedic.au3.

Global Const $MEDIC_CELL_WIDTH = 24
Global Const $MEDIC_CELL_HEIGHT = 36
; Position, dans la case, du point de l'Iso de l'original (sprite.x, sprite.y).
Global Const $MEDIC_CELL_ORIGIN_X = 10
Global Const $MEDIC_CELL_ORIGIN_Y = 6
Global Const $MEDIC_MOUTH_FRAME_COUNT = 5

Global Enum $MEDIC_CLIP_MODE_LOOP = 0, $MEDIC_CLIP_MODE_ONCE

Global Const $MEDIC_ANIM_STAND = 0
Global Const $MEDIC_ANIM_WALK = 1
Global Const $MEDIC_ANIM_TEMP = 2
Global Const $MEDIC_ANIM_TEMP2 = 3
Global Const $MEDIC_ANIM_CASE = 4

Global Const $MEDIC_CLIP_COUNT = 5

; [libelle de l'original, nb de colonnes, mode, bouche (1 = 5 cases par colonne),
;  etapes "colonne:ms,colonne:ms,..."]
Global Const $g_aMedicClipDefs[5][5] = [ _
        ["stand", 1, $MEDIC_CLIP_MODE_LOOP, 1, "0:33"], _
        ["walk", 2, $MEDIC_CLIP_MODE_LOOP, 0, "0:100,1:100"], _
        ["temp", 4, $MEDIC_CLIP_MODE_ONCE, 1, "0:167,1:133,2:333,3:34"], _
        ["temp2", 1, $MEDIC_CLIP_MODE_LOOP, 0, "0:33"], _
        ["case", 1, $MEDIC_CLIP_MODE_ONCE, 1, "0:33"]]

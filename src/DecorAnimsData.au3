#include-once

; GENERE par tools\build_decor_anims.au3 depuis le .fla de l'original (issue #1177).
; NE PAS EDITER A LA MAIN : relancer l'outil.
;
; Une feuille par clip de decor, une case par image distincte (de gauche a
; droite). Lecture : cf. src\DecorAnims.au3.

Global Const $DECOR_ANIM_AQUARIUM = 0
Global Const $DECOR_ANIM_CLOCK = 1
Global Const $DECOR_ANIM_WINDOW_SUN = 2
Global Const $DECOR_ANIM_GLOBE = 3
Global Const $DECOR_ANIM_COUNT = 4

Global Enum $DECOR_ANIM_SHEET = 0, $DECOR_ANIM_CELL_W, $DECOR_ANIM_CELL_H, $DECOR_ANIM_ORIGIN_X, _
        $DECOR_ANIM_ORIGIN_Y, $DECOR_ANIM_COLUMNS, $DECOR_ANIM_LOOP, $DECOR_ANIM_STEPS, $DECOR_ANIM_DEF_COLS

; [feuille, case l x h, origine du symbole dans la case (x, y), nb de colonnes,
;  boucle (1) ou lecture unique (0), etapes "colonne:ms,colonne:ms,..."]
Global Const $g_aDecorAnimDefs[4][$DECOR_ANIM_DEF_COLS] = [ _
        ["assets/images/classroom/aquarium_anim.png", 45, 40, 21, 32, 44, 1, "0:67,1:66,2:67,3:67,4:66,5:34,6:66,7:67,8:67,9:66,5:34,10:66,11:67,12:67,13:66,14:67,15:67,16:66,5:34,17:66,18:67,19:67,20:66,5:34,21:66,22:67,5:33,23:67,24:67,5:33,25:67,26:66,27:67,28:67,29:66,30:67,5:133,31:100,32:67,33:67,34:66,35:67,36:67,37:66,38:67,39:67,40:66,41:67,42:67,43:66"], _
        ["assets/images/teachers_room/horloge_anim.png", 27, 37, -59, -88, 12, 1, "0:167,1:166,2:167,3:167,4:166,5:167,6:167,7:166,8:167,9:167,10:166,11:167"], _
        ["assets/images/classroom/soleil_anim.png", 112, 76, 81, 64, 3, 0, "0:33,1:100,2:34"], _
        ["assets/images/classroom/globe_anim.png", 16, 17, 4, 17, 25, 0, "0:33,1:34,2:33,1:33,2:34,1:33,2:33,1:34,2:33,3:33,4:34,5:33,6:33,7:34,8:33,9:33,10:34,11:33,12:33,13:34,14:33,15:33,16:34,17:33,18:33,19:34,20:33,21:33,22:34,23:33,0:67,24:100,0:100,24:100,0:100,24:100"]]

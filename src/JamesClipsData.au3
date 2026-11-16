#include-once

; GENERE par tools\build_james_sheet.au3 depuis le .fla de l'original (issue #1141).
; NE PAS EDITER A LA MAIN : relancer l'outil.
;
; Une rangee de assets/images/james/james.png par clip ; les colonnes sont les
; images distinctes du clip. Lecture : cf. src\JamesClips.au3.

; Case d'une image dans la feuille. Le jeu place James par son cadre logique
; de 26x37 ($JAMES_FRAME_WIDTH/HEIGHT) : tous ses decalages en pixels de
; sprite (tete, veste, pilule...) y sont exprimes. La case deborde ce cadre
; de $JAMES_CELL_PAD_X a gauche ET a droite (le miroir du jeu reste celui du
; cadre) et de $JAMES_CELL_PAD_Y au-dessus.
Global Const $JAMES_CELL_WIDTH = 54
Global Const $JAMES_CELL_HEIGHT = 46
Global Const $JAMES_CELL_PAD_X = 14
Global Const $JAMES_CELL_PAD_Y = 5
Global Const $JAMES_SHEET_COLUMNS = 33

Global Enum $JAMES_CLIP_MODE_LOOP = 0, $JAMES_CLIP_MODE_ONCE, $JAMES_CLIP_MODE_LOOP_FROM

Global Const $JAMES_ANIM_FRONT_STAND = 0
Global Const $JAMES_ANIM_FRONT_SCRIBE = 1
Global Const $JAMES_ANIM_FRONT_POC = 2
Global Const $JAMES_ANIM_FRONT_WALK = 3
Global Const $JAMES_ANIM_FRONT_WAIT = 4
Global Const $JAMES_ANIM_FRONT_GOOD = 5
Global Const $JAMES_ANIM_FRONT_FINGER_COOL = 6
Global Const $JAMES_ANIM_FRONT_CROISE = 7
Global Const $JAMES_ANIM_FRONT_RELAX = 8
Global Const $JAMES_ANIM_FRONT_CRAVATE = 9
Global Const $JAMES_ANIM_FRONT_UP = 10
Global Const $JAMES_ANIM_FRONT_HEAL1 = 11
Global Const $JAMES_ANIM_FRONT_HEAL2 = 12
Global Const $JAMES_ANIM_FRONT_HEAL3 = 13
Global Const $JAMES_ANIM_FRONT_TWINOIDE = 14
Global Const $JAMES_ANIM_FRONT_POCHE = 15
Global Const $JAMES_ANIM_FRONT_RAMASSE = 16
Global Const $JAMES_ANIM_FRONT_PIJAMA = 17
Global Const $JAMES_ANIM_FRONT_STAND_PIJ = 18
Global Const $JAMES_ANIM_FRONT_BED = 19
Global Const $JAMES_ANIM_FRONT_COLIS = 20
Global Const $JAMES_ANIM_FRONT_SPARK = 21
Global Const $JAMES_ANIM_FRONT_CORRECT = 22
Global Const $JAMES_ANIM_FRONT_FURAX = 23
Global Const $JAMES_ANIM_FRONT_FURAX_RUN = 24
Global Const $JAMES_ANIM_FRONT_MALADE = 25
Global Const $JAMES_ANIM_FRONT_BAD = 26
Global Const $JAMES_ANIM_FRONT_SUPER_PIJ = 27
Global Const $JAMES_ANIM_FRONT_CLAQUE = 28
Global Const $JAMES_ANIM_FRONT_CAFE = 29
Global Const $JAMES_ANIM_FRONT_LANCE = 30
Global Const $JAMES_ANIM_FRONT_TEL = 31
Global Const $JAMES_ANIM_FRONT_TEL2 = 32
Global Const $JAMES_ANIM_BACK_STAND = 33
Global Const $JAMES_ANIM_BACK_SCRIBE = 34
Global Const $JAMES_ANIM_BACK_FINGER = 35
Global Const $JAMES_ANIM_BACK_FUSIL = 36
Global Const $JAMES_ANIM_BACK_HAND_BLOCK = 37
Global Const $JAMES_ANIM_BACK_WALK = 38
Global Const $JAMES_ANIM_BACK_ORDI = 39
Global Const $JAMES_ANIM_BACK_BOIT = 40
Global Const $JAMES_ANIM_BACK_TALK = 41
Global Const $JAMES_ANIM_BACK_FINGER_COOL = 42
Global Const $JAMES_ANIM_BACK_CROISE = 43
Global Const $JAMES_ANIM_BACK_CHARGE = 44
Global Const $JAMES_ANIM_BACK_CHARGE2 = 45
Global Const $JAMES_ANIM_BACK_HIT = 46
Global Const $JAMES_ANIM_BACK_SHOOT = 47
Global Const $JAMES_ANIM_BACK_GOUTTE = 48
Global Const $JAMES_ANIM_BACK_PIJAMA = 49
Global Const $JAMES_ANIM_BACK_STAND_PIJ = 50
Global Const $JAMES_ANIM_BACK_FURAX_RUN = 51
Global Const $JAMES_ANIM_BACK_CLAQUE = 52
Global Const $JAMES_ANIM_FRONT_MALADE_THERMO = 53
Global Const $JAMES_ANIM_GAME_BUY_COFFEE = 54
Global Const $JAMES_ANIM_GAME_CROSS_ARMS = 55

Global Const $JAMES_CLIP_COUNT = 56

; [libelle de l'original, vue, nb de colonnes, mode, etape de reprise de boucle,
;  etapes "colonne:ms,colonne:ms,..."]
Global Const $g_aJamesClipDefs[56][6] = [ _
        ["stand", "front", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["scribe", "front", 6, $JAMES_CLIP_MODE_LOOP, 0, "0:67,1:100,2:66,3:100,1:67,4:100,2:67,3:66,4:67,5:533,2:100,1:67,4:167,1:66,2:334"], _
        ["poc", "front", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["walk", "front", 3, $JAMES_CLIP_MODE_LOOP, 0, "0:33,1:34,2:33,1:33"], _
        ["wait", "front", 3, $JAMES_CLIP_MODE_ONCE, 0, "0:267,1:166,2:34"], _
        ["good", "front", 3, $JAMES_CLIP_MODE_ONCE, 0, "0:67,1:233,0:233,2:34"], _
        ["fingerCool", "front", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["croise", "front", 2, $JAMES_CLIP_MODE_LOOP, 0, "0:233,1:267"], _
        ["relax", "front", 5, $JAMES_CLIP_MODE_ONCE, 0, "0:100,1:100,2:67,3:100,4:100"], _
        ["cravate", "front", 5, $JAMES_CLIP_MODE_ONCE, 0, "0:100,1:100,2:267,3:200,4:200,2:166,1:67,0:33"], _
        ["up", "front", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["heal1", "front", 4, $JAMES_CLIP_MODE_ONCE, 0, "0:167,1:700,2:133,3:1133"], _
        ["heal2", "front", 4, $JAMES_CLIP_MODE_ONCE, 0, "0:167,1:700,2:133,3:1133"], _
        ["heal3", "front", 5, $JAMES_CLIP_MODE_ONCE, 0, "0:167,1:700,2:200,3:100,4:966"], _
        ["twinoide", "front", 33, $JAMES_CLIP_MODE_ONCE, 0, "0:167,1:400,2:133,3:33,4:34,5:33,6:33,7:34,8:33,9:33,10:34,11:33,12:33,13:34,14:33,15:33,16:34,17:33,18:33,19:34,20:33,21:33,22:34,23:33,24:33,25:34,26:33,27:33,28:34,29:33,30:33,31:100,32:100"], _
        ["poche", "front", 6, $JAMES_CLIP_MODE_ONCE, 0, "0:67,1:66,2:67,3:100,4:100,3:67,4:100,3:100,0:100,5:33"], _
        ["ramasse", "front", 9, $JAMES_CLIP_MODE_ONCE, 0, "0:67,1:100,2:233,1:67,0:100,3:100,4:100,5:133,6:133,5:100,6:134,5:133,7:100,8:33"], _
        ["pijama", "front", 3, $JAMES_CLIP_MODE_LOOP, 0, "0:33,1:34,2:33,1:33"], _
        ["standPij", "front", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["bed", "front", 3, $JAMES_CLIP_MODE_ONCE, 0, "0:100,1:133,2:34"], _
        ["colis", "front", 5, $JAMES_CLIP_MODE_ONCE, 0, "0:100,1:133,2:134,1:100,2:133,1:133,3:100,4:34"], _
        ["spark", "front", 4, $JAMES_CLIP_MODE_ONCE, 0, "0:33,1:34,0:33,1:33,0:34,1:33,0:33,1:34,0:33,1:33,0:34,1:33,0:33,1:34,0:33,1:133,2:67,3:33"], _
        ["correct", "front", 8, $JAMES_CLIP_MODE_LOOP_FROM, 1, "0:167,1:66,2:67,3:100,4:67,5:200,6:66,7:100,4:500"], _
        ["furax", "front", 4, $JAMES_CLIP_MODE_ONCE, 0, "0:33,1:34,0:33,1:33,0:34,1:33,0:33,1:34,0:33,1:33,0:34,1:33,0:33,1:34,0:33,1:33,0:34,1:33,2:33,3:34,2:33,3:33,2:34,3:33,2:33,3:34,2:33,3:33,2:34,3:33,2:33,3:34,2:33,3:33,2:34,3:33,2:33,3:34,2:33,3:33"], _
        ["furaxRun", "front", 3, $JAMES_CLIP_MODE_LOOP, 0, "0:33,1:34,2:33,1:33"], _
        ["malade", "front", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["bad", "front", 2, $JAMES_CLIP_MODE_LOOP, 0, "0:33,1:34"], _
        ["superPij", "front", 8, $JAMES_CLIP_MODE_ONCE, 0, "0:233,1:167,2:133,3:100,4:67,5:533,6:100,7:67,6:133"], _
        ["claque", "front", 2, $JAMES_CLIP_MODE_ONCE, 0, "0:67,1:33"], _
        ["cafe", "front", 6, $JAMES_CLIP_MODE_LOOP_FROM, 2, "0:600,1:167,2:1633,3:267,4:1133,3:133,5:934"], _
        ["lance", "front", 3, $JAMES_CLIP_MODE_ONCE, 0, "0:133,1:100,2:834"], _
        ["tel", "front", 11, $JAMES_CLIP_MODE_ONCE, 0, "0:67,1:66,2:67,3:100,4:100,5:67,6:33,7:167,8:33,9:33,8:34,9:133,8:33,9:67,8:33,9:34,8:33,9:167,6:66,10:367"], _
        ["tel2", "front", 5, $JAMES_CLIP_MODE_ONCE, 0, "0:33,1:34,2:333,3:100,2:67,3:100,2:100,4:33"], _
        ["stand", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["scribe", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["finger", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["fusil", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["handBlock", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["walk", "back", 3, $JAMES_CLIP_MODE_LOOP, 0, "0:33,1:34,2:33,1:33"], _
        ["ordi", "back", 8, $JAMES_CLIP_MODE_LOOP, 0, "0:67,1:33,2:33,3:67,4:67,5:66,6:67,7:33,3:34,2:66,5:67,4:33,2:34,3:66,2:67,3:33,7:34,6:66,7:34"], _
        ["boit", "back", 4, $JAMES_CLIP_MODE_ONCE, 0, "0:167,1:933,0:100,2:567,3:33"], _
        ["talk", "back", 4, $JAMES_CLIP_MODE_LOOP, 0, "0:133,1:200,2:400,1:134,0:133,1:167,3:566,1:134,0:233,3:133,2:500,1:100,3:1000"], _
        ["fingerCool", "back", 2, $JAMES_CLIP_MODE_ONCE, 0, "0:133,1:34"], _
        ["croise", "back", 5, $JAMES_CLIP_MODE_LOOP_FROM, 4, "0:167,1:166,2:167,1:367,3:233,4:300"], _
        ["charge", "back", 5, $JAMES_CLIP_MODE_LOOP_FROM, 3, "0:100,1:100,2:100,3:100,4:133"], _
        ["charge2", "back", 4, $JAMES_CLIP_MODE_ONCE, 0, "0:67,1:66,2:67,3:33"], _
        ["hit", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["shoot", "back", 3, $JAMES_CLIP_MODE_LOOP, 0, "0:67,1:66,2:100,1:67"], _
        ["goutte", "back", 15, $JAMES_CLIP_MODE_ONCE, 0, "0:33,1:34,2:33,3:33,4:134,5:266,6:267,7:833,8:34,9:33,10:33,11:34,12:33,13:33,14:34,0:33"], _
        ["pijama", "back", 3, $JAMES_CLIP_MODE_LOOP, 0, "0:33,1:34,2:33,1:33"], _
        ["standPij", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["furaxRun", "back", 3, $JAMES_CLIP_MODE_LOOP, 0, "0:33,1:34,2:33,1:33"], _
        ["claque", "back", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["maladeThermo", "front", 1, $JAMES_CLIP_MODE_LOOP, 0, "0:33"], _
        ["GAME_BUY_COFFEE", "back", 4, $JAMES_CLIP_MODE_LOOP, 0, "0:90,1:90,2:90,3:90"], _
        ["GAME_CROSS_ARMS", "back", 2, $JAMES_CLIP_MODE_LOOP, 0, "0:90,1:90"]]

; Ancres par colonne : [rangee, colonne, chapeau ?, chapeau a, b, c, d, tx, ty,
;  bouche ?, bouche a, tx, ty]. Matrices en pixels du cadre logique, avant le
;  miroir de direction : origine du symbole 'hats' / 'james bouche' de l'original.
Global Const $g_aJamesClipAnchors[235][13] = [ _
        [0, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [1, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [1, 1, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [1, 2, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [1, 3, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [1, 4, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [1, 5, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [2, 0, True, -0.987, -0.161, -0.161, 0.987, 24.85, 8.9, False, 0, 0, 0], _
        [3, 0, True, -1, 0, 0, 1, 23, 9, True, -1, 16, 22], _
        [3, 1, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [3, 2, True, -1, 0, 0, 1, 23, 9, True, -1, 16, 22], _
        [4, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [4, 1, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [4, 2, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [5, 0, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [5, 1, True, -0.996, -0.091, -0.091, 0.996, 23.8, 10.05, False, 0, 0, 0], _
        [5, 2, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [6, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [7, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [7, 1, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [8, 0, True, -1, 0, 0, 1, 20, 8, True, -1, 13, 21], _
        [8, 1, True, -1, 0, 0, 1, 17, 8, True, -1, 10, 21], _
        [8, 2, True, -1, 0, 0, 1, 8, 8, True, -1, 1, 21], _
        [8, 3, True, -1, 0, 0, 1, 6, 9, True, -1, -1, 22], _
        [8, 4, True, -1, 0, 0, 1, 6, 8, True, -1, -1, 21], _
        [9, 0, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [9, 1, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [9, 2, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [9, 3, True, 1, 0, 0, 1, 4, 7, False, 0, 0, 0], _
        [9, 4, True, -1, 0, 0, 1, 21, 7, False, 0, 0, 0], _
        [10, 0, True, -1, 0, 0, 1, 23, 10, True, -1, 16, 23], _
        [11, 0, True, -1, 0, 0, 1, 22, 9, True, 1, 13, 22], _
        [11, 1, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 21], _
        [11, 2, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 21], _
        [11, 3, True, -0.984, 0.178, 0.178, 0.984, 20.15, 5.35, True, 1, 13, 18], _
        [12, 0, True, -1, 0, 0, 1, 22, 9, True, 1, 13, 22], _
        [12, 1, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 21], _
        [12, 2, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 21], _
        [12, 3, True, -0.984, 0.178, 0.178, 0.984, 20.15, 5.35, True, 1, 13, 18], _
        [13, 0, True, -1, 0, 0, 1, 22, 9, True, 1, 13, 22], _
        [13, 1, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 21], _
        [13, 2, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 21], _
        [13, 3, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 18], _
        [13, 4, True, -0.984, 0.178, 0.178, 0.984, 20.15, 5.35, True, 1, 13, 18], _
        [14, 0, True, -1, 0, 0, 1, 22, 9, True, 1, 13, 22], _
        [14, 1, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 21], _
        [14, 2, True, -1, 0, 0, 1, 22, 9, True, 1, 13, 21], _
        [14, 3, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 4, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 5, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 6, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 7, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 8, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 9, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 10, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 11, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 12, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 13, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 14, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 15, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 16, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 17, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 18, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 19, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 20, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 21, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 22, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 23, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 24, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 25, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 26, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 27, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 28, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 29, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 30, True, -0.938, 0.346, 0.346, 0.938, 17.2, 4.45, True, 1, 13, 18], _
        [14, 31, True, -1, 0, 0, 1, 22, 9, True, 1, 13, 18], _
        [14, 32, True, -1, 0, 0, 1, 22, 8, True, 1, 13, 18], _
        [15, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [15, 1, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [15, 2, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [15, 3, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [15, 4, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [15, 5, True, -1, 0, 0, 1, 23, 8, True, -1, 16, 21], _
        [16, 0, True, -1, 0, 0, 1, 24, 8, True, -1, 17, 22], _
        [16, 1, True, -1, 0, 0, 1, 26, 11, True, -1, 19, 25], _
        [16, 2, True, -1, 0, 0, 1, 26, 12, True, -1, 19, 26], _
        [16, 3, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [16, 4, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [16, 5, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [16, 6, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 22], _
        [16, 7, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [16, 8, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [17, 0, True, -1, 0, 0, 1, 24, 9, True, -1, 17, 22], _
        [17, 1, True, -1, 0, 0, 1, 23, 8, True, -1, 16, 21], _
        [17, 2, True, -1, 0, 0, 1, 24, 9, True, -1, 17, 22], _
        [18, 0, True, -1, 0, 0, 1, 23, 8, True, -1, 16, 21], _
        [19, 0, True, -1, 0, 0, 1, 23, 10, True, -1, 16, 23], _
        [19, 1, True, 1, 0, 0, 1, -4, -3, False, 0, 0, 0], _
        [19, 2, True, -1, 0, 0, 1, 17, 3, False, 0, 0, 0], _
        [20, 0, True, -1, 0, 0, 1, 23, 9, True, -1, 15, 22], _
        [20, 1, True, -1, 0, 0, 1, 23, 9, True, -1, 15, 22], _
        [20, 2, True, -1, 0, 0, 1, 23, 9, True, -1, 15, 22], _
        [20, 3, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [20, 4, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [21, 0, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [21, 1, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [21, 2, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [21, 3, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [22, 0, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [22, 1, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [22, 2, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [22, 3, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [22, 4, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [22, 5, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [22, 6, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [22, 7, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [23, 0, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [23, 1, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [23, 2, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [23, 3, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [24, 0, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [24, 1, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [24, 2, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [25, 0, True, 1, 0, 0, 1, -2, 2, True, 1, 5, 14], _
        [26, 0, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [26, 1, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [27, 0, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 21], _
        [27, 1, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 21], _
        [27, 2, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 20], _
        [27, 3, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 20], _
        [27, 4, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 20], _
        [27, 5, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 20], _
        [27, 6, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 20], _
        [27, 7, False, 0, 0, 0, 0, 0, 0, True, -1, 15, 20], _
        [28, 0, True, -1, 0, 0, 1, 22, 7, True, -1, 15, 20], _
        [28, 1, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [29, 0, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [29, 1, True, -1, 0, 0, 1, 22, 9, False, 0, 0, 0], _
        [29, 2, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [29, 3, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [29, 4, True, -0.984, 0.178, 0.178, 0.984, 20.15, 5.35, False, 0, 0, 0], _
        [29, 5, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [30, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [30, 1, True, -1, 0, 0, 1, 20, 8, True, -1, 14, 21], _
        [30, 2, True, -1, 0, 0, 1, 20, 8, True, -1, 14, 21], _
        [31, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [31, 1, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [31, 2, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [31, 3, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [31, 4, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [31, 5, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [31, 6, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [31, 7, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [31, 8, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [31, 9, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [31, 10, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [32, 0, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [32, 1, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [32, 2, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [32, 3, True, -1, 0, 0, 1, 22, 9, True, -1, 15, 22], _
        [32, 4, True, -1, 0, 0, 1, 22, 8, True, -1, 15, 21], _
        [33, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [34, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [35, 0, True, -1, 0, 0, 1, 24, 7, False, 0, 0, 0], _
        [36, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [37, 0, True, -1, 0, 0, 1, 24, 7, False, 0, 0, 0], _
        [38, 0, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [38, 1, True, -1, 0, 0, 1, 22, 8, False, 0, 0, 0], _
        [38, 2, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [39, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [39, 1, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [39, 2, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [39, 3, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [39, 4, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [39, 5, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [39, 6, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [39, 7, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [40, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [40, 1, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [40, 2, True, -1, 0, 0, 1, 24, 8, False, 0, 0, 0], _
        [40, 3, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [41, 0, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [41, 1, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [41, 2, True, -1, 0, 0, 1, 21, 7, False, 0, 0, 0], _
        [41, 3, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [42, 0, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [42, 1, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [43, 0, True, -1, 0, 0, 1, 22, 7, False, 0, 0, 0], _
        [43, 1, True, -1, 0, 0, 1, 21, 7, False, 0, 0, 0], _
        [43, 2, True, -1, 0, 0, 1, 21, 7, False, 0, 0, 0], _
        [43, 3, True, -1, 0, 0, 1, 21, 7, False, 0, 0, 0], _
        [43, 4, True, -1, 0, 0, 1, 21, 7, False, 0, 0, 0], _
        [44, 0, True, -1, 0, 0, 1, 25, 8, False, 0, 0, 0], _
        [44, 1, True, -0.974, -0.228, -0.228, 0.974, 27.35, 10, False, 0, 0, 0], _
        [44, 2, True, -0.974, -0.228, -0.228, 0.974, 27.35, 10, False, 0, 0, 0], _
        [44, 3, True, -0.974, -0.228, -0.228, 0.974, 27.35, 10, False, 0, 0, 0], _
        [44, 4, True, -0.974, -0.228, -0.228, 0.974, 27.35, 10, False, 0, 0, 0], _
        [45, 0, True, -0.971, 0.237, 0.237, 0.971, 18.1, 2.95, False, 0, 0, 0], _
        [45, 1, True, -0.971, 0.237, 0.237, 0.971, 17.85, 2, False, 0, 0, 0], _
        [45, 2, True, -0.971, 0.237, 0.237, 0.971, 17.65, 1, False, 0, 0, 0], _
        [45, 3, True, -0.971, 0.237, 0.237, 0.971, 17.4, 0.05, False, 0, 0, 0], _
        [46, 0, True, -1, 0, 0, 1, 25, 8, False, 0, 0, 0], _
        [47, 0, True, -1, 0, 0, 1, 23, 8, False, 0, 0, 0], _
        [47, 1, True, -1, 0, 0, 1, 23, 8, False, 0, 0, 0], _
        [47, 2, True, -1, 0, 0, 1, 23, 8, False, 0, 0, 0], _
        [48, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 1, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 2, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 3, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 4, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 5, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 6, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 7, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 8, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 9, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 10, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 11, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 12, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 13, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [48, 14, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [49, 0, True, -1, 0, 0, 1, 24, 7, False, 0, 0, 0], _
        [49, 1, True, -1, 0, 0, 1, 23, 8, False, 0, 0, 0], _
        [49, 2, True, -1, 0, 0, 1, 24, 7, False, 0, 0, 0], _
        [50, 0, True, -1, 0, 0, 1, 23, 8, False, 0, 0, 0], _
        [51, 0, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [51, 1, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [51, 2, False, 0, 0, 0, 0, 0, 0, False, 0, 0, 0], _
        [52, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [53, 0, True, 1, 0, 0, 1, -2, 2, True, 1, 5, 14], _
        [54, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [54, 1, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [54, 2, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [54, 3, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [55, 0, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0], _
        [55, 1, True, -1, 0, 0, 1, 23, 7, False, 0, 0, 0]]

; Chapeaux : [cle, a face, tx face, ty face, a dos, tx dos, ty dos] (bitmap dans
;  le symbole, a = -1 : retourne). Le PNG du jeu est le bitmap de l'original.
Global Const $g_aJamesHatPlacements[11][7] = [ _
        ["cowboy", -1, 18, 0, -1, 19, 1], _
        ["tricorne", -1, 19, -2, 1, 0, -1], _
        ["templier", -1, 24, -9, -1, 22, -4], _
        ["centurion", -1, 22, -9, -1, 21, -8], _
        ["egyptien", -1, 18, -9, -1, 18, -7], _
        ["peruvien", -1, 19, -1, -1, 18, 0], _
        ["trex", -1, 18, -2, -1, 18, -1], _
        ["tizoc", -1, 18, -1, -1, 18, -1], _
        ["noel", -1, 19, -1, -1, 18, 0], _
        ["renne", -1, 23, -7, 1, -4, -7], _
        ["bonhomme_neige", -1, 18, -2, -1, 19, -2]]

; Bouches parlantes : [tx, ty] du bitmap james-bouche-<i+1> dans le symbole.
Global Const $g_aJamesMouthPlacements[4][2] = [ _
        [0, -1], _
        [-1, -1], _
        [-2, -1], _
        [-2, -1]]

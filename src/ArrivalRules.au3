#include-once
#include "CourseTypes.au3"

; Regles de l'arrivee en classe (issue #1199), Manager.hx l. 1085 a 1244.
;
; POURQUOI UN MODULE A PART : la cinematique (School_BuildArrivalCutscene,
; RoomCutscenes.au3) choisit sa variante, son tirage de crash et sa replique de
; debut de cours ; ces choix ne lisent aucun etat de jeu et se testent seuls
; (tests/test_arrival_rules.au3).
;
; L'original a deux arrivees, choisies par cinit._solverInit._teacherData._am
; (newDay) : le premier cours de la journee (scooter, radio, mallette, cravate,
; « Bonjour ») et celui de l'apres-midi (entree directe, scene teintee). Le jeu
; lit le moment de la journee dans Mission_IsMorningCourse.

; if( Std.random(100)<4 ) : le scooter se crashe, 4 fois sur 100.
Global Const $ARRIVAL_CRASH_CHANCE = 4

; Sons de l'arrivee : SBANK.x().play(volume, panoramique).
;   crash().play(0.4, -0.8) ; 800 >> shake(1, 1000) ; 2000;
Global Const $ARRIVAL_SFX_CRASH = "assets/sounds/sfx/50__SFX_crash.wav"
Global Const $ARRIVAL_CRASH_VOLUME = 0.4
Global Const $ARRIVAL_CRASH_PAN = -0.8
Global Const $ARRIVAL_CRASH_SHAKE_POW = 1
Global Const $ARRIVAL_CRASH_SHAKE_MS = 1000
Global Const $ARRIVAL_CRASH_SHAKE_DELAY_MS = 800
Global Const $ARRIVAL_CRASH_WAIT_MS = 2000
;   doorOpen().play(0.2, -1) ; doorCreek().play(0.1, -1) : la porte de l'ecole,
;   hors champ a gauche, apres le passage du scooter.
Global Const $ARRIVAL_SFX_DOOR_OPEN = "assets/sounds/sfx/65__SFX_doorOpen.wav"
Global Const $ARRIVAL_SFX_DOOR_CREEK = "assets/sounds/sfx/58__SFX_doorCreek.wav"
Global Const $ARRIVAL_BUILDING_DOOR_OPEN_VOLUME = 0.2
Global Const $ARRIVAL_BUILDING_DOOR_CREEK_VOLUME = 0.1
Global Const $ARRIVAL_BUILDING_DOOR_PAN = -1
;   au bureau : teacher.setSuitcase(false) ; drop01().play(0.2) -- le son
;   $SKS_SFX_DROP_01 des partitions, et non la famille de chutes.
Global Const $ARRIVAL_SUITCASE_DROP_VOLUME = 0.2
;   « Fight » : 200 >> explosion02().play().
Global Const $ARRIVAL_SFX_FIGHT_BLAST = "assets/sounds/sfx/101__SFX_explosion02.wav"

; « Fight » : fx.bigText(Tx.Fight, 0xD70000) -- rendu par le splash du jeu
; (texte, contour a la luminosite -0.6 de la couleur comme le GlowFilter de
; bigText) ; 200 >> fx.flashBang(0.5, 1700).
Global Const $ARRIVAL_FIGHT_TEXT_COLOR = 0xFFD70000
Global Const $ARRIVAL_FIGHT_OUTLINE_COLOR = 0xFF560000
Global Const $ARRIVAL_FIGHT_DELAY_MS = 200
Global Const $ARRIVAL_FIGHT_FLASH_ALPHA = 0.5
Global Const $ARRIVAL_FIGHT_FLASH_MS = 1700

; Effet apres-midi : Color.getColorizeMatrixFilter(0xFFC600, 0.07, 0.93) sur le
; buffer de la scene. Chaque canal garde 93 % de sa valeur et recoit 7 % de la
; couleur : c'est exactement un aplat de cette couleur a 7 % d'opacite.
Global Const $ARRIVAL_AFTERNOON_TINT_RGB = 0xFFC600
Global Const $ARRIVAL_AFTERNOON_TINT_RATIO = 0.07

; Vrai si le tirage $iRoll (Std.random(100) : 0..99) fait crasher le scooter.
Func ArrivalRules_IsCrash($iRoll)
    Return (Int($iRoll) < $ARRIVAL_CRASH_CHANCE)
EndFunc

; Groupe de random.txt de la replique de debut de cours :
;     teacher.say( switch( subject ) {
;         case S_Math : tg.m_start_maths();
;         case S_Science : tg.m_start_science();
;         case S_History : tg.m_start_history();
;     });
; Les langues (m_start_native, m_start_foreign), commentees dans l'original, ne
; servent que de repli a une matiere inconnue.
Func ArrivalRules_StartSayGroup($iCourseType)
    Switch Int($iCourseType)
        Case $COURSE_TYPE_MATHS
            Return "m_start_maths"
        Case $COURSE_TYPE_SCIENCES
            Return "m_start_science"
        Case $COURSE_TYPE_HISTORY_GEO
            Return "m_start_history"
    EndSwitch
    Return "m_start_native"
EndFunc

;--- Banniere d'arrivee : couleurs (announcePlace, l. 1058 a 1076) ----------------

;     switch(subject) {
;         case S_History : c = 0x99BD09; txt = Tx.History;
;         case S_Science : c = 0x5EEACA; txt = Tx.Science;
;         case S_Math : c = 0xEFB358; txt = Tx.Math;
;     }
;     placeName(txt, c, 2);
;     delayer.add(function() { placeName(Tx.PlaceNameClass, 0xB7C5D5, 1, 28); }, 1000);
Global Const $ARRIVAL_BANNER_RGB_HISTORY = 0x99BD09
Global Const $ARRIVAL_BANNER_RGB_SCIENCES = 0x5EEACA
Global Const $ARRIVAL_BANNER_RGB_MATHS = 0xEFB358
Global Const $ARRIVAL_BANNER_RGB_PLACE = 0xB7C5D5
Global Const $ARRIVAL_BANNER_RGB_ROOM = 0xFFFFFF
; placeName : GlowFilter(Color.setLuminosityInt(col, 0.4), ...).
Global Const $ARRIVAL_BANNER_GLOW_LUMINOSITY = 0.4

; Couleur du nom de la matiere (issue #1292). Blanc hors des trois matieres.
Func ArrivalRules_BannerSubjectRgb($iCourseType)
    Switch Int($iCourseType)
        Case $COURSE_TYPE_HISTORY_GEO
            Return $ARRIVAL_BANNER_RGB_HISTORY
        Case $COURSE_TYPE_SCIENCES
            Return $ARRIVAL_BANNER_RGB_SCIENCES
        Case $COURSE_TYPE_MATHS
            Return $ARRIVAL_BANNER_RGB_MATHS
    EndSwitch
    Return $ARRIVAL_BANNER_RGB_ROOM
EndFunc

; Couleur du contour d'une ligne de banniere : sa couleur ramenee a 40 % de
; luminosite. La « luminosite » de mt.deepnight.Color est la plus forte des trois
; composantes (teinte et saturation gardees) : les trois sont donc reduites dans
; la meme proportion, jusqu'a ce que la plus forte vaille 0,4.
Func ArrivalRules_BannerGlowRgb($iRgb)
    Local $iR = BitAND(BitShift(Int($iRgb), 16), 0xFF)
    Local $iG = BitAND(BitShift(Int($iRgb), 8), 0xFF)
    Local $iB = BitAND(Int($iRgb), 0xFF)
    Local $iMax = $iR
    If $iG > $iMax Then $iMax = $iG
    If $iB > $iMax Then $iMax = $iB
    If $iMax = 0 Then Return 0
    Local $fScale = ($ARRIVAL_BANNER_GLOW_LUMINOSITY * 255) / $iMax
    Return BitOR(BitShift(Int($iR * $fScale), -16), BitShift(Int($iG * $fScale), -8), Int($iB * $fScale))
EndFunc

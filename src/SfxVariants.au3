#include-once

; Variantes de SFX tirees au hasard (issue #1130).
;
; Certains sons reviennent souvent -- une chute d'objet, une main levee -- et
; lasseraient a force d'etre identiques. Chaque famille liste ici ses variantes,
; et le point de jeu qui la joue en tire une au hasard A CHAQUE FOIS, au lieu de
; coder un seul fichier en dur.
;
; Familles :
;   - chute d'objet (objet de classe qui retombe, gobelet dans la corbeille) ;
;   - main levee (Explications, texte d'invocation d'un assistant) ; les sauts
;     de Skully et de Bonaparte jouent le handUp01 de l'original (issue #1342) ;
;   - James touche, eleve touche (issue #1132) : le « Sfx.playOne([teacherHit01,
;     teacherHit02]) » et le « [studentHit01, studentHit02, studentHit03] » de
;     l'original.
;
; Un chemin "@famille" (« @studentHit ») passe a Sound_PlaySfxEx ou dans la
; colonne du chemin d'une partition tire une variante A CHAQUE LECTURE, cf.
; SfxVariants_Resolve.
;
; Volumes au hasard (issue #1132) : l'original joue certains sons a un volume tire
; dans une plage (« write().play(Lib.rnd(0.1, 0.4)) », rafale de « bip02 » entre
; 0.05 et 0.12). Les plages vivent ici, SfxVariants_PickVolumeIn les tire.
;
; POURQUOI UN MODULE A PART : meme raison que TapScatter.au3 (US #1121) -- il ne
; lit aucun global de jeu, et c'est la seule facon de le couvrir depuis tests\.

Global Const $SFX_DROP_VARIANTS[2] = [ _
        "assets/sounds/sfx/33__SFX_drop01.wav", _
        "assets/sounds/sfx/72__SFX_drop02.wav" _
        ]

Global Const $SFX_HAND_UP_VARIANTS[3] = [ _
        "assets/sounds/sfx/47__SFX_handUp01.wav", _
        "assets/sounds/sfx/97__SFX_handUp02.wav", _
        "assets/sounds/sfx/84__SFX_handUp03.wav" _
        ]

Global Const $SFX_TEACHER_HIT_VARIANTS[2] = [ _
        "assets/sounds/sfx/64__SFX_teacherHit01.wav", _
        "assets/sounds/sfx/22__SFX_teacherHit02.wav" _
        ]

Global Const $SFX_STUDENT_HIT_VARIANTS[3] = [ _
        "assets/sounds/sfx/106__SFX_studentHit01.wav", _
        "assets/sounds/sfx/53__SFX_studentHit02.wav", _
        "assets/sounds/sfx/20__SFX_studentHit03.wav" _
        ]

; Noms de famille acceptes a la place d'un chemin (cf. SfxVariants_Resolve).
Global Const $SFX_FAMILY_PREFIX = "@"
Global Const $SFX_FAMILY_DROP = "@drop"
Global Const $SFX_FAMILY_HAND_UP = "@handUp"
Global Const $SFX_FAMILY_TEACHER_HIT = "@teacherHit"
Global Const $SFX_FAMILY_STUDENT_HIT = "@studentHit"

; Plages de volume de l'original (Manager.hx).
Global Const $SFX_VOLUME_RANGE_WRITE[2] = [0.1, 0.4]
Global Const $SFX_VOLUME_RANGE_BIP02[2] = [0.05, 0.12]
; Bruit de criterium (Student.hx l. 940, issue #1342) :
; « criterium().play( Lib.rnd(0.1, 0.7), Lib.rnd(-0.2, 0.2) ) », volume et
; panoramique tires a chaque bruit.
Global Const $SFX_VOLUME_RANGE_CRITERIUM[2] = [0.1, 0.7]
Global Const $SFX_PAN_RANGE_CRITERIUM[2] = [-0.2, 0.2]

; Une variante au hasard, equiprobable. Liste vide = chaine vide (rien a jouer).
Func SfxVariants_Pick($aVariants)
    If Not IsArray($aVariants) Or UBound($aVariants) = 0 Then Return ""
    Return $aVariants[Random(0, UBound($aVariants) - 1, 1)]
EndFunc

; Chemin d'une chute d'objet.
Func SfxVariants_PickDrop()
    Return SfxVariants_Pick($SFX_DROP_VARIANTS)
EndFunc

; Chemin d'une main levee.
Func SfxVariants_PickHandUp()
    Return SfxVariants_Pick($SFX_HAND_UP_VARIANTS)
EndFunc

; Chemin d'un coup recu par James.
Func SfxVariants_PickTeacherHit()
    Return SfxVariants_Pick($SFX_TEACHER_HIT_VARIANTS)
EndFunc

; Chemin d'un coup recu par un eleve.
Func SfxVariants_PickStudentHit()
    Return SfxVariants_Pick($SFX_STUDENT_HIT_VARIANTS)
EndFunc

; Chemin a jouer pour $sPath : une variante tiree au hasard si $sPath nomme une
; famille ("@drop", "@handUp", "@teacherHit", "@studentHit"), $sPath lui-meme
; sinon. Une famille inconnue rend "" (rien a jouer) plutot qu'un chemin faux.
Func SfxVariants_Resolve($sPath)
    Local $s = String($sPath)
    If StringLeft($s, 1) <> $SFX_FAMILY_PREFIX Then Return $s
    Switch $s
        Case $SFX_FAMILY_DROP
            Return SfxVariants_PickDrop()
        Case $SFX_FAMILY_HAND_UP
            Return SfxVariants_PickHandUp()
        Case $SFX_FAMILY_TEACHER_HIT
            Return SfxVariants_PickTeacherHit()
        Case $SFX_FAMILY_STUDENT_HIT
            Return SfxVariants_PickStudentHit()
    EndSwitch
    Return ""
EndFunc

; Volume tire uniformement entre $fMin et $fMax (bornes comprises).
Func SfxVariants_PickVolume($fMin, $fMax)
    Local $fLow = Number($fMin), $fHigh = Number($fMax)
    If $fHigh < $fLow Then
        Local $fSwap = $fLow
        $fLow = $fHigh
        $fHigh = $fSwap
    EndIf
    If $fHigh = $fLow Then Return $fLow
    Return Random($fLow, $fHigh)
EndFunc

; Volume tire dans une plage [min, max] ($SFX_VOLUME_RANGE_*).
Func SfxVariants_PickVolumeIn($aRange)
    If Not IsArray($aRange) Or UBound($aRange) < 2 Then Return 1
    Return SfxVariants_PickVolume($aRange[0], $aRange[1])
EndFunc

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
;   - main levee (sauts de Skully / Bonaparte, Explications, texte d'invocation
;     d'un assistant).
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

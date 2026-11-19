#include-once
#include "..\src\BubbleRules.au3"
#include "_assert.au3"

; Durée des bulles de parole (issue #1291) : les trois formules d'Iso.hx.
Func Test_BubbleRules()
    _Test_Section("BubbleRules")

    _eq(BubbleRules_SayMs("Bonjour."), 1200, "say : 800 ms + 50 par caractere")
    _eq(BubbleRules_AmbiantMs("Bonjour."), 1220, "ambiant : 900 ms + 40 par caractere")
    _eq(BubbleRules_EventMs("Bonjour."), 1600, "event : 1200 ms + 50 par caractere")

    _eq(BubbleRules_SayMs("!"), 850, "say : un caractere")
    _eq(BubbleRules_SayMs(""), 0, "say : texte vide, pas de bulle")
    _eq(BubbleRules_AmbiantMs(""), 0, "ambiant : texte vide, pas de bulle")
    _eq(BubbleRules_EventMs(""), 0, "event : texte vide, pas de bulle")

    ; Les espaces et la ponctuation comptent : str.length de l'original.
    _eq(BubbleRules_SayMs("a b"), 950, "say : l'espace compte")
    _eq(BubbleRules_SayMs("été"), 950, "say : un caractere accentue compte pour un")

    ; Une replique longue : l'ambiance, plus lente au depart, finit plus tot.
    Local $sLong = "Le cours est termine, vous pouvez sortir."
    _eq(BubbleRules_SayMs($sLong), 800 + StringLen($sLong) * 50, "say : replique longue")
    _ok(BubbleRules_AmbiantMs($sLong) < BubbleRules_SayMs($sLong), "ambiant plus court que say sur une replique longue")
    _ok(BubbleRules_EventMs($sLong) > BubbleRules_SayMs($sLong), "event toujours plus long que say")

    ; --- Bouche qui remue : 0,8 image par caractere --------------------------
    _eq(Round(BubbleRules_TalkMs("Bonjour.")), 213, "bouche : 8 caracteres, 6,4 images")
    _eq(BubbleRules_TalkMs(""), 0, "bouche : texte vide, immobile")
    _ok(BubbleRules_TalkMs($sLong) < BubbleRules_SayMs($sLong), "la bouche s'arrete avant la fin de la bulle")
    _eq(BubbleRules_IsTalking(0, 213), True, "bouche : remue au depart")
    _eq(BubbleRules_IsTalking(212, 213), True, "bouche : remue jusqu'au bout de sa duree")
    _eq(BubbleRules_IsTalking(213, 213), False, "bouche : immobile ensuite")
    _eq(BubbleRules_IsTalking(-1, 213), False, "bouche : immobile avant la replique")
    _eq(BubbleRules_IsTalking(0, 0), False, "bouche : immobile pour un texte vide")
    _eq(Round(BubbleRules_MouthHoldMs(0)), 67, "bouche tenue deux images au moins")
    _eq(Round(BubbleRules_MouthHoldMs(0.49)), 67, "premiere moitie du tirage : deux images")
    _eq(Round(BubbleRules_MouthHoldMs(0.5)), 100, "seconde moitie : trois images")
    _eq(Round(BubbleRules_MouthHoldMs(1)), 100, "tirage a 1 : borne a trois images")
EndFunc

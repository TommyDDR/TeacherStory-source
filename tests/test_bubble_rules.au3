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
EndFunc

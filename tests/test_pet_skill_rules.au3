#include-once
#include "..\src\PetSkillRules.au3"
#include "_assert.au3"

; Tests du tirage pondere de l'action de chouchou (issue #1197).
;
; Contrat teste : dans une liste de n actions, chacune pese n sauf la derniere,
; qui pese 1. La regression attrapee est muette en jeu : un retour au tirage
; uniforme ne se voit qu'en comptant les actions obtenues sur des dizaines de
; chouchous.

; Nombre de jets qui designent la position $iPosition d'une liste de $iCount.
Func _Test_PetSkillRolls($iPosition, $iCount)
    Local $iHits = 0
    For $iRoll = 0 To PetSkillRules_TotalWeight($iCount) - 1
        If PetSkillRules_PickPosition($iCount, $iRoll) = $iPosition Then $iHits += 1
    Next
    Return $iHits
EndFunc

Func Test_PetSkillRules()
    _Test_Section("PetSkillRules (tirage pondere #1197)")

    ; --- Poids ---------------------------------------------------------------
    _eq(PetSkillRules_Weight(0, 1), 1, "liste d'une action : poids 1")
    _eq(PetSkillRules_Weight(0, 2), 2, "2 actions : la premiere pese 2")
    _eq(PetSkillRules_Weight(1, 2), 1, "2 actions : la derniere pese 1")
    _eq(PetSkillRules_Weight(0, 3), 3, "3 actions : la premiere pese 3")
    _eq(PetSkillRules_Weight(1, 3), 3, "3 actions : la deuxieme pese 3")
    _eq(PetSkillRules_Weight(2, 3), 1, "3 actions : la derniere pese 1")
    _eq(PetSkillRules_Weight(3, 3), 0, "hors de la liste : poids 0")
    _eq(PetSkillRules_Weight(-1, 3), 0, "position negative : poids 0")
    _eq(PetSkillRules_Weight(0, 0), 0, "liste vide : poids 0")

    _eq(PetSkillRules_TotalWeight(0), 0, "liste vide : aucun jet")
    _eq(PetSkillRules_TotalWeight(1), 1, "1 action : 1 jet")
    _eq(PetSkillRules_TotalWeight(2), 3, "2 actions : 3 jets")
    _eq(PetSkillRules_TotalWeight(3), 7, "3 actions : 7 jets")

    ; --- Chaque position recoit exactement son poids en jets -----------------
    Local $bMatch = True
    For $iCount = 1 To 5
        For $iPosition = 0 To $iCount - 1
            If _Test_PetSkillRolls($iPosition, $iCount) <> PetSkillRules_Weight($iPosition, $iCount) Then $bMatch = False
        Next
    Next
    _ok($bMatch, "chaque position recoit autant de jets que son poids (listes de 1 a 5)")
    _eq(PetSkillRules_PickPosition(3, 0), 0, "3 actions, jet 0 : la premiere")
    _eq(PetSkillRules_PickPosition(3, 2), 0, "3 actions, jet 2 : encore la premiere")
    _eq(PetSkillRules_PickPosition(3, 3), 1, "3 actions, jet 3 : la deuxieme")
    _eq(PetSkillRules_PickPosition(3, 6), 2, "3 actions, jet 6 : la derniere")
    _eq(PetSkillRules_PickPosition(3, 7), -1, "jet hors bornes : -1")
    _eq(PetSkillRules_PickPosition(3, -1), -1, "jet negatif : -1")
    _eq(PetSkillRules_PickPosition(0, 0), -1, "liste vide : -1")

    ; --- Tirage --------------------------------------------------------------
    SRandom(1197)
    _eq(PetSkillRules_Draw(0), -1, "tirage dans une liste vide : -1")
    Local $aSeen[3] = [0, 0, 0]
    Local $bInRange = True
    For $i = 1 To 7000
        Local $iDrawn = PetSkillRules_Draw(3)
        If $iDrawn < 0 Or $iDrawn > 2 Then
            $bInRange = False
            ExitLoop
        EndIf
        $aSeen[$iDrawn] += 1
    Next
    _ok($bInRange, "le tirage reste dans la liste")
    ; Attendu 3000 / 3000 / 1000 : bornes larges, independantes de la graine.
    _ok($aSeen[0] > 2700 And $aSeen[0] < 3300, "3 actions : la premiere sort environ 3 fois sur 7 (" & $aSeen[0] & "/7000)")
    _ok($aSeen[1] > 2700 And $aSeen[1] < 3300, "3 actions : la deuxieme sort environ 3 fois sur 7 (" & $aSeen[1] & "/7000)")
    _ok($aSeen[2] > 800 And $aSeen[2] < 1200, "3 actions : la derniere sort environ 1 fois sur 7 (" & $aSeen[2] & "/7000)")
    Local $bSingle = True
    For $i = 1 To 50
        If PetSkillRules_Draw(1) <> 0 Then $bSingle = False
    Next
    _ok($bSingle, "liste d'une action : toujours elle")
EndFunc

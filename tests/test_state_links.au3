#include-once
#include "..\src\StateLinkRules.au3"
#include "..\src\ClassReviveRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests des etats lies d'un eleve a l'autre et de l'eleve remis en jeu (issue
; #1217) : interlocuteurs de Discute, candidats de la classe inactive, ordre de
; retrait des etats d'inactivite -- et les tables du seed qui les portent.
;
; La regression attrapee est muette en jeu : un bavard qui discute seul, une
; classe endormie qui reste bloquee jusqu'a la sonnerie, un etat qui n'est plus
; retire a la pose ne se voient qu'en jouant des dizaines de cours.

; Indices joints par ",", pour comparer un tableau d'un coup.
Func _Test_SlJoin($aValues)
    Local $sOut = ""
    For $i = 0 To UBound($aValues) - 1
        If $i > 0 Then $sOut &= ","
        $sOut &= $aValues[$i]
    Next
    Return $sOut
EndFunc

; Etats retires a la pose de l'etat $sEtatName, par nom, tries.
Func _Test_SlPoseRemoves($sEtatName)
    Local $aNames[0]
    _Test_ColumnValues("SELECT r.name FROM etat_pose_removes p JOIN etats e ON e.id = p.etat_id " & _
            "JOIN etats r ON r.id = p.removed_etat_id WHERE e.name = '" & StringReplace($sEtatName, "'", "''") & "' " & _
            "ORDER BY r.id", $aNames)
    Return _Test_SlJoin($aNames)
EndFunc

Func Test_StateLinks()
    _Test_Section("StateLinks / ClassRevive (etats lies, classe inactive #1217)")

    ; --- Interlocuteurs de Discute ---------------------------------------------
    ; 0 a lance la discussion avec 1 (source 0), puis 2 avec 0 (source 2) : 0
    ; discute avec 1 et 2. 3 discute avec 4 (source 4), sans lien avec eux.
    Local $aHasChat[6] = [True, True, True, True, True, False]
    Local $aSource[6] = [2, 0, -1, 4, 3, -1]
    _eq(_Test_SlJoin(StateLinkRules_ChatInterlocutors(0, $aSource[0], $aHasChat, $aSource)), "2,1", _
            "0 discute avec sa source (2) et celui qu'il a entraine (1)")
    _eq(_Test_SlJoin(StateLinkRules_ChatInterlocutors(1, $aSource[1], $aHasChat, $aSource)), "0", "1 ne discute qu'avec 0")
    _eq(_Test_SlJoin(StateLinkRules_ChatInterlocutors(3, $aSource[3], $aHasChat, $aSource)), "4", _
            "source et entraine confondus : compte une fois")
    _eq(UBound(StateLinkRules_ChatInterlocutors(5, -1, $aHasChat, $aSource)), 0, "un eleve qui ne discute pas n'a personne")

    ; 0 perd Discute : ceux qui le comptaient sont retrouves avec sa source d'avant.
    $aHasChat[0] = False
    _eq(_Test_SlJoin(StateLinkRules_ChatInterlocutors(0, 2, $aHasChat, $aSource)), "2,1", _
            "0 parti : sa source d'avant et celui qu'il avait entraine")
    _eq(UBound(StateLinkRules_ChatInterlocutors(1, $aSource[1], $aHasChat, $aSource)), 0, _
            "1 n'a plus personne : il perd Discute")
    _eq(UBound(StateLinkRules_ChatInterlocutors(2, $aSource[2], $aHasChat, $aSource)), 0, _
            "2 n'a plus personne non plus")

    ; Un partenaire qui garde un interlocuteur garde Discute.
    Local $aHasChat2[3] = [False, True, True]
    Local $aSource2[3] = [-1, 0, 1]
    _eq(_Test_SlJoin(StateLinkRules_ChatInterlocutors(1, $aSource2[1], $aHasChat2, $aSource2)), "2", _
            "1 perd 0 mais discute encore avec 2")
    Local $aHasSelf[2] = [True, False]
    Local $aSourceSelf[2] = [0, -1]
    _eq(UBound(StateLinkRules_ChatInterlocutors(0, 0, $aHasSelf, $aSourceSelf)), 0, "jamais soi-meme")

    ; --- Classe inactive : candidats -------------------------------------------
    Local $aActive[4] = [False, False, False, False]
    Local $aBeaten[4] = [True, False, False, True]
    _eq(_Test_SlJoin(ClassReviveRules_Candidates($aActive, $aBeaten)), "1,2", "les non battus inactifs sont tires")
    $aActive[2] = True
    _eq(UBound(ClassReviveRules_Candidates($aActive, $aBeaten)), 0, "un eleve actif : rien a faire")
    Local $aActiveAll[2] = [False, False]
    Local $aBeatenAll[2] = [True, True]
    _eq(UBound(ClassReviveRules_Candidates($aActiveAll, $aBeatenAll)), 0, "tous battus : rien a faire")
    ; Un battu actif ne compte pas (garde de l'original : battu teste d'abord).
    Local $aActiveBeaten[2] = [True, False]
    Local $aBeatenFirst[2] = [True, False]
    _eq(_Test_SlJoin(ClassReviveRules_Candidates($aActiveBeaten, $aBeatenFirst)), "1", "un battu n'est jamais compte actif")

    ; --- Ordre de retrait des etats d'inactivite (Data \x08\x14Jt) -------------
    _eq(_Test_SlJoin($CLASS_REVIVE_INACTIVE_ETATS), "0,5,6,9,25", "Endormi, Tetanise, KO, Invisible, Travail personnel")

    ; --- Seed : etats retires a la pose (St, methode 4869) ---------------------
    _eq(_Test_Orphans("etat_pose_removes", "etat_id", "etats"), 0, "etat_pose_removes.etat_id -> etats")
    _eq(_Test_Orphans("etat_pose_removes", "removed_etat_id", "etats"), 0, "etat_pose_removes.removed_etat_id -> etats")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT etat_id) FROM etat_pose_removes"), 3, "seuls Endormi, KO et Travail personnel en retirent")
    Local $sSilenced = "Mort de rire,Mastication,Discute,Critérium,Chantonne,Supplice vaudou,Démotivant"
    _eq(_Test_SlPoseRemoves("Endormi"), $sSilenced, "Endormi fait taire l'eleve")
    _eq(_Test_SlPoseRemoves("KO"), $sSilenced, "KO : la meme liste")
    _eq(_Test_SlPoseRemoves("Travail personnel"), "Mort de rire,Débile,Discute,Critérium,Chantonne,Supplice vaudou,Démotivant", _
            "Travail personnel : sans Mastication, avec Débile")
    _eq(_Test_SlPoseRemoves("Tétanisé"), "", "Tetanise ne retire rien")
    _eq(_Test_SlPoseRemoves("Invisible"), "", "Invisible ne retire rien")

    ; --- Seed : ennui du tour reserve a l'eleve actif (St, methode 4803) -------
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_effets f JOIN etats e ON e.id = f.etat_id WHERE e.name IN ('Boude', 'Dans la lune') " & _
            "AND f.timing = 'turn_start' AND f.stat = 'boredom' AND f.condition_key = 'if_active'"), 2, _
            "Boude et Dans la lune : +1 ennui seulement a un eleve actif")
EndFunc

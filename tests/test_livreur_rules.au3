#include-once
#include "..\src\LivreurRules.au3"
#include "_assert.au3"

; Achats au budget mis en scene (issue #1211) : replique du livreur selon le
; niveau (iso/Livreur.sayDelivered) et geste d'achat de James (TAction.Buy).

Func Test_LivreurRules()
    _Test_Section("Livreur et geste d'achat (#1211)")

    ; --- Replique du livreur ---------------------------------------------------
    _eq(LivreurRules_DeliverGroup(1), "m_deliver1", "niveau 1 : m_deliver1")
    _eq(LivreurRules_DeliverGroup(5), "m_deliver1", "niveau 5 : encore m_deliver1")
    _eq(LivreurRules_DeliverGroup(6), "m_deliver2", "niveau 6 : m_deliver2")
    _eq(LivreurRules_DeliverGroup(12), "m_deliver2", "niveau 12 : encore m_deliver2")
    _eq(LivreurRules_DeliverGroup(13), "m_deliver3", "niveau 13 : m_deliver3")
    _eq(LivreurRules_DeliverGroup(16), "m_deliver3", "niveau 16 : encore m_deliver3")
    _eq(LivreurRules_DeliverGroup(17), "m_deliver4", "niveau 17 : m_deliver4")
    _eq(LivreurRules_DeliverGroup(40), "m_deliver4", "au-dela : m_deliver4")

    ; --- Geste d'achat ---------------------------------------------------------
    Local $iDir = -1, $fPullX = 9, $fPullY = 9, $bPoint = False
    LivreurRules_BuyGesture($LIVREUR_PLACE_CLASS, False, $iDir, $fPullX, $fPullY, $bPoint)
    _eq($iDir & "|" & $fPullX & "|" & $fPullY & "|" & $bPoint, "3|-0.2|0|True", "classe : dir 3, pull(-0.2, 0), pointe")
    LivreurRules_BuyGesture($LIVREUR_PLACE_HOME, False, $iDir, $fPullX, $fPullY, $bPoint)
    _eq($iDir & "|" & $fPullX & "|" & $fPullY & "|" & $bPoint, "3|-0.2|0|True", "maison : comme en classe")
    LivreurRules_BuyGesture($LIVREUR_PLACE_HOME, True, $iDir, $fPullX, $fPullY, $bPoint)
    _eq($bPoint, False, "maison en pyjama : pas de pointage")
    LivreurRules_BuyGesture($LIVREUR_PLACE_STAFF, False, $iDir, $fPullX, $fPullY, $bPoint)
    _eq($iDir & "|" & $fPullX & "|" & $fPullY & "|" & $bPoint, "0|0|-0.2|True", "salle des profs : dir 0, pull(0, -0.2), pointe")
    _eq($LIVREUR_BUY_TURN_MS & "," & $LIVREUR_BUY_POINT_MS & "," & $LIVREUR_BUY_SAY_MS & "," & _
            $LIVREUR_BUY_PULL_BACK_MS & "," & $LIVREUR_BUY_END_MS, "300,200,600,200,100", "geste : 300, 200, 600, pull 200, 100")
EndFunc

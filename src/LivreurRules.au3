#include-once

; ============================================================================
; Regles pures des achats au budget mis en scene (issue #1211)
; ----------------------------------------------------------------------------
; Choix sans etat du livreur et du geste d'achat de James, testes a part
; (tests/test_livreur_rules.au3). Les sources de l'original sont recopiees
; au-dessus de chaque regle.
; ============================================================================

; Lieux de l'achat : Manager.curPlace de l'original.
Global Enum $LIVREUR_PLACE_CLASS = 0, $LIVREUR_PLACE_HOME, $LIVREUR_PLACE_STAFF

; iso/Livreur.sayDelivered : la replique depend du niveau de James.
;
;     if( teacher.data.level<=5 )       ambiant(tg.m_deliver1());
;     else if( teacher.data.level<=12 ) ambiant(tg.m_deliver2());
;     else if( teacher.data.level<=16 ) ambiant(tg.m_deliver3());
;     else                              ambiant(tg.m_deliver4());
Global Const $LIVREUR_DELIVER_MAX_LEVEL_1 = 5
Global Const $LIVREUR_DELIVER_MAX_LEVEL_2 = 12
Global Const $LIVREUR_DELIVER_MAX_LEVEL_3 = 16

Func LivreurRules_DeliverGroup($iLevel)
    $iLevel = Int($iLevel)
    If $iLevel <= $LIVREUR_DELIVER_MAX_LEVEL_1 Then Return "m_deliver1"
    If $iLevel <= $LIVREUR_DELIVER_MAX_LEVEL_2 Then Return "m_deliver2"
    If $iLevel <= $LIVREUR_DELIVER_MAX_LEVEL_3 Then Return "m_deliver3"
    Return "m_deliver4"
EndFunc

; Geste d'achat de James (TAction.Buy, Manager.hx l. 6344) :
;
;     if( at(Class) || at(Home) ) {
;         t.setDir(3); 300;
;         if( !t.hasPyjama() ) { t.pull(-0.2, 0); t.setAnim(TA_Point); fx.airWave(t, teacher.getDir()); }
;     }
;     else {
;         t.setDir(0); 300;
;         t.pull(0, -0.2); t.setAnim(TA_Point); fx.airWave(t, teacher.getDir());
;     }
;     200;
;     t.say(Tx.T_Exclamation({_word:odata.name}));
;     600;
;     t.pull(0, 0, 200); 100;
;     t.setAnim();
Global Const $LIVREUR_BUY_TURN_MS = 300
Global Const $LIVREUR_BUY_POINT_MS = 200
Global Const $LIVREUR_BUY_SAY_MS = 600
Global Const $LIVREUR_BUY_PULL_BACK_MS = 200
Global Const $LIVREUR_BUY_END_MS = 100
Global Const $LIVREUR_BUY_PULL = 0.2

; Direction (original), pull et pointage du geste selon le lieu. Le pyjama
; n'existe qu'a la maison ; la salle des profs pointe toujours.
Func LivreurRules_BuyGesture($iPlace, $bPyjama, ByRef $iDir, ByRef $fPullX, ByRef $fPullY, ByRef $bPoint)
    If $iPlace = $LIVREUR_PLACE_STAFF Then
        $iDir = 0
        $fPullX = 0
        $fPullY = -$LIVREUR_BUY_PULL
        $bPoint = True
        Return
    EndIf
    $iDir = 3
    $fPullX = -$LIVREUR_BUY_PULL
    $fPullY = 0
    $bPoint = Not $bPyjama
EndFunc

#include-once
#include <GDIPlus.au3>

; ============================================================================
; Annonces flottantes "Tour X" (issue #535) et "Choisissez 1 action" (#1201)
; ----------------------------------------------------------------------------
; announce() de l'original (Manager.hx l. 4383), appele par onBeginTurn :
; - en classe, a chaque nouveau tour : "Tour X" (cle "AnnounceTurn") ;
; - hors classe (salle des profs, maison), au 1er tour seulement, ni en arret
;   maladie : "Choisissez 1 action" (cle "AnnounceOneAction").
; En classe, l'annonce part au debut du tirage de la main d'actions
; (Skills_RollTurnHand -> SkillRoulette_Start), une seule fois au vrai passage
; de tour (pas sur un reroll ni sur les tirages "plus de choix").
;
; Animation (tweens de announce()) :
; - texte police 3, blanc, centre en X ;
; - part du bas de l'ecran et monte en ease-out en 500 ms, en apparaissant en
;   300 ms ;
; - 1000 ms apres le depart, glisse de +50 px source vers la droite en ease-in
;   et s'efface, en 1200 ms.
; L'annonce ne vit que dans la scene ou elle est partie.
; ============================================================================

Global Const $TURN_ANNOUNCE_KEY = "AnnounceTurn" ; cle L10n, resolue au rendu
Global Const $TURN_ANNOUNCE_ONE_ACTION_KEY = "AnnounceOneAction"
Global Const $TURN_ANNOUNCE_FONT = 3
Global Const $TURN_ANNOUNCE_COLOR = 0xFFFFFF ; blanc (RGB, combine a l'alpha au rendu)
Global Const $TURN_ANNOUNCE_RISE_MS = 500
Global Const $TURN_ANNOUNCE_FADE_IN_MS = 300
Global Const $TURN_ANNOUNCE_HOLD_MS = 500
Global Const $TURN_ANNOUNCE_EXIT_MS = 1200
Global Const $TURN_ANNOUNCE_TARGET_Y = 220
Global Const $TURN_ANNOUNCE_EXIT_DX = 100 ; 50 px source

Global $g_hTurnAnnounceTimer = 0   ; TimerInit() de l'anim, 0 = inactif
Global $g_sTurnAnnounceKey = ""    ; cle L10n de l'annonce en cours
Global $g_iTurnAnnounceNumber = 0  ; numero du tour ("Tour X")
Global $g_iTurnAnnounceScene = -1  ; type de scene ou l'annonce est partie

; Arme le texte flottant "Tour X" pour le numero de tour donne.
Func TurnAnnounce_Trigger($iTurn)
    $g_iTurnAnnounceNumber = Int($iTurn)
    TurnAnnounce_Start($TURN_ANNOUNCE_KEY)
EndFunc

; Hors classe, premier tour : "Choisissez 1 action" (onBeginTurn de l'original :
; ni arret maladie ni mode photo).
Func TurnAnnounce_TriggerOneAction()
    TurnAnnounce_Start($TURN_ANNOUNCE_ONE_ACTION_KEY)
EndFunc

Func TurnAnnounce_Start($sKey)
    ; Animations coupees (US #1075) : pas de texte flottant.
    If Anim_IsDisabled() Then Return
    $g_sTurnAnnounceKey = $sKey
    $g_iTurnAnnounceScene = $g_tScene[$SCENE_ACTIVE_TYPE]
    $g_hTurnAnnounceTimer = TimerInit()
EndFunc

; Dessine l'annonce en cours (espace game view). A appeler dans le meme pipeline
; que AssistantComposit_DrawInvocation.
Func TurnAnnounce_Draw($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_hTurnAnnounceTimer = 0 Then Return

    Local $iElapsed = TimerDiff($g_hTurnAnnounceTimer)
    Local $iTotal = TurnAnnounce_TotalMs()
    If $iElapsed >= $iTotal Or $g_tScene[$SCENE_ACTIVE_TYPE] <> $g_iTurnAnnounceScene Then
        $g_hTurnAnnounceTimer = 0
        Return
    EndIf

    Local $sText
    If $g_sTurnAnnounceKey = $TURN_ANNOUNCE_KEY Then
        $sText = L10n_Get($TURN_ANNOUNCE_KEY, __L10n_P("n", $g_iTurnAnnounceNumber))
    Else
        $sText = L10n_Get($g_sTurnAnnounceKey)
    EndIf

    ; Mesure du texte pour le centrage horizontal dans la game view.
    Local $iTextWidth = Render_NormalizeFontSize($TURN_ANNOUNCE_FONT)
    Local $iTextHeight = $iTextWidth
    Local $aMeasure = Render_MeasureSmallText($hGraphics, $sText, $TURN_ANNOUNCE_FONT)
    If IsArray($aMeasure) Then
        $iTextWidth = $aMeasure[0]
        $iTextHeight = $aMeasure[1]
    EndIf
    Local $iCenterX = Int(($GAME_VIEW_WIDTH - $iTextWidth) / 2)
    Local $iStartY = $GAME_VIEW_HEIGHT + $iTextHeight ; hors ecran, en bas

    Local $iDx = 0
    Local $fY = $TURN_ANNOUNCE_TARGET_Y
    Local $fAlpha = 1.0
    TurnAnnounce_ComputePhase($iElapsed, $iStartY, $iDx, $fY, $fAlpha)

    Local $iAlpha255 = Int(255 * $fAlpha)
    If $iAlpha255 < 0 Then $iAlpha255 = 0
    If $iAlpha255 > 255 Then $iAlpha255 = 255
    Local $iColor = BitOR(BitShift($iAlpha255, -24), $TURN_ANNOUNCE_COLOR) ; blanc + alpha
    ; Boite de layout dimensionnee au texte (+ marge) pour ne pas le tronquer.
    Render_DrawSmallTextOnGraphics($hGraphics, $sText, $iCenterX + $iDx, Int($fY), $TURN_ANNOUNCE_FONT, $iColor, $iTextWidth + 16, $iTextHeight + 8)
EndFunc

; Duree totale d'une annonce.
Func TurnAnnounce_TotalMs()
    Return $TURN_ANNOUNCE_RISE_MS + $TURN_ANNOUNCE_HOLD_MS + $TURN_ANNOUNCE_EXIT_MS
EndFunc

; Les tweens de announce() a l'instant $iElapsed : hauteur du texte, glissement
; horizontal et opacite. $iStartY : depart, sous le bas de l'ecran. Partage avec
; « Rejouez ! » (ReplayText.au3), que l'original annonce par le meme announce().
Func TurnAnnounce_ComputePhase($iElapsed, $iStartY, ByRef $iDx, ByRef $fY, ByRef $fAlpha)
    $iDx = 0
    $fY = $TURN_ANNOUNCE_TARGET_Y
    $fAlpha = 1.0
    Local $fT = 0
    If $iElapsed < $TURN_ANNOUNCE_RISE_MS Then
        ; Montee ease-out jusqu'a la ligne d'arret, fondu d'entree plus court.
        $fT = $iElapsed / $TURN_ANNOUNCE_RISE_MS
        Local $fEase = 1.0 - (1.0 - $fT) * (1.0 - $fT)
        $fY = $iStartY + $fEase * ($TURN_ANNOUNCE_TARGET_Y - $iStartY)
        $fAlpha = $iElapsed / $TURN_ANNOUNCE_FADE_IN_MS
        If $fAlpha > 1.0 Then $fAlpha = 1.0
    ElseIf $iElapsed < $TURN_ANNOUNCE_RISE_MS + $TURN_ANNOUNCE_HOLD_MS Then
        ; Arret sur la ligne.
    Else
        ; Sortie : glissement ease-in vers la droite, fondu ease-in-out.
        $fT = ($iElapsed - $TURN_ANNOUNCE_RISE_MS - $TURN_ANNOUNCE_HOLD_MS) / $TURN_ANNOUNCE_EXIT_MS
        $iDx = Int($fT * $fT * $TURN_ANNOUNCE_EXIT_DX)
        $fAlpha = 1.0 - $fT * $fT * (3.0 - 2.0 * $fT)
    EndIf
EndFunc

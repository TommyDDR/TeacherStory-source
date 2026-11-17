#include-once

; ============================================================================
;  TurnEndWarning.au3
;  Alerte de fin de cours (issue #533).
;
;  Au tirage de la main d'actions (Skills_RollTurnHand -> SkillRoulette_Start),
;  quand il ne reste que quelques tours de jeu dans le cours, on avertit le
;  joueur via une popup « style XP » (Render_DrawSimpleHelperPopupToGraphics)
;  avec un fond specifique ($COLOR_POPUP_WARNING_BG), ancree juste au-dessus du
;  compteur de tours du HUD.
;
;  Temporisee et auto-disparaissante, sur le modele de la popup d'attaque
;  d'eleve (StudentAttacks_*Popup) : Trigger arme la duree, Update la decremente
;  chaque frame, DrawOverlay la dessine tant qu'elle est active.
; ============================================================================

Global Const $TURN_END_WARNING_DURATION_MS = 3000
; Nombre de tours restants qui declenche l'alerte (une seule fois, a ce tour).
Global Const $TURN_END_WARNING_TRIGGER_TURNS = 3

Global $g_iTurnEndWarningRemainingMs = 0
Global $g_iTurnEndWarningTurns = 0

; Arme la popup pour $TURN_END_WARNING_DURATION_MS, en memorisant le nombre de
; tours restants a afficher.
Func TurnEndWarning_Trigger($iTurns)
    $g_iTurnEndWarningTurns = Int($iTurns)
    $g_iTurnEndWarningRemainingMs = $TURN_END_WARNING_DURATION_MS
EndFunc

; A appeler chaque frame en classe : decremente la duree et efface a expiration.
Func TurnEndWarning_Update()
    If $g_iTurnEndWarningRemainingMs <= 0 Then
        Return
    EndIf
    $g_iTurnEndWarningRemainingMs -= Int($g_tEngine[$ENGINE_DELTA_MS])
    If $g_iTurnEndWarningRemainingMs <= 0 Then
        $g_iTurnEndWarningRemainingMs = 0
        $g_iTurnEndWarningTurns = 0
    EndIf
EndFunc

; Efface immediatement l'alerte (issue #577). Appelee au changement de scene :
; sinon le minuteur, mis a jour uniquement en classe, gele et l'alerte ressurgit
; au retour en cours.
Func TurnEndWarning_Reset()
    $g_iTurnEndWarningRemainingMs = 0
    $g_iTurnEndWarningTurns = 0
EndFunc

; Overlay dessine par-dessus le HUD : popup ancree au-dessus du compteur de tours.
Func TurnEndWarning_DrawOverlay($hGraphics)
    If $g_iTurnEndWarningRemainingMs <= 0 Then
        Return
    EndIf

    ; La cle vient de l'export d'origine (docs/textes/*.bin) : son emphase est
    ; notee « **...** », que le markup couleur des popups ne connait pas, et ses
    ; « _ » sont les espaces insecables de l'export. On convertit les deux au
    ; rendu plutot que de diverger de l'export (cf. LowSelfControlWarning).
    Local $sContent = StringReplace(L10n_Get("Tip_TimeWarning", __L10n_P("n", $g_iTurnEndWarningTurns)), "_", " ")
    $sContent = Render_BoldMarkupToColorMarkup($sContent)

    ; Ancre = centre horizontal du compteur de tours du HUD, juste au-dessus.
    ; La popup n'est PAS centree sur l'ancre : comme le compteur est au bord droit,
    ; le clamping de Render_DrawPopupChrome decale la popup vers la gauche pour
    ; rester a l'ecran (sinon coupee a droite), le pointeur reste sur le compteur.
    Local $iAnchorX = Render_HudScaled(302.5)
    Local $iAnchorY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled(30)
    ; Meme alerte au meme endroit : son calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sKey = $sContent & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "turn_end_warning", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "turn_end_warning")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sContent, $COLOR_POPUP_WARNING_BG, False, $COLOR_POPUP_BORDER, false, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 150)
    PopupAnim_EndLayer($hGraphics, "turn_end_warning", False, $sKey)
EndFunc

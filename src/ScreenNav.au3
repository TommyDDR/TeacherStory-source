#include-once
#include "ScreenNavRules.au3"

; ============================================================================
; Touche Retour arriere : retour a la page precedente (issue #1319)
; ----------------------------------------------------------------------------
; Regles de l'historique : ScreenNavRules.au3. Ici :
;   - ScreenNav_Track (Input_Handle, chaque frame) : detecte un changement
;     d'ecran, d'ou qu'il vienne (bandeau, tableau de liege, boutons...), et
;     empile l'ecran quitte. Aucun point d'entree des ecrans n'a a s'en soucier ;
;   - ScreenNav_HandleKeyboard (Input_Handle) : au front de Retour arriere, ferme
;     d'abord la fenetre modale ouverte, sinon remonte d'un niveau dans l'ecran
;     (sujet du forum vers la liste), sinon revient a l'ecran precedent.
; ============================================================================

Global Const $SCREEN_NAV_VK_BACK = 0x08

Global $g_aScreenNavHistory[0]
; Ecran vu a la frame precedente.
Global $g_iScreenNavLast = $SCREEN_NAV_GAME

; Ecran hors jeu affiche (meme priorite que Input_HandleMouse).
Func ScreenNav_GetCurrent()
    If GrandesVacances_IsActive() Then Return $SCREEN_NAV_GRANDES_VACANCES
    If ChezSoi_IsActive() Then Return $SCREEN_NAV_CHEZ_SOI
    If RankingScreen_IsActive() Then Return $SCREEN_NAV_RANKING
    If ForumScreen_IsActive() Then Return $SCREEN_NAV_FORUM
    Return $SCREEN_NAV_GAME
EndFunc

; Une fois par frame : l'ecran quitte depuis la frame precedente est empile.
Func ScreenNav_Track()
    Local $iCurrent = ScreenNav_GetCurrent()
    If $iCurrent = $g_iScreenNavLast Then Return
    ScreenNavRules_Push($g_aScreenNavHistory, $g_iScreenNavLast)
    $g_iScreenNavLast = $iCurrent
EndFunc

; Front de la touche Retour arriere.
Func ScreenNav_HandleKeyboard()
    Static $bBackDown = False
    Local $bBackNow = Input_IsKeyDown($SCREEN_NAV_VK_BACK)
    Local $bEdge = ($bBackNow And Not $bBackDown)
    $bBackDown = $bBackNow
    If $bEdge Then ScreenNav_HandleBack()
EndFunc

; Retour arriere. Renvoie True si quelque chose a ete ferme ou quitte.
Func ScreenNav_HandleBack()
    ; Interface verrouillee : la bulle du tutoriel attend un clic. La reponse a
    ; une main levee n'a pas d'annulation : elle n'est pas dans la liste, seul ce
    ; qui est ouvert par-dessus se ferme (issue #1478).
    If Tutorial_IsVisible() Then Return False

    ; 1. Fenetre modale ouverte : la fermer, comme un clic.
    If MessageOverlay_IsOpen() Then
        MessageOverlay_Close()
        Return True
    EndIf
    If ErrorOverlay_IsOpen() Then
        ErrorOverlay_Close()
        Return True
    EndIf
    If PetUnlockOverlay_IsOpen() Then
        PetUnlockOverlay_Close()
        Return True
    EndIf
    If ValeurTableau_IsOpen() Then
        ValeurTableau_Close()
        Return True
    EndIf
    If KidsDrawing_IsOpen() Then
        KidsDrawing_Close()
        Return True
    EndIf
    If BuyPopup_IsOpen() Then
        BuyPopup_Close()
        Return True
    EndIf
    If HelpTutoPopup_IsOpen() Then
        HelpTutoPopup_Cancel()
        Return True
    EndIf
    If ControlsHelp_IsOpen() Then
        ControlsHelp_Cancel()
        Return True
    EndIf
    If StudentInfo_IsDetailOpen() Then
        StudentInfo_CloseDetail()
        Return True
    EndIf

    ; 2. Niveau superieur dans l'ecran.
    If ForumScreen_IsActive() And ForumScreen_HandleBack() Then Return True

    ; 3. Ecran precedent.
    Return ScreenNav_GoBack()
EndFunc

; Revient a l'ecran precedent de l'historique (le jeu s'il est epuise). Rien dans
; le jeu lui-meme : il n'y a pas de page avant lui.
Func ScreenNav_GoBack()
    Local $iCurrent = ScreenNav_GetCurrent()
    If $iCurrent = $SCREEN_NAV_GAME Then Return False
    Local $iTarget = ScreenNavRules_PopTarget($g_aScreenNavHistory, $iCurrent)
    If $iTarget < 0 Then $iTarget = $SCREEN_NAV_GAME
    ScreenNav_Show($iTarget)
    ; Un retour n'empile rien : sinon deux retours feraient un aller-retour.
    $g_iScreenNavLast = ScreenNav_GetCurrent()
    Return True
EndFunc

; Affiche l'ecran $iScreen en quittant les autres (RankingScreen_Enter et
; ForumScreen_Enter quittent deja les autres ecrans).
Func ScreenNav_Show($iScreen)
    Switch $iScreen
        Case $SCREEN_NAV_CHEZ_SOI
            GrandesVacances_Exit()
            RankingScreen_Exit()
            ForumScreen_Exit()
            ChezSoi_Enter()
        Case $SCREEN_NAV_RANKING
            RankingScreen_Enter()
        Case $SCREEN_NAV_FORUM
            ForumScreen_Enter()
        Case Else
            ChezSoi_Exit()
            GrandesVacances_Exit()
            RankingScreen_Exit()
            ForumScreen_Exit()
    EndSwitch
EndFunc

#include-once
#include "QualityRules.au3"

; ============================================================================
; Qualite reduite de l'original (Const.LOWQ, issue #1297) : touche Q
; ----------------------------------------------------------------------------
; Manager.hx l. 8716 : `if( Key.isToggled(Keyboard.Q) ) { Const.LOWQ = !LOWQ;
; pop(teacher, LOWQ ? Tx.LowQuality : Tx.StandardQuality, 0xFF00FF, false) }`.
; Le 4e argument de pop est sa duree (false = 0) : le texte glisse de cote et
; repart aussitot, comme tout pop lateral.
;
; Un seul point de lecture, Quality_IsLow(), sur le modele d'Anim_IsDisabled().
; Ce qui le lit, dans l'ordre du tableau de l'issue :
;   - HudOrbFx_Update : pas de bouillonnement de la jauge de self-control ;
;   - moteur de particules (Engine_SetLowQuality, pose ici) : plafond de 40,
;     effectifs reduits, pas d'impact des projectiles de projDots ;
;   - Render_DrawMaskedWallCompositeToGraphics : pas de trou dans le mur ;
;   - CineBands_Set : bandes sans fondu ni glissement (aussi sous 25 i/s) ;
;   - TeacherCutscene_StartScreenShake : tremblement coupe (sauf sous 25 i/s) ;
;   - GameFeedbackBook_Defeat : ni explosion ni flash quand un eleve progresse ;
;   - OffClassAmbience : plasma une image sur quatre, ni feuilles, ni neige,
;     ni eclairs ;
;   - StreetSmoke_EmitIfDue : pas de fumee de la moto ;
;   - Bus_DrawToGraphics : carrosserie figee.
;
; Ecart voulu : l'original perd le reglage a chaque rechargement. Il est garde
; ici dans les reglages applicatifs (app_settings, comme le volume), pour qu'un
; joueur sur machine lente n'ait pas a le rebasculer a chaque lancement. Pas de
; bascule automatique, comme l'original.
; ============================================================================

Global $g_bQualityLow = False

Func Quality_IsLow()
    Return $g_bQualityLow
EndFunc

; Pose l'etat et le transmet au moteur de particules.
Func Quality_Set($bLow)
    $g_bQualityLow = ($bLow ? True : False)
    Engine_SetLowQuality($g_bQualityLow)
EndFunc

; Cadence mesuree du jeu, lue par les seuils de l'original (0 la premiere seconde).
Func Quality_GetFps()
    Return Int($g_tEngine[$ENGINE_LAST_FPS])
EndFunc

; Touche Q, en dev comme en release. Appelee par Input_Handle apres les outils
; de dev (le selecteur d'attaque capte les lettres et sort avant). Les ecrans
; plein ecran masquent James : la touche n'y fait rien.
Func Quality_HandleKeyboard()
    Static Local $bKeyDown = False
    Local $bKeyNow = Input_IsKeyDown(0x51)
    Local $bPressed = ($bKeyNow And Not $bKeyDown)
    $bKeyDown = $bKeyNow
    If Not $bPressed Then Return
    If Quality_IsScreenBlocked() Then Return
    Quality_Toggle()
EndFunc

Func Quality_IsScreenBlocked()
    If Game_IsMusicBlocked() Then Return True
    If ChezSoi_IsActive() Or GrandesVacances_IsActive() Then Return True
    If RankingScreen_IsActive() Or ForumScreen_IsActive() Then Return True
    Return False
EndFunc

Func Quality_Toggle()
    Quality_Set(Not $g_bQualityLow)
    Quality_Persist()
    Log_Info("Qualite " & ($g_bQualityLow ? "reduite" : "normale"))
    SkillScore_PopText($SKS_WHO_TEACHER, L10n_Get($g_bQualityLow ? "LowQuality" : "StandardQuality"), _
            $QUALITY_POP_RGB, 0)
EndFunc

;--- Sauvegarde ------------------------------------------------------------------

; Relu a l'ouverture de la sauvegarde (Game_OpenSave), partie en cours ou non.
Func Quality_LoadFromDb()
    Quality_Set(QualityRules_FromStored(Save_GetSetting($QUALITY_SETTING_KEY, "0")))
EndFunc

Func Quality_Persist()
    Save_SetSetting($QUALITY_SETTING_KEY, QualityRules_ToStored($g_bQualityLow))
EndFunc

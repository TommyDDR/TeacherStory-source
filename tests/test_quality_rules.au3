#include-once
#include "..\src\QualityRules.au3"
#include "_assert.au3"

; Qualite reduite de l'original (Const.LOWQ, issue #1297).
;
;   1. Les regles pures : seuils de cadence de setCine et de shake, cadence du
;      plasma, valeur stockee.
;   2. Le cablage : chaque effet du tableau de l'issue lit la qualite. Un oubli ne
;      casse rien, il remet seulement le cout en qualite reduite : il ne se
;      verrait qu'au profiler.

Func Test_QualityRules()
    _Test_Section("Qualite reduite (#1297)")

    ; --- 1. Regles pures -----------------------------------------------------------
    ; setCine : `Const.LOWQ || fps<=25`, cadence inconnue (0) = pas lente.
    _ok(QualityRules_CineInstant(True, 60), "bandes sans fondu en qualite reduite")
    _ok(Not QualityRules_CineInstant(False, 60), "bandes en fondu en qualite normale a 60 i/s")
    _ok(QualityRules_CineInstant(False, 25), "bandes sans fondu a 25 i/s (<=)")
    _ok(Not QualityRules_CineInstant(False, 26), "bandes en fondu a 26 i/s")
    _ok(Not QualityRules_CineInstant(False, 0), "cadence inconnue : bandes en fondu")

    ; shake : `!Const.LOWQ || fps<25`.
    _ok(QualityRules_ScreenShakeAllowed(False, 10), "tremblement en qualite normale, meme lente")
    _ok(Not QualityRules_ScreenShakeAllowed(True, 60), "pas de tremblement en qualite reduite a 60 i/s")
    _ok(Not QualityRules_ScreenShakeAllowed(True, 25), "pas de tremblement en qualite reduite a 25 i/s (<)")
    _ok(QualityRules_ScreenShakeAllowed(True, 24), "tremblement en qualite reduite sous 25 i/s")
    _ok(Not QualityRules_ScreenShakeAllowed(True, 0), "cadence inconnue : pas de tremblement en qualite reduite")

    ; Plasma : une image sur deux, une sur quatre en qualite reduite.
    _eq(QualityRules_PlasmaRefreshMs(False, 67), 67, "plasma en qualite normale")
    _eq(QualityRules_PlasmaRefreshMs(True, 67), 134, "plasma deux fois moins souvent en qualite reduite")

    ; Valeur stockee.
    _eq(QualityRules_ToStored(True), 1, "qualite reduite stockee 1")
    _eq(QualityRules_ToStored(False), 0, "qualite normale stockee 0")
    _ok(QualityRules_FromStored("1"), "1 relu en qualite reduite")
    _ok(Not QualityRules_FromStored("0"), "0 relu en qualite normale")
    _ok(Not QualityRules_FromStored(""), "absent relu en qualite normale")

    ; --- 2. Cablage ------------------------------------------------------------------
    Local $sSrc = @ScriptDir & "\..\src\"
    _Test_QualityExpect($sSrc & "HudOrbFx.au3", "HudOrbFx_Update", "Quality_IsLow()", "l'orbe ne bouillonne plus")
    _Test_QualityExpect($sSrc & "RenderWorld.au3", "Render_DrawMaskedWallCompositeToGraphics", "Quality_IsLow()", _
            "le mur n'est plus troue")
    _Test_QualityExpect($sSrc & "CineBands.au3", "CineBands_Set", "QualityRules_CineInstant(", "bandes cinema")
    _Test_QualityExpect($sSrc & "TeacherCutscene.au3", "TeacherCutscene_StartScreenShake", _
            "QualityRules_ScreenShakeAllowed(", "tremblement d'ecran")
    _Test_QualityExpect($sSrc & "GameFeedback.au3", "GameFeedback_NoteDefeat", "Quality_IsLow()", _
            "progression d'un eleve")
    _Test_QualityExpect($sSrc & "GameFeedback.au3", "GameFeedback_CbStartDefeat", "Quality_IsLow()", _
            "progression d'un eleve abattu par un coup")
    _Test_QualityExpect($sSrc & "OffClassAmbience.au3", "OffClassAmbience_Update", "Quality_IsLow()", _
            "ni feuilles, ni neige, ni eclairs")
    _Test_QualityExpect($sSrc & "OffClassAmbience.au3", "OffClassAmbience_DrawPlasma", "QualityRules_PlasmaRefreshMs(", _
            "cadence du plasma")
    _Test_QualityExpect($sSrc & "StreetSmoke.au3", "StreetSmoke_EmitIfDue", "Quality_IsLow()", "fumee de la moto")
    _Test_QualityExpect($sSrc & "Bus.au3", "Bus_DrawToGraphics", "Quality_IsLow()", "bus fige")
    _Test_QualityExpect($sSrc & "Quality.au3", "Quality_Set", "Engine_SetLowQuality(", "le moteur suit la qualite")

    ; Moteur de particules : le plafond et les effectifs.
    Local $sEngine = $sSrc & "gfx\ParticleEngine.au3"
    _Test_QualityExpect($sEngine, "Engine_SetLowQuality", "Particle_SetLimit(", "plafond de particules")
    _Test_QualityExpect($sEngine, "Engine_Explode", "$CFG_EXPLOSION_COUNT_LOWQ", "explosion allegee")
    _Test_QualityExpect($sEngine, "Fx_SmokeNova", "$CFG_SMOKENOVA_COUNT_LOWQ", "smokeNova allegee")
    _Test_QualityExpect($sEngine, "Fx_DotsExplosion", "$CFG_DOTSEXPL_COUNT_LOWQ", "dotsExplosion allegee")
    _Test_QualityExpect($sEngine, "Fx_SmallExplosion", "$CFG_SMALLEXPL_DOT_COUNT_LOWQ", "smallExplosion allegee")
    _Test_QualityExpect($sEngine, "Fx_ProjDots", "$g_bEngineLowQuality", "pas d'impact des projectiles")
    _Test_QualityExpect($sSrc & "gfx\Particle.au3", "Particle_UpdateAndEmit", "$iLimitBelow", _
            "la boucle efface au-dela du plafond")
EndFunc

; Le corps de $sFunc, dans $sPath, cite $sNeedle.
Func _Test_QualityExpect($sPath, $sFunc, $sNeedle, $sLabel)
    Local $sBody = _Test_QualityFuncBody(FileRead($sPath), $sFunc)
    _ok($sBody <> "" And StringInStr($sBody, $sNeedle, 1) > 0, $sFunc & " : " & $sLabel)
EndFunc

Func _Test_QualityFuncBody($sSource, $sFunc)
    Local $aM = StringRegExp($sSource, '(?ms)^Func ' & $sFunc & '\(.*?^EndFunc', 1)
    If Not IsArray($aM) Then Return ""
    Return $aM[0]
EndFunc

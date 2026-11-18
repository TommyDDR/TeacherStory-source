#include-once
#include "..\src\SfxSchedule.au3"
#include "_assert.au3"

; Tests de la mecanique pure du socle son (issue #1132).
;
; Contrat teste :
;
;   1. FILE DES SONS DIFFERES : rien ne part avant l'echeance, tout ce qui est
;      echu part dans la MEME avance, dans l'ordre des echeances (ex aequo = ordre
;      d'ajout), avec son volume, son pan et son proprietaire. L'horloge repart
;      de zero quand la file se vide.
;   2. ANNULATION : par proprietaire, par son, ou les deux ; "" ne filtre rien.
;   3. FONDU : lineaire, borne a 0..1, cible des que la duree est ecoulee.
;   4. BOUCLE A N : on cesse de reboucler au milieu de la derniere passe.
;   5. SOCLE BRANCHE : les verbes de partition et les chemins d'abandon.

Func Test_SfxSchedule()
    _Test_Section("SfxSchedule")

    ; --- File : echeances ------------------------------------------------------
    Local $aQueue[0][$SFXQ_COLS], $fClock = 0
    SfxSched_Reset($aQueue, $fClock)
    _eq(SfxSched_Count($aQueue), 0, "file neuve vide")

    Local $aDue = SfxSched_Advance($aQueue, $fClock, 16)
    _eq(UBound($aDue), 0, "file vide : rien ne part")
    _eq($fClock, 0, "file vide : l'horloge reste a zero")

    SfxSched_Enqueue($aQueue, $fClock, "b.wav", 300, 0.5, -0.7, "satk")
    SfxSched_Enqueue($aQueue, $fClock, "a.wav", 100, 0.3, 0, "satk")
    SfxSched_Enqueue($aQueue, $fClock, "c.wav", 300, 1, 0.5, "")
    _eq(SfxSched_Count($aQueue), 3, "trois sons programmes")

    $aDue = SfxSched_Advance($aQueue, $fClock, 99)
    _eq(UBound($aDue), 0, "a 99 ms, rien n'est echu")
    $aDue = SfxSched_Advance($aQueue, $fClock, 1)
    _eq(UBound($aDue), 1, "a 100 ms, le son a 100 ms part")
    _eq($aDue[0][$SFXQ_PATH], "a.wav", "... c'est a.wav")
    _eq($aDue[0][$SFXQ_VOLUME], 0.3, "... avec son volume")
    _eq(SfxSched_Count($aQueue), 2, "il quitte la file")

    $aDue = SfxSched_Advance($aQueue, $fClock, 500)
    _eq(UBound($aDue), 2, "une grosse frame rend TOUS les sons echus d'un coup")
    _eq($aDue[0][$SFXQ_PATH], "b.wav", "ex aequo : ordre d'ajout (b avant c)")
    _eq($aDue[0][$SFXQ_PAN], -0.7, "... b garde son panoramique")
    _eq($aDue[0][$SFXQ_OWNER], "satk", "... et son proprietaire")
    _eq($aDue[1][$SFXQ_PATH], "c.wav", "puis c")
    _eq(SfxSched_Count($aQueue), 0, "file videe")
    _eq($fClock, 0, "file videe : l'horloge repart de zero")

    ; Ordre des echeances, independant de l'ordre d'ajout.
    SfxSched_Enqueue($aQueue, $fClock, "late.wav", 200)
    SfxSched_Enqueue($aQueue, $fClock, "early.wav", 50)
    $aDue = SfxSched_Advance($aQueue, $fClock, 1000)
    _eq($aDue[0][$SFXQ_PATH], "early.wav", "sons echus rendus par echeance croissante")
    _eq($aDue[1][$SFXQ_PATH], "late.wav", "... le plus tardif en dernier")

    ; Delai relatif a l'horloge COURANTE, pas a zero.
    SfxSched_Enqueue($aQueue, $fClock, "first.wav", 500)
    SfxSched_Advance($aQueue, $fClock, 300)
    SfxSched_Enqueue($aQueue, $fClock, "second.wav", 100)
    $aDue = SfxSched_Advance($aQueue, $fClock, 100)
    _eq(UBound($aDue), 1, "un son ajoute en route compte son delai depuis l'instant d'ajout")
    _eq($aDue[0][$SFXQ_PATH], "second.wav", "... second part a 400 ms, avant first")
    SfxSched_Reset($aQueue, $fClock)

    ; Delai negatif = prochaine avance.
    SfxSched_Enqueue($aQueue, $fClock, "now.wav", -50)
    $aDue = SfxSched_Advance($aQueue, $fClock, 0)
    _eq(UBound($aDue), 1, "delai negatif : part a la prochaine avance")

    ; --- Annulation -------------------------------------------------------------
    SfxSched_Enqueue($aQueue, $fClock, "x.wav", 100, 1, 0, "satk")
    SfxSched_Enqueue($aQueue, $fClock, "y.wav", 100, 1, 0, "skill")
    SfxSched_Enqueue($aQueue, $fClock, "x.wav", 100, 1, 0, "skill")
    SfxSched_Enqueue($aQueue, $fClock, "z.wav", 100, 1, 0, "")
    _eq(SfxSched_Cancel($aQueue, "satk"), 1, "annuler 'satk' retire son seul son")
    _eq(SfxSched_Count($aQueue), 3, "... les autres restent")
    _eq(SfxSched_Cancel($aQueue, "", "x.wav"), 1, "annuler un son retire ses relectures, tout proprietaire")
    _eq(SfxSched_Cancel($aQueue, "skill", "z.wav"), 0, "les deux filtres se cumulent")
    _eq(SfxSched_Cancel($aQueue), 2, "sans filtre, toute la file part")
    _eq(SfxSched_Count($aQueue), 0, "file vide")
    _eq(SfxSched_Cancel($aQueue), 0, "annuler une file vide ne fait rien")

    ; --- Bornes -----------------------------------------------------------------
    _eq(SfxSched_ClampGain(-1), 0, "gain negatif : 0")
    _eq(SfxSched_ClampGain(1.5), 1, "gain > 1 : 1 (DirectSound n'amplifie pas)")
    _eq(SfxSched_ClampGain(0.3), 0.3, "gain dans la plage : inchange")
    _eq(SfxSched_ClampPan(-2), -1, "pan borne a gauche")
    _eq(SfxSched_ClampPan(2), 1, "pan borne a droite")

    ; --- Fondu ------------------------------------------------------------------
    _eq(SfxSched_FadeGainAt(1, 0, 0, 1500), 1, "fondu : depart au debut")
    _eq(SfxSched_FadeGainAt(1, 0, 750, 1500), 0.5, "fondu : mi-chemin a mi-duree (lineaire)")
    _eq(SfxSched_FadeGainAt(1, 0, 1500, 1500), 0, "fondu : cible a l'echeance")
    _eq(SfxSched_FadeGainAt(1, 0, 9999, 1500), 0, "fondu : cible au-dela")
    _eq(SfxSched_FadeGainAt(1, 0.5, 2000, 4000), 0.75, "fondu de la sonnerie (vers 0.5 en 4 s) a 2 s")
    _eq(SfxSched_FadeGainAt(0.2, 0.8, 500, 0), 0.8, "duree nulle : la cible tout de suite")
    _eq(SfxSched_FadeGainAt(1, 0, -10, 100), 1, "avant le debut : le depart")
    _eq(SfxSched_FadeGainAt(2, -1, 50, 100), 0.5, "depart et cible bornes a 0..1")

    ; --- Panoramique glissant (issue #1221) -------------------------------------
    _eq(SfxSched_PanAt(1, -0.2, 0, 3000), 1, "glissement : depart au debut")
    _eq(SfxSched_PanAt(1, -0.2, 1500, 3000), 0.4, "glissement du scooter (1 vers -0.2 en 3 s) a mi-duree")
    _eq(SfxSched_PanAt(1, -0.2, 3000, 3000), -0.2, "glissement : cible a l'echeance")
    _eq(SfxSched_PanAt(0.6, -0.5, 9999, 5000), -0.5, "glissement : cible au-dela")
    _eq(Round(SfxSched_PanAt(0.6, -0.5, 2500, 5000), 6), 0.05,"glissement du bus (0.6 vers -0.5 en 5 s) a 2,5 s")
    _eq(SfxSched_PanAt(0, 0.5, 100, 0), 0.5, "glissement de duree nulle : la cible tout de suite")
    _eq(SfxSched_PanAt(-0.3, 0.5, -10, 100), -0.3, "glissement avant le debut : le depart")
    _eq(SfxSched_PanAt(-3, 3, 50, 100), 0, "depart et cible bornes a -1..+1")

    ; --- Boucle a N -------------------------------------------------------------
    _eq(SfxSched_LoopEndPassAtMs(1000, 3), 2500, "3 passes de 1 s : cesser de reboucler a 2,5 s")
    _eq(SfxSched_LoopEndPassAtMs(400, 2), 600, "2 passes de 400 ms : a 600 ms")
    _eq(SfxSched_LoopEndPassAtMs(1000, 1), 0, "une seule passe : ne pas boucler")
    _eq(SfxSched_LoopEndPassAtMs(1000, 0), 0, "zero passe : ne pas boucler")
    _eq(SfxSched_LoopEndPassAtMs(0, 3), 0, "duree inconnue : ne pas boucler")

    ; --- Socle branche ----------------------------------------------------------
    Local $sSound = FileRead(@ScriptDir & "\..\src\SoundSystem.au3")
    _ok(StringInStr($sSound, "Func Sound_PlaySfxEx($sRelPath, $fVolume = 1, $fPan = 0)") > 0, "API Sound_PlaySfxEx")
    _ok(StringInStr($sSound, "Func Sound_PlaySfxAfter($sRelPath, $iDelayMs, $fVolume = 1, $fPan = 0, $sOwner = """")") > 0, _
            "API Sound_PlaySfxAfter")
    _ok(StringInStr($sSound, "Func Sound_FadeSfx($sRelPath, $fTarget, $iMs)") > 0, "API Sound_FadeSfx")
    _ok(StringInStr($sSound, "Func Sound_PanSfx($sRelPath, $fTarget, $iMs)") > 0, "API Sound_PanSfx")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSound, "Sound_Update"), "_Sound_UpdatePans($fDeltaMs)") > 0, _
            "les panoramiques glissants avancent au delta de frame")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSound, "_Sound_UpdatePans"), "DSfx_SetVoicePan(") > 0, _
            "le glissement pousse le panoramique de la voix")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSound, "_Sound_OnSceneChanged"), "_Sound_UpdatePans(0)") > 0, _
            "changement de scene : glissements soldes")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSound, "Sound_StopSfx"), "_Sound_RemovePans(") > 0, _
            "arreter un son retire ses glissements")
    Local $sScooter = FileRead(@ScriptDir & "\..\src\JamesScooter.au3")
    Local $sBegin = _Test_SfxScheduleFuncBody($sScooter, "JamesScooter_ArrivalBegin")
    _ok(StringInStr($sBegin, "Sound_PanSfx($JAMES_SCOOTER_SFX, $JAMES_SCOOTER_PAN_TARGET, $JAMES_SCOOTER_PAN_MS)") > 0 _
            And StringInStr($sBegin, "Sound_PanSfx($JAMES_SCOOTER_ARRIVAL_MUSIC_SFX, $JAMES_SCOOTER_PAN_TARGET, $JAMES_SCOOTER_PAN_MS)") > 0, _
            "arrivee du matin : moteur et radio glissent (tweenPanning(-0.2, 3000))")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\Bus.au3"), _
            "Sound_PanSfx($BUS_START_SFX, $STREET_BUS_START_PAN_TARGET, $STREET_BUS_START_PAN_MS)") > 0, _
            "redemarrage du bus : le son glisse (tweenPanning(-0.5, 5000))")
    _ok(StringInStr($sSound, "Func Sound_PlaySfxLoopCount($sRelPath, $iCount, $fVolume = 1, $fPan = 0)") > 0, _
            "API Sound_PlaySfxLoopCount")
    _ok(StringInStr($sSound, "Func Sound_DuckMusic($fRatio)") > 0 And StringInStr($sSound, "Func Sound_RestoreMusic()") > 0, _
            "API d'attenuation de la musique")

    Local $sAfter = _Test_SfxScheduleFuncBody($sSound, "Sound_PlaySfxAfter")
    _ok(StringInStr($sAfter, "If Anim_IsMuted() Then Return") > 0, "rien n'est programme pendant une avance acceleree")
    Local $sScene = _Test_SfxScheduleFuncBody($sSound, "_Sound_OnSceneChanged")
    _ok(StringInStr($sScene, "Sound_CancelPendingSfx()") > 0, "changement de scene : file videe")
    _ok(StringInStr($sScene, "Sound_RestoreMusic()") > 0, "changement de scene : musique retablie")
    _ok(StringInStr($sScene, "_Sound_EndLoopCounts()") > 0, "changement de scene : boucles a N terminees")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSound, "Sound_UpdateSceneMusic"), "_Sound_OnSceneChanged()") > 0, _
            "le changement de scene est detecte chaque frame")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSound, "Sound_Update"), "_Sound_UpdatePendingSfx($fDeltaMs)") > 0, _
            "la file avance au delta de frame")

    Local $sDsfx = FileRead(@ScriptDir & "\..\src\SfxDirectSound.au3")
    _ok(StringRegExp($sDsfx, 'BitOR\(\$DSFX_BCAPS_CTRLVOLUME, \$DSFX_BCAPS_CTRLPAN,') = 1, _
            "les buffers maitres sont crees avec DSBCAPS_CTRLPAN")

    ; Partitions (skills de James et attaques d'eleves, issue #1136) : les sons de
    ; l'original passent par le moteur des partitions.
    Local $sScore = FileRead(@ScriptDir & "\..\src\SkillScore.au3")
    Local $sExec = _Test_SfxScheduleFuncBody($sScore, "SkillScore_Exec")
    Local $aVerbs[5] = ["$SKS_SFX_FADE", "$SKS_SFX_LOOP", "$SKS_SFX_PAN", "$SKS_MUSIC_DUCK", "$SKS_MUSIC_RESTORE"]
    For $i = 0 To UBound($aVerbs) - 1
        _ok(StringInStr($sExec, "Case " & $aVerbs[$i] & @CR) > 0 Or StringInStr($sExec, "Case " & $aVerbs[$i] & @LF) > 0, _
                "le verbe " & $aVerbs[$i] & " a un Case dans SkillScore_Exec")
    Next
    _ok(StringInStr($sExec, "Sound_PlaySfxAfter(String($v1), Int($v4), $fVolume, Number($v3), SkillScore_SoundOwner())") > 0, _
            "un $SKS_SFX differe passe par la file, au nom du contexte de la partition")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sScore, "SkillScore_SoundOwner"), "$SOUND_OWNER_STUDENT_ATTACK") > 0, _
            "les sons differes d'une attaque d'eleve sont a son nom")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sScore, "SkillScore_StopRuntime"), "Sound_RestoreMusic()") > 0, _
            "la fin d'une partition retablit la musique qu'elle a attenuee")

    Local $sSatk = FileRead(@ScriptDir & "\..\src\StudentAttackAnim.au3")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSatk, "StudentAttackAnim_SkipToEnd"), _
            "Sound_CancelPendingSfx($SOUND_OWNER_STUDENT_ATTACK)") > 0, _
            "l'abandon d'une attaque annule ses sons differes")
    _ok(StringInStr(_Test_SfxScheduleFuncBody($sSatk, "StudentAttackAnim_Stop"), "SkillScore_StopStudentAttack()") > 0, _
            "la fin d'une attaque range sa partition (musique comprise)")
EndFunc

; Corps d'une fonction dans un source deja lu.
Func _Test_SfxScheduleFuncBody($sSrc, $sFuncName)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

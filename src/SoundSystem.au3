#include-once
#include "SceneTypes.au3"
#include "SfxDirectSound.au3"
#include "SfxSchedule.au3"
#include "SfxVariants.au3"
#include "MusicRules.au3"

; ============================================================================
;  SoundSystem.au3
;  Gestion audio du jeu, decoupee en deux parties :
;    - MUSIQUE : une seule piste d'ambiance a la fois, jouee en boucle, propre
;      a chaque scene (home / salle des profs / ecole).
;    - SFX     : effets ponctuels, plusieurs pouvant etre joues simultanement.
;
;  Implementation :
;    - MUSIQUE : MCI brut (mciSendStringW de winmm.dll). Les .mp3 ne se
;      decodent pas en DirectSound, et une piste d'ambiance se lance a chaque
;      changement de scene, pas par frame : le cout MCI y est sans consequence.
;    - SFX : DirectSound (SfxDirectSound.au3, issue #988). Echantillon en RAM
;      rempli une fois, lecture asynchrone, boucle native, et surtout volume
;      PAR BUFFER -- donc totalement dissocie du volume de la musique. Le chemin
;      MCI des SFX reste ecrit juste en dessous et REPREND LA MAIN si
;      DirectSound fait defaut (cf. _Sound_UseDirectSound) : le jeu se comporte
;      alors comme avant.
;
;  On evite l'UDF standard Sound.au3 : son _SoundOpen cree un objet
;  shell.application et parse les tags MP3 juste pour calculer une duree dont on
;  n'a pas besoin -> travail gaspille a chaque ouverture.
;
;  Performance : TOUT appel MCI est synchrone et bloque la boucle de jeu (elle
;  est mono-thread, cf. Game_Run). Le nombre d'appels par lecture est donc un
;  budget de frame, pas un detail :
;    - les pistes de musique sont pre-ouvertes une fois a l'init : un changement
;      de scene ne fait que stop + play, sans I/O bloquante en jeu.
;    - les SFX sont ouverts a la premiere lecture puis memorises (cache alias).
;      Un meme SFX rejoue avant la fin de la lecture precedente prend une voix
;      supplementaire, elle aussi ouverte a la demande puis memorisee : un effet
;      jamais joue en rafale ne coute donc toujours qu'un alias. Ceux de la
;      cinematique d'arrivee sont pre-ouverts a l'init (issue #986) : sur cle USB
;      ce premier "open" est une vraie lecture disque de plusieurs centaines de ms.
;    - une (re)lecture depuis le debut passe par la commande UNIQUE
;      "play <alias> from 0" et non par "seek to start" puis "play" : une seule
;      transition du graphe DirectShow au lieu de deux (issue #986).
;    - le volume n'est pousse ("setaudio") que lorsqu'il change reellement, cf.
;      _Sound_ApplyMciVolume.
;    - Sound_Update() ne fait qu'une requete "status mode" (un DllCall trivial)
;      et seulement tant qu'une musique est censee tourner.
;
;  Socle de fidelite a l'original (issue #1132) -- Manager.hx dose chaque son :
;    - Sound_PlaySfxEx         volume propre (0..1, x volume du joueur) et
;                              panoramique (-1 gauche .. +1 droite) ;
;    - Sound_PlaySfxAfter      son differe NON BLOQUANT (« 300>>SBANK.x().play() »),
;                              file avancee par Sound_Update, annulable par
;                              proprietaire (Sound_CancelPendingSfx) ;
;    - Sound_FadeSfx           fondu lineaire des voix en cours d'un son ;
;    - Sound_PanSfx            panoramique glissant des voix en cours d'un son
;                              (« tweenPanning », issue #1221) ;
;    - Sound_PlaySfxLoopCount  boucle a N repetitions (« playLoop(3) ») ;
;    - Sound_DuckMusic / Sound_RestoreMusic  attenuation de la musique, facteur
;                              separe du reglage du joueur.
;  Un chemin "@famille" (SfxVariants_Resolve) tire une variante au hasard, comme
;  le « Sfx.playOne([...]) » de l'original. La mecanique pure (file, fondu,
;  instant d'arret d'une boucle) vit dans SfxSchedule.au3, testee hors du jeu.
;  Au changement de scene, file videe, fondus soldes, boucles a N terminees et
;  musique retablie.
; ============================================================================

Global $g_bSoundInitialized = False

; --- Musique -----------------------------------------------------------------
; Alias MCI pre-ouvert pour chaque type de scene (indexe par $SCENE_TYPE_*).
Global $g_aSoundMusicAlias[3] = ["", "", ""]
Global $g_iSoundMusicSceneType = -1     ; type de scene dont la musique tourne
Global $g_sSoundMusicAlias = ""         ; alias de la piste en cours ("" = aucune)
Global $g_hSoundMusicPlayTimer = 0      ; anti-rebond du detecteur de fin de boucle
; Vrai quand un ecran-overlay hors scene (choix de mission, fin de mission, choix
; de competence) masque la scene : la musique d'ambiance est alors mise en pause
; et reprise a la fermeture de l'ecran (issue #329).
Global $g_bSoundSceneBlocked = False

; Retenue de la musique de scene (issue #561). Tant qu'elle est active,
; Sound_UpdateSceneMusic ne (re)lance aucune piste d'ambiance (silence force).
; Utilisee par la cinematique d'arrivee en classe, qui veut du silence jusqu'au
; jingle « Enseignez ! » puis une reprise programmee. Distinct de
; $g_bSoundSceneBlocked (qui coupe aussi les SFX via Game_IsMusicBlocked) : ici
; les SFX de la cutscene (portes, jingle) doivent continuer a sonner.
Global $g_bSoundSceneMusicHold = False
Global $g_hSoundSceneMusicReleaseTimer = 0   ; 0 = aucune reprise programmee
Global $g_iSoundSceneMusicReleaseDelayMs = 0

; --- Boucle d'ambiance (issue #1151) -----------------------------------------
; Le `ambiantLoop` de l'original : un son en boucle joue sur le CANAL MUSIQUE
; (Sfx.setChannel(MUSIC_CHANNEL)), donc au volume et a l'attenuation de la
; musique, mais independant de la piste : la musique de scene peut repartir
; par-dessus (fin de la visite de l'infirmiere) sans le couper. Un seul a la fois.
; Retenir la musique (Sound_HoldSceneMusic) ne l'arrete pas ; la mettre en pause
; (ecran-overlay, fenetre modale) le met en pause avec elle.
Global Const $SOUND_AMBIENT_ALIAS = "ts_ambient_loop"
Global $g_sSoundAmbientPath = ""        ; fichier ouvert sous l'alias ("" = aucun)
Global $g_bSoundAmbientPlaying = False
Global $g_hSoundAmbientPlayTimer = 0
Global $g_hSoundAmbientPollTimer = 0

; --- SFX ---------------------------------------------------------------------
; Cache cle -> alias, pour ne payer l'ouverture qu'une fois par effet. Deux
; formes de cle cohabitent :
;   - "<chemin>"        : slot DEDIE, un seul alias pour ce fichier. Reserve aux
;                         lectures qui doivent pouvoir etre pilotees ensuite
;                         (boucle SFX, boucle de pas de James) ;
;   - "<chemin>#<voix>" : voix d'un SFX one-shot (cf. Sound_PlaySfx). Un meme
;                         fichier rejoue avant la fin de la lecture precedente
;                         prend une voix libre au lieu de la couper.
Global $g_aSoundSfxPaths[0]
Global $g_aSoundSfxAliases[0]
; Duree du fichier en ms, lue une fois a l'ouverture (0 = inconnue), et instant
; du dernier "play" sur cette voix (0 = jamais jouee). Le couple des deux dit si
; une voix est libre sans interroger MCI (cf. _Sound_IsSfxVoiceFree).
Global $g_aSoundSfxLengths[0]
Global $g_aSoundSfxPlayTimers[0]
; Gain propre de la derniere lecture de chaque slot (0..1, issue #1132), pour que
; le repli MCI garde lui aussi le dosage d'un son quand le joueur change le volume.
Global $g_aSoundSfxGains[0]
Global $g_iSoundSfxCounter = 0

; Plafond de voix par fichier one-shot. Au-dela, la lecture la plus ancienne est
; recyclee (donc coupee, comportement d'avant la polyphonie) : cela borne les
; degats d'un SFX declenche par erreur a chaque frame, qui ne se coupe plus
; lui-meme et s'empilerait sinon sans fin.
Global Const $SOUND_SFX_MAX_VOICES = 4

; SFX joue en boucle (ex. brassage de la roulette). Comme la musique, MCI ne
; boucle pas le fichier nativement : Sound_Update le relance des qu'il s'arrete.
Global $g_sSoundLoopSfxAlias = ""
Global $g_hSoundLoopSfxTimer = 0

; --- Routage DirectSound (issue #988) ---------------------------------------
; Les SFX passent par SfxDirectSound.au3 : echantillon en RAM, lecture
; asynchrone, boucle native, volume par buffer. Le chemin MCI ci-dessous reste
; en place et reprend la main si DirectSound fait defaut (DSfx_IsReady() a
; False) : le jeu se comporte alors exactement comme avant.
;
; Le volume PAR BUFFER est la raison du choix de DirectSound plutot que de
; waveOut : waveOutSetVolume n'est pas par flux mais par SESSION du processus,
; regler le volume des SFX y deplacait aussi celui de la musique MCI.
;
; Voix suivie pour la lecture PILOTEE (celle qu'on doit pouvoir arreter ou
; relancer plus tard) ; -1 = aucune. Les pas sont des lectures one-shot depuis
; l'US #1163 (un pas par marcheur, WalkFx.au3).
Global $g_iDSfxLoopVoice = -1
Global $g_sDSfxLoopPath = ""

; --- Socle de fidelite a l'original (issue #1132) ---------------------------
; Proprietaires des sons differes : l'arret d'UNE mise en scene n'annule que ses
; propres sons (cf. Sound_CancelPendingSfx).
Global Const $SOUND_OWNER_STUDENT_ATTACK = "satk"
Global Const $SOUND_OWNER_SKILL = "skill"
; Scenes hors skills (fin de cours, crise de nerfs, assistants... issue #1138).
Global Const $SOUND_OWNER_SCENE = "scene"

; File des sons differes et son horloge (colonnes $SFXQ_*, SfxSchedule.au3).
Global $g_aSoundPendingSfx[0][$SFXQ_COLS]
Global $g_fSoundPendingClockMs = 0

; Fondus en cours. Une entree vise UNE voix : voix DirectSound, ou slot MCI en
; repli. Le repli MCI n'applique que la cible, a l'echeance : un « setaudio »
; par frame et par voix gelerait la boucle de jeu.
Global Enum $SOUNDFADE_IS_DSFX, $SOUNDFADE_INDEX, $SOUNDFADE_PATH, $SOUNDFADE_FROM, _
        $SOUNDFADE_TO, $SOUNDFADE_DURATION_MS, $SOUNDFADE_ELAPSED_MS, $SOUNDFADE_COLS
Global $g_aSoundFades[0][$SOUNDFADE_COLS]

; Panoramiques glissants en cours (issue #1221). Une entree vise UNE voix
; DirectSound : le repli MCI ignore le panoramique.
Global Enum $SOUNDPAN_VOICE, $SOUNDPAN_PATH, $SOUNDPAN_FROM, $SOUNDPAN_TO, _
        $SOUNDPAN_DURATION_MS, $SOUNDPAN_ELAPSED_MS, $SOUNDPAN_COLS
Global $g_aSoundPans[0][$SOUNDPAN_COLS]

; Boucles a N repetitions en cours (DirectSound) : voix, chemin absolu, instant
; ou elle doit cesser de reboucler, horloge depuis le Play.
Global Enum $SOUNDLOOPN_VOICE, $SOUNDLOOPN_PATH, $SOUNDLOOPN_END_AT_MS, $SOUNDLOOPN_TIMER, $SOUNDLOOPN_COLS
Global $g_aSoundLoopCounts[0][$SOUNDLOOPN_COLS]

; Attenuation de la musique (0..1), separee du reglage du joueur : le volume
; pousse vaut reglage x attenuation (cf. _Sound_ApplyMusicVolume).
Global $g_fSoundMusicDuck = 1

; Derniere scene vue par Sound_UpdateSceneMusic, pour detecter un changement de
; scene (-1 = aucune encore).
Global $g_iSoundLastSceneType = -1

; Ecran hors « Jouer » vu a la frame precedente (issue #1369), et attenuation de
; la scene mise de cote pendant ce temps : la musique du home y joue a plein
; volume, l'attenuation de la scene est retablie au retour.
Global $g_bSoundOutGame = False
Global $g_fSoundOutGameSavedDuck = 1

; True quand les SFX doivent passer par DirectSound. Facteur commun a tous les
; aiguillages ci-dessous.
Func _Sound_UseDirectSound()
    Return DSfx_IsReady()
EndFunc


; --- Volume ------------------------------------------------------------------
; Volume par type de son, en pourcentage par paliers (0 / 50 / 100). Applique
; via MCI "setaudio <alias> volume to <0-1000>", separement musique et SFX :
; chaque son a son propre alias, le gain est donc gere independamment par le
; mixeur Windows. Persistes dans la table app_settings (cles ci-dessous).
Global $g_iSoundMusicVolume = 100
Global $g_iSoundSfxVolume = 100
Global Const $SOUND_SETTING_MUSIC_VOLUME = "music_volume"
Global Const $SOUND_SETTING_SFX_VOLUME = "sfx_volume"

; Dernier palier de volume REELLEMENT applique a chaque alias MCI (issue #986).
; Le volume etait re-emis a chaque lecture, alors qu'il ne change qu'au reglage
; depuis les options : c'etait un mciSendStringW bloquant de plus par SFX joue,
; et un par pas de James (la boucle de pas se relance toutes les ~300 ms). Cle =
; alias MCI (toujours une chaine), valeur = palier normalise deja pousse.
Global $g_mSoundAliasVolumes[]

; Garde anti-rebond : on ignore un "stopped" dans les premieres ms qui suivent
; un play, le temps que MCI bascule reellement le mode sur "playing".
Global Const $SOUND_LOOP_GUARD_MS = 300

; Cadence de sondage des boucles MCI (issue #737). Les timers ci-dessus ne sont
; rearmes qu'au REDEMARRAGE d'une piste : une fois la garde anti-rebond passee,
; le "status <alias> mode" repartait a CHAQUE frame (soit ~500 mciSendStringW
; bloquants par seconde et par boucle, dans toutes les scenes). On sonde
; desormais a intervalle fixe via des timers dedies, rearmes a chaque sondage.
; 50 ms = 20 sondages/s au lieu de ~500 (-96 % d'appels MCI) pour un retard de
; relance borne a 50 ms, du meme ordre que la latence de "seek + play" MCI
; elle-meme : le raccord de boucle (musique, pas de James, SFX) ne s'entend pas
; davantage qu'avant. A baisser si un blanc devenait audible.
Global Const $SOUND_LOOP_POLL_MS = 50
Global $g_hSoundMusicPollTimer = 0
Global $g_hSoundLoopSfxPollTimer = 0

; True quand la boucle $sAlias doit etre sondee cette frame : garde anti-rebond
; depuis le dernier play ($hPlayTimer) ET cadence de sondage ($hPollTimer, rearme
; ici meme). Facteur commun aux trois boucles MCI.
Func _Sound_ShouldPollLoop($sAlias, $hPlayTimer, ByRef $hPollTimer)
    If $sAlias = "" Then Return False
    If TimerDiff($hPlayTimer) < $SOUND_LOOP_GUARD_MS Then Return False
    If $hPollTimer <> 0 And TimerDiff($hPollTimer) < $SOUND_LOOP_POLL_MS Then Return False
    $hPollTimer = TimerInit()
    Return True
EndFunc

; ----------------------------------------------------------------------------
;  Bas niveau MCI
; ----------------------------------------------------------------------------
Func _Sound_Mci($sCommand, $bWantReturn = False)
    Local $iLen = $bWantReturn ? 128 : 0
    Local $aRet = DllCall("winmm.dll", "int", "mciSendStringW", _
            "wstr", $sCommand, "wstr", "", "int", $iLen, "ptr", 0)
    If @error Then Return SetError(1, 0, "")
    ; $aRet[0] = code d'erreur MCI (0 = succes), $aRet[2] = chaine de retour.
    If $aRet[0] <> 0 Then Return SetError($aRet[0], 0, "")
    Return $aRet[2]
EndFunc

; Ouvre un fichier sous un alias MCI donne. Retourne True si succes.
; $sType force le device MCI (ex. "mpegvideo"). Vide => MCI choisit selon
; l'extension (.mp3 -> mpegvideo, .wav -> waveaudio).
Func _Sound_OpenAlias($sFullPath, $sAlias, $sType = "")
    If Not FileExists($sFullPath) Then
        Log_Warn("Son introuvable : " & Log_FileName($sFullPath))
        Return False
    EndIf
    Local $sTypeClause = ($sType <> "" ? ' type ' & $sType : '')
    _Sound_Mci('open "' & $sFullPath & '"' & $sTypeClause & ' alias ' & $sAlias)
    If @error Then
        Log_Warn("Son illisible (MCI) : " & Log_FileName($sFullPath))
        Return False
    EndIf
    Return True
EndFunc

; ----------------------------------------------------------------------------
;  Cycle de vie
; ----------------------------------------------------------------------------
Func Sound_Init()
    If $g_bSoundInitialized Then Return
    $g_bSoundInitialized = True

    Local $mEmptyVolumes[]
    $g_mSoundAliasVolumes = $mEmptyVolumes

    ; DirectSound pour les SFX. Exige la fenetre du jeu (niveau de cooperation),
    ; qui existe deja : Game_CreateWindow precede Sound_Init dans Game_Init.
    ; Un echec laisse simplement DSfx_IsReady() a False, et tout le module
    ; retombe sur son chemin MCI.
    DSfx_Init($g_tEngine[$ENGINE_GUI])

    ; Pre-ouverture des musiques d'ambiance (indexees par type de scene).
    _Sound_PreloadMusic($SCENE_TYPE_STAFF_ROOM, "assets/sounds/music/StaffroomV0.4.mp3", "ts_music_staff")
    _Sound_PreloadMusic($SCENE_TYPE_HOME, "assets/sounds/music/apartmentV0.4.mp3", "ts_music_home")
    _Sound_PreloadMusic($SCENE_TYPE_SCHOOL, "assets/sounds/music/ClassroomV0.4.mp3", "ts_music_school")

    _Sound_PreloadCourseArrivalSfx()

    _Sound_LoadVolumeSettings()
EndFunc

; Pre-chargement des SFX de la cinematique d'arrivee en cours (issue #986). Les
; SFX sont normalement charges a leur PREMIERE lecture : sur cle USB, cette
; premiere lecture disque tombe donc en plein milieu de la cinematique. On la
; paie ici, au demarrage.
Func _Sound_PreloadCourseArrivalSfx()
    Local $aArrivalSfx[10] = [$WALKFX_FOOTSTEP_SFX[0], $WALKFX_FOOTSTEP_SFX[1], _
            $SCHOOL_DOOR_OPEN_SFX, $SCHOOL_DOOR_CLOSE_SFX, $COURSE_ARRIVAL_JINGLE_SFX, _
            $JAMES_SCOOTER_SFX, $JAMES_SCOOTER_ARRIVAL_MUSIC_SFX, _
            $ARRIVAL_SFX_CRASH, $ARRIVAL_SFX_DOOR_CREEK, $ARRIVAL_SFX_FIGHT_BLAST]

    ; En DirectSound, precharger = remplir le buffer une fois. Le rejeu ne
    ; retouchera plus jamais au media. Un fichier refuse est prechauffe cote MCI a
    ; la place, puisque c'est ce chemin-la qui le jouera pendant la cinematique :
    ; sa premiere VOIX -- c'est celle que Sound_PlaySfx ira chercher.
    For $i = 0 To UBound($aArrivalSfx) - 1
        If _Sound_UseDirectSound() Then
            If DSfx_Preload(Game_ProjectPath($aArrivalSfx[$i])) Then ContinueLoop
        EndIf
        _Sound_PreloadSfxVoice($aArrivalSfx[$i])
    Next
EndFunc

; Ouvre la premiere voix d'un SFX one-shot sans le jouer (cle "<chemin>#0", la
; meme que celle qu'ouvrirait _Sound_AcquireSfxVoice). No-op si deja ouverte.
Func _Sound_PreloadSfxVoice($sRelPath)
    If $sRelPath = "" Then Return
    Local $sKey = $sRelPath & "#0"
    If _Sound_FindSfxSlot($sKey) >= 0 Then Return
    _Sound_OpenSfxSlot($sRelPath, $sKey)
EndFunc

; Recharge les volumes persistes (defaut 100 % si base indisponible / absent).
; A appeler une fois la base ouverte. Le volume sera reellement applique aux
; pistes a leur prochaine lecture (Sound_PlayMusic / Sound_PlaySfx).
Func _Sound_LoadVolumeSettings()
    $g_iSoundMusicVolume = _Sound_NormalizeVolume(Save_GetSetting($SOUND_SETTING_MUSIC_VOLUME, 100))
    $g_iSoundSfxVolume = _Sound_NormalizeVolume(Save_GetSetting($SOUND_SETTING_SFX_VOLUME, 100))
EndFunc

Func _Sound_PreloadMusic($iSceneType, $sRelPath, $sAlias)
    If _Sound_OpenAlias(Game_ProjectPath($sRelPath), $sAlias) Then
        $g_aSoundMusicAlias[$iSceneType] = $sAlias
    EndIf
EndFunc

Func Sound_Shutdown()
    If Not $g_bSoundInitialized Then Return
    DSfx_Shutdown()
    $g_iDSfxLoopVoice = -1
    $g_sDSfxLoopPath = ""
    Sound_StopMusic()
    Sound_StopAmbientLoop()
    If $g_sSoundAmbientPath <> "" Then _Sound_Mci("close " & $SOUND_AMBIENT_ALIAS)
    $g_sSoundAmbientPath = ""
    For $i = 0 To UBound($g_aSoundMusicAlias) - 1
        If $g_aSoundMusicAlias[$i] <> "" Then _Sound_Mci("close " & $g_aSoundMusicAlias[$i])
    Next
    For $i = 0 To UBound($g_aSoundSfxAliases) - 1
        If $g_aSoundSfxAliases[$i] <> "" Then _Sound_Mci("close " & $g_aSoundSfxAliases[$i])
    Next
    ; Les alias fermes ne portent plus aucun volume : le cache doit repartir vide
    ; si le systeme est reinitialise (issue #986).
    Local $mEmptyVolumes[]
    $g_mSoundAliasVolumes = $mEmptyVolumes
    SfxSched_Reset($g_aSoundPendingSfx, $g_fSoundPendingClockMs)
    ReDim $g_aSoundFades[0][$SOUNDFADE_COLS]
    ReDim $g_aSoundPans[0][$SOUNDPAN_COLS]
    ReDim $g_aSoundLoopCounts[0][$SOUNDLOOPN_COLS]
    $g_fSoundMusicDuck = 1
    $g_iSoundLastSceneType = -1
    $g_bSoundInitialized = False
EndFunc

; ----------------------------------------------------------------------------
;  Musique
; ----------------------------------------------------------------------------
; Lance la musique pre-ouverte associee a un type de scene. No-op si c'est
; deja celle qui tourne (pas de coupure en restant dans la meme scene).
Func Sound_PlayMusic($iSceneType)
    If Not $g_bSoundInitialized Then Return
    If $iSceneType = $g_iSoundMusicSceneType And $g_sSoundMusicAlias <> "" Then Return
    If $iSceneType < 0 Or $iSceneType >= UBound($g_aSoundMusicAlias) Then Return

    Local $sAlias = $g_aSoundMusicAlias[$iSceneType]
    If $sAlias = "" Then Return ; piste indisponible (fichier manquant)

    Sound_StopMusic()
    $g_sSoundMusicAlias = $sAlias
    $g_iSoundMusicSceneType = $iSceneType
    _Sound_ApplyMusicVolume()
    _Sound_Mci("play " & $sAlias & " from 0")
    $g_hSoundMusicPlayTimer = TimerInit()
EndFunc

Func Sound_StopMusic()
    If $g_sSoundMusicAlias <> "" Then _Sound_Mci("stop " & $g_sSoundMusicAlias)
    $g_sSoundMusicAlias = ""
    $g_iSoundMusicSceneType = -1
EndFunc

; Met en pause la musique d'ambiance en cours (gele la position). No-op si
; aucune musique ne tourne. L'etat MCI passe a "paused" (et non "stopped"),
; donc Sound_Update ne la relance pas tant qu'on n'a pas repris la lecture.
Func Sound_PauseMusic()
    If Not $g_bSoundInitialized Then Return
    If $g_bSoundAmbientPlaying Then _Sound_Mci("pause " & $SOUND_AMBIENT_ALIAS)
    If $g_sSoundMusicAlias = "" Then Return
    _Sound_Mci("pause " & $g_sSoundMusicAlias)
EndFunc

; Reprend la musique d'ambiance mise en pause, depuis la position courante.
; No-op si aucune musique n'est selectionnee.
Func Sound_ResumeMusic()
    If Not $g_bSoundInitialized Then Return
    If $g_bSoundAmbientPlaying Then
        _Sound_Mci("resume " & $SOUND_AMBIENT_ALIAS)
        $g_hSoundAmbientPlayTimer = TimerInit()
    EndIf
    If $g_sSoundMusicAlias = "" Then Return
    _Sound_Mci("resume " & $g_sSoundMusicAlias)
    ; Rearme l'anti-rebond pour eviter que Sound_Update ne croie a une fin de
    ; boucle dans les ms qui suivent la reprise.
    $g_hSoundMusicPlayTimer = TimerInit()
EndFunc

; --- Retenue de la musique de scene (issue #561) ----------------------------
; Coupe et retient la musique de scene : silence force tant que la retenue n'est
; pas levee. Stoppe la piste en cours pour garantir le silence quel que soit
; l'etat anterieur (paused/playing) et empeche Sound_UpdateSceneMusic de
; relancer la musique d'ambiance.
Func Sound_HoldSceneMusic()
    $g_bSoundSceneMusicHold = True
    $g_hSoundSceneMusicReleaseTimer = 0
    $g_iSoundSceneMusicReleaseDelayMs = 0
    Sound_StopMusic()
EndFunc

; Programme la reprise de la musique de scene dans $iDelayMs (a partir de
; maintenant). La reprise effective a lieu dans Sound_UpdateSceneMusic a
; l'echeance (relance la piste d'ambiance depuis le debut). No-op si aucune
; retenue n'est active.
Func Sound_ReleaseSceneMusicAfter($iDelayMs)
    If Not $g_bSoundSceneMusicHold Then Return
    $g_hSoundSceneMusicReleaseTimer = TimerInit()
    $g_iSoundSceneMusicReleaseDelayMs = Int($iDelayMs)
EndFunc

; Leve immediatement la retenue de la musique de scene.
Func Sound_ReleaseSceneMusic()
    $g_bSoundSceneMusicHold = False
    $g_hSoundSceneMusicReleaseTimer = 0
    $g_iSoundSceneMusicReleaseDelayMs = 0
EndFunc

; Filet de securite : leve la retenue uniquement si aucune reprise n'est
; programmee (sinon on laisse la reprise a echeance s'appliquer). Sert a ne pas
; laisser la musique coupee si la cinematique se termine avant d'avoir arme la
; reprise (cas anormal).
Func Sound_ReleaseSceneMusicIfUnscheduled()
    If $g_bSoundSceneMusicHold And $g_hSoundSceneMusicReleaseTimer = 0 Then
        Sound_ReleaseSceneMusic()
    EndIf
EndFunc

; --- Attenuation de la musique (issue #1132) ---------------------------------
; Volume pousse sur la piste en cours : reglage du joueur x attenuation.
Func _Sound_ApplyMusicVolume()
    _Sound_ApplyAmbientVolume()
    If $g_sSoundMusicAlias = "" Then Return
    _Sound_ApplyMciVolumeExact($g_sSoundMusicAlias, $g_iSoundMusicVolume * $g_fSoundMusicDuck)
EndFunc

; --- Boucle d'ambiance (issue #1151) -----------------------------------------
; ambiantLoop.playLoop() : lance $sRelPath en boucle sur le canal musique. No-op
; si c'est deja lui qui tourne.
Func Sound_PlayAmbientLoop($sRelPath)
    If Not $g_bSoundInitialized Then Return
    If $g_bSoundAmbientPlaying And $g_sSoundAmbientPath = $sRelPath Then Return
    Sound_StopAmbientLoop()
    If $g_sSoundAmbientPath <> $sRelPath Then
        If $g_sSoundAmbientPath <> "" Then
            _Sound_Mci("close " & $SOUND_AMBIENT_ALIAS)
            MapRemove($g_mSoundAliasVolumes, $SOUND_AMBIENT_ALIAS)
            $g_sSoundAmbientPath = ""
        EndIf
        ; mpegvideo : le device waveaudio des .wav refuse « setaudio volume »
        ; (cf. _Sound_OpenSfxSlot).
        If Not _Sound_OpenAlias(Game_ProjectPath($sRelPath), $SOUND_AMBIENT_ALIAS, "mpegvideo") Then Return
        $g_sSoundAmbientPath = $sRelPath
    EndIf
    $g_bSoundAmbientPlaying = True
    _Sound_ApplyAmbientVolume()
    _Sound_Mci("play " & $SOUND_AMBIENT_ALIAS & " from 0")
    $g_hSoundAmbientPlayTimer = TimerInit()
EndFunc

; ambiantLoop.stop(). No-op si rien ne tourne.
Func Sound_StopAmbientLoop()
    If Not $g_bSoundAmbientPlaying Then Return
    $g_bSoundAmbientPlaying = False
    _Sound_Mci("stop " & $SOUND_AMBIENT_ALIAS)
EndFunc

Func Sound_IsAmbientLoopPlaying()
    Return $g_bSoundAmbientPlaying
EndFunc

; Volume du canal musique : reglage du joueur x attenuation.
Func _Sound_ApplyAmbientVolume()
    If $g_sSoundAmbientPath = "" Then Return
    _Sound_ApplyMciVolumeExact($SOUND_AMBIENT_ALIAS, $g_iSoundMusicVolume * $g_fSoundMusicDuck)
EndFunc

; MCI ne boucle pas le fichier : relance a la fin de chaque passe (meme principe
; que la musique). En pause, l'etat MCI est « paused » : rien n'est relance.
Func _Sound_UpdateAmbientLoop()
    If Not $g_bSoundAmbientPlaying Then Return
    If Not _Sound_ShouldPollLoop($SOUND_AMBIENT_ALIAS, $g_hSoundAmbientPlayTimer, $g_hSoundAmbientPollTimer) Then Return
    Local $sMode = _Sound_Mci("status " & $SOUND_AMBIENT_ALIAS & " mode", True)
    If @error Then Return
    If StringStripWS($sMode, 3) = "stopped" Then
        _Sound_Mci("play " & $SOUND_AMBIENT_ALIAS & " from 0")
        $g_hSoundAmbientPlayTimer = TimerInit()
    EndIf
EndFunc

; Attenue la musique a $fRatio (0..1) de son reglage : 0.2 pendant la sonnerie
; de portable, 0 pour la couper sans l'arreter (fin de cours, crise). Le reglage
; du joueur n'est pas touche ; Sound_RestoreMusic le retablit.
Func Sound_DuckMusic($fRatio)
    $g_fSoundMusicDuck = SfxSched_ClampGain($fRatio)
    If Not $g_bSoundInitialized Then Return
    _Sound_ApplyMusicVolume()
EndFunc

Func Sound_RestoreMusic()
    $g_fSoundMusicDuck = 1
    If Not $g_bSoundInitialized Then Return
    _Sound_ApplyMusicVolume()
EndFunc

Func Sound_IsMusicDucked()
    Return ($g_fSoundMusicDuck < 1)
EndFunc

; Boucle de la musique : a appeler chaque frame. MCI ne boucle pas le mp3
; nativement, donc on relance la piste des qu'elle s'arrete.
Func Sound_Update()
    ; Socle de fidelite (issue #1132) : sons differes, fondus, boucles a N.
    ; Horloge = delta de frame, celle des partitions : un son differe tombe au
    ; pas qu'il accompagne, meme quand la frame rame.
    If $g_bSoundInitialized Then
        Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
        _Sound_UpdatePendingSfx($fDeltaMs)
        _Sound_UpdateFades($fDeltaMs)
        _Sound_UpdatePans($fDeltaMs)
        _Sound_UpdateLoopCounts()
    EndIf
    _Sound_UpdateLoopSfx()
    _Sound_UpdateAmbientLoop()
    If Not _Sound_ShouldPollLoop($g_sSoundMusicAlias, $g_hSoundMusicPlayTimer, $g_hSoundMusicPollTimer) Then Return

    Local $sMode = _Sound_Mci("status " & $g_sSoundMusicAlias & " mode", True)
    If @error Then Return
    If StringStripWS($sMode, 3) = "stopped" Then
        _Sound_Mci("play " & $g_sSoundMusicAlias & " from 0")
        $g_hSoundMusicPlayTimer = TimerInit()
    EndIf
EndFunc

; Synchronise la musique d'ambiance avec la scene active. A appeler chaque
; frame ; ne declenche un changement qu'au changement reel de scene.
;
; $bBlocked : vrai quand un ecran-overlay hors scene (choix de mission, fin de
; mission, choix de competence) est affiche. La musique est alors mise en pause
; et reprise a la fermeture de l'ecran (issue #329). On agit uniquement sur les
; transitions bloque <-> debloque : appeler Sound_ResumeMusic chaque frame
; rearmerait l'anti-rebond et casserait la detection de fin de boucle.
Func Sound_UpdateSceneMusic($bBlocked = False)
    If Not $g_bSoundInitialized Then Return

    ; Changement de scene (issue #1132) : ce qui etait programme pour la scene
    ; qui s'en va ne doit pas sonner dans la suivante.
    If $g_tScene[$SCENE_ACTIVE_TYPE] <> $g_iSoundLastSceneType Then
        $g_iSoundLastSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
        _Sound_OnSceneChanged()
    EndIf

    ; Retenue de la musique de scene (issue #561). Tant qu'elle est active on ne
    ; relance rien (silence). Quand la reprise programmee arrive a echeance, on
    ; leve la retenue et on tombe dans la logique normale ci-dessous pour
    ; (re)lancer la piste d'ambiance des cette frame, depuis le debut.
    If $g_bSoundSceneMusicHold Then
        If $g_hSoundSceneMusicReleaseTimer <> 0 _
                And TimerDiff($g_hSoundSceneMusicReleaseTimer) >= $g_iSoundSceneMusicReleaseDelayMs Then
            Sound_ReleaseSceneMusic()
        Else
            Return
        EndIf
    EndIf

    If $bBlocked Then
        If Not $g_bSoundSceneBlocked Then
            $g_bSoundSceneBlocked = True
            Sound_PauseMusic()
        EndIf
        Return
    EndIf

    Local $bWasBlocked = $g_bSoundSceneBlocked
    $g_bSoundSceneBlocked = False

    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    If $iSceneType = $g_iSoundMusicSceneType Then
        ; Meme scene qu'avant le blocage : reprendre la piste a sa position.
        If $bWasBlocked Then Sound_ResumeMusic()
        Return
    EndIf
    ; Scene differente (ou aucune musique en cours) : (re)lancer la piste.
    Sound_PlayMusic($iSceneType)
EndFunc

; Musique des ecrans hors « Jouer » (issue #1369). A appeler chaque frame, avant
; Sound_UpdateSceneMusic. Renvoie True quand elle tient la musique de la frame
; (ecran hors jeu affiche) : la synchronisation de scene doit alors etre sautee.
;
; $bOutGame : un ecran du bandeau autre que « Jouer » est affiche.
; $bBlocked : un ecran bloquant la musique de la scene est ouvert sous lui
;             (Game_IsMusicBlocked), lu au retour sur « Jouer ».
Func Sound_UpdateOutGameMusic($bOutGame, $bBlocked)
    If Not $g_bSoundInitialized Then Return False

    If $bOutGame Then
        If Not $g_bSoundOutGame Then
            $g_bSoundOutGame = True
            ; La boucle sick.wav de l'arret maladie se tait sous l'ecran.
            If $g_bSoundAmbientPlaying Then _Sound_Mci("pause " & $SOUND_AMBIENT_ALIAS)
            ; Piste en pause sous un ecran bloquant : Sound_PlayMusic ne la
            ; reprendrait pas si c'est deja celle du home. Coupee pour repartir.
            If $g_bSoundSceneBlocked Then Sound_StopMusic()
            ; Plein volume sur l'ecran, attenuation de la scene gardee de cote.
            $g_fSoundOutGameSavedDuck = $g_fSoundMusicDuck
            Sound_RestoreMusic()
        EndIf
        ; Sans effet quand la piste du home tourne deja : pas de redemarrage en
        ; passant d'un ecran hors jeu a l'autre.
        Sound_PlayMusic($SCENE_TYPE_HOME)
        Return True
    EndIf

    If $g_bSoundOutGame Then
        $g_bSoundOutGame = False
        Local $bSceneIsHome = ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_HOME)
        If MusicRules_ShouldStopOnReturn($bSceneIsHome, $g_bSoundSceneMusicHold, $bBlocked) Then Sound_StopMusic()
        Sound_DuckMusic($g_fSoundOutGameSavedDuck)
        If $g_bSoundAmbientPlaying And MusicRules_ShouldResumeAmbientOnReturn($bBlocked) Then
            _Sound_Mci("resume " & $SOUND_AMBIENT_ALIAS)
            $g_hSoundAmbientPlayTimer = TimerInit()
        EndIf
    EndIf
    Return False
EndFunc

; ----------------------------------------------------------------------------
;  SFX
; ----------------------------------------------------------------------------
; Joue un effet (chemin relatif au projet). Plusieurs SFX differents sonnent en
; meme temps (alias distincts), et un MEME effet rejoue avant la fin de la
; lecture precedente ne la coupe pas : il prend une VOIX libre (US #846).
;
; Un alias MCI unique par fichier ferait un « play from 0 » sur la lecture en
; cours et la tuerait -- ce qui s'entendait des que plusieurs eleves recevaient
; le meme son coup sur coup (statuts poses par rangee, #844 ; « Concentration »,
; #796). Les voix sont ouvertes une par une, a la demande : un effet joue une
; seule fois n'en ouvre toujours qu'une.
Func Sound_PlaySfx($sRelPath)
    Sound_PlaySfxEx($sRelPath)
EndFunc

; Bip de l'interface (issue #1342). L'original le joue a 0.5 partout : au clic
; sur un objet ou un personnage vers lequel James se rend (gotoAndDo, Manager.hx
; l. 4133), au clic sur un decor qu'il commente (setAmbiantDesc, Iso.hx l. 229)
; et a l'ouverture d'une popup de choix (query, l. 3523).
Global Const $SOUND_UI_BIP_SFX = "assets/sounds/sfx/96__SFX_bip01.wav"
Global Const $SOUND_UI_BIP_VOLUME = 0.5

Func Sound_PlayUiBip()
    Sound_PlaySfxEx($SOUND_UI_BIP_SFX, $SOUND_UI_BIP_VOLUME)
EndFunc

; Joue un effet avec un volume PROPRE ($fVolume 0..1, multiplie par le volume
; SFX du joueur) et un panoramique ($fPan -1 gauche .. +1 droite) -- le
; « play(0.3, -0.5) » de l'original (issue #1132). $sRelPath peut nommer une
; famille de variantes ("@studentHit", cf. SfxVariants_Resolve). Le repli MCI
; applique le volume et ignore le panoramique.
Func Sound_PlaySfxEx($sRelPath, $fVolume = 1, $fPan = 0)
    If Not $g_bSoundInitialized Then Return
    ; Hors ecran de jeu (overlay choix/fin de mission, choix de competence), on ne
    ; joue aucun SFX (issue #339). On interroge la condition en direct plutot que le
    ; flag $g_bSoundSceneBlocked, rafraichi une seule fois par frame : un SFX one-shot
    ; (ex. gain d'XP applique des MissionEnd_Trigger) part au moment meme de la
    ; transition, avant que le flag de la frame ne soit a jour -> il fuirait.
    If Game_IsMusicBlocked() Then Return
    ; Mise en scene avancee en accelere, animations coupees (US #1075) : tous ses
    ; sons partiraient dans la meme frame.
    If Anim_IsMuted() Then Return

    Local $sPath = SfxVariants_Resolve($sRelPath)
    If $sPath = "" Then Return
    Local $fGain = SfxSched_ClampGain($fVolume)

    ; DirectSound d'abord ; s'il refuse CE fichier (illisible, format refuse par
    ; le peripherique), on enchaine sur le chemin MCI juste en dessous. Rien
    ; n'ayant ete joue, il n'y a pas de double lecture.
    If _Sound_UseDirectSound() Then
        If DSfx_Play(Game_ProjectPath($sPath), $g_iSoundSfxVolume, False, $SOUND_SFX_MAX_VOICES, _
                $fGain, SfxSched_ClampPan($fPan)) >= 0 Then Return
    EndIf

    _Sound_PlaySfxMci($sPath, $fGain)
EndFunc

; Lecture one-shot par le repli MCI. Rend le slot joue, -1 si le fichier est
; introuvable.
Func _Sound_PlaySfxMci($sRelPath, $fGain)
    Local $iSlot = _Sound_AcquireSfxVoice($sRelPath)
    If $iSlot < 0 Then Return -1
    Local $sAlias = $g_aSoundSfxAliases[$iSlot]
    $g_aSoundSfxGains[$iSlot] = $fGain
    _Sound_ApplyMciVolumeExact($sAlias, $g_iSoundSfxVolume * $fGain)
    _Sound_Mci("play " & $sAlias & " from 0")
    $g_aSoundSfxPlayTimers[$iSlot] = TimerInit()
    Return $iSlot
EndFunc

; --- Sons differes (issue #1132) ---------------------------------------------
; Joue $sRelPath dans $iDelayMs SANS retenir l'appelant : le « 300>>SBANK.x() »
; de l'original. $sOwner nomme la mise en scene qui l'a programme
; ($SOUND_OWNER_*) : son arret annule ses seuls sons (Sound_CancelPendingSfx).
; Rien n'est programme pendant une avance acceleree (touche A, #1075) : la mise
; en scene se solde dans la frame, son son tomberait apres elle.
Func Sound_PlaySfxAfter($sRelPath, $iDelayMs, $fVolume = 1, $fPan = 0, $sOwner = "")
    If Not $g_bSoundInitialized Then Return
    If Anim_IsMuted() Then Return
    If Number($iDelayMs) <= 0 Then
        Sound_PlaySfxEx($sRelPath, $fVolume, $fPan)
        Return
    EndIf
    SfxSched_Enqueue($g_aSoundPendingSfx, $g_fSoundPendingClockMs, $sRelPath, $iDelayMs, $fVolume, $fPan, $sOwner)
EndFunc

; Annule les sons differes de $sOwner ("" = tous).
Func Sound_CancelPendingSfx($sOwner = "")
    SfxSched_Cancel($g_aSoundPendingSfx, $sOwner)
EndFunc

Func _Sound_UpdatePendingSfx($fDeltaMs)
    If SfxSched_Count($g_aSoundPendingSfx) = 0 Then Return
    Local $aDue = SfxSched_Advance($g_aSoundPendingSfx, $g_fSoundPendingClockMs, $fDeltaMs)
    For $i = 0 To UBound($aDue) - 1
        ; Sound_PlaySfxEx repasse les gardes (ecran hors jeu, avance acceleree) :
        ; un son echu a ce moment-la se tait, comme un son direct.
        Sound_PlaySfxEx($aDue[$i][$SFXQ_PATH], $aDue[$i][$SFXQ_VOLUME], $aDue[$i][$SFXQ_PAN])
    Next
EndFunc

; --- Fondus (issue #1132) ----------------------------------------------------
; Fond lineairement le volume des voix EN COURS de $sRelPath vers $fTarget (0..1)
; en $iMs -- le « tweenVolume » de l'original. Une cible nulle ARRETE la voix au
; bout du fondu, ce qui la libere. Un nouveau fondu sur une voix remplace le
; precedent et part du volume ou elle en est.
Func Sound_FadeSfx($sRelPath, $fTarget, $iMs)
    If Not $g_bSoundInitialized Then Return
    Local $fTo = SfxSched_ClampGain($fTarget)

    If _Sound_UseDirectSound() Then
        Local $sFullPath = Game_ProjectPath($sRelPath)
        For $i = 0 To DSfx_GetVoiceCount() - 1
            If DSfx_GetVoicePath($i) <> $sFullPath Then ContinueLoop
            If DSfx_IsVoiceFinished($i) Then ContinueLoop
            _Sound_AddFade(True, $i, $sFullPath, DSfx_GetVoiceGain($i), $fTo, $iMs)
        Next
    EndIf

    For $i = 0 To UBound($g_aSoundSfxPaths) - 1
        If Not _Sound_IsSfxSlotOf($i, $sRelPath) Then ContinueLoop
        If $g_aSoundSfxAliases[$i] = "" Then ContinueLoop
        _Sound_AddFade(False, $i, $sRelPath, $g_aSoundSfxGains[$i], $fTo, $iMs)
    Next
    ; Duree nulle : solde dans la foulee plutot qu'a la frame suivante.
    If Number($iMs) <= 0 Then _Sound_UpdateFades(0)
EndFunc

Func _Sound_AddFade($bIsDSfx, $iIndex, $sPath, $fFrom, $fTo, $iMs)
    _Sound_RemoveFades($bIsDSfx, $iIndex, "")
    Local $iN = UBound($g_aSoundFades)
    ReDim $g_aSoundFades[$iN + 1][$SOUNDFADE_COLS]
    $g_aSoundFades[$iN][$SOUNDFADE_IS_DSFX] = $bIsDSfx
    $g_aSoundFades[$iN][$SOUNDFADE_INDEX] = $iIndex
    $g_aSoundFades[$iN][$SOUNDFADE_PATH] = $sPath
    $g_aSoundFades[$iN][$SOUNDFADE_FROM] = $fFrom
    $g_aSoundFades[$iN][$SOUNDFADE_TO] = $fTo
    $g_aSoundFades[$iN][$SOUNDFADE_DURATION_MS] = Number($iMs)
    $g_aSoundFades[$iN][$SOUNDFADE_ELAPSED_MS] = 0
EndFunc

; Retire les fondus d'une voix ($iIndex >= 0) ou d'un son ($sPath <> "").
Func _Sound_RemoveFades($bIsDSfx, $iIndex, $sPath)
    Local $iCount = UBound($g_aSoundFades)
    If $iCount = 0 Then Return
    Local $aKeep[$iCount][$SOUNDFADE_COLS], $iKeep = 0
    For $i = 0 To $iCount - 1
        Local $bMatch = False
        If $iIndex >= 0 Then
            $bMatch = ($g_aSoundFades[$i][$SOUNDFADE_IS_DSFX] = $bIsDSfx And $g_aSoundFades[$i][$SOUNDFADE_INDEX] = $iIndex)
        ElseIf $sPath <> "" Then
            $bMatch = ($g_aSoundFades[$i][$SOUNDFADE_PATH] = $sPath)
        EndIf
        If $bMatch Then ContinueLoop
        For $c = 0 To $SOUNDFADE_COLS - 1
            $aKeep[$iKeep][$c] = $g_aSoundFades[$i][$c]
        Next
        $iKeep += 1
    Next
    ReDim $aKeep[$iKeep][$SOUNDFADE_COLS]
    $g_aSoundFades = $aKeep
EndFunc

; Avance les fondus. Une voix DirectSound rebranchee entre-temps sur un autre
; son sort du suivi sans etre touchee.
Func _Sound_UpdateFades($fDeltaMs)
    Local $iCount = UBound($g_aSoundFades)
    If $iCount = 0 Then Return
    Local $aKeep[$iCount][$SOUNDFADE_COLS], $iKeep = 0
    For $i = 0 To $iCount - 1
        Local $bIsDSfx = $g_aSoundFades[$i][$SOUNDFADE_IS_DSFX]
        Local $iIndex = $g_aSoundFades[$i][$SOUNDFADE_INDEX]
        Local $sPath = $g_aSoundFades[$i][$SOUNDFADE_PATH]
        Local $fTo = $g_aSoundFades[$i][$SOUNDFADE_TO]
        If $bIsDSfx And DSfx_GetVoicePath($iIndex) <> $sPath Then ContinueLoop

        Local $fElapsed = $g_aSoundFades[$i][$SOUNDFADE_ELAPSED_MS] + Number($fDeltaMs)
        Local $fDuration = $g_aSoundFades[$i][$SOUNDFADE_DURATION_MS]
        Local $bDone = ($fElapsed >= $fDuration)
        Local $fGain = SfxSched_FadeGainAt($g_aSoundFades[$i][$SOUNDFADE_FROM], $fTo, $fElapsed, $fDuration)

        If $bIsDSfx Then
            If $bDone And $fTo <= 0 Then
                DSfx_StopVoiceIfPath($iIndex, $sPath)
            Else
                DSfx_SetVoiceGain($iIndex, $fGain, $g_iSoundSfxVolume)
            EndIf
        ElseIf $bDone Then
            _Sound_SetMciSlotGain($iIndex, $fTo)
        EndIf
        If $bDone Then ContinueLoop

        $g_aSoundFades[$i][$SOUNDFADE_ELAPSED_MS] = $fElapsed
        For $c = 0 To $SOUNDFADE_COLS - 1
            $aKeep[$iKeep][$c] = $g_aSoundFades[$i][$c]
        Next
        $iKeep += 1
    Next
    ReDim $aKeep[$iKeep][$SOUNDFADE_COLS]
    $g_aSoundFades = $aKeep
EndFunc

; --- Panoramiques glissants (issue #1221) ------------------------------------
; Fait glisser lineairement le panoramique des voix EN COURS de $sRelPath vers
; $fTarget (-1 gauche .. +1 droite) en $iMs -- le « tweenPanning » de l'original.
; Un nouveau glissement sur une voix remplace le precedent et part du panoramique
; ou elle en est. DirectSound seul : le repli MCI ignore le panoramique.
Func Sound_PanSfx($sRelPath, $fTarget, $iMs)
    If Not $g_bSoundInitialized Then Return
    If Not _Sound_UseDirectSound() Then Return
    Local $fTo = SfxSched_ClampPan($fTarget)
    Local $sFullPath = Game_ProjectPath($sRelPath)
    For $i = 0 To DSfx_GetVoiceCount() - 1
        If DSfx_GetVoicePath($i) <> $sFullPath Then ContinueLoop
        If DSfx_IsVoiceFinished($i) Then ContinueLoop
        _Sound_AddPan($i, $sFullPath, DSfx_GetVoicePan($i), $fTo, $iMs)
    Next
    ; Duree nulle : solde dans la foulee plutot qu'a la frame suivante.
    If Number($iMs) <= 0 Then _Sound_UpdatePans(0)
EndFunc

Func _Sound_AddPan($iVoice, $sFullPath, $fFrom, $fTo, $iMs)
    _Sound_RemovePans($iVoice, "")
    Local $iN = UBound($g_aSoundPans)
    ReDim $g_aSoundPans[$iN + 1][$SOUNDPAN_COLS]
    $g_aSoundPans[$iN][$SOUNDPAN_VOICE] = $iVoice
    $g_aSoundPans[$iN][$SOUNDPAN_PATH] = $sFullPath
    $g_aSoundPans[$iN][$SOUNDPAN_FROM] = $fFrom
    $g_aSoundPans[$iN][$SOUNDPAN_TO] = $fTo
    $g_aSoundPans[$iN][$SOUNDPAN_DURATION_MS] = Number($iMs)
    $g_aSoundPans[$iN][$SOUNDPAN_ELAPSED_MS] = 0
EndFunc

; Retire les glissements d'une voix ($iVoice >= 0) ou d'un son ($sFullPath <> "").
Func _Sound_RemovePans($iVoice, $sFullPath)
    Local $iCount = UBound($g_aSoundPans)
    If $iCount = 0 Then Return
    Local $aKeep[$iCount][$SOUNDPAN_COLS], $iKeep = 0
    For $i = 0 To $iCount - 1
        If $iVoice >= 0 And $g_aSoundPans[$i][$SOUNDPAN_VOICE] = $iVoice Then ContinueLoop
        If $sFullPath <> "" And $g_aSoundPans[$i][$SOUNDPAN_PATH] = $sFullPath Then ContinueLoop
        For $c = 0 To $SOUNDPAN_COLS - 1
            $aKeep[$iKeep][$c] = $g_aSoundPans[$i][$c]
        Next
        $iKeep += 1
    Next
    ReDim $aKeep[$iKeep][$SOUNDPAN_COLS]
    $g_aSoundPans = $aKeep
EndFunc

; Avance les glissements. Une voix rebranchee entre-temps sur un autre son, ou
; deja finie, sort du suivi sans etre touchee.
Func _Sound_UpdatePans($fDeltaMs)
    Local $iCount = UBound($g_aSoundPans)
    If $iCount = 0 Then Return
    Local $aKeep[$iCount][$SOUNDPAN_COLS], $iKeep = 0
    For $i = 0 To $iCount - 1
        Local $iVoice = $g_aSoundPans[$i][$SOUNDPAN_VOICE]
        If DSfx_GetVoicePath($iVoice) <> $g_aSoundPans[$i][$SOUNDPAN_PATH] Then ContinueLoop
        If DSfx_IsVoiceFinished($iVoice) Then ContinueLoop

        Local $fElapsed = $g_aSoundPans[$i][$SOUNDPAN_ELAPSED_MS] + Number($fDeltaMs)
        Local $fDuration = $g_aSoundPans[$i][$SOUNDPAN_DURATION_MS]
        DSfx_SetVoicePan($iVoice, SfxSched_PanAt($g_aSoundPans[$i][$SOUNDPAN_FROM], _
                $g_aSoundPans[$i][$SOUNDPAN_TO], $fElapsed, $fDuration))
        If $fElapsed >= $fDuration Then ContinueLoop

        $g_aSoundPans[$i][$SOUNDPAN_ELAPSED_MS] = $fElapsed
        For $c = 0 To $SOUNDPAN_COLS - 1
            $aKeep[$iKeep][$c] = $g_aSoundPans[$i][$c]
        Next
        $iKeep += 1
    Next
    ReDim $aKeep[$iKeep][$SOUNDPAN_COLS]
    $g_aSoundPans = $aKeep
EndFunc

; Regle le gain d'un slot MCI (repli). Gain nul = slot arrete.
Func _Sound_SetMciSlotGain($iSlot, $fGain)
    If $iSlot < 0 Or $iSlot >= UBound($g_aSoundSfxAliases) Then Return
    Local $sAlias = $g_aSoundSfxAliases[$iSlot]
    If $sAlias = "" Then Return
    If $fGain <= 0 Then
        _Sound_Mci("stop " & $sAlias)
        $g_aSoundSfxPlayTimers[$iSlot] = 0
        If $sAlias = $g_sSoundLoopSfxAlias Then $g_sSoundLoopSfxAlias = ""
        Return
    EndIf
    $g_aSoundSfxGains[$iSlot] = $fGain
    _Sound_ApplyMciVolumeExact($sAlias, $g_iSoundSfxVolume * $fGain)
EndFunc

; --- Boucle a N repetitions (issue #1132) ------------------------------------
; Joue $sRelPath $iCount fois d'affilee puis s'arrete -- le « playLoop(3) » de
; l'original. En DirectSound, boucle NATIVE (aucun blanc entre deux passes) que
; Sound_Update fait cesser de reboucler pendant la derniere passe. En repli MCI,
; les passes suivantes sont des relectures programmees bout a bout.
Func Sound_PlaySfxLoopCount($sRelPath, $iCount, $fVolume = 1, $fPan = 0)
    If Not $g_bSoundInitialized Then Return
    If Game_IsMusicBlocked() Then Return
    If Anim_IsMuted() Then Return
    Local $sPath = SfxVariants_Resolve($sRelPath)
    If $sPath = "" Then Return
    If Int($iCount) <= 1 Then
        Sound_PlaySfxEx($sPath, $fVolume, $fPan)
        Return
    EndIf
    Local $fGain = SfxSched_ClampGain($fVolume)

    If _Sound_UseDirectSound() Then
        Local $sFullPath = Game_ProjectPath($sPath)
        Local $iLengthMs = DSfx_GetSoundLengthMs($sFullPath)
        If $iLengthMs > 0 Then
            Local $iVoice = DSfx_Play($sFullPath, $g_iSoundSfxVolume, True, $SOUND_SFX_MAX_VOICES, _
                    $fGain, SfxSched_ClampPan($fPan))
            If $iVoice >= 0 Then
                Local $iN = UBound($g_aSoundLoopCounts)
                ReDim $g_aSoundLoopCounts[$iN + 1][$SOUNDLOOPN_COLS]
                $g_aSoundLoopCounts[$iN][$SOUNDLOOPN_VOICE] = $iVoice
                $g_aSoundLoopCounts[$iN][$SOUNDLOOPN_PATH] = $sFullPath
                $g_aSoundLoopCounts[$iN][$SOUNDLOOPN_END_AT_MS] = SfxSched_LoopEndPassAtMs($iLengthMs, $iCount)
                $g_aSoundLoopCounts[$iN][$SOUNDLOOPN_TIMER] = TimerInit()
                Return
            EndIf
        EndIf
        ; Fichier refuse par DirectSound : repli MCI ci-dessous.
    EndIf

    Local $iSlot = _Sound_PlaySfxMci($sPath, $fGain)
    If $iSlot < 0 Then Return
    Local $iSlotLengthMs = $g_aSoundSfxLengths[$iSlot]
    If $iSlotLengthMs <= 0 Then Return ; duree inconnue : une seule passe
    For $iPass = 1 To Int($iCount) - 1
        SfxSched_Enqueue($g_aSoundPendingSfx, $g_fSoundPendingClockMs, $sPath, $iPass * $iSlotLengthMs, $fGain, $fPan)
    Next
EndFunc

; Fait cesser de reboucler les boucles a N arrivees a leur derniere passe. Une
; voix rebranchee entre-temps (ou arretee) sort du suivi sans etre touchee.
Func _Sound_UpdateLoopCounts()
    Local $iCount = UBound($g_aSoundLoopCounts)
    If $iCount = 0 Then Return
    Local $aKeep[$iCount][$SOUNDLOOPN_COLS], $iKeep = 0
    For $i = 0 To $iCount - 1
        Local $iVoice = $g_aSoundLoopCounts[$i][$SOUNDLOOPN_VOICE]
        If DSfx_GetVoicePath($iVoice) <> $g_aSoundLoopCounts[$i][$SOUNDLOOPN_PATH] Then ContinueLoop
        If TimerDiff($g_aSoundLoopCounts[$i][$SOUNDLOOPN_TIMER]) >= $g_aSoundLoopCounts[$i][$SOUNDLOOPN_END_AT_MS] Then
            DSfx_EndLoopAfterPass($iVoice)
            ContinueLoop
        EndIf
        For $c = 0 To $SOUNDLOOPN_COLS - 1
            $aKeep[$iKeep][$c] = $g_aSoundLoopCounts[$i][$c]
        Next
        $iKeep += 1
    Next
    ReDim $aKeep[$iKeep][$SOUNDLOOPN_COLS]
    $g_aSoundLoopCounts = $aKeep
EndFunc

; Termine toutes les boucles a N (fin de passe en cours), ou celles d'un son.
Func _Sound_EndLoopCounts($sFullPath = "")
    Local $iCount = UBound($g_aSoundLoopCounts)
    If $iCount = 0 Then Return
    Local $aKeep[$iCount][$SOUNDLOOPN_COLS], $iKeep = 0
    For $i = 0 To $iCount - 1
        If $sFullPath = "" Or $g_aSoundLoopCounts[$i][$SOUNDLOOPN_PATH] = $sFullPath Then
            If DSfx_GetVoicePath($g_aSoundLoopCounts[$i][$SOUNDLOOPN_VOICE]) = $g_aSoundLoopCounts[$i][$SOUNDLOOPN_PATH] Then _
                    DSfx_EndLoopAfterPass($g_aSoundLoopCounts[$i][$SOUNDLOOPN_VOICE])
            ContinueLoop
        EndIf
        For $c = 0 To $SOUNDLOOPN_COLS - 1
            $aKeep[$iKeep][$c] = $g_aSoundLoopCounts[$i][$c]
        Next
        $iKeep += 1
    Next
    ReDim $aKeep[$iKeep][$SOUNDLOOPN_COLS]
    $g_aSoundLoopCounts = $aKeep
EndFunc

; Changement de scene (issue #1132) : sons differes annules, fondus soldes a
; leur cible (une voix en route vers le silence ne doit pas continuer a mi-volume
; dans la scene suivante), boucles a N terminees, musique retablie.
Func _Sound_OnSceneChanged()
    Sound_CancelPendingSfx()
    Local $iFades = UBound($g_aSoundFades)
    For $i = 0 To $iFades - 1
        $g_aSoundFades[$i][$SOUNDFADE_ELAPSED_MS] = $g_aSoundFades[$i][$SOUNDFADE_DURATION_MS]
    Next
    _Sound_UpdateFades(0)
    ; Panoramiques glissants soldes a leur cible, comme les fondus (#1221).
    Local $iPans = UBound($g_aSoundPans)
    For $i = 0 To $iPans - 1
        $g_aSoundPans[$i][$SOUNDPAN_ELAPSED_MS] = $g_aSoundPans[$i][$SOUNDPAN_DURATION_MS]
    Next
    _Sound_UpdatePans(0)
    _Sound_EndLoopCounts()
    Sound_RestoreMusic()
EndFunc

; Choisit la voix a utiliser pour une lecture de $sRelPath et renvoie son index
; de slot (-1 si le fichier est introuvable). Dans l'ordre : la premiere voix
; deja ouverte qui soit libre, sinon une voix neuve tant que le plafond le
; permet, sinon la lecture la plus ancienne (seule branche qui coupe un son).
; Un seul balayage du cache, comme le lookup qu'il remplace.
Func _Sound_AcquireSfxVoice($sRelPath)
    Local $sPrefix = $sRelPath & "#"
    Local $iPrefixLen = StringLen($sPrefix)
    Local $iVoices = 0, $iOldest = -1, $fOldestElapsed = -1

    For $i = 0 To UBound($g_aSoundSfxPaths) - 1
        If StringLeft($g_aSoundSfxPaths[$i], $iPrefixLen) <> $sPrefix Then ContinueLoop
        If _Sound_IsSfxVoiceFree($i) Then Return $i
        $iVoices += 1
        Local $fElapsed = TimerDiff($g_aSoundSfxPlayTimers[$i])
        If $fElapsed > $fOldestElapsed Then
            $fOldestElapsed = $fElapsed
            $iOldest = $i
        EndIf
    Next

    ; Toutes les voix ouvertes sonnent encore. Les voix etant numerotees dans
    ; leur ordre d'ouverture et jamais liberees, $iVoices est le numero de la
    ; suivante.
    If $iVoices < $SOUND_SFX_MAX_VOICES Then
        Local $iSlot = _Sound_OpenSfxSlot($sRelPath, $sPrefix & $iVoices)
        If $iSlot >= 0 Then Return $iSlot
    EndIf
    Return $iOldest
EndFunc

; Une voix est libre quand sa derniere lecture est terminee, deduit de la duree
; du fichier plutot que d'un « status <alias> mode » : ce dernier coute un appel
; MCI bloquant par voix a chaque SFX joue, pour une reponse qu'on peut calculer.
; Duree inconnue (MCI muet a l'ouverture) => voix consideree libre, ce qui
; ramene au comportement d'avant la polyphonie plutot que d'ouvrir des voix pour
; rien.
Func _Sound_IsSfxVoiceFree($iSlot)
    If $g_aSoundSfxPlayTimers[$iSlot] = 0 Then Return True
    If $g_aSoundSfxLengths[$iSlot] <= 0 Then Return True
    Return (TimerDiff($g_aSoundSfxPlayTimers[$iSlot]) >= $g_aSoundSfxLengths[$iSlot])
EndFunc

; Joue un SFX en boucle (un seul a la fois).
; En DirectSound la boucle est NATIVE (DSBPLAY_LOOPING) : le peripherique
; reboucle tout seul, il n'y a plus rien a relancer ni a sonder par frame. En
; repli MCI, la relance est faite par Sound_Update a la fin de chaque passe.
; $fVolume (0..1) : volume propre de la boucle, multiplie par le volume SFX du
; joueur (issue #1342).
Func Sound_PlaySfxLoop($sRelPath, $fVolume = 1)
    If Not $g_bSoundInitialized Then Return
    ; Idem Sound_PlaySfx : pas de SFX en boucle non plus hors ecran de jeu (issue #339).
    If Game_IsMusicBlocked() Then Return

    Sound_StopSfxLoop() ; un seul SFX en boucle a la fois, sur l'un ou l'autre chemin
    Local $fGain = SfxSched_ClampGain($fVolume)

    If _Sound_UseDirectSound() Then
        Local $sFullPath = Game_ProjectPath($sRelPath)
        Local $iVoice = DSfx_Play($sFullPath, $g_iSoundSfxVolume, True, 1, $fGain)
        If $iVoice >= 0 Then
            $g_iDSfxLoopVoice = $iVoice
            $g_sDSfxLoopPath = $sFullPath
            Return
        EndIf
        ; Fichier refuse par DirectSound : repli MCI ci-dessous.
    EndIf

    Local $sAlias = _Sound_GetSfxAlias($sRelPath)
    If $sAlias = "" Then Return
    $g_sSoundLoopSfxAlias = $sAlias
    If $fGain >= 1 Then
        _Sound_ApplyMciVolume($sAlias, $g_iSoundSfxVolume)
    Else
        _Sound_ApplyMciVolumeExact($sAlias, $g_iSoundSfxVolume * $fGain)
    EndIf
    _Sound_Mci("play " & $sAlias & " from 0")
    $g_hSoundLoopSfxTimer = TimerInit()
EndFunc

; Arrete le SFX en boucle en cours (no-op si aucun).
Func Sound_StopSfxLoop()
    If $g_iDSfxLoopVoice >= 0 Then
        ; La voix a pu etre rebranchee a un autre son si le pool a sature :
        ; l'arreter sans verifier couperait ce son-la.
        DSfx_StopVoiceIfPath($g_iDSfxLoopVoice, $g_sDSfxLoopPath)
        $g_iDSfxLoopVoice = -1
        $g_sDSfxLoopPath = ""
    EndIf
    If $g_sSoundLoopSfxAlias <> "" Then _Sound_Mci("stop " & $g_sSoundLoopSfxAlias)
    $g_sSoundLoopSfxAlias = ""
EndFunc

; Arrete un SFX en cours de lecture (identifie par son chemin relatif) : TOUTES
; ses voix, plus son slot dedie s'il en a un. Lookup seul (pas d'ouverture
; d'alias) : no-op si l'effet n'a jamais ete joue, ou s'il est deja termine
; ("stop" MCI sur un alias arrete est sans effet).
Func Sound_StopSfx($sRelPath)
    ; Les deux chemins peuvent porter des lectures de ce fichier (repli MCI par
    ; fichier) : arreter les deux. Le balayage MCI ne fait rien si aucun alias n'a
    ; jamais ete ouvert.
    If _Sound_UseDirectSound() Then DSfx_Stop(Game_ProjectPath($sRelPath))
    ; Socle #1132 : ses relectures programmees (sons differes, passes MCI d'une
    ; boucle a N), ses fondus et ses boucles a N s'arretent avec lui.
    SfxSched_Cancel($g_aSoundPendingSfx, "", $sRelPath)
    _Sound_RemoveFades(False, -1, $sRelPath)
    _Sound_RemoveFades(True, -1, Game_ProjectPath($sRelPath))
    _Sound_RemovePans(-1, Game_ProjectPath($sRelPath))
    _Sound_EndLoopCounts(Game_ProjectPath($sRelPath))

    For $i = 0 To UBound($g_aSoundSfxPaths) - 1
        If Not _Sound_IsSfxSlotOf($i, $sRelPath) Then ContinueLoop
        If $g_aSoundSfxAliases[$i] <> "" Then _Sound_Mci("stop " & $g_aSoundSfxAliases[$i])
        $g_aSoundSfxPlayTimers[$i] = 0 ; voix rendue immediatement
    Next
EndFunc

; Un SFX (identifie par son chemin relatif) est-il en cours de lecture ? Vrai des
; qu'une de ses voix sonne. Lookup seul (pas d'ouverture d'alias) : renvoie False
; si l'effet n'a jamais ete joue, ou si tous ses alias MCI sont arretes/termines.
; Sert a attendre la fin d'un SFX depuis une cinematique (issue #701).
Func Sound_IsSfxPlaying($sRelPath)
    ; Idem Sound_StopSfx : interroger les deux chemins, une lecture pouvant venir
    ; du repli MCI de ce fichier.
    If _Sound_UseDirectSound() And DSfx_IsPlaying(Game_ProjectPath($sRelPath)) Then Return True

    For $i = 0 To UBound($g_aSoundSfxPaths) - 1
        If Not _Sound_IsSfxSlotOf($i, $sRelPath) Then ContinueLoop
        If $g_aSoundSfxAliases[$i] = "" Then ContinueLoop
        Local $sMode = _Sound_Mci("status " & $g_aSoundSfxAliases[$i] & " mode", True)
        If @error Then ContinueLoop
        If StringStripWS($sMode, 3) = "playing" Then Return True
    Next
    Return False
EndFunc

; Le slot $iSlot porte-t-il $sRelPath, sous l'une ou l'autre forme de cle
; (slot dedie "<chemin>" ou voix "<chemin>#<voix>") ?
Func _Sound_IsSfxSlotOf($iSlot, $sRelPath)
    Local $sKey = $g_aSoundSfxPaths[$iSlot]
    If $sKey = $sRelPath Then Return True
    Return (StringLeft($sKey, StringLen($sRelPath) + 1) = $sRelPath & "#")
EndFunc

; Relance le SFX en boucle des qu'il s'arrete (meme principe que la musique).
; En DirectSound la boucle est native (DSBPLAY_LOOPING) : rien a relancer, et
; l'alias MCI est alors vide, sur quoi _Sound_ShouldPollLoop ne fait rien -- un
; seul chemin sert donc les deux, y compris le cas mixte ou seul ce fichier-la a
; du retomber sur MCI.
Func _Sound_UpdateLoopSfx()
    If Not _Sound_ShouldPollLoop($g_sSoundLoopSfxAlias, $g_hSoundLoopSfxTimer, $g_hSoundLoopSfxPollTimer) Then Return

    Local $sMode = _Sound_Mci("status " & $g_sSoundLoopSfxAlias & " mode", True)
    If @error Then Return
    If StringStripWS($sMode, 3) = "stopped" Then
        _Sound_Mci("play " & $g_sSoundLoopSfxAlias & " from 0")
        $g_hSoundLoopSfxTimer = TimerInit()
    EndIf
EndFunc

; Alias du slot DEDIE de $sRelPath (cle nue), ouvert a la demande. Reserve aux
; lectures pilotees ensuite par leur alias (boucles), les one-shot passant par
; les voix de _Sound_AcquireSfxVoice.
Func _Sound_GetSfxAlias($sRelPath)
    Local $iSlot = _Sound_FindSfxSlot($sRelPath)
    If $iSlot < 0 Then $iSlot = _Sound_OpenSfxSlot($sRelPath, $sRelPath)
    If $iSlot < 0 Then Return ""
    Return $g_aSoundSfxAliases[$iSlot]
EndFunc

; Index du slot de cache portant $sKey, -1 s'il n'est pas encore ouvert.
Func _Sound_FindSfxSlot($sKey)
    For $i = 0 To UBound($g_aSoundSfxPaths) - 1
        If $g_aSoundSfxPaths[$i] = $sKey Then Return $i
    Next
    Return -1
EndFunc

; Ouvre un alias MCI sur $sRelPath et l'enregistre dans le cache sous $sKey.
; Retourne l'index du slot cree, -1 si le fichier est introuvable.
Func _Sound_OpenSfxSlot($sRelPath, $sKey)
    Local $sAlias = "ts_sfx_" & $g_iSoundSfxCounter
    $g_iSoundSfxCounter += 1
    ; type mpegvideo (DirectShow) impose : le device waveaudio par defaut des .wav
    ; ne supporte pas "setaudio volume", le reglage du volume SFX serait ignore
    ; (issue #323). DirectShow joue les .wav et accepte le controle de volume.
    If Not _Sound_OpenAlias(Game_ProjectPath($sRelPath), $sAlias, "mpegvideo") Then Return -1

    Local $iN = UBound($g_aSoundSfxPaths)
    ReDim $g_aSoundSfxPaths[$iN + 1]
    ReDim $g_aSoundSfxAliases[$iN + 1]
    ReDim $g_aSoundSfxLengths[$iN + 1]
    ReDim $g_aSoundSfxPlayTimers[$iN + 1]
    ReDim $g_aSoundSfxGains[$iN + 1]
    $g_aSoundSfxGains[$iN] = 1
    $g_aSoundSfxPaths[$iN] = $sKey
    $g_aSoundSfxAliases[$iN] = $sAlias
    $g_aSoundSfxLengths[$iN] = _Sound_QueryLengthMs($sAlias)
    $g_aSoundSfxPlayTimers[$iN] = 0
    Return $iN
EndFunc

; Duree du media ouvert sous $sAlias, en ms (0 si MCI ne la donne pas). Lue une
; seule fois, a l'ouverture : c'est ce qui permet ensuite de savoir si une voix
; est libre sans repayer d'appel MCI.
Func _Sound_QueryLengthMs($sAlias)
    ; Sans ce reglage la duree pourrait revenir dans une autre unite (frames) et
    ; donner une voix « libre » a contretemps : format refuse => duree inconnue.
    _Sound_Mci("set " & $sAlias & " time format milliseconds")
    If @error Then Return 0
    Local $sLength = _Sound_Mci("status " & $sAlias & " length", True)
    If @error Then Return 0
    Return Int(Number(StringStripWS($sLength, 3)))
EndFunc

; ----------------------------------------------------------------------------
;  Volume (musique / SFX, paliers 0 / 50 / 100)
; ----------------------------------------------------------------------------
; Applique un volume (pourcentage 0-100) a un alias MCI ouvert. MCI attend une
; echelle 0-1000. Le reglage est persistant sur le device tant qu'il reste
; ouvert : inutile de le reappliquer a chaque relecture d'une meme piste.
; Pousse le volume sur un alias MCI, en sautant l'appel quand le palier est deja
; celui applique (issue #986). Le cache n'est renseigne qu'en cas de succes : un
; "setaudio" refuse sera donc retente a la lecture suivante.
Func _Sound_ApplyMciVolume($sAlias, $iPercent)
    _Sound_ApplyMciVolumeExact($sAlias, _Sound_NormalizeVolume($iPercent))
EndFunc

; Meme chose SANS ramener au palier : un son dose (« play(0.3) ») ou une musique
; attenuee (x 0.2) tomberaient sinon sur 0 ou 50 % (issue #1132). Echelle MCI
; 0..1000, soit un dixieme de pourcent.
Func _Sound_ApplyMciVolumeExact($sAlias, $fPercent)
    If $sAlias = "" Then Return
    Local $iVolume = Round(Number($fPercent) * 10)
    If $iVolume < 0 Then $iVolume = 0
    If $iVolume > 1000 Then $iVolume = 1000
    If MapExists($g_mSoundAliasVolumes, $sAlias) And $g_mSoundAliasVolumes[$sAlias] = $iVolume Then Return

    _Sound_Mci("setaudio " & $sAlias & " volume to " & $iVolume)
    If @error Then Return
    $g_mSoundAliasVolumes[$sAlias] = $iVolume
EndFunc

; Ramene une valeur quelconque au palier valide le plus proche (0 / 50 / 100).
Func _Sound_NormalizeVolume($iValue)
    Local $i = Int(Number($iValue))
    If $i <= 25 Then Return 0
    If $i <= 75 Then Return 50
    Return 100
EndFunc

; Palier suivant dans le cycle 0 -> 50 -> 100 -> 0.
Func _Sound_NextVolumeStep($iPercent)
    Switch _Sound_NormalizeVolume($iPercent)
        Case 0
            Return 50
        Case 50
            Return 100
        Case Else
            Return 0
    EndSwitch
EndFunc

Func Sound_GetMusicVolume()
    Return $g_iSoundMusicVolume
EndFunc

Func Sound_GetSfxVolume()
    Return $g_iSoundSfxVolume
EndFunc

; Index d'icone (0 = muet, 1 = 50 %, 2 = 100 %) pour un pourcentage de volume.
Func Sound_GetVolumeIconIndex($iPercent)
    Switch _Sound_NormalizeVolume($iPercent)
        Case 0
            Return 0
        Case 50
            Return 1
        Case Else
            Return 2
    EndSwitch
EndFunc

; Regle le volume de la musique : applique a la piste en cours et persiste.
Func Sound_SetMusicVolume($iPercent)
    $g_iSoundMusicVolume = _Sound_NormalizeVolume($iPercent)
    _Sound_ApplyMusicVolume()
    Save_SetSetting($SOUND_SETTING_MUSIC_VOLUME, $g_iSoundMusicVolume)
EndFunc

; Regle le volume des SFX : applique a tous les effets deja ouverts (les futurs
; le prennent au prochain play) et persiste.
Func Sound_SetSfxVolume($iPercent)
    $g_iSoundSfxVolume = _Sound_NormalizeVolume($iPercent)
    _Sound_ApplySfxVoicesVolume($g_iSoundSfxVolume)
    Save_SetSetting($SOUND_SETTING_SFX_VOLUME, $g_iSoundSfxVolume)
EndFunc

; Regle toutes les voix de SFX ouvertes, sans toucher au reglage du joueur.
; Les deux chemins peuvent porter des voix (repli MCI par fichier) : regler les
; deux. Le balayage MCI ne fait rien si aucun alias n'a jamais ete ouvert.
Func _Sound_ApplySfxVoicesVolume($iPercent)
    If _Sound_UseDirectSound() Then DSfx_SetAllVoicesVolume($iPercent)
    For $i = 0 To UBound($g_aSoundSfxAliases) - 1
        _Sound_ApplyMciVolumeExact($g_aSoundSfxAliases[$i], _Sound_NormalizeVolume($iPercent) * $g_aSoundSfxGains[$i])
    Next
EndFunc

; Silence pendant une fenetre modale (signalement de bug, issue #1096) : la
; boucle du jeu y est bloquee, Sound_Update ne relancerait plus la musique en
; fin de piste et les SFX en boucle (roulette, ecriture au tableau) tourneraient
; seuls. Musique en pause, voix de SFX a volume nul (pas compris).
Func Sound_SuspendForModal()
    If Not $g_bSoundInitialized Then Return
    Sound_PauseMusic()
    _Sound_ApplySfxVoicesVolume(0)
EndFunc

; Fin de la fenetre modale : volume des SFX retabli et musique reprise, sauf si
; un ecran la tenait deja en pause (une retenue, elle, l'a arretee : la reprise
; ne fait alors rien).
Func Sound_ResumeAfterModal()
    If Not $g_bSoundInitialized Then Return
    _Sound_ApplySfxVoicesVolume($g_iSoundSfxVolume)
    If Not $g_bSoundSceneBlocked Then Sound_ResumeMusic()
EndFunc

Func Sound_CycleMusicVolume()
    Sound_SetMusicVolume(_Sound_NextVolumeStep($g_iSoundMusicVolume))
EndFunc

Func Sound_CycleSfxVolume()
    Sound_SetSfxVolume(_Sound_NextVolumeStep($g_iSoundSfxVolume))
EndFunc

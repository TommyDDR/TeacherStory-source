#include-once
#include "SceneTypes.au3"

; ============================================================================
;  SoundSystem.au3
;  Gestion audio du jeu, decoupee en deux parties :
;    - MUSIQUE : une seule piste d'ambiance a la fois, jouee en boucle, propre
;      a chaque scene (home / salle des profs / ecole).
;    - SFX     : effets ponctuels, plusieurs pouvant etre joues simultanement.
;
;  Implementation : MCI brut (mciSendStringW de winmm.dll, API Windows c-ur,
;  aucune DLL tierce). Chaque son ouvert recoit un alias MCI unique => le
;  mixage simultane est natif. On evite l'UDF standard Sound.au3 : son
;  _SoundOpen cree un objet shell.application et parse les tags MP3 juste pour
;  calculer une duree dont on n'a pas besoin (la boucle se fait en sondant le
;  statut, pas la position) -> travail gaspille a chaque ouverture.
;
;  Performance :
;    - les pistes de musique sont pre-ouvertes une fois a l'init : un changement
;      de scene ne fait que stop + seek + play, sans I/O bloquante en jeu.
;    - les SFX sont ouverts a la premiere lecture puis memorises (cache alias).
;    - Sound_Update() ne fait qu'une requete "status mode" (un DllCall trivial)
;      et seulement tant qu'une musique est censee tourner.
; ============================================================================

Global $g_bSoundInitialized = False

; --- Musique -----------------------------------------------------------------
; Alias MCI pre-ouvert pour chaque type de scene (indexe par $SCENE_TYPE_*).
Global $g_aSoundMusicAlias[3] = ["", "", ""]
Global $g_iSoundMusicSceneType = -1     ; type de scene dont la musique tourne
Global $g_sSoundMusicAlias = ""         ; alias de la piste en cours ("" = aucune)
Global $g_hSoundMusicPlayTimer = 0      ; anti-rebond du detecteur de fin de boucle

; --- SFX ---------------------------------------------------------------------
; Cache chemin -> alias, pour ne payer l'ouverture qu'une fois par effet.
Global $g_aSoundSfxPaths[0]
Global $g_aSoundSfxAliases[0]
Global $g_iSoundSfxCounter = 0

; Garde anti-rebond : on ignore un "stopped" dans les premieres ms qui suivent
; un play, le temps que MCI bascule reellement le mode sur "playing".
Global Const $SOUND_LOOP_GUARD_MS = 300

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
Func _Sound_OpenAlias($sFullPath, $sAlias)
    If Not FileExists($sFullPath) Then Return False
    _Sound_Mci('open "' & $sFullPath & '" alias ' & $sAlias)
    If @error Then Return False
    Return True
EndFunc

; ----------------------------------------------------------------------------
;  Cycle de vie
; ----------------------------------------------------------------------------
Func Sound_Init()
    If $g_bSoundInitialized Then Return
    $g_bSoundInitialized = True

    ; Pre-ouverture des musiques d'ambiance (indexees par type de scene).
    _Sound_PreloadMusic($SCENE_TYPE_STAFF_ROOM, "assets/sounds/music/StaffroomV0.4.mp3", "ts_music_staff")
    _Sound_PreloadMusic($SCENE_TYPE_HOME, "assets/sounds/music/apartmentV0.4.mp3", "ts_music_home")
    _Sound_PreloadMusic($SCENE_TYPE_SCHOOL, "assets/sounds/music/ClassroomV0.4.mp3", "ts_music_school")
EndFunc

Func _Sound_PreloadMusic($iSceneType, $sRelPath, $sAlias)
    If _Sound_OpenAlias(Game_ProjectPath($sRelPath), $sAlias) Then
        $g_aSoundMusicAlias[$iSceneType] = $sAlias
    EndIf
EndFunc

Func Sound_Shutdown()
    If Not $g_bSoundInitialized Then Return
    Sound_StopMusic()
    For $i = 0 To UBound($g_aSoundMusicAlias) - 1
        If $g_aSoundMusicAlias[$i] <> "" Then _Sound_Mci("close " & $g_aSoundMusicAlias[$i])
    Next
    For $i = 0 To UBound($g_aSoundSfxAliases) - 1
        If $g_aSoundSfxAliases[$i] <> "" Then _Sound_Mci("close " & $g_aSoundSfxAliases[$i])
    Next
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
    _Sound_Mci("seek " & $sAlias & " to start")
    _Sound_Mci("play " & $sAlias)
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
    If $g_sSoundMusicAlias = "" Then Return
    _Sound_Mci("pause " & $g_sSoundMusicAlias)
EndFunc

; Reprend la musique d'ambiance mise en pause, depuis la position courante.
; No-op si aucune musique n'est selectionnee.
Func Sound_ResumeMusic()
    If Not $g_bSoundInitialized Then Return
    If $g_sSoundMusicAlias = "" Then Return
    _Sound_Mci("resume " & $g_sSoundMusicAlias)
    ; Rearme l'anti-rebond pour eviter que Sound_Update ne croie a une fin de
    ; boucle dans les ms qui suivent la reprise.
    $g_hSoundMusicPlayTimer = TimerInit()
EndFunc

; Boucle de la musique : a appeler chaque frame. MCI ne boucle pas le mp3
; nativement, donc on relance la piste des qu'elle s'arrete.
Func Sound_Update()
    If $g_sSoundMusicAlias = "" Then Return
    If TimerDiff($g_hSoundMusicPlayTimer) < $SOUND_LOOP_GUARD_MS Then Return

    Local $sMode = _Sound_Mci("status " & $g_sSoundMusicAlias & " mode", True)
    If @error Then Return
    If StringStripWS($sMode, 3) = "stopped" Then
        _Sound_Mci("seek " & $g_sSoundMusicAlias & " to start")
        _Sound_Mci("play " & $g_sSoundMusicAlias)
        $g_hSoundMusicPlayTimer = TimerInit()
    EndIf
EndFunc

; Synchronise la musique d'ambiance avec la scene active. A appeler chaque
; frame ; ne declenche un changement qu'au changement reel de scene.
Func Sound_UpdateSceneMusic()
    If Not $g_bSoundInitialized Then Return
    Local $iSceneType = $g_tScene[$SCENE_ACTIVE_TYPE]
    If $iSceneType = $g_iSoundMusicSceneType Then Return
    Sound_PlayMusic($iSceneType)
EndFunc

; ----------------------------------------------------------------------------
;  SFX
; ----------------------------------------------------------------------------
; Joue un effet (chemin relatif au projet). Plusieurs SFX differents peuvent
; sonner en meme temps (alias distincts). Rejouer le meme SFX le relance
; depuis le debut. L'alias est ouvert a la premiere demande puis memorise.
Func Sound_PlaySfx($sRelPath)
    If Not $g_bSoundInitialized Then Return
    Local $sAlias = _Sound_GetSfxAlias($sRelPath)
    If $sAlias = "" Then Return
    _Sound_Mci("seek " & $sAlias & " to start")
    _Sound_Mci("play " & $sAlias)
EndFunc

Func _Sound_GetSfxAlias($sRelPath)
    For $i = 0 To UBound($g_aSoundSfxPaths) - 1
        If $g_aSoundSfxPaths[$i] = $sRelPath Then Return $g_aSoundSfxAliases[$i]
    Next

    Local $sAlias = "ts_sfx_" & $g_iSoundSfxCounter
    $g_iSoundSfxCounter += 1
    If Not _Sound_OpenAlias(Game_ProjectPath($sRelPath), $sAlias) Then Return ""

    Local $iN = UBound($g_aSoundSfxPaths)
    ReDim $g_aSoundSfxPaths[$iN + 1]
    ReDim $g_aSoundSfxAliases[$iN + 1]
    $g_aSoundSfxPaths[$iN] = $sRelPath
    $g_aSoundSfxAliases[$iN] = $sAlias
    Return $sAlias
EndFunc

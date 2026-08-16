#include-once

; ============================================================================
;  SfxDirectSound.au3 -- lecture des SFX par DirectSound (issue #988)
; ----------------------------------------------------------------------------
;  Pourquoi cette API et pas une autre
;  -----------------------------------
;  Les SFX passaient par MCI sur un device "mpegvideo" (DirectShow), impose
;  parce que le device "waveaudio" par defaut ignore "setaudio volume" (#323).
;  Dans une boucle de jeu MONO-THREAD, chaque mciSendStringW gele la frame, et
;  un "play from 0" sur un graphe DirectShow coute a lui seul ~24 ms sur une
;  machine RAPIDE (mesure). La boucle de pas se relancant une fois par pas,
;  cela donnait le micro-freeze par pas rapporte sur PC lent (#986).
;
;  Deux autres pistes ont ete essayees et ECARTEES, la mesure a l'appui :
;
;    - waveOut (winmm bas niveau). La lecture est bien asynchrone et le buffer
;      tient en RAM, mais waveOutSetVolume n'est PAS par flux : regler le volume
;      d'un handle deplace le volume de TOUS les handles ET du peripherique,
;      c'est-a-dire la session audio du processus -- donc aussi la musique MCI.
;      Verifie : SetVolume sur un handle A fait remonter la meme valeur sur un
;      handle B et sur le peripherique. Le volume musique ne serait plus
;      dissociable du volume SFX.
;    - waveOut + attenuation LOGICIELLE des echantillons. AutoIt plafonne a
;      ~900 echantillons/ms : 3 ms pour un pas, mais 421 ms pour le jingle et
;      952 ms pour la sonnerie. Un gel pire que le bug corrige.
;
;  DirectSound a exactement ce qu'il faut :
;    - le volume est PAR BUFFER (IDirectSoundBuffer::SetVolume), donc totalement
;      independant de la musique MCI et des autres effets ;
;    - le buffer vit en RAM, rempli une seule fois : le rejeu ne relit jamais le
;      media, ce qui etait le cout de la cle USB ;
;    - Play() est asynchrone et ne reconstruit aucun graphe ;
;    - la boucle est native (DSBPLAY_LOOPING) : plus rien a relancer par frame ;
;    - la polyphonie se fait par DuplicateSoundBuffer, qui PARTAGE la memoire du
;      son : une voix de plus ne recopie pas l'echantillon ;
;    - le volume s'exprime en centiemes de decibel sur -10000..0, soit une
;      granularite tres fine, prete pour un reglage continu.
;
;  Ce module ne connait que des chemins absolus et un handle de fenetre : il ne
;  touche a aucun etat du jeu. Le parseur d'entete et la conversion de volume
;  sont des fonctions pures, testees dans tests\test_wav_header.au3.
;
;  Repli
;  -----
;  Si DirectSound n'est pas disponible, DSfx_IsReady() reste False et
;  SoundSystem.au3 garde son chemin MCI historique : le jeu se comporte alors
;  exactement comme avant.
; ============================================================================

; --- Interfaces COM ---------------------------------------------------------
Global Const $DSFX_IID_DIRECTSOUND8 = "{C50A7E93-F395-4834-9EF6-7FA99DE50966}"
Global Const $DSFX_IID_SOUNDBUFFER8 = "{6825a449-7524-4d82-920f-50e36ab3ab1e}"

; Vtables, dans l'ordre impose par l'interface : une methode oubliee ou deplacee
; ferait appeler la mauvaise adresse.
Global Const $DSFX_METHODS_DIRECTSOUND = _
        "CreateSoundBuffer hresult(ptr;ptr*;ptr);" & _
        "GetCaps hresult(ptr);" & _
        "DuplicateSoundBuffer hresult(ptr;ptr*);" & _
        "SetCooperativeLevel hresult(hwnd;dword);" & _
        "Compact hresult();" & _
        "GetSpeakerConfig hresult(dword*);" & _
        "SetSpeakerConfig hresult(dword);" & _
        "Initialize hresult(ptr);" & _
        "VerifyCertification hresult(dword*)"

Global Const $DSFX_METHODS_SOUNDBUFFER = _
        "GetCaps hresult(ptr);" & _
        "GetCurrentPosition hresult(dword*;dword*);" & _
        "GetFormat hresult(ptr;dword;dword*);" & _
        "GetVolume hresult(long*);" & _
        "GetPan hresult(long*);" & _
        "GetFrequency hresult(dword*);" & _
        "GetStatus hresult(dword*);" & _
        "Initialize hresult(ptr;ptr);" & _
        "Lock hresult(dword;dword;ptr*;dword*;ptr*;dword*;dword);" & _
        "Play hresult(dword;dword;dword);" & _
        "SetCurrentPosition hresult(dword);" & _
        "SetFormat hresult(ptr);" & _
        "SetVolume hresult(long);" & _
        "SetPan hresult(long);" & _
        "SetFrequency hresult(dword);" & _
        "Stop hresult();" & _
        "Unlock hresult(ptr;dword;ptr;dword);" & _
        "Restore hresult()"

; --- Constantes DirectSound -------------------------------------------------
Global Const $DSFX_SCL_PRIORITY = 2          ; DSSCL_PRIORITY
Global Const $DSFX_BCAPS_CTRLVOLUME = 0x00000080
Global Const $DSFX_BCAPS_GLOBALFOCUS = 0x00008000 ; le son continue fenetre inactive
Global Const $DSFX_BCAPS_GETPOSITION2 = 0x00010000
Global Const $DSFX_STATUS_PLAYING = 0x00000001
Global Const $DSFX_PLAY_LOOPING = 0x00000001
Global Const $DSFX_VOLUME_MIN = -10000       ; DSBVOLUME_MIN (silence)
Global Const $DSFX_VOLUME_MAX = 0            ; DSBVOLUME_MAX (niveau du fichier)

; WAVEFORMATEX. Alignement naturel (celui du C) : ne pas forcer "align", les
; offsets seraient faux en 64 bits.
Global Const $DSFX_WAVEFORMAT_STRUCT = "ushort wFormatTag;ushort nChannels;dword nSamplesPerSec;" & _
        "dword nAvgBytesPerSec;ushort nBlockAlign;ushort wBitsPerSample;ushort cbSize"

; Plafond de buffers (voix) crees simultanement, toutes lectures confondues.
; Une voix = un buffer DirectSound ; les duplicatas PARTAGENT l'echantillon,
; le cout d'une voix de plus est donc marginal. Au-dela du plafond, la lecture
; la plus ancienne est recyclee (elle est coupee), meme regle de degradation
; que le pool de voix MCI qu'il remplace.
Global Const $DSFX_MAX_TOTAL_VOICES = 16

; --- Etat -------------------------------------------------------------------
Global $g_oDSfxDevice = 0          ; IDirectSound8
Global $g_bDSfxReady = False

Global $g_aDSfxPaths[0]            ; chemin absolu du fichier
Global $g_aDSfxMasterObjs[0]       ; buffer maitre (celui qui porte l'echantillon)
Global $g_aDSfxMasterPtrs[0]       ; son pointeur brut, requis par DuplicateSoundBuffer

Global $g_aDSfxVoiceObjs[0]        ; buffer de la voix (maitre ou duplicata)
Global $g_aDSfxVoiceSoundIdx[0]    ; index du son porte par la voix
Global $g_aDSfxVoicePaths[0]       ; chemin du son porte (suivi cote appelant)
Global $g_aDSfxVoiceStartTimers[0] ; TimerInit du dernier Play (recyclage)
Global $g_aDSfxVoiceVolumes[0]     ; dernier volume REELLEMENT pousse (1 = aucun)

; ----------------------------------------------------------------------------
;  Cycle de vie
; ----------------------------------------------------------------------------
; $hWnd : fenetre du jeu. DirectSound exige un niveau de cooperation, donc une
; fenetre, avant toute creation de buffer.
Func DSfx_Init($hWnd)
    If $g_bDSfxReady Then Return True

    Local $aRet = DllCall("dsound.dll", "long", "DirectSoundCreate8", "ptr", 0, "ptr*", 0, "ptr", 0)
    If @error Or $aRet[0] <> 0 Or $aRet[2] = 0 Then Return False

    $g_oDSfxDevice = ObjCreateInterface($aRet[2], $DSFX_IID_DIRECTSOUND8, $DSFX_METHODS_DIRECTSOUND)
    If Not IsObj($g_oDSfxDevice) Then Return False

    If $g_oDSfxDevice.SetCooperativeLevel($hWnd, $DSFX_SCL_PRIORITY) <> 0 Then
        $g_oDSfxDevice = 0
        Return False
    EndIf

    $g_bDSfxReady = True
    Return True
EndFunc

Func DSfx_IsReady()
    Return $g_bDSfxReady
EndFunc

; Coupe definitivement le chemin DirectSound et libere ce qui a ete cree.
; Appelee des qu'une operation essentielle echoue : mieux vaut le son d'avant
; (MCI) que pas de son du tout.
Func _DSfx_Disable()
    If Not $g_bDSfxReady Then Return
    DSfx_Shutdown()
EndFunc

; Libere tout. L'ordre est impose par le comptage de references COM : arreter la
; lecture, relacher les voix (dont les duplicatas), puis les maitres, puis le
; peripherique. Relacher le peripherique avant ses buffers plante a la sortie.
Func DSfx_Shutdown()
    For $i = 0 To UBound($g_aDSfxVoiceObjs) - 1
        If IsObj($g_aDSfxVoiceObjs[$i]) Then
            $g_aDSfxVoiceObjs[$i].Stop()
            $g_aDSfxVoiceObjs[$i] = 0
        EndIf
    Next
    ReDim $g_aDSfxVoiceObjs[0]
    ReDim $g_aDSfxVoiceSoundIdx[0]
    ReDim $g_aDSfxVoicePaths[0]
    ReDim $g_aDSfxVoiceStartTimers[0]
    ReDim $g_aDSfxVoiceVolumes[0]

    For $i = 0 To UBound($g_aDSfxMasterObjs) - 1
        If IsObj($g_aDSfxMasterObjs[$i]) Then $g_aDSfxMasterObjs[$i] = 0
    Next
    ReDim $g_aDSfxMasterObjs[0]
    ReDim $g_aDSfxMasterPtrs[0]
    ReDim $g_aDSfxPaths[0]

    $g_oDSfxDevice = 0
    $g_bDSfxReady = False
EndFunc

; ----------------------------------------------------------------------------
;  Conversion de volume
; ----------------------------------------------------------------------------
; Pourcentage (0-100) -> attenuation DirectSound, en CENTIEMES DE DECIBEL sur
; -10000..0. L'echelle est logarithmique parce que c'est celle de l'oreille :
; -602 (50 %) est bien la moitie de l'amplitude, soit 20*log10(0,5).
; Accepte n'importe quelle valeur intermediaire : rien ici ne suppose les trois
; paliers actuels (0 / 50 / 100).
Func DSfx_VolumeToDecibels($iPercent)
    Local $fPercent = Number($iPercent)
    If $fPercent <= 0 Then Return $DSFX_VOLUME_MIN
    If $fPercent >= 100 Then Return $DSFX_VOLUME_MAX

    Local $iDb = Int(2000 * Log($fPercent / 100) / Log(10))
    If $iDb < $DSFX_VOLUME_MIN Then $iDb = $DSFX_VOLUME_MIN
    Return $iDb
EndFunc

; ----------------------------------------------------------------------------
;  Lecture d'un fichier .wav
; ----------------------------------------------------------------------------
; Charge $sFullPath en memoire et en extrait le format et le bloc "data".
; Renvoie True en cas de succes ; les ByRef ne sont significatifs que dans ce
; cas. Fonction PURE vis-a-vis du peripherique : aucun appel DirectSound, ce qui
; la rend testable hors du jeu.
Func DSfx_LoadWavFile($sFullPath, ByRef $tFile, ByRef $iDataOffset, ByRef $iDataSize, _
        ByRef $iChannels, ByRef $iSampleRate, ByRef $iBitsPerSample, ByRef $iFormatTag)
    $tFile = 0
    $iDataOffset = 0
    $iDataSize = 0
    $iChannels = 0
    $iSampleRate = 0
    $iBitsPerSample = 0
    $iFormatTag = 0

    If Not FileExists($sFullPath) Then Return False

    ; 16 = $FO_BINARY : FileRead rend alors un Binary, pas du texte decode.
    Local $hFile = FileOpen($sFullPath, 16)
    If $hFile = -1 Then Return False
    Local $bContent = FileRead($hFile)
    FileClose($hFile)

    Local $iFileSize = BinaryLen($bContent)
    ; 12 = entete RIFF minimal ("RIFF" + taille + "WAVE") ; en dessous, rien a lire.
    If $iFileSize < 12 Then Return False

    $tFile = DllStructCreate("byte[" & $iFileSize & "]")
    If @error Then
        $tFile = 0
        Return False
    EndIf
    DllStructSetData($tFile, 1, $bContent)

    Local $pBase = DllStructGetPtr($tFile)
    Local $tRiff = DllStructCreate("char riff[4];dword size;char wave[4]", $pBase)
    If DllStructGetData($tRiff, "riff") <> "RIFF" Or DllStructGetData($tRiff, "wave") <> "WAVE" Then
        $tFile = 0
        Return False
    EndIf

    ; Parcours des chunks. Un chunk est "<id sur 4 octets><taille sur 4><donnees>",
    ; et sa taille est arrondie au mot superieur pour le chunk SUIVANT (padding
    ; qui n'est pas compte dans la taille annoncee).
    Local $iPos = 12
    Local $bHasFormat = False
    While $iPos + 8 <= $iFileSize
        Local $tChunk = DllStructCreate("char id[4];dword size", $pBase + $iPos)
        Local $sId = DllStructGetData($tChunk, "id")
        Local $iChunkSize = DllStructGetData($tChunk, "size")
        Local $iBodyPos = $iPos + 8

        If $sId = "fmt " And $iChunkSize >= 16 And $iBodyPos + 16 <= $iFileSize Then
            Local $tFormat = DllStructCreate($DSFX_WAVEFORMAT_STRUCT, $pBase + $iBodyPos)
            $iFormatTag = DllStructGetData($tFormat, "wFormatTag")
            $iChannels = DllStructGetData($tFormat, "nChannels")
            $iSampleRate = DllStructGetData($tFormat, "nSamplesPerSec")
            $iBitsPerSample = DllStructGetData($tFormat, "wBitsPerSample")
            $bHasFormat = True
        ElseIf $sId = "data" Then
            $iDataOffset = $iBodyPos
            $iDataSize = $iChunkSize
            ; Un fichier tronque annonce plus qu'il ne contient : on borne pour ne
            ; jamais remplir le buffer au-dela de ce qu'on a lu.
            If $iDataOffset + $iDataSize > $iFileSize Then
                $iDataSize = $iFileSize - $iDataOffset
            EndIf
        EndIf

        $iPos = $iBodyPos + $iChunkSize + Mod($iChunkSize, 2)
    WEnd

    If Not $bHasFormat Or $iDataSize <= 0 Then
        $tFile = 0
        Return False
    EndIf
    Return True
EndFunc

; ----------------------------------------------------------------------------
;  Sons (buffer maitre)
; ----------------------------------------------------------------------------
; Index du son de $sFullPath, en le chargeant a la premiere demande. -1 si le
; fichier est absent, illisible, ou si DirectSound refuse le buffer.
; Le chargement reste PARESSEUX : la RAM est bornee par ce qui est joue.
Func _DSfx_GetSoundIndex($sFullPath)
    For $i = 0 To UBound($g_aDSfxPaths) - 1
        If $g_aDSfxPaths[$i] = $sFullPath Then Return $i
    Next

    Local $tFile, $iDataOffset, $iDataSize, $iChannels, $iSampleRate, $iBits, $iFormatTag
    If Not DSfx_LoadWavFile($sFullPath, $tFile, $iDataOffset, $iDataSize, _
            $iChannels, $iSampleRate, $iBits, $iFormatTag) Then
        Return -1
    EndIf

    Local $tFormat = DllStructCreate($DSFX_WAVEFORMAT_STRUCT)
    DllStructSetData($tFormat, "wFormatTag", $iFormatTag)
    DllStructSetData($tFormat, "nChannels", $iChannels)
    DllStructSetData($tFormat, "nSamplesPerSec", $iSampleRate)
    DllStructSetData($tFormat, "nAvgBytesPerSec", Int($iSampleRate * $iChannels * $iBits / 8))
    DllStructSetData($tFormat, "nBlockAlign", Int($iChannels * $iBits / 8))
    DllStructSetData($tFormat, "wBitsPerSample", $iBits)
    DllStructSetData($tFormat, "cbSize", 0)

    ; DSBUFFERDESC. dwSize doit valoir la taille reelle de la structure : elle
    ; differe entre 32 et 64 bits a cause du pointeur, d'ou DllStructGetSize.
    Local $tDesc = DllStructCreate("dword size;dword flags;dword bytes;dword reserved;ptr fmt;byte guid[16]")
    DllStructSetData($tDesc, "size", DllStructGetSize($tDesc))
    DllStructSetData($tDesc, "flags", BitOR($DSFX_BCAPS_CTRLVOLUME, $DSFX_BCAPS_GLOBALFOCUS, $DSFX_BCAPS_GETPOSITION2))
    DllStructSetData($tDesc, "bytes", $iDataSize)
    DllStructSetData($tDesc, "fmt", DllStructGetPtr($tFormat))

    Local $pBuffer = 0
    If $g_oDSfxDevice.CreateSoundBuffer(DllStructGetPtr($tDesc), $pBuffer, 0) <> 0 Or $pBuffer = 0 Then
        Return -1
    EndIf

    Local $oBuffer = ObjCreateInterface($pBuffer, $DSFX_IID_SOUNDBUFFER8, $DSFX_METHODS_SOUNDBUFFER)
    If Not IsObj($oBuffer) Then Return -1
    If Not _DSfx_FillBuffer($oBuffer, $tFile, $iDataOffset, $iDataSize) Then Return -1

    Local $iN = UBound($g_aDSfxPaths)
    ReDim $g_aDSfxPaths[$iN + 1]
    ReDim $g_aDSfxMasterObjs[$iN + 1]
    ReDim $g_aDSfxMasterPtrs[$iN + 1]
    $g_aDSfxPaths[$iN] = $sFullPath
    $g_aDSfxMasterObjs[$iN] = $oBuffer
    $g_aDSfxMasterPtrs[$iN] = $pBuffer
    Return $iN
EndFunc

; Recopie l'echantillon dans le buffer DirectSound. Lock peut rendre la zone en
; DEUX morceaux (le buffer est circulaire) : il faut ecrire les deux, sinon la
; fin du son est du silence ou du bruit.
Func _DSfx_FillBuffer($oBuffer, $tFile, $iDataOffset, $iDataSize)
    Local $pAudio1 = 0, $iLen1 = 0, $pAudio2 = 0, $iLen2 = 0
    If $oBuffer.Lock(0, $iDataSize, $pAudio1, $iLen1, $pAudio2, $iLen2, 0) <> 0 Then Return False

    Local $pSource = DllStructGetPtr($tFile) + $iDataOffset
    If $iLen1 > 0 Then _DSfx_CopyMemory($pAudio1, $pSource, $iLen1)
    If $iLen2 > 0 Then _DSfx_CopyMemory($pAudio2, $pSource + $iLen1, $iLen2)

    Return ($oBuffer.Unlock($pAudio1, $iLen1, $pAudio2, $iLen2) = 0)
EndFunc

; Recopie brute. RtlMoveMemory plutot qu'une boucle AutoIt : la recopie est un
; memcpy, elle ne doit pas dependre de la taille de l'echantillon.
Func _DSfx_CopyMemory($pDest, $pSource, $iLength)
    DllCall("kernel32.dll", "none", "RtlMoveMemory", "ptr", $pDest, "ptr", $pSource, "ulong_ptr", $iLength)
EndFunc

; Pre-charge un fichier sans le jouer. True si le buffer est pret.
Func DSfx_Preload($sFullPath)
    If Not $g_bDSfxReady Then Return False
    Return (_DSfx_GetSoundIndex($sFullPath) >= 0)
EndFunc

; ----------------------------------------------------------------------------
;  Voix
; ----------------------------------------------------------------------------
; Une voix est LIBRE quand son buffer n'est plus en lecture. GetStatus est un
; appel COM direct, sans transition de graphe : c'est ce qui remplace le
; "status <alias> mode" MCI, mesure a 0,04 ms mais qui obligeait surtout a une
; garde anti-rebond de 300 ms cote boucles.
Func _DSfx_IsVoiceFree($iVoice)
    If Not IsObj($g_aDSfxVoiceObjs[$iVoice]) Then Return True
    Local $iStatus = 0
    If $g_aDSfxVoiceObjs[$iVoice].GetStatus($iStatus) <> 0 Then Return True
    Return (BitAND($iStatus, $DSFX_STATUS_PLAYING) = 0)
EndFunc

; Nombre de voix qui jouent actuellement ce son.
Func _DSfx_CountPlaying($iSoundIndex)
    Local $iCount = 0
    For $i = 0 To UBound($g_aDSfxVoiceObjs) - 1
        If $g_aDSfxVoiceSoundIdx[$i] <> $iSoundIndex Then ContinueLoop
        If Not _DSfx_IsVoiceFree($i) Then $iCount += 1
    Next
    Return $iCount
EndFunc

; Cree une voix pour un son : duplicata du buffer maitre, qui PARTAGE
; l'echantillon (position de lecture et volume, eux, sont propres au duplicata).
Func _DSfx_OpenVoice($iSoundIndex, $sFullPath)
    Local $pDuplicate = 0
    If $g_oDSfxDevice.DuplicateSoundBuffer($g_aDSfxMasterPtrs[$iSoundIndex], $pDuplicate) <> 0 _
            Or $pDuplicate = 0 Then
        Return -1
    EndIf

    Local $oDuplicate = ObjCreateInterface($pDuplicate, $DSFX_IID_SOUNDBUFFER8, $DSFX_METHODS_SOUNDBUFFER)
    If Not IsObj($oDuplicate) Then Return -1

    Local $iN = UBound($g_aDSfxVoiceObjs)
    ReDim $g_aDSfxVoiceObjs[$iN + 1]
    ReDim $g_aDSfxVoiceSoundIdx[$iN + 1]
    ReDim $g_aDSfxVoicePaths[$iN + 1]
    ReDim $g_aDSfxVoiceStartTimers[$iN + 1]
    ReDim $g_aDSfxVoiceVolumes[$iN + 1]

    $g_aDSfxVoiceObjs[$iN] = $oDuplicate
    $g_aDSfxVoiceSoundIdx[$iN] = $iSoundIndex
    $g_aDSfxVoicePaths[$iN] = $sFullPath
    $g_aDSfxVoiceStartTimers[$iN] = 0
    $g_aDSfxVoiceVolumes[$iN] = 1 ; hors plage -10000..0 : force le premier reglage
    Return $iN
EndFunc

; Choisit la voix qui va jouer ce son. Dans l'ordre : une voix libre de ce son,
; sinon une voix neuve tant que les deux plafonds le permettent, sinon la
; lecture la plus ancienne (seule branche qui coupe un son).
Func _DSfx_AcquireVoice($iSoundIndex, $sFullPath, $iMaxVoicesForSound)
    Local $iFree = -1, $iOldest = -1, $iOldestSame = -1
    Local $fOldest = -1, $fOldestSame = -1
    Local $iPlayingSame = 0

    For $i = 0 To UBound($g_aDSfxVoiceObjs) - 1
        Local $bSameSound = ($g_aDSfxVoiceSoundIdx[$i] = $iSoundIndex)
        If _DSfx_IsVoiceFree($i) Then
            If $bSameSound And $iFree < 0 Then $iFree = $i
            ContinueLoop
        EndIf

        Local $fElapsed = TimerDiff($g_aDSfxVoiceStartTimers[$i])
        If $fElapsed > $fOldest Then
            $fOldest = $fElapsed
            $iOldest = $i
        EndIf
        If $bSameSound Then
            $iPlayingSame += 1
            If $fElapsed > $fOldestSame Then
                $fOldestSame = $fElapsed
                $iOldestSame = $i
            EndIf
        EndIf
    Next

    ; Polyphonie de CE son saturee : on recycle sa propre lecture la plus
    ; ancienne plutot que d'occuper tout le pool.
    If $iMaxVoicesForSound > 0 And $iOldestSame >= 0 And $iPlayingSame >= $iMaxVoicesForSound Then
        Return $iOldestSame
    EndIf
    If $iFree >= 0 Then Return $iFree
    If UBound($g_aDSfxVoiceObjs) < $DSFX_MAX_TOTAL_VOICES Then
        Local $iNew = _DSfx_OpenVoice($iSoundIndex, $sFullPath)
        If $iNew >= 0 Then Return $iNew
    EndIf
    Return $iOldest
EndFunc

; ----------------------------------------------------------------------------
;  Lecture
; ----------------------------------------------------------------------------
; Joue $sFullPath. $bLoop demande la boucle NATIVE (DSBPLAY_LOOPING) : le
; peripherique reboucle seul, il n'y a plus rien a relancer ni a sonder.
; $iMaxVoicesForSound borne la polyphonie de ce fichier (0 = pas de borne).
; Renvoie l'index de la voix utilisee, -1 si la lecture n'a pas pu partir.
Func DSfx_Play($sFullPath, $iVolumePercent, $bLoop = False, $iMaxVoicesForSound = 0)
    If Not $g_bDSfxReady Then Return -1

    Local $iSound = _DSfx_GetSoundIndex($sFullPath)
    If $iSound < 0 Then Return -1

    Local $iVoice = _DSfx_AcquireVoice($iSound, $sFullPath, $iMaxVoicesForSound)
    If $iVoice < 0 Then Return -1

    Local $oBuffer = $g_aDSfxVoiceObjs[$iVoice]
    ; Couper avant de repositionner : SetCurrentPosition sur un buffer en lecture
    ; n'est pas fiable, et c'est aussi ce qui coupe proprement une voix recyclee.
    $oBuffer.Stop()
    $oBuffer.SetCurrentPosition(0)
    If Not DSfx_SetVoiceVolume($iVoice, $iVolumePercent) Then Return -1

    If $oBuffer.Play(0, 0, ($bLoop ? $DSFX_PLAY_LOOPING : 0)) <> 0 Then Return -1

    $g_aDSfxVoicePaths[$iVoice] = $sFullPath
    $g_aDSfxVoiceStartTimers[$iVoice] = TimerInit()
    Return $iVoice
EndFunc

; ----------------------------------------------------------------------------
;  Volume
; ----------------------------------------------------------------------------
; Applique un volume a une voix. Le volume ne change qu'au reglage depuis les
; options : le repousser a chaque lecture serait un appel COM de plus par SFX,
; pour rien.
Func DSfx_SetVoiceVolume($iVoice, $iVolumePercent)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceObjs) Then Return False

    Local $iDb = DSfx_VolumeToDecibels($iVolumePercent)
    If $g_aDSfxVoiceVolumes[$iVoice] = $iDb Then Return True
    If $g_aDSfxVoiceObjs[$iVoice].SetVolume($iDb) <> 0 Then Return False

    $g_aDSfxVoiceVolumes[$iVoice] = $iDb
    Return True
EndFunc

; Applique un volume a TOUTES les voix (reglage depuis les options). Les voix en
; cours de lecture changent de niveau immediatement.
Func DSfx_SetAllVoicesVolume($iVolumePercent)
    If Not $g_bDSfxReady Then Return
    For $i = 0 To UBound($g_aDSfxVoiceObjs) - 1
        DSfx_SetVoiceVolume($i, $iVolumePercent)
    Next
EndFunc

; ----------------------------------------------------------------------------
;  Interrogation / arret
; ----------------------------------------------------------------------------
Func DSfx_IsPlaying($sFullPath)
    If Not $g_bDSfxReady Then Return False
    For $i = 0 To UBound($g_aDSfxVoiceObjs) - 1
        If $g_aDSfxVoicePaths[$i] <> $sFullPath Then ContinueLoop
        If Not _DSfx_IsVoiceFree($i) Then Return True
    Next
    Return False
EndFunc

; Arrete TOUTES les voix qui jouent ce fichier (no-op si aucune).
Func DSfx_Stop($sFullPath)
    If Not $g_bDSfxReady Then Return
    For $i = 0 To UBound($g_aDSfxVoiceObjs) - 1
        If $g_aDSfxVoicePaths[$i] <> $sFullPath Then ContinueLoop
        $g_aDSfxVoiceObjs[$i].Stop()
        $g_aDSfxVoiceObjs[$i].SetCurrentPosition(0)
        $g_aDSfxVoicePaths[$i] = ""
    Next
EndFunc

; Arrete une voix precise, identifiee par l'index rendu par DSfx_Play.
Func DSfx_StopVoice($iVoice)
    If Not $g_bDSfxReady Then Return
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceObjs) Then Return
    $g_aDSfxVoiceObjs[$iVoice].Stop()
    $g_aDSfxVoiceObjs[$iVoice].SetCurrentPosition(0)
    $g_aDSfxVoicePaths[$iVoice] = ""
EndFunc

; True si la voix a fini de jouer (ou n'a jamais joue).
Func DSfx_IsVoiceFinished($iVoice)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceObjs) Then Return True
    Return _DSfx_IsVoiceFree($iVoice)
EndFunc

; Chemin du son actuellement porte par une voix ("" si aucun). Sert a verifier
; qu'une voix suivie n'a pas ete recyclee entre-temps par une autre lecture.
Func DSfx_GetVoicePath($iVoice)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoicePaths) Then Return ""
    Return $g_aDSfxVoicePaths[$iVoice]
EndFunc

#include-once
#include "Log.au3"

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
;  touche a aucun etat du jeu. Le parseur d'entete, la conversion de volume et
;  la SELECTION DE VOIX sont des fonctions pures, testees dans
;  tests\test_wav_header.au3 et tests\test_sfx_voices.au3.
;
;  Pool de voix (issue #1002)
;  -------------------------
;  Un buffer DirectSound PORTE son echantillon : jouer le son B sur la voix du
;  son A ferait entendre A. Une voix est donc REBRANCHABLE mais pas
;  interchangeable -- la relier a un autre son veut dire relacher son duplicata
;  et en refaire un depuis le maitre voulu (_DSfx_RebindVoice), ce qui ne recopie
;  aucune donnee puisque DuplicateSoundBuffer partage l'echantillon.
;
;  Sans ce rebranchement, une voix restait liee a vie a un fichier et le pool ne
;  faisait que croitre : passe le plafond, le son suivant JAMAIS JOUE ENCORE
;  n'obtenait plus aucune voix et restait muet pour toute la partie (issue #1002,
;  sonnerie et clavier inaudibles). Le plafond, lui, reste : le pool est balaye
;  avec un GetStatus par voix a CHAQUE lecture, une voix par son distinct ferait
;  donc payer 93 allers-retours COM dans une frame mono-thread -- le gel que ce
;  module devait supprimer. Il borne les voix SIMULTANEES et la longueur de ce
;  balayage, pas le nombre de sons du jeu.
;
;  Repli
;  -----
;  Si DirectSound n'est pas disponible, DSfx_IsReady() reste False et
;  SoundSystem.au3 garde son chemin MCI historique : le jeu se comporte alors
;  exactement comme avant. Le repli joue aussi PAR FICHIER : DSfx_Play rend -1
;  quand un fichier precis est refuse (illisible, format refuse par le
;  peripherique), et l'appelant enchaine sur son chemin MCI -- rien n'ayant ete
;  joue, il n'y a pas de double lecture.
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
Global Const $DSFX_BCAPS_CTRLPAN = 0x00000040    ; panoramique (issue #1132)
Global Const $DSFX_BCAPS_CTRLVOLUME = 0x00000080
Global Const $DSFX_BCAPS_GLOBALFOCUS = 0x00008000 ; le son continue fenetre inactive
Global Const $DSFX_BCAPS_GETPOSITION2 = 0x00010000
Global Const $DSFX_STATUS_PLAYING = 0x00000001
Global Const $DSFX_PLAY_LOOPING = 0x00000001
Global Const $DSFX_VOLUME_MIN = -10000       ; DSBVOLUME_MIN (silence)
Global Const $DSFX_VOLUME_MAX = 0            ; DSBVOLUME_MAX (niveau du fichier)
Global Const $DSFX_PAN_LEFT = -10000         ; DSBPAN_LEFT (canal droit muet)
Global Const $DSFX_PAN_RIGHT = 10000         ; DSBPAN_RIGHT (canal gauche muet)
; Valeur hors plage -10000..10000 : « aucun panoramique pousse », force le
; premier reglage d'une voix neuve ou rebranchee.
Global Const $DSFX_PAN_UNSET = 20000

; WAVEFORMATEX. Alignement naturel (celui du C) : ne pas forcer "align", les
; offsets seraient faux en 64 bits.
Global Const $DSFX_WAVEFORMAT_STRUCT = "ushort wFormatTag;ushort nChannels;dword nSamplesPerSec;" & _
        "dword nAvgBytesPerSec;ushort nBlockAlign;ushort wBitsPerSample;ushort cbSize"

; Plafond de voix (buffers) existant SIMULTANEMENT, toutes lectures confondues.
; Il borne deux choses : combien de sons peuvent sonner en meme temps, et la
; longueur du balayage paye a chaque lecture (un GetStatus par voix). Il ne borne
; PAS le nombre de sons differents que la partie peut entendre : au-dela du
; plafond, une voix est rebranchee au son demande, en preferant une voix qui ne
; joue plus (rien n'est coupe). Cf. la cascade de DSfx_SelectVoice.
Global Const $DSFX_MAX_TOTAL_VOICES = 16

; Decisions rendues par DSfx_SelectVoice. Separer la DECISION de son execution
; est ce qui rend le pool testable : la selection ne touche a aucun COM.
Global Const $DSFX_SEL_NONE = 0     ; aucun slot possible (plafond <= 0 uniquement)
Global Const $DSFX_SEL_PLAY = 1     ; jouer sur $iVoice, deja liee a ce son
Global Const $DSFX_SEL_REBIND = 2   ; relier $iVoice au son demande avant de jouer
Global Const $DSFX_SEL_CREATE = 3   ; ouvrir une voix de plus

; --- Etat -------------------------------------------------------------------
Global $g_oDSfxDevice = 0          ; IDirectSound8
Global $g_bDSfxReady = False

Global $g_aDSfxPaths[0]            ; chemin absolu du fichier
Global $g_aDSfxMasterObjs[0]       ; buffer maitre (celui qui porte l'echantillon)
Global $g_aDSfxMasterPtrs[0]       ; son pointeur brut, requis par DuplicateSoundBuffer
Global $g_aDSfxLengthsMs[0]        ; duree du son en ms (boucle a N repetitions, #1132)
Global $g_aDSfxFailedPaths[0]      ; fichiers refuses, pour ne plus les relire du disque

Global $g_aDSfxVoiceObjs[0]        ; buffer de la voix (maitre ou duplicata)
Global $g_aDSfxVoiceSoundIdx[0]    ; index du son porte par la voix (-1 = slot mort)
Global $g_aDSfxVoicePaths[0]       ; chemin du son porte (suivi cote appelant)
Global $g_aDSfxVoiceStartTimers[0] ; TimerInit du dernier Play (recyclage)
Global $g_aDSfxVoiceVolumes[0]     ; dernier volume REELLEMENT pousse (1 = aucun)
Global $g_aDSfxVoiceLooping[0]     ; voix en boucle NATIVE (elle ne finira jamais seule)
; Gain PROPRE a la lecture (0..1, issue #1132) : le « play(0.3) » de l'original.
; Le volume pousse vaut volume SFX du joueur x ce gain : un reglage depuis les
; options (ou la mise en sourdine d'une fenetre modale) garde donc le dosage de
; chaque son au lieu de tout remettre au meme niveau.
Global $g_aDSfxVoiceGains[0]
Global $g_aDSfxVoicePans[0]        ; dernier panoramique REELLEMENT pousse
; Meme panoramique en -1..+1 : le depart d'un panoramique glissant (issue #1221).
Global $g_aDSfxVoicePanValues[0]

; ----------------------------------------------------------------------------
;  Cycle de vie
; ----------------------------------------------------------------------------
; $hWnd : fenetre du jeu. DirectSound exige un niveau de cooperation, donc une
; fenetre, avant toute creation de buffer.
Func DSfx_Init($hWnd)
    If $g_bDSfxReady Then Return True

    Local $aRet = DllCall("dsound.dll", "long", "DirectSoundCreate8", "ptr", 0, "ptr*", 0, "ptr", 0)
    If @error Or $aRet[0] <> 0 Or $aRet[2] = 0 Then
        Log_Warn("DirectSound indisponible (DirectSoundCreate8), SFX par MCI")
        Return False
    EndIf

    $g_oDSfxDevice = ObjCreateInterface($aRet[2], $DSFX_IID_DIRECTSOUND8, $DSFX_METHODS_DIRECTSOUND)
    If Not IsObj($g_oDSfxDevice) Then
        Log_Warn("DirectSound indisponible (interface), SFX par MCI")
        Return False
    EndIf

    If $g_oDSfxDevice.SetCooperativeLevel($hWnd, $DSFX_SCL_PRIORITY) <> 0 Then
        Log_Warn("DirectSound indisponible (niveau de cooperation), SFX par MCI")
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
    ReDim $g_aDSfxVoiceLooping[0]
    ReDim $g_aDSfxVoiceGains[0]
    ReDim $g_aDSfxVoicePans[0]
    ReDim $g_aDSfxVoicePanValues[0]

    For $i = 0 To UBound($g_aDSfxMasterObjs) - 1
        If IsObj($g_aDSfxMasterObjs[$i]) Then $g_aDSfxMasterObjs[$i] = 0
    Next
    ReDim $g_aDSfxMasterObjs[0]
    ReDim $g_aDSfxMasterPtrs[0]
    ReDim $g_aDSfxLengthsMs[0]
    ReDim $g_aDSfxPaths[0]
    ReDim $g_aDSfxFailedPaths[0]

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

; Panoramique -1 (gauche) .. +1 (droite) -> panoramique DirectSound, en centiemes
; de decibel sur -10000..10000 (issue #1132).
;
; Modele de l'original (SoundTransform Flash) : le panoramique n'amplifie jamais
; le cote vise, il ATTENUE le cote oppose, dont l'amplitude vaut 1 - |pan|. Un
; « play(1, -0.5) » garde donc la gauche intacte et joue la droite a mi-amplitude,
; soit -6,02 dB : -602 ici. DirectSound attenue la droite pour une valeur negative,
; la gauche pour une valeur positive -- le signe se recopie tel quel.
Func DSfx_PanToHundredthsDb($fPan)
    Local $f = Number($fPan)
    If $f > 1 Then $f = 1
    If $f < -1 Then $f = -1
    If $f = 0 Then Return 0
    Local $iAttenuation = -DSfx_VolumeToDecibels((1 - Abs($f)) * 100)
    If $f < 0 Then Return -$iAttenuation
    Return $iAttenuation
EndFunc

; Duree en ms d'un bloc de donnees PCM. 0 si le format est inexploitable.
Func DSfx_DataLengthMs($iDataSize, $iSampleRate, $iChannels, $iBitsPerSample)
    Local $fBytesPerSec = Number($iSampleRate) * Number($iChannels) * Number($iBitsPerSample) / 8
    If $fBytesPerSec <= 0 Then Return 0
    Return Int(Number($iDataSize) * 1000 / $fBytesPerSec)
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
;
; Un echec est MEMORISE : sans cela, un fichier refuse etait relu du disque a
; chaque lecture (FileRead complet + recopie en structure), soit exactement le
; gel par lecture que #986 avait supprime. L'appelant, lui, retombe sur MCI.
Func _DSfx_GetSoundIndex($sFullPath)
    For $i = 0 To UBound($g_aDSfxPaths) - 1
        If $g_aDSfxPaths[$i] = $sFullPath Then Return $i
    Next
    For $i = 0 To UBound($g_aDSfxFailedPaths) - 1
        If $g_aDSfxFailedPaths[$i] = $sFullPath Then Return -1
    Next

    Local $tFile, $iDataOffset, $iDataSize, $iChannels, $iSampleRate, $iBits, $iFormatTag
    If Not DSfx_LoadWavFile($sFullPath, $tFile, $iDataOffset, $iDataSize, _
            $iChannels, $iSampleRate, $iBits, $iFormatTag) Then
        Return _DSfx_MarkSoundFailed($sFullPath)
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
    ; CTRLPAN : les duplicatas (les voix) heritent des capacites du maitre, c'est
    ; donc ici que se decide si une voix pourra etre panoramiquee (issue #1132).
    DllStructSetData($tDesc, "flags", BitOR($DSFX_BCAPS_CTRLVOLUME, $DSFX_BCAPS_CTRLPAN, $DSFX_BCAPS_GLOBALFOCUS, $DSFX_BCAPS_GETPOSITION2))
    DllStructSetData($tDesc, "bytes", $iDataSize)
    DllStructSetData($tDesc, "fmt", DllStructGetPtr($tFormat))

    Local $pBuffer = 0
    If $g_oDSfxDevice.CreateSoundBuffer(DllStructGetPtr($tDesc), $pBuffer, 0) <> 0 Or $pBuffer = 0 Then
        Return _DSfx_MarkSoundFailed($sFullPath)
    EndIf

    Local $oBuffer = ObjCreateInterface($pBuffer, $DSFX_IID_SOUNDBUFFER8, $DSFX_METHODS_SOUNDBUFFER)
    If Not IsObj($oBuffer) Then Return _DSfx_MarkSoundFailed($sFullPath)
    If Not _DSfx_FillBuffer($oBuffer, $tFile, $iDataOffset, $iDataSize) Then
        $oBuffer = 0 ; Release : le buffer ne sera jamais enregistre
        Return _DSfx_MarkSoundFailed($sFullPath)
    EndIf

    Local $iN = UBound($g_aDSfxPaths)
    ReDim $g_aDSfxPaths[$iN + 1]
    ReDim $g_aDSfxMasterObjs[$iN + 1]
    ReDim $g_aDSfxMasterPtrs[$iN + 1]
    ReDim $g_aDSfxLengthsMs[$iN + 1]
    $g_aDSfxPaths[$iN] = $sFullPath
    $g_aDSfxMasterObjs[$iN] = $oBuffer
    $g_aDSfxMasterPtrs[$iN] = $pBuffer
    $g_aDSfxLengthsMs[$iN] = DSfx_DataLengthMs($iDataSize, $iSampleRate, $iChannels, $iBits)
    Return $iN
EndFunc

; Retient un fichier comme refuse et rend -1, la valeur attendue par l'appelant.
Func _DSfx_MarkSoundFailed($sFullPath)
    ; Une seule ligne de journal par fichier : l'echec est ensuite en cache.
    Log_Warn("Son DirectSound inutilisable (absent ou WAV invalide) : " & Log_FileName($sFullPath))
    Local $iN = UBound($g_aDSfxFailedPaths)
    ReDim $g_aDSfxFailedPaths[$iN + 1]
    $g_aDSfxFailedPaths[$iN] = $sFullPath
    Return -1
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
    ReDim $g_aDSfxVoiceLooping[$iN + 1]
    ReDim $g_aDSfxVoiceGains[$iN + 1]
    ReDim $g_aDSfxVoicePans[$iN + 1]
    ReDim $g_aDSfxVoicePanValues[$iN + 1]

    $g_aDSfxVoiceObjs[$iN] = $oDuplicate
    $g_aDSfxVoiceSoundIdx[$iN] = $iSoundIndex
    $g_aDSfxVoicePaths[$iN] = $sFullPath
    $g_aDSfxVoiceStartTimers[$iN] = 0
    $g_aDSfxVoiceVolumes[$iN] = 1 ; hors plage -10000..0 : force le premier reglage
    $g_aDSfxVoiceLooping[$iN] = False
    $g_aDSfxVoiceGains[$iN] = 1
    $g_aDSfxVoicePans[$iN] = $DSFX_PAN_UNSET
    $g_aDSfxVoicePanValues[$iN] = 0
    Return $iN
EndFunc

; Relie une voix EXISTANTE a un AUTRE son. Un buffer DirectSound porte son
; echantillon : jouer B sur la voix de A ferait entendre A. On relache donc le
; duplicata et on en refait un depuis le maitre voulu -- sans recopie
; d'echantillon, DuplicateSoundBuffer partageant la memoire du son.
Func _DSfx_RebindVoice($iVoice, $iSoundIndex, $sFullPath)
    If IsObj($g_aDSfxVoiceObjs[$iVoice]) Then
        $g_aDSfxVoiceObjs[$iVoice].Stop() ; ne jamais relacher un buffer en lecture
        $g_aDSfxVoiceObjs[$iVoice] = 0    ; Release
    EndIf

    Local $pDuplicate = 0
    If $g_oDSfxDevice.DuplicateSoundBuffer($g_aDSfxMasterPtrs[$iSoundIndex], $pDuplicate) <> 0 _
            Or $pDuplicate = 0 Then
        _DSfx_MarkVoiceDead($iVoice)
        Return False
    EndIf

    Local $oDuplicate = ObjCreateInterface($pDuplicate, $DSFX_IID_SOUNDBUFFER8, $DSFX_METHODS_SOUNDBUFFER)
    If Not IsObj($oDuplicate) Then
        _DSfx_MarkVoiceDead($iVoice)
        Return False
    EndIf

    $g_aDSfxVoiceObjs[$iVoice] = $oDuplicate
    $g_aDSfxVoiceSoundIdx[$iVoice] = $iSoundIndex
    $g_aDSfxVoicePaths[$iVoice] = $sFullPath
    $g_aDSfxVoiceStartTimers[$iVoice] = 0
    $g_aDSfxVoiceLooping[$iVoice] = False
    ; Le duplicata NAIT au volume du maitre (0 dB), pas a celui de l'ancienne
    ; voix : le volume memorise ne vaut plus rien, on force le prochain reglage.
    ; Meme chose pour le panoramique (centre, celui du maitre).
    $g_aDSfxVoiceVolumes[$iVoice] = 1
    $g_aDSfxVoicePans[$iVoice] = $DSFX_PAN_UNSET
    $g_aDSfxVoicePanValues[$iVoice] = 0
    $g_aDSfxVoiceGains[$iVoice] = 1
    Return True
EndFunc

; Vide un slot dont le buffer a ete perdu. Il se relit alors comme LIBRE et comme
; portant un « autre son » : la selection le rebranchera en priorite, le pool se
; repare donc de lui-meme au lieu de garder un trou definitif.
Func _DSfx_MarkVoiceDead($iVoice)
    $g_aDSfxVoiceObjs[$iVoice] = 0
    $g_aDSfxVoiceSoundIdx[$iVoice] = -1
    $g_aDSfxVoicePaths[$iVoice] = ""
    $g_aDSfxVoiceStartTimers[$iVoice] = 0
    $g_aDSfxVoiceVolumes[$iVoice] = 1
    $g_aDSfxVoiceLooping[$iVoice] = False
    $g_aDSfxVoiceGains[$iVoice] = 1
    $g_aDSfxVoicePans[$iVoice] = $DSFX_PAN_UNSET
    $g_aDSfxVoicePanValues[$iVoice] = 0
EndFunc

; Choisit la voix qui jouera $iSoundIndex. Fonction PURE : tout l'etat du pool
; arrive par les quatre tableaux paralleles, rien n'est interroge ni modifie.
;   $aSoundIdx[i] : son porte par la voix i (-1 = slot mort). Fait AUTORITE sur
;                   le nombre de voix : les trois autres tableaux sont lus aux
;                   memes indices.
;   $aFree[i]     : la voix i ne joue plus (jamais jouee, finie, ou arretee)
;   $aElapsed[i]  : ms depuis son dernier Play (plus grand = moins recente)
;   $aLoop[i]     : la voix i joue en boucle NATIVE, elle ne finira jamais seule
; Renvoie un $DSFX_SEL_* et pose $iVoice (-1 pour CREATE et NONE).
;
; GARANTIE : des que le plafond autorise un slot, le resultat n'est JAMAIS
; $DSFX_SEL_NONE -- un son demande part toujours, quitte a en couper un autre.
; C'est l'absence de cette garantie qui rendait muet le 17e son distinct d'une
; partie (issue #1002).
; $DSFX_SEL_PLAY n'est rendu que sur un slot qui porte DEJA le son demande :
; jouer sur la voix d'un autre son ferait entendre cet autre son.
Func DSfx_SelectVoice(ByRef $aSoundIdx, ByRef $aFree, ByRef $aElapsed, ByRef $aLoop, _
        $iSoundIndex, $iMaxVoicesForSound, $iMaxTotalVoices, ByRef $iVoice)
    $iVoice = -1
    Local $iCount = UBound($aSoundIdx)

    Local $iFreeSame = -1
    Local $iFreeOther = -1, $fFreeOther = -1
    Local $iPlayingSame = 0, $iOldestSame = -1, $fOldestSame = -1
    Local $iVictim = -1, $fVictim = -1, $bVictimLoop = False

    For $i = 0 To $iCount - 1
        Local $bSame = ($aSoundIdx[$i] = $iSoundIndex)
        Local $fElapsed = $aElapsed[$i]

        If $aFree[$i] Then
            If $bSame Then
                If $iFreeSame < 0 Then $iFreeSame = $i
            ElseIf $fElapsed > $fFreeOther Then ; la moins recemment utilisee
                $fFreeOther = $fElapsed
                $iFreeOther = $i
            EndIf
            ContinueLoop
        EndIf

        If $bSame Then
            $iPlayingSame += 1
            If $fElapsed > $fOldestSame Then
                $fOldestSame = $fElapsed
                $iOldestSame = $i
            EndIf
        EndIf

        ; Meilleure victime : un ONE-SHOT avant une BOUCLE (une boucle coupee ne
        ; repart jamais, rien ne la relance en DirectSound), puis la plus ancienne.
        Local $bBetter = False
        If $iVictim < 0 Then
            $bBetter = True
        ElseIf $bVictimLoop <> $aLoop[$i] Then
            $bBetter = Not $aLoop[$i]
        Else
            $bBetter = ($fElapsed > $fVictim)
        EndIf
        If $bBetter Then
            $iVictim = $i
            $fVictim = $fElapsed
            $bVictimLoop = $aLoop[$i]
        EndIf
    Next

    ; 1. Polyphonie de CE son saturee : recycler sa propre lecture la plus
    ;    ancienne plutot que d'occuper tout le pool (regle d'origine, inchangee).
    ;    Passe AVANT la voix libre ci-dessous a dessein : reprendre une voix libre
    ;    ferait sonner une copie de plus, donc depasser le plafond.
    If $iMaxVoicesForSound > 0 And $iOldestSame >= 0 And $iPlayingSame >= $iMaxVoicesForSound Then
        $iVoice = $iOldestSame
        Return $DSFX_SEL_PLAY
    EndIf
    ; 2. Voix libre deja liee a ce son : rien a reconstruire, c'est le moins cher.
    If $iFreeSame >= 0 Then
        $iVoice = $iFreeSame
        Return $DSFX_SEL_PLAY
    EndIf
    ; 3. Une voix de plus tant que le plafond le permet : croitre coute moins
    ;    qu'un rebranchement et preserve la reutilisation ci-dessus.
    If $iCount < $iMaxTotalVoices Then Return $DSFX_SEL_CREATE
    ; 4. Plafond atteint : relier une voix LIBRE d'un autre son. Rien n'est coupe.
    ;    Branche absente jusqu'a #1002, d'ou le silence definitif.
    If $iFreeOther >= 0 Then
        $iVoice = $iFreeOther
        Return $DSFX_SEL_REBIND
    EndIf
    ; 5. Tout joue : couper une AUTRE copie de ce son s'entend moins que couper un
    ;    son different.
    If $iOldestSame >= 0 Then
        $iVoice = $iOldestSame
        Return $DSFX_SEL_PLAY
    EndIf
    ; 6. Dernier recours : la meilleure victime, reliee au son demande.
    If $iVictim >= 0 Then
        $iVoice = $iVictim
        Return $DSFX_SEL_REBIND
    EndIf
    Return $DSFX_SEL_NONE
EndFunc

; Applique la decision de DSfx_SelectVoice au pool reel et rend l'index de la
; voix a jouer (-1 si le peripherique a tout refuse).
Func _DSfx_AcquireVoice($iSoundIndex, $sFullPath, $iMaxVoicesForSound)
    Local $iCount = UBound($g_aDSfxVoiceObjs)
    Local $iMaxTotal = $DSFX_MAX_TOTAL_VOICES
    Local $iVoice = -1

    ; Un seul GetStatus par voix, comme avant : le plafond borne ce balayage.
    ; TimerDiff(0) rend les ms depuis le demarrage de la machine, donc une voix
    ; jamais jouee sort naturellement comme la moins recente -- c'est l'ordre
    ; voulu pour un rebranchement, rien a traiter a part.
    Local $aFree[1], $aElapsed[1]
    If $iCount > 0 Then
        ReDim $aFree[$iCount]
        ReDim $aElapsed[$iCount]
        For $i = 0 To $iCount - 1
            $aFree[$i] = _DSfx_IsVoiceFree($i)
            $aElapsed[$i] = TimerDiff($g_aDSfxVoiceStartTimers[$i])
        Next
    EndIf

    ; Deuxieme passe si le peripherique refuse une voix neuve : on rejoue la
    ; decision comme si le plafond etait deja atteint, ce qui mene au
    ; rebranchement au lieu de rendre -1.
    For $iTry = 1 To 2
        Local $iAction = DSfx_SelectVoice($g_aDSfxVoiceSoundIdx, $aFree, $aElapsed, _
                $g_aDSfxVoiceLooping, $iSoundIndex, $iMaxVoicesForSound, $iMaxTotal, $iVoice)
        If $iAction <> $DSFX_SEL_CREATE Then ExitLoop
        Local $iNew = _DSfx_OpenVoice($iSoundIndex, $sFullPath)
        If $iNew >= 0 Then Return $iNew
        $iMaxTotal = $iCount
    Next

    If $iVoice < 0 Then Return -1
    ; Le slot doit porter LE son demande. Le verifier ici plutot que de faire
    ; confiance a la decision : c'est l'invariant qui interdit d'entendre un autre
    ; son que celui demande.
    If $g_aDSfxVoiceSoundIdx[$iVoice] <> $iSoundIndex Or Not IsObj($g_aDSfxVoiceObjs[$iVoice]) Then
        If Not _DSfx_RebindVoice($iVoice, $iSoundIndex, $sFullPath) Then Return -1
    EndIf
    Return $iVoice
EndFunc

; ----------------------------------------------------------------------------
;  Lecture
; ----------------------------------------------------------------------------
; Joue $sFullPath. $bLoop demande la boucle NATIVE (DSBPLAY_LOOPING) : le
; peripherique reboucle seul, il n'y a plus rien a relancer ni a sonder.
; $iMaxVoicesForSound borne la polyphonie de ce fichier (0 = pas de borne).
; $fGain (0..1) dose CETTE lecture par rapport au volume du joueur, $fPan la
; place de -1 (gauche) a +1 (droite) (issue #1132).
; Renvoie l'index de la voix utilisee, -1 si la lecture n'a pas pu partir.
Func DSfx_Play($sFullPath, $iVolumePercent, $bLoop = False, $iMaxVoicesForSound = 0, $fGain = 1, $fPan = 0)
    If Not $g_bDSfxReady Then Return -1

    Local $iSound = _DSfx_GetSoundIndex($sFullPath)
    If $iSound < 0 Then Return -1

    Local $iVoice = _DSfx_AcquireVoice($iSound, $sFullPath, $iMaxVoicesForSound)
    If $iVoice < 0 Then Return -1

    Local $oBuffer = $g_aDSfxVoiceObjs[$iVoice]
    If Not IsObj($oBuffer) Then Return -1
    ; Couper avant de repositionner : SetCurrentPosition sur un buffer en lecture
    ; n'est pas fiable, et c'est aussi ce qui coupe proprement une voix recyclee.
    $oBuffer.Stop()
    $oBuffer.SetCurrentPosition(0)
    $g_aDSfxVoiceGains[$iVoice] = _DSfx_ClampUnit($fGain)
    If Not DSfx_SetVoiceVolume($iVoice, $iVolumePercent) Then Return -1
    ; Un refus du panoramique n'empeche pas le son de partir (centre).
    DSfx_SetVoicePan($iVoice, $fPan)

    If $oBuffer.Play(0, 0, ($bLoop ? $DSFX_PLAY_LOOPING : 0)) <> 0 Then
        ; Echec : remettre le slot en tete des candidats plutot que de le laisser
        ; passer pour la lecture la plus recente.
        $g_aDSfxVoiceStartTimers[$iVoice] = 0
        Return -1
    EndIf

    $g_aDSfxVoicePaths[$iVoice] = $sFullPath
    $g_aDSfxVoiceStartTimers[$iVoice] = TimerInit()
    $g_aDSfxVoiceLooping[$iVoice] = $bLoop
    Return $iVoice
EndFunc

; ----------------------------------------------------------------------------
;  Volume
; ----------------------------------------------------------------------------
; Applique un volume a une voix : $iVolumePercent est le volume SFX du JOUEUR,
; multiplie ici par le gain propre a la lecture ($g_aDSfxVoiceGains). Le volume
; ne change qu'au reglage depuis les options ou pendant un fondu : le repousser
; a chaque lecture serait un appel COM de plus par SFX, pour rien.
Func DSfx_SetVoiceVolume($iVoice, $iVolumePercent)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceObjs) Then Return False
    If Not IsObj($g_aDSfxVoiceObjs[$iVoice]) Then Return False

    Local $iDb = DSfx_VolumeToDecibels(Number($iVolumePercent) * $g_aDSfxVoiceGains[$iVoice])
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

; Change le gain propre d'une voix (fondu, issue #1132) et repousse son volume.
; $iPlayerPercent = volume SFX du joueur.
Func DSfx_SetVoiceGain($iVoice, $fGain, $iPlayerPercent)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceGains) Then Return False
    $g_aDSfxVoiceGains[$iVoice] = _DSfx_ClampUnit($fGain)
    Return DSfx_SetVoiceVolume($iVoice, $iPlayerPercent)
EndFunc

; Gain propre d'une voix (1 hors bornes).
Func DSfx_GetVoiceGain($iVoice)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceGains) Then Return 1
    Return $g_aDSfxVoiceGains[$iVoice]
EndFunc

; Place une voix de -1 (gauche) a +1 (droite). Meme cache que le volume : le
; centre d'une voix deja centree ne coute aucun appel COM.
Func DSfx_SetVoicePan($iVoice, $fPan)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceObjs) Then Return False
    If Not IsObj($g_aDSfxVoiceObjs[$iVoice]) Then Return False

    Local $iPan = DSfx_PanToHundredthsDb($fPan)
    If $g_aDSfxVoicePans[$iVoice] = $iPan Then
        $g_aDSfxVoicePanValues[$iVoice] = _DSfx_ClampPan($fPan)
        Return True
    EndIf
    If $g_aDSfxVoiceObjs[$iVoice].SetPan($iPan) <> 0 Then Return False

    $g_aDSfxVoicePans[$iVoice] = $iPan
    $g_aDSfxVoicePanValues[$iVoice] = _DSfx_ClampPan($fPan)
    Return True
EndFunc

; Panoramique d'une voix en -1..+1 (0 hors bornes ou jamais place).
Func DSfx_GetVoicePan($iVoice)
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoicePanValues) Then Return 0
    Return $g_aDSfxVoicePanValues[$iVoice]
EndFunc

Func _DSfx_ClampPan($fPan)
    Local $f = Number($fPan)
    If $f < -1 Then Return -1
    If $f > 1 Then Return 1
    Return $f
EndFunc

Func _DSfx_ClampUnit($fValue)
    Local $f = Number($fValue)
    If $f < 0 Then Return 0
    If $f > 1 Then Return 1
    Return $f
EndFunc

; ----------------------------------------------------------------------------
;  Boucle a N repetitions (issue #1132)
; ----------------------------------------------------------------------------
; Duree en ms du son $sFullPath (le charge au besoin). 0 si inconnue.
Func DSfx_GetSoundLengthMs($sFullPath)
    If Not $g_bDSfxReady Then Return 0
    Local $iSound = _DSfx_GetSoundIndex($sFullPath)
    If $iSound < 0 Then Return 0
    Return $g_aDSfxLengthsMs[$iSound]
EndFunc

; Fait cesser de reboucler une voix en boucle NATIVE : elle finit la passe en
; cours puis s'arrete d'elle-meme, sans blanc ni coupure. C'est le comportement
; documente de Play() sur un buffer DEJA en lecture : la lecture continue, seuls
; les drapeaux du dernier appel s'appliquent -- ici, plus de DSBPLAY_LOOPING.
Func DSfx_EndLoopAfterPass($iVoice)
    If Not $g_bDSfxReady Then Return
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceObjs) Then Return
    If Not IsObj($g_aDSfxVoiceObjs[$iVoice]) Then Return
    If Not $g_aDSfxVoiceLooping[$iVoice] Then Return
    If Not _DSfx_IsVoiceFree($iVoice) Then $g_aDSfxVoiceObjs[$iVoice].Play(0, 0, 0)
    $g_aDSfxVoiceLooping[$iVoice] = False
EndFunc

; Nombre de voix du pool (sert a balayer les voix d'un son, cf. les fondus).
Func DSfx_GetVoiceCount()
    Return UBound($g_aDSfxVoiceObjs)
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
        _DSfx_SilenceVoice($i)
    Next
EndFunc

; Arrete une voix precise, identifiee par l'index rendu par DSfx_Play.
Func DSfx_StopVoice($iVoice)
    If Not $g_bDSfxReady Then Return
    If $iVoice < 0 Or $iVoice >= UBound($g_aDSfxVoiceObjs) Then Return
    _DSfx_SilenceVoice($iVoice)
EndFunc

; Arrete une voix SEULEMENT si elle porte encore le fichier attendu. Une voix
; suivie par l'appelant a pu etre rebranchee a un autre son entre-temps :
; l'arreter aveuglement couperait ce son-la.
Func DSfx_StopVoiceIfPath($iVoice, $sFullPath)
    If DSfx_GetVoicePath($iVoice) <> $sFullPath Then Return
    DSfx_StopVoice($iVoice)
EndFunc

; Coupe une voix et la rend reutilisable : libre ET la moins recente, pour que la
; selection la reprenne avant d'en couper une qui joue encore.
Func _DSfx_SilenceVoice($iVoice)
    If IsObj($g_aDSfxVoiceObjs[$iVoice]) Then
        $g_aDSfxVoiceObjs[$iVoice].Stop()
        $g_aDSfxVoiceObjs[$iVoice].SetCurrentPosition(0)
    EndIf
    $g_aDSfxVoicePaths[$iVoice] = ""
    $g_aDSfxVoiceStartTimers[$iVoice] = 0
    $g_aDSfxVoiceLooping[$iVoice] = False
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

#include-once
#include "..\src\SfxDirectSound.au3"
#include "_assert.au3"

; Tests du portage des SFX sur DirectSound (US #988).
;
; Le son lui-meme ne se teste pas automatiquement : il faut un peripherique et
; une fenetre, et on ne peut pas ecouter le resultat. Mais les deux morceaux qui
; DECIDENT si la lecture partira, et a quel niveau, sont des fonctions pures :
;
;   1. LE PARSEUR RIFF. DirectSound ne prend pas un fichier : il faut lui donner
;      un WAVEFORMATEX, une taille de buffer, puis y recopier le bloc "data" a
;      la bonne adresse. Tout vient de l'analyse de l'entete -- une erreur
;      d'offset ou de taille donne du bruit, du silence, ou une recopie hors
;      des bornes. Un fichier que le parseur refuse est un effet definitivement
;      muet dans le jeu, sans erreur visible : d'ou le balayage de TOUS les .wav
;      d'assets plus bas.
;   2. LA CONVERSION DE VOLUME. DirectSound attend une attenuation en CENTIEMES
;      DE DECIBEL sur -10000..0, la ou le jeu raisonne en pourcentage. L'echelle
;      est logarithmique : se tromper de formule (lineaire au lieu de
;      decibels) donne un reglage utilisable mais faux, et cela ne se voit qu'a
;      l'oreille.
;
; Le module est sans dependance a l'etat du jeu, ce qui permet de l'inclure seul
; ici : aucun appel DirectSound n'est fait par ces tests.

Func Test_WavHeader()
    _Test_Section("En-tetes .wav / volume DirectSound (#988)")

    Local $sSfxDir = @ScriptDir & "\..\assets\sounds\sfx\"

    ; --- Parseur RIFF : valeurs exactes sur des fichiers de reference --------
    ; Les pas (mono 22 050 Hz) et le jingle (stereo 44 100 Hz) n'ont PAS le meme
    ; format : chaque son porte donc son propre WAVEFORMATEX, aucun buffer ne
    ; peut etre reutilise pour un son d'un autre format.
    _Test_WavFields($sSfxDir & "88__SFX_footstep01.wav", 1, 1, 22050, 16, 44, 5760)
    _Test_WavFields($sSfxDir & "31__SFX_footstep02.wav", 1, 1, 22050, 16, 44, 5760)
    _Test_WavFields($sSfxDir & "27__SFX_jingle.wav", 1, 2, 44100, 16, 44, 769536)
    _Test_WavFields($sSfxDir & "65__SFX_doorOpen.wav", 1, 2, 44100, 16, 44, 69120)

    ; --- Fichier absent -----------------------------------------------------
    ; Doit echouer proprement : le jeu joue alors le silence, il ne plante pas.
    Local $tFile, $iOffset, $iSize, $iChannels, $iRate, $iBits, $iTag
    _ok(Not DSfx_LoadWavFile($sSfxDir & "fichier_qui_n_existe_pas.wav", $tFile, $iOffset, _
            $iSize, $iChannels, $iRate, $iBits, $iTag), "fichier absent refuse")

    ; --- Balayage de TOUS les SFX du jeu ------------------------------------
    Local $iScanned = 0, $iRejected = 0, $sFirstBad = ""
    Local $hSearch = FileFindFirstFile($sSfxDir & "*.wav")
    If $hSearch <> -1 Then
        While True
            Local $sName = FileFindNextFile($hSearch)
            If @error Then ExitLoop
            $iScanned += 1

            If Not DSfx_LoadWavFile($sSfxDir & $sName, $tFile, $iOffset, $iSize, _
                    $iChannels, $iRate, $iBits, $iTag) Then
                $iRejected += 1
                If $sFirstBad = "" Then $sFirstBad = $sName
                ContinueLoop
            EndIf

            ; Invariants sans lesquels le buffer DirectSound serait invalide.
            If $iSize <= 0 Or $iOffset <= 0 Or $iChannels < 1 Or $iRate < 1 Or $iBits < 8 Then
                $iRejected += 1
                If $sFirstBad = "" Then $sFirstBad = $sName
                ContinueLoop
            EndIf
            If $iOffset + $iSize > FileGetSize($sSfxDir & $sName) Then
                $iRejected += 1
                If $sFirstBad = "" Then $sFirstBad = $sName
            EndIf
        WEnd
        FileClose($hSearch)
    EndIf

    _ok($iScanned > 0, "des SFX ont ete trouves a analyser (" & $iScanned & ")")
    _eq($iRejected, 0, "tous les SFX sont analysables (1er refus : " & $sFirstBad & ")")

    ; --- Conversion de volume -----------------------------------------------
    ; Bornes exactes : ce sont les deux seules valeurs que DirectSound traite a
    ; part (silence complet et niveau du fichier).
    _eq(DSfx_VolumeToDecibels(0), $DSFX_VOLUME_MIN, "0 % = DSBVOLUME_MIN (silence)")
    _eq(DSfx_VolumeToDecibels(100), $DSFX_VOLUME_MAX, "100 % = DSBVOLUME_MAX (niveau du fichier)")

    ; L'echelle est bien celle des decibels et non une regle de trois : 50 %
    ; d'amplitude vaut 20*log10(0,5) = -6,02 dB, soit -602 centiemes. Une
    ; conversion lineaire aurait rendu -5000, un son quasi inaudible.
    _eq(DSfx_VolumeToDecibels(50), -602, "50 % = -602 centiemes de dB (et non -5000)")
    _eq(DSfx_VolumeToDecibels(25), -1204, "25 % = -1204, soit le double d'attenuation de 50 %")

    ; Toutes les valeurs restent dans la plage acceptee par SetVolume.
    Local $aPercents[9] = [0, 1, 10, 25, 28, 50, 75, 99, 100]
    For $i = 0 To UBound($aPercents) - 1
        Local $iDb = DSfx_VolumeToDecibels($aPercents[$i])
        _ok($iDb >= $DSFX_VOLUME_MIN And $iDb <= $DSFX_VOLUME_MAX, _
                $aPercents[$i] & " % reste dans -10000..0 (" & $iDb & ")")
    Next

    ; Monotonie stricte : c'est ce qui garantit qu'un futur reglage continu
    ; (10 %, 28 %...) produira des niveaux distincts et croissants, et non les
    ; trois paliers d'aujourd'hui.
    For $i = 1 To UBound($aPercents) - 1
        _ok(DSfx_VolumeToDecibels($aPercents[$i]) > DSfx_VolumeToDecibels($aPercents[$i - 1]), _
                $aPercents[$i] & " % est strictement plus fort que " & $aPercents[$i - 1] & " %")
    Next

    ; Un pourcentage hors bornes est ramene dans la plage plutot que de produire
    ; une attenuation absurde.
    _eq(DSfx_VolumeToDecibels(-20), $DSFX_VOLUME_MIN, "volume negatif borne au silence")
    _eq(DSfx_VolumeToDecibels(180), $DSFX_VOLUME_MAX, "volume > 100 borne au maximum")
EndFunc

; Verifie les champs extraits d'un .wav de reference.
Func _Test_WavFields($sFullPath, $iExpectedTag, $iExpectedChannels, $iExpectedRate, _
        $iExpectedBits, $iExpectedOffset, $iExpectedSize)
    Local $sLabel = StringRegExpReplace($sFullPath, "^.*\\", "")
    Local $tFile, $iOffset, $iSize, $iChannels, $iRate, $iBits, $iTag

    If Not DSfx_LoadWavFile($sFullPath, $tFile, $iOffset, $iSize, $iChannels, $iRate, $iBits, $iTag) Then
        _ok(False, $sLabel & " : analyse de l'entete")
        Return
    EndIf

    _eq($iTag, $iExpectedTag, $sLabel & " : format PCM")
    _eq($iChannels, $iExpectedChannels, $sLabel & " : canaux")
    _eq($iRate, $iExpectedRate, $sLabel & " : frequence")
    _eq($iBits, $iExpectedBits, $sLabel & " : bits par echantillon")
    _eq($iOffset, $iExpectedOffset, $sLabel & " : offset du bloc data")
    _eq($iSize, $iExpectedSize, $sLabel & " : taille du bloc data")
    ; La recopie vers le buffer DirectSound part de cet offset : elle ne doit
    ; jamais deborder du fichier charge.
    _ok($iOffset + $iSize <= FileGetSize($sFullPath), $sLabel & " : le bloc data tient dans le fichier")
EndFunc

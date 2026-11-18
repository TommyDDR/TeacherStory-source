#include-once

; ============================================================================
;  SfxSchedule.au3 -- mecanique pure du socle son (issue #1132)
; ----------------------------------------------------------------------------
;  Le jeu d'origine (Manager.hx) lance une bonne part de ses sons PLUS TARD
;  (« 300>>SBANK.x().play() ») sans retenir la mise en scene, fond leur volume
;  (« tweenVolume(0, 1500) ») et boucle un son N fois (« playLoop(3) »). Ce module
;  porte les trois calculs, et rien d'autre :
;
;    - la FILE DES SONS DIFFERES : chaque entree porte son echeance sur une
;      horloge que l'appelant avance du delta de frame -- la meme horloge que les
;      partitions, pour qu'un son differe tombe au pas qu'il accompagne ;
;    - le GAIN D'UN FONDU lineaire a un instant donne ;
;    - l'instant ou une boucle native doit cesser de reboucler pour s'arreter
;      apres sa N-ieme passe.
;
;  POURQUOI UN MODULE A PART : meme parti pris que SequencedQueue.au3 -- il ne lit
;  aucun global de jeu, et c'est la seule facon de le couvrir depuis tests\
;  (SoundSystem.au3 depend de l'etat du moteur et du peripherique audio).
; ============================================================================

; Colonnes d'une entree de la file des sons differes.
;   PATH     chemin relatif du son (ou "@famille", resolu au moment de jouer)
;   DUE_MS   echeance sur l'horloge de la file
;   VOLUME   gain 0..1, multiplie par le volume SFX du joueur
;   PAN      panoramique -1 (gauche) .. +1 (droite)
;   OWNER    proprietaire ("satk", "skill"...) : l'arret d'UNE mise en scene
;            n'annule que ses propres sons. "" = sans proprietaire.
Global Enum $SFXQ_PATH, $SFXQ_DUE_MS, $SFXQ_VOLUME, $SFXQ_PAN, $SFXQ_OWNER, $SFXQ_COLS

;--- File des sons differes --------------------------------------------------

; Vide la file et remet son horloge a zero. Egalement le point d'initialisation
; d'une file neuve.
Func SfxSched_Reset(ByRef $aQueue, ByRef $fClockMs)
    ReDim $aQueue[0][$SFXQ_COLS]
    $fClockMs = 0
EndFunc

Func SfxSched_Count(ByRef $aQueue)
    Return UBound($aQueue)
EndFunc

; Ajoute un son a jouer dans $iDelayMs. Un delai negatif vaut 0 : le son tombe a
; la prochaine avance de la file.
Func SfxSched_Enqueue(ByRef $aQueue, $fClockMs, $sPath, $iDelayMs, $fVolume = 1, $fPan = 0, $sOwner = "")
    Local $fDelay = Number($iDelayMs)
    If $fDelay < 0 Then $fDelay = 0
    Local $iN = UBound($aQueue)
    ReDim $aQueue[$iN + 1][$SFXQ_COLS]
    $aQueue[$iN][$SFXQ_PATH] = String($sPath)
    $aQueue[$iN][$SFXQ_DUE_MS] = $fClockMs + $fDelay
    $aQueue[$iN][$SFXQ_VOLUME] = Number($fVolume)
    $aQueue[$iN][$SFXQ_PAN] = Number($fPan)
    $aQueue[$iN][$SFXQ_OWNER] = String($sOwner)
EndFunc

; Avance l'horloge de $fDeltaMs et RETIRE de la file toutes les entrees echues,
; rendues dans l'ordre de leur echeance (a echeance egale, dans l'ordre
; d'ajout). Plusieurs sons peuvent tomber dans la meme frame : ils sont tous
; rendus, aucun n'est reporte a la frame suivante.
;
; File vide apres l'avance : l'horloge repart de zero, elle ne grossit donc pas
; indefiniment au fil de la partie.
Func SfxSched_Advance(ByRef $aQueue, ByRef $fClockMs, $fDeltaMs)
    Local $aDue[0][$SFXQ_COLS]
    Local $iCount = UBound($aQueue)
    If $iCount = 0 Then
        $fClockMs = 0
        Return $aDue
    EndIf

    If Number($fDeltaMs) > 0 Then $fClockMs += Number($fDeltaMs)

    ; Indices echus, tries par echeance (tri par insertion STABLE : la file est
    ; courte, et l'ordre d'ajout departage les ex aequo).
    Local $aIdx[$iCount], $iDue = 0
    Local $aKeep[$iCount], $iKeep = 0
    For $i = 0 To $iCount - 1
        If $aQueue[$i][$SFXQ_DUE_MS] <= $fClockMs Then
            Local $j = $iDue
            While $j > 0 And $aQueue[$aIdx[$j - 1]][$SFXQ_DUE_MS] > $aQueue[$i][$SFXQ_DUE_MS]
                $aIdx[$j] = $aIdx[$j - 1]
                $j -= 1
            WEnd
            $aIdx[$j] = $i
            $iDue += 1
        Else
            $aKeep[$iKeep] = $i
            $iKeep += 1
        EndIf
    Next
    If $iDue = 0 Then Return $aDue

    ReDim $aDue[$iDue][$SFXQ_COLS]
    For $i = 0 To $iDue - 1
        For $c = 0 To $SFXQ_COLS - 1
            $aDue[$i][$c] = $aQueue[$aIdx[$i]][$c]
        Next
    Next

    Local $aRest[$iKeep][$SFXQ_COLS]
    For $i = 0 To $iKeep - 1
        For $c = 0 To $SFXQ_COLS - 1
            $aRest[$i][$c] = $aQueue[$aKeep[$i]][$c]
        Next
    Next
    $aQueue = $aRest
    If $iKeep = 0 Then $fClockMs = 0
    Return $aDue
EndFunc

; Retire de la file les entrees d'un proprietaire et/ou d'un son. Chaque filtre
; vide ("") ne filtre rien : SfxSched_Cancel($q) vide toute la file,
; SfxSched_Cancel($q, "satk") les seuls sons d'une attaque d'eleve,
; SfxSched_Cancel($q, "", $sPath) les seules relectures de ce son.
; Rend le nombre d'entrees retirees.
Func SfxSched_Cancel(ByRef $aQueue, $sOwner = "", $sPath = "")
    Local $iCount = UBound($aQueue)
    If $iCount = 0 Then Return 0
    Local $aRest[$iCount][$SFXQ_COLS], $iKeep = 0
    For $i = 0 To $iCount - 1
        Local $bOwner = ($sOwner = "" Or $aQueue[$i][$SFXQ_OWNER] == $sOwner)
        Local $bPath = ($sPath = "" Or $aQueue[$i][$SFXQ_PATH] == $sPath)
        If $bOwner And $bPath Then ContinueLoop
        For $c = 0 To $SFXQ_COLS - 1
            $aRest[$iKeep][$c] = $aQueue[$i][$c]
        Next
        $iKeep += 1
    Next
    Local $iRemoved = $iCount - $iKeep
    ReDim $aRest[$iKeep][$SFXQ_COLS]
    $aQueue = $aRest
    Return $iRemoved
EndFunc

;--- Gain ---------------------------------------------------------------------

; Ramene un gain sur 0..1. Le volume d'un son ne peut que baisser par rapport au
; niveau du fichier (DirectSound ne sait pas amplifier).
Func SfxSched_ClampGain($fGain)
    Local $f = Number($fGain)
    If $f < 0 Then Return 0
    If $f > 1 Then Return 1
    Return $f
EndFunc

; Ramene un panoramique sur -1..+1.
Func SfxSched_ClampPan($fPan)
    Local $f = Number($fPan)
    If $f < -1 Then Return -1
    If $f > 1 Then Return 1
    Return $f
EndFunc

; Gain d'un fondu LINEAIRE de $fFrom vers $fTo, $fElapsedMs apres son debut, sur
; $fDurationMs. Duree nulle ou depassee = la cible ; avant le debut = le depart.
Func SfxSched_FadeGainAt($fFrom, $fTo, $fElapsedMs, $fDurationMs)
    Local $fFromC = SfxSched_ClampGain($fFrom)
    Local $fToC = SfxSched_ClampGain($fTo)
    If Number($fDurationMs) <= 0 Or Number($fElapsedMs) >= Number($fDurationMs) Then Return $fToC
    If Number($fElapsedMs) <= 0 Then Return $fFromC
    Return $fFromC + ($fToC - $fFromC) * Number($fElapsedMs) / Number($fDurationMs)
EndFunc

; Panoramique d'un glissement LINEAIRE de $fFrom vers $fTo (-1..+1), le
; « tweenPanning » de l'original (issue #1221). Memes regles que le fondu.
Func SfxSched_PanAt($fFrom, $fTo, $fElapsedMs, $fDurationMs)
    Local $fFromC = SfxSched_ClampPan($fFrom)
    Local $fToC = SfxSched_ClampPan($fTo)
    If Number($fDurationMs) <= 0 Or Number($fElapsedMs) >= Number($fDurationMs) Then Return $fToC
    If Number($fElapsedMs) <= 0 Then Return $fFromC
    Return $fFromC + ($fToC - $fFromC) * Number($fElapsedMs) / Number($fDurationMs)
EndFunc

;--- Boucle a N repetitions --------------------------------------------------

; Instant (ms depuis le Play) ou une boucle NATIVE de $iCount passes doit cesser
; de reboucler : le buffer finit alors la passe en cours et s'arrete de lui-meme.
;
; On vise le MILIEU de la derniere passe, pas sa frontiere : le son demarre
; quelques ms apres le Play (lecture asynchrone) et la frame tombe ou elle peut.
; Viser la frontiere exacte ferait, a quelques ms pres, une passe de trop ou de
; moins ; une demi-passe de marge absorbe les deux.
;
; $iCount <= 1 ou duree inconnue : 0 (une seule passe, ne pas boucler).
Func SfxSched_LoopEndPassAtMs($iLengthMs, $iCount)
    If Int($iCount) <= 1 Or Number($iLengthMs) <= 0 Then Return 0
    Return (Int($iCount) - 1) * Number($iLengthMs) + Number($iLengthMs) / 2
EndFunc

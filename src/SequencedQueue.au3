#include-once

; File sequencee des effets multi-eleves (US #972).
;
; LA REGLE DU JEU : quand une action touche plusieurs eleves, les points ne
; tombent JAMAIS sur toute la classe dans la meme frame. Les eleves sont servis
; UN PAR UN, $SEQUENCED_STEP_MS d'ecart, dans l'ordre geometrique. Si l'un d'eux
; est battu, son animation de gain d'XP passe devant : la file se met en pause,
; et l'eleve suivant part des qu'elle est finie -- sans delai supplementaire, le
; temps d'attente etant deja ecoule.
;
; MECANIQUE : une seule horloge partagee, et une cadence RELATIVE portee par
; chaque entree (« attendre tant de ms APRES la precedente »). Une entree a 0
; tombe donc dans la meme frame que celle qui la precede -- c'est ainsi que les
; plusieurs lignes d'effet d'un MEME eleve restent groupees, et que le premier
; eleve d'une action part sans attendre. D'ou la boucle dans SeqQueue_Update :
; on ne depile pas une entree par frame, on depile tant que l'horloge le permet.
;
; REENTRANCE : une resolution peut enfiler derriere elle (un souffle d'explosion
; qui abat un voisin mine enfile le souffle de CE voisin). L'entree est donc
; retiree de la file AVANT d'etre resolue, et la boucle reprend ce qui vient
; d'etre ajoute.
;
; Module volontairement isole et SANS aucune dependance a l'etat du jeu : la
; file, son horloge, la fonction de resolution et le predicat de mise en pause
; sont tous fournis par l'appelant -- les deux derniers sous forme de NOM DE
; FONCTION appele par Call(), comme $sHasTableFunc dans ClassNeighborhood.au3.
; C'est la seule facon de couvrir la mecanique dans la suite de tests,
; SkillsLogic.au3 n'etant pas incluable hors du jeu (ses constantes vivent dans
; main.au3, qui demarre la partie des qu'on l'inclut).
;
; La NATURE d'une entree ($SEQQ_KIND) est opaque pour ce module : il la
; transporte et la rend a la resolution sans jamais l'interpreter. Les natures
; du jeu ($SEQUENCED_KIND_*) vivent dans SkillsLogic.au3.

; Colonnes d'une entree.
;   PAYLOAD      charge utile, son sens depend de la nature (index de ligne
;                d'effet, id d'etat, nombre de points...)
;   STUDENT      indice de l'eleve vise
;   TWINOID      bonus de degats Twinoide capture a l'enfilage (#636), 0 = aucun
;   CADENCE_MS   delai a attendre AVANT cette entree, relatif a la precedente
;   KIND         nature de l'entree, opaque ici
;   DURATION     duree imposee d'un etat pose, -2 = duree par defaut (#878)
;   SOURCE_STATE etat d'ou vient une perte, -1 hors etat (#880) -- sert au rendu
;   STAT         stat visee d'un effet chiffre ("life", "life2", "boredom")
;   OPERATOR     operateur de cet effet ("sub", "add", "set")
Global Enum $SEQQ_PAYLOAD, $SEQQ_STUDENT, $SEQQ_TWINOID, $SEQQ_CADENCE_MS, $SEQQ_KIND, _
        $SEQQ_DURATION, $SEQQ_SOURCE_STATE, $SEQQ_STAT, $SEQQ_OPERATOR, $SEQQ_COLS

; Vide la file et remet son horloge a zero. Egalement le point d'initialisation
; d'une file neuve.
Func SeqQueue_Clear(ByRef $aQueue, ByRef $fClockMs)
    ReDim $aQueue[0][$SEQQ_COLS]
    $fClockMs = 0
EndFunc

Func SeqQueue_Count(ByRef $aQueue)
    Return UBound($aQueue)
EndFunc

; Lecture d'une colonne d'une entree en attente, pour les appelants qui doivent
; savoir ce que la file leur reserve encore (le rendu, notamment).
Func SeqQueue_GetEntry(ByRef $aQueue, $iIndex, $iCol)
    If $iIndex < 0 Or $iIndex >= UBound($aQueue) Or $iCol < 0 Or $iCol >= $SEQQ_COLS Then
        Return ""
    EndIf
    Return $aQueue[$iIndex][$iCol]
EndFunc

; Ajoute une entree en queue. $iCadenceMs est le delai a attendre APRES l'entree
; qui precede ; 0 pour tomber avec elle.
Func SeqQueue_Enqueue(ByRef $aQueue, $iKind, $iStudent, $iCadenceMs, $vPayload, $iTwinoidBonus = 0, _
        $iDurationOverride = -2, $iSourceEtatId = -1, $sStat = "", $sOperator = "")
    Local $iBase = UBound($aQueue)
    ReDim $aQueue[$iBase + 1][$SEQQ_COLS]
    $aQueue[$iBase][$SEQQ_PAYLOAD] = $vPayload
    $aQueue[$iBase][$SEQQ_STUDENT] = $iStudent
    $aQueue[$iBase][$SEQQ_TWINOID] = $iTwinoidBonus
    $aQueue[$iBase][$SEQQ_CADENCE_MS] = $iCadenceMs
    $aQueue[$iBase][$SEQQ_KIND] = $iKind
    $aQueue[$iBase][$SEQQ_DURATION] = $iDurationOverride
    $aQueue[$iBase][$SEQQ_SOURCE_STATE] = $iSourceEtatId
    $aQueue[$iBase][$SEQQ_STAT] = $sStat
    $aQueue[$iBase][$SEQQ_OPERATOR] = $sOperator
EndFunc

; Fait avancer la file de $fDeltaMs et resout tout ce qui est du. Renvoie le
; nombre d'entrees resolues.
;
; $sResolveFunc recoit les colonnes de l'entree, dans l'ordre de l'enum :
;   ($iKind, $vPayload, $iStudent, $iTwinoidBonus, $iDuration, $iSourceEtat, $sStat, $sOperator)
;
; $sBusyFunc (optionnel) est un predicat sans argument : tant qu'il est vrai, la
; file est en pause. L'horloge accumulee n'est PAS consommee -- l'entree part
; des le deblocage, sans delai supplementaire.
Func SeqQueue_Update(ByRef $aQueue, ByRef $fClockMs, $fDeltaMs, $sResolveFunc, $sBusyFunc = "")
    If UBound($aQueue) = 0 Then
        Return 0
    EndIf

    $fClockMs += $fDeltaMs

    Local $iResolved = 0
    While UBound($aQueue) > 0
        If $fClockMs < Int($aQueue[0][$SEQQ_CADENCE_MS]) Then
            Return $iResolved
        EndIf
        If $sBusyFunc <> "" And Call($sBusyFunc) Then
            Return $iResolved
        EndIf

        ; L'entree est SORTIE de la file avant d'etre resolue : sa resolution
        ; peut en enfiler d'autres, que la boucle reprendra au tour suivant.
        Local $aEntry[$SEQQ_COLS]
        __SeqQueue_CopyRow($aQueue, 0, $aEntry)
        __SeqQueue_PopHead($aQueue)
        $fClockMs = 0
        __SeqQueue_Dispatch($aEntry, $sResolveFunc)
        $iResolved += 1
    WEnd

    Return $iResolved
EndFunc

; Resout instantanement toute la file (fermeture / sauvegarde / transition) :
; les effets restants sont appliques dans l'ordre, sans attendre. Renvoie le
; nombre d'entrees resolues.
;
; La boucle exterieure reprend ce qu'une resolution a pu enfiler derriere elle
; (#964) : un souffle d'explosion qui abat un voisin mine enfile le souffle de
; CE voisin, et l'instantane pris plus haut ne le contient pas. Sans elle, la
; reaction en chaine s'arreterait au premier maillon sur une sauvegarde.
Func SeqQueue_Flush(ByRef $aQueue, ByRef $fClockMs, $sResolveFunc)
    Local $iResolved = 0
    While UBound($aQueue) > 0
        Local $aSnapshot = $aQueue
        ReDim $aQueue[0][$SEQQ_COLS]
        $fClockMs = 0
        For $i = 0 To UBound($aSnapshot) - 1
            Local $aEntry[$SEQQ_COLS]
            __SeqQueue_CopyRow($aSnapshot, $i, $aEntry)
            __SeqQueue_Dispatch($aEntry, $sResolveFunc)
            $iResolved += 1
        Next
    WEnd
    Return $iResolved
EndFunc

; --- Interne ----------------------------------------------------------------

Func __SeqQueue_CopyRow(ByRef $aQueue, $iIndex, ByRef $aEntry)
    For $iCol = 0 To $SEQQ_COLS - 1
        $aEntry[$iCol] = $aQueue[$iIndex][$iCol]
    Next
EndFunc

; Consomme la tete puis compacte. Le cout est en O(n) par depilage, tenable aux
; tailles reelles de la file (quelques dizaines d'entrees au plus).
Func __SeqQueue_PopHead(ByRef $aQueue)
    Local $iCount = UBound($aQueue)
    For $i = 1 To $iCount - 1
        For $iCol = 0 To $SEQQ_COLS - 1
            $aQueue[$i - 1][$iCol] = $aQueue[$i][$iCol]
        Next
    Next
    ReDim $aQueue[$iCount - 1][$SEQQ_COLS]
EndFunc

Func __SeqQueue_Dispatch(ByRef $aEntry, $sResolveFunc)
    Call($sResolveFunc, Int($aEntry[$SEQQ_KIND]), $aEntry[$SEQQ_PAYLOAD], Int($aEntry[$SEQQ_STUDENT]), _
            Int($aEntry[$SEQQ_TWINOID]), Int($aEntry[$SEQQ_DURATION]), Int($aEntry[$SEQQ_SOURCE_STATE]), _
            String($aEntry[$SEQQ_STAT]), String($aEntry[$SEQQ_OPERATOR]))
EndFunc

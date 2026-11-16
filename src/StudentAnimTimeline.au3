#include-once

; Coeur de timeline des mises en scene d'attaque d'eleve (US #1006).
;
; POURQUOI CE MODULE : les attaques d'eleves se decrivent en LISTES D'ETAPES
; ("bras croises, puis le SFX, puis on attend 2500 ms, puis les degats tombent").
; Cote prof, TeacherCutscene.au3 sait deja jouer ce genre de partition -- mais il
; est mono-instance et centre sur James : ses etapes deplacent le prof, animent
; ses frames et lisent $g_tScene[$SCENE_PROF_*]. Il n'y avait rien d'equivalent
; cote eleve, d'ou les deux seules attaques mises en scene du jeu, chacune avec
; sa propre machine a etats recopiee a la main.
;
; CE QUE CE MODULE CONNAIT : un curseur, une horloge de pas, et rien d'autre. Il
; ne sait pas ce qu'est un verbe, une pose ou un eleve -- la colonne de nature
; d'une etape lui est OPAQUE, exactement comme $SEQQ_KIND l'est pour
; SequencedQueue.au3. Les verbes du jeu ($SKS_*) vivent dans SkillScore.au3, qui
; joue les partitions des skills de James et des attaques d'eleves (issue #1136).
;
; Ce decoupage n'est pas cosmetique : SkillScore.au3 appelle le rendu, le
; son et les particules, il n'est pas incluable depuis tests\. Le present module,
; lui, ne depend de rien -- meme parti pris que SkillHopCurve.au3, HitTest.au3 et
; SequencedQueue.au3, et donc meme couverture sous CI.
;
; COMMENT UN PAS SE JOUE : a l'entree dans un pas, l'horloge repart de zero et
; $sEnterFunc est appelee une fois (c'est la que le jeu joue le son, pose la
; bouche, lance le Fx). Ensuite $sTickFunc est appelee a chaque frame ; tant
; qu'elle rend faux, le pas retient la timeline. Un pas instantane rend vrai des
; sa premiere interrogation, et le suivant part DANS LA MEME FRAME -- c'est ainsi
; qu'un enchainement "SFX + glow + pose" tombe d'un bloc, sans trois frames
; d'ecart. D'ou la boucle bornee, calquee sur TeacherCutscene_Update.

; Colonnes d'un pas. Les cinq arguments sont libres, leur sens depend du verbe.
; SYNC dit si le pas retient la timeline (1) ou si elle enchaine (0) -- c'est la
; traduction des « (sync) » et « (async) » des specifications d'attaque.
Global Enum $SAT_KIND = 0, $SAT_A1, $SAT_A2, $SAT_A3, $SAT_A4, $SAT_A5, $SAT_SYNC, $SAT_COLS

; Colonnes de l'etat d'une timeline. L'etat est fourni par l'appelant (un simple
; tableau) : le module n'en tient aucun, il peut donc en jouer plusieurs.
Global Enum $SATL_ACTIVE = 0, $SATL_INDEX, $SATL_STEP_MS, $SATL_ENTERED, $SATL_STATE_COLS

; Garde-fou de la boucle d'enchainement. Une partition mal formee (que des pas
; instantanes, aucun terminateur) ferait tourner la frame a l'infini : passe ce
; nombre de pas, on rend la main et la timeline reprend a la frame suivante --
; elle avance donc toujours, sans jamais figer le jeu. Meme valeur que le
; $iSafety de TeacherCutscene_Update.
Global Const $SATL_MAX_STEPS_PER_FRAME = 64

; Prepare (ou remet a neuf) un etat de timeline. Egalement le point d'init d'un
; etat qui vient d'etre declare.
Func SatTimeline_Init(ByRef $aState)
    ReDim $aState[$SATL_STATE_COLS]
    SatTimeline_Stop($aState)
EndFunc

Func SatTimeline_Start(ByRef $aState)
    $aState[$SATL_ACTIVE] = True
    $aState[$SATL_INDEX] = 0
    $aState[$SATL_STEP_MS] = 0
    $aState[$SATL_ENTERED] = False
EndFunc

Func SatTimeline_Stop(ByRef $aState)
    $aState[$SATL_ACTIVE] = False
    $aState[$SATL_INDEX] = -1
    $aState[$SATL_STEP_MS] = 0
    $aState[$SATL_ENTERED] = False
EndFunc

Func SatTimeline_IsActive(ByRef $aState)
    Return ($aState[$SATL_ACTIVE] = True)
EndFunc

; Indice du pas en cours, -1 hors partition.
Func SatTimeline_GetIndex(ByRef $aState)
    Return Int($aState[$SATL_INDEX])
EndFunc

; Millisecondes ecoulees DANS le pas en cours. C'est ce que lit un verbe d'attente.
Func SatTimeline_GetStepMs(ByRef $aState)
    Return $aState[$SATL_STEP_MS]
EndFunc

; Fait avancer la partition de $fDeltaMs et rend le nombre de pas soldes.
;
;   $sEnterFunc($iIndex)              appelee UNE fois, a l'entree dans le pas
;   $sTickFunc($iIndex, $fStepMs)     appelee ensuite ; vrai = pas termine
;
; Les deux sont des NOMS de fonction appeles par Call() -- meme convention que
; $sResolveFunc dans SeqQueue_Update. Une erreur de Call() (nom inexistant) est
; traitee comme un pas termine : la partition avance au lieu de se figer.
;
; Un hook a le droit d'arreter la timeline (SatTimeline_Stop sur l'etat qu'il
; tient) : c'est ainsi que se joue un verbe de fin. L'etat est donc reteste
; apres chaque Call(), sans quoi la boucle continuerait de derouler une
; partition qu'on vient d'abandonner.
Func SatTimeline_Update(ByRef $aState, ByRef $aSteps, $fDeltaMs, $sEnterFunc, $sTickFunc)
    If Not SatTimeline_IsActive($aState) Then Return 0

    ; L'horloge n'avance que dans un pas DEJA entre : un pas aborde cette frame
    ; doit demarrer a zero, pas avec le delta de la frame qui l'a amene.
    If $aState[$SATL_ENTERED] Then
        $aState[$SATL_STEP_MS] += $fDeltaMs
    EndIf

    Local $iResolved = 0
    For $iSafety = 1 To $SATL_MAX_STEPS_PER_FRAME
        Local $iIndex = Int($aState[$SATL_INDEX])
        If $iIndex < 0 Or $iIndex >= UBound($aSteps) Then
            SatTimeline_Stop($aState)
            Return $iResolved
        EndIf

        If Not $aState[$SATL_ENTERED] Then
            $aState[$SATL_ENTERED] = True
            $aState[$SATL_STEP_MS] = 0
            Call($sEnterFunc, $iIndex)
            If Not SatTimeline_IsActive($aState) Then Return $iResolved
        EndIf

        Local $bDone = Call($sTickFunc, $iIndex, $aState[$SATL_STEP_MS])
        If @error Then $bDone = True
        If Not SatTimeline_IsActive($aState) Then Return $iResolved
        If Not $bDone Then Return $iResolved

        $iResolved += 1
        $aState[$SATL_INDEX] = $iIndex + 1
        $aState[$SATL_ENTERED] = False
        $aState[$SATL_STEP_MS] = 0
    Next

    Return $iResolved
EndFunc

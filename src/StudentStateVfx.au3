#include-once

; ============================================================================
; Visuels d'etat des eleves (US #934)
; ----------------------------------------------------------------------------
; Un etat porte peut se voir sur l'eleve : yeux fermes de l'endormi (#818),
; visage vide du KO (#856), bulles du ramollo, tete de bois du mal au crane.
; Chacun de ces visuels etait jusqu'ici cable dans son propre `If`, au fil de
; `Student_GetCurrentEyesId` / `Student_GetCurrentMouthId` ; le 3e et le 4e y
; auraient ajoute autant d'imbrications.
;
; Ils vivent desormais dans UNE table, $STATE_VFX_TABLE, ordonnee par PRIORITE
; DECROISSANTE. Un eleve peut porter plusieurs de ces etats a la fois : la
; priorite se joue TRAIT PAR TRAIT (issue #1284). Pour les yeux comme pour la
; bouche, c'est la premiere ligne portee QUI DIT QUELQUE CHOSE de ce trait qui
; s'applique -- un eleve enerve qui boude a la bouche de l'enerve et les yeux du
; boudeur, comme dans updatePose de l'original (Student.hx l. 690 a 830), ou
; chaque etat reecrit a son tour les seuls traits qu'il porte.
; L'ordre de la table est celui de updatePose, renverse : le DERNIER etat
; applique par l'original est le premier ici. Seule entorse : le KO reste devant
; l'endormi, comme depuis l'US #856.
; Ajouter un etat visuel = ajouter une ligne (et son indice nomme ci-dessous),
; rien d'autre : le rendu du visage comme la passe de particules lisent tous
; deux cette meme table.
;
; Ce qui reste HORS de la table, et pourquoi :
;  - la bulle de sommeil (StudentSleepBubble.au3) et l'aureole du chouchou
;    (PetAureole.au3) sont des SPRITES animes par frame, avec leur propre
;    timeline et leur propre ancrage ; ils gardent leur module. La bulle demande
;    juste a la table si l'endormi est bien le visuel gagnant.
;  - l'aureole du chouchou n'entre pas dans l'ordre de priorite : c'est un
;    marqueur de statut, pas un etat de sante, et il se cumule avec le reste.
;  - les effets TEMPORISES d'un etat (US #1000 : teinte rouge de l'enerve, bond
;    de tete du mort de rire, bruit du criterium ; issue #1284 : bouche qui
;    parle de celui qui discute ou chantonne, etincelles du travail personnel)
;    vivent dans StudentStateFx.au3. Ce qui reste ici est le VISAGE que ces etats
;    portent, seule chose que la table sait decrire : elle dit quel trait
;    s'affiche, pas comment il evolue dans le temps.
;  - la pose d'ecriture (Exercice, Travail personnel) est dans ExerciseWriting.au3,
;    les bras au repos du tetanise dans Student_GetCurrentArmsIndex.
; ============================================================================

; Valeur de colonne « laisse deduire » : la ligne n'impose rien sur ce trait, il
; retombe sur l'expression posee par une animation, puis sur l'etat de jeu de
; l'eleve. Distincte de -1, qui est une valeur PORTEE par la table ($STUDENT_MOUTH_NONE
; = pas de bouche du tout, pour le KO).
Global Const $STATE_VFX_KEEP = -2

; Force du visuel (US #938). Deux etats peuvent porter un visage sans le porter de
; la meme maniere :
;   FORCE   : le visage s'IMPOSE. Meme une expression posee par une animation ne
;             rouvre pas les yeux d'un KO ou d'un endormi.
;   DEFAUT  : le visage remplace seulement le visage AU REPOS de l'eleve. Une
;             expression posee par une animation (Student_SetExpression) reprend
;             la main dessus, et le visage d'etat revient quand elle est levee.
Global Const $STATE_VFX_TIER_FORCE = 0
Global Const $STATE_VFX_TIER_DEFAULT = 1

Global Enum _
        $STATE_VFX_ETAT_ID, _
        $STATE_VFX_EYES, _
        $STATE_VFX_MOUTH, _
        $STATE_VFX_FX_NAME, _
        $STATE_VFX_TIER

; Indices de ligne, pour les modules qui ont besoin de NOMMER un visuel plutot
; que de le lire (cf. SleepBubble_IsVisibleFor). A tenir en phase avec la table.
Global Const $STATE_VFX_ROW_KO = 0
Global Const $STATE_VFX_ROW_ASLEEP = 1
Global Const $STATE_VFX_ROW_DUMB = 2
Global Const $STATE_VFX_ROW_LOST = 3
Global Const $STATE_VFX_ROW_SOFTENED = 4
Global Const $STATE_VFX_ROW_TETANIZED = 5
Global Const $STATE_VFX_ROW_HARMLESS = 6
Global Const $STATE_VFX_ROW_SINGING = 7
Global Const $STATE_VFX_ROW_HOSTILE = 8
Global Const $STATE_VFX_ROW_HEADACHE = 9
Global Const $STATE_VFX_ROW_LAUGHING = 10
Global Const $STATE_VFX_ROW_SULK = 11
Global Const $STATE_VFX_ROW_ANGRY = 12

; L'hostilite n'est pas un etat de la table `etats` mais un drapeau de l'eleve
; (StudentTurn_IsHostile). Elle a pourtant son visuel dans updatePose (yeux 9,
; Student.hx l. 766) et sa place dans l'ordre : cet identifiant fictif lui donne
; une ligne comme les autres.
Global Const $STATE_VFX_ETAT_HOSTILE = -100

; La table. Ordre = priorite : KO > Endormi > Debile > Largue > Ramollo > Tetanise
; > Inoffensif > Chantonne > hostile > Mal au crane > Mort de rire > Boude > Enerve.
; La priorite se joue AVANT la force : un eleve KO et inoffensif retombe sur la
; ligne KO, donc sur un visage impose -- l'inoffensif ne repasse pas derriere.
;   ETAT_ID : etat de la table `etats` qui declenche le visuel
;   EYES    : colonne d'yeux portee, ou $STATE_VFX_KEEP
;   MOUTH   : colonne de bouche portee, ou $STATE_VFX_KEEP
;   FX_NAME : effet de particules reseme en boucle sur la tete, ou "" (aucun)
;   TIER    : $STATE_VFX_TIER_FORCE ou $STATE_VFX_TIER_DEFAULT (cf. ci-dessus)
; Mort de rire et Enerve (US #1000) sont en tier DEFAUT : ce sont des HUMEURS, pas
; des mises hors d'etat comme le KO ou l'endormi -- une animation de skill garde
; la main sur le visage de l'eleve, et l'humeur revient quand elle est levee.
; Leur FX_NAME est vide : la gerbe de l'enerve part UNE fois, a la pose de l'etat
; (StateFx_BeginAngerFlash), la ou la colonne ne sait que rejouer en boucle.
; Lignes de l'issue #1284, valeurs de updatePose : Debile (yeux 14, bouche 7),
; Largue (yeux 10, bouche 6), Boude (yeux 3), hostile (yeux 9) et Chantonne
; (bouche 6, que la bouche qui parle remplace tant que l'eleve est a sa table)
; sont des humeurs ; le Tetanise (yeux 12, pas de bouche) est hors d'etat comme le
; KO. Le mal au crane a les yeux fermes et la bouche 0 de l'original.
Global Const $STATE_VFX_TABLE[13][5] = [ _
        [$STUDENT_ETAT_ID_KO, $STUDENT_EYES_KO, $STUDENT_MOUTH_NONE, "", $STATE_VFX_TIER_FORCE], _
        [$STUDENT_ETAT_ID_ASLEEP, $STUDENT_EYES_ASLEEP, $STATE_VFX_KEEP, "", $STATE_VFX_TIER_FORCE], _
        [$STUDENT_ETAT_ID_DUMB, $STUDENT_EYES_VALIUM, $STUDENT_MOUTH_TIRE_LANGUE, "", $STATE_VFX_TIER_DEFAULT], _
        [$STUDENT_ETAT_ID_LOST, $STUDENT_EYES_ETONNE, $STUDENT_MOUTH_O, "", $STATE_VFX_TIER_DEFAULT], _
        [$STUDENT_ETAT_ID_SOFTENED, $STUDENT_EYES_RAMOLLO, $STUDENT_MOUTH_OH, $TCS_GFX_BUBBLES, $STATE_VFX_TIER_FORCE], _
        [$STUDENT_ETAT_ID_TETANIZED, $STUDENT_EYES_REGARD_OBSEDENT, $STUDENT_MOUTH_NONE, "", $STATE_VFX_TIER_FORCE], _
        [$STUDENT_ETAT_ID_HARMLESS, $STUDENT_EYES_VALIUM, $STUDENT_MOUTH_OUVERTE, "", $STATE_VFX_TIER_DEFAULT], _
        [$STUDENT_ETAT_ID_SINGING, $STATE_VFX_KEEP, $STUDENT_MOUTH_O, "", $STATE_VFX_TIER_DEFAULT], _
        [$STATE_VFX_ETAT_HOSTILE, $STUDENT_EYES_MECHANT, $STATE_VFX_KEEP, "", $STATE_VFX_TIER_DEFAULT], _
        [$STUDENT_ETAT_ID_HEADACHE, $STUDENT_EYES_ASLEEP, $STUDENT_MOUTH_OOH, "", $STATE_VFX_TIER_FORCE], _
        [$STUDENT_ETAT_ID_LAUGHING, $STATE_VFX_KEEP, $STUDENT_MOUTH_OUVERTE, "", $STATE_VFX_TIER_DEFAULT], _
        [$STUDENT_ETAT_ID_SULK, $STUDENT_EYES_RAMOLLO, $STATE_VFX_KEEP, "", $STATE_VFX_TIER_DEFAULT], _
        [$STUDENT_ETAT_ID_ANGRY, $STUDENT_EYES_MECHANT, $STUDENT_MOUTH_TRISTE, "", $STATE_VFX_TIER_DEFAULT]]

; --- Boucle de particules ---------------------------------------------------
; $TCS_GFX_BUBBLES est un BURST : il seme sa gerbe et s'eteint. Un visuel qui
; doit tenir tant que l'etat est porte le rejoue donc en boucle. L'intervalle est
; un peu plus court que la vie des bulles, pour qu'une gerbe reparte avant que la
; precedente ne se soit tout a fait dissipee.
Global Const $STATE_VFX_FX_INTERVAL_MS = 1200
; Decalage de phase par indice d'eleve : deux ramollos voisins ne pulsent pas en
; synchro (meme idee que $SLEEP_BUBBLE_PHASE_STEP_MS).
Global Const $STATE_VFX_FX_PHASE_STEP_MS = 250
; Ancrage de la gerbe, en unites de couche, relatif a l'ancre eleve de Gfx (tete,
; centree horizontalement, cf. $GFX_STUDENT_ANCHOR_OFFSET_*). L'emetteur tire son
; jitter horizontal vers la DROITE seulement (0..$CFG_BUBBLES_JITTER_X) : le
; decalage negatif recentre la gerbe sur la tete.
Global Const $STATE_VFX_FX_OFFSET_X = -4
Global Const $STATE_VFX_FX_OFFSET_Y = -2
; La gerbe rejouee en boucle (les bulles du ramollo, seul FX_NAME de la table)
; part 5 px plus a droite que cet ancrage commun, qui reste celui du flash de
; l'enerve (StateFx_BeginAngerFlash) -- US #1123.
Global Const $STATE_VFX_LOOP_FX_OFFSET_X = $STATE_VFX_FX_OFFSET_X + 5

; Horloge de la boucle, demarree paresseusement au premier passage.
Global $g_hStateVfxTimer = 0
; Date de la prochaine gerbe, par indice d'eleve (ms depuis $g_hStateVfxTimer).
Global $g_aStateVfxNextFxMs[0]

; Ligne de la table par eleve, ou -1 s'il ne porte aucun etat visuel. Memo
; refait d'UN seul balayage de $g_aStudentActiveStates quand la version des
; etats bouge (issue #1031) : StateVfx_GetActiveRow est appelee deux fois par
; eleve et par frame (bouche, yeux) plus une par etat a effet, et chaque appel
; parcourait toute la liste -- O(eleves x etats) par frame, O(etats^2) pour les
; particules. Meme fraicheur que l'index de presence (version + effectif).
Global $g_aStateVfxRowByStudent[0]
; Meme memo, par trait (issue #1284) : la ligne qui donne ses yeux a l'eleve et
; celle qui lui donne sa bouche, -1 quand aucun etat porte ne dit rien du trait.
Global $g_aStateVfxEyesRowByStudent[0]
Global $g_aStateVfxMouthRowByStudent[0]
Global $g_iStateVfxRowVersion = -1
Global $g_iStateVfxRowStudents = -1

Func StateVfx_EnsureRowMemo()
    Local $iStudentCount = UBound($g_aStudents)
    If $g_iStateVfxRowVersion = $g_iStudentStateVersion And $g_iStateVfxRowStudents = $iStudentCount Then
        Return
    EndIf
    $g_iStateVfxRowVersion = $g_iStudentStateVersion
    $g_iStateVfxRowStudents = $iStudentCount

    Local $aRow[$iStudentCount]
    Local $aEyesRow[$iStudentCount]
    Local $aMouthRow[$iStudentCount]
    For $i = 0 To $iStudentCount - 1
        $aRow[$i] = -1
        $aEyesRow[$i] = -1
        $aMouthRow[$i] = -1
    Next
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $iStudent = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        If $iStudent < 0 Or $iStudent >= $iStudentCount Then
            ContinueLoop
        EndIf
        Local $iRow = StateVfx_FindRowForEtat(Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]))
        If $iRow < 0 Then
            ContinueLoop
        EndIf
        StateVfx_OfferRow($aRow, $aEyesRow, $aMouthRow, $iStudent, $iRow)
    Next
    ; L'hostilite n'est pas dans la liste des etats : sa ligne est proposee a part.
    ; StudentTurn_SetHostile perime ce memo comme une mutation d'etat.
    For $i = 0 To $iStudentCount - 1
        If StudentTurn_IsHostile($i) Then
            StateVfx_OfferRow($aRow, $aEyesRow, $aMouthRow, $i, $STATE_VFX_ROW_HOSTILE)
        EndIf
    Next
    $g_aStateVfxRowByStudent = $aRow
    $g_aStateVfxEyesRowByStudent = $aEyesRow
    $g_aStateVfxMouthRowByStudent = $aMouthRow
EndFunc

; Propose une ligne portee par l'eleve aux trois memos. La premiere ligne de la
; table l'emporte (son ordre vaut priorite) : pour le visuel d'ensemble, toute
; ligne compte ; pour un trait, seules comptent celles qui en disent quelque chose.
Func StateVfx_OfferRow(ByRef $aRow, ByRef $aEyesRow, ByRef $aMouthRow, $iStudent, $iRow)
    If $aRow[$iStudent] < 0 Or $iRow < $aRow[$iStudent] Then
        $aRow[$iStudent] = $iRow
    EndIf
    If Int($STATE_VFX_TABLE[$iRow][$STATE_VFX_EYES]) <> $STATE_VFX_KEEP Then
        If $aEyesRow[$iStudent] < 0 Or $iRow < $aEyesRow[$iStudent] Then
            $aEyesRow[$iStudent] = $iRow
        EndIf
    EndIf
    If Int($STATE_VFX_TABLE[$iRow][$STATE_VFX_MOUTH]) <> $STATE_VFX_KEEP Then
        If $aMouthRow[$iStudent] < 0 Or $iRow < $aMouthRow[$iStudent] Then
            $aMouthRow[$iStudent] = $iRow
        EndIf
    EndIf
EndFunc

; Premiere ligne de la table portee par cet eleve, ou -1 s'il ne porte aucun etat
; visuel : son visuel D'ENSEMBLE, ce que demandent la bulle de sommeil et la
; passe de particules. Le visage, lui, se lit trait par trait (ci-dessous).
; Lecture du memo ci-dessus.
Func StateVfx_GetActiveRow($iStudent)
    StateVfx_EnsureRowMemo()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateVfxRowByStudent) Then
        Return -1
    EndIf
    Return $g_aStateVfxRowByStudent[$iStudent]
EndFunc

; Ligne qui donne a cet eleve ses yeux ($STATE_VFX_EYES) ou sa bouche
; ($STATE_VFX_MOUTH), ou -1 (issue #1284). A passer a StateVfx_RowTrait.
Func StateVfx_GetTraitRow($iStudent, $iColumn)
    StateVfx_EnsureRowMemo()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStateVfxEyesRowByStudent) Then
        Return -1
    EndIf
    If $iColumn = $STATE_VFX_EYES Then
        Return $g_aStateVfxEyesRowByStudent[$iStudent]
    EndIf
    Return $g_aStateVfxMouthRowByStudent[$iStudent]
EndFunc

; Ligne de la table portant cet etat, ou -1. Le balayage n'a lieu que sur les
; etats REELLEMENT portes par l'eleve examine (quelques-uns), pas sur tout le
; tableau des etats actifs.
Func StateVfx_FindRowForEtat($iEtatId)
    For $i = 0 To UBound($STATE_VFX_TABLE) - 1
        If Int($STATE_VFX_TABLE[$i][$STATE_VFX_ETAT_ID]) = Int($iEtatId) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Colonne d'yeux / de bouche portee par une ligne de la table, ou $STATE_VFX_KEEP
; quand elle ne dit rien de ce trait A CETTE FORCE-LA (ligne absente, trait laisse
; deduit, ou visuel de l'autre force) -- l'appelant retombe alors sur ses propres
; regles.
;
; La ligne est resolue par l'APPELANT et passee ici (US #938) : le rendu du visage
; interroge le meme visuel deux fois, une fois pour ce qu'il impose et une fois
; pour ce qu'il ne fait que suggerer, de part et d'autre de l'expression posee par
; une animation. Un seul StateVfx_GetActiveRow couvre donc les deux lectures --
; c'est lui qui balaye les etats actifs, et il est appele par eleve et par frame.
Func StateVfx_RowTrait($iRow, $iColumn, $iTier)
    If $iRow < 0 Then
        Return $STATE_VFX_KEEP
    EndIf
    If Int($STATE_VFX_TABLE[$iRow][$STATE_VFX_TIER]) <> Int($iTier) Then
        Return $STATE_VFX_KEEP
    EndIf
    Return Int($STATE_VFX_TABLE[$iRow][$iColumn])
EndFunc

; L'eleve peut-il montrer un visuel d'etat ? Un eleve absent de la salle (retard,
; exclusion, toilettes) n'est de toute facon pas dessine ; un eleve en route vers
; la porte emporterait son effet avec lui.
Func StateVfx_IsVisibleFor($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If Student_IsLate($iStudent) Or Student_IsExcluded($iStudent) Or Student_IsAtToilet($iStudent) Then
        Return False
    EndIf
    Return Not StudentWalk_IsExitRunner($iStudent)
EndFunc

; Passe de particules, appelee une fois par frame apres le tri de profondeur de
; la classe -- comme la bulle de sommeil et l'aureole, l'effet gagne sur les
; tables et n'est jamais cuit dans le composite de la classe (cache #226/#737).
; Un seul balayage des etats actifs : la resolution de priorite (qui en fait un
; second) n'est payee que pour les eleves qui portent justement un etat a effet.
Func StateVfx_DrawParticles()
    Local $iCount = UBound($g_aStudentActiveStates)
    If $iCount = 0 Then
        Return
    EndIf

    If $g_hStateVfxTimer = 0 Then
        $g_hStateVfxTimer = TimerInit()
    EndIf
    Local $fNowMs = TimerDiff($g_hStateVfxTimer)

    For $i = 0 To $iCount - 1
        Local $iRow = StateVfx_FindRowForEtat(Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]))
        If $iRow < 0 Then
            ContinueLoop
        EndIf
        If $STATE_VFX_TABLE[$iRow][$STATE_VFX_FX_NAME] = "" Then
            ContinueLoop
        EndIf
        Local $iStudent = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        ; KO ou endormi, l'eleve ne montre plus cet effet (US #934). Les autres
        ; etats, meme places plus haut dans la table, le laissent jouer : dans
        ; l'original les bulles du ramollo ne dependent d'aucun autre etat.
        Local $iTopRow = StateVfx_GetActiveRow($iStudent)
        If $iTopRow = $STATE_VFX_ROW_KO Or $iTopRow = $STATE_VFX_ROW_ASLEEP Then
            ContinueLoop
        EndIf
        If Not StateVfx_IsVisibleFor($iStudent) Then
            ContinueLoop
        EndIf
        StateVfx_PlayFxIfDue($iStudent, $STATE_VFX_TABLE[$iRow][$STATE_VFX_FX_NAME], $fNowMs)
    Next
EndFunc

; Rejoue le burst quand son intervalle est ecoule. La premiere gerbe d'un eleve
; part a sa phase (indice * $STATE_VFX_FX_PHASE_STEP_MS), les suivantes toutes
; les $STATE_VFX_FX_INTERVAL_MS : un eleve qui vient de prendre l'etat n'attend
; donc jamais plus d'un intervalle, et deux voisins restent decales.
Func StateVfx_PlayFxIfDue($iStudent, $sFxName, $fNowMs)
    If UBound($g_aStateVfxNextFxMs) <= $iStudent Then
        StateVfx_EnsureFxSchedule($fNowMs)
        If UBound($g_aStateVfxNextFxMs) <= $iStudent Then
            Return
        EndIf
    EndIf

    If $fNowMs < $g_aStateVfxNextFxMs[$iStudent] Then
        Return
    EndIf
    $g_aStateVfxNextFxMs[$iStudent] = $fNowMs + $STATE_VFX_FX_INTERVAL_MS
    Gfx_PlayAtStudent($sFxName, $iStudent, $STATE_VFX_LOOP_FX_OFFSET_X, $STATE_VFX_FX_OFFSET_Y)
EndFunc

; Agrandit le calendrier a l'effectif courant, les nouvelles places calees sur la
; phase de leur eleve. Les places deja tenues gardent leur echeance : l'effectif
; ne bouge qu'entre deux cours, jamais en pleine boucle de bulles.
; La phase est repliee sur l'intervalle : sans ce Mod, l'eleve d'indice 20
; attendrait cinq secondes sa premiere gerbe, alors que le decalage ne sert qu'a
; desynchroniser des voisins.
Func StateVfx_EnsureFxSchedule($fNowMs)
    Local $iOld = UBound($g_aStateVfxNextFxMs)
    Local $iNew = UBound($g_aStudents)
    If $iNew <= $iOld Then
        Return
    EndIf

    ReDim $g_aStateVfxNextFxMs[$iNew]
    For $i = $iOld To $iNew - 1
        $g_aStateVfxNextFxMs[$i] = $fNowMs + Mod($i * $STATE_VFX_FX_PHASE_STEP_MS, $STATE_VFX_FX_INTERVAL_MS)
    Next
EndFunc

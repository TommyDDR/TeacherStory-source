#include-once
#include "_assert.au3"

; Filet de securite du registre des mises en scene d'attaque d'eleve (US #1006).
;
; POURQUOI CE TEST EXISTE : meme raison que pour le registre des animations de
; skill (tests\test_skill_anim_registry.au3). Le registre branche ses
; constructeurs de partition par NOM DE FONCTION, appeles par Call(). Or Call()
; sur un nom inexistant retourne "" avec @error = 0xDEAD, sans rien lever, et
; Au3Check, qui ne voit qu'une chaine, ne dit rien non plus.
;
; Une coquille dans StudentAttackAnim_RegisterAll() ferait donc silencieusement
; retomber l'attaque sur la partition generique : elle se jouerait, ses degats
; tomberaient, et RIEN ne signalerait que sa mise en scene dediee a disparu. Le
; garde-fou de StudentAttackAnim_Start est la pour que le jeu ne casse pas ; ce
; test est la pour qu'on l'apprenne.
;
; Le test est STATIQUE : il lit src\ au lieu de l'executer. StudentAttackAnim.au3
; joue des sons, des particules et du rendu, il n'est pas incluable depuis tests\.
;
; Il verifie trois choses :
;   1. chaque constructeur enregistre existe bien dans src\*.au3 ;
;   2. aucun id d'attaque n'est enregistre deux fois (le premier gagnerait au
;      hasard de l'ordre de parcours) ;
;   3. la partition generique -- le filet de TOUTES les attaques sans mise en
;      scene dediee -- existe et applique bien les effets.
;
; Depuis l'US #1008 il verrouille en plus les quatorze mises en scene de voix et
; de mimique : chaque id branche sur son constructeur, chaque id present dans le
; seed, $SATK_RESOLVE en dernier pas, et AU MOINS UN PAS SYNCHRONE par partition
; -- onze des treize n'en ont qu'un, et le perdre remettrait les degats dans la
; frame d'armement. Il surveille aussi que le motif de tap au-dessus d'une tete
; d'eleve reste unique (Teacher_SpawnStudentTapText), la ou quatre sites le
; recopiaient.
;
; Depuis l'US #1009 il verrouille les sept mises en scene a projectile, et surtout
; LE PAS QUI FAIT TOUTE L'US : un $SATK_PROJ synchrone. Sans son Case dans
; TickStep il se termine d'emblee, le $SATK_RESOLVE qui le suit retombe dans la
; frame du lancer, et le prof perd sa vie avant que l'avion ne l'ait touche. Il
; surveille aussi le sentinelle de Gfx_PlayFromTo (une courbure de 0 doit rester
; transmissible, sinon les tirs tendus repassent en cloche en silence) et le
; rangement du penche de tete du lanceur.
;
; Depuis l'US #1010 il verrouille les cinq plus grosses mises en scene, et avec
; elles les trois pieges que ces cinq-la sont seules a poser :
;   - la reaction de James doit etre ATTENDUE (sans quoi le tour suivant lance une
;     cinematique par-dessus la sienne) et il doit RECUPERER son animation, sinon
;     l'etincelle tourne en boucle pour le reste du cours ;
;   - le grand saut rend la main AU SOMMET : son atterrissage vit desormais dans une
;     passe a part, faute de quoi la table de l'eleve reste hors du cache de
;     composite -- un cout de rendu par frame, et l'eleve fige en l'air ;
;   - les teintes des voisins passent par la file sequencee (regle depuis #972), et
;     le noir des effets est un gris de la palette, la composition du moteur etant
;     additive.
;
; Depuis l'US #1019 il verrouille LE CRI D'ATTAQUE, qui n'est plus un pas de
; partition mais le defaut de StudentAttackAnim_Start : ecrit ligne a ligne, il
; manquait a 23 des 26 mises en scene. Le test tient les deux bouts -- le cri part
; bien de _Start pour toute attaque non exemptee, et AUCUNE partition ne le rejoue
; (ce serait deux fois le meme son dans la meme frame). Les exemptions se declarent
; au registre et restent bornees aux deux attaques qui sonnent des la premiere
; frame : le rire de « Rire sardonique » et la sonnerie de « Sonnerie de la mort ».
;
; Depuis l'US #1025 il verrouille L'ETALEMENT D'UNE VOLEE : trois elastiques partis
; dans la meme frame, du meme point vers le meme point et a la meme vitesse, se
; superposent et ne font qu'un trait. L'ecart est porte par le PREREGLAGE et non par
; la partition, il passe par la file sequencee du repo, et le pas synchrone attend
; l'arrivee du DERNIER exemplaire -- sans quoi les degats tombent pendant que deux
; elastiques volent encore. Le test compte aussi les valeurs de chaque ligne de
; prereglage : une ligne qui n'a pas suivi l'ajout d'une colonne est un acces hors
; bornes au premier tir, et Au3Check n'en dit rien.
;
; Depuis l'US #1007 il surveille aussi les VERBES de tete. Ils posent chacun
; quelque chose qui survit au pas (un decalage, un bond, une teinte) : un verbe
; sans Case ne ferait rien du tout, et un verbe sans rangement dans
; StudentAttackAnim_Stop laisserait la tete de l'eleve de travers, enfoncee ou
; coloree pour le reste du cours. Deux oublis muets, invisibles a Au3Check.
;
; Depuis l'issue #1067 il verrouille la chute qui sonne PENDANT le vol des
; projectiles lourds (coupee a l'impact, ou le gros coup prend le relais), le contour
; cuit APRES la pose et le decalage de tete, la rafale de taps eparpillee et les
; regards a droite de « Sonnerie de la mort ».

Func _Test_SatkReadFile($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

Func _Test_SatkReadSources()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then Return ""

    Local $sAll = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        $sAll &= FileRead($sDir & $sFile) & @LF
    WEnd
    FileClose($hSearch)
    Return $sAll
EndFunc

; Corps d'une fonction de StudentAttackAnim.au3, ou vivent ses litteraux.
Func _Test_SatkGetFuncBody($sFuncName)
    Local $sSrc = _Test_SatkReadFile("StudentAttackAnim.au3")
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; LES QUATRE OUBLIS MUETS D'UNE PARTITION, verifies pour une attaque donnee. Ils
; n'ont aucun symptome a la lecture et aucun a la compilation :
;   1. l'id n'est pas enregistre  -> l'attaque retombe sur la partition generique
;      et sa mise en scene disparait sans un mot ;
;   2. l'id n'existe pas au seed  -> le registre ne le trouvera jamais ;
;   3. pas de $SATK_RESOLVE en dernier -> les degats tombent au milieu de la mise
;      en scene, ou une frame trop tard (au filet de Stop) ;
;   4. AUCUN pas synchrone       -> la partition se deroule entierement dans la
;      frame d'armement et remet les degats a l'instant du declenchement : la
;      regression exacte que l'US #1006 a supprimee.
Func _Test_SatkCheckStagedPartition($sBody, $sSchema, $iId, $sFn)
    Local $sStagedId = String($iId)

    _ok(StringRegExp($sBody, 'StudentAttackAnim_Register\(\s*' & $sStagedId & '\s*,\s*"' & $sFn & '"') = 1, _
            "l'attaque " & $sStagedId & " est branchee sur " & $sFn)

    ; Un id fantaisiste s'enregistre sans broncher et ne se joue jamais : la
    ; recherche du registre ne le trouvera simplement pas.
    _ok(StringInStr($sSchema, "student_attacks") > 0 And _
            StringRegExp($sSchema, "VALUES \(" & $sStagedId & ",") = 1, _
            "l'id d'attaque " & $sStagedId & " existe dans le seed de student_attacks")

    Local $sScore = _Test_SatkGetFuncBody($sFn)
    If $sScore = "" Then
        _ok(False, "la partition " & $sFn & " est lisible")
        Return ""
    EndIf

    ; $SATK_RESOLVE present ET en dernier : une partition qui applique ses
    ; effets au milieu les ferait tomber avant la fin de sa mise en scene.
    Local $aScoreVerbs = StringRegExp($sScore, '\[\$SATK_([A-Z_]+)', 3)
    If Not IsArray($aScoreVerbs) Or UBound($aScoreVerbs) = 0 Then
        _ok(False, $sFn & " : aucun verbe lisible dans la partition")
        Return $sScore
    EndIf
    _eq($aScoreVerbs[UBound($aScoreVerbs) - 1], "RESOLVE", _
            $sFn & " : $SATK_RESOLVE est le dernier pas de la partition")

    ; La colonne $SAT_SYNC est la 7e et DERNIERE d'une ligne : un pas
    ; synchrone se lit donc « , 1] » en fin de ligne. Le motif suppose la
    ; convention d'ecriture une-ligne-par-pas de toutes les partitions du
    ; module -- c'est aussi ce qui la maintient.
    _ok(StringRegExp($sScore, '(?m),\s*1\]\s*,?\s*_?\s*\r?$') = 1, _
            $sFn & " : la partition retient la timeline au moins une fois")

    Return $sScore
EndFunc

Func Test_StudentAttackRegistry()
    _Test_Section("Registre des mises en scene d'attaque d'eleve (#1006)")

    Local $sBody = _Test_SatkGetFuncBody("StudentAttackAnim_RegisterAll")
    _ok($sBody <> "", "StudentAttackAnim_RegisterAll() est lisible dans src\StudentAttackAnim.au3")
    If $sBody = "" Then Return

    Local $sSources = _Test_SatkReadSources()
    _ok(StringLen($sSources) > 0, "les sources src\*.au3 sont lisibles")

    ; --- 1. Tout constructeur enregistre designe une fonction qui existe ------
    Local $aCalls = StringRegExp($sBody, 'StudentAttackAnim_Register\(\s*([0-9]+)\s*,\s*"([A-Za-z0-9_]+)"', 3)
    Local $iRegistered = (@error ? 0 : UBound($aCalls) / 2)

    Local $sMissing = ""
    Local $sDuplicated = ""
    Local $mSeenId[]
    For $i = 0 To ($iRegistered * 2) - 1 Step 2
        Local $sId = $aCalls[$i]
        Local $sBuilder = $aCalls[$i + 1]

        If MapExists($mSeenId, $sId) Then
            $sDuplicated &= " " & $sId
        Else
            $mSeenId[$sId] = 1
        EndIf

        If Not StringRegExp($sSources, "(?m)^Func " & $sBuilder & "\(") Then
            $sMissing &= " " & $sBuilder
        EndIf
    Next

    _eq($sMissing, "", "tout constructeur enregistre existe dans src\ (introuvables :" & $sMissing & ")")
    _eq($sDuplicated, "", "aucun id d'attaque n'est enregistre deux fois (doublons :" & $sDuplicated & ")")

    ; --- 2. Le filet generique est en place -----------------------------------
    ; C'est LA garantie que le lot d'attaques est complet : une attaque sans
    ; entree au registre -- il y en a plus de 70 -- doit quand meme etre mise en
    ; scene, et surtout resoudre ses effets.
    _ok(StringRegExp($sSources, "(?m)^Func StudentAttackAnim_BuildGeneric\("), _
            "la partition generique existe")

    Local $sGeneric = _Test_SatkGetFuncBody("StudentAttackAnim_BuildGeneric")
    _ok(StringInStr($sGeneric, "$SATK_RESOLVE") > 0, _
            "la partition generique applique les effets de l'attaque")
    _ok(StringInStr($sGeneric, "$SATK_GLOW") > 0, _
            "la partition generique pose le contour clignotant")

    ; --- 2 ter. Les degats generiques tombent DERRIERE le contour (US #1027) --
    ; La regression surveillee est celle qui a motive l'US : contour asynchrone
    ; plus attente forfaitaire de $SATK_GENERIC_HOLD_MS, soit pres de deux
    ; secondes de vide entre la fin du clignotement rouge et la perte de points de
    ; vie de James. Trois choses la tiennent, et aucune ne se lit a l'oeil dans un
    ; tableau de pas.
    Local $aGenericVerbs = StringRegExp($sGeneric, '\[\$SATK_([A-Z_]+)', 3)
    Local $iGenericSteps = (IsArray($aGenericVerbs) ? UBound($aGenericVerbs) : 0)
    _eq($iGenericSteps, 4, "la partition generique tient en quatre pas")
    If $iGenericSteps = 4 Then
        ; La pose passe DEVANT le contour : elle fixe les bras avant que les
        ; contours ne soient cuits sur la pose du lanceur.
        _eq($aGenericVerbs[0], "POSE", "la partition generique pose l'eleve en premier")
        _eq($aGenericVerbs[1], "GLOW", "le contour clignotant vient juste apres la pose")
        _eq($aGenericVerbs[2], "WAIT", "un battement separe le contour des degats")
        _eq($aGenericVerbs[3], "RESOLVE", "les degats tombent en dernier")
    EndIf

    ; Le contour DOIT etre synchrone -- c'est ce qui fait attendre la fin des
    ; pulsations. Asynchrone, il repasserait devant les degats sans que rien
    ; d'autre ne change dans le fichier.
    _ok(StringRegExp($sGeneric, '(?m)\[\$SATK_GLOW,.*,\s*1\]') = 1, _
            "le contour de la partition generique retient la timeline")

    ; Le battement est la valeur canonique du repo entre un effet et la perte
    ; qu'il annonce, et le forfait de 2500 ms a bien quitte la partition
    ; generique (il reste le temps de tenue des mises en scene enregistrees).
    _ok(StringRegExp($sGeneric, '\[\$SATK_WAIT,\s*\$ATTACK_FX_TO_LOSS_MS') = 1, _
            "le battement generique vaut $ATTACK_FX_TO_LOSS_MS")
    _ok(StringInStr($sGeneric, "$SATK_GENERIC_HOLD_MS") = 0, _
            "la partition generique n'attend plus $SATK_GENERIC_HOLD_MS")

    ; --- 2 quater. Le contour est cuit sur la pose du lanceur (issue #1029) -----
    ; « La pose passe devant le contour » ne suffit pas : Student_SetExpression ne
    ; fait que NOTER les bras, le composite haut n'est recuit qu'au rendu. Cuit
    ; avant ce recuit, le contour partait de la silhouette perimee, puis le rendu
    ; voyait le changement de bras, recuisait les glows standard et JETAIT le
    ; contour d'attaque -- plus rien de dessine, sauf pour les eleves deja bras
    ; croises par l'ennui. L'armement doit donc recuire les composites AVANT de
    ; cuire le contour, le bas d'abord (regle de Student_EnsureCompositeLower).
    Local $sBeginGlow = _Test_SatkGetFuncBody("StudentAttackAnim_BeginGlow")
    _ok($sBeginGlow <> "", "StudentAttackAnim_BeginGlow() est lisible")
    Local $iEnsureLower = StringInStr($sBeginGlow, "Student_EnsureCompositeLower($iStudent)")
    Local $iEnsureUpper = StringInStr($sBeginGlow, "Student_EnsureCompositeUpper($iStudent)")
    Local $iBakeGlow = StringInStr($sBeginGlow, "Student_EnsureAttackGlowBitmap($iStudent")
    _ok($iEnsureLower > 0, "l'armement du contour recuit le composite bas du lanceur")
    _ok($iEnsureUpper > 0, "l'armement du contour recuit le composite haut du lanceur")
    _ok($iBakeGlow > 0, "l'armement du contour cuit le bitmap de contour")
    _ok($iEnsureLower > 0 And $iEnsureUpper > $iEnsureLower, _
            "le composite bas est recuit avant le haut")
    _ok($iEnsureUpper > 0 And $iBakeGlow > $iEnsureUpper, _
            "le contour est cuit APRES le recuit des composites")
    ; --- 2 bis. Le cri d'attaque est un defaut, pas un pas de partition -------
    ; La regression que ce bloc surveille est celle qui a motive l'US #1019 : le
    ; cri etait ecrit ligne a ligne dans les partitions, et 23 des 26 mises en
    ; scene l'avaient oublie. Il part maintenant de StudentAttackAnim_Start, et
    ; une partition ne peut plus demarrer en silence par omission.
    Local $sStart = _Test_SatkGetFuncBody("StudentAttackAnim_Start")
    _ok($sStart <> "", "StudentAttackAnim_Start() est lisible")
    _ok(StringInStr($sStart, "Sound_PlaySfx($SATK_ATTACK_SFX)") > 0, _
            "StudentAttackAnim_Start joue le cri d'attaque commun")
    _ok(StringInStr($sStart, "StudentAttackAnim_HasOwnStartSfx($iAttackId)") > 0, _
            "le cri est garde par l'exemption du registre")

    ; Le cri est joue APRES la garde d'eleve invalide : ce chemin resout les
    ; effets sans rien mettre en scene, il ne doit pas crier.
    Local $iGuard = StringInStr($sStart, "StudentAttacks_ResolveEffects", 1)
    Local $iCry = StringInStr($sStart, "Sound_PlaySfx($SATK_ATTACK_SFX)", 1)
    _ok($iGuard > 0 And $iCry > $iGuard, _
            "le cri ne part pas sur le chemin de l'eleve invalide")

    ; Aucune partition ne rejoue le cri : ce serait deux fois le meme son dans la
    ; meme frame. La constante ne vit plus que dans sa declaration et dans _Start.
    Local $sDoubled = ""
    For $i = 0 To ($iRegistered * 2) - 1 Step 2
        Local $sCryBody = _Test_SatkGetFuncBody($aCalls[$i + 1])
        If StringInStr($sCryBody, "$SATK_ATTACK_SFX") > 0 Then $sDoubled &= " " & $aCalls[$i + 1]
    Next
    If StringInStr($sGeneric, "$SATK_ATTACK_SFX") > 0 Then $sDoubled &= " StudentAttackAnim_BuildGeneric"
    _eq($sDoubled, "", "aucune partition ne rejoue le cri d'attaque (doublons :" & $sDoubled & ")")

    ; Les deux seules exemptees, et leur son propre. Le troisieme argument est ce
    ; qui prive du cri : la liste des lignes qui le passent doit rester ces deux-la.
    Local $aExempt = StringRegExp($sBody, _
            'StudentAttackAnim_Register\(\s*([0-9]+)\s*,\s*"[A-Za-z0-9_]+"\s*,\s*True\s*\)', 3)
    Local $sExempt = ""
    If IsArray($aExempt) Then
        For $i = 0 To UBound($aExempt) - 1
            $sExempt &= ($sExempt = "" ? "" : ",") & $aExempt[$i]
        Next
    EndIf
    _eq($sExempt, "71,75", _
            "seules Rire sardonique (71) et Sonnerie de la mort (75) sont exemptees du cri")
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_BuildSnigger"), "$SATK_SFX_LAUGH") > 0, _
            "Rire sardonique porte bien son propre son")
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_BuildPhoneRing"), "$SATK_SFX_RINGTONE") > 0, _
            "Sonnerie de la mort porte bien son propre son")

    ; « Raclement de chaise » commence par un $SATK_SFX et n'est PAS exemptee :
    ; c'est le cas qui interdit de deduire l'exemption du premier pas.
    _ok(StringRegExp($sBody, 'StudentAttackAnim_Register\(67,\s*"[A-Za-z0-9_]+"\)'), _
            "Raclement de chaise garde le cri malgre son propre son")

    _ok(StringInStr($sSources, "$SATK_ATTACK_SFX = ""assets/sounds/sfx/25__SFX_studentAttack.wav""") > 0, _
            "le cri d'attaque pointe 25__SFX_studentAttack.wav")

    ; --- 3. Les effets ne sont plus appliques au declenchement -----------------
    ; La regression que ce test surveille : quelqu'un remet un appel direct aux
    ; effets dans StudentAttacks_ApplyAttack, et les degats retombent d'un coup
    ; a l'armement -- l'avion en papier blesse le prof avant de decoller.
    Local $sLogic = _Test_SatkReadFile("StudentAttacksLogic.au3")
    Local $iApply = StringInStr($sLogic, "Func StudentAttacks_ApplyAttack(", 1)
    Local $iApplyEnd = StringInStr($sLogic, @LF & "EndFunc", 1, 1, $iApply)
    Local $sApply = ($iApply > 0 And $iApplyEnd > 0) ? StringMid($sLogic, $iApply, $iApplyEnd - $iApply) : ""
    _ok($sApply <> "", "StudentAttacks_ApplyAttack() est lisible")
    _ok(StringInStr($sApply, "StudentAttacks_ApplySimpleEffects") = 0, _
            "StudentAttacks_ApplyAttack n'applique plus les effets elle-meme")
    _ok(StringInStr($sApply, "StudentAttackAnim_Start") > 0, _
            "StudentAttacks_ApplyAttack lance la mise en scene")

    ; --- 4. La mise en scene retient bien la phase des eleves -----------------
    ; Sans cette garde, le tour suivant part par-dessus la partition en cours et
    ; la solde a sa place : deux ripostes tombent en une.
    _ok(StringInStr($sLogic, "StudentAttackAnim_IsActive()") > 0, _
            "StudentAttacks_HasPendingAnimations attend la fin de la mise en scene")

    ; --- 5. Les verbes de tete sont interpretes (US #1007) --------------------
    Local $sEnter = _Test_SatkGetFuncBody("StudentAttackAnim_EnterStep")
    _ok($sEnter <> "", "StudentAttackAnim_EnterStep() est lisible")
    Local $aVerbs[3] = ["$SATK_HEAD_OFFSET", "$SATK_HEAD_BOB", "$SATK_HEAD_TINT"]
    For $i = 0 To UBound($aVerbs) - 1
        _ok(StringInStr($sEnter, "Case " & $aVerbs[$i]) > 0, _
                "le verbe " & $aVerbs[$i] & " a bien un Case a l'entree du pas")
    Next

    ; Les deux verbes qui peuvent retenir la partition doivent savoir dire quand
    ; ils ont fini, sinon un pas synchrone se termine d'emblee sans rien attendre.
    Local $sTick = _Test_SatkGetFuncBody("StudentAttackAnim_TickStep")
    _ok($sTick <> "", "StudentAttackAnim_TickStep() est lisible")
    _ok(StringInStr($sTick, "Case $SATK_HEAD_BOB") > 0, _
            "un $SATK_HEAD_BOB synchrone attend la fin des bonds")
    _ok(StringInStr($sTick, "Case $SATK_HEAD_TINT") > 0, _
            "un $SATK_HEAD_TINT synchrone attend la fin de la teinte")

    ; --- 6. Rien de ce que pose la tete ne survit a la partition --------------
    ; LE test anti-residu : ces trois rangements sont ce qui separe une mise en
    ; scene d'une tete definitivement de travers.
    Local $sStop = _Test_SatkGetFuncBody("StudentAttackAnim_Stop")
    _ok($sStop <> "", "StudentAttackAnim_Stop() est lisible")
    _ok(StringInStr($sStop, "Student_ClearExpression") > 0, _
            "Stop rend son visage a l'eleve (bouche cachee comprise)")
    _ok(StringInStr($sStop, "Student_SetHeadOffset") > 0, _
            "Stop remet la tete de l'eleve a sa place")
    _ok(StringInStr($sStop, "StudentAttackAnim_ClearBob") > 0, _
            "Stop arrete le bond de tete et rend la main a la passe des etats")

    ; Le bond doit rendre la main APRES avoir remis la tete a 0 : dans l'autre
    ; ordre, la passe des etats peut reecrire le bond avant qu'il ne soit efface.
    Local $sClearBob = _Test_SatkGetFuncBody("StudentAttackAnim_ClearBob")
    _ok($sClearBob <> "", "StudentAttackAnim_ClearBob() est lisible")
    Local $iSetZero = StringInStr($sClearBob, "Student_SetHeadBobY")
    Local $iRelease = StringInStr($sClearBob, "StateFx_SetBobOwnedByAnim")
    _ok($iSetZero > 0 And $iRelease > $iSetZero, _
            "ClearBob remet la tete a sa place avant de rendre la main")

    ; La garde elle-meme : sans elle, la passe des etats remet le bond a 0 chaque
    ; frame et la mise en scene ne se voit jamais.
    Local $sStateFx = _Test_SatkReadFile("StudentStateFx.au3")
    Local $iBobFunc = StringInStr($sStateFx, "Func StateFx_UpdateLaughBob(", 1)
    Local $iBobEnd = StringInStr($sStateFx, @LF & "EndFunc", 1, 1, $iBobFunc)
    Local $sBobFunc = ($iBobFunc > 0 And $iBobEnd > 0) ? StringMid($sStateFx, $iBobFunc, $iBobEnd - $iBobFunc) : ""
    _ok($sBobFunc <> "", "StateFx_UpdateLaughBob() est lisible")
    _ok(StringInStr($sBobFunc, "$g_aStateFxBobAnimOwned") > 0, _
            "la passe du rire laisse le bond tenu par une animation tranquille")

    ; --- 7. Les 14 mises en scene de voix et de mimique (US #1008) -------------
    ; Les quatre oublis muets d'une partition, verifies un a un par
    ; _Test_SatkCheckStagedPartition. Onze des treize partitions de ce lot n'ont
    ; qu'un seul pas synchrone : le filet n'est pas theorique.
    Local $aStaged[14][2] = [ _
            [5, "StudentAttackAnim_BuildYawn"], _
            [13, "StudentAttackAnim_BuildInvisibility"], _
            [14, "StudentAttackAnim_BuildWhisper"], _
            [31, "StudentAttackAnim_BuildAsleep"], _
            [33, "StudentAttackAnim_BuildBoredom"], _
            [34, "StudentAttackAnim_BuildBoredom"], _
            [36, "StudentAttackAnim_BuildHum"], _
            [38, "StudentAttackAnim_BuildGrimace"], _
            [40, "StudentAttackAnim_BuildInsult"], _
            [44, "StudentAttackAnim_BuildLost"], _
            [67, "StudentAttackAnim_BuildChairScrape"], _
            [70, "StudentAttackAnim_BuildStare"], _
            [71, "StudentAttackAnim_BuildSnigger"], _
            [75, "StudentAttackAnim_BuildPhoneRing"] _
            ]

    Local $sSchema = _Test_SatkReadFile("SaveSchema.au3")
    _ok(StringLen($sSchema) > 0, "le seed de src\SaveSchema.au3 est lisible")

    For $i = 0 To UBound($aStaged) - 1
        _Test_SatkCheckStagedPartition($sBody, $sSchema, $aStaged[$i][0], $aStaged[$i][1])
    Next

    ; --- 7 bis. « Mort de rire » n'a AUCUNE mise en scene (issue #1045) --------
    ; L'etat pose porte deja son visuel (bond de tete, US #1000). L'attaque ne doit
    ; jouer ni la generique (pose, contour rouge, attente) ni une dediee : sa
    ; partition se reduit a $SATK_RESOLVE. Elle n'est PAS passee par
    ; _Test_SatkCheckStagedPartition : la resolution dans la frame d'armement est
    ; ici le comportement voulu, le filet du pas synchrone ne la concerne pas.
    _ok(StringRegExp($sBody, 'StudentAttackAnim_Register\(\s*50\s*,\s*"StudentAttackAnim_BuildNone"\s*\)') = 1, _
            "Mort de rire (50) est branchee sur StudentAttackAnim_BuildNone, sans exemption du cri")
    _ok(StringRegExp($sSchema, "VALUES \(50,") = 1, _
            "l'id d'attaque 50 existe dans le seed de student_attacks")
    Local $sNone = _Test_SatkGetFuncBody("StudentAttackAnim_BuildNone")
    _ok($sNone <> "", "StudentAttackAnim_BuildNone() est lisible")
    Local $aNoneVerbs = StringRegExp($sNone, '\[\$SATK_([A-Z_]+)', 3)
    _ok(IsArray($aNoneVerbs) And UBound($aNoneVerbs) = 1 And $aNoneVerbs[0] = "RESOLVE", _
            "la partition vide ne contient que $SATK_RESOLVE")
    _ok(StringInStr($sNone, "$SATK_POSE") = 0 And StringInStr($sNone, "$SATK_GLOW") = 0 _
            And StringInStr($sNone, "$SATK_WAIT") = 0 And StringInStr($sNone, "$SATK_SFX") = 0, _
            "la partition vide ne pose ni bras, ni bouche, ni contour, ni attente, ni son")

    ; --- 7 ter. « Bruit strident » : tremblement et texte flottant (issue #1047) --
    ; Le pas synchrone est le texte flottant lui-meme, et il rend la main au DEBUT
    ; de sa remontee : le rire et les degats tombent quand le cri s'en va. Perdre
    ; son Case dans TickStep le rendrait instantane -- le rire et $SATK_RESOLVE
    ; retomberaient dans la frame du cri.
    Local $sNoise = _Test_SatkCheckStagedPartition($sBody, $sSchema, 11, "StudentAttackAnim_BuildHorribleNoise")
    _ok(StringInStr($sEnter, "Case $SATK_FLOAT_TEXT") > 0, _
            "le verbe $SATK_FLOAT_TEXT a bien un Case a l'entree du pas")
    _ok(StringInStr($sTick, "Case $SATK_FLOAT_TEXT") > 0, _
            "un $SATK_FLOAT_TEXT synchrone attend le debut de la remontee du texte")
    _ok(StringRegExp($sNoise, '\[\$SATK_FLOAT_TEXT,\s*"S_HorribleNoise"[^\]]*,\s*1\]') = 1, _
            "le cri « S_HorribleNoise » est le pas synchrone de Bruit strident")
    ; L'ordre est l'US : l'attente d'une seconde, le tremblement, le bruit strident
    ; et le cri, puis le rire et les degats -- dans cet ordre.
    Local $aNoiseVerbs = StringRegExp($sNoise, '\[\$SATK_([A-Z_]+)', 3)
    _ok(IsArray($aNoiseVerbs) And UBound($aNoiseVerbs) = 7 _
            And $aNoiseVerbs[0] = "POSE" And $aNoiseVerbs[1] = "WAIT" And $aNoiseVerbs[2] = "SHAKE" _
            And $aNoiseVerbs[3] = "SFX" And $aNoiseVerbs[4] = "FLOAT_TEXT" And $aNoiseVerbs[5] = "SFX" _
            And $aNoiseVerbs[6] = "RESOLVE", _
            "Bruit strident : pose, attente, tremblement, bruit, cri, rire, degats")
    _ok(StringInStr($sNoise, "$SATK_SFX_NOISE") > 0 And StringInStr($sNoise, "$SATK_SFX_LAUGH_MEAN") > 0, _
            "Bruit strident joue le bruit strident puis le rire")
    _ok(StringInStr($sNoise, "$SATK_GAS_SHAKE_OSCILLATIONS") > 0, _
            "l'ecran tremble trois fois, comme pour le gaz hilarant")
    ; Le semeur du texte est celui de « Dégâts X2 !! », avec la tenue et l'entree en
    ; fondu : c'est ce qui distingue ce texte d'un tap.
    Local $sFloat = _Test_SatkGetFuncBody("StudentAttackAnim_FloatText")
    _ok(StringInStr($sFloat, "Student_ShowFloatingText") > 0 And StringInStr($sFloat, "$SATK_FLOAT_HOLD_MS") > 0, _
            "le texte flottant passe par Student_ShowFloatingText avec sa tenue")

    ; --- 8. Alternance de bouche et coupure de son (US #1008) -----------------
    _ok(StringInStr($sEnter, "Case $SATK_MOUTH_LOOP") > 0, _
            "le verbe $SATK_MOUTH_LOOP a bien un Case a l'entree du pas")
    _ok(StringInStr($sEnter, "Case $SATK_SFX_STOP") > 0, _
            "le verbe $SATK_SFX_STOP a bien un Case a l'entree du pas")

    ; Comme le decalage de tete : le pilote a son horloge propre et survit au pas.
    ; Sans ce rangement il reecrirait la bouche de l'eleve pour le reste du cours.
    _ok(StringInStr($sStop, "StudentAttackAnim_ClearMouthLoop") > 0, _
            "Stop coupe l'alternance de bouche")

    ; L'horloge propre, justement : la mise a jour doit tomber AVANT la garde
    ; d'activite de la timeline, sinon la bouche se figerait des la fin du pas.
    Local $sUpdate = _Test_SatkGetFuncBody("StudentAttackAnim_Update")
    _ok($sUpdate <> "", "StudentAttackAnim_Update() est lisible")
    Local $iMouthTick = StringInStr($sUpdate, "StudentAttackAnim_UpdateMouthLoop")
    Local $iActiveGate = StringInStr($sUpdate, "If Not SatTimeline_IsActive")
    _ok($iMouthTick > 0 And $iActiveGate > $iMouthTick, _
            "l'alternance de bouche avance sur son horloge propre, hors partition")

    ; Le pilote n'ecrit QUE la bouche : c'est ce qui rend impossible la bascule de
    ; bras -- et donc les trois convolutions de contour -- toutes les 150 ms.
    Local $sMouthTick = _Test_SatkGetFuncBody("StudentAttackAnim_UpdateMouthLoop")
    _ok($sMouthTick <> "", "StudentAttackAnim_UpdateMouthLoop() est lisible")
    _ok(StringInStr($sMouthTick, "Student_SetExpressionMouth") > 0 And _
            StringInStr($sMouthTick, "Student_SetExpression(") = 0, _
            "l'alternance ne touche que la bouche, jamais les bras")

    ; Une pose qui NOMME une bouche doit reprendre la main sur l'alternance,
    ; sinon la boucle la reecrit a la frame suivante et la pose ne se voit pas.
    _ok(StringInStr($sEnter, "StudentAttackAnim_ClearMouthLoop") > 0, _
            "une pose qui nomme une bouche coupe l'alternance en cours")

    ; « Sonnerie de la mort » est la seule attaque dont le son (10,1 s) est plus
    ; long que sa mise en scene : sans la coupure il sonne par-dessus le tour
    ; suivant, et « Mode silencieux » devient un mensonge a l'ecran.
    Local $sPhone = _Test_SatkGetFuncBody("StudentAttackAnim_BuildPhoneRing")
    _ok(StringInStr($sPhone, "$SATK_SFX_STOP, $SATK_SFX_RINGTONE") > 0, _
            "« Sonnerie de la mort » coupe sa sonnerie avant de rendre la main")

    ; Le motif de tap au-dessus d'une tete d'eleve est desormais UNIQUE : quatre
    ; sites le recopiaient, dont deux sans garde de borne sur l'eleve.
    Local $sTeacher = _Test_SatkReadFile("TeacherLogic.au3")
    _ok(StringRegExp($sTeacher, "(?m)^Func Teacher_SpawnStudentTapText\("), _
            "le helper de tap au-dessus d'un eleve existe")
    Local $aTapSites[4] = ["StateEngine.au3", "StudentStateFx.au3", "ClassroomObject.au3", "StudentAttackAnim.au3"]
    For $i = 0 To UBound($aTapSites) - 1
        Local $sSite = _Test_SatkReadFile($aTapSites[$i])
        _ok(StringInStr($sSite, "Teacher_SpawnStudentTapText") > 0, _
                $aTapSites[$i] & " passe par le helper de tap partage")
        ; Le calcul d'ancrage, lui, ne doit plus vivre que dans le helper : c'est
        ; le morceau qui divergeait (un site visait le centre du composite, les
        ; trois autres 1 px monde a sa gauche).
        _ok(StringInStr($sSite, "Render_ScaledOffset($STUDENT_COMPOSITE_TOP)") = 0, _
                $aTapSites[$i] & " ne recalcule plus l'ancrage du tap")
    Next

    ; --- 9. Les 7 mises en scene a projectile (US #1009) ----------------------
    ; Memes quatre oublis muets que le lot precedent, plus ceux qui sont propres
    ; au projectile et verifies plus bas.
    Local $aProjStaged[7][2] = [ _
            [3, "StudentAttackAnim_BuildPaperPlane"], _
            [10, "StudentAttackAnim_BuildPaperPellet"], _
            [30, "StudentAttackAnim_BuildRubberBand"], _
            [43, "StudentAttackAnim_BuildSlingshot"], _
            [57, "StudentAttackAnim_BuildCobblestone"], _
            [62, "StudentAttackAnim_BuildSpit"], _
            [65, "StudentAttackAnim_BuildThumbtacks"] _
            ]

    ; Prereglage nomme par chaque partition, pour les deux verifications qui
    ; suivent (unicite, et rangement du penche de tete).
    Local $mProjPresetUsed[]
    For $i = 0 To UBound($aProjStaged) - 1
        Local $sProjFn = $aProjStaged[$i][1]
        Local $sProjScore = _Test_SatkCheckStagedPartition($sBody, $sSchema, $aProjStaged[$i][0], $sProjFn)
        If $sProjScore = "" Then ContinueLoop

        Local $aUsed = StringRegExp($sProjScore, '\[\$SATK_PROJ,\s*\$(SATK_PROJ_[A-Z]+)', 3)
        If Not IsArray($aUsed) Then
            ; « Punaises » ne lance rien : ses punaises visent une chaise, pas
            ; James. C'est la SEULE des sept a n'avoir aucun $SATK_PROJ, et la
            ; seule pour qui c'est normal.
            _eq($sProjFn, "StudentAttackAnim_BuildThumbtacks", _
                    $sProjFn & " : une partition a projectile porte un pas $SATK_PROJ")
            ContinueLoop
        EndIf

        ; DEUX prereglages identiques dans deux partitions, c'est un copier-coller
        ; oublie : les deux attaques lanceraient le meme projectile, de la meme
        ; couleur et de la meme taille, et rien ne le dirait.
        _ok(Not MapExists($mProjPresetUsed, $aUsed[0]), _
                $sProjFn & " : le prereglage $" & $aUsed[0] & " n'est utilise que par elle")
        $mProjPresetUsed[$aUsed[0]] = 1

        ; LE PENCHE DU LANCEUR DOIT SE RANGER AVANT L'IMPACT. Le rangement de
        ; StudentAttackAnim_Stop tombe apres $SATK_RESOLVE : sans la ligne
        ; $SATK_HEAD_OFFSET(0, 0) posee entre le vol et les degats, l'eleve reste
        ; penche pendant que le prof encaisse.
        Local $iThrow = StringInStr($sProjScore, "[$SATK_PROJ,")
        Local $iUnlean = StringInStr($sProjScore, "[$SATK_HEAD_OFFSET, 0, 0")
        _ok($iThrow > 0 And $iUnlean > $iThrow, _
                $sProjFn & " : la tete du lanceur se redresse apres le vol")
    Next

    ; Les trois verbes de l'US doivent etre interpretes : sans Case, un pas ne
    ; fait rien du tout et la partition se joue amputee, sans un mot.
    Local $aProjVerbs[3] = ["$SATK_PROJ", "$SATK_FX_SCREEN", "$SATK_FX_TEACHER"]
    For $i = 0 To UBound($aProjVerbs) - 1
        _ok(StringInStr($sEnter, "Case " & $aProjVerbs[$i]) > 0, _
                "le verbe " & $aProjVerbs[$i] & " a bien un Case a l'entree du pas")
    Next

    ; ET LE PLUS IMPORTANT DE L'US : sans Case dans TickStep, un $SATK_PROJ
    ; synchrone se termine d'emblee, le $SATK_RESOLVE qui le suit tombe dans la
    ; frame du LANCER, et le prof perd sa vie avant que le projectile ne l'ait
    ; touche -- precisement ce que ces sept mises en scene existent pour corriger.
    _ok(StringInStr($sTick, "Case $SATK_PROJ") > 0, _
            "un $SATK_PROJ synchrone attend l'impact du projectile")

    ; L'avion en papier a son horloge propre (un sprite, pas un effet du moteur) :
    ; sur un chemin d'abandon il resterait fige en plein vol au-dessus de la classe.
    _ok(StringInStr($sStop, "StudentPaperPlane_Reset") > 0, _
            "Stop fait disparaitre l'avion en papier en vol")

    ; La table des prereglages doit avoir AUTANT DE LIGNES que l'enumeration
    ; compte d'entrees : une ligne manquante est un acces hors bornes au runtime,
    ; qu'Au3Check ne voit pas (l'enum lui donne un entier parfaitement valide).
    Local $sAnim = _Test_SatkReadFile("StudentAttackAnim.au3")
    Local $iEnumStart = StringInStr($sAnim, "Global Enum $SATK_PROJ_PLANE", 1)
    Local $iEnumEnd = StringInStr($sAnim, "$SATK_PROJ_PRESET_COUNT", 1, 1, $iEnumStart)
    Local $sPresetEnum = ($iEnumStart > 0 And $iEnumEnd > $iEnumStart) _
            ? StringMid($sAnim, $iEnumStart, $iEnumEnd - $iEnumStart) : ""
    _ok($sPresetEnum <> "", "l'enumeration des prereglages de projectile est lisible")

    Local $aPresetNames = StringRegExp($sPresetEnum, '\$SATK_PROJ_[A-Z]+', 3)
    Local $iPresetNames = (IsArray($aPresetNames) ? UBound($aPresetNames) : 0)
    Local $aPresetRows = StringRegExp($sAnim, '\[\$SATK_PROJ_KIND_[A-Z]+,', 3)
    Local $iPresetRows = (IsArray($aPresetRows) ? UBound($aPresetRows) : 0)
    _eq($iPresetRows, $iPresetNames, _
            "la table des prereglages a une ligne par prereglage enumere")

    ; Chaque projectile du moteur doit repartir avec ses debris d'impact : c'est le
    ; seul effet que le moteur sait poser tout seul sur la mort d'un projectile.
    ; Le cablage vit dans le TIR (US #1025) : c'est le point de passage unique des
    ; exemplaires, celui qui part tout de suite comme ceux que la file retient.
    Local $sBegin = _Test_SatkGetFuncBody("StudentAttackAnim_BeginProjectile")
    _ok($sBegin <> "", "StudentAttackAnim_BeginProjectile() est lisible")
    Local $sFire = _Test_SatkGetFuncBody("StudentAttackAnim_FireProjObject")
    _ok($sFire <> "", "StudentAttackAnim_FireProjObject() est lisible")
    _ok(StringInStr($sFire, "Projectile_SetEnd") > 0 And _
            StringInStr($sFire, "$PRJ_END_PROJHIT") > 0, _
            "un projectile lance emporte son animation d'impact")

    ; --- 10. Ce que le dispatcher devait apprendre (US #1009) ------------------
    ; LE SENTINELLE DE Gfx_PlayFromTo. Tant que ses parametres de queue valaient 0
    ; et etaient testes `<= 0`, une courbure de 0 -- la trajectoire TENDUE du
    ; lance-pierre et de l'elastique -- etait impossible a passer : le defaut de
    ; demo revenait a la place, et les deux tirs partaient en cloche sans que rien
    ; ne le signale.
    Local $sGfx = _Test_SatkReadFile("Gfx.au3")
    Local $iFromTo = StringInStr($sGfx, "Func Gfx_PlayFromTo(", 1)
    Local $iFromToEnd = StringInStr($sGfx, @LF & "EndFunc", 1, 1, $iFromTo)
    Local $sFromTo = ($iFromTo > 0 And $iFromToEnd > $iFromTo) _
            ? StringMid($sGfx, $iFromTo, $iFromToEnd - $iFromTo) : ""
    _ok($sFromTo <> "", "Gfx_PlayFromTo() est lisible")
    _ok(StringInStr($sFromTo, "$fCurve = -1") > 0, _
            "Gfx_PlayFromTo prend -1 comme sentinelle, pas 0")
    _ok(StringInStr($sFromTo, "If $fCurve <= 0") = 0 And _
            StringInStr($sFromTo, "If $fCurve < 0") > 0, _
            "une courbure de 0 (trajectoire tendue) traverse le dispatcher")

    ; Le compte de points, lui, n'etait pas transmis du tout : les sept postillons
    ; d'un eternuement sortaient a trente, le defaut du source.
    _ok(StringRegExp($sFromTo, 'Fx_ProjDots\([^)]*\$iParam') = 1, _
            "Gfx_PlayFromTo transmet le nombre de points a Fx_ProjDots")

    ; L'ancre de James est desormais UNE fonction : six modules la recalculaient.
    _ok(StringRegExp($sGfx, "(?m)^Func Gfx_GetTeacherAnchorPoint\("), _
            "le point d'arrivee d'un projectile visant James est un helper")

    ; Le temps de vol vit dans le moteur, la ou vit le +1 de sa boucle : la mise
    ; en scene des attaques et le rappel a l'ordre s'en servent tous les deux.
    Local $sProjectile = FileRead(@ScriptDir & "\..\src\gfx\Projectile.au3")
    _ok(StringRegExp($sProjectile, "(?m)^Func Projectile_EstimateFlightMs\("), _
            "l'estimation du temps de vol est mutualisee dans le moteur")
    Local $sRecall = _Test_SatkReadFile("SkillScore.au3")
    _ok(StringInStr($sRecall, "Projectile_EstimateFlightMs") > 0, _
            "le projectile des partitions de James delegue son temps de vol au moteur")

    ; --- 11. Les 5 grosses mises en scene (US #1010) ---------------------------
    ; Memes quatre oublis muets que les deux lots precedents.
    Local $aBigStaged[5][2] = [ _
            [25, "StudentAttackAnim_BuildDemotivation"], _
            [28, "StudentAttackAnim_BuildLightning"], _
            [37, "StudentAttackAnim_BuildLaughingGas"], _
            [47, "StudentAttackAnim_BuildFaint"], _
            [52, "StudentAttackAnim_BuildBadSmell"] _
            ]

    For $i = 0 To UBound($aBigStaged) - 1
        _Test_SatkCheckStagedPartition($sBody, $sSchema, $aBigStaged[$i][0], $aBigStaged[$i][1])
    Next

    ; Les cinq verbes de l'US doivent etre interpretes : sans Case, un pas ne fait
    ; rien du tout et la partition se joue amputee, sans un mot.
    Local $aBigVerbs[5] = ["$SATK_FX_SEAT", "$SATK_HEAD_SHAKE", "$SATK_TINT_TARGETS", _
            "$SATK_FX_BEAM", "$SATK_TEACHER_REACT"]
    For $i = 0 To UBound($aBigVerbs) - 1
        _ok(StringInStr($sEnter, "Case " & $aBigVerbs[$i]) > 0, _
                "le verbe " & $aBigVerbs[$i] & " a bien un Case a l'entree du pas")
    Next

    ; Les trois verbes qui peuvent RETENIR la partition doivent savoir dire quand
    ; ils ont fini : un pas synchrone sans Case dans TickStep se termine d'emblee.
    Local $aBigSyncVerbs[3] = ["$SATK_HEAD_SHAKE", "$SATK_TINT_TARGETS", "$SATK_TEACHER_REACT"]
    For $i = 0 To UBound($aBigSyncVerbs) - 1
        _ok(StringInStr($sTick, "Case " & $aBigSyncVerbs[$i]) > 0, _
                "un " & $aBigSyncVerbs[$i] & " synchrone attend la fin de ce qu'il a lance")
    Next

    ; LE VERROU DE L'ECLAIR. La reaction de James dure ~1,6 s : si son pas n'etait
    ; pas synchrone, la partition rendrait la main tout de suite, la phase des
    ; eleves se libererait, et le tour suivant demarrerait une cinematique
    ; PAR-DESSUS celle-ci -- James resterait fige en pleine etincelle.
    Local $sLightning = _Test_SatkGetFuncBody("StudentAttackAnim_BuildLightning")
    _ok(StringRegExp($sLightning, '\[\$SATK_TEACHER_REACT,[^\]]*,\s*1\]') = 1, _
            "« Eclair » attend la fin de la reaction de James")

    ; La charge et l'eclair doivent partager leur couleur, sinon la charge bleue
    ; annonce un eclair d'une autre teinte et les deux ne se lisent plus comme un
    ; seul geste. Le defaut de Fx_Lightning est $FX_COL_LIGHTNING : le passer aux
    ; DEUX est ce qui les accorde.
    Local $aLightningColors = StringRegExp($sLightning, '\$FX_COL_LIGHTNING', 3)
    _eq((IsArray($aLightningColors) ? UBound($aLightningColors) : 0), 2, _
            "« Eclair » teinte sa charge ET son eclair de la meme couleur")

    ; L'ATTENTE ENTRE LA CHARGE ET LA DECHARGE. Sans elle les deux tombent dans la
    ; meme frame -- la timeline enchaine tous les pas instantanes d'un bloc -- et la
    ; charge ne se voit jamais.
    Local $iCharge = StringInStr($sLightning, "$TCS_GFX_CHARGE")
    Local $iWaitAfterCharge = StringInStr($sLightning, "[$SATK_WAIT", 0, 1, $iCharge)
    Local $iBeam = StringInStr($sLightning, "$SATK_FX_BEAM")
    _ok($iCharge > 0 And $iWaitAfterCharge > $iCharge And $iBeam > $iWaitAfterCharge, _
            "« Eclair » laisse voir sa charge avant de foudroyer")

    ; ET CETTE ATTENTE DURE TOUTE LA CHARGE (issue #1053) : l'eclair part au debut du
    ; fondu du dernier trait. Un temps fixe le ferait partir pendant que les traits
    ; s'allument encore (500 ms pour une charge de 1,7 s), ou se decalerait au premier
    ; reglage de Fx_Charge.
    _ok(StringRegExp($sLightning, '\[\$SATK_WAIT,\s*\$CFG_CHARGE_LAST_FADE_MS,') = 1, _
            "« Eclair » foudroie au debut du fondu du dernier trait de sa charge")

    ; James doit RECUPERER son animation. Sans ca il reste sur la derniere frame de
    ; l'etincelle, que Teacher_UpdateAnimationFrame se met alors a faire tourner en
    ; boucle pour tout le reste du cours -- et la partition suivante n'y peut rien.
    Local $sEndReact = _Test_SatkGetFuncBody("StudentAttackAnim_EndTeacherReact")
    _ok(StringInStr($sEndReact, "Teacher_SetAnimation") > 0, _
            "la fin d'une reaction rend a James son animation")
    _ok(StringInStr($sTick, "StudentAttackAnim_EndTeacherReact") > 0, _
            "le pas de reaction rhabille James en rendant la main")
    _ok(StringInStr($sStop, "StudentAttackAnim_EndTeacherReact") > 0, _
            "Stop rhabille James sur un chemin d'abandon")

    ; Le tremblement de tete a son horloge propre et REECRIT le decalage par frame :
    ; sans rangement il ecraserait la remise a zero de Stop, et la tete de l'eleve
    ; resterait d'un pixel de travers pour le reste du cours.
    _ok(StringInStr($sStop, "StudentAttackAnim_ClearHeadShake") > 0, _
            "Stop arrete le tremblement de tete")
    Local $sClearShake = _Test_SatkGetFuncBody("StudentAttackAnim_ClearHeadShake")
    _ok(StringInStr($sClearShake, "Student_SetHeadOffset") > 0, _
            "l'arret du tremblement remet la tete a sa place")
    Local $sShakeTick = _Test_SatkGetFuncBody("StudentAttackAnim_UpdateHeadShake")
    _ok($sShakeTick <> "", "StudentAttackAnim_UpdateHeadShake() est lisible")
    Local $iShakeTick = StringInStr($sUpdate, "StudentAttackAnim_UpdateHeadShake")
    _ok($iShakeTick > 0 And $iActiveGate > $iShakeTick, _
            "le tremblement avance sur son horloge propre, hors partition")

    ; L'ETALEMENT DES TEINTES PASSE PAR LA FILE. Une boucle qui teindrait tous les
    ; voisins dans la meme frame est proscrite depuis #972 : la regression serait
    ; muette, l'effet se jouerait, simplement tout en une fois.
    Local $sTints = _Test_SatkGetFuncBody("StudentAttackAnim_BeginTargetTints")
    _ok($sTints <> "", "StudentAttackAnim_BeginTargetTints() est lisible")
    _ok(StringInStr($sTints, "SeqQueue_Enqueue") > 0, _
            "les teintes des eleves touches passent par la file sequencee")
    _ok(StringInStr($sTints, "StateFx_BeginHeadTint") = 0, _
            "aucune teinte n'est posee a l'enfilage, toutes le sont par la file")
    _ok(StringInStr($sStop, "StudentAttackAnim_ClearTargetTints") > 0, _
            "Stop vide la file des teintes restantes")
    Local $iTintTick = StringInStr($sUpdate, "StudentAttackAnim_UpdateTargetTints")
    _ok($iTintTick > 0 And $iActiveGate > $iTintTick, _
            "la file des teintes avance hors partition, comme les autres horloges")

    ; --- 12. Le grand saut de « Demotivation » (US #1010) ----------------------
    ; SON ATTERRISSAGE NE VIT PLUS DANS LE PAS. Le saut rend la main AU SOMMET pour
    ; que la nova parte quand l'eleve est en haut : sans une passe qui solde
    ; l'atterrissage sur l'horloge du slot, la table de l'eleve resterait hors du
    ; cache de composite jusqu'a la fin de la partition -- un cout de rendu par
    ; frame, et l'eleve fige en l'air.
    Local $sLanding = _Test_SatkGetFuncBody("StudentAttackAnim_UpdateHopLanding")
    _ok($sLanding <> "", "StudentAttackAnim_UpdateHopLanding() est lisible")
    _ok(StringInStr($sLanding, "$SKILLHOP_PHASE_IDLE") > 0, _
            "l'atterrissage repasse le slot de saut au repos")
    Local $iHopAdvance = StringInStr($sUpdate, "SkillAnim_HopAdvance")
    Local $iHopLanding = StringInStr($sUpdate, "StudentAttackAnim_UpdateHopLanding")
    _ok($iHopAdvance > 0 And $iHopLanding > $iHopAdvance, _
            "l'atterrissage est solde apres l'avancee de l'horloge du saut")

    Local $sKit = _Test_SatkReadFile("SkillAnimKit.au3")
    _ok(StringRegExp($sKit, "(?m)^Func SkillAnim_HopGetCurveMs\("), _
            "la duree du saut portee par un slot est lisible depuis le kit")

    Local $sDemot = _Test_SatkGetFuncBody("StudentAttackAnim_BuildDemotivation")
    ; La nova part APRES le saut : c'est tout l'objet du sommet. Avant, elle
    ; eclaterait aux pieds d'un eleve encore assis.
    Local $iBigHop = StringInStr($sDemot, "[$SATK_HOP")
    Local $iNova = StringInStr($sDemot, "$TCS_GFX_NOVA")
    _ok($iBigHop > 0 And $iNova > $iBigHop, _
            "« Demotivation » lance sa nova apres le depart du saut")
    ; Et elle part des PIEDS : Fx_Nova est appele sur getFeet() dans le source, et
    ; depuis l'ancre tete il eclaterait a hauteur de visage.
    _ok(StringRegExp($sDemot, '\[\$SATK_FX_SEAT,\s*\$TCS_GFX_NOVA') = 1, _
            "« Demotivation » pose sa nova au sol de la place, pas sur la tete")

    ; --- 13. Le noir des effets et le shrink de smokeNova (US #1010, #1051) ----
    ; UNE PARTICULE NOIRE N'ECRIT RIEN dans la couche additive du moteur. Le noir
    ; de « Demotivation » est donc la couleur que le moteur detourne vers sa couche
    ; SOMBRE (couverte par test_gfx_dark_layer.au3) : les TROIS effets de la
    ; partition doivent la prendre, sans quoi l'un d'eux retombe en additif et ne
    ; se voit plus.
    StringReplace($sDemot, "$FX_COL_ATTACK_BLACK", "")
    _eq(@extended, 3, "« Demotivation » joue ses trois effets en noir")
    _ok(StringInStr($sDemot, "$FX_COL_ATTACK_DARK") = 0, _
            "« Demotivation » ne joue plus aucun effet dans l'ancien gris")

    ; Le SHRINK de smokeNova : le booleen qui inverse tout le mouvement. Sans lui,
    ; l'onde qui doit CONVERGER sur l'eleve s'ouvre a la place -- meme effet, sens
    ; oppose, et rien ne le signale.
    Local $iSmokeNova = StringInStr($sGfx, "Case $TCS_GFX_SMOKE_NOVA")
    Local $iSmokeCall = StringInStr($sGfx, "Fx_SmokeNova(", 0, 1, $iSmokeNova)
    Local $sSmokeCall = ($iSmokeCall > 0) ? StringMid($sGfx, $iSmokeCall, 120) : ""
    _ok(StringInStr($sSmokeCall, "$iParam") > 0, _
            "Gfx_Dispatch transmet le shrink de smokeNova")
    _ok(StringRegExp($sDemot, '\[\$SATK_FX,\s*\$TCS_GFX_SMOKE_NOVA,\s*0,\s*0,\s*1,') = 1, _
            "« Demotivation » fait CONVERGER sa premiere onde")

    ; --- 14. L'etalement d'une volee (US #1025) --------------------------------
    ; TROIS ELASTIQUES PARTIS DANS LA MEME FRAME NE FONT QU'UN TRAIT : meme point de
    ; depart, meme cible, meme vitesse, meme courbure. Seul leur tournoiement, tire
    ; au hasard par l'emetteur, les distingue -- pas assez pour qu'on en compte trois.
    ; Rien ne signale la superposition : la volee se joue, ses degats tombent.
    _ok(StringRegExp($sAnim, '(?m)^Global Const \$SATK_PROJ_VOLLEY_STAGGER_MS\s*=\s*50\b') = 1, _
            "l'ecart entre deux exemplaires d'une volee vaut 50 ms")

    ; L'ECART EST PORTE PAR LE PREREGLAGE, pas par la partition : c'est la volee qui
    ; s'etale, quelle que soit l'attaque qui la tire. Ecrit dans la partition, il
    ; serait a recopier a chaque nouvelle attaque qui tire plusieurs exemplaires.
    Local $sRubberScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildRubberBand")
    _ok(StringInStr($sRubberScore, "$SATK_PROJ_VOLLEY_STAGGER_MS") = 0, _
            "« Elastique meurtrier » n'ecrit pas l'ecart dans sa partition")
    _ok(StringRegExp($sAnim, '\[\$SATK_PROJ_KIND_OBJECT[^\]]*\$SATK_PROJ_RUBBER_COUNT,\s*\$SATK_PROJ_VOLLEY_STAGGER_MS\]') = 1, _
            "le prereglage de l'elastique porte l'ecart de sa volee")

    ; UNE LIGNE DE PREREGLAGE QUI N'A PAS SUIVI L'AJOUT DE COLONNE est un acces hors
    ; bornes au premier tir qui la lit, et Au3Check n'en dit rien : un litteral 2D
    ; AutoIt se contente de la ligne la plus large. La verification par le nombre de
    ; lignes (section 9) ne voit pas ce trou-la.
    Local $iColsStart = StringInStr($sAnim, "Global Enum $SATKPRJ_KIND", 1)
    Local $iColsEnd = StringInStr($sAnim, "$SATKPRJ_COLS", 1, 1, $iColsStart)
    Local $sColsEnum = ($iColsStart > 0 And $iColsEnd > $iColsStart) _
            ? StringMid($sAnim, $iColsStart, $iColsEnd - $iColsStart) : ""
    Local $aColNames = StringRegExp($sColsEnum, '\$SATKPRJ_[A-Z]+', 3)
    Local $iCols = (IsArray($aColNames) ? UBound($aColNames) : 0)
    _ok($iCols > 0, "les colonnes d'un prereglage de projectile sont lisibles")

    Local $aPresetLines = StringRegExp($sAnim, '\[\$SATK_PROJ_KIND_[A-Z]+,([^\]]*)\]', 3)
    _ok(IsArray($aPresetLines), "les lignes de la table des prereglages sont lisibles")
    If IsArray($aPresetLines) And $iCols > 0 Then
        For $i = 0 To UBound($aPresetLines) - 1
            ; La nature ouvre la ligne, les virgules separent le reste : une
            ; colonne de plus que de valeurs derriere elle.
            Local $aValues = StringSplit($aPresetLines[$i], ",")
            _eq(Int($aValues[0]) + 1, $iCols, _
                    "le prereglage n" & ($i + 1) & " a une valeur par colonne")
        Next
    EndIf

    ; La file est celle du repo (regle depuis #972) et son horloge est A ELLE : celle
    ; des teintes peut tourner en meme temps, et une cadence partagee ferait partir
    ; les elastiques au rythme de la teinte du voisin.
    _ok(StringInStr($sBegin, "SeqQueue_Enqueue($g_aStudentAttackProjQueue") > 0, _
            "les exemplaires en attente passent par la file sequencee")
    _ok(StringRegExp($sAnim, '(?m)^Global \$g_fStudentAttackProjClockMs\b') = 1, _
            "la volee tient son horloge, sans toucher a celle des teintes")

    ; LE PREMIER PART TOUT DE SUITE. Une cadence posee sur tous les exemplaires
    ; retarderait la volee entiere d'un ecart, et le pas synchrone, lui, ne l'aurait
    ; pas compte : les degats tomberaient avant le dernier elastique.
    _ok(StringInStr($sBegin, "If $i = 1 Or $iStagger < 1 Then") > 0, _
            "le premier exemplaire part sans attendre, les suivants sont enfiles")

    ; ET LA RALLONGE DU PAS SYNCHRONE : le dernier exemplaire part apres (n - 1)
    ; ecarts et il lui reste tout son vol. Sans elle $SATK_RESOLVE tombe a l'arrivee
    ; du PREMIER, et le prof encaisse pendant que deux elastiques volent encore.
    _ok(StringInStr($sBegin, "(($iCount - 1) * $iStagger)") > 0, _
            "le pas $SATK_PROJ attend l'arrivee du dernier exemplaire")

    ; Le nom appele par la file doit exister : Call() sur un nom inexistant rend ""
    ; avec @error = 0xDEAD, sans rien lever, et la volee se reduirait au premier tir.
    _ok(_Test_SatkGetFuncBody("StudentAttackAnim_ResolveProjVolleyShot") <> "", _
            "la fonction que la file appelle par son nom existe")

    ; La file avance HORS partition, comme les autres horloges du module : elle est
    ; drainee avant le test d'activite de la timeline.
    Local $iVolleyUpdate = StringInStr($sUpdate, "StudentAttackAnim_UpdateProjVolley")
    Local $iVolleyGuard = StringInStr($sUpdate, "If Not SatTimeline_IsActive")
    _ok($iVolleyUpdate > 0 And $iVolleyGuard > $iVolleyUpdate, _
            "la file de la volee avance avant le test d'activite de la partition")

    ; Et elle se vide a la fin de la partition : les exemplaires restants ne
    ; partiront pas. Ils sont COSMETIQUES -- les degats, eux, ont deja attendu le vol
    ; du dernier au pas synchrone.
    _ok(StringInStr($sStop, "StudentAttackAnim_ClearProjVolley") > 0, _
            "Stop jette les exemplaires qui n'ont pas eu le temps de partir")

    ; --- 15. Les punaises tombent sur la victime (issue #1049) ------------------
    ; La victime d'une cible 'other' etait tiree au pas $SATK_RESOLVE, APRES l'effet
    ; qui devait la designer : la pluie de punaises tombait sur le lanceur. Elle est
    ; desormais tiree a l'armement, et la meme victime recoit l'effet puis l'etat.
    Local $sThumbtacks = _Test_SatkGetFuncBody("StudentAttackAnim_BuildThumbtacks")
    _ok(StringRegExp($sThumbtacks, '\[\$SATK_FX_VICTIM,\s*\$TCS_GFX_ITEM_RAIN') = 1, _
            "« Punaises » fait pleuvoir ses punaises sur la victime")
    _ok(StringRegExp($sThumbtacks, '\[\$SATK_FX,\s*\$TCS_GFX_ITEM_RAIN') = 0, _
            "« Punaises » ne fait plus pleuvoir ses punaises sur le lanceur")
    _ok(StringInStr($sEnter, "Case $SATK_FX_VICTIM") > 0, _
            "le verbe $SATK_FX_VICTIM a bien un Case a l'entree du pas")
    _ok(StringInStr($sStart, "$g_iStudentAttackAnimVictim = StudentAttacks_PickRandomOther(") > 0, _
            "la victime 'other' est tiree a l'armement")
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_Resolve"), "$g_iStudentAttackAnimVictim") > 0, _
            "la resolution recoit la victime tiree a l'armement")
    _ok(StringInStr($sStop, "$g_iStudentAttackAnimVictim = -1") > 0, _
            "Stop oublie la victime de la partition finie")

    ; La victime reagit : surprise, sursaut, endormie sous un contour en fondu.
    _ok(StringRegExp($sThumbtacks, '\[\$SATK_POSE_VICTIM,\s*\$STUDENT_MOUTH_OOH,\s*\$STUDENT_EYES_ETONNE') = 1, _
            "la victime de « Punaises » est surprise quand les punaises tombent")
    _ok(StringRegExp($sThumbtacks, '\[\$SATK_HOP_VICTIM,') = 1, _
            "la victime de « Punaises » sursaute")
    _ok(StringRegExp($sThumbtacks, '\[\$SATK_POSE_VICTIM,\s*\$STUDENT_MOUTH_OOH,\s*\$STUDENT_EYES_ASLEEP') = 1, _
            "la victime de « Punaises » s'endort")
    _ok(StringRegExp($sThumbtacks, '\[\$SATK_GLOW_FADE,[^\]]*\$SATK_TARGET_VICTIM') = 1, _
            "le contour en fondu de « Punaises » vise la victime")
    Local $aVictimVerbs[3] = ["$SATK_POSE_VICTIM", "$SATK_HOP_VICTIM", "$SATK_GLOW_FADE"]
    For $i = 0 To UBound($aVictimVerbs) - 1
        _ok(StringInStr($sEnter, "Case " & $aVictimVerbs[$i]) > 0, _
                "le verbe " & $aVictimVerbs[$i] & " a bien un Case a l'entree du pas")
    Next
    ; Synchrones, les deux doivent ATTENDRE : sans Case dans TickStep, ils se
    ; termineraient d'emblee et l'etat tomberait pendant le saut.
    _ok(StringInStr($sTick, "Case $SATK_HOP_VICTIM") > 0, "un $SATK_HOP_VICTIM synchrone attend le saut")
    _ok(StringInStr($sTick, "Case $SATK_GLOW_FADE") > 0, "un $SATK_GLOW_FADE synchrone attend le fondu")
    ; Rien de ce qui est pose sur la victime ne survit a la partition.
    _ok(StringInStr($sStop, "Student_ClearExpression($g_iStudentAttackAnimVictim)") > 0, _
            "Stop efface la pose de la victime")
    _ok(StringInStr($sStop, "StudentAttackAnim_ClearFadeGlow") > 0, "Stop eteint le contour en fondu")
    _ok(StringInStr($sUpdate, "StudentAttackAnim_UpdateFadeGlow") > 0, "le fondu avance a chaque frame")
    ; La garde de frame (#1033) doit couvrir le fondu, sinon il ne s'allume jamais.
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_IsGlowSequenceActive"), _
            "$g_iStudentAttackFadeGlowStudent") > 0, "la garde de frame couvre le contour en fondu")
    Local $sRenderStudents = _Test_SatkReadFile("RenderStudents.au3")
    _ok(StringRegExp($sRenderStudents, '(?s)Func Render_GetStudentGlowKind\(.*?StudentAttackAnim_GetFadeGlowStep\(.*?EndFunc') = 1, _
            "le palier du fondu entre dans la cle du composite de table")
    _ok(StringRegExp($sRenderStudents, '(?s)Func Render_DrawStudentGlow\(.*?Render_ApplyFadeImageAttributes\(.*?EndFunc') = 1, _
            "le contour en fondu est dessine avec son opacite")

    ; Et cote logique : la cible 'other' reprend la victime tant qu'elle est valide.
    Local $sLogic = _Test_SatkReadFile("StudentAttacksLogic.au3")
    Local $iOtherCase = StringInStr($sLogic, 'Case "other"', 1)
    Local $iOtherNext = StringInStr($sLogic, "Case ", 1, 1, $iOtherCase + 1)
    Local $sOtherCase = ($iOtherCase > 0 And $iOtherNext > $iOtherCase) _
            ? StringMid($sLogic, $iOtherCase, $iOtherNext - $iOtherCase) : ""
    _ok(StringInStr($sOtherCase, "StudentAttacks_IsValidOther($iAttacker, $iOther)") > 0, _
            "la cible 'other' reprend la victime tiree d'avance si elle est encore valide")

    ; --- 16. « Insulte » dit une replique de [m_taunt] (issue #1063) ------------
    ; La replique est tiree dans random.txt et dite PENDANT l'alternance de bouche :
    ; la bouche se met a remuer avec la bulle, et la bulle synchrone porte la duree
    ; de l'alternance. Elle attend la fin de la popup du nom, ancree au meme point.
    Local $sInsult = _Test_SatkGetFuncBody("StudentAttackAnim_BuildInsult")
    _ok($sInsult <> "", "StudentAttackAnim_BuildInsult() est lisible")
    Local $aInsultVerbs = StringRegExp($sInsult, '\[\$SATK_([A-Z_]+)', 3)
    _ok(IsArray($aInsultVerbs) And UBound($aInsultVerbs) = 9 _
            And $aInsultVerbs[3] = "WAIT_NAME_POPUP" And $aInsultVerbs[4] = "MOUTH_LOOP" _
            And $aInsultVerbs[5] = "SAY_RANDOM" And $aInsultVerbs[6] = "POSE", _
            "Insulte : attente de la popup, alternance, replique, puis bouche grande ouverte")
    _ok(StringRegExp($sInsult, '\[\$SATK_MOUTH_LOOP,\s*\$STUDENT_MOUTH_OOH,\s*\$STUDENT_MOUTH_SOURIRE') = 1, _
            "la bouche d'Insulte alterne entre OOH et SOURIRE")
    _ok(StringRegExp($sInsult, '\[\$SATK_SAY_RANDOM,\s*"m_taunt",\s*\$SATK_SAY_BUBBLE[^\]]*,\s*1\]') = 1, _
            "la replique [m_taunt] est une bulle synchrone")
    _ok(StringRegExp($sInsult, '\[\$SATK_WAIT_NAME_POPUP,[^\]]*,\s*1\]') = 1, _
            "l'attente de la popup du nom retient la timeline")
    _ok(StringInStr($sEnter, "Case $SATK_SAY_RANDOM") > 0, _
            "le verbe $SATK_SAY_RANDOM a bien un Case a l'entree du pas")
    _ok(StringRegExp($sTick, 'Case \$SATK_SAY,\s*\$SATK_SAY_RANDOM') = 1, _
            "un $SATK_SAY_RANDOM synchrone attend la fin de sa bulle, comme $SATK_SAY")
    ; Pas de Case dans le Switch : l'attente de la popup EST le pas, comme $SATK_WAIT.
    ; Elle doit donc etre lue AVANT la sortie des pas asynchrones.
    Local $iPopupWait = StringInStr($sTick, "$iKind = $SATK_WAIT_NAME_POPUP")
    Local $iAsyncExit = StringInStr($sTick, "If Not $bSync Then Return True")
    _ok($iPopupWait > 0 And $iAsyncExit > $iPopupWait, _
            "l'attente de la popup du nom est evaluee avant la sortie des pas asynchrones")
    _ok(StringInStr($sTick, "StudentAttacks_IsPopupShown()") > 0, _
            "l'attente de la popup du nom lit la visibilite de la popup")
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_Say"), "L10n_Random($sKey)") > 0, _
            "StudentAttackAnim_Say tire sa replique dans random.txt pour $SATK_SAY_RANDOM")

    ; --- 17. Sons de vol, contours cuits sur la pose, taps et regards (issue #1067)
    ; LA CHUTE SONNE PENDANT LE VOL. Elle part juste avant le projectile, se coupe
    ; derriere le $SATK_PROJ synchrone -- c'est lui qui date l'impact -- et le gros
    ; coup sonne avant les degats. Coupee apres eux, ou pas du tout, elle durerait
    ; 2,09 s par-dessus l'impact.
    Local $aFallScores[2] = ["StudentAttackAnim_BuildSlingshot", "StudentAttackAnim_BuildCobblestone"]
    For $i = 0 To UBound($aFallScores) - 1
        Local $sFallScore = _Test_SatkGetFuncBody($aFallScores[$i])
        Local $iFallStart = StringInStr($sFallScore, "[$SATK_SFX, $SATK_SFX_FALL")
        Local $iFallThrow = StringInStr($sFallScore, "[$SATK_PROJ,")
        Local $iFallStop = StringInStr($sFallScore, "[$SATK_SFX_STOP, $SATK_SFX_FALL")
        Local $iBigHit = StringInStr($sFallScore, "[$SATK_SFX, $SATK_SFX_BIG_HIT")
        Local $iFallResolve = StringInStr($sFallScore, "[$SATK_RESOLVE")
        _ok($iFallStart > 0 And $iFallThrow > $iFallStart, _
                $aFallScores[$i] & " : la chute part avec le projectile")
        _ok($iFallStop > $iFallThrow, _
                $aFallScores[$i] & " : la chute se coupe a l'impact")
        _ok($iBigHit > $iFallStop And $iFallResolve > $iBigHit, _
                $aFallScores[$i] & " : le gros coup sonne a l'impact, avant les degats")
        _ok(StringRegExp($sFallScore, '\[\$SATK_PROJ,[^\]]*,\s*1\]') = 1, _
                $aFallScores[$i] & " : le vol est synchrone, la coupure tombe donc a l'impact")
    Next
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_BuildCobblestone"), "$SATK_SFX_WIND") > 0, _
            "« Pave de la Sorbonne » garde le sifflement de son lancer")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\61__SFX_bigHit03.wav"), _
            "le son du gros coup existe")

    ; LE SOUFFLE DE L'AVION PART AVEC LUI (issue #1119) : apres le penche de tete,
    ; juste avant le $SATK_PROJ, sans pas entre les deux qui le retarderait.
    Local $sPlaneScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildPaperPlane")
    Local $iPlaneLean = StringInStr($sPlaneScore, "[$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX")
    Local $iPlaneWind = StringInStr($sPlaneScore, "[$SATK_SFX, $SATK_SFX_WIND_LONG")
    Local $iPlaneThrow = StringInStr($sPlaneScore, "[$SATK_PROJ, $SATK_PROJ_PLANE")
    _ok($iPlaneLean > 0 And $iPlaneWind > $iPlaneLean, _
            "« Avion en papier » : le souffle part apres le penche de tete")
    _ok($iPlaneThrow > $iPlaneWind And _
            StringInStr(StringMid($sPlaneScore, $iPlaneWind + 1, $iPlaneThrow - $iPlaneWind - 1), "[$SATK_") = 0, _
            "« Avion en papier » : le souffle part dans la frame du lancer")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\93__SFX_windLong.wav"), _
            "le son du souffle de l'avion existe")

    ; LE CLAQUEMENT DE L'ELASTIQUE PART AVEC LA VOLEE (issue #1130) : meme place que
    ; le souffle de l'avion, et UNE seule fois -- trois claquements a 50 ms
    ; d'ecart se confondraient.
    Local $sRubberSfxScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildRubberBand")
    Local $iRubberLean = StringInStr($sRubberSfxScore, "[$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX")
    Local $iRubberSnap = StringInStr($sRubberSfxScore, "[$SATK_SFX, $SATK_SFX_ELASTIC")
    Local $iRubberShot = StringInStr($sRubberSfxScore, "[$SATK_PROJ, $SATK_PROJ_RUBBER")
    _ok($iRubberLean > 0 And $iRubberSnap > $iRubberLean, _
            "« Elastique meurtrier » : le claquement part apres le penche de tete")
    _ok($iRubberShot > $iRubberSnap And _
            StringInStr(StringMid($sRubberSfxScore, $iRubberSnap + 1, $iRubberShot - $iRubberSnap - 1), "[$SATK_") = 0, _
            "« Elastique meurtrier » : le claquement part dans la frame du premier elastique")
    StringReplace($sRubberSfxScore, "$SATK_SFX_ELASTIC", "")
    _eq(@extended, 1, "« Elastique meurtrier » : un seul claquement pour toute la volee")
    _ok(FileExists(@ScriptDir & "\..\assets\sounds\sfx\99__SFX_elastic.wav"), _
            "le son du claquement de l'elastique existe")

    ; LE CONTOUR SE CUIT APRES LA POSE ET LE DECALAGE DE TETE : StudentAttackAnim_BeginGlow
    ; recuit les composites, qui portent l'un et l'autre (section 2 quater). Cuit
    ; avant, il garde la silhouette d'avant le penche, et une pose qui change les
    ; bras le jette.
    Local $sStareScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildStare")
    Local $iStarePose = StringInStr($sStareScore, "[$SATK_POSE,")
    Local $iStareLean = StringInStr($sStareScore, "[$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX")
    Local $iStareGlow = StringInStr($sStareScore, "[$SATK_GLOW,")
    _ok($iStarePose > 0 And $iStareLean > 0 And $iStareGlow > $iStarePose And $iStareGlow > $iStareLean, _
            "« Regard obsedant » cuit son contour sur la tete penchee")
    Local $sChairScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildChairScrape")
    Local $iChairPose = StringInStr($sChairScore, "[$SATK_POSE,")
    Local $iChairGlow = StringInStr($sChairScore, "[$SATK_GLOW,")
    _ok($iChairPose > 0 And $iChairGlow > $iChairPose, _
            "« Raclement de chaise » cuit son contour apres la pose")

    ; LES « Hin » PARTENT AVEC LE RIRE : aucun pas synchrone entre le son et la
    ; rafale, sinon elle part en retard sur le rire.
    Local $sSnigScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildSnigger")
    Local $iSnigSay = StringInStr($sSnigScore, "[$SATK_SAY,")
    Local $sSnigBefore = ($iSnigSay > 0) ? StringLeft($sSnigScore, $iSnigSay - 1) : ""
    _ok($iSnigSay > 0 And StringRegExp($sSnigBefore, '(?m),\s*1\]\s*,?\s*_?\s*\r?$') = 0, _
            "« Rire sardonique » seme ses taps dans la frame du rire")
    _ok(StringRegExp($sSnigScore, '\[\$SATK_SAY,\s*"S_Snigger",\s*\$SATK_SAY_TAP_BURST,[^\]]*,\s*1\]') = 1, _
            "« Rire sardonique » : rafale eparpillee synchrone")

    ; LA SONNERIE : Bip en rafale eparpillee, DEUX regards a droite pendant les Bip,
    ; et tous avant que la tete ne se penche -- le miroir retournerait le decalage.
    Local $sPhoneScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildPhoneRing")
    _ok(StringRegExp($sPhoneScore, '\[\$SATK_SAY,\s*"S_PhoneRing",\s*\$SATK_SAY_TAP_BURST,') = 1, _
            "« Sonnerie de la mort » : les Bip partent en rafale eparpillee")
    StringReplace($sPhoneScore, "[$SATK_HEAD_TURN, $SATK_PHONE_GLANCE_MS", "")
    _eq(@extended, 2, "« Sonnerie de la mort » regarde deux fois a droite")
    Local $iPhoneLastTurn = StringInStr($sPhoneScore, "[$SATK_HEAD_TURN,", 0, -1)
    Local $iPhoneLean = StringInStr($sPhoneScore, "[$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX")
    Local $iPhoneRingStop = StringInStr($sPhoneScore, "[$SATK_SFX_STOP, $SATK_SFX_RINGTONE")
    _ok($iPhoneLastTurn > 0 And $iPhoneLean > $iPhoneLastTurn And $iPhoneRingStop > $iPhoneLastTurn, _
            "les regards se jouent pendant la sonnerie, avant le penche de tete")
    ; Le dernier temps est CALCULE sur la rafale : sinon les Bip ne finissent plus
    ; avec lui au premier reglage d'une des attentes.
    _ok(StringRegExp($sAnim, '(?m)^Global Const \$SATK_PHONE_RING_TAIL_MS = .*\$TCS_TAP_TEXT_STAGGER_MS') = 1, _
            "le dernier temps de la sonnerie se deduit de la rafale des Bip")

    ; LE CHUCHOTEMENT (issue #1121) : les Pssst partent eparpilles comme les Hin et
    ; les Bip, et la volee reste ASYNCHRONE -- c'est l'attente qui porte la duree.
    Local $sWhisperScore = _Test_SatkGetFuncBody("StudentAttackAnim_BuildWhisper")
    _ok(StringRegExp($sWhisperScore, '\[\$SATK_SAY,\s*"S_Whisper",\s*\$SATK_SAY_TAP_BURST,[^\]]*,\s*0\]') = 1, _
            "« Chuchotement » : les Pssst partent en rafale eparpillee asynchrone")

    ; Le verbe du regard : un Case a l'entree, un Case pour l'attendre, un
    ; rangement dans Stop -- sinon la tete reste tournee sur un chemin d'abandon.
    _ok(StringInStr($sEnter, "Case $SATK_HEAD_TURN") > 0, _
            "le verbe $SATK_HEAD_TURN a bien un Case a l'entree du pas")
    _ok(StringInStr($sTick, "Case $SATK_HEAD_TURN") > 0, _
            "un $SATK_HEAD_TURN synchrone attend que la tete se redresse")
    _ok(StringInStr($sStop, "StudentAttackAnim_ClearHeadTurn") > 0, _
            "Stop redresse une tete tournee par la partition")
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_ClearHeadTurn"), "Student_SetHeadTurned(") > 0, _
            "le rangement du regard redresse bien la tete")
    ; Le drapeau seul ne tient pas une frame : la boucle de vie lit une echeance
    ; nulle et redresse la tete. Le tour impose doit donc poser l'echeance.
    Local $sStudentLogic = _Test_SatkReadFile("StudentLogic.au3")
    _ok(StringRegExp($sStudentLogic, '(?s)Func Student_TurnHeadFor\(.*?\$g_aStudentHeadTurnEndMs\[\$iStudent\] = .*?EndFunc') = 1, _
            "un tour de tete impose pose son echeance")

    ; La rafale eparpillee passe par le helper partage (section 8), avec son
    ; eparpillement et la vie du tap de base -- et le pas synchrone attend CETTE vie.
    Local $sSayBody = _Test_SatkGetFuncBody("StudentAttackAnim_Say")
    _ok(StringInStr($sSayBody, "$SATK_TAP_BURST_SCATTER") > 0, _
            "la rafale eparpillee transmet son eparpillement au helper de tap")
    ; LA GARDE DE LA BULLE DOIT NOMMER LES DEUX STYLES TAP : ne nommant que
    ; $SATK_SAY_TAP, elle envoyait les « Hin » et les « Bip ! » dans une bulle.
    Local $iSayBubble = StringInStr($sSayBody, "StudentSay_Show(")
    Local $sSayGuard = ($iSayBubble > 0) ? StringLeft($sSayBody, $iSayBubble - 1) : ""
    _ok(StringInStr($sSayGuard, "$SATK_SAY_TAP_BURST") > 0, _
            "la rafale eparpillee ne part pas dans la bulle de dialogue")
    _ok(StringInStr(_Test_SatkGetFuncBody("StudentAttackAnim_TapVolleyMs"), "$TCS_TAP_TEXT_LIFE_MS") > 0, _
            "la duree d'une rafale eparpillee suit la vie du tap de base")
    _ok(StringInStr($sTick, "StudentAttackAnim_TapVolleyMs(") > 0, _
            "un tap synchrone attend la duree propre a son style")
EndFunc

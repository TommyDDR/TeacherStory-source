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
; Depuis l'US #1007 il surveille aussi les VERBES de tete. Ils posent chacun
; quelque chose qui survit au pas (un decalage, un bond, une teinte) : un verbe
; sans Case ne ferait rien du tout, et un verbe sans rangement dans
; StudentAttackAnim_Stop laisserait la tete de l'eleve de travers, enfoncee ou
; coloree pour le reste du cours. Deux oublis muets, invisibles a Au3Check.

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
    _ok(StringInStr($sGeneric, "$SATK_SFX") > 0, _
            "la partition generique joue le cri d'attaque")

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
    Local $sBegin = _Test_SatkGetFuncBody("StudentAttackAnim_BeginProjectile")
    _ok($sBegin <> "", "StudentAttackAnim_BeginProjectile() est lisible")
    _ok(StringInStr($sBegin, "Projectile_SetEnd") > 0 And _
            StringInStr($sBegin, "$PRJ_END_PROJHIT") > 0, _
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
    Local $sRecall = _Test_SatkReadFile("OrderRecallAnim.au3")
    _ok(StringInStr($sRecall, "Projectile_EstimateFlightMs") > 0, _
            "le rappel a l'ordre delegue son temps de vol au moteur")
EndFunc

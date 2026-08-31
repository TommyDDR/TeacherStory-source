#include-once
#include "..\src\TeacherHitFx.au3"
#include "_assert.au3"

; Reaction de James aux degats d'un eleve (US #1023).
;
; Deux choses sont verifiees ici, et elles n'ont pas la meme nature :
;
;   1. LA COURBE DU FONDU, en l'executant. Elle est volontairement pure -- une
;      fonction du temps ecoule, sans lecture d'etat -- ce qui rend le module
;      incluable seul depuis tests\, comme SkillHopCurve.au3. Ce qu'elle doit
;      tenir : 0 aux deux bouts (un contour qui apparait ou disparait d'un coup
;      se lit comme un bug d'affichage), un sommet a 1 au milieu, et la symetrie
;      entre montee et descente.
;
;   2. LE CABLAGE, en lisant src\. Trois oublis muets guettent, aucun visible a
;      la compilation :
;        - le declenchement pose ailleurs que sur les degats REELLEMENT appliques
;          par un eleve : la reaction partirait sur un soin, sur un malus de
;          mission, ou quand Eddy vient de bloquer le coup ;
;        - le debrayage teste sur StudentAttackAnim_IsActive : le filet de solde
;          de StudentAttackAnim_Stop applique les effets APRES avoir arrete la
;          partition, une attaque abandonnee en route recevrait donc la reaction
;          qu'elle debraye ;
;        - une couleur de base ajoutee a la palette sans relever $CFG_PALETTE_BASES :
;          acces hors bornes de $g_aPaletteBase au premier effet qui la demande.

Func _Test_HitFxReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

Func _Test_HitFxGetFuncBody($sFile, $sFuncName)
    Local $sSrc = _Test_HitFxReadSrc($sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

Func Test_TeacherHitFx()
    _Test_Section("Reaction de James aux degats d'un eleve (#1023)")

    ; --- 1. La courbe du fondu ----------------------------------------------
    _eq($TEACHER_HIT_FX_DURATION_MS, 750, "le fondu dure 750 ms")

    Local $fHalf = $TEACHER_HIT_FX_DURATION_MS / 2

    ; Les deux bouts sont a ZERO : le contour nait et meurt en fondu, il
    ; n'apparait ni ne disparait d'un coup.
    _eq(TeacherHitFx_ComputeAlpha(0), 0, "alpha(0) = 0")
    _eq(TeacherHitFx_ComputeAlpha($TEACHER_HIT_FX_DURATION_MS), 0, "alpha(750) = 0")

    ; Sommet a 1 pile au milieu.
    _eq(TeacherHitFx_ComputeAlpha($fHalf), 1, "alpha(375) = 1")

    ; Montee et descente lineaires et symetriques : une frame a t doit rendre la
    ; meme opacite qu'une frame a (duree - t).
    Local $afSamples[4] = [1, 90, 187.5, 300]
    For $i = 0 To UBound($afSamples) - 1
        Local $fT = $afSamples[$i]
        _eq(TeacherHitFx_ComputeAlpha($fT), $fT / $fHalf, "alpha(" & $fT & ") monte lineairement")
        _eq(TeacherHitFx_ComputeAlpha($TEACHER_HIT_FX_DURATION_MS - $fT), TeacherHitFx_ComputeAlpha($fT), _
                "alpha(750 - " & $fT & ") = alpha(" & $fT & ")")
    Next

    ; Hors fenetre, rien -- des deux cotes. Une frame longue peut depasser la fin
    ; du fondu avant que le rendu ne desarme l'horloge : la courbe ne doit pas
    ; repasser dans les positifs (le contour se rallumerait tout seul).
    _eq(TeacherHitFx_ComputeAlpha(-10), 0, "alpha(-10) = 0")
    _eq(TeacherHitFx_ComputeAlpha(751), 0, "alpha(751) = 0")
    _eq(TeacherHitFx_ComputeAlpha(5000), 0, "alpha(5000) = 0")

    ; L'horloge desarmee ne dessine rien, et le lecteur d'opacite ne suppose pas
    ; qu'une horloge tourne.
    $g_hTeacherHitFxTimer = 0
    _eq(TeacherHitFx_GetAlpha(), 0, "sans horloge armee, aucune opacite")

    ; --- 2. Le declencheur ---------------------------------------------------
    ; MEME BRANCHE que le sursaut (#898) et le SFX de coup : degats d'un eleve,
    ; reellement appliques. La branche est gardee par $bStudentSource ET par un
    ; delta applique negatif -- rien ne part quand Eddy bloque, quand l'assistant
    ; etranger absorbe, ou quand le self-control est deja a zero.
    Local $sAdjust = _Test_HitFxGetFuncBody("Scene.au3", "Scene_AdjustProfHp")
    _ok($sAdjust <> "", "Scene_AdjustProfHp() est lisible")
    Local $iNudge = StringInStr($sAdjust, "Teacher_TriggerHitNudge()")
    Local $iHitFx = StringInStr($sAdjust, "TeacherHitFx_Trigger()")
    _ok($iNudge > 0 And $iHitFx > $iNudge, _
            "la reaction part avec le sursaut, dans la branche des degats d'eleve")
    Local $iStudentSrc = StringInStr($sAdjust, "$iAppliedDelta < 0 And $bStudentSource")
    _ok($iStudentSrc > 0 And $iHitFx > $iStudentSrc, _
            "la reaction est sous la garde du delta APPLIQUE et de la source eleve")

    ; --- 3. Le debrayage -----------------------------------------------------
    Local $sTrigger = _Test_HitFxGetFuncBody("TeacherHitFx.au3", "TeacherHitFx_Trigger")
    _ok(StringInStr($sTrigger, "StudentAttackAnim_SuppressesTeacherHitFx()") > 0, _
            "le declencheur consulte le debrayage")
    Local $iSuppress = StringInStr($sTrigger, "StudentAttackAnim_SuppressesTeacherHitFx()")
    Local $iArm = StringInStr($sTrigger, "TimerInit()")
    _ok($iArm > $iSuppress, "le debrayage sort AVANT d'armer l'horloge et de semer les particules")
    _ok(StringInStr($sTrigger, "$FX_COL_TEACHER_HIT") > 0, _
            "les particules prennent la teinte rose de la reaction")

    ; Le debrayage se DECLARE au registre, comme l'exemption du cri d'attaque : une
    ; colonne, pas un test ligne a ligne dans les partitions.
    Local $sAnim = _Test_HitFxReadSrc("StudentAttackAnim.au3")
    _ok(StringInStr($sAnim, "$SATKREG_OWN_HIT_FX") > 0, _
            "le registre porte une colonne de debrayage")
    Local $sRegister = _Test_HitFxGetFuncBody("StudentAttackAnim.au3", "StudentAttackAnim_Register")
    _ok(StringRegExp($sRegister, '\$bOwnHitFx\s*=\s*False') = 1, _
            "le debrayage est FAUX par defaut : la reaction est la regle")
    _ok(StringInStr($sRegister, "$SATKREG_OWN_HIT_FX] = $bOwnHitFx") > 0, _
            "StudentAttackAnim_Register ecrit la colonne de debrayage")

    Local $sHasOwn = _Test_HitFxGetFuncBody("StudentAttackAnim.au3", "StudentAttackAnim_HasOwnHitFx")
    _ok(StringInStr($sHasOwn, "$SATKREG_OWN_HIT_FX") > 0, _
            "l'accesseur lit la colonne de debrayage")

    ; ET LE PIEGE DE L'US : le predicat runtime porte sur l'INDEX de l'attaque
    ; jouee, pas sur StudentAttackAnim_IsActive. Stop() arrete la partition puis
    ; solde les effets non appliques : teste sur IsActive, le debrayage sauterait
    ; exactement sur ce chemin-la.
    Local $sSuppressor = _Test_HitFxGetFuncBody("StudentAttackAnim.au3", "StudentAttackAnim_SuppressesTeacherHitFx")
    _ok($sSuppressor <> "", "StudentAttackAnim_SuppressesTeacherHitFx() est lisible")
    _ok(StringInStr($sSuppressor, "$g_iStudentAttackAnimIndex") > 0, _
            "le debrayage se lit sur l'index de l'attaque en cours")
    _ok(StringInStr($sSuppressor, "StudentAttackAnim_IsActive") = 0, _
            "le debrayage ne depend PAS de la partition encore active (filet de Stop)")

    ; --- 4. Le contour -------------------------------------------------------
    ; UN anneau : l'US demande un contour d'un pixel, comme celui du chouchou.
    Local $sMain = _Test_HitFxReadSrc("main.au3")
    _ok(StringRegExp($sMain, '(?m)^Global Const \$TEACHER_HIT_GLOW_RING_COUNT = 1') = 1, _
            "le contour de la reaction fait UN anneau")

    ; La convolution du glow ne tombe JAMAIS dans la boucle de rendu : elle est
    ; cuite a la premiere frame qui la demande, puis memoisee.
    Local $sGlow = _Test_HitFxGetFuncBody("TeacherHitFx.au3", "TeacherHitFx_GetGlowBitmap")
    _ok(StringInStr($sGlow, "MapExists($g_mTeacherHitGlowCache") > 0, _
            "le contour est memoise par frame de James")
    _ok(StringInStr($sGlow, 'Render_RegisterDisposer("TeacherHitFx_DisposeGlowCache")') > 0, _
            "le cache de contour enregistre son disposer a la creation")

    ; COUCHE PROPRE et non troisieme branche du glow de James : un coup encaisse
    ; pendant un ramassage d'objet (#745) doit se voir sans effacer le halo jaune.
    Local $sDraw = _Test_HitFxGetFuncBody("RenderTeacher.au3", "Render_DrawTeacherSprite")
    _ok($sDraw <> "", "Render_DrawTeacherSprite() est lisible")
    _ok(StringInStr($sDraw, "$hGlowBitmap = TeacherHitFx_") = 0, _
            "le contour de la reaction ne passe pas par le glow permanent de James")
    Local $iGlowBlock = StringInStr($sDraw, "Render_GetTeacherGlowOverrideBitmap")
    Local $iHitDraw = StringInStr($sDraw, "TeacherHitFx_GetAlpha()")
    _ok($iGlowBlock > 0 And $iHitDraw > $iGlowBlock, _
            "le contour de la reaction se dessine PAR-DESSUS les glows existants")
    _ok(StringInStr($sDraw, "Render_ApplyFadeImageAttributes($fHitGlowAlpha)") > 0, _
            "le contour de la reaction porte son alpha de fondu")

    ; --- 5. La couleur dans la palette ---------------------------------------
    ; Les emetteurs ne prennent qu'un INDEX de palette : une teinte ajoutee sans
    ; relever $CFG_PALETTE_BASES est un acces hors bornes de $g_aPaletteBase, et
    ; une entree ajoutee au tableau sans index nomme ne se joue jamais.
    Local $sUtils = _Test_HitFxReadSrc("gfx\Utils.au3")
    Local $aHitIndex = StringRegExp($sUtils, '(?m)^Global Const \$FX_COL_TEACHER_HIT\s*=\s*([0-9]+)', 3)
    _ok(IsArray($aHitIndex), "la teinte de la reaction est nommee dans la palette")
    Local $aBases = StringRegExp($sUtils, '(?m)^Global Const \$CFG_PALETTE_BASES\s*=\s*([0-9]+)', 3)
    _ok(IsArray($aBases), "le nombre de couleurs de base de la palette est lisible")
    If IsArray($aHitIndex) And IsArray($aBases) Then
        _ok(Int($aHitIndex[0]) < Int($aBases[0]), _
                "la teinte de la reaction tient dans la palette ($CFG_PALETTE_BASES releve)")
    EndIf

    ; Le compte annonce et le tableau reel doivent coller AU NOMBRE PRES : c'est
    ; le seul endroit ou l'ecart se voit, et il ne leve rien a la compilation.
    Local $aBaseList = StringRegExp($sUtils, '(?s)Global \$g_aPaletteBase\[\$CFG_PALETTE_BASES\] = \[(.*?)\]', 3)
    _ok(IsArray($aBaseList), "le tableau des couleurs de base est lisible")
    If IsArray($aBaseList) And IsArray($aBases) Then
        Local $sList = StringRegExpReplace($aBaseList[0], '[\r\n\t _]', "")
        Local $aEntries = StringSplit($sList, ",", 2)
        _eq(UBound($aEntries), Int($aBases[0]), _
                "le tableau des couleurs de base compte exactement $CFG_PALETTE_BASES entrees")
    EndIf
EndFunc

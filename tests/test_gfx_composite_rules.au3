#include-once
#include "..\src\GfxCompositeRules.au3"
#include "test_gfx_dark_layer.au3"
#include "_assert.au3"

; Tests des particules du HUD ancrees a l'ecran (issue #1303).
;
; Dans l'original, l'orbe de la jauge et ses etincelles sont enregistrees dans le
; conteneur du HUD : elles ne suivent pas la camera. Ici elles partagent la couche
; des effets du monde, que l'hote decale quand la camera bouge. Deux morceaux les
; retiennent, et aucun des deux ne plante quand il casse -- les particules
; glissent simplement hors de la jauge :
;
;   1. LE DECOUPAGE de la composition (GfxCompositeRules.au3, module pur) : la
;      zone des particules ancrees est posee sans decalage, le reste de la couche
;      decale autour. Chaque scenario est REJOUE pixel par pixel dans une grille :
;      d'ou vient chaque pixel de destination, et combien de fois il est ecrit.
;   2. LE CABLAGE : le drapeau par particule (pose au spawn, saute par le decalage
;      de camera, tenu par le compactage) et l'encadrement des deux emetteurs du
;      HUD. Le moteur gfx ne s'inclut pas hors du jeu : ces points sont relus dans
;      le source.

Global Const $TGC_LAYER_W = 40
Global Const $TGC_LAYER_H = 24
Global Const $TGC_TARGET_W = 64
Global Const $TGC_TARGET_H = 40

Func Test_GfxCompositeRules()
    _Test_Section("Particules du HUD ancrees a l'ecran (#1303)")

    Local $aRects[$GCR_MAX_RECTS][$GCR_FIELDS]
    Local $iCount

    ; --- 1. Sans zone ancree : le rectangle unique de la couche entiere ----------
    $iCount = GfxCompositeRules_Split($aRects, 40, 24, 8, 6, 0, 0, 64, 40)
    _eq($iCount, 1, "sans ancrage ni decalage : un seul rectangle")
    _eq(_Test_GcrRect($aRects, 0), "0,0,40,24,8,6", "couche entiere a l'origine de la game view")

    $iCount = GfxCompositeRules_Split($aRects, 40, 24, 8, 6, 3, -2, 64, 40)
    _eq($iCount, 1, "sans ancrage : un seul rectangle, meme decale")
    _eq(_Test_GcrRect($aRects, 0), "0,0,40,24,11,4", "couche entiere decalee de la camera")

    ; Rognage aux bords du buffer : le coin de depart avance dans la couche.
    $iCount = GfxCompositeRules_Split($aRects, 40, 24, 0, 0, -4, -3, 64, 40)
    _eq(_Test_GcrRect($aRects, 0), "4,3,36,21,0,0", "rognage en haut a gauche")
    $iCount = GfxCompositeRules_Split($aRects, 40, 24, 30, 20, 0, 0, 64, 40)
    _eq(_Test_GcrRect($aRects, 0), "0,0,32,20,30,20", "rognage en bas a droite, largeur multiple de 4")
    ; Largeur ramenee au multiple de 4 inferieur, comme avant le decoupage.
    $iCount = GfxCompositeRules_Split($aRects, 42, 24, 0, 0, 0, 0, 64, 40)
    _eq(_Test_GcrRect($aRects, 0), "0,0,40,24,0,0", "largeur 42 ramenee a 40")
    ; Couche entierement hors du buffer : rien a composer.
    _eq(GfxCompositeRules_Split($aRects, 40, 24, 0, 0, 70, 0, 64, 40), 0, "couche hors du buffer : aucun rectangle")

    ; Une zone ancree sans decalage ne decoupe rien : le chemin de la camera
    ; immobile reste celui d'avant.
    $iCount = GfxCompositeRules_Split($aRects, 40, 24, 8, 6, 0, 0, 64, 40, True, 2, 3, 13, 11)
    _eq($iCount, 1, "ancrage sans decalage : un seul rectangle")
    _eq(_Test_GcrRect($aRects, 0), "0,0,40,24,8,6", "ancrage sans decalage : couche entiere")

    ; --- 2. Zone ancree et couche decalee -------------------------------------------
    ; Un cas deroule a la main. Rectangle ancre (2,3)-(13,11), decalage (+3, 0) :
    ; l'englobant avec son image decalee est (2,3)-(16,11), elargi en (2,3)-(18,11).
    $iCount = GfxCompositeRules_Split($aRects, 40, 24, 8, 6, 3, 0, 64, 40, True, 2, 3, 13, 11)
    _eq($iCount, 4, "decalage a droite : haut, bas, droite et zone ancree")
    _eq(_Test_GcrRect($aRects, 0), "0,0,40,3,11,6", "bande du haut, decalee")
    _eq(_Test_GcrRect($aRects, 1), "0,11,40,13,11,17", "bande du bas, decalee")
    _eq(_Test_GcrRect($aRects, 2), "15,3,24,8,26,9", "bande de droite, decalee, rognee a droite")
    _eq(_Test_GcrRect($aRects, 3), "2,3,16,8,10,9", "zone ancree, sans decalage")

    ; Tous les sens de deplacement de la camera, puis les memes avec la game view
    ; collee au coin du buffer (le rognage s'en mele).
    Local $aOffsets[10][2] = [[3, 0], [-3, 0], [0, 2], [0, -2], [5, -3], [-6, 4], [1, 1], [-1, -1], [12, 9], [-12, -9]]
    For $i = 0 To UBound($aOffsets) - 1
        _Test_GcrScenario(8, 6, $aOffsets[$i][0], $aOffsets[$i][1], 2, 3, 13, 11, "zone en haut a gauche")
        _Test_GcrScenario(0, 0, $aOffsets[$i][0], $aOffsets[$i][1], 2, 3, 13, 11, "game view au coin du buffer")
        ; Zone qui deborde de la couche (la marge de halo autour de l'orbe).
        _Test_GcrScenario(8, 6, $aOffsets[$i][0], $aOffsets[$i][1], -5, -4, 11, 9, "zone qui deborde en haut a gauche")
        ; Zone au milieu : les quatre bandes existent.
        _Test_GcrScenario(8, 6, $aOffsets[$i][0], $aOffsets[$i][1], 17, 9, 26, 15, "zone au milieu")
        ; Zone contre le bord droit de la couche : sa largeur est alors reglee
        ; par ce bord, et couvrir le rectangle ancre passe avant l'absence de
        ; colonne a nu (trois au plus, cf. l'en-tete du module).
        _Test_GcrScenario(8, 6, $aOffsets[$i][0], $aOffsets[$i][1], 31, 18, 45, 30, "zone qui deborde en bas a droite", False)
    Next

    ; --- 3. Le cablage ---------------------------------------------------------------
    Local $sParticle = FileRead(@ScriptDir & "\..\src\gfx\Particle.au3")
    Local $sEngine = FileRead(@ScriptDir & "\..\src\gfx\ParticleEngine.au3")
    Local $sGfx = FileRead(@ScriptDir & "\..\src\Gfx.au3")
    Local $sOrb = FileRead(@ScriptDir & "\..\src\HudOrbFx.au3")
    Local $sLoss = FileRead(@ScriptDir & "\..\src\HudLifeLossFx.au3")

    ; Le drapeau est ecrit pour TOUTE particule : un slot recycle ne garde pas
    ; l'ancrage de son occupant precedent.
    Local $sSpawn = _Test_DarkFuncBody($sParticle, "Particle_Spawn")
    _ok(StringInStr($sSpawn, "$g_aPScreen[$i] = $g_bParticleSpawnScreen") > 0, _
            "Particle_Spawn ecrit l'ancrage de toute particule")
    _ok(StringInStr($sSpawn, "$g_iScreenLiveCount += 1") > 0, "Particle_Spawn compte les particules ancrees")

    ; Le decalage de camera les saute.
    Local $sShift = _Test_DarkFuncBody($sParticle, "Particle_ShiftAll")
    Local $iSkip = StringInStr($sShift, "If $g_aPScreen[$i] Then ContinueLoop")
    Local $iMove = StringInStr($sShift, "$g_aPX[$i] +=")
    _ok($iSkip > 0 And $iMove > $iSkip, "Particle_ShiftAll saute les particules ancrees avant de decaler")

    ; Le compactage tient le drapeau et le compte, sur les deux chemins.
    Local $sEmit = _Test_DarkFuncBody($sParticle, "Particle_UpdateAndEmit")
    _ok(StringInStr($sEmit, "Local $bAnyScreen = ($g_iScreenLiveCount > 0)") > 0, _
            "la passe fige le drapeau des particules ancrees")
    _ok(StringInStr($sEmit, "If $g_aPScreen[$i] Then $g_iScreenLiveCount -= 1") > 0, _
            "la mort d'une particule ancree la decompte")
    _ok(StringInStr($sEmit, "If $bAnyScreen Then $g_aPScreen[$j] = $g_aPScreen[$i]") > 0, _
            "le compactage recopie l'ancrage")
    _ok(StringRegExp($sEmit, 'Particle_MoveSlot\([^)]*\$bAnyGlow, \$bAnyScreen\)') = 1, _
            "une particule en delai emporte son ancrage")
    Local $sMove = _Test_DarkFuncBody($sParticle, "Particle_MoveSlot")
    _ok(StringInStr($sMove, "If $bMoveScreen Then $g_aPScreen[$iTo] = $g_aPScreen[$iFrom]") > 0, _
            "Particle_MoveSlot recopie l'ancrage")
    _ok(StringInStr(_Test_DarkFuncBody($sParticle, "Particle_Clear"), "$g_iScreenLiveCount = 0") > 0, _
            "Particle_Clear remet le compte a zero")

    ; Le rectangle est releve a chaque pas de simulation, apres la mise a jour.
    Local $sFrame = _Test_DarkFuncBody($sEngine, "Engine_Frame")
    Local $iUpdate = StringInStr($sFrame, "Particle_UpdateAndEmit(")
    Local $iBounds = StringInStr($sFrame, "Particle_GetScreenAnchoredBounds(")
    _ok($iUpdate > 0 And $iBounds > $iUpdate, "Engine_Frame releve la zone ancree apres la simulation")
    _ok(StringInStr(_Test_DarkFuncBody($sEngine, "Engine_Reset"), "Particle_SetSpawnScreenAnchored(False)") > 0, _
            "Engine_Reset referme le mode d'emission")

    ; La composition decoupe la couche d'apres ce rectangle.
    Local $sComposite = _Test_DarkFuncBody($sGfx, "Gfx_Composite")
    _ok(StringInStr($sComposite, "Engine_GetScreenAnchoredBounds(") > 0, "Gfx_Composite lit la zone ancree")
    _ok(StringInStr($sComposite, "GfxCompositeRules_Split(") > 0, "Gfx_Composite decoupe la couche")

    ; Les deux emetteurs du HUD sont encadres, et tout encadrement est referme.
    _ok(_Test_GcrBracketed(_Test_DarkFuncBody($sOrb, "HudOrbFx_Update"), "Fx_Orb("), _
            "l'orbe est emise ancree a l'ecran")
    _ok(_Test_GcrBracketed(_Test_DarkFuncBody($sLoss, "HudLifeLossFx_PlayShine"), "Fx_ShineMC("), _
            "les etincelles de la jauge sont emises ancrees a l'ecran")
    _Test_GcrBracketsBalanced()
EndFunc

Func _Test_GcrRect(ByRef $aRects, $iRow)
    Return $aRects[$iRow][$GCR_SRC_X] & "," & $aRects[$iRow][$GCR_SRC_Y] & "," & $aRects[$iRow][$GCR_W] & "," & _
            $aRects[$iRow][$GCR_H] & "," & $aRects[$iRow][$GCR_DST_X] & "," & $aRects[$iRow][$GCR_DST_Y]
EndFunc

; Rejoue un decoupage dans une grille de destination. Verifie :
;   - chaque rectangle tient dans la couche et dans le buffer, largeur multiple de 4 ;
;   - aucun pixel de destination n'est ecrit deux fois ;
;   - le dernier rectangle (la zone ancree) est lu SANS decalage, les autres AVEC ;
;   - le rectangle ancre n'est lu que par la zone : aucune bande decalee ne le
;     redepose ailleurs ;
;   - la zone couvre le rectangle ancre ;
;   - aucune colonne n'est laissee a nu contre la zone ($bCheckGaps).
Func _Test_GcrScenario($iViewX, $iViewY, $iOffX, $iOffY, $iAncL, $iAncT, $iAncR, $iAncB, $sName, $bCheckGaps = True)
    Local $sLabel = $sName & " (vue " & $iViewX & "," & $iViewY & ", decalage " & $iOffX & "," & $iOffY & ")"
    Local $aRects[$GCR_MAX_RECTS][$GCR_FIELDS]
    Local $iCount = GfxCompositeRules_Split($aRects, $TGC_LAYER_W, $TGC_LAYER_H, $iViewX, $iViewY, $iOffX, $iOffY, _
            $TGC_TARGET_W, $TGC_TARGET_H, True, $iAncL, $iAncT, $iAncR, $iAncB)
    If $iCount < 1 Then
        _ok(False, $sLabel & " : au moins un rectangle")
        Return
    EndIf

    ; Le rectangle ancre, ramene a la couche.
    Local $iAL = ($iAncL < 0) ? 0 : $iAncL
    Local $iAT = ($iAncT < 0) ? 0 : $iAncT
    Local $iAR = ($iAncR > $TGC_LAYER_W) ? $TGC_LAYER_W : $iAncR
    Local $iAB = ($iAncB > $TGC_LAYER_H) ? $TGC_LAYER_H : $iAncB

    Local $aHits[$TGC_TARGET_W][$TGC_TARGET_H]
    Local $iZone = $iCount - 1
    Local $bBounds = True, $bWidths = True, $bSource = True, $bLeak = False, $iOverlap = 0
    Local $iSx, $iSy, $iW, $iH, $iDx, $iDy, $iExpX, $iExpY
    For $r = 0 To $iCount - 1
        $iSx = $aRects[$r][$GCR_SRC_X]
        $iSy = $aRects[$r][$GCR_SRC_Y]
        $iW = $aRects[$r][$GCR_W]
        $iH = $aRects[$r][$GCR_H]
        $iDx = $aRects[$r][$GCR_DST_X]
        $iDy = $aRects[$r][$GCR_DST_Y]
        If $iW <= 0 Or $iH <= 0 Or Mod($iW, $GCR_WIDTH_STEP) <> 0 Then $bWidths = False
        If $iSx < 0 Or $iSy < 0 Or $iSx + $iW > $TGC_LAYER_W Or $iSy + $iH > $TGC_LAYER_H Then $bBounds = False
        If $iDx < 0 Or $iDy < 0 Or $iDx + $iW > $TGC_TARGET_W Or $iDy + $iH > $TGC_TARGET_H Then $bBounds = False
        ; Origine attendue de la lecture : sans decalage pour la zone, avec pour les bandes.
        $iExpX = $iDx - $iViewX
        $iExpY = $iDy - $iViewY
        If $r <> $iZone Then
            $iExpX -= $iOffX
            $iExpY -= $iOffY
            ; Une bande decalee ne lit jamais le rectangle ancre.
            If $iSx < $iAR And $iSx + $iW > $iAL And $iSy < $iAB And $iSy + $iH > $iAT Then $bLeak = True
        EndIf
        If $iSx <> $iExpX Or $iSy <> $iExpY Then $bSource = False
        If Not $bBounds Then ContinueLoop
        For $x = $iDx To $iDx + $iW - 1
            For $y = $iDy To $iDy + $iH - 1
                If $aHits[$x][$y] <> 0 Then $iOverlap += 1
                $aHits[$x][$y] = $r + 1
            Next
        Next
    Next
    _ok($bBounds, $sLabel & " : rectangles dans la couche et dans le buffer")
    _ok($bWidths, $sLabel & " : largeurs multiples de 4")
    _eq($iOverlap, 0, $sLabel & " : aucun pixel compose deux fois")
    _ok($bSource, $sLabel & " : zone lue sans decalage, bandes lues decalees")
    _ok(Not $bLeak, $sLabel & " : aucune bande decalee ne redepose le rectangle ancre")
    If Not $bBounds Then Return

    ; La zone couvre le rectangle ancre (la ou il est dans le buffer).
    Local $bCovered = True
    For $x = $iAL To $iAR - 1
        For $y = $iAT To $iAB - 1
            If $iViewX + $x >= $TGC_TARGET_W Or $iViewY + $y >= $TGC_TARGET_H Then ContinueLoop
            If $aHits[$iViewX + $x][$iViewY + $y] <> $iZone + 1 Then $bCovered = False
        Next
    Next
    _ok($bCovered, $sLabel & " : la zone couvre le rectangle ancre")
    If Not $bCheckGaps Then Return

    ; Aucune colonne a nu contre la zone : dans la game view, le pixel voisin de son
    ; bord gauche ou droit est compose des qu'il appartient a la couche decalee.
    Local $iZx = $aRects[$iZone][$GCR_DST_X]
    Local $iZy = $aRects[$iZone][$GCR_DST_Y]
    Local $iZw = $aRects[$iZone][$GCR_W]
    Local $iZh = $aRects[$iZone][$GCR_H]
    Local $iGaps = 0, $iNx, $iLayerX, $iLayerY
    For $y = $iZy To $iZy + $iZh - 1
        $iLayerY = $y - $iViewY - $iOffY
        If $iLayerY < 0 Or $iLayerY >= $TGC_LAYER_H Then ContinueLoop
        For $iSide = 0 To 1
            $iNx = ($iSide = 0) ? ($iZx - 1) : ($iZx + $iZw)
            If $iNx < 0 Or $iNx >= $TGC_TARGET_W Then ContinueLoop
            If $iNx < $iViewX Or $iNx >= $iViewX + $TGC_LAYER_W Then ContinueLoop
            $iLayerX = $iNx - $iViewX - $iOffX
            If $iLayerX < 0 Or $iLayerX >= $TGC_LAYER_W Then ContinueLoop
            If $aHits[$iNx][$y] = 0 Then $iGaps += 1
        Next
    Next
    _eq($iGaps, 0, $sLabel & " : aucune colonne a nu contre la zone")
EndFunc

; Vrai si l'appel $sCall est entre l'ouverture et la fermeture du mode ancre.
Func _Test_GcrBracketed($sBody, $sCall)
    Local $iBegin = StringInStr($sBody, "Engine_BeginScreenAnchored()")
    Local $iCall = StringInStr($sBody, $sCall)
    Local $iEnd = StringInStr($sBody, "Engine_EndScreenAnchored()")
    Return ($iBegin > 0 And $iCall > $iBegin And $iEnd > $iCall)
EndFunc

; Tout module qui ouvre le mode ancre le referme : un encadrement laisse ouvert
; ancrerait a l'ecran tous les effets du monde emis ensuite.
Func _Test_GcrBracketsBalanced()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then
        _ok(False, "sources lisibles")
        Return
    EndIf
    Local $sFile, $sSrc, $iBegin, $iEnd, $iUsers = 0
    While True
        $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        $sSrc = FileRead($sDir & $sFile)
        StringReplace($sSrc, "Engine_BeginScreenAnchored()", "")
        $iBegin = @extended
        StringReplace($sSrc, "Engine_EndScreenAnchored()", "")
        $iEnd = @extended
        If $iBegin = 0 And $iEnd = 0 Then ContinueLoop
        $iUsers += 1
        _eq($iEnd, $iBegin, $sFile & " : chaque ouverture du mode ancre est refermee")
    WEnd
    FileClose($hSearch)
    _eq($iUsers, 2, "deux modules emettent pour le HUD (l'orbe et ses etincelles)")
EndFunc

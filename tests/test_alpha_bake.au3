#include-once
#include <GDIPlus.au3>
#include "..\src\engine\AlphaBake.au3"
#include "_assert.au3"

; Bitmaps precuits a opacite constante (issue #1189).
;
; Le jeu remplace des dessins par matrice de couleur -- lumiere des fenetres,
; ombre au sol, halo de l'ordinateur -- par le blit d'une copie cuite une fois.
; Trois choses peuvent casser sans bruit :
;
;   1. L'IDENTITE DU RENDU. Le gain n'a de valeur que si l'image ne change pas :
;      le blit de la copie doit donner EXACTEMENT les pixels du dessin par
;      matrice, a l'echelle et sur un fond quelconques. Compare ici octet par
;      octet, sur les feuilles et les alphas reels du jeu, avec un temoin negatif
;      (un alpha decale doit differer, sinon la comparaison ne prouve rien).
;      La copie est comparee sous ses deux formes : a la taille de la source puis
;      agrandie au blit, et deja agrandie puis blittee en 1:1 (issue #1193) --
;      celle que le jeu utilise, y compris pour UNE case d'une feuille.
;   2. LE CACHE. Une entree par couple (source, alpha), reutilisee ; un plafond
;      qui rend 0 au lieu de grossir ; un retrait par source.
;   3. LE CABLAGE (lecture statique de src\). Une source disposee sans retrait
;      laisse sa copie a une adresse que GDI+ reutilisera : une autre image
;      recevrait alors la copie de l'ancienne (piege de l'issue #1077).

; Contexte regle comme la vue de jeu : voisin le plus proche, demi-pixel.
Func _Test_AlphaBakeTarget(ByRef $hGraphics, $iW, $iH)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
    $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    ; Fond varie : un fond uni masquerait une erreur de melange.
    Local $hBrush = _GDIPlus_LineBrushCreate(0, 0, $iW, $iH, 0xFF102030, 0xFFE0C090, 0)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $iW, $iH, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    Return $hBitmap
EndFunc

; Nombre d'octets differents entre deux bitmaps de meme taille.
Func _Test_AlphaBakeDiff($hA, $hB, $iW, $iH)
    Local $tA = _GDIPlus_BitmapLockBits($hA, 0, 0, $iW, $iH, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    Local $tB = _GDIPlus_BitmapLockBits($hB, 0, 0, $iW, $iH, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    Local $tBytesA = DllStructCreate("byte[" & $iW * $iH * 4 & "]", DllStructGetData($tA, "Scan0"))
    Local $tBytesB = DllStructCreate("byte[" & $iW * $iH * 4 & "]", DllStructGetData($tB, "Scan0"))
    Local $bA = DllStructGetData($tBytesA, 1)
    Local $bB = DllStructGetData($tBytesB, 1)
    _GDIPlus_BitmapUnlockBits($hA, $tA)
    _GDIPlus_BitmapUnlockBits($hB, $tB)

    Local $iDiff = 0
    If Not ($bA == $bB) Then
        For $i = 1 To $iW * $iH * 4
            If BinaryMid($bA, $i, 1) <> BinaryMid($bB, $i, 1) Then $iDiff += 1
        Next
    EndIf
    Return $iDiff
EndFunc

; Dessine la zone ($iSrcX, 0, $iW, hauteur) de $hSource deux fois agrandie sur
; deux fonds identiques -- par matrice a $fAlpha d'un cote, par blit de la copie
; cuite a $fBakeAlpha et a l'echelle $iScale de l'autre -- et rend le nombre
; d'octets differents (-1 si la copie n'a pas pu etre cuite). $iW = 0 : toute
; la largeur. A l'echelle 1 la copie est agrandie au blit ; a l'echelle 2 elle
; l'est deja, et se pose en 1:1.
Func _Test_AlphaBakeCompare($hSource, $fAlpha, $fBakeAlpha, $iScale = 1, $iSrcX = 0, $iW = 0)
    If $iW = 0 Then $iW = _GDIPlus_ImageGetWidth($hSource)
    Local $iH = _GDIPlus_ImageGetHeight($hSource)
    Local $iDstW = $iW * 2, $iDstH = $iH * 2
    Local $iViewW = $iDstW + 12, $iViewH = $iDstH + 12

    Local $hMatrixGfx = 0, $hBakedGfx = 0
    Local $hMatrixView = _Test_AlphaBakeTarget($hMatrixGfx, $iViewW, $iViewH)
    Local $hBakedView = _Test_AlphaBakeTarget($hBakedGfx, $iViewW, $iViewH)

    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    _GDIPlus_GraphicsDrawImageRectRect($hMatrixGfx, $hSource, $iSrcX, 0, $iW, $iH, 6, 6, $iDstW, $iDstH, $hAttributes)
    _GDIPlus_ImageAttributesDispose($hAttributes)

    Local $iDiff = -1
    Local $hBaked = AlphaBake_Get($hSource, $fBakeAlpha, $iScale)
    If $hBaked <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hBakedGfx, $hBaked, $iSrcX * $iScale, 0, $iW * $iScale, $iH * $iScale, _
                6, 6, $iDstW, $iDstH)
    EndIf
    _GDIPlus_GraphicsDispose($hMatrixGfx)
    _GDIPlus_GraphicsDispose($hBakedGfx)
    If $hBaked <> 0 Then $iDiff = _Test_AlphaBakeDiff($hMatrixView, $hBakedView, $iViewW, $iViewH)
    _GDIPlus_BitmapDispose($hMatrixView)
    _GDIPlus_BitmapDispose($hBakedView)
    Return $iDiff
EndFunc

; Image du jeu, chargee comme Render_LoadImage (copie PARGB).
Func _Test_AlphaBakeLoad($sRelativePath)
    Local $hImage = _GDIPlus_ImageLoadFromFile(@ScriptDir & "\..\" & $sRelativePath)
    If $hImage = 0 Then Return 0
    Local $hPremultiplied = _GDIPlus_BitmapCloneArea($hImage, 0, 0, _GDIPlus_ImageGetWidth($hImage), _
            _GDIPlus_ImageGetHeight($hImage), $GDIP_PXF32PARGB)
    _GDIPlus_ImageDispose($hImage)
    Return $hPremultiplied
EndFunc

; Disque a bord degrade en ARGB non premultiplie, comme le halo de l'ordinateur
; (HomeLight_GetComputerGlow).
Func _Test_AlphaBakeDisc($iSize, $iRgb)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iSize, $iSize)
    Local $tLock = _GDIPlus_BitmapLockBits($hBitmap, 0, 0, $iSize, $iSize, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    Local $tPixels = DllStructCreate("int[" & $iSize * $iSize & "]", DllStructGetData($tLock, "Scan0"))
    Local $fRadius = $iSize / 2
    For $y = 0 To $iSize - 1
        For $x = 0 To $iSize - 1
            Local $fD = Sqrt(($x + 0.5 - $fRadius) ^ 2 + ($y + 0.5 - $fRadius) ^ 2)
            Local $fA = 1 - ($fD / $fRadius)
            If $fA < 0 Then $fA = 0
            DllStructSetData($tPixels, 1, BitOR(BitShift(Int($fA * 255), -24), $iRgb), $y * $iSize + $x + 1)
        Next
    Next
    _GDIPlus_BitmapUnlockBits($hBitmap, $tLock)
    Return $hBitmap
EndFunc

Func _Test_AlphaBakeFuncBody($sSource, $sFunc)
    Local $iStart = StringInStr($sSource, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSource, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSource, $iStart, $iEnd - $iStart)
EndFunc

Func Test_AlphaBake()
    _Test_Section("Bitmaps precuits a opacite constante (#1189)")
    _GDIPlus_Startup()
    AlphaBake_DisposeAll()

    ; --- 1. Identite du rendu ---------------------------------------------------
    Local $hSun = _Test_AlphaBakeLoad("assets\images\classroom\soleil_anim.png")
    Local $hShadow = _Test_AlphaBakeLoad("assets\images\gfx\shadow.png")
    Local $hDisc = _Test_AlphaBakeDisc(32, 0xBFE4FF)
    _ok($hSun <> 0 And $hShadow <> 0 And $hDisc <> 0, "les images de test sont chargees")
    If $hSun = 0 Or $hShadow = 0 Or $hDisc = 0 Then
        _GDIPlus_Shutdown()
        Return
    EndIf

    ; Lumiere des fenetres : l'alpha de chacune des trois salles
    ; (DecorAnimRules_WindowSunAlpha).
    _eq(_Test_AlphaBakeCompare($hSun, 0.85 * 0.277 / (1 - 0.277), 0.85 * 0.277 / (1 - 0.277)), 0, "lumiere des fenetres, salle 0 : memes pixels")
    _eq(_Test_AlphaBakeCompare($hSun, 0.85, 0.85), 0, "lumiere des fenetres, salle 1 : memes pixels")
    _eq(_Test_AlphaBakeCompare($hSun, 0.85 * 0.477 / (1 - 0.477), 0.85 * 0.477 / (1 - 0.477)), 0, "lumiere des fenetres, salle 2 : memes pixels")
    _eq(_Test_AlphaBakeCompare($hShadow, 0.3, 0.3), 0, "ombre au sol : memes pixels")
    ; Source ARGB non premultipliee, aux deux alphas du halo de l'ordinateur.
    _eq(_Test_AlphaBakeCompare($hDisc, 0.125, 0.125), 0, "halo, lumiere allumee : memes pixels")
    _eq(_Test_AlphaBakeCompare($hDisc, 0.25, 0.25), 0, "halo, lumiere eteinte : memes pixels")
    ; Temoin negatif : un alpha decale DOIT se voir, sinon les egalites ci-dessus
    ; ne prouvent rien.
    _ok(_Test_AlphaBakeCompare($hDisc, 0.5, 0.6) > 0, "temoin : un alpha different donne d'autres pixels")

    ; Copie deja agrandie, posee en 1:1 (issue #1193) : la forme que le jeu blitte.
    Local $fRoom0 = 0.85 * 0.277 / (1 - 0.277)
    _eq(_Test_AlphaBakeCompare($hSun, $fRoom0, $fRoom0, 2), 0, "pre-agrandie, feuille entiere : memes pixels")
    ; Une case de la feuille (112 de large) : faisceau large, puis faisceau etroit.
    _eq(_Test_AlphaBakeCompare($hSun, $fRoom0, $fRoom0, 2, 0, 112), 0, "pre-agrandie, 1re case de la feuille : memes pixels")
    _eq(_Test_AlphaBakeCompare($hSun, 0.85, 0.85, 2, 112, 112), 0, "pre-agrandie, 2e case de la feuille : memes pixels")
    _eq(_Test_AlphaBakeCompare($hShadow, 0.3, 0.3, 2), 0, "pre-agrandie, ombre au sol : memes pixels")
    _eq(_Test_AlphaBakeCompare($hDisc, 0.125, 0.125, 2), 0, "pre-agrandie, halo : memes pixels")
    ; Opacite 1 : simple copie pre-agrandie d'un asset redessine a chaque frame.
    Local $hDesk = _Test_AlphaBakeLoad("assets\images\classroom\deco_bureau.png")
    _ok($hDesk <> 0, "l'asset du bureau est charge")
    If $hDesk <> 0 Then
        _eq(_Test_AlphaBakeCompare($hDesk, 1, 1, 2), 0, "pre-agrandie, asset opaque a l'opacite 1 : memes pixels")
        AlphaBake_Drop($hDesk)
        _GDIPlus_BitmapDispose($hDesk)
    EndIf
    _ok(_Test_AlphaBakeCompare($hDisc, 0.5, 0.6, 2) > 0, "temoin : pre-agrandie aussi, un alpha different se voit")

    ; --- 2. Le cache --------------------------------------------------------------
    AlphaBake_DisposeAll()
    _eq($g_iAlphaBakeCount, 0, "cache vide apres AlphaBake_DisposeAll")
    _eq(AlphaBake_Get(0, 0.5), 0, "source nulle : pas de copie")

    Local $hFirst = AlphaBake_Get($hShadow, 0.3)
    _ok($hFirst <> 0 And $hFirst <> $hShadow, "la copie est un bitmap distinct de la source")
    _eq(_GDIPlus_ImageGetWidth($hFirst) & "x" & _GDIPlus_ImageGetHeight($hFirst), _
            _GDIPlus_ImageGetWidth($hShadow) & "x" & _GDIPlus_ImageGetHeight($hShadow), "la copie a la taille de la source")
    _eq(AlphaBake_Get($hShadow, 0.3), $hFirst, "meme source, meme alpha : la meme copie")
    _eq($g_iAlphaBakeCount, 1, "une seule entree pour un couple repete")
    _ok(AlphaBake_Get($hShadow, 0.6) <> $hFirst, "autre alpha : une autre copie")
    Local $hScaled = AlphaBake_Get($hShadow, 0.3, 2)
    _ok($hScaled <> 0 And $hScaled <> $hFirst, "autre echelle : une autre copie")
    _eq(_GDIPlus_ImageGetWidth($hScaled) & "x" & _GDIPlus_ImageGetHeight($hScaled), _
            (_GDIPlus_ImageGetWidth($hShadow) * 2) & "x" & (_GDIPlus_ImageGetHeight($hShadow) * 2), "la copie agrandie fait deux fois la source")
    _eq(AlphaBake_Get($hShadow, 0.3, 2), $hScaled, "meme source, meme alpha, meme echelle : la meme copie")
    _eq(AlphaBake_Get($hShadow, 0.3, 0), 0, "echelle nulle : pas de copie")
    Local $hOther = AlphaBake_Get($hDisc, 0.3)
    _ok($hOther <> 0 And $hOther <> $hFirst, "autre source : une autre copie")
    _eq($g_iAlphaBakeCount, 4, "quatre triplets, quatre entrees")

    ; Retrait d'une source : ses copies partent, celles des autres restent.
    AlphaBake_Drop($hShadow)
    _eq($g_iAlphaBakeCount, 1, "AlphaBake_Drop retire toutes les copies de la source")
    _eq(AlphaBake_Get($hDisc, 0.3), $hOther, "AlphaBake_Drop ne touche pas aux autres sources")
    AlphaBake_Drop($hShadow)
    _eq($g_iAlphaBakeCount, 1, "AlphaBake_Drop d'une source absente : sans effet")

    ; Plafond : un alpha qui varie ne fait pas grossir le cache sans fin.
    AlphaBake_DisposeAll()
    Local $bFilled = True
    For $i = 1 To $ALPHA_BAKE_MAX
        If AlphaBake_Get($hShadow, $i / 1000) = 0 Then $bFilled = False
    Next
    _ok($bFilled, "le cache accepte $ALPHA_BAKE_MAX entrees")
    _eq(AlphaBake_Get($hShadow, 0.999), 0, "cache plein : 0, l'appelant garde la matrice")
    _ok(AlphaBake_Get($hShadow, 1 / 1000) <> 0, "cache plein : les entrees existantes restent servies")
    _eq($g_iAlphaBakeCount, $ALPHA_BAKE_MAX, "cache plein : le compteur ne depasse pas le plafond")

    AlphaBake_DisposeAll()
    AlphaBake_DisposeAll()
    _eq($g_iAlphaBakeCount, 0, "AlphaBake_DisposeAll est idempotent")

    _GDIPlus_BitmapDispose($hSun)
    _GDIPlus_BitmapDispose($hShadow)
    _GDIPlus_BitmapDispose($hDisc)
    _GDIPlus_Shutdown()

    ; --- 3. Le cablage --------------------------------------------------------------
    Local $sCore = FileRead(@ScriptDir & "\..\src\engine\GraphicsCore.au3")
    Local $sDecor = FileRead(@ScriptDir & "\..\src\DecorAnims.au3")
    Local $sLight = FileRead(@ScriptDir & "\..\src\HomeLight.au3")
    _ok($sCore <> "" And $sDecor <> "" And $sLight <> "", "les sources sont lisibles")

    ; Le jeu passe par le point d'entree qui inscrit le disposer au registre.
    Local $sEntry = _Test_AlphaBakeFuncBody($sCore, "Render_GetAlphaBakedBitmap")
    _ok(StringInStr($sEntry, 'Render_RegisterDisposer("AlphaBake_DisposeAll")', 1) > 0, _
            "Render_GetAlphaBakedBitmap inscrit AlphaBake_DisposeAll au registre des disposers")
    _ok(StringInStr(_Test_AlphaBakeFuncBody($sCore, "Render_DrawCharacterShadow"), "Render_GetAlphaBakedBitmap(", 1) > 0, _
            "l'ombre au sol lit sa copie precuite")
    _ok(StringInStr(_Test_AlphaBakeFuncBody($sDecor, "DecorAnim_DrawWorld"), "Render_GetAlphaBakedBitmap(", 1) > 0, _
            "le decor anime lit sa feuille precuite")
    _ok(StringInStr(_Test_AlphaBakeFuncBody($sLight, "HomeLight_DrawComputerGlow"), "Render_GetAlphaBakedBitmap(", 1) > 0, _
            "le halo de l'ordinateur lit sa copie precuite")
    _ok(StringInStr(_Test_AlphaBakeFuncBody($sCore, "Render_DrawAssetWorldPrescaledToGraphics"), _
            "Render_GetAlphaBakedBitmap($g_aAssets[$iAsset], 1, $WORLD_RENDER_SCALE)", 1) > 0, _
            "un asset redessine par frame lit sa copie pre-agrandie")

    ; Une source disposee en cours de session retire ses copies AVANT de rendre
    ; son adresse.
    Local $sDecorDispose = _Test_AlphaBakeFuncBody($sDecor, "DecorAnim_Dispose")
    Local $iDrop = StringInStr($sDecorDispose, "AlphaBake_Drop(", 1)
    _ok($iDrop > 0 And $iDrop < StringInStr($sDecorDispose, "_GDIPlus_ImageDispose(", 1), _
            "DecorAnim_Dispose retire les copies avant de disposer la feuille")
    Local $sLightDispose = _Test_AlphaBakeFuncBody($sLight, "HomeLight_Dispose")
    $iDrop = StringInStr($sLightDispose, "AlphaBake_Drop(", 1)
    _ok($iDrop > 0 And $iDrop < StringInStr($sLightDispose, "_GDIPlus_BitmapDispose(", 1), _
            "HomeLight_Dispose retire les copies avant de disposer le halo")
EndFunc

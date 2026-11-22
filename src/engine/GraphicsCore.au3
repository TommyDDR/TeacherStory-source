; Feuille dont chaque case est retournee horizontalement SUR PLACE (la case
; (rangee, colonne) reste a la meme position).
; Une seule inversion GDI+ de la feuille entiere, puis une bande pleine hauteur
; par colonne pour remettre les colonnes dans l'ordre (#1141). Dessiner case par
; case avec une transformation miroir coutait un DrawImage par case, dont le cout
; croit avec la taille de la source en GDI+ x86 : plus de 10 s au demarrage pour
; la feuille de James reconstruite depuis l'original (55 x 33 cases).
Func Render_CreateMirroredSpriteSheet($hSourceImage, $iFrameWidth, $iFrameHeight)
    If $hSourceImage = 0 Then
        Return 0
    EndIf

    Local $iSheetWidth = _GDIPlus_ImageGetWidth($hSourceImage)
    Local $iSheetHeight = _GDIPlus_ImageGetHeight($hSourceImage)
    If $iSheetWidth < 1 Or $iSheetHeight < 1 Or $iFrameWidth < 1 Or $iFrameHeight < 1 Then
        Return 0
    EndIf

    ; Feuille entiere en miroir : la colonne c s'y trouve a la place de la
    ; colonne (dernieres - c), son contenu deja retourne.
    Local $hFlipped = _GDIPlus_BitmapCloneArea($hSourceImage, 0, 0, $iSheetWidth, $iSheetHeight, $GDIP_PXF32PARGB)
    If $hFlipped = 0 Then
        Return 0
    EndIf
    _GDIPlus_ImageRotateFlip($hFlipped, 4) ; RotateNoneFlipX

    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iSheetWidth, $iSheetHeight, $hGraphics)
    If $hBitmap = 0 Then
        _GDIPlus_BitmapDispose($hFlipped)
        Return 0
    EndIf
    Render_ConfigurePixelArtGraphics($hGraphics)
    _GDIPlus_GraphicsSetCompositingMode($hGraphics, 1) ; copie brute

    ; Seules les cases entieres sont reprises, comme avant : une marge qui ne
    ; forme pas une case complete reste transparente.
    Local $iCols = Int($iSheetWidth / $iFrameWidth)
    Local $iUsedHeight = Int($iSheetHeight / $iFrameHeight) * $iFrameHeight
    For $iCol = 0 To $iCols - 1
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hFlipped, $iSheetWidth - ($iCol + 1) * $iFrameWidth, 0, _
                $iFrameWidth, $iUsedHeight, $iCol * $iFrameWidth, 0, $iFrameWidth, $iUsedHeight)
    Next

    _GDIPlus_GraphicsDispose($hGraphics)
    _GDIPlus_BitmapDispose($hFlipped)
    Return $hBitmap
EndFunc

Func Render_CreateFadedSpriteSheet($hSourceImage, $iFrameWidth, $iFrameHeight, $iAlpha = 30)
    If $hSourceImage = 0 Then
        Return 0
    EndIf

    Local $iSheetWidth = _GDIPlus_ImageGetWidth($hSourceImage)
    Local $iSheetHeight = _GDIPlus_ImageGetHeight($hSourceImage)
    If $iSheetWidth < 1 Or $iSheetHeight < 1 Then
        Return 0
    EndIf

    ; ARGB explicite (issue #979) : ce bitmap n'est pas la cible d'un contexte
    ; graphique mais d'un _GDIPlus_BitmapLockBits, et le calcul d'alpha plus bas
    ; n'a de sens que sur des composantes non premultipliees.
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iSheetWidth, $iSheetHeight, $GDIP_PXF32ARGB)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Local $iRows = Int($iSheetHeight / $iFrameHeight)
    Local $iCols = Int($iSheetWidth / $iFrameWidth)
    Local $tSrcData = _GDIPlus_BitmapLockBits($hSourceImage, 0, 0, $iSheetWidth, $iSheetHeight, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Local $tDstData = _GDIPlus_BitmapLockBits($hBitmap, 0, 0, $iSheetWidth, $iSheetHeight, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($hSourceImage, $tSrcData)
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Local $iSrcStride = Abs($tSrcData.Stride)
    Local $iDstStride = Abs($tDstData.Stride)
    Local $tSrcBytes = DllStructCreate("byte[" & ($iSrcStride * $iSheetHeight) & "]", $tSrcData.Scan0)
    Local $tDstBytes = DllStructCreate("byte[" & ($iDstStride * $iSheetHeight) & "]", $tDstData.Scan0)

    For $iRow = 0 To $iRows - 1
        For $iCol = 0 To $iCols - 1
            Local $iFrameX = $iCol * $iFrameWidth
            Local $iFrameY = $iRow * $iFrameHeight

            For $y = 0 To $iFrameHeight - 1
                Local $iSrcRow = $iFrameY + $y
                Local $iDstRow = $iFrameY + $y
                Local $iSrcRowOffset = $iSrcRow * $iSrcStride
                Local $iDstRowOffset = $iDstRow * $iDstStride
                If $tSrcData.Stride < 0 Then
                    $iSrcRowOffset = ($iSheetHeight - 1 - $iSrcRow) * $iSrcStride
                EndIf
                If $tDstData.Stride < 0 Then
                    $iDstRowOffset = ($iSheetHeight - 1 - $iDstRow) * $iDstStride
                EndIf

                For $x = 0 To $iFrameWidth - 1
                    Local $iColOffset = $iFrameX + $x
                    Local $iSrcOffset = $iSrcRowOffset + ($iColOffset * 4)
                    Local $iAlphaValue = DllStructGetData($tSrcBytes, 1, $iSrcOffset + 4)
                    If $iAlphaValue = 0 Then
                        ContinueLoop
                    EndIf

                    Local $iDstOffset = $iDstRowOffset + ($iColOffset * 4)
                    DllStructSetData($tDstBytes, 1, DllStructGetData($tSrcBytes, 1, $iSrcOffset + 1), $iDstOffset + 1)
                    DllStructSetData($tDstBytes, 1, DllStructGetData($tSrcBytes, 1, $iSrcOffset + 2), $iDstOffset + 2)
                    DllStructSetData($tDstBytes, 1, DllStructGetData($tSrcBytes, 1, $iSrcOffset + 3), $iDstOffset + 3)
                    DllStructSetData($tDstBytes, 1, Int(($iAlphaValue * $iAlpha) / 255), $iDstOffset + 4)
                Next
            Next
        Next
    Next

    _GDIPlus_BitmapUnlockBits($hBitmap, $tDstData)
    _GDIPlus_BitmapUnlockBits($hSourceImage, $tSrcData)

    Return $hBitmap
EndFunc

; --- Passage en PARGB d'un buffer fini (issue #1039) ------------------------
; A appeler sur un bitmap ARGB une fois ses pixels ECRITS (LockBits termine, plus
; aucune ecriture prevue) et seulement s'il sera BLITTE tel quel : GDI+ blende
; les sources premultipliees ~3x plus vite, la premultiplication par pixel etant
; sinon refaite a chaque DrawImage. Meme conversion que pour les assets charges
; (cf. Render_LoadImage).
;
; A NE PAS appeler sur un bitmap qui sert de SOURCE A UNE MATRICE DE COULEUR
; (ImageAttributes) : une matrice s'applique sur des composantes NON
; premultipliees, et la conversion ferait deriver le resultat -- c'est ce qui
; avait fait ecarter la conversion en #565. Ni, evidemment, sur un buffer encore
; destine a LockBits.
;
; Renvoie la copie PARGB et libere l'original ; renvoie l'original inchange si la
; copie echoue (perte de perf, jamais de perte d'image).
Func Render_MakePremultipliedBitmap($hBitmap)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hBitmap)
    Local $iHeight = _GDIPlus_ImageGetHeight($hBitmap)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return $hBitmap
    EndIf

    Local $hPremultiplied = _GDIPlus_BitmapCloneArea($hBitmap, 0, 0, $iWidth, $iHeight, $GDIP_PXF32PARGB)
    If $hPremultiplied = 0 Then
        Return $hBitmap
    EndIf

    _GDIPlus_BitmapDispose($hBitmap)
    Return $hPremultiplied
EndFunc

; --- Bitmap hors ecran + son contexte graphique (issue #979) ----------------
; Alloue un bitmap et son contexte graphique en un appel, avec le nettoyage du
; bitmap si le contexte echoue. Renvoie le bitmap (0 en cas d'echec) et remonte
; le contexte par $hGraphics.
;
; REGLE DU FORMAT DE PIXEL, respectee partout dans le projet :
;   - cible d'un contexte graphique       -> $GDIP_PXF32PARGB (defaut ici) ;
;   - buffer destine a _GDIPlus_BitmapLockBits -> $GDIP_PXF32ARGB, parce qu'un
;     calcul d'alpha direct n'a de sens que sur des composantes NON
;     premultipliees (cf. commentaire de RenderWorld.au3).
; Les buffers du second type ne creent pas de contexte : ils n'utilisent pas ce
; helper et appellent _GDIPlus_BitmapCreateFromScan0 avec leur format explicite.
;
; L'appelant reste proprietaire des deux handles (GraphicsDispose puis
; BitmapDispose, ou enregistrement d'un disposer pour un cache).
Func Render_CreateOffscreenBitmap($iWidth, $iHeight, ByRef $hGraphics, $iPixelFormat = $GDIP_PXF32PARGB)
    $hGraphics = 0
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $iPixelFormat)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Return $hBitmap
EndFunc

; Reglages « pixel art » : voisin le plus proche, demi-pixel corrige, pas
; d'antialiasing de forme, hint de texte du projet. Un InterpolationMode perdu
; rend le rendu flou (issue #573), un GraphicsClear perdu laisse un bord noir.
; A n'utiliser que sur les contextes qui posaient EXACTEMENT ces quatre modes.
Func Render_ConfigurePixelArtGraphics($hGraphics, $bClear = True)
    If $hGraphics = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hGraphics, $TEXT_RENDER_HINT)
    If $bClear Then
        _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    EndIf
EndFunc

; Reglages « formes lissees » : antialiasing haute qualite, pour les textures
; peintes a la main (bouffees de fumee, halos) et non pour du sprite.
Func Render_ConfigureSmoothGraphics($hGraphics, $bClear = True)
    If $hGraphics = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 2)
    If $bClear Then
        _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    EndIf
EndFunc

Func Render_CreateBitmapFromImageFrame($hImage, $iSrcX, $iSrcY, $iSrcWidth, $iSrcHeight)
    If $hImage = 0 Or $iSrcWidth < 1 Or $iSrcHeight < 1 Then
        Return 0
    EndIf

    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iSrcWidth, $iSrcHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Render_ConfigurePixelArtGraphics($hGraphics)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, $iSrcX, $iSrcY, $iSrcWidth, $iSrcHeight, 0, 0, $iSrcWidth, $iSrcHeight)
    _GDIPlus_GraphicsDispose($hGraphics)

    Return $hBitmap
EndFunc

Func Render_CreateMirroredBitmap($hSourceBitmap)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hSourceBitmap)
    Local $iHeight = _GDIPlus_ImageGetHeight($hSourceBitmap)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Render_ConfigurePixelArtGraphics($hGraphics)
    _GDIPlus_GraphicsTranslateTransform($hGraphics, $iWidth, 0)
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hSourceBitmap, 0, 0, $iWidth, $iHeight)
    _GDIPlus_GraphicsResetTransform($hGraphics)
    _GDIPlus_GraphicsDispose($hGraphics)

    Return $hBitmap
EndFunc

Func Render_CreateFadeImageAttributes($fAlpha)
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf

    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then
        Return 0
    EndIf

    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    Return $hAttributes
EndFunc

Func Render_ApplyFadeImageAttributes($fAlpha)
    If $g_hFadeImageAttributes = 0 Then Return 0
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($g_hFadeImageAttributes, 0, True, $tMatrix)
    Return $g_hFadeImageAttributes
EndFunc

; Copie PARGB de $hSource cuite a l'opacite CONSTANTE $fAlpha (issue #1189), a
; blitter sans attributs a la place d'un dessin par matrice de couleur : meme
; image au pixel pres, ~5 fois moins cher. Rend 0 quand la copie n'existe pas
; (cache plein, allocation echouee) -- l'appelant garde alors la matrice.
; $iScale > 1 : copie deja agrandie (issue #1193), a blitter en 1:1.
; Regles d'usage dans AlphaBake.au3 : jamais pour un alpha qui varie, et
; AlphaBake_Drop avant de disposer une source en cours de session.
Func Render_GetAlphaBakedBitmap($hSource, $fAlpha, $iScale = 1)
    Local $iCountBefore = $g_iAlphaBakeCount
    Local $hBaked = AlphaBake_Get($hSource, $fAlpha, $iScale)
    ; Inscription au registre a la creation seulement : Render_RegisterDisposer
    ; parcourt sa liste, il n'a rien a faire sur le chemin de chaque frame.
    If $g_iAlphaBakeCount <> $iCountBefore Then
        Render_RegisterDisposer("AlphaBake_DisposeAll")
    EndIf
    Return $hBaked
EndFunc

; Colorisation de l'original (Color.getColorizeMatrixFilter(col, f, 1 - f), matrice
; lue dans le bytecode de fx.teint) : r,g,b = f x col/255, et
;     sortie R = (1 - f) x R + r x (R + G + B), de meme sur G et B.
; La couleur suit donc la luminosite du pixel : le contour noir reste noir. Ce
; n'est PAS un melange vers une couleur fixe (l'ancienne matrice ajoutait
; f x col a chaque pixel, d'ou une teinte bien trop franche). Matrice de Flash
; transposee pour GDI+, comme Renderer_SetColorizeTint. L'alpha suit $fAlpha.
; Meme handle partage que le fondu (ne pas disposer) : fx.teint sur James (#1136).
Func Render_ApplyColorizeImageAttributes($iRgb, $fFactor, $fAlpha = 1)
    If $g_hFadeImageAttributes = 0 Then Return 0
    If $fFactor < 0 Then $fFactor = 0
    If $fFactor > 1 Then $fFactor = 1
    If $fAlpha < 0 Then $fAlpha = 0
    If $fAlpha > 1 Then $fAlpha = 1
    Local $tMatrix = Render_CreateColorizeMatrix($iRgb, $fFactor, 1 - $fFactor, $fAlpha)
    _GDIPlus_ImageAttributesSetColorMatrix($g_hFadeImageAttributes, 0, True, $tMatrix)
    Return $g_hFadeImageAttributes
EndFunc

; Matrice GDI+ de Color.getColorizeMatrixFilter(col, ratioNew, ratioOld) :
; r,g,b = ratioNew x col/255, sortie R = ratioOld x R + r x (R + G + B), de
; meme sur G et B. Matrice de Flash transposee pour GDI+ (une ligne par canal
; d'entree). L'alpha est multiplie par $fAlpha.
Func Render_CreateColorizeMatrix($iRgb, $fRatioNew, $fRatioOld, $fAlpha = 1)
    Local $fR = BitAND(BitShift($iRgb, 16), 0xFF) / 255 * $fRatioNew
    Local $fG = BitAND(BitShift($iRgb, 8), 0xFF) / 255 * $fRatioNew
    Local $fB = BitAND($iRgb, 0xFF) / 255 * $fRatioNew
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fRatioOld + $fR, 1)    ; R -> R
    DllStructSetData($tMatrix, "m", $fG, 2)                 ; R -> G
    DllStructSetData($tMatrix, "m", $fB, 3)                 ; R -> B
    DllStructSetData($tMatrix, "m", $fR, 6)                 ; G -> R
    DllStructSetData($tMatrix, "m", $fRatioOld + $fG, 7)    ; G -> G
    DllStructSetData($tMatrix, "m", $fB, 8)                 ; G -> B
    DllStructSetData($tMatrix, "m", $fR, 11)                ; B -> R
    DllStructSetData($tMatrix, "m", $fG, 12)                ; B -> G
    DllStructSetData($tMatrix, "m", $fRatioOld + $fB, 13)   ; B -> B
    DllStructSetData($tMatrix, "m", $fAlpha, 19)            ; A -> A
    Return $tMatrix
EndFunc

; ImageAttributes PROPRE a l'appelant (a disposer par lui) portant la
; colorisation de l'original (cf. Render_CreateColorizeMatrix). Sert la teinte
; du decor de l'appartement, mise en cache par categorie (HomeDeco_GetTintAttr,
; issue #1379).
Func Render_CreateColorizeImageAttributes($iRgb, $fRatioNew, $fRatioOld)
    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then
        Return 0
    EndIf
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, Render_CreateColorizeMatrix($iRgb, $fRatioNew, $fRatioOld))
    Return $hAttributes
EndFunc

Func Render_CreateBrightnessImageAttributes($fBrightness, $fAlpha = 1)
    If $fBrightness < 0 Then
        $fBrightness = 0
    ElseIf $fBrightness > 1 Then
        $fBrightness = 1
    EndIf
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf

    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then
        Return 0
    EndIf

    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fBrightness, 1)
    DllStructSetData($tMatrix, "m", $fBrightness, 7)
    DllStructSetData($tMatrix, "m", $fBrightness, 13)
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    DllStructSetData($tMatrix, "m", 1, 25)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    Return $hAttributes
EndFunc

; ImageAttributes de silhouette unie (issue #1394) : le RVB de chaque pixel est
; remplace par la couleur $iArgb, l'alpha de l'image est garde, multiplie par
; celui de $iArgb (la forme reste, les details disparaissent). Un seul handle mis en cache, recree si la couleur
; change ; ne pas disposer (libere au shutdown par le registre).
Global $g_hSilhouetteImageAttributes = 0
Global $g_iSilhouetteImageAttributesColor = -1

Func Render_GetSilhouetteImageAttributes($iArgb)
    If $g_hSilhouetteImageAttributes <> 0 And $g_iSilhouetteImageAttributesColor = $iArgb Then
        Return $g_hSilhouetteImageAttributes
    EndIf
    Render_DisposeSilhouetteImageAttributes()

    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then
        Return 0
    EndIf
    ; Matrice 5x5 : lignes R, G, B a zero, alpha conserve, couleur en translation.
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", 0, 1)
    DllStructSetData($tMatrix, "m", 0, 7)
    DllStructSetData($tMatrix, "m", 0, 13)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($iArgb, 24), 0xFF) / 255, 19)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($iArgb, 16), 0xFF) / 255, 21)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($iArgb, 8), 0xFF) / 255, 22)
    DllStructSetData($tMatrix, "m", BitAND($iArgb, 0xFF) / 255, 23)
    DllStructSetData($tMatrix, "m", 1, 25)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)

    $g_hSilhouetteImageAttributes = $hAttributes
    $g_iSilhouetteImageAttributesColor = $iArgb
    Render_RegisterDisposer("Render_DisposeSilhouetteImageAttributes")
    Return $hAttributes
EndFunc

Func Render_DisposeSilhouetteImageAttributes()
    If $g_hSilhouetteImageAttributes <> 0 Then
        _GDIPlus_ImageAttributesDispose($g_hSilhouetteImageAttributes)
        $g_hSilhouetteImageAttributes = 0
    EndIf
    $g_iSilhouetteImageAttributesColor = -1
EndFunc

; Dessine $hImage en silhouette unie de couleur $iArgb (cf. ci-dessus).
Func Render_DrawImageSilhouetteToGraphics($hGraphics, $hImage, $iX, $iY, $iWidth, $iHeight, $iArgb)
    If $hGraphics = 0 Or $hImage = 0 Then
        Return
    EndIf
    Local $iSrcWidth = _GDIPlus_ImageGetWidth($hImage)
    Local $iSrcHeight = _GDIPlus_ImageGetHeight($hImage)
    Local $hAttributes = Render_GetSilhouetteImageAttributes($iArgb)
    If $iSrcWidth < 1 Or $iSrcHeight < 1 Or $hAttributes = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, 0, 0, $iSrcWidth, $iSrcHeight, $iX, $iY, $iWidth, $iHeight, $hAttributes)
EndFunc

; Mis a True pendant la construction d'un composite hors ecran (groupe de
; table) : les coordonnees ecran y sont remappees par un TranslateTransform,
; le culling contre les bornes logiques n'a donc aucun sens dans ce contexte.
Global $g_bRenderSkipWorldCulling = False

Func Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY, $iMargin = 8)
    If $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf
    If $g_bRenderSkipWorldCulling Then
        Return True
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iAssetWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iAssetHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
    Local $iLeft = -Render_ScaledSize($iMargin)
    Local $iTop = -Render_ScaledSize($iMargin)
    Local $iRight = $g_tEngine[$ENGINE_LOGICAL_WIDTH] + Render_ScaledSize($iMargin)
    Local $iBottom = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] + Render_ScaledSize($iMargin)

    If $iScreenX + $iAssetWidth < $iLeft Then
        Return False
    EndIf
    If $iScreenY + $iAssetHeight < $iTop Then
        Return False
    EndIf
    If $iScreenX > $iRight Then
        Return False
    EndIf
    If $iScreenY > $iBottom Then
        Return False
    EndIf

    Return True
EndFunc

Func Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Render_DrawAssetScreenToGraphics($hGraphics, $iAsset, $iScreenX, $iScreenY, $WORLD_RENDER_SCALE)
EndFunc

; Variante de Render_DrawAssetWorldToGraphics pour un asset redessine a CHAQUE
; frame (issue #1193) : il est blitte en 1:1 depuis une copie pre-agrandie a
; l'echelle du monde, au lieu d'etre agrandi a chaque frame -- memes pixels,
; moitie moins cher. La copie vient du cache des bitmaps precuits (opacite 1) :
; a reserver aux quelques assets du tri de profondeur, pas aux centaines que
; dessinent les couches statiques (chacun y garderait une copie pour rien).
; Pas de test de visibilite : GDI+ rogne, et ces assets sont dans la salle
; active.
Func Render_DrawAssetWorldPrescaledToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
    Local $hScaled = Render_GetAlphaBakedBitmap($g_aAssets[$iAsset], 1, $WORLD_RENDER_SCALE)
    If $hScaled = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf
    _GDIPlus_GraphicsDrawImage($hGraphics, $hScaled, Render_WorldToScreenX($iWorldX), Render_WorldToScreenY($iWorldY))
EndFunc

; Ombre generique au sol (assets/images/gfx/shadow.png, issue #690), centree
; horizontalement sur les pieds du personnage. $iScreenFeetX/$iScreenFeetY : point
; de contact au sol en coordonnees ecran (gfx logique). Echelle monde. Utilisee par
; tous les personnages sans ombre dediee (James, eleves marcheurs, assistants,
; Einstein, Peggy). $fAlpha suit la visibilite du personnage (fondus de scene).
Global Const $CHARACTER_SHADOW_ALPHA = 0.3

Func Render_DrawCharacterShadow($hGraphics, $iScreenFeetX, $iScreenFeetY, $fAlpha = 1.0)
    Local $iAsset = $ASSET_GENERIC_OMBRE
    If $iAsset <= 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    ; Personnage pleinement visible : l'ombre a toujours la meme opacite.
    Local $bNominal = ($fAlpha >= 0.995)
    $fAlpha *= $CHARACTER_SHADOW_ALPHA
    If $fAlpha <= 0.01 Then
        Return
    EndIf

    Local $iW = Render_GetAssetWidth($iAsset)
    Local $iH = Render_GetAssetHeight($iAsset)
    Local $iDstW = Render_ScaledSize($iW)
    Local $iDstH = Render_ScaledSize($iH)
    Local $iX = $iScreenFeetX - Int($iDstW / 2)
    Local $iY = $iScreenFeetY - Int($iDstH / 2)

    ; Cas de presque toutes les frames (issue #1189) : ombre precuite a son
    ; opacite nominale, blittee sans matrice de couleur. Seuls les fondus de
    ; scene, ou l'alpha change a chaque frame, gardent la matrice ci-dessous.
    ; La copie est cuite a l'echelle de l'ecran : blit 1:1 (issue #1193).
    If $bNominal Then
        Local $hBaked = Render_GetAlphaBakedBitmap($g_aAssets[$iAsset], $CHARACTER_SHADOW_ALPHA, $WORLD_RENDER_SCALE)
        If $hBaked <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $hBaked, $iX, $iY)
            Return
        EndIf
    EndIf

    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX, $iY, $iDstW, $iDstH)
    Else
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttribs = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttribs <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iW, $iH, $iX, $iY, $iDstW, $iDstH, $hAttribs)
        Else
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX, $iY, $iDstW, $iDstH)
        EndIf
    EndIf
EndFunc

; Variante teintee de Render_DrawAssetWorldToGraphics : applique l'ImageAttributes
; fourni (cf. Render_CreateColorizeImageAttributes). $hImageAttributes = 0 retombe sur
; le dessin normal.
Func Render_DrawAssetWorldToGraphicsTinted($hGraphics, $iAsset, $iWorldX, $iWorldY, $hImageAttributes)
    If $hImageAttributes = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iWidth = Render_GetAssetWidth($iAsset)
    Local $iHeight = Render_GetAssetHeight($iAsset)
    Local $iDrawWidth = Int($iWidth * $WORLD_RENDER_SCALE)
    Local $iDrawHeight = Int($iHeight * $WORLD_RENDER_SCALE)
    If $iDrawWidth < 1 Then
        $iDrawWidth = 1
    EndIf
    If $iDrawHeight < 1 Then
        $iDrawHeight = 1
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iWidth, $iHeight, _
            $iScreenX, $iScreenY, $iDrawWidth, $iDrawHeight, $hImageAttributes)
EndFunc

Func Render_DrawAssetScreenToGraphics($hGraphics, $iAsset, $iX, $iY, $nZoom = 1)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iWidth = Render_GetAssetWidth($iAsset)
    Local $iHeight = Render_GetAssetHeight($iAsset)
    Local $iDrawWidth = Int($iWidth * $nZoom)
    Local $iDrawHeight = Int($iHeight * $nZoom)

    If $iDrawWidth < 1 Then
        $iDrawWidth = 1
    EndIf
    If $iDrawHeight < 1 Then
        $iDrawHeight = 1
    EndIf

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX, $iY, $iDrawWidth, $iDrawHeight)
EndFunc

; Dessine uniquement la portion gauche d'un asset (fraction 0.0 a 1.0 de sa
; largeur), a l'echelle 1:1 et au meme point d'origine que l'asset complet. Sert
; aux jauges "remplissage par recouvrement" (ex. icone WhatFull par-dessus What).
Func Render_DrawAssetClippedLeftToGraphics($hGraphics, $iAsset, $iX, $iY, $fFraction)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    If $fFraction <= 0 Then
        Return
    EndIf
    If $fFraction > 1 Then
        $fFraction = 1
    EndIf

    Local $iWidth = Render_GetAssetWidth($iAsset)
    Local $iHeight = Render_GetAssetHeight($iAsset)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return
    EndIf

    Local $iClipW = Int($iWidth * $fFraction)
    If $iClipW < 1 Then
        $iClipW = 1
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], _
            0, 0, $iClipW, $iHeight, _
            $iX, $iY, $iClipW, $iHeight)
EndFunc

Func Render_CreateSolidBrush($iColor)
    Return _GDIPlus_BrushCreateSolid($iColor)
EndFunc

; Brosse PARTAGEE indexee par couleur ARGB (issue #737) : a NE PAS disposer par
; l'appelant, contrairement a Render_CreateSolidBrush. Les chemins par frame
; (particules, fonds de scene, textes) creaient et detruisaient une brosse GDI+
; par element et par frame — jusqu'a 3 par particule.
; Le jeu n'utilise qu'une poignee de couleurs par scene, mais les particules en
; font varier l'alpha en continu : la table est bornee et videe au-dela, pour ne
; pas accumuler des milliers de handles GDI+.
Global $g_mSolidBrushCache[]
Global Const $SOLID_BRUSH_CACHE_MAX = 256
; Handles evinces du cache, en attente de destruction : ils ne sont PAS detruits
; sur-le-champ. Un appelant garde couramment sa brosse dans une variable locale
; le temps de plusieurs draws ; vider le cache en plein frame lui laissait un
; handle mort (crash GDI+ 0xC0000409 des qu'une autre couche redessinait, ex.
; les chiffres de gain de self-control). La purge est repoussee a la fin de la
; frame, une fois tous les draws emis (Render_FlushRetiredSolidBrushes).
Global $g_ahRetiredSolidBrushes[0]

Func Render_GetSolidBrush($iColor)
    ; Cle en CHAINE : une couleur ARGB opaque depasse 2^31 (0xFF808080 =
    ; 4 286 611 584) et AutoIt rejette un tel entier comme indice de Map
    ; ("Variable subscript badly formatted").
    Local $sKey = String($iColor)
    If MapExists($g_mSolidBrushCache, $sKey) Then
        Return $g_mSolidBrushCache[$sKey]
    EndIf

    Local $hBrush = _GDIPlus_BrushCreateSolid($iColor)
    If $hBrush = 0 Then
        Return 0
    EndIf

    If UBound($g_mSolidBrushCache) >= $SOLID_BRUSH_CACHE_MAX Then
        Render_RetireSolidBrushCache()
    EndIf
    $g_mSolidBrushCache[$sKey] = $hBrush
    Render_RegisterDisposer("Render_DisposeSolidBrushCache")
    Return $hBrush
EndFunc

; Vide la table sans detruire les handles : ils rejoignent la file de purge.
Func Render_RetireSolidBrushCache()
    Local $aKeys = MapKeys($g_mSolidBrushCache)
    Local $iBase = UBound($g_ahRetiredSolidBrushes)
    ReDim $g_ahRetiredSolidBrushes[$iBase + UBound($aKeys)]
    For $i = 0 To UBound($aKeys) - 1
        $g_ahRetiredSolidBrushes[$iBase + $i] = $g_mSolidBrushCache[$aKeys[$i]]
    Next
    Local $mEmpty[]
    $g_mSolidBrushCache = $mEmpty
EndFunc

; Fin de frame : les draws de la frame sont emis, les handles evinces peuvent
; etre detruits sans risque.
Func Render_FlushRetiredSolidBrushes()
    If UBound($g_ahRetiredSolidBrushes) = 0 Then
        Return
    EndIf
    For $i = 0 To UBound($g_ahRetiredSolidBrushes) - 1
        If $g_ahRetiredSolidBrushes[$i] <> 0 Then
            _GDIPlus_BrushDispose($g_ahRetiredSolidBrushes[$i])
        EndIf
    Next
    Local $aEmpty[0]
    $g_ahRetiredSolidBrushes = $aEmpty
EndFunc

Func Render_DisposeSolidBrushCache()
    Render_RetireSolidBrushCache()
    Render_FlushRetiredSolidBrushes()
EndFunc

Func Render_DarkenRgb($iRgb, $fFactor)
    If $fFactor < 0 Then
        $fFactor = 0
    ElseIf $fFactor > 1 Then
        $fFactor = 1
    EndIf

    Local $iR = BitAND(BitShift($iRgb, 16), 0xFF)
    Local $iG = BitAND(BitShift($iRgb, 8), 0xFF)
    Local $iB = BitAND($iRgb, 0xFF)

    $iR = Int($iR * $fFactor)
    $iG = Int($iG * $fFactor)
    $iB = Int($iB * $fFactor)

    Return BitOR(BitShift($iR, -16), BitShift($iG, -8), $iB)
EndFunc

Func Render_DrawImageWithAlphaToGraphics($hGraphics, $hImage, $iX, $iY, $iWidth, $iHeight, $fAlpha = 1.0)
    If $hGraphics = 0 Or $hImage = 0 Then
        Return
    EndIf
    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hImage, $iX, $iY, $iWidth, $iHeight)
        Return
    EndIf

    Local $iSrcWidth = _GDIPlus_ImageGetWidth($hImage)
    Local $iSrcHeight = _GDIPlus_ImageGetHeight($hImage)
    If $iSrcWidth < 1 Or $iSrcHeight < 1 Then
        Return
    EndIf

    ; Handle partage (issue #737), ne pas disposer.
    Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
    If $hAttributes = 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hImage, $iX, $iY, $iWidth, $iHeight)
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, 0, 0, $iSrcWidth, $iSrcHeight, $iX, $iY, $iWidth, $iHeight, $hAttributes)
EndFunc

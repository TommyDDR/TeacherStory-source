#include-once
#include <GDIPlus.au3>

; ============================================================================
; Bitmaps precuits a opacite constante (issue #1189)
; ----------------------------------------------------------------------------
; Dessiner une image a une opacite donnee passe par une matrice de couleur
; (Render_ApplyFadeImageAttributes) : c'est le chemin lent de GDI+, ~5 fois le
; prix d'un blit. Pour un fondu, qui change d'alpha a chaque frame, il n'y a pas
; le choix. Pour une opacite CONSTANTE -- l'ombre au sol, la lumiere d'une
; fenetre, le halo de l'ordinateur --, la matrice refait a chaque frame un calcul
; dont le resultat ne change jamais.
;
; Ce module le fait une fois : il cuit la source a l'opacite demandee dans une
; copie PARGB, que l'appelant blitte ensuite sans attributs. Le rendu est
; identique au pixel pres (tests\test_alpha_bake.au3 compare les deux chemins).
;
; REGLES D'USAGE
;   - opacite CONSTANTE seulement. Chaque couple (source, alpha) garde sa copie
;     jusqu'a la fin de session : un alpha qui varie remplirait le cache. Un
;     plafond ($ALPHA_BAKE_MAX) l'empeche de grossir sans fin -- au-dela,
;     AlphaBake_Get rend 0 et l'appelant retombe sur la matrice ;
;   - une source DISPOSEE avant la fin de session doit etre retiree par
;     AlphaBake_Drop AVANT son Dispose : GDI+ reutilise les adresses, et une
;     nouvelle image posee a la meme adresse recevrait la copie de l'ancienne
;     (meme piege que le cache des glows, issue #1077) ;
;   - la copie appartient au cache : ne jamais la disposer.
;
; Le module ne depend que de GDI+ : il est incluable seul par les tests. Le jeu
; passe par Render_GetAlphaBakedBitmap (GraphicsCore.au3), qui inscrit en plus
; AlphaBake_DisposeAll au registre des disposers.
; ============================================================================

Global Const $ALPHA_BAKE_MAX = 32

; Cle "adresse de la source|alpha en milliemes" -> copie PARGB.
Global $g_mAlphaBake[]
; Nombre d'entrees : lu par Render_GetAlphaBakedBitmap pour savoir qu'une copie
; vient d'etre creee.
Global $g_iAlphaBakeCount = 0

Func AlphaBake_Key($hSource, $fAlpha)
    Return String($hSource) & "|" & Round($fAlpha * 1000)
EndFunc

; Copie PARGB de $hSource a l'opacite $fAlpha (0..1), cuite au premier appel.
; 0 si la source est vide, si l'allocation echoue ou si le cache est plein :
; l'appelant garde alors son dessin par matrice.
Func AlphaBake_Get($hSource, $fAlpha)
    If $hSource = 0 Then
        Return 0
    EndIf

    Local $sKey = AlphaBake_Key($hSource, $fAlpha)
    If MapExists($g_mAlphaBake, $sKey) Then
        Return $g_mAlphaBake[$sKey]
    EndIf
    If $g_iAlphaBakeCount >= $ALPHA_BAKE_MAX Then
        Return 0
    EndIf

    Local $hBaked = AlphaBake_Create($hSource, $fAlpha)
    If $hBaked = 0 Then
        Return 0
    EndIf
    $g_mAlphaBake[$sKey] = $hBaked
    $g_iAlphaBakeCount += 1
    Return $hBaked
EndFunc

; La cuisson : meme matrice que Render_ApplyFadeImageAttributes, posee une fois
; sur une cible PARGB transparente, a la taille de la source. Les attributs sont
; propres a la cuisson -- le handle partage du fondu peut etre tenu par
; l'appelant.
Func AlphaBake_Create($hSource, $fAlpha)
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($hSource)
    Local $iHeight = _GDIPlus_ImageGetHeight($hSource)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hGraphics = 0 Or $hAttributes = 0 Then
        If $hGraphics <> 0 Then _GDIPlus_GraphicsDispose($hGraphics)
        If $hAttributes <> 0 Then _GDIPlus_ImageAttributesDispose($hAttributes)
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    ; Aucun mode pose : simple recopie fondue, a l'echelle 1.
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSource, 0, 0, $iWidth, $iHeight, 0, 0, $iWidth, $iHeight, $hAttributes)
    _GDIPlus_ImageAttributesDispose($hAttributes)
    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

; Retire et libere toutes les copies de $hSource. A appeler AVANT de disposer
; une source qui ne vit pas jusqu'a la fin de session.
Func AlphaBake_Drop($hSource)
    If $hSource = 0 Or $g_iAlphaBakeCount = 0 Then
        Return
    EndIf

    Local $sPrefix = String($hSource) & "|"
    Local $iPrefixLen = StringLen($sPrefix)
    Local $aKeys = MapKeys($g_mAlphaBake)
    For $i = 0 To UBound($aKeys) - 1
        If StringLeft($aKeys[$i], $iPrefixLen) <> $sPrefix Then
            ContinueLoop
        EndIf
        _GDIPlus_BitmapDispose($g_mAlphaBake[$aKeys[$i]])
        MapRemove($g_mAlphaBake, $aKeys[$i])
        $g_iAlphaBakeCount -= 1
    Next
EndFunc

; Disposer du registre (issue #489) : idempotent.
Func AlphaBake_DisposeAll()
    Local $aKeys = MapKeys($g_mAlphaBake)
    For $i = 0 To UBound($aKeys) - 1
        _GDIPlus_BitmapDispose($g_mAlphaBake[$aKeys[$i]])
    Next
    Local $mEmpty[]
    $g_mAlphaBake = $mEmpty
    $g_iAlphaBakeCount = 0
EndFunc

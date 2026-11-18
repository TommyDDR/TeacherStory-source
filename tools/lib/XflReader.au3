#include-once
#include <GDIPlus.au3>
#include "ZlibInflate.au3"

; Lecture et rendu d'un document Flash .fla au format XFL (issue #1141).
;
; Un .fla moderne est une archive zip : DOMDocument.xml (index de la
; bibliotheque), LIBRARY/<symbole>.xml (une timeline par symbole) et bin/*.dat
; (les bitmaps, en ARGB premultiplie compresse par zlib).
;
; Ce module couvre ce dont la spritesheet de James a besoin, rien de plus :
;   - calques normaux ; les calques guide ne sont pas rendus ;
;   - calques masque (issue #1099) : leur forme decoupe les calques qui en
;     dependent (parentLayerIndex). Un masque sans instance, ou dont l'instance
;     est cachee ($g_mXflHiddenInstances), ne decoupe rien : c'est le masque
;     neutralise de l'original (tete nue : v.mask = null, v.visible = false) ;
;   - instances de bitmap et de symbole avec leur matrice (translation, miroir,
;     rotation) et leur transformation de couleur ;
;   - symboles graphiques synchronises sur la timeline parente (boucle, lecture
;     unique, image unique) ; les clips imbriques jouent leur propre timeline a
;     l'horloge de la pose, sauf ceux de $g_mXflRestFrames, figes sur une image
;     donnee (yeux ouverts, bouche fermee, chapeau porte) et bornee a leur
;     derniere image comme un gotoAndStop ;
;   - formes vectorielles a remplissage plein (aplats), courbes comprises ;
;   - interpolations de mouvement classiques (matrice et couleur, acceleration).
;
; Les instances dont le nom figure dans $g_mXflHiddenInstances ne sont pas
; dessinees ; celles listees dans $g_mXflAnchorInstances / $g_mXflAnchorLibraries
; sont relevees (matrice composee et symbole) dans $g_aXflAnchors a chaque rendu,
; instances de masque comprises.

; Matrices : tableaux [a, b, c, d, tx, ty] (convention Flash : x' = a.x + c.y + tx,
; y' = b.x + d.y + ty). Transformations de couleur : [rM, gM, bM, aM, rO, gO, bO, aO]
; (multiplicateurs, puis decalages en 0..255).

Global $g_sXflRoot = ""
Global $g_mXflSymbolFiles[]
Global $g_mXflBitmapFiles[]
Global $g_mXflSymbols[]
Global $g_mXflBitmaps[]
Global $g_mXflHiddenInstances[]
Global $g_mXflAnchorInstances[]
Global $g_mXflAnchorLibraries[]
; Clips imbriques figes sur une image donnee (nom de bibliotheque -> image).
Global $g_mXflRestFrames[]
; Instances d'un element de bibliotheque decalees au rendu, dans le repere du
; canevas (nom de bibliotheque -> [dx, dy]) : retouche de calage voulue par le
; jeu sur un detail du clip (issue #1177 : l'ecran de l'ordinateur).
Global $g_mXflLibraryOffsets[]
; Rendu « calque superpose » (issue #1199) : nom d'instance ("" = rendu normal).
; Dans le symbole qui porte cette instance, seuls son calque et ceux poses
; au-dessus sont dessines ; ailleurs, seuls les symboles qui la contiennent. Le
; resultat, pose par-dessus le rendu normal, redonne l'image ou l'instance est
; montree (la mallette en main de James, sur sa feuille sans mallette).
Global $g_sXflOverlayInstance = ""
; Memo : symbole -> 1 s'il contient l'instance superposee, 0 sinon.
Global $g_mXflOverlayContains[]
; Ancres relevees au dernier rendu : [n][0] = cle, [n][1] = matrice composee,
; [n][2] = symbole de l'instance.
Global $g_aXflAnchors[0][3]
Global $g_iXflAnchorCount = 0

Global Const $XFL_NS = "xmlns:x='http://ns.adobe.com/xfl/2008/'"

; Extrait l'archive dans $sWorkDir (vide au prealable) et indexe la bibliotheque.
; Retourne True si DOMDocument.xml a pu etre lu.
Func Xfl_Open($sFlaPath, $sWorkDir)
    DirRemove($sWorkDir, 1)
    DirCreate($sWorkDir)
    ; tar de Windows (bsdtar) lit le zip malgre l'entete legerement decale du .fla.
    RunWait('"' & @SystemDir & '\tar.exe" -xf "' & $sFlaPath & '" -C "' & $sWorkDir & '"', $sWorkDir, @SW_HIDE)
    If Not FileExists($sWorkDir & "\DOMDocument.xml") Then Return SetError(1, 0, False)
    $g_sXflRoot = $sWorkDir

    Local $oDoc = __Xfl_LoadXml($sWorkDir & "\DOMDocument.xml")
    If Not IsObj($oDoc) Then Return SetError(2, 0, False)

    Local $mSymbols[]
    For $oNode In $oDoc.selectNodes("//x:symbols/x:Include")
        Local $sHref = $oNode.getAttribute("href")
        Local $sName = StringRegExpReplace($sHref, "(?i)\.xml$", "")
        $mSymbols[$sName] = $sWorkDir & "\LIBRARY\" & StringReplace($sHref, "/", "\")
    Next
    $g_mXflSymbolFiles = $mSymbols

    Local $mBitmaps[]
    For $oNode In $oDoc.selectNodes("//x:media/x:DOMBitmapItem")
        Local $sDat = $oNode.getAttribute("bitmapDataHRef")
        If $sDat = "" Or IsKeyword($sDat) Then ContinueLoop
        $mBitmaps[String($oNode.getAttribute("name"))] = $sWorkDir & "\bin\" & $sDat
    Next
    $g_mXflBitmapFiles = $mBitmaps
    Return True
EndFunc

; Libere les bitmaps GDI+ decodes.
Func Xfl_Close()
    For $sKey In MapKeys($g_mXflBitmaps)
        If $g_mXflBitmaps[$sKey] <> 0 Then _GDIPlus_BitmapDispose($g_mXflBitmaps[$sKey])
    Next
    Local $mEmpty[]
    $g_mXflBitmaps = $mEmpty
    Local $mEmpty2[]
    $g_mXflSymbols = $mEmpty2
EndFunc

Func __Xfl_LoadXml($sPath)
    Local $oDoc = ObjCreate("Msxml2.DOMDocument.6.0")
    If Not IsObj($oDoc) Then Return 0
    $oDoc.async = False
    $oDoc.validateOnParse = False
    $oDoc.resolveExternals = False
    $oDoc.setProperty("SelectionLanguage", "XPath")
    $oDoc.setProperty("SelectionNamespaces", $XFL_NS)
    If Not $oDoc.load($sPath) Then Return 0
    Return $oDoc
EndFunc

Func __Xfl_Attr($oNode, $sName, $vDefault = "")
    Local $v = $oNode.getAttribute($sName)
    If IsKeyword($v) Or $v = "" Then Return $vDefault
    Return $v
EndFunc

Func __Xfl_AttrNum($oNode, $sName, $fDefault = 0)
    Local $v = $oNode.getAttribute($sName)
    If IsKeyword($v) Or $v = "" Then Return $fDefault
    Return Number($v)
EndFunc

; ---------------------------------------------------------------------------
; Bitmaps
; ---------------------------------------------------------------------------

; Bitmap GDI+ (32 bpp ARGB) d'un element de bibliotheque, decode et mis en cache.
Func Xfl_GetBitmap($sName)
    If MapExists($g_mXflBitmaps, $sName) Then Return $g_mXflBitmaps[$sName]
    Local $hBitmap = 0
    If MapExists($g_mXflBitmapFiles, $sName) Then $hBitmap = Xfl_DecodeBitmapDat($g_mXflBitmapFiles[$sName])
    $g_mXflBitmaps[$sName] = $hBitmap
    Return $hBitmap
EndFunc

; Decode un bitmap bin/*.dat « lossless » :
;   03 05 | u16 octets par ligne | u16 largeur | u16 hauteur | 4 x u32 cadre (twips)
;   | u8 alpha | u8 compresse | puis blocs (u16 longueur + donnees) jusqu'a une
;   longueur nulle, dont la concatenation est un flux zlib.
; Pixels : A, R, G, B premultiplies, ligne par ligne.
Func Xfl_DecodeBitmapDat($sPath)
    Local $hFile = FileOpen($sPath, 16)
    If $hFile = -1 Then Return SetError(1, 0, 0)
    Local $bData = FileRead($hFile)
    FileClose($hFile)
    If BinaryLen($bData) < 26 Or Int(BinaryMid($bData, 1, 1)) <> 3 Or Int(BinaryMid($bData, 2, 1)) <> 5 Then
        Return SetError(2, 0, 0)
    EndIf
    Local $iRowBytes = __Xfl_U16($bData, 3)
    Local $iW = __Xfl_U16($bData, 5)
    Local $iH = __Xfl_U16($bData, 7)
    Local $bCompressed = (Int(BinaryMid($bData, 26, 1)) <> 0)

    Local $bPixels
    If $bCompressed Then
        Local $bStream = Binary(""), $iPos = 27, $iLen
        While $iPos + 1 <= BinaryLen($bData)
            $iLen = __Xfl_U16($bData, $iPos)
            $iPos += 2
            If $iLen = 0 Then ExitLoop
            $bStream &= BinaryMid($bData, $iPos, $iLen)
            $iPos += $iLen
        WEnd
        $bPixels = Zlib_Inflate($bStream)
        If @error Then Return SetError(3, 0, 0)
    Else
        $bPixels = BinaryMid($bData, 27)
    EndIf
    If BinaryLen($bPixels) < $iRowBytes * $iH Then Return SetError(4, 0, 0)

    ; Reordonne A,R,G,B (gros-boutiste) en mots 0xAARRGGBB et depremultiplie.
    Local $tSrc = DllStructCreate("byte[" & BinaryLen($bPixels) & "]")
    DllStructSetData($tSrc, 1, $bPixels)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32ARGB)
    Local $tLock = _GDIPlus_BitmapLockBits($hBitmap, 0, 0, $iW, $iH, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    Local $iStride = DllStructGetData($tLock, "Stride")
    Local $pScan = DllStructGetData($tLock, "Scan0")
    Local $tDst = DllStructCreate("uint[" & ($iStride / 4) * $iH & "]", $pScan)
    Local $iA, $iR, $iG, $iB, $iOff
    For $y = 0 To $iH - 1
        For $x = 0 To $iW - 1
            $iOff = $y * $iRowBytes + $x * 4
            $iA = DllStructGetData($tSrc, 1, $iOff + 1)
            $iR = DllStructGetData($tSrc, 1, $iOff + 2)
            $iG = DllStructGetData($tSrc, 1, $iOff + 3)
            $iB = DllStructGetData($tSrc, 1, $iOff + 4)
            If $iA = 0 Then
                $iR = 0
                $iG = 0
                $iB = 0
            ElseIf $iA < 255 Then
                $iR = __Xfl_Unpremultiply($iR, $iA)
                $iG = __Xfl_Unpremultiply($iG, $iA)
                $iB = __Xfl_Unpremultiply($iB, $iA)
            EndIf
            DllStructSetData($tDst, 1, BitOR(BitShift($iA, -24), BitShift($iR, -16), BitShift($iG, -8), $iB), _
                    $y * ($iStride / 4) + $x + 1)
        Next
    Next
    _GDIPlus_BitmapUnlockBits($hBitmap, $tLock)
    Return $hBitmap
EndFunc

Func __Xfl_Unpremultiply($iC, $iA)
    Local $i = Round($iC * 255 / $iA)
    If $i > 255 Then $i = 255
    Return $i
EndFunc

Func __Xfl_U16($bData, $iPos)
    Return Int(BinaryMid($bData, $iPos, 1)) + 256 * Int(BinaryMid($bData, $iPos + 1, 1))
EndFunc

; ---------------------------------------------------------------------------
; Symboles
; ---------------------------------------------------------------------------

; Symbole parse (Map) : .name, .length (nombre d'images), .layers (tableau de
; Maps : .name, .type, .parent, .frames), .labels (Map libelle -> index), .scripts (Map
; index -> code). Une image (Map) : .index, .duration, .tween, .accel, .elements.
Func Xfl_GetSymbol($sName)
    If MapExists($g_mXflSymbols, $sName) Then Return $g_mXflSymbols[$sName]
    If Not MapExists($g_mXflSymbolFiles, $sName) Then Return SetError(1, 0, 0)
    Local $oDoc = __Xfl_LoadXml($g_mXflSymbolFiles[$sName])
    If Not IsObj($oDoc) Then Return SetError(2, 0, 0)

    Local $mSym[]
    $mSym.name = $sName
    $mSym.symbolType = __Xfl_Attr($oDoc.documentElement, "symbolType", "movie clip")
    Local $mLabels[], $mScripts[]
    Local $aLayers[0], $iLength = 0
    For $oLayer In $oDoc.selectNodes("/x:DOMSymbolItem/x:timeline/x:DOMTimeline/x:layers/x:DOMLayer")
        Local $mLayer[]
        $mLayer.name = __Xfl_Attr($oLayer, "name")
        $mLayer.type = __Xfl_Attr($oLayer, "layerType", "normal")
        ; Calque parent (dossier ou masque) : index dans la liste des calques, -1 si aucun.
        $mLayer.parent = Int(__Xfl_AttrNum($oLayer, "parentLayerIndex", -1))
        Local $aFrames[0]
        For $oFrame In $oLayer.selectNodes("x:frames/x:DOMFrame")
            Local $mFrame[]
            $mFrame.index = Int(__Xfl_AttrNum($oFrame, "index", 0))
            $mFrame.duration = Int(__Xfl_AttrNum($oFrame, "duration", 1))
            $mFrame.tween = __Xfl_Attr($oFrame, "tweenType", "")
            $mFrame.accel = __Xfl_AttrNum($oFrame, "acceleration", 0)
            Local $sLabel = __Xfl_Attr($oFrame, "name", "")
            If $sLabel <> "" And __Xfl_Attr($oFrame, "labelType", "name") = "name" Then $mLabels[$sLabel] = $mFrame.index
            Local $oScript = $oFrame.selectSingleNode("x:Actionscript/x:script")
            If IsObj($oScript) Then $mScripts[String($mFrame.index)] = StringStripWS($oScript.text, 3)
            $mFrame.elements = __Xfl_ParseElements($oFrame.selectSingleNode("x:elements"))
            If $mFrame.index + $mFrame.duration > $iLength Then $iLength = $mFrame.index + $mFrame.duration
            ReDim $aFrames[UBound($aFrames) + 1]
            $aFrames[UBound($aFrames) - 1] = $mFrame
        Next
        $mLayer.frames = $aFrames
        ReDim $aLayers[UBound($aLayers) + 1]
        $aLayers[UBound($aLayers) - 1] = $mLayer
    Next
    $mSym.layers = $aLayers
    $mSym.length = $iLength
    $mSym.labels = $mLabels
    $mSym.scripts = $mScripts
    $g_mXflSymbols[$sName] = $mSym
    Return $mSym
EndFunc

; Elements d'une image (ou d'un groupe) : tableau de Maps .kind (bitmap, symbol,
; shape, group), .lib, .inst, .m (matrice), .ct (couleur ou 0), .symbolType,
; .loop, .firstFrame, .fills (forme), .members (groupe).
Func __Xfl_ParseElements($oElements)
    Local $aOut[0]
    If Not IsObj($oElements) Then Return $aOut
    For $oEl In $oElements.childNodes
        If $oEl.nodeType <> 1 Then ContinueLoop
        Local $mEl[]
        Switch $oEl.baseName
            Case "DOMBitmapInstance"
                $mEl.kind = "bitmap"
            Case "DOMSymbolInstance"
                $mEl.kind = "symbol"
                $mEl.symbolType = __Xfl_Attr($oEl, "symbolType", "movie clip")
                $mEl.loop = __Xfl_Attr($oEl, "loop", "loop")
                $mEl.firstFrame = Int(__Xfl_AttrNum($oEl, "firstFrame", 0))
            Case "DOMShape"
                $mEl.kind = "shape"
                $mEl.fills = __Xfl_ParseShape($oEl)
            Case "DOMGroup"
                $mEl.kind = "group"
                $mEl.members = __Xfl_ParseElements($oEl.selectSingleNode("x:members"))
            Case Else
                ContinueLoop
        EndSwitch
        $mEl.lib = __Xfl_Attr($oEl, "libraryItemName", "")
        $mEl.inst = __Xfl_Attr($oEl, "name", "")
        $mEl.m = __Xfl_ParseMatrix($oEl.selectSingleNode("x:matrix/x:Matrix"))
        $mEl.ct = __Xfl_ParseColor($oEl.selectSingleNode("x:color/x:Color"))
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $mEl
    Next
    Return $aOut
EndFunc

Func __Xfl_ParseMatrix($oM)
    Local $aM[6] = [1, 0, 0, 1, 0, 0]
    If Not IsObj($oM) Then Return $aM
    $aM[0] = __Xfl_AttrNum($oM, "a", 1)
    $aM[1] = __Xfl_AttrNum($oM, "b", 0)
    $aM[2] = __Xfl_AttrNum($oM, "c", 0)
    $aM[3] = __Xfl_AttrNum($oM, "d", 1)
    $aM[4] = __Xfl_AttrNum($oM, "tx", 0)
    $aM[5] = __Xfl_AttrNum($oM, "ty", 0)
    Return $aM
EndFunc

; Transformation de couleur d'une instance (0 si neutre).
Func __Xfl_ParseColor($oC)
    If Not IsObj($oC) Then Return 0
    Local $aCt[8] = [1, 1, 1, 1, 0, 0, 0, 0]
    $aCt[0] = __Xfl_AttrNum($oC, "redMultiplier", 1)
    $aCt[1] = __Xfl_AttrNum($oC, "greenMultiplier", 1)
    $aCt[2] = __Xfl_AttrNum($oC, "blueMultiplier", 1)
    $aCt[3] = __Xfl_AttrNum($oC, "alphaMultiplier", 1)
    $aCt[4] = __Xfl_AttrNum($oC, "redOffset", 0)
    $aCt[5] = __Xfl_AttrNum($oC, "greenOffset", 0)
    $aCt[6] = __Xfl_AttrNum($oC, "blueOffset", 0)
    $aCt[7] = __Xfl_AttrNum($oC, "alphaOffset", 0)
    ; Teinte : melange vers tintColor dans la proportion tintMultiplier.
    Local $fTint = __Xfl_AttrNum($oC, "tintMultiplier", 0)
    If $fTint <> 0 Then
        Local $iTint = Dec(StringTrimLeft(__Xfl_Attr($oC, "tintColor", "#000000"), 1))
        For $i = 0 To 2
            $aCt[$i] = 1 - $fTint
        Next
        $aCt[4] = $fTint * BitAND(BitShift($iTint, 16), 0xFF)
        $aCt[5] = $fTint * BitAND(BitShift($iTint, 8), 0xFF)
        $aCt[6] = $fTint * BitAND($iTint, 0xFF)
    EndIf
    ; Luminosite : -1 = noir, +1 = blanc.
    Local $fBright = __Xfl_AttrNum($oC, "brightness", 0)
    If $fBright < 0 Then
        For $i = 0 To 2
            $aCt[$i] = 1 + $fBright
        Next
    ElseIf $fBright > 0 Then
        For $i = 0 To 2
            $aCt[$i] = 1 - $fBright
            $aCt[$i + 4] = $fBright * 255
        Next
    EndIf
    Return $aCt
EndFunc

; ---------------------------------------------------------------------------
; Formes vectorielles
; ---------------------------------------------------------------------------

; Une forme devient un tableau de remplissages : [n][0] = couleur ARGB,
; [n][1] = tableau de contours fermes (chacun : tableau plat x0, y0, x1, y1... en px).
; Les aretes XFL portent un remplissage a gauche (fillStyle0) et/ou a droite
; (fillStyle1) ; on regroupe celles de chaque remplissage puis on les chaine
; extremite contre origine pour reconstituer les contours.
Func __Xfl_ParseShape($oShape)
    Local $mColors[]
    For $oFill In $oShape.selectNodes("x:fills/x:FillStyle")
        Local $oSolid = $oFill.selectSingleNode("x:SolidColor")
        If Not IsObj($oSolid) Then ContinueLoop
        Local $iRgb = Dec(StringTrimLeft(__Xfl_Attr($oSolid, "color", "#000000"), 1))
        Local $iAlpha = Round(255 * __Xfl_AttrNum($oSolid, "alpha", 1))
        $mColors[String($oFill.getAttribute("index"))] = BitOR(BitShift($iAlpha, -24), $iRgb)
    Next

    ; Segments par remplissage : Map indice -> tableau [n][3] (cle depart, cle
    ; arrivee, points plats depart..arrivee en twips).
    Local $mSegs[]
    For $oEdge In $oShape.selectNodes("x:edges/x:Edge")
        Local $sEdges = __Xfl_Attr($oEdge, "edges", "")
        If $sEdges = "" Then ContinueLoop
        Local $sF0 = __Xfl_Attr($oEdge, "fillStyle0", "")
        Local $sF1 = __Xfl_Attr($oEdge, "fillStyle1", "")
        If $sF0 = "" And $sF1 = "" Then ContinueLoop
        Local $aPieces = __Xfl_ParseEdgeString($sEdges)
        For $i = 0 To UBound($aPieces) - 1
            Local $aPts = $aPieces[$i]
            If $sF1 <> "" And MapExists($mColors, $sF1) Then __Xfl_AddSeg($mSegs, $sF1, $aPts, False)
            If $sF0 <> "" And MapExists($mColors, $sF0) Then __Xfl_AddSeg($mSegs, $sF0, $aPts, True)
        Next
    Next

    Local $aFills[0][2]
    For $sFill In MapKeys($mSegs)
        Local $aContours = __Xfl_ChainSegments($mSegs[$sFill])
        ReDim $aFills[UBound($aFills) + 1][2]
        $aFills[UBound($aFills) - 1][0] = $mColors[$sFill]
        $aFills[UBound($aFills) - 1][1] = $aContours
    Next
    Return $aFills
EndFunc

Func __Xfl_AddSeg(ByRef $mSegs, $sFill, $aPts, $bReverse)
    Local $n = UBound($aPts) / 2
    Local $aP[UBound($aPts)]
    For $i = 0 To $n - 1
        Local $j = $bReverse ? ($n - 1 - $i) : $i
        $aP[2 * $i] = $aPts[2 * $j]
        $aP[2 * $i + 1] = $aPts[2 * $j + 1]
    Next
    Local $aList
    If MapExists($mSegs, $sFill) Then
        $aList = $mSegs[$sFill]
    Else
        Local $aEmpty[0][3]
        $aList = $aEmpty
    EndIf
    Local $k = UBound($aList)
    ReDim $aList[$k + 1][3]
    $aList[$k][0] = $aP[0] & "," & $aP[1]
    $aList[$k][1] = $aP[2 * $n - 2] & "," & $aP[2 * $n - 1]
    $aList[$k][2] = $aP
    $mSegs[$sFill] = $aList
EndFunc

; Chaine les segments d'un remplissage en contours fermes (points en px).
Func __Xfl_ChainSegments($aList)
    Local $n = UBound($aList)
    Local $aUsed[$n]
    For $i = 0 To $n - 1
        $aUsed[$i] = False
    Next
    Local $aContours[0]
    For $iStart = 0 To $n - 1
        If $aUsed[$iStart] Then ContinueLoop
        Local $aPoly[0]
        Local $iCur = $iStart
        Local $sFirst = $aList[$iStart][0]
        While $iCur >= 0
            $aUsed[$iCur] = True
            Local $aP = $aList[$iCur][2]
            ; Le 1er point d'un segment repete le dernier du precedent.
            Local $iFrom = (UBound($aPoly) = 0) ? 0 : 2
            For $k = $iFrom To UBound($aP) - 1
                ReDim $aPoly[UBound($aPoly) + 1]
                $aPoly[UBound($aPoly) - 1] = $aP[$k] / 20
            Next
            Local $sEnd = $aList[$iCur][1]
            If $sEnd = $sFirst Then ExitLoop
            $iCur = -1
            For $j = 0 To $n - 1
                If Not $aUsed[$j] And $aList[$j][0] = $sEnd Then
                    $iCur = $j
                    ExitLoop
                EndIf
            Next
        WEnd
        If UBound($aPoly) >= 6 Then
            ReDim $aContours[UBound($aContours) + 1]
            $aContours[UBound($aContours) - 1] = $aPoly
        EndIf
    Next
    Return $aContours
EndFunc

; Decoupe une chaine d'aretes XFL en morceaux continus (tableaux plats de
; points en twips). Commandes : ! deplacement, | ou / ligne, [ ou ] courbe
; quadratique (controle puis arrivee), S<n> marqueur de style (ignore).
; Nombres decimaux ou hexadecimaux signes (#XXXXXX.YY).
Func __Xfl_ParseEdgeString($sEdges)
    Local $aTok = StringRegExp($sEdges, "[!|/\[\]]|S\d+|#[0-9A-Fa-f]+(?:\.[0-9A-Fa-f]+)?|-?\d+(?:\.\d+)?", 3)
    Local $aPieces[0]
    Local $aCur[0]
    Local $fX = 0, $fY = 0
    Local $i = 0, $n = UBound($aTok)
    While $i < $n
        Local $sT = $aTok[$i]
        $i += 1
        Switch $sT
            Case "!"
                If UBound($aCur) >= 4 Then __Xfl_PushPiece($aPieces, $aCur)
                Local $aEmpty[0]
                $aCur = $aEmpty
                $fX = __Xfl_Num($aTok[$i])
                $fY = __Xfl_Num($aTok[$i + 1])
                $i += 2
                __Xfl_PushPoint($aCur, $fX, $fY)
            Case "|", "/"
                If UBound($aCur) = 0 Then __Xfl_PushPoint($aCur, $fX, $fY)
                $fX = __Xfl_Num($aTok[$i])
                $fY = __Xfl_Num($aTok[$i + 1])
                $i += 2
                __Xfl_PushPoint($aCur, $fX, $fY)
            Case "[", "]"
                If UBound($aCur) = 0 Then __Xfl_PushPoint($aCur, $fX, $fY)
                Local $fCx = __Xfl_Num($aTok[$i])
                Local $fCy = __Xfl_Num($aTok[$i + 1])
                Local $fAx = __Xfl_Num($aTok[$i + 2])
                Local $fAy = __Xfl_Num($aTok[$i + 3])
                $i += 4
                ; Quadratique aplatie en 8 segments.
                For $s = 1 To 8
                    Local $t = $s / 8
                    Local $u = 1 - $t
                    __Xfl_PushPoint($aCur, $u * $u * $fX + 2 * $u * $t * $fCx + $t * $t * $fAx, _
                            $u * $u * $fY + 2 * $u * $t * $fCy + $t * $t * $fAy)
                Next
                $fX = $fAx
                $fY = $fAy
            Case Else
                ; Marqueur de style ou nombre orphelin : ignore.
        EndSwitch
    WEnd
    If UBound($aCur) >= 4 Then __Xfl_PushPiece($aPieces, $aCur)
    Return $aPieces
EndFunc

Func __Xfl_PushPoint(ByRef $aCur, $fX, $fY)
    Local $k = UBound($aCur)
    ReDim $aCur[$k + 2]
    $aCur[$k] = $fX
    $aCur[$k + 1] = $fY
EndFunc

Func __Xfl_PushPiece(ByRef $aPieces, $aCur)
    ReDim $aPieces[UBound($aPieces) + 1]
    $aPieces[UBound($aPieces) - 1] = $aCur
EndFunc

Func __Xfl_Num($sTok)
    If StringLeft($sTok, 1) <> "#" Then Return Number($sTok)
    Local $aParts = StringSplit(StringTrimLeft($sTok, 1), ".", 2)
    Local $iInt = Dec($aParts[0])
    Local $iBits = 4 * StringLen($aParts[0])
    If $iBits > 0 And $iBits < 64 And $iInt >= 2 ^ ($iBits - 1) Then $iInt -= 2 ^ $iBits
    Local $fFrac = 0
    If UBound($aParts) > 1 Then $fFrac = Dec($aParts[1]) / (16 ^ StringLen($aParts[1]))
    Return $iInt + $fFrac
EndFunc

; ---------------------------------------------------------------------------
; Matrices et couleurs
; ---------------------------------------------------------------------------

; Composition : renvoie P o C (C applique d'abord).
Func Xfl_MatrixMul($aP, $aC)
    Local $aR[6]
    $aR[0] = $aP[0] * $aC[0] + $aP[2] * $aC[1]
    $aR[1] = $aP[1] * $aC[0] + $aP[3] * $aC[1]
    $aR[2] = $aP[0] * $aC[2] + $aP[2] * $aC[3]
    $aR[3] = $aP[1] * $aC[2] + $aP[3] * $aC[3]
    $aR[4] = $aP[0] * $aC[4] + $aP[2] * $aC[5] + $aP[4]
    $aR[5] = $aP[1] * $aC[4] + $aP[3] * $aC[5] + $aP[5]
    Return $aR
EndFunc

Func Xfl_MatrixIdentity()
    Local $aM[6] = [1, 0, 0, 1, 0, 0]
    Return $aM
EndFunc

Func Xfl_MatrixTranslate($fX, $fY)
    Local $aM[6] = [1, 0, 0, 1, $fX, $fY]
    Return $aM
EndFunc

; Composition de couleurs : parent applique apres l'enfant.
Func __Xfl_ColorMul($aP, $aC)
    If Not IsArray($aC) Then Return $aP
    If Not IsArray($aP) Then Return $aC
    Local $aR[8]
    For $i = 0 To 3
        $aR[$i] = $aP[$i] * $aC[$i]
        $aR[$i + 4] = $aP[$i] * $aC[$i + 4] + $aP[$i + 4]
    Next
    Return $aR
EndFunc

Func __Xfl_ColorLerp($aA, $aB, $t)
    If Not IsArray($aA) And Not IsArray($aB) Then Return 0
    Local $aN[8] = [1, 1, 1, 1, 0, 0, 0, 0]
    If Not IsArray($aA) Then $aA = $aN
    If Not IsArray($aB) Then $aB = $aN
    Local $aR[8]
    For $i = 0 To 7
        $aR[$i] = $aA[$i] + ($aB[$i] - $aA[$i]) * $t
    Next
    Return $aR
EndFunc

; ---------------------------------------------------------------------------
; Rendu
; ---------------------------------------------------------------------------

; Rend l'image $iFrame (0-based) du symbole sur $hGraphics avec la matrice
; $aM et la couleur $aCt (0 = neutre). Les ancres sont ajoutees a $g_aXflAnchors.
; $iTime : images ecoulees depuis le debut de la pose (horloge des clips
; imbriques, qui jouent leur propre timeline quelle que soit celle du parent).
Func Xfl_RenderSymbol($hGraphics, $sName, $iFrame, $aM, $aCt = 0, $iTime = -1, $sAnchorPrefix = "")
    If $iTime < 0 Then $iTime = $iFrame
    Local $mSym = Xfl_GetSymbol($sName)
    If @error Then Return SetError(1, 0, False)
    Local $aLayers = $mSym.layers
    Local $iLayers = UBound($aLayers)

    ; Forme de chaque calque masque a cette image (region GDI+ en pixels du
    ; canevas, 0 = pas de decoupe), avant de dessiner les calques qu'il masque.
    Local $aMaskRegions[$iLayers]
    For $iL = 0 To $iLayers - 1
        $aMaskRegions[$iL] = 0
        Local $mMaskLayer = $aLayers[$iL]
        If $mMaskLayer.type = "mask" Then $aMaskRegions[$iL] = __Xfl_BuildMaskRegion($mMaskLayer, $iFrame, $aM, $iTime, $sAnchorPrefix)
    Next

    ; Rendu superpose (cf. $g_sXflOverlayInstance) : dans le symbole qui porte
    ; l'instance, on part de son calque et le reste est dessine normalement ;
    ; ailleurs, on ne garde que les symboles qui la contiennent.
    Local $iFirst = $iLayers - 1
    Local $sOverlay = $g_sXflOverlayInstance
    Local $bFilter = False
    If $sOverlay <> "" Then
        Local $iCut = __Xfl_OverlayLayer($mSym, $sOverlay)
        If $iCut >= 0 Then
            $iFirst = $iCut
            $g_sXflOverlayInstance = ""
        Else
            $bFilter = True
        EndIf
    EndIf

    ; Les calques sont listes du haut vers le bas : on dessine depuis le bas.
    For $iL = $iFirst To 0 Step -1
        Local $mLayer = $aLayers[$iL]
        If $mLayer.type <> "normal" Then ContinueLoop
        Local $iLocal = 0
        Local $aRes = __Xfl_ResolveLayerFrame($mLayer, $iFrame, $iLocal)
        If UBound($aRes) = 0 Then ContinueLoop

        ; Calque masque : dessin limite a la forme du masque (intersectee avec une
        ; decoupe deja en place), puis decoupe precedente restauree.
        Local $iParent = $mLayer.parent
        Local $iState = -1
        If $iParent >= 0 And $iParent < $iLayers Then
            If $aMaskRegions[$iParent] <> 0 Then
                $iState = _GDIPlus_GraphicsSave($hGraphics)
                _GDIPlus_GraphicsSetClipRegion($hGraphics, $aMaskRegions[$iParent], 1) ; intersection
            EndIf
        EndIf
        For $e = 0 To UBound($aRes) - 1
            If $bFilter And Not __Xfl_ElementHasInstance($aRes[$e][0], $sOverlay) Then ContinueLoop
            __Xfl_RenderElement($hGraphics, $aRes[$e][0], $iLocal, Xfl_MatrixMul($aM, $aRes[$e][1]), _
                    __Xfl_ColorMul($aCt, $aRes[$e][2]), $iTime, $sAnchorPrefix)
        Next
        If $iState >= 0 Then _GDIPlus_GraphicsRestore($hGraphics, $iState)
    Next
    $g_sXflOverlayInstance = $sOverlay

    For $iL = 0 To $iLayers - 1
        If $aMaskRegions[$iL] <> 0 Then _GDIPlus_RegionDispose($aMaskRegions[$iL])
    Next
    Return True
EndFunc

; Calque (index) du symbole qui porte une instance nommee $sInst, a n'importe
; quelle image ; -1 si aucun.
Func __Xfl_OverlayLayer($mSym, $sInst)
    Local $aLayers = $mSym.layers
    For $iL = 0 To UBound($aLayers) - 1
        Local $mLayer = $aLayers[$iL]
        Local $aFrames = $mLayer.frames
        For $f = 0 To UBound($aFrames) - 1
            Local $mF = $aFrames[$f]
            Local $aEls = $mF.elements
            For $e = 0 To UBound($aEls) - 1
                Local $mEl = $aEls[$e]
                If $mEl.inst == $sInst Then Return $iL
            Next
        Next
    Next
    Return -1
EndFunc

; Vrai si l'element (symbole, groupe) contient, a une profondeur quelconque,
; une instance nommee $sInst.
Func __Xfl_ElementHasInstance($mEl, $sInst)
    If $mEl.inst == $sInst Then Return True
    Switch $mEl.kind
        Case "group"
            Local $aMembers = $mEl.members
            For $i = 0 To UBound($aMembers) - 1
                If __Xfl_ElementHasInstance($aMembers[$i], $sInst) Then Return True
            Next
        Case "symbol"
            Return __Xfl_SymbolHasInstance($mEl.lib, $sInst)
    EndSwitch
    Return False
EndFunc

Func __Xfl_SymbolHasInstance($sName, $sInst)
    Local $sKey = $sInst & "|" & $sName
    If MapExists($g_mXflOverlayContains, $sKey) Then Return ($g_mXflOverlayContains[$sKey] = 1)
    $g_mXflOverlayContains[$sKey] = 0
    Local $mSym = Xfl_GetSymbol($sName)
    If @error Then Return False
    Local $bHas = False
    Local $aLayers = $mSym.layers
    For $iL = 0 To UBound($aLayers) - 1
        Local $mLayer = $aLayers[$iL]
        Local $aFrames = $mLayer.frames
        For $f = 0 To UBound($aFrames) - 1
            Local $mF = $aFrames[$f]
            Local $aEls = $mF.elements
            For $e = 0 To UBound($aEls) - 1
                If __Xfl_ElementHasInstance($aEls[$e], $sInst) Then
                    $bHas = True
                    ExitLoop 3
                EndIf
            Next
        Next
    Next
    $g_mXflOverlayContains[$sKey] = ($bHas ? 1 : 0)
    Return $bHas
EndFunc

; Elements d'un calque a l'image $iFrame, interpolation de mouvement comprise :
; tableau [n][3] (element, matrice locale, couleur locale), vide si le calque n'a
; rien a cette image. $iLocal recoit le rang de l'image dans son image cle.
Func __Xfl_ResolveLayerFrame($mLayer, $iFrame, ByRef $iLocal)
    Local $aNone[0][3]
    Local $aFrames = $mLayer.frames
    Local $iKey = -1
    For $k = 0 To UBound($aFrames) - 1
        Local $mF = $aFrames[$k]
        If $iFrame >= $mF.index And $iFrame < $mF.index + $mF.duration Then
            $iKey = $k
            ExitLoop
        EndIf
    Next
    If $iKey < 0 Then Return $aNone
    Local $mFrame = $aFrames[$iKey]
    Local $aEls = $mFrame.elements
    $iLocal = $iFrame - $mFrame.index
    If UBound($aEls) = 0 Then Return $aNone

    ; Interpolation de mouvement : vers le 1er element de l'image cle suivante.
    Local $mNextEl = 0, $fT = 0
    If $mFrame.tween = "motion" And UBound($aEls) = 1 And $iKey + 1 < UBound($aFrames) Then
        Local $mNext = $aFrames[$iKey + 1]
        Local $aNextEls = $mNext.elements
        If UBound($aNextEls) >= 1 Then
            $mNextEl = $aNextEls[0]
            $fT = $iLocal / $mFrame.duration
            ; Acceleration classique (-100..100) : positive = ralentit a l'arrivee.
            Local $fE = $mFrame.accel / 100
            $fT = $fT + $fE * $fT * (1 - $fT)
        EndIf
    EndIf

    Local $aOut[UBound($aEls)][3]
    For $e = 0 To UBound($aEls) - 1
        Local $mEl = $aEls[$e]
        Local $aElM = $mEl.m
        Local $aElCt = $mEl.ct
        If IsMap($mNextEl) Then
            Local $aNm = $mNextEl.m
            For $c = 0 To 5
                $aElM[$c] = $aElM[$c] + ($aNm[$c] - $aElM[$c]) * $fT
            Next
            $aElCt = __Xfl_ColorLerp($aElCt, $mNextEl.ct, $fT)
        EndIf
        $aOut[$e][0] = $mEl
        $aOut[$e][1] = $aElM
        $aOut[$e][2] = $aElCt
    Next
    Return $aOut
EndFunc

Func __Xfl_RenderElement($hGraphics, $mEl, $iLocal, $aM, $aCt, $iTime, $sAnchorPrefix)
    ; Releve d'ancre (avant le filtre de visibilite : une instance cachee garde
    ; sa position, qui sert au generateur).
    __Xfl_RecordAnchor($mEl, $aM, $sAnchorPrefix)
    If $mEl.inst <> "" And MapExists($g_mXflHiddenInstances, $mEl.inst) Then Return
    If $mEl.lib <> "" And MapExists($g_mXflLibraryOffsets, $mEl.lib) Then
        Local $aOffset = $g_mXflLibraryOffsets[$mEl.lib]
        $aM = Xfl_MatrixMul(Xfl_MatrixTranslate($aOffset[0], $aOffset[1]), $aM)
    EndIf

    Switch $mEl.kind
        Case "bitmap"
            Local $hBmp = Xfl_GetBitmap($mEl.lib)
            If $hBmp <> 0 Then __Xfl_DrawBitmap($hGraphics, $hBmp, $aM, $aCt)
        Case "shape"
            __Xfl_DrawShape($hGraphics, $mEl.fills, $aM, $aCt)
        Case "group"
            Local $aMembers = $mEl.members
            For $i = 0 To UBound($aMembers) - 1
                Local $mMember = $aMembers[$i]
                __Xfl_RenderElement($hGraphics, $mMember, $iLocal, Xfl_MatrixMul($aM, $mMember.m), _
                        __Xfl_ColorMul($aCt, $mMember.ct), $iTime, $sAnchorPrefix)
            Next
        Case "symbol"
            Local $mChild = Xfl_GetSymbol($mEl.lib)
            If @error Then Return
            Xfl_RenderSymbol($hGraphics, $mEl.lib, __Xfl_ChildFrame($mEl, $mChild, $iLocal, $iTime), $aM, $aCt, $iTime, $sAnchorPrefix)
    EndSwitch
EndFunc

; Image jouee par une instance de symbole : un graphique suit la timeline de son
; parent ; un clip joue la sienne, sauf image imposee ($g_mXflRestFrames).
Func __Xfl_ChildFrame($mEl, $mChild, $iLocal, $iTime)
    Local $iLen = $mChild.length
    If $mEl.symbolType = "graphic" Then
        Switch $mEl.loop
            Case "single frame"
                Return $mEl.firstFrame
            Case "play once"
                Local $iOnce = $mEl.firstFrame + $iLocal
                If $iOnce > $iLen - 1 Then $iOnce = $iLen - 1
                Return $iOnce
            Case Else
                Return Mod($mEl.firstFrame + $iLocal, ($iLen > 0 ? $iLen : 1))
        EndSwitch
    EndIf
    If MapExists($g_mXflRestFrames, $mEl.lib) Then
        ; Clip a image imposee (yeux ouverts, bouche fermee, chapeau porte) : son
        ; animation est pilotee par le jeu. Bornee a la derniere image, comme un
        ; gotoAndStop au-dela de la timeline (« mask bed chapeau » n'a que 6
        ; images pour 11 chapeaux).
        Local $iRest = $g_mXflRestFrames[$mEl.lib]
        If $iRest > $iLen - 1 Then $iRest = $iLen - 1
        If $iRest < 0 Then $iRest = 0
        Return $iRest
    EndIf
    Return __Xfl_ClipFrame($mChild, $iTime)
EndFunc

; ---------------------------------------------------------------------------
; Masques (issue #1099)
; ---------------------------------------------------------------------------

; Region de decoupe d'un calque masque a l'image $iFrame (pixels du canevas),
; ou 0 si le calque ne decoupe rien : image vide, ou instance cachee (masque
; neutralise). Une instance visible sans forme donne une region vide : comme
; dans Flash, les calques masques disparaissent.
Func __Xfl_BuildMaskRegion($mLayer, $iFrame, $aM, $iTime, $sAnchorPrefix)
    Local $iLocal = 0
    Local $aRes = __Xfl_ResolveLayerFrame($mLayer, $iFrame, $iLocal)
    Local $hRegion = 0
    For $e = 0 To UBound($aRes) - 1
        Local $mEl = $aRes[$e][0]
        Local $aElM = Xfl_MatrixMul($aM, $aRes[$e][1])
        __Xfl_RecordAnchor($mEl, $aElM, $sAnchorPrefix)
        If $mEl.inst <> "" And MapExists($g_mXflHiddenInstances, $mEl.inst) Then ContinueLoop
        If $hRegion = 0 Then
            $hRegion = _GDIPlus_RegionCreate()
            _GDIPlus_RegionSetEmpty($hRegion)
        EndIf
        __Xfl_AddElementToRegion($hRegion, $mEl, $iLocal, $aElM, $iTime)
    Next
    Return $hRegion
EndFunc

; Region couverte par l'image $iFrame du symbole $sName pose avec la matrice $aM
; (union de ses formes, en pixels du canevas). A liberer par _GDIPlus_RegionDispose.
; Sert a decouper une pose qui ne vient pas du .fla (rangees propres au jeu) par
; le masque d'une pose voisine.
Func Xfl_CreateSymbolRegion($sName, $iFrame, $aM)
    Local $mSym = Xfl_GetSymbol($sName)
    If @error Then Return SetError(1, 0, 0)
    ; Bornee a la derniere image, comme un gotoAndStop.
    If $iFrame > $mSym.length - 1 Then $iFrame = $mSym.length - 1
    Local $hRegion = _GDIPlus_RegionCreate()
    _GDIPlus_RegionSetEmpty($hRegion)
    __Xfl_AddSymbolToRegion($hRegion, $mSym, $iFrame, $aM, $iFrame)
    Return $hRegion
EndFunc

Func __Xfl_AddSymbolToRegion($hRegion, $mSym, $iFrame, $aM, $iTime)
    Local $aLayers = $mSym.layers
    For $iL = 0 To UBound($aLayers) - 1
        Local $mLayer = $aLayers[$iL]
        If $mLayer.type <> "normal" Then ContinueLoop
        Local $iLocal = 0
        Local $aRes = __Xfl_ResolveLayerFrame($mLayer, $iFrame, $iLocal)
        For $e = 0 To UBound($aRes) - 1
            __Xfl_AddElementToRegion($hRegion, $aRes[$e][0], $iLocal, Xfl_MatrixMul($aM, $aRes[$e][1]), $iTime)
        Next
    Next
EndFunc

; Ajoute a $hRegion la surface d'un element : remplissages d'une forme, cadre
; d'un bitmap, contenu d'un groupe ou d'un symbole.
Func __Xfl_AddElementToRegion($hRegion, $mEl, $iLocal, $aM, $iTime)
    Switch $mEl.kind
        Case "shape"
            Local $aFills = $mEl.fills
            For $f = 0 To UBound($aFills) - 1
                Local $aContours = $aFills[$f][1]
                Local $hPath = _GDIPlus_PathCreate(0) ; alterne : les trous restent vides
                For $c = 0 To UBound($aContours) - 1
                    Local $aPoly = $aContours[$c]
                    Local $n = UBound($aPoly) / 2
                    Local $aPts[$n + 1][2]
                    $aPts[0][0] = $n
                    For $k = 0 To $n - 1
                        $aPts[$k + 1][0] = $aM[0] * $aPoly[2 * $k] + $aM[2] * $aPoly[2 * $k + 1] + $aM[4]
                        $aPts[$k + 1][1] = $aM[1] * $aPoly[2 * $k] + $aM[3] * $aPoly[2 * $k + 1] + $aM[5]
                    Next
                    _GDIPlus_PathAddPolygon($hPath, $aPts)
                Next
                _GDIPlus_RegionCombinePath($hRegion, $hPath, 2) ; union
                _GDIPlus_PathDispose($hPath)
            Next
        Case "bitmap"
            Local $hBmp = Xfl_GetBitmap($mEl.lib)
            If $hBmp = 0 Then Return
            Local $iW = _GDIPlus_ImageGetWidth($hBmp), $iH = _GDIPlus_ImageGetHeight($hBmp)
            Local $aCorners[4][2] = [[0, 0], [$iW, 0], [$iW, $iH], [0, $iH]]
            Local $aRect[5][2]
            $aRect[0][0] = 4
            For $k = 0 To 3
                $aRect[$k + 1][0] = $aM[0] * $aCorners[$k][0] + $aM[2] * $aCorners[$k][1] + $aM[4]
                $aRect[$k + 1][1] = $aM[1] * $aCorners[$k][0] + $aM[3] * $aCorners[$k][1] + $aM[5]
            Next
            Local $hRectPath = _GDIPlus_PathCreate(0)
            _GDIPlus_PathAddPolygon($hRectPath, $aRect)
            _GDIPlus_RegionCombinePath($hRegion, $hRectPath, 2)
            _GDIPlus_PathDispose($hRectPath)
        Case "group"
            Local $aMembers = $mEl.members
            For $i = 0 To UBound($aMembers) - 1
                Local $mMember = $aMembers[$i]
                __Xfl_AddElementToRegion($hRegion, $mMember, $iLocal, Xfl_MatrixMul($aM, $mMember.m), $iTime)
            Next
        Case "symbol"
            Local $mChild = Xfl_GetSymbol($mEl.lib)
            If @error Then Return
            __Xfl_AddSymbolToRegion($hRegion, $mChild, __Xfl_ChildFrame($mEl, $mChild, $iLocal, $iTime), $aM, $iTime)
    EndSwitch
EndFunc

; Image d'un clip imbrique apres $iTime images de lecture : boucle sur sa
; timeline, ou s'arrete sur son premier stop().
Func __Xfl_ClipFrame($mSym, $iTime)
    Local $iLen = $mSym.length
    If $iLen <= 1 Then Return 0
    Local $iStop = -1
    Local $mScripts = $mSym.scripts
    For $sKey In MapKeys($mScripts)
        If StringRegExp($mScripts[$sKey], "\bstop\s*\(") And ($iStop < 0 Or Int($sKey) < $iStop) Then $iStop = Int($sKey)
    Next
    If $iStop >= 0 And $iTime >= $iStop Then Return $iStop
    Return Mod($iTime, $iLen)
EndFunc

; Releve l'ancre d'un element si son nom d'instance ou son symbole est suivi.
Func __Xfl_RecordAnchor($mEl, $aM, $sAnchorPrefix)
    If $mEl.inst <> "" And MapExists($g_mXflAnchorInstances, $mEl.inst) Then
        __Xfl_PushAnchor($sAnchorPrefix & $g_mXflAnchorInstances[$mEl.inst], $aM, $mEl.lib)
    ElseIf $mEl.lib <> "" And MapExists($g_mXflAnchorLibraries, $mEl.lib) Then
        __Xfl_PushAnchor($sAnchorPrefix & $g_mXflAnchorLibraries[$mEl.lib], $aM, $mEl.lib)
    EndIf
EndFunc

Func __Xfl_PushAnchor($sKey, $aM, $sLib)
    If $g_iXflAnchorCount >= UBound($g_aXflAnchors) Then ReDim $g_aXflAnchors[$g_iXflAnchorCount + 8][3]
    $g_aXflAnchors[$g_iXflAnchorCount][0] = $sKey
    $g_aXflAnchors[$g_iXflAnchorCount][1] = $aM
    $g_aXflAnchors[$g_iXflAnchorCount][2] = $sLib
    $g_iXflAnchorCount += 1
EndFunc

Func Xfl_ResetAnchors()
    $g_iXflAnchorCount = 0
EndFunc

; Premiere ancre relevee pour $sKey (matrice), ou 0.
Func Xfl_FindAnchor($sKey)
    For $i = 0 To $g_iXflAnchorCount - 1
        If $g_aXflAnchors[$i][0] = $sKey Then Return $g_aXflAnchors[$i][1]
    Next
    Return 0
EndFunc

; Symbole de la premiere instance relevee pour $sKey, ou "".
Func Xfl_FindAnchorLib($sKey)
    For $i = 0 To $g_iXflAnchorCount - 1
        If $g_aXflAnchors[$i][0] = $sKey Then Return $g_aXflAnchors[$i][2]
    Next
    Return ""
EndFunc

Func __Xfl_SetTransform($hGraphics, $aM)
    Local $hMatrix = _GDIPlus_MatrixCreate2($aM[0], $aM[1], $aM[2], $aM[3], $aM[4], $aM[5])
    _GDIPlus_GraphicsSetTransform($hGraphics, $hMatrix)
    _GDIPlus_MatrixDispose($hMatrix)
EndFunc

Func __Xfl_DrawBitmap($hGraphics, $hBmp, $aM, $aCt)
    Local $iW = _GDIPlus_ImageGetWidth($hBmp)
    Local $iH = _GDIPlus_ImageGetHeight($hBmp)
    __Xfl_SetTransform($hGraphics, $aM)
    Local $hAttr = 0
    If IsArray($aCt) Then
        $hAttr = _GDIPlus_ImageAttributesCreate()
        Local $tCM = DllStructCreate($tagGDIPCOLORMATRIX)
        DllStructSetData($tCM, "m", $aCt[0], 1)
        DllStructSetData($tCM, "m", $aCt[1], 7)
        DllStructSetData($tCM, "m", $aCt[2], 13)
        DllStructSetData($tCM, "m", $aCt[3], 19)
        DllStructSetData($tCM, "m", $aCt[4] / 255, 21)
        DllStructSetData($tCM, "m", $aCt[5] / 255, 22)
        DllStructSetData($tCM, "m", $aCt[6] / 255, 23)
        DllStructSetData($tCM, "m", $aCt[7] / 255, 24)
        DllStructSetData($tCM, "m", 1, 25)
        _GDIPlus_ImageAttributesSetColorMatrix($hAttr, 0, True, $tCM)
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBmp, 0, 0, $iW, $iH, 0, 0, $iW, $iH, $hAttr)
    If $hAttr <> 0 Then _GDIPlus_ImageAttributesDispose($hAttr)
    _GDIPlus_GraphicsResetTransform($hGraphics)
EndFunc

Func __Xfl_ApplyColor($iArgb, $aCt)
    If Not IsArray($aCt) Then Return $iArgb
    Local $aC[4] = [BitAND(BitShift($iArgb, 16), 0xFF), BitAND(BitShift($iArgb, 8), 0xFF), BitAND($iArgb, 0xFF), _
            BitAND(BitShift($iArgb, 24), 0xFF)]
    For $i = 0 To 3
        $aC[$i] = Round($aC[$i] * $aCt[$i] + $aCt[$i + 4])
        If $aC[$i] < 0 Then $aC[$i] = 0
        If $aC[$i] > 255 Then $aC[$i] = 255
    Next
    Return BitOR(BitShift($aC[3], -24), BitShift($aC[0], -16), BitShift($aC[1], -8), $aC[2])
EndFunc

Func __Xfl_DrawShape($hGraphics, $aFills, $aM, $aCt)
    __Xfl_SetTransform($hGraphics, $aM)
    For $f = 0 To UBound($aFills) - 1
        Local $aContours = $aFills[$f][1]
        Local $hPath = _GDIPlus_PathCreate(0) ; alterne : les trous restent vides
        For $c = 0 To UBound($aContours) - 1
            Local $aPoly = $aContours[$c]
            Local $n = UBound($aPoly) / 2
            Local $aPts[$n + 1][2]
            $aPts[0][0] = $n
            For $k = 0 To $n - 1
                $aPts[$k + 1][0] = $aPoly[2 * $k]
                $aPts[$k + 1][1] = $aPoly[2 * $k + 1]
            Next
            _GDIPlus_PathAddPolygon($hPath, $aPts)
        Next
        Local $hBrush = _GDIPlus_BrushCreateSolid(__Xfl_ApplyColor($aFills[$f][0], $aCt))
        _GDIPlus_GraphicsFillPath($hGraphics, $hPath, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
        _GDIPlus_PathDispose($hPath)
    Next
    _GDIPlus_GraphicsResetTransform($hGraphics)
EndFunc

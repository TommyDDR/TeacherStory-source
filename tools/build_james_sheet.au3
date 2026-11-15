#include <GDIPlus.au3>
#include <File.au3>
#include "lib\XflReader.au3"

; Generation de la spritesheet de James depuis le .fla de l'original (issue #1141).
;
;   "C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe" tools\build_james_sheet.au3 [chemin\gfx.fla]
;
; Lit les symboles james_normal_front (vue de face) et james_normal_back (vue de
; dos) : chaque libelle de leur timeline est un clip de l'original (iso/Teacher.hx,
; updateMC). Chaque image de chaque clip est composee comme le ferait Flash
; (cf. lib\XflReader.au3), puis les images identiques sont fusionnees : une
; rangee par clip, une colonne par image distincte.
;
; Produit :
;   assets/images/james/james.png    la feuille (rangees de l'original, puis les
;                                    rangees propres au jeu reprises de l'ancienne
;                                    feuille tools\james_sheet\james_legacy.png) ;
;   src/JamesClipsData.au3           constantes $JAMES_ANIM_*, sequences (colonne,
;                                    duree en ms), mode de lecture, ancres du
;                                    chapeau et de la bouche par colonne, placement
;                                    des chapeaux et des bouches de l'original ;
;   tools/james_sheet/report.txt     calage sur l'ancienne feuille et correspondance
;                                    ancienne rangee -> nouveau clip.
;
; Le .fla (docs\client) n'est pas versionne : l'outil ne tourne que sur un poste
; qui l'a. Le jeu ne lit que les fichiers produits.

Global Const $JS_FPS = 30
Global Const $JS_CANVAS = 192
Global Const $JS_ORIGIN_X = 96
Global Const $JS_ORIGIN_Y = 120
Global Const $JS_LEGACY_W = 26
Global Const $JS_LEGACY_H = 37
; Rangees de reference de l'ancienne feuille pour le calage (pose debout).
Global Const $JS_LEGACY_ROW_STAND_FRONT = 29
Global Const $JS_LEGACY_ROW_STAND_BACK = 30

; Noms des 40 rangees de l'ancienne feuille (rapport et rangees conservees).
Global Const $JS_LEGACY_NAMES[40] = ["SPARK", "BAD", "SIT_BED", "DRINK_GLASS", "CROSS_ARMS", "TIE", "WRITE", _
        "TAPE_PIED_FACE", "FINGER_FACE", "FURAX", "FURAX_RUN_BACK", "FURAX_RUN_FACE", "THROW", "COMPUTER", _
        "POCKET", "RAMASSE", "BACKBOARD", "TALK", "TAPE_PIED_BACK", "PHONE", "HANGUP", "TWINOID", "WALK_BACK", _
        "DRINK_BOTTLE", "CHARGE_BACK", "FINGER", "FUSIL", "DRINK_JERRICAN", "WAKEUP", "STAND_FACE", "STAND_BACK", _
        "PIJAMA_WALK_FACE", "PIJAMA_WALK_BACK", "RELAX", "SHOOT", "WALK_FACE", "CHARGE", "SUPERJAMES", "CORRECT", _
        "BUY_COFFE"]
Global Const $JS_LEGACY_COUNTS[40] = [4, 2, 1, 7, 2, 5, 6, 2, 1, 2, 3, 3, 3, 4, 6, 3, 8, 5, 5, 6, _
        6, 3, 2, 3, 3, 3, 1, 5, 1, 1, 1, 3, 3, 1, 2, 2, 5, 6, 10, 4]

; Rangees propres au jeu, sans equivalent dans l'original, reprises telles
; quelles de l'ancienne feuille : [rangee ancienne, nom de constante, vue].
Global Const $JS_GAME_ROWS[2][3] = [ _
        [39, "GAME_BUY_COFFEE", "back"], _
        [4, "GAME_CROSS_ARMS", "back"]]

; Chapeaux de l'original (symboles « hats » / « hats back », image i = chapeau
; i+1) -> cle du jeu (assets/images/chapeaux/chapeau_<cle>.png).
Global Const $JS_HAT_KEYS[11] = ["cowboy", "tricorne", "templier", "centurion", "egyptien", "peruvien", _
        "trex", "tizoc", "noel", "renne", "bonhomme_neige"]

Global $g_sJsRoot = @ScriptDir & "\.."
Global $g_sJsReport = ""

; Clips composes : un Map par clip (.view, .label, .const, .columns (tableau de
; Maps .bits, .hat, .mouth), .steps (tableau [n][2] colonne, nb d'images),
; .mode, .loopFrame, .length).
Global $g_aJsClips[0]

_JS_Main()

Func _JS_Main()
    Local $sFla = $g_sJsRoot & "\docs\client\fla\gfx.fla"
    If $CmdLine[0] >= 1 Then $sFla = $CmdLine[1]
    If Not FileExists($sFla) Then _JS_Fail("Fichier introuvable : " & $sFla)

    _GDIPlus_Startup()
    If Not Xfl_Open($sFla, @TempDir & "\teacherstory_james_xfl") Then _JS_Fail("Lecture du .fla impossible")

    $g_mXflHiddenInstances["_hat"] = 1
    $g_mXflHiddenInstances["_mask"] = 1
    $g_mXflHiddenInstances["_case"] = 1
    $g_mXflHiddenInstances["_vrac"] = 1
    $g_mXflHiddenInstances["_thermo"] = 1
    ; Clips imbriques figes : le clignement des yeux est aleatoire dans l'original
    ; (script random(50)) et la bouche est animee par le jeu pendant la parole.
    $g_mXflRestFrames["yeux clignes"] = 4
    $g_mXflRestFrames["yeux malade"] = 4
    $g_mXflRestFrames["james bouche"] = 0
    $g_mXflAnchorInstances["_hat"] = "hat"
    $g_mXflAnchorLibraries["james bouche"] = "mouth"

    ; Placement de chaque vue dans le symbole « James » (lib.James) : image 1 =
    ; face, image 2 = dos (miroir). Le jeu, comme l'original, retourne ensuite
    ; le sprite entier selon la direction.
    Local $mJames = Xfl_GetSymbol("James")
    Local $aJLayers = $mJames.layers
    Local $mJLayer = $aJLayers[0]
    Local $aJFrames = $mJLayer.frames
    Local $aViews[2][2] = [["front", 0], ["back", 1]]
    For $v = 0 To 1
        Local $mJF = $aJFrames[$aViews[$v][1]]
        Local $aJEls = $mJF.elements
        Local $mJEl = $aJEls[0]
        _JS_ComposeView($aViews[$v][0], $mJEl.lib, Xfl_MatrixMul(Xfl_MatrixTranslate($JS_ORIGIN_X, $JS_ORIGIN_Y), $mJEl.m))
    Next

    Local $hLegacy = _GDIPlus_BitmapCreateFromFile($g_sJsRoot & "\tools\james_sheet\james_legacy.png")
    If $hLegacy = 0 Then _JS_Fail("Ancienne feuille introuvable")

    Local $aCal = _JS_Calibrate($hLegacy)
    _JS_ReportLegacyMapping($hLegacy, $aCal)
    _JS_WriteOutputs($hLegacy, $aCal)

    _GDIPlus_BitmapDispose($hLegacy)
    Xfl_Close()
    _GDIPlus_Shutdown()
    FileDelete($g_sJsRoot & "\tools\james_sheet\report.txt")
    FileWrite($g_sJsRoot & "\tools\james_sheet\report.txt", $g_sJsReport)
    ConsoleWrite($g_sJsReport)
EndFunc

Func _JS_Fail($sMsg)
    ConsoleWrite("ERREUR : " & $sMsg & @CRLF)
    Exit 1
EndFunc

Func _JS_Log($s)
    $g_sJsReport &= $s & @CRLF
EndFunc

; ---------------------------------------------------------------------------
; Composition
; ---------------------------------------------------------------------------

; Parcourt les libelles d'une vue et compose chaque clip.
Func _JS_ComposeView($sView, $sViewSymbol, $aViewM)
    Local $mView = Xfl_GetSymbol($sViewSymbol)
    Local $mLabels = $mView.labels
    ; Libelles tries par index d'image.
    Local $aLabels[0][2]
    For $sLabel In MapKeys($mLabels)
        ReDim $aLabels[UBound($aLabels) + 1][2]
        $aLabels[UBound($aLabels) - 1][0] = $mLabels[$sLabel]
        $aLabels[UBound($aLabels) - 1][1] = $sLabel
    Next
    _ArraySort2D($aLabels)

    For $i = 0 To UBound($aLabels) - 1
        Local $iAt = $aLabels[$i][0]
        Local $sLabel = $aLabels[$i][1]
        ; Mise au point : JS_ONLY=FRONT_STAND,BACK_STAND limite la composition.
        If EnvGet("JS_ONLY") <> "" And Not StringInStr("," & EnvGet("JS_ONLY") & ",", "," & StringUpper($sView) & "_" & _JS_LabelToConst($sLabel) & ",") Then ContinueLoop
        ; Instance de clip posee a cette image (calque normal, hors calque des libelles).
        Local $mInst = _JS_FindClipInstance($mView, $iAt)
        If Not IsMap($mInst) Then
            _JS_Log("  ! " & $sView & "/" & $sLabel & " : aucune instance")
            ContinueLoop
        EndIf
        _JS_ComposeClip($sView, $sLabel, $mInst.lib, Xfl_MatrixMul($aViewM, $mInst.m))
    Next
EndFunc

Func _ArraySort2D(ByRef $a)
    For $i = 1 To UBound($a) - 1
        Local $k0 = $a[$i][0], $k1 = $a[$i][1]
        Local $j = $i - 1
        While $j >= 0 And $a[$j][0] > $k0
            $a[$j + 1][0] = $a[$j][0]
            $a[$j + 1][1] = $a[$j][1]
            $j -= 1
        WEnd
        $a[$j + 1][0] = $k0
        $a[$j + 1][1] = $k1
    Next
EndFunc

Func _JS_FindClipInstance($mView, $iAt)
    Local $aLayers = $mView.layers
    For $l = 0 To UBound($aLayers) - 1
        Local $mLayer = $aLayers[$l]
        If $mLayer.type <> "normal" Then ContinueLoop
        Local $aFrames = $mLayer.frames
        For $f = 0 To UBound($aFrames) - 1
            Local $mF = $aFrames[$f]
            If $iAt >= $mF.index And $iAt < $mF.index + $mF.duration Then
                Local $aEls = $mF.elements
                If UBound($aEls) >= 1 Then
                    Local $mEl = $aEls[0]
                    If $mEl.kind = "symbol" Then Return $mEl
                EndIf
            EndIf
        Next
    Next
    Return 0
EndFunc

; Mode de lecture d'un clip d'apres ses scripts d'image :
;   stop()              -> joue une fois et reste sur cette image ;
;   gotoAndPlay("x")    -> boucle de l'image x a celle-ci ;
;   rien                -> boucle sur toute la timeline.
Func _JS_ComposeClip($sView, $sLabel, $sSymbol, $aM)
    Local $mSym = Xfl_GetSymbol($sSymbol)
    Local $iLength = $mSym.length
    Local $sMode = "loop", $iLoopFrame = 0, $iEnd = $iLength - 1
    Local $mScripts = $mSym.scripts
    Local $mLabels = $mSym.labels
    For $sKey In MapKeys($mScripts)
        Local $iAt = Int($sKey)
        Local $sCode = $mScripts[$sKey]
        If StringRegExp($sCode, "\bstop\s*\(") Then
            If $iAt < $iEnd Or $sMode = "loop" Then
                $sMode = "once"
                $iEnd = $iAt
            EndIf
        Else
            Local $aGo = StringRegExp($sCode, 'gotoAndPlay\s*\(\s*"([^"]+)"', 1)
            If Not @error And MapExists($mLabels, $aGo[0]) Then
                $sMode = "loopFrom"
                $iLoopFrame = $mLabels[$aGo[0]]
                $iEnd = $iAt
            EndIf
        EndIf
    Next

    Local $mClip[]
    $mClip.view = $sView
    $mClip.label = $sLabel
    $mClip.symbol = $sSymbol
    $mClip.const = StringUpper($sView) & "_" & _JS_LabelToConst($sLabel)
    $mClip.mode = $sMode
    $mClip.length = $iEnd + 1
    Local $aColumns[0]
    Local $aSteps[0][2]
    Local $aFrameCols[$iEnd + 1]

    Local $hCanvas = _GDIPlus_BitmapCreateFromScan0($JS_CANVAS, $JS_CANVAS)
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hCanvas)
    _GDIPlus_GraphicsSetInterpolationMode($hG, 5)   ; plus proche voisin
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 4)     ; centres de pixel en .5
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)       ; aplats sans anticrenelage

    For $f = 0 To $iEnd
        _GDIPlus_GraphicsClear($hG, 0)
        Xfl_ResetAnchors()
        Xfl_RenderSymbol($hG, $sSymbol, $f, $aM)
        Local $bBits = _JS_ReadBits($hCanvas, 0, 0, $JS_CANVAS, $JS_CANVAS)
        Local $sHat = _JS_AnchorString(Xfl_FindAnchor("hat"))
        Local $sMouth = _JS_AnchorString(Xfl_FindAnchor("mouth"))
        Local $iCol = -1
        For $c = 0 To UBound($aColumns) - 1
            Local $mCol = $aColumns[$c]
            If $mCol.hat == $sHat And $mCol.mouth == $sMouth And $mCol.bits = $bBits Then
                $iCol = $c
                ExitLoop
            EndIf
        Next
        If $iCol < 0 Then
            Local $mNew[]
            $mNew.bits = $bBits
            $mNew.hat = $sHat
            $mNew.mouth = $sMouth
            ReDim $aColumns[UBound($aColumns) + 1]
            $iCol = UBound($aColumns) - 1
            $aColumns[$iCol] = $mNew
        EndIf
        $aFrameCols[$f] = $iCol
        ; Images consecutives identiques = une seule etape plus longue, sauf a
        ; la frontiere de boucle (l'etape de reprise doit commencer pile la).
        Local $n = UBound($aSteps)
        If $n > 0 And $aSteps[$n - 1][0] = $iCol And Not ($sMode = "loopFrom" And $f = $iLoopFrame) Then
            $aSteps[$n - 1][1] += 1
        Else
            ReDim $aSteps[$n + 1][2]
            $aSteps[$n][0] = $iCol
            $aSteps[$n][1] = 1
            If $sMode = "loopFrom" And $f = $iLoopFrame Then $mClip.loopStep = $n
        EndIf
    Next
    _GDIPlus_GraphicsDispose($hG)
    _GDIPlus_BitmapDispose($hCanvas)

    If Not MapExists($mClip, "loopStep") Then $mClip.loopStep = 0
    $mClip.columns = $aColumns
    $mClip.steps = $aSteps
    $mClip.frameCols = $aFrameCols
    ReDim $g_aJsClips[UBound($g_aJsClips) + 1]
    $g_aJsClips[UBound($g_aJsClips) - 1] = $mClip
    ConsoleWrite($mClip.const & " : " & ($iEnd + 1) & " images, " & UBound($aColumns) & " colonnes, " & $sMode & @CRLF)
EndFunc

Func _JS_LabelToConst($sLabel)
    ; camelCase -> SNAKE : fingerCool -> FINGER_COOL, tel2 -> TEL2.
    Return StringUpper(StringRegExpReplace($sLabel, "([a-z])([A-Z])", "$1_$2"))
EndFunc

Func _JS_AnchorString($aM)
    If Not IsArray($aM) Then Return ""
    Return StringFormat("%.3f,%.3f,%.3f,%.3f,%.2f,%.2f", $aM[0], $aM[1], $aM[2], $aM[3], $aM[4], $aM[5])
EndFunc

; Pixels bruts (ARGB) d'un rectangle d'une image.
Func _JS_ReadBits($hBitmap, $iX, $iY, $iW, $iH)
    Local $tLock = _GDIPlus_BitmapLockBits($hBitmap, $iX, $iY, $iW, $iH, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    Local $iStride = DllStructGetData($tLock, "Stride")
    Local $pScan = DllStructGetData($tLock, "Scan0")
    Local $bBits
    If $iStride = $iW * 4 Then
        Local $tData = DllStructCreate("byte[" & $iStride * $iH & "]", $pScan)
        $bBits = DllStructGetData($tData, 1)
    Else
        ; Sous-rectangle : le pas de ligne est celui de l'image entiere.
        Local $tOut = DllStructCreate("byte[" & $iW * 4 * $iH & "]")
        For $y = 0 To $iH - 1
            Local $tRow = DllStructCreate("byte[" & $iW * 4 & "]", $pScan + $y * $iStride)
            Local $tDst = DllStructCreate("byte[" & $iW * 4 & "]", DllStructGetPtr($tOut) + $y * $iW * 4)
            DllStructSetData($tDst, 1, DllStructGetData($tRow, 1))
        Next
        $bBits = DllStructGetData($tOut, 1)
    EndIf
    _GDIPlus_BitmapUnlockBits($hBitmap, $tLock)
    Return $bBits
EndFunc

; Image GDI+ a partir de pixels bruts d'un canevas.
Func _JS_BitsToBitmap($bBits, $iW, $iH)
    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iW, $iH)
    Local $tLock = _GDIPlus_BitmapLockBits($hBmp, 0, 0, $iW, $iH, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    Local $tData = DllStructCreate("byte[" & $iW * 4 * $iH & "]", DllStructGetData($tLock, "Scan0"))
    DllStructSetData($tData, 1, $bBits)
    _GDIPlus_BitmapUnlockBits($hBmp, $tLock)
    Return $hBmp
EndFunc

; Recadre des pixels bruts (largeur $iW) au rectangle donne ; les pixels hors
; source sont transparents. $bMirror retourne horizontalement le rectangle.
Func _JS_CropBits(ByRef $tSrc, $iW, $iH, $iX, $iY, $iCw, $iCh, $bMirror = False)
    Local $tOut = DllStructCreate("int[" & $iCw * $iCh & "]")
    For $y = 0 To $iCh - 1
        Local $sy = $iY + $y
        If $sy < 0 Or $sy >= $iH Then ContinueLoop
        For $x = 0 To $iCw - 1
            Local $sx = $bMirror ? ($iX + $iCw - 1 - $x) : ($iX + $x)
            If $sx < 0 Or $sx >= $iW Then ContinueLoop
            DllStructSetData($tOut, 1, DllStructGetData($tSrc, 1, $sy * $iW + $sx + 1), $y * $iCw + $x + 1)
        Next
    Next
    Local $tView = DllStructCreate("byte[" & $iCw * $iCh * 4 & "]", DllStructGetPtr($tOut))
    Return DllStructGetData($tView, 1)
EndFunc

Func _JS_BitsToStruct($bBits)
    Local $t = DllStructCreate("int[" & BinaryLen($bBits) / 4 & "]")
    Local $tB = DllStructCreate("byte[" & BinaryLen($bBits) & "]", DllStructGetPtr($t))
    DllStructSetData($tB, 1, $bBits)
    Return $t
EndFunc

Func _JS_FindClip($sConst)
    For $i = 0 To UBound($g_aJsClips) - 1
        Local $m = $g_aJsClips[$i]
        If $m.const = $sConst Then Return $i
    Next
    Return -1
EndFunc

; ---------------------------------------------------------------------------
; Calage sur l'ancienne feuille
; ---------------------------------------------------------------------------

; Cherche ou tombe la case 26x37 de l'ancienne pose debout dans le canevas de
; la pose debout composee. Renvoie [x, y, miroir] de face puis de dos.
Func _JS_Calibrate($hLegacy)
    Local $aCal[6] = [-1, -1, False, -1, -1, False]
    Local $aRefs[2][3] = [["FRONT_STAND", $JS_LEGACY_ROW_STAND_FRONT, 0], ["BACK_STAND", $JS_LEGACY_ROW_STAND_BACK, 3]]
    For $r = 0 To 1
        Local $iClip = _JS_FindClip($aRefs[$r][0])
        Local $mClip = $g_aJsClips[$iClip]
        Local $aCols = $mClip.columns
        Local $mCol = $aCols[0]
        Local $tCanvas = _JS_BitsToStruct($mCol.bits)
        Local $bLegacy = _JS_ReadLegacyBits($hLegacy, 0, $aRefs[$r][1] * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H)
        Local $iBest = -1, $iBx = 0, $iBy = 0, $bBm = False
        ; Pixel repere : 1er pixel opaque de l'ancienne case. Seules les positions
        ; du canevas qui portent la meme couleur sont des candidates a verifier.
        Local $tLeg = _JS_BitsToStruct($bLegacy)
        Local $iLx = -1, $iLy = -1, $iLv = 0
        For $k = 0 To $JS_LEGACY_W * $JS_LEGACY_H - 1
            $iLv = DllStructGetData($tLeg, 1, $k + 1)
            If $iLv <> 0 Then
                $iLx = Mod($k, $JS_LEGACY_W)
                $iLy = Int($k / $JS_LEGACY_W)
                ExitLoop
            EndIf
        Next
        For $p = 0 To $JS_CANVAS * $JS_CANVAS - 1
            If DllStructGetData($tCanvas, 1, $p + 1) <> $iLv Then ContinueLoop
            Local $px = Mod($p, $JS_CANVAS), $py = Int($p / $JS_CANVAS)
            For $iMirror = 0 To 1
                Local $x = ($iMirror = 1) ? ($px - ($JS_LEGACY_W - 1 - $iLx)) : ($px - $iLx)
                Local $y = $py - $iLy
                Local $bCrop = _JS_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $x, $y, $JS_LEGACY_W, $JS_LEGACY_H, $iMirror = 1)
                If $bCrop = $bLegacy Then
                    $iBest = 1
                    $iBx = $x
                    $iBy = $y
                    $bBm = ($iMirror = 1)
                    ExitLoop 2
                EndIf
            Next
        Next
        If $iBest < 0 Then
            ; Pas de correspondance exacte : meilleur recouvrement d'opacite.
            _JS_ApproxCalibrate($tCanvas, $hLegacy, $aRefs[$r][1], $iBx, $iBy, $bBm)
            _JS_Log("Calage " & $aRefs[$r][0] & " : APPROCHE x=" & $iBx & " y=" & $iBy & " miroir=" & $bBm)
            Local $tCrop = _JS_BitsToStruct(_JS_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $iBx, $iBy, $JS_LEGACY_W, $JS_LEGACY_H, $bBm))
            Local $sDiff = "", $iDiff = 0
            For $k = 0 To $JS_LEGACY_W * $JS_LEGACY_H - 1
                Local $v1 = DllStructGetData($tCrop, 1, $k + 1), $v2 = DllStructGetData($tLeg, 1, $k + 1)
                If $v1 <> $v2 Then
                    $iDiff += 1
                    If $iDiff <= 12 Then $sDiff &= " (" & Mod($k, $JS_LEGACY_W) & "," & Int($k / $JS_LEGACY_W) & ") " & Hex($v1, 8) & "/" & Hex($v2, 8)
                EndIf
            Next
            _JS_Log("   " & $iDiff & " pixels differents (compose/ancien) :" & $sDiff)
        Else
            _JS_Log("Calage " & $aRefs[$r][0] & " : exact x=" & $iBx & " y=" & $iBy & " miroir=" & $bBm)
        EndIf
        $aCal[$aRefs[$r][2]] = $iBx
        $aCal[$aRefs[$r][2] + 1] = $iBy
        $aCal[$aRefs[$r][2] + 2] = $bBm
    Next
    Return $aCal
EndFunc

Func _JS_ApproxCalibrate(ByRef $tCanvas, $hLegacy, $iRow, ByRef $iBx, ByRef $iBy, ByRef $bBm)
    Local $tLeg = _JS_BitsToStruct(_JS_ReadLegacyBits($hLegacy, 0, $iRow * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H))
    ; Opacite de la reference.
    Local $aOpaque[0], $iN = 0
    ReDim $aOpaque[$JS_LEGACY_W * $JS_LEGACY_H]
    For $i = 0 To $JS_LEGACY_W * $JS_LEGACY_H - 1
        Local $v = DllStructGetData($tLeg, 1, $i + 1)
        If BitShift($v, 24) <> 0 Then
            $aOpaque[$iN] = $i
            $iN += 1
        EndIf
    Next
    Local $iBest = -1
    For $iMirror = 0 To 1
        For $y = 40 To $JS_ORIGIN_Y + 10
            For $x = 50 To 130
                Local $iScore = 0
                For $k = 0 To $iN - 1 Step 3
                    Local $lx = Mod($aOpaque[$k], $JS_LEGACY_W), $ly = Int($aOpaque[$k] / $JS_LEGACY_W)
                    Local $cx = ($iMirror = 1) ? ($x + $JS_LEGACY_W - 1 - $lx) : ($x + $lx)
                    If DllStructGetData($tCanvas, 1, ($y + $ly) * $JS_CANVAS + $cx + 1) = DllStructGetData($tLeg, 1, $aOpaque[$k] + 1) Then $iScore += 1
                Next
                If $iScore > $iBest Then
                    $iBest = $iScore
                    $iBx = $x
                    $iBy = $y
                    $bBm = ($iMirror = 1)
                EndIf
            Next
        Next
    Next
EndFunc

; Correspondance de chaque image de l'ancienne feuille avec une colonne d'un
; nouveau clip (egalite exacte de la case 26x37 calee), pour le rapport.
Func _JS_ReportLegacyMapping($hLegacy, $aCal)
    ; Index : silhouette (masque d'opacite) de la case calee -> "CLIP#colonne".
    ; La silhouette tolere les ecarts de teinte d'un niveau entre les PNG de
    ; l'ancienne feuille et les bitmaps du .fla.
    Local $mIndex[]
    For $i = 0 To UBound($g_aJsClips) - 1
        Local $mClip = $g_aJsClips[$i]
        Local $bBack = ($mClip.view = "back")
        Local $iX = $bBack ? $aCal[3] : $aCal[0]
        Local $iY = $bBack ? $aCal[4] : $aCal[1]
        Local $bCalMirror = $bBack ? $aCal[5] : $aCal[2]
        Local $aCols = $mClip.columns
        For $c = 0 To UBound($aCols) - 1
            Local $mCol = $aCols[$c]
            Local $tCanvas = _JS_BitsToStruct($mCol.bits)
            For $iMirror = 0 To 1
                Local $tCrop = _JS_BitsToStruct(_JS_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $iX, $iY, $JS_LEGACY_W, $JS_LEGACY_H, $iMirror = 1))
                Local $sKey = _JS_MaskKey($tCrop, 0, 0)
                Local $sVal = $mClip.const & "#" & $c & ((($iMirror = 1) <> $bCalMirror) ? "(inverse)" : "")
                If MapExists($mIndex, $sKey) Then
                    If StringLen($mIndex[$sKey]) < 60 Then $mIndex[$sKey] &= " " & $sVal
                Else
                    $mIndex[$sKey] = $sVal
                EndIf
            Next
        Next
    Next
    _JS_Log("")
    _JS_Log("Correspondance ancienne feuille -> clips de l'original (silhouette ; [dx,dy] = decalage)")
    For $r = 0 To 39
        Local $sLine = StringFormat("%2d %-18s", $r, $JS_LEGACY_NAMES[$r])
        For $c = 0 To $JS_LEGACY_COUNTS[$r] - 1
            Local $tLeg = _JS_BitsToStruct(_JS_ReadLegacyBits($hLegacy, $c * $JS_LEGACY_W, $r * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H))
            Local $sFound = "?"
            For $iShift = 0 To 8
                Local $dx = Mod($iShift, 3) - 1, $dy = Int($iShift / 3) - 1
                If $iShift = 0 Then
                    $dx = 0
                    $dy = 0
                ElseIf $iShift = 4 Then
                    $dx = -1
                    $dy = -1
                EndIf
                Local $sKey = _JS_MaskKey($tLeg, $dx, $dy)
                If MapExists($mIndex, $sKey) Then
                    $sFound = $mIndex[$sKey] & (($dx = 0 And $dy = 0) ? "" : "[" & $dx & "," & $dy & "]")
                    ExitLoop
                EndIf
            Next
            $sLine &= " | " & $c & "=" & $sFound
        Next
        _JS_Log($sLine)
    Next
EndFunc

; Masque d'opacite d'une case 26x37 (chaine de 0/1), decale de ($dx, $dy).
Func _JS_MaskKey(ByRef $t, $dx, $dy)
    Local $s = ""
    For $y = 0 To $JS_LEGACY_H - 1
        Local $sy = $y - $dy
        For $x = 0 To $JS_LEGACY_W - 1
            Local $sx = $x - $dx
            If $sx < 0 Or $sy < 0 Or $sx >= $JS_LEGACY_W Or $sy >= $JS_LEGACY_H Then
                $s &= "0"
            Else
                $s &= ((DllStructGetData($t, 1, $sy * $JS_LEGACY_W + $sx + 1) = 0) ? "0" : "1")
            EndIf
        Next
    Next
    Return $s
EndFunc

; ---------------------------------------------------------------------------
; Sorties
; ---------------------------------------------------------------------------

Func _JS_WriteOutputs($hLegacy, $aCal)
    ; Les vues de face et de dos sont recalees l'une sur l'autre via la case de
    ; l'ancienne feuille : le repere commun est cette case (x 0..25, y 0..36).
    ; Boite englobante de toutes les colonnes, dans ce repere.
    Local $iMinX = 0, $iMinY = 0, $iMaxX = $JS_LEGACY_W - 1, $iMaxY = $JS_LEGACY_H - 1
    For $i = 0 To UBound($g_aJsClips) - 1
        Local $mClip = $g_aJsClips[$i]
        Local $bBack = ($mClip.view = "back")
        Local $iX = $bBack ? $aCal[3] : $aCal[0]
        Local $iY = $bBack ? $aCal[4] : $aCal[1]
        Local $bMirror = $bBack ? $aCal[5] : $aCal[2]
        Local $aCols = $mClip.columns
        Local $iCx0 = 0, $iCy0 = 0, $iCx1 = $JS_LEGACY_W - 1, $iCy1 = $JS_LEGACY_H - 1
        For $c = 0 To UBound($aCols) - 1
            Local $mCol = $aCols[$c]
            Local $aBox = _JS_OpaqueBox($mCol.bits)
            If Not IsArray($aBox) Then ContinueLoop
            Local $x0 = $aBox[0] - $iX, $x1 = $aBox[2] - $iX
            If $bMirror Then
                Local $t = $x0
                $x0 = $JS_LEGACY_W - 1 - $x1
                $x1 = $JS_LEGACY_W - 1 - $t
            EndIf
            If $x0 < $iCx0 Then $iCx0 = $x0
            If $x1 > $iCx1 Then $iCx1 = $x1
            If $aBox[1] - $iY < $iCy0 Then $iCy0 = $aBox[1] - $iY
            If $aBox[3] - $iY > $iCy1 Then $iCy1 = $aBox[3] - $iY
        Next
        If $iCx0 < 0 Or $iCy0 < 0 Or $iCx1 >= $JS_LEGACY_W Or $iCy1 >= $JS_LEGACY_H Then
            _JS_Log("Debord " & $mClip.const & " : x " & $iCx0 & ".." & $iCx1 & ", y " & $iCy0 & ".." & $iCy1)
        EndIf
        If $iCx0 < $iMinX Then $iMinX = $iCx0
        If $iCx1 > $iMaxX Then $iMaxX = $iCx1
        If $iCy0 < $iMinY Then $iMinY = $iCy0
        If $iCy1 > $iMaxY Then $iMaxY = $iCy1
    Next
    ; Case symetrique autour du centre de l'ancienne case : un miroir de la
    ; nouvelle case reste un miroir de l'ancienne (le jeu retourne James).
    Local $iPadX = -$iMinX
    If $iMaxX - ($JS_LEGACY_W - 1) > $iPadX Then $iPadX = $iMaxX - ($JS_LEGACY_W - 1)
    Local $iCellW = $JS_LEGACY_W + 2 * $iPadX
    Local $iPadTop = -$iMinY
    Local $iCellH = $iMaxY + 1 + $iPadTop
    _JS_Log("")
    _JS_Log("Case : " & $iCellW & "x" & $iCellH & " (ancienne case a x=" & $iPadX & " y=" & $iPadTop & ")")

    Local $iRows = UBound($g_aJsClips) + UBound($JS_GAME_ROWS)
    Local $iMaxCols = 1
    For $i = 0 To UBound($g_aJsClips) - 1
        Local $mC = $g_aJsClips[$i]
        If UBound($mC.columns) > $iMaxCols Then $iMaxCols = UBound($mC.columns)
    Next
    For $g = 0 To UBound($JS_GAME_ROWS) - 1
        If $JS_LEGACY_COUNTS[$JS_GAME_ROWS[$g][0]] > $iMaxCols Then $iMaxCols = $JS_LEGACY_COUNTS[$JS_GAME_ROWS[$g][0]]
    Next

    Local $hSheet = _GDIPlus_BitmapCreateFromScan0($iMaxCols * $iCellW, $iRows * $iCellH)
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hSheet)
    _GDIPlus_GraphicsClear($hG, 0)
    _GDIPlus_GraphicsSetInterpolationMode($hG, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 4)
    _GDIPlus_GraphicsSetCompositingMode($hG, 1) ; copie brute

    Local $sConsts = "", $sClips = "", $sAnchors = "", $iAnchorRows = 0
    For $i = 0 To UBound($g_aJsClips) - 1
        Local $mClip = $g_aJsClips[$i]
        Local $bBack = ($mClip.view = "back")
        Local $iX = $bBack ? $aCal[3] : $aCal[0]
        Local $iY = $bBack ? $aCal[4] : $aCal[1]
        Local $bMirror = $bBack ? $aCal[5] : $aCal[2]
        ; Coin haut-gauche de la nouvelle case dans le canevas.
        Local $iCx = $iX - $iPadX, $iCy = $iY - $iPadTop
        Local $aCols = $mClip.columns
        For $c = 0 To UBound($aCols) - 1
            Local $mCol = $aCols[$c]
            Local $tCanvas = _JS_BitsToStruct($mCol.bits)
            Local $hCell = _JS_BitsToBitmap(_JS_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $iCx, $iCy, $iCellW, $iCellH, $bMirror), $iCellW, $iCellH)
            _GDIPlus_GraphicsDrawImageRectRect($hG, $hCell, 0, 0, $iCellW, $iCellH, $c * $iCellW, $i * $iCellH, $iCellW, $iCellH)
            _GDIPlus_BitmapDispose($hCell)
            $sAnchors &= _JS_AnchorRow($i, $c, $mCol.hat, $mCol.mouth, $iX, $iY, $JS_LEGACY_W, $bMirror)
            $iAnchorRows += 1
        Next
        $sConsts &= "Global Const $JAMES_ANIM_" & $mClip.const & " = " & $i & @CRLF
        $sClips &= _JS_ClipRow($mClip, $i = UBound($g_aJsClips) - 1 And UBound($JS_GAME_ROWS) = 0)
    Next

    ; Rangees propres au jeu.
    For $g = 0 To UBound($JS_GAME_ROWS) - 1
        Local $iRow = UBound($g_aJsClips) + $g
        Local $iLegRow = $JS_GAME_ROWS[$g][0]
        Local $iCount = $JS_LEGACY_COUNTS[$iLegRow]
        For $c = 0 To $iCount - 1
            _GDIPlus_GraphicsDrawImageRectRect($hG, $hLegacy, $c * $JS_LEGACY_W, $iLegRow * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H, _
                    $c * $iCellW + $iPadX, $iRow * $iCellH + $iPadTop, $JS_LEGACY_W, $JS_LEGACY_H)
            ; Ancres empruntees a la pose debout de la meme vue (#1141) : ces poses
            ; d'ancienne feuille ont la tete au meme endroit.
            Local $iRef = _JS_FindClip(StringUpper($JS_GAME_ROWS[$g][2]) & "_STAND")
            Local $mRef = $g_aJsClips[$iRef]
            Local $aRefCols = $mRef.columns
            Local $mRefCol = $aRefCols[0]
            Local $bRefBack = ($mRef.view = "back")
            $sAnchors &= _JS_AnchorRow($iRow, $c, $mRefCol.hat, $mRefCol.mouth, ($bRefBack ? $aCal[3] : $aCal[0]), _
                    ($bRefBack ? $aCal[4] : $aCal[1]), $JS_LEGACY_W, ($bRefBack ? $aCal[5] : $aCal[2]))
            $iAnchorRows += 1
        Next
        $sConsts &= "Global Const $JAMES_ANIM_" & $JS_GAME_ROWS[$g][1] & " = " & $iRow & @CRLF
        ; Rythme historique du jeu : 90 ms par image, en boucle.
        Local $sSteps = ""
        For $c = 0 To $iCount - 1
            $sSteps &= ($c > 0 ? "," : "") & $c & ":90"
        Next
        $sClips &= '        ["' & $JS_GAME_ROWS[$g][1] & '", "' & $JS_GAME_ROWS[$g][2] & '", ' & $iCount & _
                ', $JAMES_CLIP_MODE_LOOP, 0, "' & $sSteps & '"]' & ($g = UBound($JS_GAME_ROWS) - 1 ? "]" : ", _") & @CRLF
    Next
    _GDIPlus_GraphicsDispose($hG)
    ; Second argument : dossier ou deposer chaque rangee agrandie (controle visuel).
    If $CmdLine[0] >= 2 Then _JS_DumpRows($hSheet, $CmdLine[2], $iCellW, $iCellH, $iRows)
    _GDIPlus_ImageSaveToFile($hSheet, $g_sJsRoot & "\assets\images\james\james.png")
    _GDIPlus_BitmapDispose($hSheet)
    _JS_Log("Feuille : " & $iMaxCols * $iCellW & "x" & $iRows * $iCellH & ", " & $iRows & " rangees, " & $iMaxCols & " colonnes max")

    ; Retire la virgule de continuation de la derniere ligne d'ancres.
    $sAnchors = StringRegExpReplace($sAnchors, "\], _\r\n$", "]]" & @CRLF)

    Local $sOut = "#include-once" & @CRLF & @CRLF & _
            "; GENERE par tools\build_james_sheet.au3 depuis le .fla de l'original (issue #1141)." & @CRLF & _
            "; NE PAS EDITER A LA MAIN : relancer l'outil." & @CRLF & _
            ";" & @CRLF & _
            "; Une rangee de assets/images/james/james.png par clip ; les colonnes sont les" & @CRLF & _
            "; images distinctes du clip. Lecture : cf. src\JamesClips.au3." & @CRLF & @CRLF & _
            "; Case d'une image dans la feuille. Le jeu place James par son cadre logique" & @CRLF & _
            "; de " & $JS_LEGACY_W & "x" & $JS_LEGACY_H & " ($JAMES_FRAME_WIDTH/HEIGHT) : tous ses decalages en pixels de" & @CRLF & _
            "; sprite (tete, veste, pilule...) y sont exprimes. La case deborde ce cadre" & @CRLF & _
            "; de $JAMES_CELL_PAD_X a gauche ET a droite (le miroir du jeu reste celui du" & @CRLF & _
            "; cadre) et de $JAMES_CELL_PAD_Y au-dessus." & @CRLF & _
            "Global Const $JAMES_CELL_WIDTH = " & $iCellW & @CRLF & _
            "Global Const $JAMES_CELL_HEIGHT = " & $iCellH & @CRLF & _
            "Global Const $JAMES_CELL_PAD_X = " & $iPadX & @CRLF & _
            "Global Const $JAMES_CELL_PAD_Y = " & $iPadTop & @CRLF & _
            "Global Const $JAMES_SHEET_COLUMNS = " & $iMaxCols & @CRLF & @CRLF & _
            "Global Enum $JAMES_CLIP_MODE_LOOP = 0, $JAMES_CLIP_MODE_ONCE, $JAMES_CLIP_MODE_LOOP_FROM" & @CRLF & @CRLF & _
            $sConsts & @CRLF & _
            "Global Const $JAMES_CLIP_COUNT = " & $iRows & @CRLF & @CRLF & _
            "; [libelle de l'original, vue, nb de colonnes, mode, etape de reprise de boucle," & @CRLF & _
            ";  etapes ""colonne:ms,colonne:ms,...""]" & @CRLF & _
            "Global Const $g_aJamesClipDefs[" & $iRows & "][6] = [ _" & @CRLF & $sClips & @CRLF & _
            "; Ancres par colonne : [rangee, colonne, chapeau ?, chapeau a, b, c, d, tx, ty," & @CRLF & _
            ";  bouche ?, bouche a, tx, ty]. Matrices en pixels du cadre logique, avant le" & @CRLF & _
            ";  miroir de direction : origine du symbole 'hats' / 'james bouche' de l'original." & @CRLF & _
            "Global Const $g_aJamesClipAnchors[" & $iAnchorRows & "][13] = [ _" & @CRLF & $sAnchors & @CRLF & _
            _JS_HatTable() & @CRLF & _JS_MouthTable()
    Local $hFile = FileOpen($g_sJsRoot & "\src\JamesClipsData.au3", 2)
    FileWrite($hFile, $sOut)
    FileClose($hFile)
EndFunc

Func _JS_ClipRow($mClip, $bLast)
    Local $aSteps = $mClip.steps
    Local $sSteps = ""
    Local $iAcc = 0, $iPrevMs = 0
    For $s = 0 To UBound($aSteps) - 1
        ; Durees cumulees arrondies : la somme reste fidele a la timeline a 30 i/s.
        $iAcc += $aSteps[$s][1]
        Local $iMs = Round($iAcc * 1000 / $JS_FPS)
        $sSteps &= ($s > 0 ? "," : "") & $aSteps[$s][0] & ":" & ($iMs - $iPrevMs)
        $iPrevMs = $iMs
    Next
    Local $sMode = "$JAMES_CLIP_MODE_LOOP"
    If $mClip.mode = "once" Then $sMode = "$JAMES_CLIP_MODE_ONCE"
    If $mClip.mode = "loopFrom" Then $sMode = "$JAMES_CLIP_MODE_LOOP_FROM"
    Return '        ["' & $mClip.label & '", "' & $mClip.view & '", ' & UBound($mClip.columns) & ", " & $sMode & ", " & _
            $mClip.loopStep & ', "' & $sSteps & '"]' & ($bLast ? "]" : ", _") & @CRLF
EndFunc

; Ligne d'ancres d'une colonne, matrices ramenees dans le repere de la case
; (et retournees si la vue est stockee en miroir).
Func _JS_AnchorRow($iRow, $iCol, $sHat, $sMouth, $iCx, $iCy, $iCellW, $bMirror)
    Local $s = "        [" & $iRow & ", " & $iCol & ", "
    $s &= _JS_AnchorFields($sHat, $iCx, $iCy, $iCellW, $bMirror, True) & ", "
    $s &= _JS_AnchorFields($sMouth, $iCx, $iCy, $iCellW, $bMirror, False)
    Return $s & "], _" & @CRLF
EndFunc

Func _JS_AnchorFields($sAnchor, $iCx, $iCy, $iCellW, $bMirror, $bFull)
    If $sAnchor = "" Then Return $bFull ? "False, 0, 0, 0, 0, 0, 0" : "False, 0, 0, 0"
    Local $a = StringSplit($sAnchor, ",", 2)
    Local $aM[6]
    For $i = 0 To 5
        $aM[$i] = Number($a[$i])
    Next
    $aM[4] -= $iCx
    $aM[5] -= $iCy
    If $bMirror Then
        Local $aFlip[6] = [-1, 0, 0, 1, $iCellW, 0]
        $aM = Xfl_MatrixMul($aFlip, $aM)
    EndIf
    If $bFull Then
        Return "True, " & _JS_Num($aM[0]) & ", " & _JS_Num($aM[1]) & ", " & _JS_Num($aM[2]) & ", " & _JS_Num($aM[3]) & _
                ", " & _JS_Num($aM[4]) & ", " & _JS_Num($aM[5])
    EndIf
    Return "True, " & _JS_Num($aM[0]) & ", " & _JS_Num($aM[4]) & ", " & _JS_Num($aM[5])
EndFunc

Func _JS_Num($f)
    Local $s = StringFormat("%.3f", $f)
    $s = StringRegExpReplace($s, "\.?0+$", "")
    If $s = "-0" Or $s = "" Then $s = "0"
    Return $s
EndFunc

; Placement de chaque chapeau dans les symboles « hats » (face) / « hats back »
; (dos) : matrice du bitmap dans le symbole. Le jeu compose cette matrice avec
; l'ancre de la colonne.
Func _JS_HatTable()
    Local $s = "; Chapeaux : [cle, a face, tx face, ty face, a dos, tx dos, ty dos] (bitmap dans" & @CRLF & _
            ";  le symbole, a = -1 : retourne). Le PNG du jeu est le bitmap de l'original." & @CRLF & _
            "Global Const $g_aJamesHatPlacements[" & UBound($JS_HAT_KEYS) & "][7] = [ _" & @CRLF
    Local $aSyms[2] = ["hats", "hats back"]
    Local $aParts[UBound($JS_HAT_KEYS)][2]
    For $v = 0 To 1
        Local $mSym = Xfl_GetSymbol($aSyms[$v])
        Local $aLayers = $mSym.layers
        For $l = 0 To UBound($aLayers) - 1
            Local $mLayer = $aLayers[$l]
            Local $aFrames = $mLayer.frames
            For $f = 0 To UBound($aFrames) - 1
                Local $mF = $aFrames[$f]
                Local $aEls = $mF.elements
                If UBound($aEls) < 1 Or $mF.index >= UBound($JS_HAT_KEYS) Then ContinueLoop
                Local $mEl = $aEls[0]
                If $mEl.kind <> "bitmap" Then ContinueLoop
                Local $aM = $mEl.m
                $aParts[$mF.index][$v] = _JS_Num($aM[0]) & ", " & _JS_Num($aM[4]) & ", " & _JS_Num($aM[5])
                _JS_ExportGameBitmap($mEl.lib, "assets\images\chapeaux\chapeau_" & $JS_HAT_KEYS[$mF.index] & ($v = 1 ? "-2" : "") & ".png")
            Next
        Next
    Next
    For $h = 0 To UBound($JS_HAT_KEYS) - 1
        $s &= '        ["' & $JS_HAT_KEYS[$h] & '", ' & $aParts[$h][0] & ", " & $aParts[$h][1] & "]" & _
                ($h = UBound($JS_HAT_KEYS) - 1 ? "]" : ", _") & @CRLF
    Next
    Return $s
EndFunc

; Bouches de l'original (symbole « james bouche ») : image 0 = repos (dessinee
; dans la feuille), images 1..4 = bitmaps james-bouche-1..4 du jeu.
Func _JS_MouthTable()
    Local $s = "; Bouches parlantes : [tx, ty] du bitmap james-bouche-<i+1> dans le symbole." & @CRLF & _
            "Global Const $g_aJamesMouthPlacements[4][2] = [ _" & @CRLF
    Local $mSym = Xfl_GetSymbol("james bouche")
    Local $aLayers = $mSym.layers
    Local $aParts[4]
    For $l = 0 To UBound($aLayers) - 1
        Local $mLayer = $aLayers[$l]
        Local $aFrames = $mLayer.frames
        For $f = 0 To UBound($aFrames) - 1
            Local $mF = $aFrames[$f]
            Local $aEls = $mF.elements
            If UBound($aEls) < 1 Or $mF.index < 1 Or $mF.index > 4 Then ContinueLoop
            Local $mEl = $aEls[0]
            If $mEl.kind <> "bitmap" Then ContinueLoop
            Local $aM = $mEl.m
            $aParts[$mF.index - 1] = _JS_Num($aM[4]) & ", " & _JS_Num($aM[5])
            _JS_ExportGameBitmap($mEl.lib, "assets\images\james\james-bouche-" & $mF.index & ".png")
        Next
    Next
    For $i = 0 To 3
        $s &= "        [" & $aParts[$i] & "]" & ($i = 3 ? "]" : ", _") & @CRLF
    Next
    Return $s
EndFunc

; Ecrit le bitmap de l'original a la place du PNG du jeu (chapeaux, bouches) :
; le placement exporte est celui de ce bitmap, a l'octet pres. Le rapport dit
; ce que l'ancien PNG etait (meme silhouette, miroir, autre).
Func _JS_ExportGameBitmap($sLib, $sGamePath)
    Local $hOrig = Xfl_GetBitmap($sLib)
    If $hOrig = 0 Then
        _JS_Log("Bitmap " & $sLib & " : ABSENT du .fla")
        Return
    EndIf
    Local $sPath = $g_sJsRoot & "\" & $sGamePath
    Local $iW = _GDIPlus_ImageGetWidth($hOrig), $iH = _GDIPlus_ImageGetHeight($hOrig)
    Local $sVerdict = "nouveau"
    Local $hGame = _GDIPlus_BitmapCreateFromFile($sPath)
    If $hGame <> 0 Then
        If _GDIPlus_ImageGetWidth($hGame) <> $iW Or _GDIPlus_ImageGetHeight($hGame) <> $iH Then
            $sVerdict = "remplace (ancien " & _GDIPlus_ImageGetWidth($hGame) & "x" & _GDIPlus_ImageGetHeight($hGame) & ", original " & $iW & "x" & $iH & ")"
        Else
            Local $sO = _JS_AlphaMask(_JS_ReadBits($hOrig, 0, 0, $iW, $iH))
            Local $tO = _JS_BitsToStruct(_JS_ReadBits($hOrig, 0, 0, $iW, $iH))
            Local $sOM = _JS_AlphaMask(_JS_CropBits($tO, $iW, $iH, 0, 0, $iW, $iH, True))
            Local $sG = _JS_AlphaMask(_JS_ReadBits($hGame, 0, 0, $iW, $iH))
            $sVerdict = ($sO == $sG) ? "meme silhouette" : (($sOM == $sG) ? "remplace (ancien en MIROIR)" : "remplace (silhouette differente)")
        EndIf
        _GDIPlus_BitmapDispose($hGame)
    EndIf
    _GDIPlus_ImageSaveToFile($hOrig, $sPath)
    _JS_Log("Bitmap " & $sLib & " -> " & $sGamePath & " : " & $sVerdict)
EndFunc

Func _JS_AlphaMask($bBits)
    Local $t = _JS_BitsToStruct($bBits)
    Local $s = ""
    For $i = 1 To BinaryLen($bBits) / 4
        $s &= (BitAND(DllStructGetData($t, 1, $i), 0xFF000000) = 0) ? "0" : "1"
    Next
    Return $s
EndFunc

; Controle visuel : une image par rangee, agrandie x4, cases cernees de gris.
Func _JS_DumpRows($hSheet, $sDir, $iCellW, $iCellH, $iRows)
    DirCreate($sDir)
    Local $iScale = 4
    Local $iSheetW = _GDIPlus_ImageGetWidth($hSheet)
    If $iSheetW > 8 * $iCellW Then $iSheetW = 8 * $iCellW
    For $r = 0 To $iRows - 1
        Local $hOut = _GDIPlus_BitmapCreateFromScan0($iSheetW * $iScale, $iCellH * $iScale)
        Local $hG = _GDIPlus_ImageGetGraphicsContext($hOut)
        _GDIPlus_GraphicsClear($hG, 0xFFD0F0D0)
        _GDIPlus_GraphicsSetInterpolationMode($hG, 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($hG, 4)
        _GDIPlus_GraphicsDrawImageRectRect($hG, $hSheet, 0, $r * $iCellH, $iSheetW, $iCellH, 0, 0, $iSheetW * $iScale, $iCellH * $iScale)
        Local $hPen = _GDIPlus_PenCreate(0xFF808080)
        For $c = 0 To $iSheetW / $iCellW
            _GDIPlus_GraphicsDrawLine($hG, $c * $iCellW * $iScale, 0, $c * $iCellW * $iScale, $iCellH * $iScale, $hPen)
        Next
        _GDIPlus_PenDispose($hPen)
        _GDIPlus_GraphicsDispose($hG)
        _GDIPlus_ImageSaveToFile($hOut, $sDir & "\row_" & StringFormat("%02d", $r) & ".png")
        _GDIPlus_BitmapDispose($hOut)
    Next
EndFunc

; Boite englobante des pixels opaques de pixels bruts du canevas, ou 0.
Func _JS_OpaqueBox($bBits)
    Local $t = _JS_BitsToStruct($bBits)
    Local $iMinX = $JS_CANVAS, $iMinY = $JS_CANVAS, $iMaxX = -1, $iMaxY = -1
    For $y = 0 To $JS_CANVAS - 1
        Local $iRow = $y * $JS_CANVAS
        For $x = 0 To $JS_CANVAS - 1
            If DllStructGetData($t, 1, $iRow + $x + 1) <> 0 Then
                If $x < $iMinX Then $iMinX = $x
                If $x > $iMaxX Then $iMaxX = $x
                If $y < $iMinY Then $iMinY = $y
                $iMaxY = $y
            EndIf
        Next
    Next
    If $iMaxX < 0 Then Return 0
    Local $aBox[4] = [$iMinX, $iMinY, $iMaxX, $iMaxY]
    Return $aBox
EndFunc

; Pixels d'une case de l'ancienne feuille, pixels transparents remis a zero
; (le PNG garde une couleur sous l'alpha nul, le canevas compose non).
Func _JS_ReadLegacyBits($hLegacy, $iX, $iY, $iW, $iH)
    Local $t = _JS_BitsToStruct(_JS_ReadBits($hLegacy, $iX, $iY, $iW, $iH))
    For $i = 1 To $iW * $iH
        If BitAND(DllStructGetData($t, 1, $i), 0xFF000000) = 0 Then DllStructSetData($t, 1, 0, $i)
    Next
    Local $tB = DllStructCreate("byte[" & $iW * $iH * 4 & "]", DllStructGetPtr($t))
    Return DllStructGetData($tB, 1)
EndFunc

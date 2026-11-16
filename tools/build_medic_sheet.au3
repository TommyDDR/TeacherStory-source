#include <GDIPlus.au3>
#include "lib\XflReader.au3"
#include "lib\SheetBits.au3"

; Generation de la spritesheet de l'infirmiere depuis le .fla de l'original
; (issue #1151).
;
;   "C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe" tools\build_medic_sheet.au3 [chemin\gfx.fla]
;
; Lit le symbole « infirmiere » (lib.Infirmiere, iso/Medic.hx de l'original) :
; chaque libelle de sa timeline est une pose (stand, walk, temp, temp2, case) qui
; pose un clip « _sub ». L'original fait mc.gotoAndStop(libelle) : la timeline du
; parent est figee, celle du clip joue (en boucle, ou jusqu'a son stop()). Chaque
; image de ce clip est composee comme le ferait Flash (lib\XflReader.au3), avec la
; transformation du sprite de Medic.hx (mc.y += 25, mc.scaleX = -1), puis les
; images identiques sont fusionnees : une rangee par pose, une colonne par image
; distincte.
;
; La bouche (clip « infirmiere bouche », 5 images) est animee par le jeu pendant
; que l'infirmiere parle (Medic.update) : chaque colonne d'une pose qui la porte
; est composee une fois par image de bouche, cote a cote. La case du jeu vaut donc
; colonne x 5 + image de bouche pour ces poses.
;
; Produit :
;   assets/images/anim_events/infirmiere/infirmiere.png   la feuille ;
;   src/MedicClipsData.au3                                case, point d'ancrage,
;                                                         poses et leurs etapes.
;
; Le .fla (docs\client) n'est pas versionne : l'outil ne tourne que sur un poste
; qui l'a. Le jeu ne lit que les fichiers produits.

Global Const $MS_FPS = 30
Global Const $MS_CANVAS = 160
Global Const $MS_ORIGIN_X = 80
Global Const $MS_ORIGIN_Y = 100
; iso/Medic.hx : mc.y += 25 ; mc.scaleX = -1.
Global Const $MS_MC_Y = 25
Global Const $MS_MOUTH_FRAMES = 5

Global $g_sMsRoot = @ScriptDir & "\.."
Global $g_sMsSymbol = "infirmi" & ChrW(0xE8) & "re"
Global $g_sMsMouthSymbol = "infirmi" & ChrW(0xE8) & "re bouche"

; Poses composees : un Map par pose (.label, .const, .mouth, .mode, .columns
; (tableau de variantes : tableau de $MS_MOUTH_FRAMES bits, ou d'un seul),
; .steps (tableau [n][2] colonne, nb d'images)).
Global $g_aMsClips[0]

_MS_Main()

Func _MS_Main()
    Local $sFla = $g_sMsRoot & "\docs\client\fla\gfx.fla"
    If $CmdLine[0] >= 1 Then $sFla = $CmdLine[1]
    If Not FileExists($sFla) Then _MS_Fail("Fichier introuvable : " & $sFla)

    _GDIPlus_Startup()
    If Not Xfl_Open($sFla, @TempDir & "\teacherstory_medic_xfl") Then _MS_Fail("Lecture du .fla impossible")
    $g_mXflAnchorLibraries[$g_sMsMouthSymbol] = "mouth"

    Local $mSym = Xfl_GetSymbol($g_sMsSymbol)
    If @error Then _MS_Fail("Symbole absent : " & $g_sMsSymbol)
    Local $mLabels = $mSym.labels
    Local $aLabels[0][2]
    For $sLabel In MapKeys($mLabels)
        ReDim $aLabels[UBound($aLabels) + 1][2]
        $aLabels[UBound($aLabels) - 1][0] = $mLabels[$sLabel]
        $aLabels[UBound($aLabels) - 1][1] = $sLabel
    Next
    _MS_SortByFrame($aLabels)

    ; Repere du sprite de l'Iso : origine du canevas = (sprite.x, sprite.y).
    Local $aMc[6] = [-1, 0, 0, 1, 0, $MS_MC_Y]
    Local $aM = Xfl_MatrixMul(Xfl_MatrixTranslate($MS_ORIGIN_X, $MS_ORIGIN_Y), $aMc)
    For $i = 0 To UBound($aLabels) - 1
        _MS_ComposeClip($mSym, $aLabels[$i][1], $aLabels[$i][0], $aM)
    Next

    _MS_WriteOutputs()
    Xfl_Close()
    _GDIPlus_Shutdown()
EndFunc

Func _MS_Fail($sMsg)
    ConsoleWrite("ERREUR : " & $sMsg & @CRLF)
    Exit 1
EndFunc

Func _MS_SortByFrame(ByRef $a)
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

; Clip pose a l'image $iAt du symbole (calque normal, premier element symbole).
Func _MS_FindClipInstance($mSym, $iAt)
    Local $aLayers = $mSym.layers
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

; Une pose : le parent fige sur son libelle, le clip joue de 0 a son premier
; stop() (lecture unique) ou sur toute sa timeline (boucle).
Func _MS_ComposeClip($mSym, $sLabel, $iAt, $aM)
    Local $mInst = _MS_FindClipInstance($mSym, $iAt)
    If Not IsMap($mInst) Then _MS_Fail("Pose " & $sLabel & " : aucune instance")
    Local $mChild = Xfl_GetSymbol($mInst.lib)
    Local $iLength = $mChild.length
    If $iLength < 1 Then $iLength = 1
    Local $sMode = "loop", $iEnd = $iLength - 1
    Local $mScripts = $mChild.scripts
    For $sKey In MapKeys($mScripts)
        If StringRegExp($mScripts[$sKey], "\bstop\s*\(") And ($sMode = "loop" Or Int($sKey) < $iEnd) Then
            $sMode = "once"
            $iEnd = Int($sKey)
        EndIf
    Next

    Local $hCanvas = _GDIPlus_BitmapCreateFromScan0($MS_CANVAS, $MS_CANVAS)
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hCanvas)
    _GDIPlus_GraphicsSetInterpolationMode($hG, 5)   ; plus proche voisin
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 4)     ; centres de pixel en .5
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)       ; aplats sans anticrenelage

    ; La pose porte-t-elle la bouche ? (ancre relevee sur l'une de ses images)
    Local $bMouth = False
    For $t = 0 To $iEnd
        _GDIPlus_GraphicsClear($hG, 0)
        Xfl_ResetAnchors()
        $g_mXflRestFrames[$g_sMsMouthSymbol] = 0
        Xfl_RenderSymbol($hG, $g_sMsSymbol, $iAt, $aM, 0, $t)
        If IsArray(Xfl_FindAnchor("mouth")) Then
            $bMouth = True
            ExitLoop
        EndIf
    Next
    Local $iVariants = $bMouth ? $MS_MOUTH_FRAMES : 1

    Local $aColumns[0]
    Local $aKeys[0]
    Local $aSteps[0][2]
    For $t = 0 To $iEnd
        Local $aBits[$iVariants]
        Local $sKey = ""
        For $m = 0 To $iVariants - 1
            _GDIPlus_GraphicsClear($hG, 0)
            Xfl_ResetAnchors()
            $g_mXflRestFrames[$g_sMsMouthSymbol] = $m
            Xfl_RenderSymbol($hG, $g_sMsSymbol, $iAt, $aM, 0, $t)
            $aBits[$m] = Sheet_ReadBits($hCanvas, 0, 0, $MS_CANVAS, $MS_CANVAS)
            $sKey &= $aBits[$m]
        Next
        Local $iCol = -1
        For $c = 0 To UBound($aKeys) - 1
            If $aKeys[$c] = $sKey Then
                $iCol = $c
                ExitLoop
            EndIf
        Next
        If $iCol < 0 Then
            ReDim $aColumns[UBound($aColumns) + 1]
            ReDim $aKeys[UBound($aKeys) + 1]
            $iCol = UBound($aColumns) - 1
            $aColumns[$iCol] = $aBits
            $aKeys[$iCol] = $sKey
        EndIf
        Local $n = UBound($aSteps)
        If $n > 0 And $aSteps[$n - 1][0] = $iCol Then
            $aSteps[$n - 1][1] += 1
        Else
            ReDim $aSteps[$n + 1][2]
            $aSteps[$n][0] = $iCol
            $aSteps[$n][1] = 1
        EndIf
    Next
    _GDIPlus_GraphicsDispose($hG)
    _GDIPlus_BitmapDispose($hCanvas)

    Local $mClip[]
    $mClip.label = $sLabel
    $mClip.const = StringUpper(StringRegExpReplace($sLabel, "([a-z])([A-Z])", "$1_$2"))
    $mClip.mouth = $bMouth
    $mClip.mode = $sMode
    $mClip.columns = $aColumns
    $mClip.steps = $aSteps
    ReDim $g_aMsClips[UBound($g_aMsClips) + 1]
    $g_aMsClips[UBound($g_aMsClips) - 1] = $mClip
    ConsoleWrite($mClip.const & " (" & $mInst.lib & ") : " & ($iEnd + 1) & " images, " & UBound($aColumns) & " colonnes, " & _
            $sMode & ($bMouth ? ", bouche" : "") & @CRLF)
EndFunc

Func _MS_WriteOutputs()
    ; Boite englobante de toutes les images, dans le repere du canevas.
    Local $iMinX = $MS_CANVAS, $iMinY = $MS_CANVAS, $iMaxX = -1, $iMaxY = -1
    For $i = 0 To UBound($g_aMsClips) - 1
        Local $mClip = $g_aMsClips[$i]
        Local $aCols = $mClip.columns
        For $c = 0 To UBound($aCols) - 1
            Local $aBits = $aCols[$c]
            For $m = 0 To UBound($aBits) - 1
                Local $aBox = Sheet_OpaqueBox($aBits[$m], $MS_CANVAS, $MS_CANVAS)
                If Not IsArray($aBox) Then ContinueLoop
                If $aBox[0] < $iMinX Then $iMinX = $aBox[0]
                If $aBox[1] < $iMinY Then $iMinY = $aBox[1]
                If $aBox[2] > $iMaxX Then $iMaxX = $aBox[2]
                If $aBox[3] > $iMaxY Then $iMaxY = $aBox[3]
            Next
        Next
    Next
    If $iMaxX < 0 Then _MS_Fail("Aucun pixel compose")
    If $iMinX = 0 Or $iMinY = 0 Or $iMaxX = $MS_CANVAS - 1 Or $iMaxY = $MS_CANVAS - 1 Then _MS_Fail("Canevas trop petit")
    Local $iCellW = $iMaxX - $iMinX + 1
    Local $iCellH = $iMaxY - $iMinY + 1

    Local $iMaxCells = 1
    For $i = 0 To UBound($g_aMsClips) - 1
        Local $mC = $g_aMsClips[$i]
        Local $iCells = UBound($mC.columns) * ($mC.mouth ? $MS_MOUTH_FRAMES : 1)
        If $iCells > $iMaxCells Then $iMaxCells = $iCells
    Next

    Local $hSheet = _GDIPlus_BitmapCreateFromScan0($iMaxCells * $iCellW, UBound($g_aMsClips) * $iCellH)
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hSheet)
    _GDIPlus_GraphicsClear($hG, 0)
    _GDIPlus_GraphicsSetInterpolationMode($hG, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 4)
    _GDIPlus_GraphicsSetCompositingMode($hG, 1) ; copie brute

    Local $sConsts = "", $sClips = ""
    For $i = 0 To UBound($g_aMsClips) - 1
        Local $mClip = $g_aMsClips[$i]
        Local $aCols = $mClip.columns
        Local $iCell = 0
        For $c = 0 To UBound($aCols) - 1
            Local $aBits = $aCols[$c]
            For $m = 0 To UBound($aBits) - 1
                Local $tCanvas = Sheet_BitsToStruct($aBits[$m])
                Local $hCell = Sheet_BitsToBitmap(Sheet_CropBits($tCanvas, $MS_CANVAS, $MS_CANVAS, $iMinX, $iMinY, $iCellW, $iCellH), $iCellW, $iCellH)
                _GDIPlus_GraphicsDrawImageRectRect($hG, $hCell, 0, 0, $iCellW, $iCellH, $iCell * $iCellW, $i * $iCellH, $iCellW, $iCellH)
                _GDIPlus_BitmapDispose($hCell)
                $iCell += 1
            Next
        Next
        $sConsts &= "Global Const $MEDIC_ANIM_" & $mClip.const & " = " & $i & @CRLF
        $sClips &= _MS_ClipRow($mClip, $i = UBound($g_aMsClips) - 1)
    Next
    _GDIPlus_GraphicsDispose($hG)
    DirCreate($g_sMsRoot & "\assets\images\anim_events\infirmiere")
    _GDIPlus_ImageSaveToFile($hSheet, $g_sMsRoot & "\assets\images\anim_events\infirmiere\infirmiere.png")
    _GDIPlus_BitmapDispose($hSheet)
    ConsoleWrite("Feuille : " & $iMaxCells * $iCellW & "x" & UBound($g_aMsClips) * $iCellH & ", case " & $iCellW & "x" & $iCellH & @CRLF)

    Local $iClips = UBound($g_aMsClips)
    Local $sOut = "#include-once" & @CRLF & @CRLF & _
            "; GENERE par tools\build_medic_sheet.au3 depuis le .fla de l'original (issue #1151)." & @CRLF & _
            "; NE PAS EDITER A LA MAIN : relancer l'outil." & @CRLF & _
            ";" & @CRLF & _
            "; Une rangee de assets/images/anim_events/infirmiere/infirmiere.png par pose" & @CRLF & _
            "; (libelle de lib.Infirmiere) ; une case par image distincte du clip de la pose," & @CRLF & _
            "; et, pour une pose qui porte la bouche, " & $MS_MOUTH_FRAMES & " cases par image (une par image" & @CRLF & _
            "; de bouche) : case = colonne x $MEDIC_MOUTH_FRAME_COUNT + image de bouche." & @CRLF & _
            "; Lecture : cf. src\HomeMedic.au3." & @CRLF & @CRLF & _
            "Global Const $MEDIC_CELL_WIDTH = " & $iCellW & @CRLF & _
            "Global Const $MEDIC_CELL_HEIGHT = " & $iCellH & @CRLF & _
            "; Position, dans la case, du point de l'Iso de l'original (sprite.x, sprite.y)." & @CRLF & _
            "Global Const $MEDIC_CELL_ORIGIN_X = " & ($MS_ORIGIN_X - $iMinX) & @CRLF & _
            "Global Const $MEDIC_CELL_ORIGIN_Y = " & ($MS_ORIGIN_Y - $iMinY) & @CRLF & _
            "Global Const $MEDIC_MOUTH_FRAME_COUNT = " & $MS_MOUTH_FRAMES & @CRLF & @CRLF & _
            "Global Enum $MEDIC_CLIP_MODE_LOOP = 0, $MEDIC_CLIP_MODE_ONCE" & @CRLF & @CRLF & _
            $sConsts & @CRLF & _
            "Global Const $MEDIC_CLIP_COUNT = " & $iClips & @CRLF & @CRLF & _
            "; [libelle de l'original, nb de colonnes, mode, bouche (1 = " & $MS_MOUTH_FRAMES & " cases par colonne)," & @CRLF & _
            ";  etapes ""colonne:ms,colonne:ms,...""]" & @CRLF & _
            "Global Const $g_aMedicClipDefs[" & $iClips & "][5] = [ _" & @CRLF & $sClips
    Local $hFile = FileOpen($g_sMsRoot & "\src\MedicClipsData.au3", 2)
    FileWrite($hFile, $sOut)
    FileClose($hFile)
EndFunc

Func _MS_ClipRow($mClip, $bLast)
    Local $aSteps = $mClip.steps
    Local $sSteps = ""
    Local $iAcc = 0, $iPrevMs = 0
    For $s = 0 To UBound($aSteps) - 1
        ; Durees cumulees arrondies : la somme reste fidele a la timeline a 30 i/s.
        $iAcc += $aSteps[$s][1]
        Local $iMs = Round($iAcc * 1000 / $MS_FPS)
        $sSteps &= ($s > 0 ? "," : "") & $aSteps[$s][0] & ":" & ($iMs - $iPrevMs)
        $iPrevMs = $iMs
    Next
    Local $sMode = ($mClip.mode = "once") ? "$MEDIC_CLIP_MODE_ONCE" : "$MEDIC_CLIP_MODE_LOOP"
    Return '        ["' & $mClip.label & '", ' & UBound($mClip.columns) & ", " & $sMode & ", " & ($mClip.mouth ? 1 : 0) & _
            ', "' & $sSteps & '"]' & ($bLast ? "]" : ", _") & @CRLF
EndFunc

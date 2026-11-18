#include <GDIPlus.au3>
#include "lib\XflReader.au3"
#include "lib\SheetBits.au3"

; Generation des animations de decor depuis le .fla de l'original (issue #1177).
;
;   "C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe" tools\build_decor_anims.au3 [chemin\gfx.fla]
;
; Quatre clips du decor de l'original, composes image par image comme le ferait
; Flash (lib\XflReader.au3), puis les images identiques fusionnees :
;   - l'aquarium de la salle de maths (lib.Aquarium = « aquarium bac clip ») :
;     poisson rouge qui nage et saute, plantes ; le clip imbrique joue sa propre
;     timeline (97 images) en boucle ;
;   - l'horloge sous la salle des profs (« horloge anim » dans lib.Earth, avec la
;     teinte de son instance) : la trotteuse fait un tour en 60 images. Le cadre
;     est decoupe dans le rendu de lib.Earth, qui la masque en partie ;
;   - la lumiere d'une fenetre de classe (lib.Sun = « soleil ») : faisceau large,
;     puis 3 images de faisceau etroit et plus rien (stop()) quand on la ferme ;
;   - le globe de la salle 1 (« globe », _sub de lib.TableGlobe) : 47 images
;     jouees une fois au clic (issue #1258), globe.png qui tremble et le clip
;     « globe turn » par-dessus, efface en fondu.
;
; Produit, pour chaque clip, une feuille (une case par image distincte, de gauche a
; droite) et une ligne de src/DecorAnimsData.au3 : taille de case, position de
; l'origine du symbole dans la case, etapes « colonne:ms » a 30 images/s.
;
; Le .fla (docs\client) n'est pas versionne : l'outil ne tourne que sur un poste
; qui l'a. Le jeu ne lit que les fichiers produits.

Global Const $DA_FPS = 30
Global Const $DA_CANVAS = 400
Global Const $DA_ORIGIN = 200

Global $g_sDaRoot = @ScriptDir & "\.."

; [constante, symbole rendu, mode (« time » : image 0 du symbole, clips imbriques
;  a l'horloge t ; « frame » : image t du symbole), nb d'images, boucle (1/0),
;  decoupe x, y, l, h dans le repere du symbole (l = 0 : boite des pixels opaques),
;  feuille produite]
Global $g_aDaClips[4][10] = [ _
        ["AQUARIUM", "aquarium bac clip", "time", 97, 1, 0, 0, 0, 0, "assets\images\classroom\aquarium_anim.png"], _
        ["CLOCK", "salle prof earth", "time", 60, 1, 59, 88, 27, 37, "assets\images\teachers_room\horloge_anim.png"], _
        ["WINDOW_SUN", "soleil", "frame", 5, 0, 0, 0, 0, 0, "assets\images\classroom\soleil_anim.png"], _
        ["GLOBE", "globe", "frame", 47, 0, 0, 0, 0, 0, "assets\images\classroom\globe_anim.png"]]

_DA_Main()

Func _DA_Main()
    Local $sFla = $g_sDaRoot & "\docs\client\fla\gfx.fla"
    If $CmdLine[0] >= 1 Then $sFla = $CmdLine[1]
    If Not FileExists($sFla) Then _DA_Fail("Fichier introuvable : " & $sFla)

    _GDIPlus_Startup()
    If Not Xfl_Open($sFla, @TempDir & "\teacherstory_decor_xfl") Then _DA_Fail("Lecture du .fla impossible")

    Local $sRows = "", $sConsts = ""
    Local $iCount = UBound($g_aDaClips)
    For $i = 0 To $iCount - 1
        $sConsts &= "Global Const $DECOR_ANIM_" & $g_aDaClips[$i][0] & " = " & $i & @CRLF
        $sRows &= _DA_BuildClip($i, $i = $iCount - 1)
    Next

    Local $sOut = "#include-once" & @CRLF & @CRLF & _
            "; GENERE par tools\build_decor_anims.au3 depuis le .fla de l'original (issue #1177)." & @CRLF & _
            "; NE PAS EDITER A LA MAIN : relancer l'outil." & @CRLF & _
            ";" & @CRLF & _
            "; Une feuille par clip de decor, une case par image distincte (de gauche a" & @CRLF & _
            "; droite). Lecture : cf. src\DecorAnims.au3." & @CRLF & @CRLF & _
            $sConsts & "Global Const $DECOR_ANIM_COUNT = " & $iCount & @CRLF & @CRLF & _
            "Global Enum $DECOR_ANIM_SHEET = 0, $DECOR_ANIM_CELL_W, $DECOR_ANIM_CELL_H, $DECOR_ANIM_ORIGIN_X, _" & @CRLF & _
            "        $DECOR_ANIM_ORIGIN_Y, $DECOR_ANIM_COLUMNS, $DECOR_ANIM_LOOP, $DECOR_ANIM_STEPS, $DECOR_ANIM_DEF_COLS" & @CRLF & @CRLF & _
            "; [feuille, case l x h, origine du symbole dans la case (x, y), nb de colonnes," & @CRLF & _
            ";  boucle (1) ou lecture unique (0), etapes ""colonne:ms,colonne:ms,...""]" & @CRLF & _
            "Global Const $g_aDecorAnimDefs[" & $iCount & "][$DECOR_ANIM_DEF_COLS] = [ _" & @CRLF & $sRows
    Local $hFile = FileOpen($g_sDaRoot & "\src\DecorAnimsData.au3", 2)
    FileWrite($hFile, $sOut)
    FileClose($hFile)

    Xfl_Close()
    _GDIPlus_Shutdown()
EndFunc

Func _DA_Fail($sMsg)
    ConsoleWrite("ERREUR : " & $sMsg & @CRLF)
    Exit 1
EndFunc

; Compose les images d'un clip, fusionne les identiques, ecrit sa feuille et rend
; sa ligne de donnees.
Func _DA_BuildClip($iClip, $bLast)
    Local $sSymbol = $g_aDaClips[$iClip][1]
    Local $bTime = ($g_aDaClips[$iClip][2] = "time")
    Local $iFrames = $g_aDaClips[$iClip][3]

    Local $hCanvas = _GDIPlus_BitmapCreateFromScan0($DA_CANVAS, $DA_CANVAS)
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hCanvas)
    _GDIPlus_GraphicsSetInterpolationMode($hG, 5)   ; plus proche voisin
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 4)     ; centres de pixel en .5
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)       ; aplats sans anticrenelage
    Local $aM = Xfl_MatrixTranslate($DA_ORIGIN, $DA_ORIGIN)

    Local $aColumns[0]
    Local $aSteps[0][2]
    For $t = 0 To $iFrames - 1
        _GDIPlus_GraphicsClear($hG, 0)
        If $bTime Then
            Xfl_RenderSymbol($hG, $sSymbol, 0, $aM, 0, $t)
        Else
            Xfl_RenderSymbol($hG, $sSymbol, $t, $aM, 0, $t)
        EndIf
        If @error Then _DA_Fail("Symbole absent : " & $sSymbol)
        Local $bBits = Sheet_ReadBits($hCanvas, 0, 0, $DA_CANVAS, $DA_CANVAS)
        Local $iCol = -1
        For $c = 0 To UBound($aColumns) - 1
            If $aColumns[$c] = $bBits Then
                $iCol = $c
                ExitLoop
            EndIf
        Next
        If $iCol < 0 Then
            ReDim $aColumns[UBound($aColumns) + 1]
            $iCol = UBound($aColumns) - 1
            $aColumns[$iCol] = $bBits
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

    ; Decoupe : imposee, ou boite englobante de toutes les images.
    Local $iCropX, $iCropY, $iCellW, $iCellH
    If $g_aDaClips[$iClip][7] > 0 Then
        $iCropX = $DA_ORIGIN + $g_aDaClips[$iClip][5]
        $iCropY = $DA_ORIGIN + $g_aDaClips[$iClip][6]
        $iCellW = $g_aDaClips[$iClip][7]
        $iCellH = $g_aDaClips[$iClip][8]
    Else
        Local $iMinX = $DA_CANVAS, $iMinY = $DA_CANVAS, $iMaxX = -1, $iMaxY = -1
        For $c = 0 To UBound($aColumns) - 1
            Local $aBox = Sheet_OpaqueBox($aColumns[$c], $DA_CANVAS, $DA_CANVAS)
            If Not IsArray($aBox) Then ContinueLoop
            If $aBox[0] < $iMinX Then $iMinX = $aBox[0]
            If $aBox[1] < $iMinY Then $iMinY = $aBox[1]
            If $aBox[2] > $iMaxX Then $iMaxX = $aBox[2]
            If $aBox[3] > $iMaxY Then $iMaxY = $aBox[3]
        Next
        If $iMaxX < 0 Then _DA_Fail($sSymbol & " : aucun pixel compose")
        If $iMinX = 0 Or $iMinY = 0 Or $iMaxX = $DA_CANVAS - 1 Or $iMaxY = $DA_CANVAS - 1 Then _DA_Fail("Canevas trop petit")
        $iCropX = $iMinX
        $iCropY = $iMinY
        $iCellW = $iMaxX - $iMinX + 1
        $iCellH = $iMaxY - $iMinY + 1
    EndIf

    Local $iCols = UBound($aColumns)
    Local $hSheet = _GDIPlus_BitmapCreateFromScan0($iCols * $iCellW, $iCellH)
    Local $hSG = _GDIPlus_ImageGetGraphicsContext($hSheet)
    _GDIPlus_GraphicsClear($hSG, 0)
    _GDIPlus_GraphicsSetInterpolationMode($hSG, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hSG, 4)
    _GDIPlus_GraphicsSetCompositingMode($hSG, 1) ; copie brute
    For $c = 0 To $iCols - 1
        Local $tCanvas = Sheet_BitsToStruct($aColumns[$c])
        Local $hCell = Sheet_BitsToBitmap(Sheet_CropBits($tCanvas, $DA_CANVAS, $DA_CANVAS, $iCropX, $iCropY, $iCellW, $iCellH), $iCellW, $iCellH)
        _GDIPlus_GraphicsDrawImageRectRect($hSG, $hCell, 0, 0, $iCellW, $iCellH, $c * $iCellW, 0, $iCellW, $iCellH)
        _GDIPlus_BitmapDispose($hCell)
    Next
    _GDIPlus_GraphicsDispose($hSG)
    Local $sSheet = $g_aDaClips[$iClip][9]
    _GDIPlus_ImageSaveToFile($hSheet, $g_sDaRoot & "\" & $sSheet)
    _GDIPlus_BitmapDispose($hSheet)

    Local $sSteps = ""
    Local $iAcc = 0, $iPrevMs = 0
    For $s = 0 To UBound($aSteps) - 1
        ; Durees cumulees arrondies : la somme reste fidele a la timeline a 30 i/s.
        $iAcc += $aSteps[$s][1]
        Local $iMs = Round($iAcc * 1000 / $DA_FPS)
        $sSteps &= ($s > 0 ? "," : "") & $aSteps[$s][0] & ":" & ($iMs - $iPrevMs)
        $iPrevMs = $iMs
    Next
    ConsoleWrite($g_aDaClips[$iClip][0] & " (" & $sSymbol & ") : " & $iFrames & " images, " & $iCols & " colonnes, case " & _
            $iCellW & "x" & $iCellH & @CRLF)
    Return '        ["' & StringReplace($sSheet, "\", "/") & '", ' & $iCellW & ", " & $iCellH & ", " & ($DA_ORIGIN - $iCropX) & ", " & _
            ($DA_ORIGIN - $iCropY) & ", " & $iCols & ", " & $g_aDaClips[$iClip][4] & ', "' & $sSteps & '"]' & ($bLast ? "]" : ", _") & @CRLF
EndFunc

#include <GDIPlus.au3>
#include <File.au3>
#include "lib\XflReader.au3"
#include "lib\SheetBits.au3"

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
;   assets/images/james/james.png    la feuille tete nue (rangees de l'original,
;                                    puis les rangees propres au jeu reprises de
;                                    l'ancienne feuille tools\james_sheet\james_legacy.png) ;
;   assets/images/james/james_<cle>.png
;                                    la meme feuille coiffee de chaque chapeau de
;                                    l'original (issue #1099) : calque « _hat » sur
;                                    l'image du chapeau, avec sa rotation et sa
;                                    place dans l'ordre des calques, et masque
;                                    « _mask » actif (il decoupe les cheveux qui
;                                    depasseraient). Tete nue, l'original neutralise
;                                    ce masque : james.png n'en a pas.
;                                    Sous les clips, chaque feuille range les
;                                    cases parlantes : chaque pose qui porte la
;                                    bouche de l'original, recomposee avec ses 4
;                                    bouches parlantes (a leur place dans l'ordre
;                                    des calques : sous le chapeau, la main...) ;
;   assets/images/james/james_fatigue.png, james_<cle>_fatigue.png
;                                    James fatigue (issue #1153), tete nue puis
;                                    coiffe : les memes feuilles, calque « _vrac »
;                                    (cheveux en bataille) montre. Il est sous le
;                                    masque : coiffe, le chapeau le decoupe ;
;   assets/images/james/james_case.png
;                                    la mallette en main (issue #1199), a poser
;                                    par-dessus la feuille portee : meme
;                                    disposition, seuls le calque « _case » et
;                                    les calques poses au-dessus de lui (la main
;                                    qui la tient), chapeau et cheveux exclus ;
;   src/JamesClipsData.au3          constantes $JAMES_ANIM_*, sequences (colonne,
;                                    duree en ms), mode de lecture, case parlante
;                                    de chaque colonne ;
;   tools/james_sheet/report.txt     calage sur l'ancienne feuille et correspondance
;                                    ancienne rangee -> nouveau clip.
;
; Toutes les feuilles partagent la meme case : elle contient James coiffe de
; n'importe quel chapeau. Compter une douzaine de minutes.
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
; i+1) -> cle du jeu (colonne `chapeau` de la table valeurs, feuille
; assets/images/james/james_<cle>.png).
Global Const $JS_HAT_KEYS[11] = ["cowboy", "tricorne", "templier", "centurion", "egyptien", "peruvien", _
        "trex", "tizoc", "noel", "renne", "bonhomme_neige"]
; Symboles dont l'image suit le chapeau porte : _hat.gotoAndStop(hat) et
; _mask.gotoAndStop(hat) de l'original (iso/Teacher.hx, updateMC).
Global Const $JS_HAT_DRIVEN_SYMBOLS[5] = ["hats", "hats back", "mask", "mask back", "mask bed chapeau"]
; Bouches parlantes du symbole « james bouche » (images 1..4 ; l'image 0, bouche
; fermee, est celle des poses).
Global Const $JS_TALK_MOUTHS = 4

Global $g_sJsRoot = @ScriptDir & "\.."
Global $g_sJsReport = ""

; Clips composes : un Map par clip (.view, .label, .const, .symbol, .m (matrice
; du clip dans le canevas), .shown (instance cachee par defaut montree dans ce
; clip, "" sinon), .columns (tableau de Maps .bits, .frame (1re image de la
; colonne), .hat / .hatLib, .mask / .maskLib, .vrac / .vracLib (ancres et
; symboles), .mouth), .steps (tableau [n][2] colonne, nb d'images), .mode,
; .loopFrame, .length).
Global $g_aJsClips[0]
; Bitmap de chaque chapeau dans « hats » (face, [h][0]) et « hats back » (dos,
; [h][1]) : Map .m (matrice dans le symbole), .w, .h.
Global $g_aJsHatParts[UBound($JS_HAT_KEYS)][2]
; Symboles des cheveux en bataille de James fatigue (calque « _vrac », issue
; #1153) : face, dos.
Global Const $JS_VRAC_SYMBOLS[2] = ["james vrac", "james vrac dos"]
; Bitmap de chaque symbole de cheveux (nom -> Map .m, .w, .h, comme un chapeau).
Global $g_mJsVracParts[]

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
    ; Ecran de l'ordinateur du clip « ordi » (symbole « screen ») : cale sur le
    ; moniteur du jeu, 1 px plus a gauche et 2 px plus bas (issue #1177). La vue de
    ; dos est retournee a la decoupe : +1 sur le canevas = -1 dans la feuille.
    Local $aScreenOffset[2] = [1, 2]
    $g_mXflLibraryOffsets["screen"] = $aScreenOffset
    $g_mXflAnchorInstances["_hat"] = "hat"
    $g_mXflAnchorInstances["_mask"] = "mask"
    $g_mXflAnchorInstances["_vrac"] = "vrac"
    $g_mXflAnchorLibraries["james bouche"] = "mouth"
    _JS_LoadHats()
    _JS_LoadVrac()

    ; Placement de chaque vue dans le symbole « James » (lib.James) : image 1 =
    ; face, image 2 = dos (miroir). Le jeu, comme l'original, retourne ensuite
    ; le sprite entier selon la direction.
    Local $mJames = Xfl_GetSymbol("James")
    Local $aJLayers = $mJames.layers
    Local $mJLayer = $aJLayers[0]
    Local $aJFrames = $mJLayer.frames
    Local $aViews[2][2] = [["front", 0], ["back", 1]]
    Local $sFrontSymbol = "", $aFrontM = 0
    For $v = 0 To 1
        Local $mJF = $aJFrames[$aViews[$v][1]]
        Local $aJEls = $mJF.elements
        Local $mJEl = $aJEls[0]
        Local $aViewM = Xfl_MatrixMul(Xfl_MatrixTranslate($JS_ORIGIN_X, $JS_ORIGIN_Y), $mJEl.m)
        If $v = 0 Then
            $sFrontSymbol = $mJEl.lib
            $aFrontM = $aViewM
        EndIf
        _JS_ComposeView($aViews[$v][0], $mJEl.lib, $aViewM)
    Next
    ; Variante propre au jeu (issue #1151) : James alite AVEC son thermometre.
    ; L'original l'affiche a l'arrivee a la maison en arret maladie et le retire
    ; quand l'infirmiere prend sa temperature (Teacher.setThermometer, Manager.hx
    ; l. 1295). Composee apres les deux vues : les rangees de l'original gardent
    ; leurs indices.
    _JS_ComposeLabelAs("front", $sFrontSymbol, $aFrontM, "malade", "maladeThermo", "_thermo")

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

; Compose une seconde fois le clip du libelle $sLabel d'une vue, sous le libelle
; $sAs (constante et nom de rangee) : une variante ou l'instance $sShown, cachee
; par defaut, est montree.
Func _JS_ComposeLabelAs($sView, $sViewSymbol, $aViewM, $sLabel, $sAs, $sShown)
    If EnvGet("JS_ONLY") <> "" And Not StringInStr("," & EnvGet("JS_ONLY") & ",", "," & StringUpper($sView) & "_" & _JS_LabelToConst($sAs) & ",") Then Return
    Local $mView = Xfl_GetSymbol($sViewSymbol)
    Local $mLabels = $mView.labels
    If Not MapExists($mLabels, $sLabel) Then
        _JS_Log("  ! " & $sView & "/" & $sLabel & " : libelle absent (variante " & $sAs & ")")
        Return
    EndIf
    Local $mInst = _JS_FindClipInstance($mView, $mLabels[$sLabel])
    If Not IsMap($mInst) Then
        _JS_Log("  ! " & $sView & "/" & $sLabel & " : aucune instance (variante " & $sAs & ")")
        Return
    EndIf
    _JS_ComposeClip($sView, $sAs, $mInst.lib, Xfl_MatrixMul($aViewM, $mInst.m), $sShown)
EndFunc

; Montre (ou recache) une instance cachee par defaut, le temps d'un clip.
Func _JS_SetShown($sShown, $bShow)
    If $sShown = "" Then Return
    If $bShow Then
        MapRemove($g_mXflHiddenInstances, $sShown)
    Else
        $g_mXflHiddenInstances[$sShown] = 1
    EndIf
EndFunc

; Rendu de la mallette en main (issue #1199) : instance « _case » montree, et
; seuls son calque et ceux qui la couvrent dessines (cf. $g_sXflOverlayInstance).
Func _JS_BeginCaseOverlay()
    MapRemove($g_mXflHiddenInstances, "_case")
    $g_sXflOverlayInstance = "_case"
EndFunc

Func _JS_EndCaseOverlay()
    $g_sXflOverlayInstance = ""
    $g_mXflHiddenInstances["_case"] = 1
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
Func _JS_ComposeClip($sView, $sLabel, $sSymbol, $aM, $sShown = "")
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
    $mClip.m = $aM
    $mClip.shown = $sShown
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

    _JS_SetShown($sShown, True)
    For $f = 0 To $iEnd
        _GDIPlus_GraphicsClear($hG, 0)
        Xfl_ResetAnchors()
        Xfl_RenderSymbol($hG, $sSymbol, $f, $aM)
        Local $bBits = Sheet_ReadBits($hCanvas, 0, 0, $JS_CANVAS, $JS_CANVAS)
        Local $sHat = _JS_AnchorString(Xfl_FindAnchor("hat"))
        Local $sMask = _JS_AnchorString(Xfl_FindAnchor("mask"))
        Local $sMouth = _JS_AnchorString(Xfl_FindAnchor("mouth"))
        Local $sVrac = _JS_AnchorString(Xfl_FindAnchor("vrac"))
        ; Deux images ne partagent une colonne que si chapeau, masque et cheveux
        ; en bataille y sont aussi au meme endroit : les feuilles coiffees et
        ; fatiguees reprennent ces colonnes.
        Local $iCol = -1
        For $c = 0 To UBound($aColumns) - 1
            Local $mCol = $aColumns[$c]
            If $mCol.hat == $sHat And $mCol.mask == $sMask And $mCol.mouth == $sMouth And $mCol.vrac == $sVrac _
                    And $mCol.bits = $bBits Then
                $iCol = $c
                ExitLoop
            EndIf
        Next
        If $iCol < 0 Then
            Local $mNew[]
            $mNew.bits = $bBits
            $mNew.frame = $f
            $mNew.hat = $sHat
            $mNew.hatLib = Xfl_FindAnchorLib("hat")
            $mNew.mask = $sMask
            $mNew.maskLib = Xfl_FindAnchorLib("mask")
            $mNew.vrac = $sVrac
            $mNew.vracLib = Xfl_FindAnchorLib("vrac")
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
    ; Mallette en main (issue #1199) : cadre de ce que la feuille superposee
    ; james_case.png montrera sur chaque colonne, pour que la case le contienne.
    For $c = 0 To UBound($aColumns) - 1
        Local $mCaseCol = $aColumns[$c]
        _GDIPlus_GraphicsClear($hG, 0)
        _JS_BeginCaseOverlay()
        Xfl_RenderSymbol($hG, $sSymbol, $mCaseCol.frame, $aM)
        _JS_EndCaseOverlay()
        $mCaseCol.caseBox = _JS_OpaqueBox(Sheet_ReadBits($hCanvas, 0, 0, $JS_CANVAS, $JS_CANVAS))
        $aColumns[$c] = $mCaseCol
    Next
    _JS_SetShown($sShown, False)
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
        Local $tCanvas = Sheet_BitsToStruct($mCol.bits)
        Local $bLegacy = _JS_ReadLegacyBits($hLegacy, 0, $aRefs[$r][1] * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H)
        Local $iBest = -1, $iBx = 0, $iBy = 0, $bBm = False
        ; Pixel repere : 1er pixel opaque de l'ancienne case. Seules les positions
        ; du canevas qui portent la meme couleur sont des candidates a verifier.
        Local $tLeg = Sheet_BitsToStruct($bLegacy)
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
                Local $bCrop = Sheet_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $x, $y, $JS_LEGACY_W, $JS_LEGACY_H, $iMirror = 1)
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
            Local $tCrop = Sheet_BitsToStruct(Sheet_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $iBx, $iBy, $JS_LEGACY_W, $JS_LEGACY_H, $bBm))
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
    Local $tLeg = Sheet_BitsToStruct(_JS_ReadLegacyBits($hLegacy, 0, $iRow * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H))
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
            Local $tCanvas = Sheet_BitsToStruct($mCol.bits)
            For $iMirror = 0 To 1
                Local $tCrop = Sheet_BitsToStruct(Sheet_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $iX, $iY, $JS_LEGACY_W, $JS_LEGACY_H, $iMirror = 1))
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
            Local $tLeg = Sheet_BitsToStruct(_JS_ReadLegacyBits($hLegacy, $c * $JS_LEGACY_W, $r * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H))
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
    ; Boite englobante de toutes les colonnes, coiffees de n'importe quel
    ; chapeau, dans ce repere. Un chapeau y compte par le cadre de son bitmap,
    ; rotation comprise ; le masque ne fait que retirer des pixels.
    Local $aBounds[4] = [0, 0, $JS_LEGACY_W - 1, $JS_LEGACY_H - 1]
    For $i = 0 To UBound($g_aJsClips) - 1
        Local $mClip = $g_aJsClips[$i]
        Local $aView = _JS_ViewCal($mClip.view, $aCal)
        Local $aBody[4] = [0, 0, $JS_LEGACY_W - 1, $JS_LEGACY_H - 1]
        Local $aCols = $mClip.columns
        For $c = 0 To UBound($aCols) - 1
            Local $mCol = $aCols[$c]
            _JS_ExtendBounds($aBody, _JS_OpaqueBox($mCol.bits), $aView)
            For $h = 0 To UBound($JS_HAT_KEYS) - 1
                _JS_ExtendBounds($aBounds, _JS_HatBox($mCol.hat, $mCol.hatLib, $h), $aView)
            Next
            ; Cheveux en bataille de James fatigue : par le cadre de leur bitmap,
            ; comme un chapeau.
            _JS_ExtendBounds($aBounds, _JS_VracBox($mCol.vrac, $mCol.vracLib), $aView)
            ; Mallette en main (issue #1199).
            _JS_ExtendBounds($aBounds, $mCol.caseBox, $aView)
        Next
        If $aBody[0] < 0 Or $aBody[1] < 0 Or $aBody[2] >= $JS_LEGACY_W Or $aBody[3] >= $JS_LEGACY_H Then
            _JS_Log("Debord " & $mClip.const & " : x " & $aBody[0] & ".." & $aBody[2] & ", y " & $aBody[1] & ".." & $aBody[3])
        EndIf
        _JS_ExtendBounds($aBounds, $aBody, 0)
    Next
    ; Rangees propres au jeu : l'ancienne case, coiffee a l'ancre de la pose debout.
    For $g = 0 To UBound($JS_GAME_ROWS) - 1
        Local $mRefCol = _JS_GameRowRef($g)
        Local $aRefView = _JS_ViewCal($JS_GAME_ROWS[$g][2], $aCal)
        For $h = 0 To UBound($JS_HAT_KEYS) - 1
            _JS_ExtendBounds($aBounds, _JS_HatBox($mRefCol.hat, $mRefCol.hatLib, $h), $aRefView)
        Next
        _JS_ExtendBounds($aBounds, _JS_VracBox($mRefCol.vrac, $mRefCol.vracLib), $aRefView)
    Next
    ; Case symetrique autour du centre de l'ancienne case : un miroir de la
    ; nouvelle case reste un miroir de l'ancienne (le jeu retourne James).
    Local $iPadX = -$aBounds[0]
    If $aBounds[2] - ($JS_LEGACY_W - 1) > $iPadX Then $iPadX = $aBounds[2] - ($JS_LEGACY_W - 1)
    Local $iCellW = $JS_LEGACY_W + 2 * $iPadX
    Local $iPadTop = -$aBounds[1]
    Local $iCellH = $aBounds[3] + 1 + $iPadTop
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
    ; Cases parlantes (issue #1099) : chaque colonne qui porte la bouche de
    ; l'original (« james bouche ») est recomposee avec chacune de ses 4 bouches
    ; parlantes, rangees a la suite des clips. Le jeu affiche ces cases pendant
    ; une replique : la bouche y est a sa place dans l'ordre des calques, donc
    ; cachee par ce qui la couvre (casque du templier, main qui boit...).
    Local $sConsts = "", $sClips = "", $sColumns = "", $iColumnRows = 0, $iTalkSlots = 0
    For $i = 0 To UBound($g_aJsClips) - 1
        $mClip = $g_aJsClips[$i]
        $aCols = $mClip.columns
        For $c = 0 To UBound($aCols) - 1
            $mCol = $aCols[$c]
            $sColumns &= _JS_ColumnRow($i, $c, $mCol.mouth, $iTalkSlots)
            $iColumnRows += 1
        Next
        $sConsts &= "Global Const $JAMES_ANIM_" & $mClip.const & " = " & $i & @CRLF
        $sClips &= _JS_ClipRow($mClip, $i = UBound($g_aJsClips) - 1 And UBound($JS_GAME_ROWS) = 0)
    Next

    ; Rangees propres au jeu.
    For $g = 0 To UBound($JS_GAME_ROWS) - 1
        Local $iRow = UBound($g_aJsClips) + $g
        Local $iCount = $JS_LEGACY_COUNTS[$JS_GAME_ROWS[$g][0]]
        ; Bouche empruntee a la pose debout de la meme vue (#1141) : ces poses
        ; d'ancienne feuille ont la tete au meme endroit.
        Local $mRef = _JS_GameRowRef($g)
        For $c = 0 To $iCount - 1
            $sColumns &= _JS_ColumnRow($iRow, $c, $mRef.mouth, $iTalkSlots)
            $iColumnRows += 1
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
    Local $iTalkRows = Ceiling($iTalkSlots / $iMaxCols)
    Local $aCell[7] = [$iCellW, $iCellH, $iPadX, $iPadTop, $iMaxCols, $iRows + $iTalkRows, $iRows]

    ; Feuilles : tete nue, puis une par chapeau ; chacune en forme puis fatiguee
    ; (issue #1153). Second argument : dossier ou deposer chaque rangee agrandie
    ; (controle visuel), un sous-dossier par chapeau, « fatigue » dans chacun.
    Local $sDumpDir = ($CmdLine[0] >= 2) ? $CmdLine[2] : ""
    For $h = -1 To UBound($JS_HAT_KEYS) - 1
        Local $sName = "james" & (($h < 0) ? "" : "_" & $JS_HAT_KEYS[$h])
        Local $sHatDump = $sDumpDir
        If $sDumpDir <> "" And $h >= 0 Then $sHatDump = $sDumpDir & "\" & $JS_HAT_KEYS[$h]
        For $iTired = 0 To 1
            Local $sSheetDump = $sHatDump
            If $sHatDump <> "" And $iTired = 1 Then $sSheetDump = $sHatDump & "\fatigue"
            _JS_WriteSheet($sName & (($iTired = 1) ? "_fatigue" : "") & ".png", $h, $iTired = 1, $hLegacy, $aCal, $aCell, $sSheetDump)
        Next
    Next
    ; Mallette en main (issue #1199) : feuille superposee, meme disposition.
    _JS_WriteSheet("james_case.png", -1, False, $hLegacy, $aCal, $aCell, ($sDumpDir <> "") ? $sDumpDir & "\case" : "", True)

    ; Retire la virgule de continuation de la derniere ligne de colonnes.
    $sColumns = StringRegExpReplace($sColumns, "\], _\r\n$", "]]" & @CRLF)

    Local $sOut = "#include-once" & @CRLF & @CRLF & _
            "; GENERE par tools\build_james_sheet.au3 depuis le .fla de l'original (issue #1141)." & @CRLF & _
            "; NE PAS EDITER A LA MAIN : relancer l'outil." & @CRLF & _
            ";" & @CRLF & _
            "; Une rangee de assets/images/james/james.png par clip ; les colonnes sont les" & @CRLF & _
            "; images distinctes du clip. Lecture : cf. src\JamesClips.au3. Les feuilles" & @CRLF & _
            "; coiffees (james_<chapeau>.png) et fatiguees (james[_<chapeau>]_fatigue.png)" & @CRLF & _
            "; ont la meme disposition." & @CRLF & @CRLF & _
            "; Case d'une image dans la feuille. Le jeu place James par son cadre logique" & @CRLF & _
            "; de " & $JS_LEGACY_W & "x" & $JS_LEGACY_H & " ($JAMES_FRAME_WIDTH/HEIGHT) : tous ses decalages en pixels de" & @CRLF & _
            "; sprite (tete, veste, pilule...) y sont exprimes. La case deborde ce cadre" & @CRLF & _
            "; de $JAMES_CELL_PAD_X a gauche ET a droite (le miroir du jeu reste celui du" & @CRLF & _
            "; cadre) et de $JAMES_CELL_PAD_Y au-dessus." & @CRLF & _
            "Global Const $JAMES_CELL_WIDTH = " & $iCellW & @CRLF & _
            "Global Const $JAMES_CELL_HEIGHT = " & $iCellH & @CRLF & _
            "Global Const $JAMES_CELL_PAD_X = " & $iPadX & @CRLF & _
            "Global Const $JAMES_CELL_PAD_Y = " & $iPadTop & @CRLF & _
            "Global Const $JAMES_SHEET_COLUMNS = " & $iMaxCols & @CRLF & _
            "; Rangees de la feuille : les clips, puis les cases parlantes, rangees" & @CRLF & _
            "; a la suite a partir de $JAMES_TALK_ROW_FIRST ($JAMES_SHEET_COLUMNS par rangee)." & @CRLF & _
            "Global Const $JAMES_TALK_ROW_FIRST = " & $iRows & @CRLF & _
            "Global Const $JAMES_TALK_MOUTHS = " & $JS_TALK_MOUTHS & @CRLF & _
            "Global Const $JAMES_SHEET_ROWS = " & $iRows + $iTalkRows & @CRLF & @CRLF & _
            "Global Enum $JAMES_CLIP_MODE_LOOP = 0, $JAMES_CLIP_MODE_ONCE, $JAMES_CLIP_MODE_LOOP_FROM" & @CRLF & @CRLF & _
            $sConsts & @CRLF & _
            "Global Const $JAMES_CLIP_COUNT = " & $iRows & @CRLF & @CRLF & _
            "; [libelle de l'original, vue, nb de colonnes, mode, etape de reprise de boucle," & @CRLF & _
            ";  etapes ""colonne:ms,colonne:ms,...""]" & @CRLF & _
            "Global Const $g_aJamesClipDefs[" & $iRows & "][6] = [ _" & @CRLF & $sClips & @CRLF & _
            "; Colonnes : [rangee, colonne, 1re case parlante]. Les 4 bouches parlantes" & @CRLF & _
            ";  d'une colonne occupent les cases n..n+3 ; -1 : la pose n'a pas de bouche." & @CRLF & _
            "Global Const $g_aJamesClipColumns[" & $iColumnRows & "][3] = [ _" & @CRLF & $sColumns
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

; Ligne de colonne : 1re case parlante si la pose porte la bouche (4 cases
; reservees, compteur avance), -1 sinon.
Func _JS_ColumnRow($iRow, $iCol, $sMouth, ByRef $iTalkSlots)
    Local $iSlot = -1
    If $sMouth <> "" Then
        $iSlot = $iTalkSlots
        $iTalkSlots += $JS_TALK_MOUTHS
    EndIf
    Return "        [" & $iRow & ", " & $iCol & ", " & $iSlot & "], _" & @CRLF
EndFunc

; Matrice [a, b, c, d, tx, ty] d'une ancre relevee (cf. _JS_AnchorString).
Func _JS_ParseAnchor($sAnchor)
    Local $a = StringSplit($sAnchor, ",", 2)
    Local $aM[6]
    For $i = 0 To 5
        $aM[$i] = Number($a[$i])
    Next
    Return $aM
EndFunc

Func _JS_Num($f)
    Local $s = StringFormat("%.3f", $f)
    $s = StringRegExpReplace($s, "\.?0+$", "")
    If $s = "-0" Or $s = "" Then $s = "0"
    Return $s
EndFunc

; ---------------------------------------------------------------------------
; Chapeaux (issue #1099)
; ---------------------------------------------------------------------------

; Releve le bitmap des cheveux en bataille (symboles $JS_VRAC_SYMBOLS, une seule
; image) : sa matrice et sa taille bornent la case des feuilles fatiguees.
Func _JS_LoadVrac()
    For $v = 0 To UBound($JS_VRAC_SYMBOLS) - 1
        Local $mSym = Xfl_GetSymbol($JS_VRAC_SYMBOLS[$v])
        If @error Then _JS_Fail("Symbole introuvable : " & $JS_VRAC_SYMBOLS[$v])
        Local $aLayers = $mSym.layers
        Local $mLayer = $aLayers[0]
        Local $aFrames = $mLayer.frames
        Local $mF = $aFrames[0]
        Local $aEls = $mF.elements
        If UBound($aEls) < 1 Then _JS_Fail("Symbole vide : " & $JS_VRAC_SYMBOLS[$v])
        Local $mEl = $aEls[0]
        If $mEl.kind <> "bitmap" Then _JS_Fail("Bitmap attendu dans " & $JS_VRAC_SYMBOLS[$v])
        Local $hBmp = Xfl_GetBitmap($mEl.lib)
        If $hBmp = 0 Then _JS_Fail("Bitmap de cheveux introuvable : " & $mEl.lib)
        Local $mPart[]
        $mPart.m = $mEl.m
        $mPart.w = _GDIPlus_ImageGetWidth($hBmp)
        $mPart.h = _GDIPlus_ImageGetHeight($hBmp)
        $g_mJsVracParts[$JS_VRAC_SYMBOLS[$v]] = $mPart
    Next
EndFunc

; Boite (pixels du canevas) que couvrent les cheveux en bataille poses a l'ancre
; $sAnchor (symbole $sLib), ou 0 si la pose n'en a pas.
Func _JS_VracBox($sAnchor, $sLib)
    If $sAnchor = "" Then Return 0
    If Not MapExists($g_mJsVracParts, $sLib) Then _JS_Fail("Cheveux inconnus : " & $sLib)
    Return _JS_PartBox($sAnchor, $g_mJsVracParts[$sLib])
EndFunc

; Releve le bitmap de chaque chapeau dans les symboles « hats » (face) et
; « hats back » (dos) : sa matrice et sa taille bornent la case des feuilles.
Func _JS_LoadHats()
    Local $aSyms[2] = ["hats", "hats back"]
    For $v = 0 To 1
        Local $mSym = Xfl_GetSymbol($aSyms[$v])
        If @error Then _JS_Fail("Symbole introuvable : " & $aSyms[$v])
        Local $aLayers = $mSym.layers
        For $l = 0 To UBound($aLayers) - 1
            Local $mLayer = $aLayers[$l]
            Local $aFrames = $mLayer.frames
            For $f = 0 To UBound($aFrames) - 1
                Local $mF = $aFrames[$f]
                Local $aEls = $mF.elements
                If UBound($aEls) < 1 Then ContinueLoop
                Local $mEl = $aEls[0]
                If $mEl.kind <> "bitmap" Then ContinueLoop
                Local $hBmp = Xfl_GetBitmap($mEl.lib)
                If $hBmp = 0 Then _JS_Fail("Bitmap de chapeau introuvable : " & $mEl.lib)
                Local $mPart[]
                $mPart.m = $mEl.m
                $mPart.w = _GDIPlus_ImageGetWidth($hBmp)
                $mPart.h = _GDIPlus_ImageGetHeight($hBmp)
                For $iHat = $mF.index To $mF.index + $mF.duration - 1
                    If $iHat < UBound($JS_HAT_KEYS) Then $g_aJsHatParts[$iHat][$v] = $mPart
                Next
            Next
        Next
    Next
    For $h = 0 To UBound($JS_HAT_KEYS) - 1
        If Not IsMap($g_aJsHatParts[$h][0]) Or Not IsMap($g_aJsHatParts[$h][1]) Then _JS_Fail("Chapeau " & ($h + 1) & " absent de hats / hats back")
    Next
EndFunc

; Boite (pixels du canevas) que couvre le bitmap du chapeau $iHat pose a l'ancre
; $sAnchor dans le symbole $sLib (« hats » ou « hats back »), ou 0 sans chapeau.
; Un pixel n'est peint que si son centre tombe dans le bitmap transforme : la
; boite des coins arrondie vers l'exterieur le contient toujours.
Func _JS_HatBox($sAnchor, $sLib, $iHat)
    If $sAnchor = "" Then Return 0
    Local $iView = 0
    If $sLib = "hats back" Then $iView = 1
    Return _JS_PartBox($sAnchor, $g_aJsHatParts[$iHat][$iView])
EndFunc

; Boite (pixels du canevas) que couvre le bitmap $mPart (Map .m, .w, .h) d'un
; symbole pose a l'ancre $sAnchor.
Func _JS_PartBox($sAnchor, $mPart)
    Local $aM = Xfl_MatrixMul(_JS_ParseAnchor($sAnchor), $mPart.m)
    Local $aCorners[4][2] = [[0, 0], [$mPart.w, 0], [$mPart.w, $mPart.h], [0, $mPart.h]]
    Local $fX0 = 1E9, $fY0 = 1E9, $fX1 = -1E9, $fY1 = -1E9
    For $k = 0 To 3
        Local $fX = $aM[0] * $aCorners[$k][0] + $aM[2] * $aCorners[$k][1] + $aM[4]
        Local $fY = $aM[1] * $aCorners[$k][0] + $aM[3] * $aCorners[$k][1] + $aM[5]
        If $fX < $fX0 Then $fX0 = $fX
        If $fX > $fX1 Then $fX1 = $fX
        If $fY < $fY0 Then $fY0 = $fY
        If $fY > $fY1 Then $fY1 = $fY
    Next
    Local $aBox[4] = [Floor($fX0), Floor($fY0), Ceiling($fX1) - 1, Ceiling($fY1) - 1]
    Return $aBox
EndFunc

; Coiffe James du chapeau $iHat (0 = chapeau 1 de l'original) pour les rendus
; suivants : calque _hat visible, masque _mask actif, sur l'image du chapeau.
Func _JS_WearHat($iHat)
    MapRemove($g_mXflHiddenInstances, "_hat")
    MapRemove($g_mXflHiddenInstances, "_mask")
    For $i = 0 To UBound($JS_HAT_DRIVEN_SYMBOLS) - 1
        $g_mXflRestFrames[$JS_HAT_DRIVEN_SYMBOLS[$i]] = $iHat
    Next
EndFunc

; Retour a la tete nue : chapeau cache, masque neutralise.
Func _JS_RemoveHat()
    $g_mXflHiddenInstances["_hat"] = 1
    $g_mXflHiddenInstances["_mask"] = 1
    For $i = 0 To UBound($JS_HAT_DRIVEN_SYMBOLS) - 1
        MapRemove($g_mXflRestFrames, $JS_HAT_DRIVEN_SYMBOLS[$i])
    Next
EndFunc

; ---------------------------------------------------------------------------
; Feuilles
; ---------------------------------------------------------------------------

; Calage d'une vue sur l'ancienne case : [x, y, miroir].
Func _JS_ViewCal($sView, $aCal)
    Local $aView[3]
    Local $iBase = ($sView = "back") ? 3 : 0
    $aView[0] = $aCal[$iBase]
    $aView[1] = $aCal[$iBase + 1]
    $aView[2] = $aCal[$iBase + 2]
    Return $aView
EndFunc

; Etend $aBounds [x0, y0, x1, y1] (repere de l'ancienne case) a une boite du
; canevas d'une vue calee par $aView ; $aView = 0 : boite deja dans ce repere.
Func _JS_ExtendBounds(ByRef $aBounds, $aBox, $aView)
    If Not IsArray($aBox) Then Return
    Local $x0 = $aBox[0], $x1 = $aBox[2], $y0 = $aBox[1], $y1 = $aBox[3]
    If IsArray($aView) Then
        $x0 = $aBox[0] - $aView[0]
        $x1 = $aBox[2] - $aView[0]
        If $aView[2] Then
            Local $t = $x0
            $x0 = $JS_LEGACY_W - 1 - $x1
            $x1 = $JS_LEGACY_W - 1 - $t
        EndIf
        $y0 = $aBox[1] - $aView[1]
        $y1 = $aBox[3] - $aView[1]
    EndIf
    If $x0 < $aBounds[0] Then $aBounds[0] = $x0
    If $y0 < $aBounds[1] Then $aBounds[1] = $y0
    If $x1 > $aBounds[2] Then $aBounds[2] = $x1
    If $y1 > $aBounds[3] Then $aBounds[3] = $y1
EndFunc

; Colonne de reference d'une rangee propre au jeu : 1re image de la pose debout
; de la meme vue (#1141), dont elle emprunte bouche, chapeau, masque et cheveux
; en bataille.
Func _JS_GameRowRef($g)
    Local $iRef = _JS_FindClip(StringUpper($JS_GAME_ROWS[$g][2]) & "_STAND")
    If $iRef < 0 Then _JS_Fail("Pose debout introuvable pour " & $JS_GAME_ROWS[$g][1])
    Local $mRef = $g_aJsClips[$iRef]
    Local $aRefCols = $mRef.columns
    Return $aRefCols[0]
EndFunc

; Ecrit une feuille complete dans assets/images/james : tete nue ($iHat = -1)
; ou coiffee du chapeau $iHat, James fatigue ($bTired : calque « _vrac » montre,
; issue #1153) ou non. Tete nue et en forme, les poses reprennent les colonnes de
; la passe de base ; sinon, chaque colonne est recomposee sur sa 1re image. Les
; cases parlantes sont recomposees dans tous les cas, dans l'ordre ou
; _JS_ColumnRow leur a reserve leur place. $aCell = [largeur, hauteur, debord x,
; debord haut, colonnes, rangees, 1re rangee parlante]. $bCase : la feuille
; superposee de la mallette en main (issue #1199) -- tete nue, en forme, seuls
; le calque « _case » et ceux poses au-dessus de lui ; les rangees propres au
; jeu y restent vides.
Func _JS_WriteSheet($sFile, $iHat, $bTired, $hLegacy, $aCal, $aCell, $sDumpDir, $bCase = False)
    Local $iCellW = $aCell[0], $iCellH = $aCell[1]
    Local $hSheet = _GDIPlus_BitmapCreateFromScan0($aCell[4] * $iCellW, $aCell[5] * $iCellH)
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hSheet)
    _GDIPlus_GraphicsClear($hG, 0)
    _GDIPlus_GraphicsSetInterpolationMode($hG, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 4)
    _GDIPlus_GraphicsSetCompositingMode($hG, 1) ; copie brute

    Local $hCanvas = _GDIPlus_BitmapCreateFromScan0($JS_CANVAS, $JS_CANVAS)
    Local $hCG = _GDIPlus_ImageGetGraphicsContext($hCanvas)
    _GDIPlus_GraphicsSetInterpolationMode($hCG, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hCG, 4)
    _GDIPlus_GraphicsSetSmoothingMode($hCG, 0)

    If $iHat >= 0 Then _JS_WearHat($iHat)
    If $bTired Then MapRemove($g_mXflHiddenInstances, "_vrac")
    Local $iOverflow = 0, $iSlot = 0, $iDstX = 0, $iDstY = 0
    For $i = 0 To UBound($g_aJsClips) - 1
        Local $mClip = $g_aJsClips[$i]
        Local $aView = _JS_ViewCal($mClip.view, $aCal)
        ; Coin haut-gauche de la case dans le canevas.
        Local $iCx = $aView[0] - $aCell[2], $iCy = $aView[1] - $aCell[3]
        Local $aCols = $mClip.columns
        _JS_SetShown($mClip.shown, True)
        For $c = 0 To UBound($aCols) - 1
            Local $mCol = $aCols[$c]
            ; Bouche 0 : la pose ; 1..4 : ses cases parlantes.
            For $iMouth = 0 To $JS_TALK_MOUTHS
                If $iMouth > 0 And $mCol.mouth = "" Then ExitLoop
                Local $bBits
                If $iHat < 0 And $iMouth = 0 And Not $bTired And Not $bCase Then
                    $bBits = $mCol.bits
                Else
                    $g_mXflRestFrames["james bouche"] = $iMouth
                    _GDIPlus_GraphicsClear($hCG, 0)
                    Xfl_ResetAnchors()
                    If $bCase Then _JS_BeginCaseOverlay()
                    Xfl_RenderSymbol($hCG, $mClip.symbol, $mCol.frame, $mClip.m)
                    If $bCase Then _JS_EndCaseOverlay()
                    $g_mXflRestFrames["james bouche"] = 0
                    $bBits = Sheet_ReadBits($hCanvas, 0, 0, $JS_CANVAS, $JS_CANVAS)
                    If _JS_CanvasOverflows($hCG, $hCanvas, $iCx, $iCy, $iCellW, $iCellH) Then
                        $iOverflow += 1
                        _JS_Log("  ! " & $sFile & " " & $mClip.const & "#" & $c & " bouche " & $iMouth & " : pixels hors de la case")
                    EndIf
                EndIf
                _JS_CellDestination($iMouth, $i, $c, $iSlot, $aCell, $iDstX, $iDstY)
                _JS_BlitCell($hG, $bBits, $iCx, $iCy, $iCellW, $iCellH, $aView[2], $iDstX, $iDstY)
            Next
        Next
        _JS_SetShown($mClip.shown, False)
    Next

    ; Rangees propres au jeu (sans mallette : vides dans la feuille superposee).
    For $g = 0 To UBound($JS_GAME_ROWS) - 1
        If $bCase Then ExitLoop
        Local $iRow = UBound($g_aJsClips) + $g
        Local $aRefView = _JS_ViewCal($JS_GAME_ROWS[$g][2], $aCal)
        Local $iRx = $aRefView[0] - $aCell[2], $iRy = $aRefView[1] - $aCell[3]
        Local $mRefCol = _JS_GameRowRef($g)
        For $c = 0 To $JS_LEGACY_COUNTS[$JS_GAME_ROWS[$g][0]] - 1
            For $iMouth = 0 To $JS_TALK_MOUTHS
                If $iMouth > 0 And $mRefCol.mouth = "" Then ExitLoop
                _GDIPlus_GraphicsClear($hCG, 0)
                _JS_DrawGameRowCell($hCG, $hLegacy, $JS_GAME_ROWS[$g][0], $c, $aRefView, $mRefCol, $iHat, $bTired, $iMouth)
                Local $bRowBits = Sheet_ReadBits($hCanvas, 0, 0, $JS_CANVAS, $JS_CANVAS)
                If _JS_CanvasOverflows($hCG, $hCanvas, $iRx, $iRy, $iCellW, $iCellH) Then
                    $iOverflow += 1
                    _JS_Log("  ! " & $sFile & " " & $JS_GAME_ROWS[$g][1] & "#" & $c & " bouche " & $iMouth & " : pixels hors de la case")
                EndIf
                _JS_CellDestination($iMouth, $iRow, $c, $iSlot, $aCell, $iDstX, $iDstY)
                _JS_BlitCell($hG, $bRowBits, $iRx, $iRy, $iCellW, $iCellH, $aRefView[2], $iDstX, $iDstY)
            Next
        Next
    Next
    If $iHat >= 0 Then _JS_RemoveHat()
    If $bTired Then $g_mXflHiddenInstances["_vrac"] = 1

    _GDIPlus_GraphicsDispose($hCG)
    _GDIPlus_BitmapDispose($hCanvas)
    _GDIPlus_GraphicsDispose($hG)
    If $sDumpDir <> "" Then _JS_DumpRows($hSheet, $sDumpDir, $iCellW, $iCellH, $aCell[5])
    _GDIPlus_ImageSaveToFile($hSheet, $g_sJsRoot & "\assets\images\james\" & $sFile)
    _GDIPlus_BitmapDispose($hSheet)
    _JS_Log("Feuille " & $sFile & " : " & $aCell[4] * $iCellW & "x" & $aCell[5] * $iCellH & ", " & $aCell[5] & _
            " rangees dont " & ($aCell[5] - $aCell[6]) & " de cases parlantes, " & $aCell[4] & " colonnes" & _
            ($iOverflow > 0 ? ", " & $iOverflow & " CASES DEBORDEES" : ""))
    ConsoleWrite("Feuille " & $sFile & ($iOverflow > 0 ? " : " & $iOverflow & " cases debordees" : "") & @CRLF)
EndFunc

; Place d'une case dans la feuille : la colonne $iCol de la rangee $iRow pour la
; pose ($iMouth = 0), la case parlante suivante sinon ($iSlot avance).
Func _JS_CellDestination($iMouth, $iRow, $iCol, ByRef $iSlot, $aCell, ByRef $iDstX, ByRef $iDstY)
    If $iMouth = 0 Then
        $iDstX = $iCol * $aCell[0]
        $iDstY = $iRow * $aCell[1]
        Return
    EndIf
    $iDstX = Mod($iSlot, $aCell[4]) * $aCell[0]
    $iDstY = ($aCell[6] + Int($iSlot / $aCell[4])) * $aCell[1]
    $iSlot += 1
EndFunc

; Copie la case ($iCx, $iCy) du canevas $bBits a ($iDstX, $iDstY) de la feuille,
; retournee si la vue est stockee en miroir.
Func _JS_BlitCell($hG, $bBits, $iCx, $iCy, $iCellW, $iCellH, $bMirror, $iDstX, $iDstY)
    Local $tCanvas = Sheet_BitsToStruct($bBits)
    Local $hCell = Sheet_BitsToBitmap(Sheet_CropBits($tCanvas, $JS_CANVAS, $JS_CANVAS, $iCx, $iCy, $iCellW, $iCellH, $bMirror), $iCellW, $iCellH)
    _GDIPlus_GraphicsDrawImageRectRect($hG, $hCell, 0, 0, $iCellW, $iCellH, $iDstX, $iDstY, $iCellW, $iCellH)
    _GDIPlus_BitmapDispose($hCell)
EndFunc

; True si le canevas a des pixels hors de la case : elle est effacee, puis le
; reste compare a un canevas vide. Detruit le contenu du canevas.
Func _JS_CanvasOverflows($hCG, $hCanvas, $iCx, $iCy, $iCellW, $iCellH)
    Static Local $bEmpty = 0
    If Not IsBinary($bEmpty) Then
        Local $tZero = DllStructCreate("byte[" & $JS_CANVAS * $JS_CANVAS * 4 & "]")
        $bEmpty = DllStructGetData($tZero, 1)
    EndIf
    Local $hClear = _GDIPlus_BrushCreateSolid(0)
    _GDIPlus_GraphicsSetCompositingMode($hCG, 1)
    _GDIPlus_GraphicsFillRect($hCG, $iCx, $iCy, $iCellW, $iCellH, $hClear)
    _GDIPlus_GraphicsSetCompositingMode($hCG, 0)
    _GDIPlus_BrushDispose($hClear)
    Return (Sheet_ReadBits($hCanvas, 0, 0, $JS_CANVAS, $JS_CANVAS) <> $bEmpty)
EndFunc

; Case d'une rangee propre au jeu dans le canevas : l'image de l'ancienne
; feuille posee la ou la case la reprendra (retournee si la vue est stockee en
; miroir). Coiffee ($iHat >= 0), elle est decoupee par le masque de la pose
; debout. La bouche parlante $iMouth (1..4) se pose ensuite a l'ancre de bouche
; de cette pose ; fatigue ($bTired), les cheveux en bataille a leur ancre,
; decoupes par le meme masque (calque « _vrac », au-dessus de la bouche et sous
; le masque dans l'original) ; puis le chapeau a son ancre de chapeau.
Func _JS_DrawGameRowCell($hCG, $hLegacy, $iLegRow, $iCol, $aView, $mRefCol, $iHat, $bTired, $iMouth)
    Local $hCell = _GDIPlus_BitmapCloneArea($hLegacy, $iCol * $JS_LEGACY_W, $iLegRow * $JS_LEGACY_H, $JS_LEGACY_W, $JS_LEGACY_H, $GDIP_PXF32ARGB)
    If $aView[2] Then _GDIPlus_ImageRotateFlip($hCell, 4) ; RotateNoneFlipX
    Local $hRegion = 0
    If $iHat >= 0 And $mRefCol.mask <> "" Then
        $hRegion = Xfl_CreateSymbolRegion($mRefCol.maskLib, $iHat, _JS_ParseAnchor($mRefCol.mask))
        If $hRegion <> 0 Then _GDIPlus_GraphicsSetClipRegion($hCG, $hRegion, 0)
    EndIf
    _GDIPlus_GraphicsSetCompositingMode($hCG, 1)
    _GDIPlus_GraphicsDrawImageRectRect($hCG, $hCell, 0, 0, $JS_LEGACY_W, $JS_LEGACY_H, $aView[0], $aView[1], $JS_LEGACY_W, $JS_LEGACY_H)
    _GDIPlus_GraphicsSetCompositingMode($hCG, 0)
    If $hRegion <> 0 Then _GDIPlus_GraphicsResetClip($hCG)
    _GDIPlus_BitmapDispose($hCell)
    If $iMouth > 0 And $mRefCol.mouth <> "" Then Xfl_RenderSymbol($hCG, "james bouche", $iMouth, _JS_ParseAnchor($mRefCol.mouth))
    If $bTired And $mRefCol.vrac <> "" Then
        If $hRegion <> 0 Then _GDIPlus_GraphicsSetClipRegion($hCG, $hRegion, 0)
        Xfl_RenderSymbol($hCG, $mRefCol.vracLib, 0, _JS_ParseAnchor($mRefCol.vrac))
        If $hRegion <> 0 Then _GDIPlus_GraphicsResetClip($hCG)
    EndIf
    If $hRegion <> 0 Then _GDIPlus_RegionDispose($hRegion)
    If $iHat >= 0 And $mRefCol.hat <> "" Then Xfl_RenderSymbol($hCG, $mRefCol.hatLib, $iHat, _JS_ParseAnchor($mRefCol.hat))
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
    Return Sheet_OpaqueBox($bBits, $JS_CANVAS, $JS_CANVAS)
EndFunc

; Pixels d'une case de l'ancienne feuille, pixels transparents remis a zero
; (le PNG garde une couleur sous l'alpha nul, le canevas compose non).
Func _JS_ReadLegacyBits($hLegacy, $iX, $iY, $iW, $iH)
    Local $t = Sheet_BitsToStruct(Sheet_ReadBits($hLegacy, $iX, $iY, $iW, $iH))
    For $i = 1 To $iW * $iH
        If BitAND(DllStructGetData($t, 1, $i), 0xFF000000) = 0 Then DllStructSetData($t, 1, 0, $i)
    Next
    Local $tB = DllStructCreate("byte[" & $iW * $iH * 4 & "]", DllStructGetPtr($t))
    Return DllStructGetData($tB, 1)
EndFunc

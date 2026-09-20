#include-once
#include "_assert.au3"

; Filet de securite de l'effacement saute de la vue de jeu (issue #1037).
;
; CE QUI EST EN JEU : `RenderOutGameUi_DrawGameView` n'efface plus le buffer de
; la vue quand le blit de la couche statique va la recouvrir entierement. Cette
; economie repose sur DEUX invariants du code, et sur rien d'autre :
;
;   1. la scene OUVRE sur ce blit -- il est le premier dessin de la vue ;
;   2. le blit est une COPIE (mode de composition SourceCopy) d'un bitmap
;      OPAQUE de bord a bord (sa reconstruction ouvre sur un Clear($BG_COLOR),
;      et $BG_COLOR porte un alpha plein).
;
; Si l'un des deux tombe -- couche statique rendue semi-transparente pour laisser
; voir quelque chose derriere, blit repasse en SourceOver, dessin gliss(e) avant
; lui --, la frame precedente n'est plus effacee et la scene BAVE a l'ecran, sans
; que rien dans le code ne le signale : personne ne relit DrawGameView en
; touchant a la couche statique.
;
; Le test est STATIQUE (il lit src\) : main.au3 demarre le jeu des qu'on l'inclut.
;
; Ce qui n'a PAS besoin d'etre teste : la geometrie. Le test de couverture
; (`Render_StaticSceneBlitCoversGameView`) compare des dimensions au moment du
; rendu et repond non des qu'il ne peut pas conclure -- une vue agrandie ou une
; marge reduite font simplement revenir l'effacement, sans defaut visuel.

Func _Test_StaticClearRead($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Corps d'une fonction, de sa signature a son EndFunc.
Func _Test_StaticClearFuncBody($sSource, $sFunc)
    Local $iStart = StringInStr($sSource, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSource, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSource, $iStart, $iEnd - $iStart)
EndFunc

Func Test_StaticSceneClear()
    _Test_Section("Effacement saute de la vue de jeu (#1037)")

    Local $sWorld = _Test_StaticClearRead("RenderWorld.au3")
    Local $sOutUi = _Test_StaticClearRead("RenderOutGameUi.au3")
    Local $sMain = _Test_StaticClearRead("main.au3")
    _ok(StringLen($sWorld) > 0 And StringLen($sOutUi) > 0 And StringLen($sMain) > 0, "les sources sont lisibles")
    If $sWorld = "" Or $sOutUi = "" Or $sMain = "" Then Return

    ; --- L'effacement est bien conditionne au test de couverture --------------
    Local $sDrawGameView = _Test_StaticClearFuncBody($sOutUi, "RenderOutGameUi_DrawGameView")
    _ok($sDrawGameView <> "", "RenderOutGameUi_DrawGameView est lisible")
    If $sDrawGameView = "" Then Return
    _ok(StringInStr($sDrawGameView, "Render_StaticSceneBlitCoversGameView(", 1) > 0, _
            "l'effacement de la vue consulte le test de couverture")

    ; --- Invariant 1 : la scene ouvre sur le blit de la couche statique -------
    Local $sDrawScene = _Test_StaticClearFuncBody($sMain, "Render_DrawScene")
    _ok($sDrawScene <> "", "Render_DrawScene est lisible")
    If $sDrawScene <> "" Then
        ; Premier appel de dessin du corps, Perf_* mis a part.
        Local $aCalls = StringRegExp($sDrawScene, "(?m)^\s+([A-Z]\w+)\(", 3)
        Local $sFirstDraw = ""
        If Not @error Then
            For $i = 0 To UBound($aCalls) - 1
                If StringLeft($aCalls[$i], 5) = "Perf_" Then ContinueLoop
                $sFirstDraw = $aCalls[$i]
                ExitLoop
            Next
        EndIf
        _eq($sFirstDraw, "Render_DrawStaticScene", "la scene ouvre sur le blit de la couche statique")
    EndIf

    ; --- Invariant 2 : copie opaque ------------------------------------------
    Local $sStatic = _Test_StaticClearFuncBody($sWorld, "Render_DrawStaticScene")
    _ok($sStatic <> "", "Render_DrawStaticScene est lisible")
    If $sStatic <> "" Then
        ; Mode 1 = SourceCopy, pose autour du blit puis rendu a 0 (SourceOver).
        _ok(StringRegExp($sStatic, "_GDIPlus_GraphicsSetCompositingMode\([^\)]+, 1\)"), _
                "le blit de la couche statique reste une copie (SourceCopy)")
        _ok(StringInStr($sStatic, "_GDIPlus_GraphicsDrawImage(", 1) > 0, _
                "la couche statique est bien blittee")
    EndIf

    Local $sRebuild = _Test_StaticClearFuncBody($sWorld, "Render_RebuildStaticScene")
    _ok($sRebuild <> "", "Render_RebuildStaticScene est lisible")
    If $sRebuild <> "" Then
        _ok(StringInStr($sRebuild, "_GDIPlus_GraphicsClear($g_tEngine[$ENGINE_STATIC_GFX], $BG_COLOR)", 1) > 0, _
                "la couche statique est repeinte opaque de bord a bord")
    EndIf

    ; $BG_COLOR opaque : un alpha partiel laisserait passer la frame precedente.
    Local $aBg = StringRegExp($sMain, "(?m)^Global Const \$BG_COLOR = 0x([0-9A-Fa-f]{2})", 3)
    If @error Then
        _ok(False, "$BG_COLOR est declaree en ARGB dans main.au3")
    Else
        _eq(StringUpper($aBg[0]), "FF", "$BG_COLOR est parfaitement opaque")
    EndIf
EndFunc

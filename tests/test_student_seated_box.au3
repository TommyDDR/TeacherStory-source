#include-once
#include "_assert.au3"

; Boite des composites de la pose assise (issue #1302).
;
; POURQUOI CE TEST EXISTE : $STUDENT_COMPOSITE_* est le repere logique de
; l'eleve (centre, axe des miroirs, ombre, ancres d'effets), plus etroit que le
; dessin reel. Tete tournee a droite, les cheveux en miroir de certaines
; coiffures depassent de 4 px a gauche. Les bitmaps cuits de la pose assise ont
; donc leur propre boite, $STUDENT_SEATED_BOX_*.
;
; Cuire, blitter ou contourner un composite assis avec le repere logique ne
; casse rien de visible pour la plupart des looks : seules quelques coiffures,
; tete a droite, perdent leurs pixels de gauche. Ce test le detecte sans jouer.
;
; Le test est STATIQUE (il lit src\) : main.au3 demarre le jeu des qu'on l'inclut.

; Corps d'une fonction d'un source, de sa signature a son EndFunc.
Func _Test_SeatedBoxFuncBody($sSource, $sFunc)
    Local $iStart = StringInStr($sSource, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSource, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSource, $iStart, $iEnd - $iStart)
EndFunc

; Valeur entiere d'une constante globale de main.au3, ou "" si absente.
Func _Test_SeatedBoxConst($sMain, $sName)
    Local $aMatch = StringRegExp($sMain, "(?m)^Global Const \$" & $sName & " = (-?\d+)", 1)
    If @error Then Return ""
    Return Int($aMatch[0])
EndFunc

Func Test_StudentSeatedBox()
    _Test_Section("Boite des composites assis (#1302)")

    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    Local $sCache = FileRead(@ScriptDir & "\..\src\StudentGraphicsCache.au3")
    Local $sRender = FileRead(@ScriptDir & "\..\src\RenderStudents.au3")
    _ok($sMain <> "" And $sCache <> "" And $sRender <> "", "les sources sont lisibles")
    If $sMain = "" Or $sCache = "" Or $sRender = "" Then Return

    ; 1. La boite contient l'emprise mesuree du dessin, sur tous les looks :
    ;    x -8..18, y -6..19 (bornes incluses, unites monde depuis l'ancre).
    Local $vLeft = _Test_SeatedBoxConst($sMain, "STUDENT_SEATED_BOX_LEFT")
    Local $vTop = _Test_SeatedBoxConst($sMain, "STUDENT_SEATED_BOX_TOP")
    Local $vWidth = _Test_SeatedBoxConst($sMain, "STUDENT_SEATED_BOX_WIDTH")
    Local $vHeight = _Test_SeatedBoxConst($sMain, "STUDENT_SEATED_BOX_HEIGHT")
    _ok($vLeft <> "" And $vTop <> "" And $vWidth <> "" And $vHeight <> "", "les 4 constantes de la boite assise existent")
    If $vLeft = "" Or $vTop = "" Or $vWidth = "" Or $vHeight = "" Then Return
    _ok($vLeft <= -8, "boite assise : gauche <= -8 (" & $vLeft & ")")
    _ok($vLeft + $vWidth - 1 >= 18, "boite assise : droite >= 18 (" & ($vLeft + $vWidth - 1) & ")")
    _ok($vTop <= -6, "boite assise : haut <= -6 (" & $vTop & ")")
    _ok($vTop + $vHeight - 1 >= 19, "boite assise : bas >= 19 (" & ($vTop + $vHeight - 1) & ")")

    ; 2. Chaque cuisson, blit, contour et borne de groupe d'un composite assis
    ;    passe par la boite assise, jamais par le repere logique.
    Local $aUses[6][2] = [ _
            [$sCache, "Student_CreateCompositeLowerBitmap"], _
            [$sCache, "Student_CreateCompositeUpperBitmap"], _
            [$sCache, "Student_CreateGlowSourceBitmap"], _
            [$sRender, "Render_DrawStudentGlow"], _
            [$sRender, "Render_DrawStudentLower"], _
            [$sRender, "Render_DrawStudentUpperSprite"]]
    For $i = 0 To UBound($aUses) - 1
        Local $sBody = _Test_SeatedBoxFuncBody($aUses[$i][0], $aUses[$i][1])
        _ok($sBody <> "", $aUses[$i][1] & " est lisible")
        If $sBody = "" Then ContinueLoop
        _ok(StringInStr($sBody, "$STUDENT_SEATED_BOX_", 1) > 0, $aUses[$i][1] & " utilise la boite assise")
        _ok(StringInStr($sBody, "$STUDENT_COMPOSITE_", 1) = 0, $aUses[$i][1] & " n'utilise pas le repere logique")
    Next

    ; Bornes du composite de groupe de table : la boite de l'eleve assis.
    Local $sGroup = _Test_SeatedBoxFuncBody($sRender, "Render_RebuildTableGroupComposite")
    _ok($sGroup <> "", "Render_RebuildTableGroupComposite est lisible")
    _ok(StringInStr($sGroup, "Render_ScaledSize($STUDENT_SEATED_BOX_WIDTH)", 1) > 0, _
            "bornes du groupe de table : largeur de la boite assise")

    ; Tailles memorisees des composites cuits : partout la boite assise.
    _ok(Not StringRegExp($sCache, "\$g_aStudentComposite(Upper|Lower)(Width|Height)\[[^\]]+\] = Render_ScaledSize\(\$STUDENT_COMPOSITE_"), _
            "tailles memorisees des composites : jamais le repere logique")
EndFunc

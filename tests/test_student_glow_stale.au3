#include-once
#include "_assert.au3"

; Contours de glow d'eleve recuits quand la silhouette change (issue #1305).
;
; POURQUOI CE TEST EXISTE : dans l'original, le contour est un GlowFilter Flash
; pose sur le sprite, il suit donc la silhouette affichee a chaque image. Ici il
; est cuit, et seul un changement de pose de bras le recuisait : un eleve qui
; tournait la tete gardait le contour de sa tete de face. Rien de visible dans le
; code ne casse si une colonne de silhouette sort de la condition, ou si le rendu
; reprend un tableau de contours sans passer par Student_GetFreshGlowBitmap.
;
; Le test est STATIQUE (il lit src\) : main.au3 demarre le jeu des qu'on l'inclut.

Func _Test_GlowStaleFuncBody($sSource, $sFunc)
    Local $iStart = StringInStr($sSource, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSource, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSource, $iStart, $iEnd - $iStart)
EndFunc

Func Test_StudentGlowStale()
    _Test_Section("Contours de glow perimes au changement de silhouette (#1305)")

    Local $sCache = FileRead(@ScriptDir & "\..\src\StudentGraphicsCache.au3")
    Local $sRender = FileRead(@ScriptDir & "\..\src\RenderStudents.au3")
    Local $sUpper = _Test_GlowStaleFuncBody($sCache, "Student_EnsureCompositeUpper")
    Local $sDraw = _Test_GlowStaleFuncBody($sRender, "Render_DrawStudentGlow")
    Local $sAttack = _Test_GlowStaleFuncBody($sCache, "Student_EnsureAttackGlowBitmap")
    _ok($sUpper <> "", "Student_EnsureCompositeUpper est lisible")
    _ok($sDraw <> "", "Render_DrawStudentGlow est lisible")
    _ok($sAttack <> "", "Student_EnsureAttackGlowBitmap est lisible")
    If $sUpper = "" Or $sDraw = "" Or $sAttack = "" Then Return

    ; 1. Toute colonne de cle qui change la silhouette perime les contours.
    Local $iCond = StringInStr($sUpper, "Local $bSilhouetteChanged", 1)
    _ok($iCond > 0, "le composite haut calcule $bSilhouetteChanged")
    If $iCond = 0 Then Return
    Local $iCondEnd = StringInStr($sUpper, ")" & @CRLF, 1, 1, $iCond)
    If $iCondEnd = 0 Then $iCondEnd = StringInStr($sUpper, ")" & @LF, 1, 1, $iCond)
    Local $sCond = StringMid($sUpper, $iCond, $iCondEnd - $iCond + 1)
    Local $aColumns[5] = ["$g_aStudentCompositeArms[", "$g_aStudentCompositeHeadTurned[", _
            "$g_aStudentCompositeHeadBobY[", "$g_aStudentCompositeHeadOffsetX[", "$g_aStudentCompositeHeadOffsetY["]
    For $i = 0 To UBound($aColumns) - 1
        _ok(StringInStr($sCond, $aColumns[$i], 1) > 0, "silhouette : " & $aColumns[$i] & "] est lu")
    Next
    _ok(StringInStr($sUpper, "Student_MarkGlowsStale(", 1) > 0, "un changement de silhouette marque les contours perimes")

    ; La comparaison doit lire la cle AVANT qu'elle soit mise a jour.
    Local $iKeyWrite = StringInStr($sUpper, "$g_aStudentCompositeHeadTurned[$iIndex] = $bHeadTurned" & @CRLF, 1)
    If $iKeyWrite = 0 Then $iKeyWrite = StringInStr($sUpper, "$g_aStudentCompositeHeadTurned[$iIndex] = $bHeadTurned" & @LF, 1)
    _ok($iKeyWrite > $iCond, "la silhouette est comparee avant la mise a jour de la cle")

    ; 2. Le rendu passe par le recuit paresseux, jamais par les tableaux bruts.
    _ok(StringInStr($sDraw, "Student_GetFreshGlowBitmap(", 1) > 0, "Render_DrawStudentGlow passe par Student_GetFreshGlowBitmap")
    Local $aArrays[4] = ["$g_aStudentGlowBitmap[", "$g_aStudentActiveGlowBitmap[", _
            "$g_aStudentSelectableGlowBitmap[", "$g_aStudentAttackGlowBitmap["]
    For $i = 0 To UBound($aArrays) - 1
        _ok(StringInStr($sDraw, $aArrays[$i], 1) = 0, "Render_DrawStudentGlow ne lit pas " & $aArrays[$i] & "] directement")
    Next

    ; 3. Le contour d'attaque deja cuit mais perime est recuit a l'armement, pas
    ; repris tel quel.
    _ok(StringInStr($sAttack, "$STUDENT_GLOW_STALE_ATTACK", 1) > 0, "l'armement du contour d'attaque consulte son bit perime")
    _ok(StringInStr($sAttack, "Student_ClearGlowStale(", 1) > 0, "l'armement du contour d'attaque efface son bit perime")

    ; 4. Plus aucun recuit des contours en bloc dans le composite haut.
    _ok(StringInStr($sCache, "Student_RebuildGlowBitmaps(", 1) = 0, "Student_RebuildGlowBitmaps a disparu")
EndFunc

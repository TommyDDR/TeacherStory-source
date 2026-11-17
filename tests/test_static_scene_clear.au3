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
        ; Premier appel de dessin du corps, Perf_* mis a part. Il peut rendre
        ; une valeur (« Local $x = Appel( », issue #1193).
        Local $aCalls = StringRegExp($sDrawScene, "(?m)^\s+(?:Local \$\w+ = )?([A-Z]\w+)\(", 3)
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

    ; --- Couche statique et salle active reunies (issue #1193) ------------------
    ; Couloir vide, la frame blitte un seul bitmap « statique + salle active » a la
    ; place de la couche statique. Trois facons de casser l'image sans bruit :
    ;   - un acteur de couloir que le test « couloir vide » ignore : il n'est plus
    ;     dessine du tout, la salle active etant deja a l'ecran ;
    ;   - un bitmap reuni qui n'est pas refait avec la couche statique : la salle
    ;     affiche un decor perime ;
    ;   - un bitmap reuni qui n'est pas opaque : le blit en copie laisse des trous.
    Local $sStudents = _Test_StaticClearRead("RenderStudents.au3")
    Local $sCorridor = _Test_StaticClearFuncBody($sStudents, "Render_DrawSchoolCorridorActors")
    Local $sEmpty = _Test_StaticClearFuncBody($sStudents, "Render_IsSchoolCorridorEmpty")
    _ok($sCorridor <> "" And $sEmpty <> "", "les deux fonctions du couloir sont lisibles")
    Local $aInCorridor = StringRegExp($sCorridor, "(\w+_IsInCorridor)\(\)", 3)
    _ok(IsArray($aInCorridor) And UBound($aInCorridor) >= 3, "le couloir a ses acteurs (James, livreur, assistant)")
    If IsArray($aInCorridor) Then
        Local $sMissing = ""
        For $i = 0 To UBound($aInCorridor) - 1
            If StringInStr($sEmpty, $aInCorridor[$i] & "()", 1) = 0 Then $sMissing &= " " & $aInCorridor[$i]
        Next
        _eq($sMissing, "", "« couloir vide » teste chaque acteur que le couloir dessine")
    EndIf
    If $sDrawScene <> "" Then
        _ok(StringInStr($sDrawScene, "Render_DrawStaticScene(Render_IsSchoolCorridorEmpty())", 1) > 0, _
                "la scene ne demande le bitmap reuni que couloir vide")
        _ok(StringInStr($sDrawScene, "If Scene_IsSchool() And Not $bActiveRoomDrawn Then", 1) > 0, _
                "sans bitmap reuni, les acteurs de couloir et le calque de la salle sont dessines")
    EndIf
    If $sStatic <> "" Then
        _ok(StringInStr($sStatic, "$bWithActiveRoom And $g_bSchoolStaticMergedReady And $g_hSchoolStaticMergedBitmap <> 0", 1) > 0, _
                "le bitmap reuni n'est blitte que s'il est a jour")
        _ok(StringInStr($sStatic, "Return $bMerged", 1) > 0, "l'appelant sait si la salle active est deja a l'ecran")
    EndIf
    If $sRebuild <> "" Then
        Local $iStale = StringInStr($sRebuild, "$g_bSchoolStaticMergedReady = False", 1)
        Local $iFirstDraw = StringInStr($sRebuild, "_GDIPlus_GraphicsClear($g_tEngine[$ENGINE_STATIC_GFX]", 1)
        Local $iFresh = StringInStr($sRebuild, "$g_bSchoolStaticMergedReady = True", 1)
        _ok($iStale > 0 And $iStale < $iFirstDraw And $iFresh > $iFirstDraw, _
                "le bitmap reuni est perime des que la couche statique est retouchee, puis refait")
        ; Compose comme la frame : la statique (opaque) en copie, le calque par-dessus.
        Local $iCopy = StringInStr($sRebuild, "_GDIPlus_GraphicsSetCompositingMode($g_hSchoolStaticMergedGraphics, 1)", 1)
        Local $iStaticIn = StringInStr($sRebuild, "_GDIPlus_GraphicsDrawImageRect($g_hSchoolStaticMergedGraphics, $g_tEngine[$ENGINE_STATIC_BITMAP],", 1)
        Local $iOver = StringInStr($sRebuild, "_GDIPlus_GraphicsSetCompositingMode($g_hSchoolStaticMergedGraphics, 0)", 1)
        Local $iRoomIn = StringInStr($sRebuild, "_GDIPlus_GraphicsDrawImageRect($g_hSchoolStaticMergedGraphics, $g_hSchoolActiveRoomBitmap,", 1)
        _ok($iCopy > 0 And $iStaticIn > $iCopy And $iOver > $iStaticIn And $iRoomIn > $iOver, _
                "bitmap reuni : la couche statique en copie, puis le calque de la salle active par-dessus")
        ; Decor de rue cuit dans le calque de premier plan, APRES son contenu.
        Local $iFg = StringInStr($sRebuild, "Render_DrawRoomsForegroundFixedToGraphics($g_hSchoolForegroundGraphics,", 1)
        Local $iStreet = StringInStr($sRebuild, "Render_DrawRoomPlanOutsideFixedToGraphics($g_hSchoolForegroundGraphics,", 1)
        _ok($iFg > 0 And $iStreet > $iFg, "le decor de rue est cuit dans le calque de premier plan, apres son contenu")
    EndIf

    ; $BG_COLOR opaque : un alpha partiel laisserait passer la frame precedente.
    Local $aBg = StringRegExp($sMain, "(?m)^Global Const \$BG_COLOR = 0x([0-9A-Fa-f]{2})", 3)
    If @error Then
        _ok(False, "$BG_COLOR est declaree en ARGB dans main.au3")
    Else
        _eq(StringUpper($aBg[0]), "FF", "$BG_COLOR est parfaitement opaque")
    EndIf
EndFunc

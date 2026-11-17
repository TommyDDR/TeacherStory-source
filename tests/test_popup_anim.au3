#include-once
#include <GDIPlus.au3>
#include "_assert.au3"

; Calque de popup reutilise (issue #1193).
;
; Une popup dessinee en immediat refaisait tout son dessin a chaque frame. Tant
; que son contenu ne change pas, PopupAnim_ReuseLayer repose le calque tel quel.
; Ce qui casse sans bruit :
;
;   1. UNE REUTILISATION A TORT : un calque efface, un contenu different, une
;      autre cible ou un bitmap emprunte -- la popup affiche alors une image
;      perimee, ou rien.
;   2. UNE POPUP QUI S'EFFACE : reposer le calque doit compter comme « popup vue
;      cette frame », sinon PopupAnim_DrawExpiring la fait disparaitre en fondu
;      alors que l'appelant la demande toujours.
;   3. LE CABLAGE (lecture statique de src\) : chaque bulle de classe donne a
;      EndLayer la cle qu'elle a testee, et cette cle porte le texte et l'ancre ;
;      puis, pour TOUS les calques du jeu (HUD, bilan, choix de mission, XP,
;      grade), la meme regle sans le detail de la cle.
;
; PopupAnim.au3 lit l'etat du moteur et quatre fonctions de rendu, declares dans
; main.au3 (non incluable : il demarre le jeu). Ils sont bouchonnes ici, au plus
; juste -- a retirer si les vrais modules entrent un jour dans la suite.

Global Enum $ENGINE_DELTA_MS = 0, $ENGINE_LOGICAL_WIDTH, $ENGINE_LOGICAL_HEIGHT, $ENGINE_TEST_FIELDS
Global $g_tEngine[$ENGINE_TEST_FIELDS]
Global Const $POPUP_FADE_MS = 250
Global Const $POPUP_RISE_PX = 5
Global $g_iPopupBoundsX = 0
Global $g_iPopupBoundsY = 0
Global $g_iPopupBoundsW = 0
Global $g_iPopupBoundsH = 0
Global $g_hTestPopupFadeAttributes = 0

Func Render_CreateOffscreenBitmap($iWidth, $iHeight, ByRef $hGraphics, $iPixelFormat = $GDIP_PXF32PARGB)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $iPixelFormat)
    $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    Return $hBitmap
EndFunc

Func Render_ConfigurePixelArtGraphics($hGraphics, $bClear = True)
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    If $bClear Then _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
EndFunc

Func Render_RegisterDisposer($sDisposeFunc)
    Return $sDisposeFunc
EndFunc

Func Render_ApplyFadeImageAttributes($fAlpha)
    If $g_hTestPopupFadeAttributes = 0 Then $g_hTestPopupFadeAttributes = _GDIPlus_ImageAttributesCreate()
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($g_hTestPopupFadeAttributes, 0, True, $tMatrix)
    Return $g_hTestPopupFadeAttributes
EndFunc

#include "..\src\PopupAnim.au3"

; Dessine une popup de test (un aplat de $iArgb) entre BeginLayer et EndLayer.
Func _Test_PopupDraw($hTarget, $sId, $iArgb, $sKey)
    Local $hLayer = PopupAnim_BeginLayer($hTarget, $sId)
    Local $hBrush = _GDIPlus_BrushCreateSolid($iArgb)
    _GDIPlus_GraphicsFillRect($hLayer, 10, 10, 40, 20, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    $g_iPopupBoundsX = 10
    $g_iPopupBoundsY = 10
    $g_iPopupBoundsW = 40
    $g_iPopupBoundsH = 20
    PopupAnim_EndLayer($hTarget, $sId, False, $sKey)
EndFunc

; Couleur du centre de l'aplat dans le CALQUE de la popup (0 si elle n'existe pas).
Func _Test_PopupLayerPixel($sId)
    Local $i = PopupAnim__Find($sId)
    If $i < 0 Or $g_aPopupAnim[$i][$PA_BMP] = 0 Then Return 0
    Return _GDIPlus_BitmapGetPixel($g_aPopupAnim[$i][$PA_BMP], 30, 20)
EndFunc

Func _Test_PopupFuncBody($sSource, $sFunc)
    Local $iStart = StringInStr($sSource, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSource, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSource, $iStart, $iEnd - $iStart)
EndFunc

Func Test_PopupAnim()
    _Test_Section("Calque de popup reutilise (#1193)")
    _GDIPlus_Startup()
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = 120
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = 80
    $g_tEngine[$ENGINE_DELTA_MS] = 10
    PopupAnim_Reset()

    Local $hTargetGfx = 0, $hOtherGfx = 0
    Local $hTargetBmp = Render_CreateOffscreenBitmap(120, 80, $hTargetGfx)
    Local $hOtherBmp = Render_CreateOffscreenBitmap(120, 80, $hOtherGfx)
    Local Const $RED = 0xFFFF0000, $BLUE = 0xFF0000FF

    ; --- 1. Reutilisation, et seulement a bon escient -------------------------
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "say", "bonjour|10|10", False), "aucun calque : rien a reutiliser")
    _Test_PopupDraw($hTargetGfx, "say", $RED, "bonjour|10|10")
    _eq(Hex(_Test_PopupLayerPixel("say"), 8), Hex($RED, 8), "le calque porte le dessin")
    PopupAnim_EndFrame()

    _ok(PopupAnim_ReuseLayer($hTargetGfx, "say", "bonjour|10|10", False), "meme contenu : le calque est reutilise")
    _eq(Hex(_Test_PopupLayerPixel("say"), 8), Hex($RED, 8), "reutiliser n'efface pas le calque")
    PopupAnim_EndFrame()

    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "say", "au revoir|10|10", False), "autre texte : pas de reutilisation")
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "say", "bonjour|12|10", False), "autre ancre : pas de reutilisation")
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "say", "", False), "cle vide : jamais de reutilisation")
    _ok(Not PopupAnim_ReuseLayer($hOtherGfx, "say", "bonjour|10|10", False), "autre cible : pas de reutilisation")
    _ok(Not PopupAnim_ReuseLayer(0, "say", "bonjour|10|10", False), "cible nulle : pas de reutilisation")
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "autre", "bonjour|10|10", False), "autre popup : pas de reutilisation")

    ; Nouveau dessin : la cle suit le contenu.
    _Test_PopupDraw($hTargetGfx, "say", $BLUE, "au revoir|10|10")
    _eq(Hex(_Test_PopupLayerPixel("say"), 8), Hex($BLUE, 8), "le calque est redessine")
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "say", "bonjour|10|10", False), "l'ancienne cle ne vaut plus")
    _ok(PopupAnim_ReuseLayer($hTargetGfx, "say", "au revoir|10|10", False), "la nouvelle cle est reutilisable")

    ; Calque efface et pas encore referme : il ne porte plus son contenu.
    PopupAnim_BeginLayer($hTargetGfx, "say")
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "say", "au revoir|10|10", False), "calque efface : pas de reutilisation")
    ; Referme sans cle : redessine a chaque frame, comme avant.
    PopupAnim_EndLayer($hTargetGfx, "say", False)
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "say", "au revoir|10|10", False), "calque sans cle : pas de reutilisation")

    ; Un bitmap emprunte n'est pas un calque.
    PopupAnim_BlitBitmap($hTargetGfx, "cache", $hOtherBmp, 5, 5, False)
    _ok(Not PopupAnim_ReuseLayer($hTargetGfx, "cache", "k", False), "bitmap emprunte : pas de reutilisation")

    ; --- 2. Reposer le calque garde la popup a l'ecran -------------------------
    PopupAnim_Reset()
    _Test_PopupDraw($hTargetGfx, "say", $RED, "k")
    PopupAnim_DrawExpiring($hTargetGfx)
    PopupAnim_EndFrame()
    Local $iEntry = PopupAnim__Find("say")
    For $iFrame = 1 To 40
        PopupAnim_ReuseLayer($hTargetGfx, "say", "k", False)
        PopupAnim_DrawExpiring($hTargetGfx)
        PopupAnim_EndFrame()
    Next
    $iEntry = PopupAnim__Find("say")
    _ok($iEntry >= 0, "popup reposee 40 frames : toujours la")
    If $iEntry >= 0 Then
        _eq($g_aPopupAnim[$iEntry][$PA_STATE], $PA_STATE_VISIBLE, "popup reposee : son fondu d'apparition va a son terme")
        ; A pleine opacite, la cible recoit l'aplat du calque.
        _eq(Hex(_GDIPlus_BitmapGetPixel($hTargetBmp, 30, 20), 8), Hex($RED, 8), "popup reposee : composee dans la cible")
    EndIf
    ; L'appelant cesse de la demander : elle part en fondu, puis disparait.
    For $iFrame = 1 To 5
        PopupAnim_DrawExpiring($hTargetGfx)
        PopupAnim_EndFrame()
    Next
    $iEntry = PopupAnim__Find("say")
    _ok($iEntry >= 0 And $g_aPopupAnim[$iEntry][$PA_STATE] = $PA_STATE_DISAPPEARING, "popup plus demandee : fondu de sortie")
    ; Redemandee pendant sa sortie, avec le meme contenu : le calque sert encore.
    _ok(PopupAnim_ReuseLayer($hTargetGfx, "say", "k", False), "redemandee pendant sa sortie : calque reutilise")
    _eq($g_aPopupAnim[PopupAnim__Find("say")][$PA_STATE], $PA_STATE_APPEARING, "redemandee pendant sa sortie : elle reapparait")
    PopupAnim_EndFrame()
    For $iFrame = 1 To 40
        PopupAnim_DrawExpiring($hTargetGfx)
        PopupAnim_EndFrame()
    Next
    _eq(PopupAnim__Find("say"), -1, "popup plus demandee : retiree apres son fondu")

    PopupAnim_Reset()
    _GDIPlus_GraphicsDispose($hTargetGfx)
    _GDIPlus_GraphicsDispose($hOtherGfx)
    _GDIPlus_BitmapDispose($hTargetBmp)
    _GDIPlus_BitmapDispose($hOtherBmp)
    If $g_hTestPopupFadeAttributes <> 0 Then _GDIPlus_ImageAttributesDispose($g_hTestPopupFadeAttributes)
    $g_hTestPopupFadeAttributes = 0
    _GDIPlus_Shutdown()

    ; --- 3. Le cablage ------------------------------------------------------------
    ; [fichier, fonction, id du calque, variable du texte]
    Local $aSites[5][4] = [ _
            ["TeacherCutscene.au3", "TeacherCutscene_DrawOverlays", "teacher_say", "$g_sTeacherCutsceneSayText"], _
            ["StudentSay.au3", "StudentSay_Draw", "student_say", "$g_sStudentSayText"], _
            ["StudentAttacksLogic.au3", "StudentAttacks_DrawPopupOverlay", "student_attack", "$g_sAttackPopupName"], _
            ["TurnEndWarning.au3", "TurnEndWarning_DrawOverlay", "turn_end_warning", "$sContent"], _
            ["LowSelfControlWarning.au3", "LowSelfControlWarning_DrawOverlay", "low_self_control_warning", "$sContent"]]
    For $i = 0 To UBound($aSites) - 1
        Local $sBody = _Test_PopupFuncBody(FileRead(@ScriptDir & "\..\src\" & $aSites[$i][0]), $aSites[$i][1])
        Local $sId = $aSites[$i][2]
        _ok($sBody <> "", $sId & " : la fonction est lisible")
        If $sBody = "" Then ContinueLoop
        ; La cle testee par ReuseLayer est celle que pose EndLayer.
        Local $aReuse = StringRegExp($sBody, 'PopupAnim_ReuseLayer\(\$hGraphics, "' & $sId & '", (\$\w+), False\)', 3)
        Local $aEnd = StringRegExp($sBody, 'PopupAnim_EndLayer\(\$hGraphics, "' & $sId & '", False, (\$\w+)\)', 3)
        _ok(IsArray($aReuse) And IsArray($aEnd), $sId & " : la bulle teste sa cle et la pose")
        If Not IsArray($aReuse) Or Not IsArray($aEnd) Then ContinueLoop
        _eq($aEnd[0], $aReuse[0], $sId & " : la cle posee est la cle testee")
        ; La cle porte le texte et l'ancre : c'est ce qui change le dessin.
        Local $aKey = StringRegExp($sBody, '(?s)Local \' & $aReuse[0] & ' = (.*?)\R\s*If ', 3)
        _ok(IsArray($aKey), $sId & " : la cle est construite avant le test")
        If IsArray($aKey) Then
            _ok(StringInStr($aKey[0], $aSites[$i][3], 1) > 0, $sId & " : la cle porte le texte")
            _ok(StringInStr($aKey[0], "$iAnchorX", 1) > 0, $sId & " : la cle porte l'ancre")
        EndIf
        ; Le test precede le dessin, sinon il ne sert a rien.
        _ok(StringInStr($sBody, "PopupAnim_ReuseLayer(", 1) < StringInStr($sBody, "PopupAnim_BeginLayer(", 1), _
                $sId & " : la cle est testee avant de redessiner")
    Next

    ; Regle generale : TOUT calque de popup du jeu donne sa cle de contenu, et la
    ; cle qu'il pose est celle qu'il a testee -- meme popup, meme cle, meme nature
    ; (HUD ou non). Un nouveau calque sans cle redessinerait sa popup a chaque
    ; frame ; une cle posee qui n'est pas la cle testee ne serait jamais
    ; reutilisee, ou le serait a tort.
    Local $iLayers = 0, $sNoKey = "", $sNoReuse = ""
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\src\*.au3")
    If $hSearch <> -1 Then
        While True
            Local $sFile = FileFindNextFile($hSearch)
            If @error Then ExitLoop
            If $sFile = "PopupAnim.au3" Then ContinueLoop
            Local $sSource = FileRead(@ScriptDir & "\..\src\" & $sFile)
            StringReplace($sSource, "PopupAnim_EndLayer(", "", 0, 1)
            Local $iEnds = @extended
            If $iEnds = 0 Then ContinueLoop
            ; [cible, id, nature, cle] de chaque EndLayer qui pose une cle.
            Local $aKeyed = StringRegExp($sSource, 'PopupAnim_EndLayer\((\$\w+), ("[^"]+"|\$\w+), (True|False), (\$\w+)\)', 4)
            Local $iKeyed = (IsArray($aKeyed) ? UBound($aKeyed) : 0)
            If $iKeyed <> $iEnds Then $sNoKey &= " " & $sFile & "(" & $iKeyed & "/" & $iEnds & ")"
            For $k = 0 To $iKeyed - 1
                Local $aOne = $aKeyed[$k]
                $iLayers += 1
                Local $sReuse = "PopupAnim_ReuseLayer($hGraphics, " & $aOne[2] & ", " & $aOne[4] & ", " & $aOne[3] & ")"
                If StringInStr($sSource, $sReuse, 1) = 0 Then $sNoReuse &= " " & $sFile & ":" & $aOne[2]
            Next
        WEnd
        FileClose($hSearch)
    EndIf
    _ok($iLayers >= 19, "les calques de popup du jeu sont lisibles (" & $iLayers & ")")
    _eq($sNoKey, "", "chaque calque de popup pose une cle de contenu")
    _eq($sNoReuse, "", "chaque cle posee est testee, pour la meme popup et la meme nature")
EndFunc

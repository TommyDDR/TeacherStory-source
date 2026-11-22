#include-once
#include <GDIPlus.au3>

; ============================================================================
; Mallette de James (issue #1199)
; ----------------------------------------------------------------------------
; Teacher.setSuitcase(b) de l'original : le matin, James arrive en classe la
; mallette a la main (calque « _case » de ses clips) ; arrive au bureau, il la
; pose (setSuitcase(false) et SBANK.drop01().play(0.2)) et elle apparait sur le
; bureau (meuble « case », lib.Case : fl_visible = !b). L'apres-midi, elle est
; deja sur le bureau.
;
; En main : la feuille superposee assets/images/james/james_case.png (generee
; par tools\build_james_sheet.au3), meme disposition que la feuille de James,
; qui ne porte que la mallette et ce qui la couvre (la main). Elle est posee
; sur la case dessinee de James, miroir et fondu compris.
;
; Sur le bureau : deco_mallette.png (case-sol.png du .fla), dessinee avec le
; groupe du bureau de la salle active, dans son tri de profondeur. Les
; fournitures du bureau (deco_stuff-desktop.png) sont fournitures-prof.png de
; l'original, sans la mallette : seuls ses papiers depassent dessous (issue
; #1413).
; ============================================================================

Global Const $SUITCASE_SHEET_PATH = "assets/images/james/james_case.png"

; Place sur le bureau, en unites monde depuis le coin de la salle. L'original
; pose le meuble en Iso(DESK.x, DESK.y - 1), xr 0.3, yr 0, addFurnMc(-10, -11),
; le bitmap a (-7, -7) dans son symbole ; la corbeille, en Iso(DESK.x + 1,
; DESK.y - 1), addFurnMc(0, 1), bitmap a (-7, -15), est dessinee par le jeu a
; (128, 117) : la mallette tombe 20 px a gauche et 16 px plus haut.
Global Const $SUITCASE_DESK_X = 108
Global Const $SUITCASE_DESK_Y = 101

Global $g_bTeacherSuitcaseCarried = False
Global $g_hTeacherSuitcaseSheet = 0
Global $g_hTeacherSuitcaseFlip = 0
Global $g_bTeacherSuitcaseLoadTried = False

Func TeacherSuitcase_IsCarried()
    Return $g_bTeacherSuitcaseCarried
EndFunc

; teacher.setSuitcase(b).
Func TeacherSuitcase_Set($bCarried)
    $g_bTeacherSuitcaseCarried = ($bCarried ? True : False)
EndFunc

; Cible des $TCS_CALL : setSuitcase($iCarried <> 0).
Func TeacherSuitcase_CbSet($iCarried = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TeacherSuitcase_Set(Int($iCarried) <> 0)
EndFunc

; Au bureau : teacher.setSuitcase(false); SBANK.drop01().play(0.2).
Func TeacherSuitcase_CbDrop($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TeacherSuitcase_Set(False)
    Sound_PlaySfxEx($SKS_SFX_DROP_01, $ARRIVAL_SUITCASE_DROP_VOLUME)
EndFunc

;--- Rendu -------------------------------------------------------------------

; Feuille superposee et son miroir, charges au premier besoin (un seul essai).
Func TeacherSuitcase_EnsureSheet()
    If $g_bTeacherSuitcaseLoadTried Then Return ($g_hTeacherSuitcaseSheet <> 0)
    $g_bTeacherSuitcaseLoadTried = True
    $g_hTeacherSuitcaseSheet = Render_LoadImage($SUITCASE_SHEET_PATH)
    If $g_hTeacherSuitcaseSheet = 0 Then Return False
    $g_hTeacherSuitcaseFlip = Render_CreateMirroredSpriteSheet($g_hTeacherSuitcaseSheet, $JAMES_CELL_WIDTH, $JAMES_CELL_HEIGHT)
    Render_RegisterDisposer("TeacherSuitcase_DisposeSheets")
    Return True
EndFunc

Func TeacherSuitcase_DisposeSheets()
    If $g_hTeacherSuitcaseSheet <> 0 Then _GDIPlus_ImageDispose($g_hTeacherSuitcaseSheet)
    If $g_hTeacherSuitcaseFlip <> 0 Then _GDIPlus_ImageDispose($g_hTeacherSuitcaseFlip)
    $g_hTeacherSuitcaseSheet = 0
    $g_hTeacherSuitcaseFlip = 0
    $g_bTeacherSuitcaseLoadTried = False
EndFunc

; Mallette en main, posee sur la case de James qui vient d'etre dessinee :
; meme case source ($iSrcX/$iSrcY, case parlante comprise), meme destination.
Func TeacherSuitcase_DrawInHand($iSrcX, $iSrcY, $iDstX, $iDstY, $iDstW, $iDstH, $bFlipX, $fAlpha)
    If Not $g_bTeacherSuitcaseCarried Then Return
    If Not TeacherSuitcase_EnsureSheet() Then Return
    Local $hSheet = $g_hTeacherSuitcaseSheet
    If $bFlipX And $g_hTeacherSuitcaseFlip <> 0 Then $hSheet = $g_hTeacherSuitcaseFlip
    Local $hAttributes = 0
    ; Handle partage (issue #737), ne pas disposer.
    If $fAlpha < 0.995 Then $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hSheet, $iSrcX, $iSrcY, $JAMES_CELL_WIDTH, $JAMES_CELL_HEIGHT, _
            $iDstX, $iDstY, $iDstW, $iDstH, $hAttributes)
EndFunc

; Mallette sur le bureau de la salle active (groupe du bureau, tri de profondeur).
Func TeacherSuitcase_DrawOnDesk($hGraphics, $iRoomX, $iRoomY)
    If $g_bTeacherSuitcaseCarried Then Return
    Render_DrawDecorGroupAsset($hGraphics, $ASSET_DESK_SUITCASE, $iRoomX + $SUITCASE_DESK_X, $iRoomY + $SUITCASE_DESK_Y, True)
EndFunc

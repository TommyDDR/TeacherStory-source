#include-once

; === Menu de personnalisation de la deco (scene Home) =======================
;
; Bouton "Personnaliser la deco" en haut a gauche de la scene Home. Un clic
; ouvre / ferme la liste des elements de deco ; un clic sur un element fait
; defiler sa frame (cf. HomeDeco_Cycle). Une ligne "> Couleur" ouvre le
; nuancier de son element.

; Type de ligne du menu.
Global Const $HOMEDECO_ROW_HEADER = 0
Global Const $HOMEDECO_ROW_CATEGORY = 1
Global Const $HOMEDECO_ROW_COLOR = 2

; Taille de police (petite police bitmap).
Global Const $HOMEDECO_MENU_TEXT_SIZE = 1

; Definition des lignes (de haut en bas). La premiere est l'en-tete cliquable
; qui ouvre / ferme le reste. On stocke les CLES L10n (pas le texte) : le libelle
; affiche est resolu au rendu via HomeDecoMenu_RowLabel (L10n_Init a deja tourne).
; Chaque ligne "> Couleur" suit immediatement sa categorie (cf.
; HomeDecoMenu_GetColorRowCategory) ; canape et murs exterieurs ont la leur
; depuis l'issue #1378 (colors="true" dans le XML de l'original).
Global $g_aHomeDecoMenuRowKey[18] = [ _
    "CustomizeHome", _
    "Cust_roomWall", "Color", _
    "Cust_roomGround", "Color", _
    "Cust_bathWall", "Color", _
    "Cust_bathGround", "Color", _
    "Cust_bath", _
    "Cust_sink", _
    "Cust_wc", _
    "Cust_base", "Color", _
    "Cust_smallTable", _
    "Cust_sofa", "Color", _
    "Cust_bed"]

Global $g_aHomeDecoMenuRowKind[18] = [ _
    $HOMEDECO_ROW_HEADER, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY, _
    $HOMEDECO_ROW_CATEGORY, $HOMEDECO_ROW_COLOR, _
    $HOMEDECO_ROW_CATEGORY]

Global $g_aHomeDecoMenuRowCat[18] = [ _
    -1, _
    $HOMEDECO_MUR_CHAMBRE, -1, _
    $HOMEDECO_SOL_CHAMBRE, -1, _
    $HOMEDECO_MUR_SDB, -1, _
    $HOMEDECO_SOL_SDB, -1, _
    $HOMEDECO_BAIGNOIRE, _
    $HOMEDECO_LAVABO, _
    $HOMEDECO_WC, _
    $HOMEDECO_MUR_EXT, -1, _
    $HOMEDECO_TABLE_BASSE, _
    $HOMEDECO_CANAPE, -1, _
    $HOMEDECO_LIT]

; Opacite d'une ligne inactive (HomeCustomizer : `bt.isActive() ? 1 : 0.3`).
Global Const $HOMEDECO_ROW_INACTIVE_ALPHA = 0.3

; Verrou d'actions (setLockActions de l'original appelle homeCustomizer.lock()) :
; tout le menu est inerte et a 20 % d'opacite, ouvert ou ferme, tant que les
; actions sont bloquees (cadre ou dessin affiche, cinematique...).
Global Const $HOMEDECO_MENU_LOCK_ALPHA = 0.2

Func HomeDecoMenu_IsLocked()
    Return ActionLock_IsOn()
EndFunc


; Libelle affiche d'une ligne, localise au moment du rendu. Les lignes "Couleur"
; sont prefixees "> " comme dans la maquette d'origine.
Func HomeDecoMenu_RowLabel($iRow)
    Local $sText = L10n_Get($g_aHomeDecoMenuRowKey[$iRow])
    If $g_aHomeDecoMenuRowKind[$iRow] = $HOMEDECO_ROW_COLOR Then
        Return "> " & $sText
    EndIf
    Return $sText
EndFunc

Global $g_bHomeDecoMenuOpen = False
; Le menu est-il ouvert ? Le chrono et son bouton sont caches tant qu'il l'est
; (globalTimer.wrapper.visible = !open).
Func HomeDecoMenu_IsOpen()
    Return $g_bHomeDecoMenuOpen
EndFunc

Global $g_iHomeDecoMenuWidth = 0
Global $g_iHomeDecoMenuRowH = 0

; Fondu d'apparition / disparition de la partie depliee (issue #646). L'en-tete
; reste toujours opaque (c'est le bouton de bascule) ; seules les lignes depliees
; + le nuancier fondent. $g_fHomeDecoMenuFade est l'opacite courante (0..1), qui
; converge chaque frame vers 1 (menu ouvert) ou 0 (ferme) en $HOMEDECO_MENU_FADE_MS.
Global Const $HOMEDECO_MENU_FADE_MS = 100
Global $g_fHomeDecoMenuFade = 0.0

; Les lignes depliees restent rendues tant que le fondu n'est pas termine : sinon
; elles disparaitraient d'un coup a la fermeture au lieu de fondre. "Deplie" =
; ouvert OU fondu en cours.
Func HomeDecoMenu_IsExpanded()
    Return $g_bHomeDecoMenuOpen Or $g_fHomeDecoMenuFade > 0.001
EndFunc

; Fait converger le fondu vers sa cible (1 ouvert, 0 ferme) pour la frame courante.
; Une bascule pendant l'anim inverse simplement la course (pas de saut).
Func HomeDecoMenu_AdvanceFade()
    Local $fTarget = $g_bHomeDecoMenuOpen ? 1.0 : 0.0
    If $g_fHomeDecoMenuFade = $fTarget Then
        Return
    EndIf
    Local $fStep = $g_tEngine[$ENGINE_DELTA_MS] / $HOMEDECO_MENU_FADE_MS
    If $g_fHomeDecoMenuFade < $fTarget Then
        $g_fHomeDecoMenuFade += $fStep
        If $g_fHomeDecoMenuFade > 1.0 Then $g_fHomeDecoMenuFade = 1.0
    Else
        $g_fHomeDecoMenuFade -= $fStep
        If $g_fHomeDecoMenuFade < 0.0 Then $g_fHomeDecoMenuFade = 0.0
    EndIf
EndFunc

; === Nuancier (color picker) ================================================
; Au clic sur une ligne "> Couleur", un nuancier s'affiche en haut de l'ecran :
; 36 colonnes (teinte 0->360) x 4 lignes (luminosite 50%->10%), saturation fixe.
; Une case blanche collee sous le coin bas-gauche retire la teinte. Le nuancier
; reste ouvert jusqu'a ce que le joueur reclique la meme ligne "> Couleur", en
; choisisse une autre (la cible change) ou clique un autre element du menu.
Global Const $HOMEDECO_PICKER_COLS = 36
Global Const $HOMEDECO_PICKER_ROWS = 4
Global Const $HOMEDECO_PICKER_CELL = 10 ; taille d'une case (unites game-view)
Global Const $HOMEDECO_PICKER_MARGIN = 10 ; marge depuis le bord haut de l'ecran
Global Const $HOMEDECO_PICKER_SAT = 1.0 ; saturation constante
Global Const $HOMEDECO_PICKER_L_TOP = 50 ; luminosite (%) de la 1ere ligne
Global Const $HOMEDECO_PICKER_L_BOTTOM = 10 ; luminosite (%) de la derniere ligne

; Categorie dont on edite la couleur (-1 = nuancier ferme).
Global $g_iHomeDecoPickerCategory = -1

; Cache de rendu du menu + nuancier : on dessine dans un bitmap (taille game-view)
; que l'on ne reconstruit que lorsque la cle d'etat change (ouverture, survol,
; selection, couleurs appliquees). Le reste du temps on se contente de le
; reblitter. Cf. HomeDecoMenu_BuildCacheKey / RenderOutGameUi_DrawCachedLayer.
Global $g_hHomeDecoCacheBmp = 0
Global $g_hHomeDecoCacheGfx = 0
Global $g_sHomeDecoCacheKey = ""

; Calcule (une seule fois) la largeur du menu et la hauteur de ligne a partir
; de la mesure des libelles.
Func HomeDecoMenu_EnsureMetrics($hGfx)
    If $g_iHomeDecoMenuRowH > 0 Then
        Return
    EndIf
    Local $iMaxW = 0
    Local $iTextH = 0
    For $i = 0 To UBound($g_aHomeDecoMenuRowKey) - 1
        Local $aMeasure = Render_MeasureSmallText($hGfx, HomeDecoMenu_RowLabel($i), $HOMEDECO_MENU_TEXT_SIZE)
        If IsArray($aMeasure) Then
            If $aMeasure[0] > $iMaxW Then
                $iMaxW = $aMeasure[0]
            EndIf
            If $aMeasure[1] > $iTextH Then
                $iTextH = $aMeasure[1]
            EndIf
        EndIf
    Next
    If $iTextH <= 0 Then
        $iTextH = Render_ScaledOffset(7)
    EndIf
    $g_iHomeDecoMenuRowH = $iTextH - 3
    $g_iHomeDecoMenuWidth = $iMaxW + Render_ScaledOffset(8)
EndFunc

; $iPos = position d'AFFICHAGE (0 = en-tete, puis lignes visibles compactees),
; et non l'index absolu de ligne : les lignes cachees ne laissent pas de trou.
Func HomeDecoMenu_GetRowRect($iPos, ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    $iW = $g_iHomeDecoMenuWidth
    $iH = $g_iHomeDecoMenuRowH
    ; Ancre en haut a droite de la game view. On utilise la constante
    ; $GAME_VIEW_WIDTH (et non $ENGINE_LOGICAL_WIDTH) : c'est l'espace stable
    ; dans lequel la scene home est rendue ET dans lequel les coordonnees souris
    ; sont converties (RenderOutGameUi_ScreenToGamePoint). $ENGINE_LOGICAL_WIDTH
    ; est restaure a une autre valeur apres le rendu de la game view, donc il
    ; differe entre le rendu et le clic.
    $iX = $GAME_VIEW_WIDTH - $iW - Render_ScaledOffset(2)
    $iY = Render_ScaledOffset(2) + $iPos * $g_iHomeDecoMenuRowH
EndFunc

; $iPos = position d'affichage (cf. HomeDecoMenu_GetRowRect).
Func HomeDecoMenu_IsPointInRow($iMouseX, $iMouseY, $iPos)
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    HomeDecoMenu_GetRowRect($iPos, $iX, $iY, $iW, $iH)
    ; Bornes mi-ouvertes (< sur les bords bas/droit) : deux lignes adjacentes ne
    ; se chevauchent jamais sur la ligne de separation. Sinon, au passage d'une
    ; ligne a l'autre, le survol peut etre capture sur les deux lignes a la fois
    ; et rester fige dans le cache (la cle de survol ne changeant plus ensuite).
    Return HitTest_PointInRectWH($iMouseX, $iMouseY, $iX, $iY, $iW, $iH)
EndFunc

; Une ligne est-elle AFFICHEE dans le menu ? Comme l'original, qui ne cree que
; les boutons utiles : l'en-tete toujours, une categorie si elle propose plus
; d'une frame, une ligne "> Couleur" seulement une fois la couleur de son
; element debloquee (allowColors, issue #1378). Une ligne "> Couleur" affichee
; peut etre inactive (cf. HomeDecoMenu_IsRowEnabled).
Func HomeDecoMenu_IsRowVisible($iRow)
    Local $iKind = $g_aHomeDecoMenuRowKind[$iRow]
    If $iKind = $HOMEDECO_ROW_HEADER Then
        Return True
    ElseIf $iKind = $HOMEDECO_ROW_CATEGORY Then
        Return HomeUnlocks_HasUnlockedVariantBeyondBase($g_aHomeDecoMenuRowCat[$iRow])
    ElseIf $iKind = $HOMEDECO_ROW_COLOR Then
        Return HomeUnlocks_IsColorUnlocked(HomeDecoMenu_GetColorRowCategory($iRow))
    EndIf
    Return False
EndFunc

; Indices absolus des lignes affichees, dans l'ordre d'affichage (compacte). La
; premiere est toujours l'en-tete. Non deplie : uniquement l'en-tete.
; $bExpanded = Default -> deplie si ouvert OU fondu en cours (rendu/survol). Le
; clic passe False (etat ouvert seul) pour ne cibler que l'en-tete en fermeture.
Func HomeDecoMenu_GetVisibleRows($bExpanded = Default)
    If $bExpanded = Default Then
        $bExpanded = HomeDecoMenu_IsExpanded()
    EndIf
    Local $aRows[UBound($g_aHomeDecoMenuRowKey)]
    $aRows[0] = 0
    Local $iN = 1
    If $bExpanded Then
        For $i = 1 To UBound($g_aHomeDecoMenuRowKey) - 1
            If HomeDecoMenu_IsRowVisible($i) Then
                $aRows[$iN] = $i
                $iN += 1
            EndIf
        Next
    EndIf
    ReDim $aRows[$iN]
    Return $aRows
EndFunc

Func HomeDecoMenu_Render($hGfx)
    If Not Scene_IsHome() Then
        Return
    EndIf

    ; Le nuancier ne survit pas a la fermeture du menu.
    If Not $g_bHomeDecoMenuOpen Then
        $g_iHomeDecoPickerCategory = -1
    EndIf

    HomeDecoMenu_AdvanceFade()

    ; Sans cache disponible, on dessine directement (chemin de secours, sans fondu).
    If Not HomeDecoMenu_EnsureCache() Then
        HomeDecoMenu_EnsureMetrics($hGfx)
        HomeDecoMenu_RenderContent($hGfx)
        Return
    EndIf

    HomeDecoMenu_EnsureMetrics($g_hHomeDecoCacheGfx)

    ; Reconstruction du cache uniquement quand l'etat (cle) change. Le fondu
    ; n'entre pas dans la cle (seul l'alpha du blit varie chaque frame) : le cache
    ; contient toujours l'en-tete + la partie depliee tant qu'elle est visible.
    Local $sKey = HomeDecoMenu_BuildCacheKey()
    If $sKey <> $g_sHomeDecoCacheKey Then
        _GDIPlus_GraphicsClear($g_hHomeDecoCacheGfx, 0x00000000)
        HomeDecoMenu_RenderContent($g_hHomeDecoCacheGfx, True)
        $g_sHomeDecoCacheKey = $sKey
    EndIf

    ; Partie depliee : blit du cache a l'opacite du fondu (x 0.2 sous verrou).
    ; L'en-tete est ensuite redessine par-dessus, sans fondu.
    Local $fLockAlpha = HomeDecoMenu_IsLocked() ? $HOMEDECO_MENU_LOCK_ALPHA : 1.0
    Local $fBlitAlpha = $g_fHomeDecoMenuFade * $fLockAlpha
    If $fBlitAlpha >= 0.997 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hHomeDecoCacheBmp, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
    ElseIf $fBlitAlpha > 0.003 Then
        Local $hAttr = Render_ApplyFadeImageAttributes($fBlitAlpha)
        If $hAttr = 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hHomeDecoCacheBmp, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_hHomeDecoCacheBmp, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, _
                    0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hAttr)
        EndIf
    EndIf

    ; En-tete au-dessus du blit (couvre l'en-tete attenue du cache).
    HomeDecoMenu_DrawRow($hGfx, 0, 0, $fLockAlpha)
EndFunc

; Dessine le contenu (lignes + nuancier) sur le graphique fourni (cache ou direct).
; $bSkipHeader = True dans le cache : l'en-tete y est omis car redessine opaque
; par-dessus le blit attenue (sinon son fond semi-transparent serait cumule deux
; fois). En chemin de secours (dessin direct), l'en-tete est inclus.
Func HomeDecoMenu_RenderContent($hGfx, $bSkipHeader = False)
    Local $aRows = HomeDecoMenu_GetVisibleRows()
    For $iPos = 0 To UBound($aRows) - 1
        If $bSkipHeader And $iPos = 0 Then
            ContinueLoop
        EndIf
        HomeDecoMenu_DrawRow($hGfx, $iPos, $aRows[$iPos])
    Next
    HomeDecoColorPicker_Render($hGfx)
EndFunc

; Position d'affichage de la ligne actuellement survolee (-1 si aucune).
Func HomeDecoMenu_GetHoveredRow()
    ; Souris dans le repere de la zone de jeu (issue #1127) : le menu est en
    ; haut a droite de la zone de jeu, le bandeau superieur ne doit pas le survoler.
    Local $iMouseX = 0, $iMouseY = 0
    ; Menu verrouille : aucun survol (mouseEnabled = false).
    If HomeDecoMenu_IsLocked() Then
        Return -1
    EndIf
    If Not Input_GetGameMousePoint($iMouseX, $iMouseY) Then
        Return -1
    EndIf
    Local $aRows = HomeDecoMenu_GetVisibleRows()
    For $iPos = 0 To UBound($aRows) - 1
        If HomeDecoMenu_IsPointInRow($iMouseX, $iMouseY, $iPos) Then
            Return $iPos
        EndIf
    Next
    Return -1
EndFunc

; Cle d'invalidation : tout ce qui change l'apparence du menu + nuancier.
Func HomeDecoMenu_BuildCacheKey()
    ; Le compteur de missions terminees pilote l'etat verrouille/grise des lignes.
    Local $sKey = "deco|" & ($g_bHomeDecoMenuOpen ? 1 : 0) & "|lk" & (HomeDecoMenu_IsLocked() ? 1 : 0) & "|hr" & HomeDecoMenu_GetHoveredRow() & "|pc" & $g_iHomeDecoPickerCategory & "|mc" & Save_GetCompletedMissionCount()
    ; La frame courante pilote l'etat actif des lignes "> Couleur" (teintable ?).
    For $i = 0 To $HOMEDECO_COUNT - 1
        $sKey &= "|" & HomeDeco_GetColor($i) & "/" & HomeDeco_GetFrame($i)
    Next
    Local $iHovCol = -1, $iHovRow = -1, $bHovWhite = False
    HomeDecoColorPicker_GetHoveredCell($iHovCol, $iHovRow, $bHovWhite)
    $sKey &= "|h" & $iHovCol & "," & $iHovRow & "," & ($bHovWhite ? 1 : 0)
    Return $sKey
EndFunc

; (Re)cree le bitmap de cache (taille game-view, fixe). Renvoie False si la
; creation echoue (le rendu retombe alors sur un dessin direct).
Func HomeDecoMenu_EnsureCache()
    If $g_hHomeDecoCacheBmp <> 0 And $g_hHomeDecoCacheGfx <> 0 Then
        Return True
    EndIf
    HomeDecoMenu_DisposeCache()

    $g_hHomeDecoCacheBmp = Render_CreateOffscreenBitmap($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $g_hHomeDecoCacheGfx)
    If $g_hHomeDecoCacheBmp = 0 Then
        Return False
    EndIf

    ; Sous-ensemble de modes (pas d'InterpolationMode) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetSmoothingMode($g_hHomeDecoCacheGfx, 0)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hHomeDecoCacheGfx, 2)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hHomeDecoCacheGfx, $TEXT_RENDER_HINT)
    $g_sHomeDecoCacheKey = ""
    Return True
EndFunc

Func HomeDecoMenu_DisposeCache()
    If $g_hHomeDecoCacheGfx <> 0 Then
        _GDIPlus_GraphicsDispose($g_hHomeDecoCacheGfx)
    EndIf
    If $g_hHomeDecoCacheBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hHomeDecoCacheBmp)
    EndIf
    $g_hHomeDecoCacheGfx = 0
    $g_hHomeDecoCacheBmp = 0
    $g_sHomeDecoCacheKey = ""
EndFunc

; Categorie associee a une ligne "> Couleur" : c'est la categorie de la ligne
; precedente (chaque "> Couleur" suit immediatement sa categorie).
Func HomeDecoMenu_GetColorRowCategory($iRow)
    If $iRow <= 0 Then
        Return -1
    EndIf
    Return $g_aHomeDecoMenuRowCat[$iRow - 1]
EndFunc

; Une ligne AFFICHEE est-elle active ? L'en-tete l'est toujours, une categorie
; affichee aussi. Une ligne "> Couleur" ne l'est que si la frame courante de son
; element est teintable (skinnableCanBeColored, issue #1378) : sinon elle est
; rendue a 30 % d'opacite et son clic affiche CannotColorizeThis.
Func HomeDecoMenu_IsRowEnabled($iRow)
    Local $iKind = $g_aHomeDecoMenuRowKind[$iRow]
    If $iKind = $HOMEDECO_ROW_HEADER Then
        Return True
    ElseIf $iKind = $HOMEDECO_ROW_CATEGORY Then
        Return HomeUnlocks_HasUnlockedVariantBeyondBase($g_aHomeDecoMenuRowCat[$iRow])
    ElseIf $iKind = $HOMEDECO_ROW_COLOR Then
        Local $iCat = HomeDecoMenu_GetColorRowCategory($iRow)
        Return HomeUnlocks_IsColorUnlocked($iCat) And HomeDeco_IsCurrentFrameColorable($iCat)
    EndIf
    Return False
EndFunc

; Couleur ARGB dont l'alpha est multiplie par $fAlpha (ligne inactive).
Func HomeDecoMenu_ScaleAlpha($iArgb, $fAlpha)
    If $fAlpha >= 1 Then Return $iArgb
    Local $iA = Int(BitAND(BitShift($iArgb, 24), 0xFF) * $fAlpha + 0.5)
    Return BitOR(BitShift($iA, -24), BitAND($iArgb, 0xFFFFFF))
EndFunc

; Couleur (RGB packe) de la case (colonne, ligne) du nuancier.
Func HomeDecoColorPicker_CellColor($iCol, $iRow)
    Local $fH = $iCol * (360 / $HOMEDECO_PICKER_COLS)
    Local $fL = ($HOMEDECO_PICKER_L_TOP - $iRow * (($HOMEDECO_PICKER_L_TOP - $HOMEDECO_PICKER_L_BOTTOM) / ($HOMEDECO_PICKER_ROWS - 1))) / 100
    Return HomeDeco_HslToRgb($fH, $HOMEDECO_PICKER_SAT, $fL)
EndFunc

; Coin haut-gauche du bloc de cases (centre horizontalement, $HOMEDECO_PICKER_MARGIN
; du bord haut).
Func HomeDecoColorPicker_GetRect(ByRef $iX, ByRef $iY)
    Local $iBlockW = $HOMEDECO_PICKER_COLS * $HOMEDECO_PICKER_CELL
    $iX = Int(($GAME_VIEW_WIDTH - $iBlockW) / 2)
    $iY = $HOMEDECO_PICKER_MARGIN
EndFunc

; Case du nuancier survolee par la souris. $iCol/$iRow = case de couleur (-1 si
; aucune) ; $bWhite = True si la case blanche "aucune modif" est survolee.
Func HomeDecoColorPicker_GetHoveredCell(ByRef $iCol, ByRef $iRow, ByRef $bWhite)
    $iCol = -1
    $iRow = -1
    $bWhite = False
    If $g_iHomeDecoPickerCategory < 0 Or HomeDecoMenu_IsLocked() Then
        Return
    EndIf

    Local $iX = 0, $iY = 0
    HomeDecoColorPicker_GetRect($iX, $iY)
    Local $iBlockW = $HOMEDECO_PICKER_COLS * $HOMEDECO_PICKER_CELL
    Local $iBlockH = $HOMEDECO_PICKER_ROWS * $HOMEDECO_PICKER_CELL
    ; Souris dans le repere de la zone de jeu (issue #1127).
    Local $iMx = 0, $iMy = 0
    If Not Input_GetGameMousePoint($iMx, $iMy) Then
        Return
    EndIf

    If HitTest_PointInRectWH($iMx, $iMy, $iX, $iY, $iBlockW, $iBlockH) Then
        $iCol = Int(($iMx - $iX) / $HOMEDECO_PICKER_CELL)
        $iRow = Int(($iMy - $iY) / $HOMEDECO_PICKER_CELL)
        Return
    EndIf

    If HitTest_PointInRectWH($iMx, $iMy, $iX, $iY + $iBlockH, $HOMEDECO_PICKER_CELL, $HOMEDECO_PICKER_CELL) Then
        $bWhite = True
    EndIf
EndFunc

; Cadre 1px (4 traits) autour d'une case du nuancier.
Func HomeDecoColorPicker_DrawCellOutline($hGfx, $iX, $iY, $iColor)
    Local $iN = $HOMEDECO_PICKER_CELL
    Local $hBrush = Render_CreateSolidBrush($iColor)
    _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iN, 1, $hBrush)
    _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY + $iN - 1, $iN, 1, $hBrush)
    _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, 1, $iN, $hBrush)
    _GDIPlus_GraphicsFillRect($hGfx, $iX + $iN - 1, $iY, 1, $iN, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func HomeDecoColorPicker_Render($hGfx)
    If $g_iHomeDecoPickerCategory < 0 Then
        Return
    EndIf

    Local $iX = 0, $iY = 0
    HomeDecoColorPicker_GetRect($iX, $iY)
    Local $iBlockW = $HOMEDECO_PICKER_COLS * $HOMEDECO_PICKER_CELL
    Local $iBlockH = $HOMEDECO_PICKER_ROWS * $HOMEDECO_PICKER_CELL

    ; Contour noir 1px : un rectangle noir deborde d'1px, les cases le recouvrent.
    Local $hBorder = Render_CreateSolidBrush($COLOR_BLACK)
    _GDIPlus_GraphicsFillRect($hGfx, $iX - 1, $iY - 1, $iBlockW + 2, $iBlockH + 2, $hBorder)

    For $iRow = 0 To $HOMEDECO_PICKER_ROWS - 1
        For $iCol = 0 To $HOMEDECO_PICKER_COLS - 1
            Local $hCell = Render_CreateSolidBrush(BitOR(0xFF000000, HomeDecoColorPicker_CellColor($iCol, $iRow)))
            _GDIPlus_GraphicsFillRect($hGfx, $iX + $iCol * $HOMEDECO_PICKER_CELL, $iY + $iRow * $HOMEDECO_PICKER_CELL, _
                    $HOMEDECO_PICKER_CELL, $HOMEDECO_PICKER_CELL, $hCell)
            _GDIPlus_BrushDispose($hCell)
        Next
    Next

    ; Case blanche "aucune modif", collee sous le coin bas-gauche du bloc.
    Local $iWhiteX = $iX
    Local $iWhiteY = $iY + $iBlockH
    _GDIPlus_GraphicsFillRect($hGfx, $iWhiteX - 1, $iWhiteY - 1, $HOMEDECO_PICKER_CELL + 2, $HOMEDECO_PICKER_CELL + 2, $hBorder)
    Local $hWhite = Render_CreateSolidBrush($COLOR_WHITE)
    _GDIPlus_GraphicsFillRect($hGfx, $iWhiteX, $iWhiteY, $HOMEDECO_PICKER_CELL, $HOMEDECO_PICKER_CELL, $hWhite)
    _GDIPlus_BrushDispose($hWhite)
    _GDIPlus_BrushDispose($hBorder)

    HomeDecoColorPicker_DrawSelection($hGfx, $iX, $iY)

    ; Contour blanc de la case survolee.
    Local $iHovCol = -1, $iHovRow = -1, $bHovWhite = False
    HomeDecoColorPicker_GetHoveredCell($iHovCol, $iHovRow, $bHovWhite)
    If $bHovWhite Then
        HomeDecoColorPicker_DrawCellOutline($hGfx, $iWhiteX, $iWhiteY, $COLOR_WHITE)
    ElseIf $iHovCol >= 0 Then
        HomeDecoColorPicker_DrawCellOutline($hGfx, $iX + $iHovCol * $HOMEDECO_PICKER_CELL, $iY + $iHovRow * $HOMEDECO_PICKER_CELL, $COLOR_WHITE)
    EndIf
EndFunc

; Cadre rouge autour de la case actuellement appliquee (ou de la case blanche si
; aucune teinte).
Func HomeDecoColorPicker_DrawSelection($hGfx, $iX, $iY)
    Local $iSelected = HomeDeco_GetColor($g_iHomeDecoPickerCategory)
    Local $iSx = -1, $iSy = -1
    If $iSelected < 0 Then
        $iSx = $iX
        $iSy = $iY + $HOMEDECO_PICKER_ROWS * $HOMEDECO_PICKER_CELL
    Else
        For $iRow = 0 To $HOMEDECO_PICKER_ROWS - 1
            For $iCol = 0 To $HOMEDECO_PICKER_COLS - 1
                If BitAND(HomeDecoColorPicker_CellColor($iCol, $iRow), 0xFFFFFF) = BitAND($iSelected, 0xFFFFFF) Then
                    $iSx = $iX + $iCol * $HOMEDECO_PICKER_CELL
                    $iSy = $iY + $iRow * $HOMEDECO_PICKER_CELL
                EndIf
            Next
        Next
    EndIf
    If $iSx < 0 Then
        Return
    EndIf

    HomeDecoColorPicker_DrawCellOutline($hGfx, $iSx, $iSy, 0xFFFF3030)
EndFunc

; Clic sur le nuancier. Renvoie True si le clic a ete consomme.
Func HomeDecoColorPicker_HandleClick($iMouseX, $iMouseY)
    If $g_iHomeDecoPickerCategory < 0 Then
        Return False
    EndIf

    Local $iX = 0, $iY = 0
    HomeDecoColorPicker_GetRect($iX, $iY)
    Local $iBlockW = $HOMEDECO_PICKER_COLS * $HOMEDECO_PICKER_CELL
    Local $iBlockH = $HOMEDECO_PICKER_ROWS * $HOMEDECO_PICKER_CELL

    ; Case blanche "aucune modif".
    Local $iWhiteX = $iX
    Local $iWhiteY = $iY + $iBlockH
    If HitTest_PointInRectWH($iMouseX, $iMouseY, $iWhiteX, $iWhiteY, $HOMEDECO_PICKER_CELL, $HOMEDECO_PICKER_CELL) Then
        HomeDeco_ClearColor($g_iHomeDecoPickerCategory)
        ; Case sans couleur : SBANK.cancel().play() (HomeCustomizer.hx l. 48,
        ; issue #1342).
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
        Return True
    EndIf

    ; Cases de couleur.
    If HitTest_PointInRectWH($iMouseX, $iMouseY, $iX, $iY, $iBlockW, $iBlockH) Then
        Local $iCol = Int(($iMouseX - $iX) / $HOMEDECO_PICKER_CELL)
        Local $iRow = Int(($iMouseY - $iY) / $HOMEDECO_PICKER_CELL)
        If $iCol >= $HOMEDECO_PICKER_COLS Then
            $iCol = $HOMEDECO_PICKER_COLS - 1
        EndIf
        If $iRow >= $HOMEDECO_PICKER_ROWS Then
            $iRow = $HOMEDECO_PICKER_ROWS - 1
        EndIf
        HomeDeco_SetColor($g_iHomeDecoPickerCategory, HomeDecoColorPicker_CellColor($iCol, $iRow))
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        Return True
    EndIf

    Return False
EndFunc

; $iPos = position d'affichage (geometrie) ; $iRow = index absolu (contenu/etat).
; $fAlphaMul : opacite supplementaire (en-tete sous verrou d'actions).
Func HomeDecoMenu_DrawRow($hGfx, $iPos, $iRow, $fAlphaMul = 1.0)
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    HomeDecoMenu_GetRowRect($iPos, $iX, $iY, $iW, $iH)
    Local $iKind = $g_aHomeDecoMenuRowKind[$iRow]
    ; Ligne inactive ("> Couleur" sur une frame non teintable) : 30 % d'opacite.
    Local $bEnabled = HomeDecoMenu_IsRowEnabled($iRow)
    Local $fAlpha = ($bEnabled ? 1.0 : $HOMEDECO_ROW_INACTIVE_ALPHA) * $fAlphaMul

    ; Fond noir translucide.
    Local $hBg = Render_CreateSolidBrush(HomeDecoMenu_ScaleAlpha(0xE6101010, $fAlpha))
    _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Bande bleue a gauche pour l'en-tete.
    If $iKind = $HOMEDECO_ROW_HEADER Then
        Local $hBand = Render_CreateSolidBrush(0xFF2E6FB0)
        _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, Render_ScaledOffset(3), $iH, $hBand)
        _GDIPlus_BrushDispose($hBand)
    EndIf

    ; Surbrillance de la ligne "> Couleur" dont le nuancier est ouvert.
    If $iKind = $HOMEDECO_ROW_COLOR And HomeDecoMenu_GetColorRowCategory($iRow) = $g_iHomeDecoPickerCategory And $g_iHomeDecoPickerCategory >= 0 Then
        Local $hActive = Render_CreateSolidBrush(0x33FFFFFF)
        _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iW, $iH, $hActive)
        _GDIPlus_BrushDispose($hActive)
    EndIf

    ; Surbrillance au survol pour les lignes cliquables ET debloquees.
    ; Souris dans le repere de la zone de jeu (issue #1127) : hors zone, le point
    ; renvoye ne touche aucune ligne.
    Local $bClickable = ($iKind = $HOMEDECO_ROW_HEADER Or $iKind = $HOMEDECO_ROW_CATEGORY Or $iKind = $HOMEDECO_ROW_COLOR)
    Local $iMouseX = 0, $iMouseY = 0
    Input_GetGameMousePoint($iMouseX, $iMouseY)
    If $bClickable And $bEnabled And Not HomeDecoMenu_IsLocked() And HomeDecoMenu_IsPointInRow($iMouseX, $iMouseY, $iPos) Then
        Local $hHover = Render_CreateSolidBrush(0x33FFFFFF)
        _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iW, $iH, $hHover)
        _GDIPlus_BrushDispose($hHover)
    EndIf

    ; Texte.
    Local $iTextColor = $COLOR_WHITE
    Local $iTextX = $iX + Render_ScaledOffset(4)
    If $iKind = $HOMEDECO_ROW_COLOR Then
        $iTextColor = 0xFFBBBBBB
        $iTextX = $iX + Render_ScaledOffset(8)
    EndIf
    $iTextColor = HomeDecoMenu_ScaleAlpha($iTextColor, $fAlpha)

    ; Pastille de la couleur appliquee, a droite des lignes "> Couleur".
    If $iKind = $HOMEDECO_ROW_COLOR Then
        Local $iSwatchCat = HomeDecoMenu_GetColorRowCategory($iRow)
        If HomeDeco_HasColor($iSwatchCat) Then
            Local $iSwatchSize = Render_ScaledOffset(4)
            Local $iSwatchX = $iX + $iW - $iSwatchSize - Render_ScaledOffset(2)
            Local $iSwatchY = $iY + Int(($iH - $iSwatchSize) / 2)
            Local $hSwatch = Render_CreateSolidBrush(HomeDecoMenu_ScaleAlpha(BitOR(0xFF000000, HomeDeco_GetColor($iSwatchCat)), $fAlpha))
            _GDIPlus_GraphicsFillRect($hGfx, $iSwatchX, $iSwatchY, $iSwatchSize, $iSwatchSize, $hSwatch)
            _GDIPlus_BrushDispose($hSwatch)
        EndIf
    EndIf
    Local $iTextY = $iY; + Render_ScaledOffset(1)
    Render_DrawSmallTextOnGraphics($hGfx, HomeDecoMenu_RowLabel($iRow), $iTextX, $iTextY, $HOMEDECO_MENU_TEXT_SIZE, $iTextColor, $iW, $iH)
EndFunc

; isEmpty() de l'original : le menu n'a que son en-tete, aucune categorie n'a de
; variante debloquee au-dela de la base.
Func HomeDecoMenu_IsEmpty()
    Return (UBound(HomeDecoMenu_GetVisibleRows(True)) <= 1)
EndFunc

; Le message de l'original, dans son overlay modal. Le « _ » du texte est
; l'espace insecable de l'export, son « ** » l'emphase.
Func HomeDecoMenu_ShowNothingToCustomize()
    Sound_PlaySfx("assets/sounds/sfx/82__SFX_error01.wav")
    MessageOverlay_Show(HtmlText_ToColorMarkup(StringReplace(L10n_Get("NothingToCustomize"), "_", " "), "[0xAFBAC7]", "[0xFFFFFF]"))
EndFunc

; Gere un clic souris. Renvoie True si le clic a ete consomme par le menu.
Func HomeDecoMenu_HandleClick($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf
    If $g_iHomeDecoMenuRowH <= 0 Then
        Return False
    EndIf
    ; Menu verrouille : inerte, le clic passe au travers (mouseEnabled = false).
    If HomeDecoMenu_IsLocked() Then
        Return False
    EndIf

    ; Le nuancier (overlay haut de l'ecran) intercepte le clic en priorite.
    If HomeDecoColorPicker_HandleClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    ; Etat logique (ouvert) et non "deplie" : en fermeture (fondu en cours) seul
    ; l'en-tete est cliquable ; un reclic dessus rouvre le menu.
    Local $aRows = HomeDecoMenu_GetVisibleRows($g_bHomeDecoMenuOpen)
    For $iPos = 0 To UBound($aRows) - 1
        If HomeDecoMenu_IsPointInRow($iMouseX, $iMouseY, $iPos) Then
            Local $iRow = $aRows[$iPos]
            Local $iKind = $g_aHomeDecoMenuRowKind[$iRow]
            ; Ligne inactive ("> Couleur" sur une frame non teintable) : clic
            ; consomme, error01 + CannotColorizeThis comme l'original (issue
            ; #644, #1378 ; ErrorOverlay_Show joue error01).
            If Not HomeDecoMenu_IsRowEnabled($iRow) Then
                If $iKind = $HOMEDECO_ROW_COLOR Then
                    ; removeColorPicker() precede le test dans l'original.
                    $g_iHomeDecoPickerCategory = -1
                    ErrorOverlay_Show("CannotColorizeThis")
                EndIf
                Return True
            EndIf
            If $iKind = $HOMEDECO_ROW_COLOR Then
                ; Bascule / change la cible du nuancier ; reclic sur la meme ligne
                ; le ferme.
                Local $iCat = HomeDecoMenu_GetColorRowCategory($iRow)
                If $g_iHomeDecoPickerCategory = $iCat Then
                    $g_iHomeDecoPickerCategory = -1
                Else
                    $g_iHomeDecoPickerCategory = $iCat
                EndIf
                ; Ligne couleur : SBANK.actionSend().play(0.5) (HomeCustomizer.hx
                ; l. 167, issue #1342).
                Sound_PlaySfxEx("assets/sounds/sfx/21__SFX_actionSend.wav", 0.5)
            Else
                ; Tout autre element de la liste ferme le nuancier.
                $g_iHomeDecoPickerCategory = -1
                ; Volumes de l'original (HomeCustomizer.hx l. 127 a 150, issue
                ; #1342) : ouverture actionSelect a 1, fermeture cancel a 0.5,
                ; changement de modele actionSelect a 0.5.
                Local $sSfx = "assets/sounds/sfx/56__SFX_actionSelect.wav"
                Local $fSfxVolume = 1
                If $iKind = $HOMEDECO_ROW_HEADER Then
                    ; Rien a personnaliser (HomeCustomizer.hx l. 114, issue #1292) :
                    ; « SBANK.error01().play(); man.message(Tx.NothingToCustomize); »,
                    ; le menu ne s'ouvre pas.
                    If HomeDecoMenu_IsEmpty() Then
                        HomeDecoMenu_ShowNothingToCustomize()
                        Return True
                    EndIf
                    $g_bHomeDecoMenuOpen = Not $g_bHomeDecoMenuOpen
                    ; Son d'annulation a la fermeture uniquement (issue #646) ;
                    ; l'ouverture garde le son de selection standard.
                    If Not $g_bHomeDecoMenuOpen Then
                        $sSfx = "assets/sounds/sfx/74__SFX_cancel.wav"
                        $fSfxVolume = 0.5
                    EndIf
                ElseIf $iKind = $HOMEDECO_ROW_CATEGORY Then
                    HomeDeco_Cycle($g_aHomeDecoMenuRowCat[$iRow])
                    $fSfxVolume = 0.5
                EndIf
                Sound_PlaySfxEx($sSfx, $fSfxVolume)
            EndIf
            Return True
        EndIf
    Next
    Return False
EndFunc

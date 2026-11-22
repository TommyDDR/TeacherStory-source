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

; === Nuancier (ColorPicker de HomeCustomizer.hx, issue #1379) ===============
; Au clic sur une ligne "> Couleur", le nuancier de l'original glisse depuis le
; haut de l'ecran : les 120 couleurs de HomeCustomRules_PaletteColors (30
; teintes par rangee, 4 rangees), puis une case grise "0" qui retire la teinte,
; 121e case de la grille (5e rangee, colonne 0). Cases 12 x 10 en pixels
; d'interface (1:1 avec la game view), bloc a x = WID x 0.4 - largeur / 2, y
; anime de -hauteur a 10 en 200 ms (Manager.TW.create, TEase par defaut).
; Le nuancier n'appartient pas au wrapper du menu (Manager.dm, DP_INTERF) : ni
; le fondu du menu ni le verrou d'actions (alpha 0.2, souris coupee) ne
; l'atteignent. Il est retire par toute autre ligne du menu et a la fermeture,
; et recree (nouvelle glissade) a chaque clic sur une ligne "> Couleur".
Global Const $HOMEDECO_PICKER_CELL_W = 12
Global Const $HOMEDECO_PICKER_CELL_H = 10
Global Const $HOMEDECO_PICKER_X_RATIO = 0.4
Global Const $HOMEDECO_PICKER_TARGET_Y = 10
Global Const $HOMEDECO_PICKER_SLIDE_MS = 200
; Case de retrait : `c > 0 ? c : 0xC9C9C9`.
Global Const $HOMEDECO_PICKER_NO_COLOR_ARGB = 0xFFC9C9C9
; Ombre interne de chaque case : DropShadowFilter(1, -90, blanc, 0.15, 0, 0,
; inner), soit la derniere rangee de pixels de la case en blanc a 15 %.
Global Const $HOMEDECO_PICKER_CELL_SHADOW_ARGB = 0x26FFFFFF
; Ombre interne du nuancier : DropShadowFilter(2, -90, noir, 0.3, 0, 0, inner),
; 2 px noirs a 30 % sur tout bord bas de la forme (case sans voisine dessous).
Global Const $HOMEDECO_PICKER_SHADOW_ARGB = 0x4D000000
Global Const $HOMEDECO_PICKER_SHADOW_H = 2
; Contour : GlowFilter(noir, 1, 2, 2, 6) exterieur, sature sur 1 px.
Global Const $HOMEDECO_PICKER_OUTLINE = 1

; Categorie dont on edite la couleur (-1 = nuancier ferme).
Global $g_iHomeDecoPickerCategory = -1
; Temps ecoule depuis la creation du nuancier (glissade).
Global $g_fHomeDecoPickerElapsedMs = 0
; Couleurs des cases (0 = retrait), construites a la premiere ouverture.
Global $g_aHomeDecoPickerColors = 0
; Nuancier cuit (cases + ombres + contour) : son contenu ne change jamais, il
; est blitte a sa position animee, le survol dessine par-dessus.
Global $g_hHomeDecoPickerBmp = 0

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

    ; Le nuancier ne survit pas a la fermeture du menu (removeColorPicker).
    If Not $g_bHomeDecoMenuOpen Then
        HomeDecoColorPicker_Close()
    EndIf

    HomeDecoMenu_AdvanceFade()

    ; Sans cache disponible, on dessine directement (chemin de secours, sans fondu).
    If Not HomeDecoMenu_EnsureCache() Then
        HomeDecoMenu_EnsureMetrics($hGfx)
        HomeDecoMenu_RenderContent($hGfx)
        HomeDecoColorPicker_Render($hGfx)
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

    ; Nuancier hors cache, hors fondu et hors verrou (il n'est pas dans le
    ; wrapper du menu dans l'original).
    HomeDecoColorPicker_Render($hGfx)
EndFunc

; Dessine les lignes du menu sur le graphique fourni (cache ou direct).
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

; Cle d'invalidation : tout ce qui change l'apparence des lignes du menu (le
; nuancier est dessine hors cache).
Func HomeDecoMenu_BuildCacheKey()
    ; Le compteur de missions terminees pilote l'etat verrouille/grise des lignes.
    Local $sKey = "deco|" & ($g_bHomeDecoMenuOpen ? 1 : 0) & "|lk" & (HomeDecoMenu_IsLocked() ? 1 : 0) & "|hr" & HomeDecoMenu_GetHoveredRow() & "|mc" & Save_GetCompletedMissionCount()
    ; La frame courante pilote l'etat actif des lignes "> Couleur" (teintable ?).
    For $i = 0 To $HOMEDECO_COUNT - 1
        $sKey &= "|" & HomeDeco_GetFrame($i)
    Next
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

; Couleurs des cases du nuancier, dans l'ordre de la grille : la palette de
; l'original puis 0 (case de retrait), `colors.push(0)`.
Func HomeDecoColorPicker_GetColors()
    If Not IsArray($g_aHomeDecoPickerColors) Then
        Local $aColors = HomeCustomRules_PaletteColors()
        ReDim $aColors[UBound($aColors) + 1]
        $aColors[UBound($aColors) - 1] = 0
        $g_aHomeDecoPickerColors = $aColors
    EndIf
    Return $g_aHomeDecoPickerColors
EndFunc

Func HomeDecoColorPicker_CellCount()
    Return UBound(HomeDecoColorPicker_GetColors())
EndFunc

; Taille du bloc de cases (hors contour) : HUES colonnes, autant de rangees
; que necessaire (la case de retrait ouvre la 5e).
Func HomeDecoColorPicker_GetSize(ByRef $iW, ByRef $iH)
    Local $iRows = Ceiling(HomeDecoColorPicker_CellCount() / $HCR_PALETTE_HUES)
    $iW = $HCR_PALETTE_HUES * $HOMEDECO_PICKER_CELL_W
    $iH = $iRows * $HOMEDECO_PICKER_CELL_H
EndFunc

; Coin haut-gauche du bloc a l'instant courant de la glissade :
; x = Std.int(WID x 0.4 - width x 0.5), y de -height a 10 (TEase, 200 ms).
Func HomeDecoColorPicker_GetOrigin(ByRef $iX, ByRef $iY)
    Local $iW = 0, $iH = 0
    HomeDecoColorPicker_GetSize($iW, $iH)
    $iX = Int($GAME_VIEW_WIDTH * $HOMEDECO_PICKER_X_RATIO - $iW * 0.5)
    Local $fT = $g_fHomeDecoPickerElapsedMs / $HOMEDECO_PICKER_SLIDE_MS
    If $fT > 1 Then $fT = 1
    ; Floor et non Int : y est negatif pendant la glissade (Int tronque vers 0).
    $iY = Int(Floor(-$iH + ($HOMEDECO_PICKER_TARGET_Y + $iH) * Tween_Interpolate($TW_EASE, $fT)))
EndFunc

; Ouvre (ou recree) le nuancier de la categorie : la glissade repart du haut.
Func HomeDecoColorPicker_Open($iCategory)
    $g_iHomeDecoPickerCategory = $iCategory
    $g_fHomeDecoPickerElapsedMs = 0
EndFunc

Func HomeDecoColorPicker_Close()
    $g_iHomeDecoPickerCategory = -1
EndFunc

Func HomeDecoColorPicker_IsOpen()
    Return $g_iHomeDecoPickerCategory >= 0
EndFunc

; Case du nuancier sous le point (repere game view) : index dans
; HomeDecoColorPicker_GetColors, -1 hors case (le trou a droite de la case de
; retrait n'en est pas une).
Func HomeDecoColorPicker_CellAt($iMx, $iMy)
    If Not HomeDecoColorPicker_IsOpen() Then
        Return -1
    EndIf
    Local $iX = 0, $iY = 0
    HomeDecoColorPicker_GetOrigin($iX, $iY)
    If $iMx < $iX Or $iMy < $iY Then
        Return -1
    EndIf
    Local $iCol = Int(($iMx - $iX) / $HOMEDECO_PICKER_CELL_W)
    Local $iRow = Int(($iMy - $iY) / $HOMEDECO_PICKER_CELL_H)
    If $iCol >= $HCR_PALETTE_HUES Then
        Return -1
    EndIf
    Local $iIndex = $iRow * $HCR_PALETTE_HUES + $iCol
    If $iIndex >= HomeDecoColorPicker_CellCount() Then
        Return -1
    EndIf
    Return $iIndex
EndFunc

; Case survolee (-1 si aucune). Le verrou d'actions ne coupe pas la souris du
; nuancier (hors wrapper du menu).
Func HomeDecoColorPicker_GetHoveredCell()
    ; Souris dans le repere de la zone de jeu (issue #1127).
    Local $iMx = 0, $iMy = 0
    If Not Input_GetGameMousePoint($iMx, $iMy) Then
        Return -1
    EndIf
    Return HomeDecoColorPicker_CellAt($iMx, $iMy)
EndFunc

; Coin haut-gauche de la case $iIndex, relatif au bloc.
Func HomeDecoColorPicker_CellOffset($iIndex, ByRef $iCx, ByRef $iCy)
    $iCx = Mod($iIndex, $HCR_PALETTE_HUES) * $HOMEDECO_PICKER_CELL_W
    $iCy = Int($iIndex / $HCR_PALETTE_HUES) * $HOMEDECO_PICKER_CELL_H
EndFunc

; Ombre interne du nuancier sur le bas de la case $iIndex si aucune case ne la
; suit dessous (bord bas de la forme).
Func HomeDecoColorPicker_DrawBottomShadow($hGfx, $iIndex, $iCellX, $iCellY)
    If $iIndex + $HCR_PALETTE_HUES < HomeDecoColorPicker_CellCount() Then
        Return
    EndIf
    Local $hShadow = Render_CreateSolidBrush($HOMEDECO_PICKER_SHADOW_ARGB)
    _GDIPlus_GraphicsFillRect($hGfx, $iCellX, $iCellY + $HOMEDECO_PICKER_CELL_H - $HOMEDECO_PICKER_SHADOW_H, _
            $HOMEDECO_PICKER_CELL_W, $HOMEDECO_PICKER_SHADOW_H, $hShadow)
    _GDIPlus_BrushDispose($hShadow)
EndFunc

; Cuit le nuancier une fois (son contenu est fixe) : contour noir epousant la
; forme, cases avec leur ombre interne blanche, puis ombre interne noire du
; bloc. Le bloc commence a ($HOMEDECO_PICKER_OUTLINE, idem) dans le bitmap.
Func HomeDecoColorPicker_EnsureBitmap()
    If $g_hHomeDecoPickerBmp <> 0 Then
        Return $g_hHomeDecoPickerBmp
    EndIf
    Local $iW = 0, $iH = 0
    HomeDecoColorPicker_GetSize($iW, $iH)
    Local $iM = $HOMEDECO_PICKER_OUTLINE
    Local $hGfx = 0
    Local $hBmp = Render_CreateOffscreenBitmap($iW + 2 * $iM, $iH + 2 * $iM, $hGfx)
    If $hBmp = 0 Then
        Return 0
    EndIf
    Render_RegisterDisposer("HomeDecoColorPicker_DisposeBitmap")
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 0)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGfx, 2)
    _GDIPlus_GraphicsClear($hGfx, 0x00000000)

    Local $aColors = HomeDecoColorPicker_GetColors()
    Local $iCount = UBound($aColors)
    Local $iCx = 0, $iCy = 0

    ; Contour : chaque case debordee de $iM en noir, les cases le recouvrent.
    Local $hOutline = Render_CreateSolidBrush($COLOR_BLACK)
    For $i = 0 To $iCount - 1
        HomeDecoColorPicker_CellOffset($i, $iCx, $iCy)
        _GDIPlus_GraphicsFillRect($hGfx, $iCx, $iCy, $HOMEDECO_PICKER_CELL_W + 2 * $iM, $HOMEDECO_PICKER_CELL_H + 2 * $iM, $hOutline)
    Next
    _GDIPlus_BrushDispose($hOutline)

    Local $hCellShadow = Render_CreateSolidBrush($HOMEDECO_PICKER_CELL_SHADOW_ARGB)
    For $i = 0 To $iCount - 1
        HomeDecoColorPicker_CellOffset($i, $iCx, $iCy)
        Local $iArgb = $HOMEDECO_PICKER_NO_COLOR_ARGB
        If $aColors[$i] > 0 Then
            $iArgb = BitOR(0xFF000000, $aColors[$i])
        EndIf
        Local $hCell = Render_CreateSolidBrush($iArgb)
        _GDIPlus_GraphicsFillRect($hGfx, $iM + $iCx, $iM + $iCy, $HOMEDECO_PICKER_CELL_W, $HOMEDECO_PICKER_CELL_H, $hCell)
        _GDIPlus_BrushDispose($hCell)
        _GDIPlus_GraphicsFillRect($hGfx, $iM + $iCx, $iM + $iCy + $HOMEDECO_PICKER_CELL_H - 1, $HOMEDECO_PICKER_CELL_W, 1, $hCellShadow)
    Next
    _GDIPlus_BrushDispose($hCellShadow)

    For $i = 0 To $iCount - 1
        HomeDecoColorPicker_CellOffset($i, $iCx, $iCy)
        HomeDecoColorPicker_DrawBottomShadow($hGfx, $i, $iM + $iCx, $iM + $iCy)
    Next

    _GDIPlus_GraphicsDispose($hGfx)
    $g_hHomeDecoPickerBmp = $hBmp
    Return $hBmp
EndFunc

Func HomeDecoColorPicker_DisposeBitmap()
    If $g_hHomeDecoPickerBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hHomeDecoPickerBmp)
    EndIf
    $g_hHomeDecoPickerBmp = 0
EndFunc

; Survol : GlowFilter(blanc, 1, 2, 2, 10, inner) remplace l'ombre de la case,
; soit un bord blanc interne d'1 px. L'ombre interne du bloc reste par-dessus.
Func HomeDecoColorPicker_DrawHover($hGfx, $iIndex, $iCellX, $iCellY)
    Local $iW = $HOMEDECO_PICKER_CELL_W
    Local $iH = $HOMEDECO_PICKER_CELL_H
    Local $hBrush = Render_CreateSolidBrush($COLOR_WHITE)
    _GDIPlus_GraphicsFillRect($hGfx, $iCellX, $iCellY, $iW, 1, $hBrush)
    _GDIPlus_GraphicsFillRect($hGfx, $iCellX, $iCellY + $iH - 1, $iW, 1, $hBrush)
    _GDIPlus_GraphicsFillRect($hGfx, $iCellX, $iCellY, 1, $iH, $hBrush)
    _GDIPlus_GraphicsFillRect($hGfx, $iCellX + $iW - 1, $iCellY, 1, $iH, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    HomeDecoColorPicker_DrawBottomShadow($hGfx, $iIndex, $iCellX, $iCellY)
EndFunc

; Fait avancer la glissade, blitte le nuancier cuit a sa position et dessine
; la case survolee.
Func HomeDecoColorPicker_Render($hGfx)
    If Not HomeDecoColorPicker_IsOpen() Then
        Return
    EndIf
    If $g_fHomeDecoPickerElapsedMs < $HOMEDECO_PICKER_SLIDE_MS Then
        $g_fHomeDecoPickerElapsedMs += $g_tEngine[$ENGINE_DELTA_MS]
    EndIf
    Local $hBmp = HomeDecoColorPicker_EnsureBitmap()
    If $hBmp = 0 Then
        Return
    EndIf
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    HomeDecoColorPicker_GetOrigin($iX, $iY)
    HomeDecoColorPicker_GetSize($iW, $iH)
    Local $iM = $HOMEDECO_PICKER_OUTLINE
    _GDIPlus_GraphicsDrawImageRect($hGfx, $hBmp, $iX - $iM, $iY - $iM, $iW + 2 * $iM, $iH + 2 * $iM)

    Local $iHovered = HomeDecoColorPicker_GetHoveredCell()
    If $iHovered >= 0 Then
        Local $iCx = 0, $iCy = 0
        HomeDecoColorPicker_CellOffset($iHovered, $iCx, $iCy)
        HomeDecoColorPicker_DrawHover($hGfx, $iHovered, $iX + $iCx, $iY + $iCy)
    EndIf
EndFunc

; Clic sur le nuancier. Renvoie True si une case a ete cliquee (cancelClick).
; Case de retrait : cancel + aucune teinte ; sinon actionSelect + couleur.
Func HomeDecoColorPicker_HandleClick($iMouseX, $iMouseY)
    Local $iIndex = HomeDecoColorPicker_CellAt($iMouseX, $iMouseY)
    If $iIndex < 0 Then
        Return False
    EndIf
    Local $aColors = HomeDecoColorPicker_GetColors()
    If $aColors[$iIndex] <= 0 Then
        HomeDeco_ClearColor($g_iHomeDecoPickerCategory)
        ; SBANK.cancel().play() (HomeCustomizer.hx l. 48, issue #1342).
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
    Else
        HomeDeco_SetColor($g_iHomeDecoPickerCategory, $aColors[$iIndex])
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
    EndIf
    Return True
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
    ; Le nuancier (overlay haut de l'ecran) intercepte le clic en priorite, meme
    ; menu verrouille : il n'est pas dans le wrapper que lock() rend inerte.
    If HomeDecoColorPicker_HandleClick($iMouseX, $iMouseY) Then
        Return True
    EndIf
    If $g_iHomeDecoMenuRowH <= 0 Then
        Return False
    EndIf
    ; Menu verrouille : inerte, le clic passe au travers (mouseEnabled = false).
    If HomeDecoMenu_IsLocked() Then
        Return False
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
                    HomeDecoColorPicker_Close()
                    ErrorOverlay_Show("CannotColorizeThis")
                EndIf
                Return True
            EndIf
            If $iKind = $HOMEDECO_ROW_COLOR Then
                ; removeColorPicker() puis new ColorPicker : meme sur la ligne
                ; deja ouverte, le nuancier est recree et reglisse (issue #1379).
                HomeDecoColorPicker_Open(HomeDecoMenu_GetColorRowCategory($iRow))
                ; Ligne couleur : SBANK.actionSend().play(0.5) (HomeCustomizer.hx
                ; l. 167, issue #1342).
                Sound_PlaySfxEx("assets/sounds/sfx/21__SFX_actionSend.wav", 0.5)
            Else
                ; Tout autre element de la liste ferme le nuancier.
                HomeDecoColorPicker_Close()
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

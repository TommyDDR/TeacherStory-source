#include-once
#include <GDIPlus.au3>
#include "Utils.au3"

; =====================================================================================
;  Text.au3
;  Brique "text" de BRIQUES-BLOQUANTES.md §8 : les champs de texte de Fx.hx.
;
;  CE QUE FAIT LE HAXE
;  -------------------
;  Six fonctions de Fx.hx (grade, xp, wordEvent, word, symbols, words) construisent un
;  flash.text.TextField par Manager.createField() et l'attachent a la particule par
;  addChild(). Le champ porte ses propres GlowFilter - pas la particule.
;
;      createField(html, ?font, ?size, ?adjustSize=false)
;          FSmall -> police embarquee "small", corps 8
;          FBig   -> police embarquee "big",   corps 16
;          embedFonts = true, textColor pose par l'appelant
;
;  Les six appels passent (texte, FBig|FSmall, true) : le troisieme argument se lie a
;  adjustSize et non a size (Haxe autorise le saut d'un argument optionnel quand le type
;  desambigue), donc AUCUN d'eux ne change le corps par defaut. Il n'y a par consequent
;  pas de dimension "taille" dans le cache ci-dessous.
;
;  LES DEUX POLICES
;  ----------------
;  Elles sont embarquees dans le SWF, extraites dans fonts/ et VERSIONNEES ici : les
;  prefixes numeriques sont les identifiants de caractere SWF, et le nom de famille
;  INTERNE des deux fichiers est exactement "small" et "big" - les memes noms que
;  TextFormat.font cote Flash. L'appariement est donc certain et il n'y a aucun besoin
;  de deviner un nom de famille (_WinAPI_GetFontResourceInfo n'est pas utilise).
;
;  Repli sur Tahoma si un fichier manque : l'effet reste jouable, la fidelite non.
;
;  LE CACHE EST LA RAISON D'ETRE DE CE MODULE
;  ------------------------------------------
;  Un DrawString GDI+ coute des centaines de microsecondes, et ces effets recreent le
;  MEME champ a chaque emission (le meme "+2 XP", le meme mot). Le rendu ne doit donc
;  jamais repasser par GDI+ pendant la frame : chaque chaine est rasterisee UNE fois
;  dans un bitmap autonome, et la frame ne fait plus que des blits. C'est le meme
;  principe que le cache a cle du HUD (Renderer.au3), a ceci pres que la cle est ici
;  (police, chaine) et qu'il y a plusieurs entrees vivantes.
;
;  LES BITMAPS SONT EN BLANC OPAQUE, PAS EN COULEUR. La teinte et l'alpha sont appliques
;  AU BLIT par une matrice de couleur (cf. Renderer_DrawTexts) : un seul jeu de bitmaps
;  par chaine sert donc les quatre couleurs de la palette et n'importe quel alpha. La
;  couleur ne fait pas partie de la cle.
;
;  FORMAT $PXF_32ARGB (non premultiplie) ET NON PARGB, contrairement au HUD : ces
;  bitmaps sont la SOURCE d'un DrawImage avec matrice de couleur, et une matrice
;  s'applique a des composantes non premultipliees. Le surcout de rasterisation est paye
;  une fois par chaine, jamais par frame.
;
;  LE HALO EST CUIT ICI, PAS DANS LA CHAINE DE GLOW GLOBALE
;  --------------------------------------------------------
;  C'est le point que la premiere version de cette brique avait manque, et il tient a une
;  ligne du source : les GlowFilter sont poses sur le CHAMP (tf.filters), pas sur la
;  particule. Le champ ne bouge ni ne change jamais - seul le Sprite qui le porte se
;  deplace. Le halo est donc calculable UNE FOIS, dans l'espace de l'objet, et il suit
;  ensuite le texte rigidement. C'est ce qui fait un neon.
;
;  Passer le texte par la pyramide de glow ecran donnait trois defauts, tous mesurables :
;
;   1. Elle est BEAUCOUP trop grossiere pour une structure fine. Les deux niveaux servis
;      sont le 1/4 et le 1/8 du buffer logique : un mot de 80x17 px y pese 20x4 px puis
;      10x2 px. Le halo large du mot entier etait un pate de 10x2 pixels reagrandi 8 fois.
;   2. Elle est ALIGNEE SUR L'ECRAN. La forme de ce pate depend de la case de la grille
;      1/8 ou le mot tombe : un deplacement d'un pixel logique la change, donc le halo
;      rampait au lieu de suivre le texte.
;   3. $CFG_GLOW_BLEED n'y fait rien d'utile. Sur une boite, elargir la geometrie epaissit
;      la forme ; sur un bitmap, agrandir le rectangle de destination DILATE L'IMAGE
;      ENTIERE - les jambages des glyphes n'y gagnent pas un pixel.
;
;  Le halo cuit reproduit donc le GlowFilter la ou Flash le calcule : blur de la
;  silhouette dans l'espace du champ, puis "strength" applique a l'alpha APRES le flou.
;  Ce strength est ici un facteur d'alpha du blit (GDI+ borne a 1), et non la courbe
;  $CFG_GLOW_PASSES - celle-ci ne compense que la perte d'energie de la pyramide, qui
;  n'est plus dans le chemin.
;
;  Le flou lui-meme est un pyramidal en PREMULTIPLIE : reductions par 2 successives puis
;  un seul agrandissement bilineaire. Le premultiplie est indispensable, une
;  interpolation bilineaire sur des composantes non premultipliees tire les bords vers le
;  noir transparent et grise le halo. Le resultat est ensuite recopie en blanc pur avec
;  son seul alpha (boucle de pixels explicite, une fois par chaine) : la matrice de
;  teinte du blit s'applique alors exactement comme sur le coeur.
;
;  PLAFOND DU CACHE
;  ----------------
;  Le vocabulaire de ces effets est petit mais pas fini (une note, un montant d'XP, un
;  mot d'une liste). Le cache est donc borne, et une fois plein il REFUSE les nouvelles
;  chaines au lieu de se vider : des particules vivantes portent des index de slot, et
;  un vidage en bloc leur laisserait des handles morts. La degradation est visible et
;  sans risque - l'emetteur n'attache alors pas de texte a sa particule.
; =====================================================================================

; Les deux polices de createField(), et celle des textes flottants du jeu (issue #1137,
; cf. $CFG_TEXT_SIZE_FLOAT). Ce sont des index, pas des handles.
Global Const $TXT_FONT_SMALL = 0
Global Const $TXT_FONT_BIG   = 1
Global Const $TXT_FONT_FLOAT = 2
Global Const $TXT_FONT_COUNT = 3

Global $g_ahTextCollection[$TXT_FONT_COUNT]        ; PrivateFontCollection par police
Global $g_ahTextFamily[$TXT_FONT_COUNT]            ; FontFamily par police
Global $g_ahTextFont[$TXT_FONT_COUNT]              ; Font au corps par defaut du source
Global $g_hTextFormat = 0                          ; StringFormat partage (mesure + trace)
Global $g_tTextLayout = 0                          ; RectF de mise en page, en ENTREE seule
Global $g_hTextMeasureBmp = 0                      ; surface 1x1 : MeasureString veut un Graphics
Global $g_hTextMeasureGfx = 0

; ---- Cache (police, flou, chaine) -> bitmaps ----------------------------------------
; Les slots sont numerotes a partir de 1 : 0 signifie "pas de texte" cote particule.
; Un slot porte DEUX bitmaps : le coeur (les glyphes) et le halo (leur silhouette floue),
; tous deux en blanc, tous deux teintes au blit.
Global $g_ahTextBmp[$CFG_TEXT_CACHE_MAX + 1]       ; coeur - bitmap GDI+ appartenant au cache
Global $g_aiTextW[$CFG_TEXT_CACHE_MAX + 1]         ; largeur du coeur, en pixels logiques
Global $g_aiTextH[$CFG_TEXT_CACHE_MAX + 1]         ; hauteur du coeur
Global $g_aiTextOffX[$CFG_TEXT_CACHE_MAX + 1]      ; tf.x = Std.int(-textWidth*0.5), precalcule
Global $g_ahTextGlowBmp[$CFG_TEXT_CACHE_MAX + 1]   ; halo cuit, 0 si l'effet n'en pose pas
Global $g_aiTextGlowW[$CFG_TEXT_CACHE_MAX + 1]
Global $g_aiTextGlowH[$CFG_TEXT_CACHE_MAX + 1]
; Marge de debordement du flou : le halo se dessine a (coeur - marge) sur les DEUX axes.
Global $g_aiTextGlowPad[$CFG_TEXT_CACHE_MAX + 1]
Global $g_afTextGlowGain[$CFG_TEXT_CACHE_MAX + 1]  ; le "strength" du GlowFilter
Global $g_mTextSlot[]                              ; cle -> index de slot
Global $g_iTextSlotCount = 0                       ; slots occupes
Global $g_bTextReady = False

; =====================================================================================
;  DEMARRAGE / LIBERATION
; =====================================================================================

; A appeler apres _GDIPlus_Startup et avant tout emetteur de texte.
Func Text_Startup()
	Text_Dispose()

	$g_hTextFormat = _GDIPlus_StringFormatCreate(0)

	; Boite de mise en page volontairement large : createField() donne 500x50 au champ
	; quand adjustSize est vrai, puis le retaille sur le texte mesure. Ici la mesure fait
	; foi et cette boite ne sert qu'a ne rien tronquer.
	$g_tTextLayout = _GDIPlus_RectFCreate(0, 0, $CFG_TEXT_LAYOUT_W, $CFG_TEXT_LAYOUT_H)

	; MeasureString exige un Graphics : un 1x1 suffit, il n'est jamais dessine.
	$g_hTextMeasureBmp = _GDIPlus_BitmapCreateFromScan0(1, 1, $PXF_32ARGB)
	$g_hTextMeasureGfx = _GDIPlus_ImageGetGraphicsContext($g_hTextMeasureBmp)
	_GDIPlus_GraphicsSetTextRenderingHint($g_hTextMeasureGfx, $CFG_TEXT_HINT)

	Text_LoadFont($TXT_FONT_SMALL, $CFG_TEXT_FILE_SMALL, $CFG_TEXT_NAME_SMALL, $CFG_TEXT_SIZE_SMALL)
	Text_LoadFont($TXT_FONT_BIG, $CFG_TEXT_FILE_BIG, $CFG_TEXT_NAME_BIG, $CFG_TEXT_SIZE_BIG)
	Text_LoadFont($TXT_FONT_FLOAT, $CFG_TEXT_FILE_FLOAT, $CFG_TEXT_NAME_FLOAT, $CFG_TEXT_SIZE_FLOAT)

	$g_bTextReady = ($g_hTextFormat <> 0 And $g_hTextMeasureGfx <> 0)
	Utils_RegisterDisposer("Text_Dispose")
EndFunc   ;==>Text_Startup

; Charge une police privee depuis fonts/ et cree son objet Font au corps du source.
; Le nom de famille interne des deux .ttf vaut exactement $sFamily : pas de recherche.
; Unite 2 = UnitPixel, pour que le corps soit celui de TextFormat.size cote Flash (des
; pixels, pas des points).
Func Text_LoadFont($iFont, $sFile, $sFamily, $iSize)
	; Game_ProjectPath : cf. le commentaire de Sprite_Startup.
	Local $sPath = Game_ProjectPath($CFG_TEXT_FONT_DIR) & "\" & $sFile
	Local $hFamily = 0

	If FileExists($sPath) Then
		$g_ahTextCollection[$iFont] = _GDIPlus_FontPrivateCreateCollection()
		If $g_ahTextCollection[$iFont] <> 0 Then
			_GDIPlus_FontPrivateAddFont($g_ahTextCollection[$iFont], $sPath)
			$hFamily = _GDIPlus_FontFamilyCreateFromCollection($sFamily, $g_ahTextCollection[$iFont])
			If @error Then $hFamily = 0
		EndIf
	EndIf

	; Repli : la police embarquee du SWF manque, l'effet reste jouable en Tahoma
	; (livree avec Wine, contrairement a Arial : issue #1425).
	If $hFamily = 0 Then
		$hFamily = _GDIPlus_FontFamilyCreate("Tahoma")
		If @error Then $hFamily = 0
	EndIf
	If $hFamily = 0 Then Return

	$g_ahTextFamily[$iFont] = $hFamily
	$g_ahTextFont[$iFont] = _GDIPlus_FontCreate($hFamily, $iSize, 0, 2)
EndFunc   ;==>Text_LoadFont

; Idempotent et independant de l'ordre, comme tous les disposers (PORTAGE-FX §3.8).
; Le Graphics de mesure est libere AVANT son bitmap, et chaque Font AVANT sa famille,
; elle-meme AVANT la collection privee qui la porte.
Func Text_Dispose()
	For $i = 1 To $CFG_TEXT_CACHE_MAX
		If $g_ahTextBmp[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahTextBmp[$i])
			$g_ahTextBmp[$i] = 0
		EndIf
		If $g_ahTextGlowBmp[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahTextGlowBmp[$i])
			$g_ahTextGlowBmp[$i] = 0
		EndIf
	Next
	Local $mEmpty[]
	$g_mTextSlot = $mEmpty
	$g_iTextSlotCount = 0

	For $i = 0 To $TXT_FONT_COUNT - 1
		If $g_ahTextFont[$i] <> 0 Then
			_GDIPlus_FontDispose($g_ahTextFont[$i])
			$g_ahTextFont[$i] = 0
		EndIf
		If $g_ahTextFamily[$i] <> 0 Then
			_GDIPlus_FontFamilyDispose($g_ahTextFamily[$i])
			$g_ahTextFamily[$i] = 0
		EndIf
		If $g_ahTextCollection[$i] <> 0 Then
			_GDIPlus_FontPrivateCollectionDispose($g_ahTextCollection[$i])
			$g_ahTextCollection[$i] = 0
		EndIf
	Next

	If $g_hTextMeasureGfx <> 0 Then
		_GDIPlus_GraphicsDispose($g_hTextMeasureGfx)
		$g_hTextMeasureGfx = 0
	EndIf
	If $g_hTextMeasureBmp <> 0 Then
		_GDIPlus_ImageDispose($g_hTextMeasureBmp)
		$g_hTextMeasureBmp = 0
	EndIf
	If $g_hTextFormat <> 0 Then
		_GDIPlus_StringFormatDispose($g_hTextFormat)
		$g_hTextFormat = 0
	EndIf
	$g_tTextLayout = 0
	$g_bTextReady = False
EndFunc   ;==>Text_Dispose

; =====================================================================================
;  CACHE
; =====================================================================================

; Index de slot des bitmaps de cette chaine, en les construisant au besoin. Retourne 0 si
; le texte est vide, si le module n'est pas pret, ou si le cache est plein (cf. le pave
; "PLAFOND DU CACHE" en tete de fichier).
;
; $iBlur / $fStrength sont les deux parametres utiles du GlowFilter que l'effet pose sur
; son champ, dans l'espace du CHAMP : blurX (= blurY, aucun des six effets de texte n'est
; anisotrope) et strength. $iBlur = 0 signifie "aucun filtre" - le cas de symbols et de
; words, qui n'en posent pas.
;
; $iBlur fait partie de la cle puisqu'il est CUIT dans le bitmap ; $fStrength n'en fait
; pas partie, il n'est applique qu'au blit, mais il est memorise avec le slot. Deux effets
; qui demanderaient le meme flou a des strengths differents partageraient donc le meme
; bitmap - le dernier appelant gagne. Aucun des six ne fait ca, et la premiere fois que ce
; sera le cas il suffira d'ajouter $fStrength a la cle.
;
; A appeler DEPUIS UN EMETTEUR, jamais depuis la boucle de frame : la construction passe
; par GDI+ (mesure, DrawString, flou pyramidal, boucle de pixels).
Func Text_GetSlot($iFont, $sText, $iBlur = 0, $fStrength = 1)
	If Not $g_bTextReady Or $sText = "" Then Return 0
	If $iFont < 0 Or $iFont >= $TXT_FONT_COUNT Then Return 0
	If $g_ahTextFont[$iFont] = 0 Then Return 0

	Local $sKey = $iFont & "|" & $iBlur & "|" & $sText
	If MapExists($g_mTextSlot, $sKey) Then
		Local $iKnown = $g_mTextSlot[$sKey]
		$g_afTextGlowGain[$iKnown] = $fStrength
		Return $iKnown
	EndIf
	If $g_iTextSlotCount >= $CFG_TEXT_CACHE_MAX Then Return 0

	Local $iW = 0, $iH = 0
	Local $hBmp = Text_CreateBitmap($iFont, $sText, $iW, $iH)
	If $hBmp = 0 Then Return 0

	Local $iSlot = $g_iTextSlotCount + 1
	$g_ahTextBmp[$iSlot] = $hBmp
	$g_aiTextW[$iSlot] = $iW
	$g_aiTextH[$iSlot] = $iH
	; tf.x = Std.int( -tf.textWidth*0.5 ) : le champ est recentre par l'appelant cote
	; Haxe. Precalcule ici pour que l'emission ne fasse qu'une addition.
	$g_aiTextOffX[$iSlot] = Int(-$iW * 0.5)

	; Halo cuit dans l'espace du champ. Il est plus grand que le coeur de la marge de
	; debordement du flou, d'ou ses deux decalages propres.
	$g_ahTextGlowBmp[$iSlot] = 0
	$g_afTextGlowGain[$iSlot] = $fStrength
	If $iBlur > 0 Then
		Local $iPad = $iBlur * $CFG_TEXT_GLOW_PAD_FACTOR
		Local $iGW = 0, $iGH = 0
		Local $hGlow = Text_CreateGlowBitmap($hBmp, $iW, $iH, $iBlur, $iPad, $iGW, $iGH)
		If $hGlow <> 0 Then
			$g_ahTextGlowBmp[$iSlot] = $hGlow
			$g_aiTextGlowW[$iSlot] = $iGW
			$g_aiTextGlowH[$iSlot] = $iGH
			$g_aiTextGlowPad[$iSlot] = $iPad
		EndIf
	EndIf

	$g_mTextSlot[$sKey] = $iSlot
	$g_iTextSlotCount = $iSlot
	Return $iSlot
EndFunc   ;==>Text_GetSlot

; Rasterise une chaine en BLANC OPAQUE sur fond transparent, dans un bitmap dimensionne
; au plus juste. Remonte ses dimensions par ByRef. 0 en cas d'echec.
;
; Aucune marge de securite n'est ajoutee : la largeur rendue par GdipMeasureString
; inclut deja les approches laterales de la police (elle est plus large que l'encre),
; et la hauteur est celle de la ligne complete. Dessiner a (0,0) dans un bitmap de cette
; taille ne peut donc pas rogner les glyphes.
Func Text_CreateBitmap($iFont, $sText, ByRef $iW, ByRef $iH)
	$iW = 0
	$iH = 0

	Local $hFont = $g_ahTextFont[$iFont]
	Local $aInfo = _GDIPlus_GraphicsMeasureString($g_hTextMeasureGfx, $sText, $hFont, $g_tTextLayout, $g_hTextFormat)
	If @error Or Not IsArray($aInfo) Then Return 0

	; Arrondi PAR EXCES : un demi-pixel tronque coupe la derniere colonne de l'encre.
	Local $iBmpW = Ceiling(DllStructGetData($aInfo[0], "Width"))
	Local $iBmpH = Ceiling(DllStructGetData($aInfo[0], "Height"))
	If $iBmpW < 1 Or $iBmpH < 1 Then Return 0

	Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iBmpW, $iBmpH, $PXF_32ARGB)
	If $hBmp = 0 Then Return 0
	Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBmp)
	If $hGfx = 0 Then
		_GDIPlus_ImageDispose($hBmp)
		Return 0
	EndIf

	_GDIPlus_GraphicsSetTextRenderingHint($hGfx, $CFG_TEXT_HINT)
	_GDIPlus_GraphicsClear($hGfx, 0x00000000)

	; Blanc opaque : c'est la matrice de couleur du blit qui teinte et qui fond (cf. le
	; pave en tete de fichier). Une brosse locale suffit, ce chemin n'est pas chaud.
	Local $hBrush = _GDIPlus_BrushCreateSolid(0xFFFFFFFF)
	Local $tLayout = _GDIPlus_RectFCreate(0, 0, $iBmpW, $iBmpH)
	_GDIPlus_GraphicsDrawStringEx($hGfx, $sText, $hFont, $tLayout, $g_hTextFormat, $hBrush)
	_GDIPlus_BrushDispose($hBrush)
	_GDIPlus_GraphicsDispose($hGfx)

	$iW = $iBmpW
	$iH = $iBmpH
	Return $hBmp
EndFunc   ;==>Text_CreateBitmap

; Cuit le halo d'une chaine : la silhouette du coeur, floutee de $iBlur pixels, en BLANC
; avec son seul alpha. Remonte ses dimensions par ByRef. 0 en cas d'echec.
;
; C'est le GlowFilter de Flash la ou Flash le calcule - dans l'espace du CHAMP, une fois,
; puisque le champ ne change jamais (cf. le pave en tete de fichier). Le "strength" n'est
; PAS applique ici : il multiplie l'alpha APRES le flou cote Flash, donc il est applique
; au blit, ou GDI+ le borne naturellement a 1.
;
; Le flou est un pyramidal : $iSteps reductions par 2 puis UN agrandissement bilineaire.
; Une reduction par 2 est un filtre boite 2x2 exact, et l'enchainer donne le meme profil
; que les passes de boite successives d'un GlowFilter. $iSteps est choisi pour que la
; portee du flou (2^steps) approche le rayon demande.
;
; TOUT LE REDIMENSIONNEMENT SE FAIT EN PREMULTIPLIE. Une interpolation bilineaire sur des
; composantes NON premultipliees melange la couleur des pixels transparents (du noir) a
; celle des pixels d'encre : le halo en sortirait gris et sale. C'est aussi pourquoi le
; resultat est recopie a la main en blanc pur avec son seul alpha, plutot que par une
; matrice de couleur - une boucle de pixels sur une surface de quelques milliers de pixels,
; une fois par chaine, est previsible la ou la semantique d'une matrice sur une source
; premultipliee ne l'est pas.
Func Text_CreateGlowBitmap($hCore, $iW, $iH, $iBlur, $iPad, ByRef $iGW, ByRef $iGH)
	$iGW = 0
	$iGH = 0

	Local $iPadW = $iW + $iPad * 2
	Local $iPadH = $iH + $iPad * 2

	; Nombre de reductions : celui dont la portee 2^n approche le mieux $iBlur.
	Local $iSteps = Int(Log($iBlur) / Log(2) + 0.5)
	If $iSteps < 1 Then $iSteps = 1
	If $iSteps > $CFG_TEXT_GLOW_MAX_STEPS Then $iSteps = $CFG_TEXT_GLOW_MAX_STEPS

	; Surface de travail premultipliee : le coeur, centre dans sa marge.
	Local $hWork = _GDIPlus_BitmapCreateFromScan0($iPadW, $iPadH, $PXF_32PARGB)
	If $hWork = 0 Then Return 0
	Local $hWorkGfx = _GDIPlus_ImageGetGraphicsContext($hWork)
	If $hWorkGfx = 0 Then
		_GDIPlus_ImageDispose($hWork)
		Return 0
	EndIf
	_GDIPlus_GraphicsSetInterpolationMode($hWorkGfx, $CFG_TEXT_GLOW_INTERP)
	_GDIPlus_GraphicsSetPixelOffsetMode($hWorkGfx, 2)
	_GDIPlus_GraphicsSetCompositingMode($hWorkGfx, 1)          ; SourceCopy
	_GDIPlus_GraphicsClear($hWorkGfx, 0x00000000)
	_GDIPlus_GraphicsDrawImageRectRect($hWorkGfx, $hCore, 0, 0, $iW, $iH, $iPad, $iPad, $iW, $iH)

	; Descente : $iSteps reductions par 2, chacune un filtre boite 2x2.
	Local $hSrc = $hWork, $hSrcGfx = $hWorkGfx
	Local $iSrcW = $iPadW, $iSrcH = $iPadH
	Local $hDown, $hDownGfx, $iDownW, $iDownH
	For $iStep = 1 To $iSteps
		$iDownW = Int($iSrcW / 2)
		$iDownH = Int($iSrcH / 2)
		If $iDownW < 1 Then $iDownW = 1
		If $iDownH < 1 Then $iDownH = 1

		$hDown = _GDIPlus_BitmapCreateFromScan0($iDownW, $iDownH, $PXF_32PARGB)
		If $hDown = 0 Then ExitLoop
		$hDownGfx = _GDIPlus_ImageGetGraphicsContext($hDown)
		If $hDownGfx = 0 Then
			_GDIPlus_ImageDispose($hDown)
			ExitLoop
		EndIf
		_GDIPlus_GraphicsSetInterpolationMode($hDownGfx, $CFG_TEXT_GLOW_INTERP)
		_GDIPlus_GraphicsSetPixelOffsetMode($hDownGfx, 2)
		_GDIPlus_GraphicsSetCompositingMode($hDownGfx, 1)      ; SourceCopy
		_GDIPlus_GraphicsDrawImageRectRect($hDownGfx, $hSrc, 0, 0, $iSrcW, $iSrcH, 0, 0, $iDownW, $iDownH)

		; La surface de travail d'origine porte le coeur net : elle ne sert plus.
		_GDIPlus_GraphicsDispose($hSrcGfx)
		_GDIPlus_ImageDispose($hSrc)
		$hSrc = $hDown
		$hSrcGfx = $hDownGfx
		$iSrcW = $iDownW
		$iSrcH = $iDownH
	Next

	; Remontee : UN seul agrandissement bilineaire vers la taille finale.
	Local $hBlur = _GDIPlus_BitmapCreateFromScan0($iPadW, $iPadH, $PXF_32PARGB)
	If $hBlur = 0 Then
		_GDIPlus_GraphicsDispose($hSrcGfx)
		_GDIPlus_ImageDispose($hSrc)
		Return 0
	EndIf
	Local $hBlurGfx = _GDIPlus_ImageGetGraphicsContext($hBlur)
	If $hBlurGfx = 0 Then
		_GDIPlus_GraphicsDispose($hSrcGfx)
		_GDIPlus_ImageDispose($hSrc)
		_GDIPlus_ImageDispose($hBlur)
		Return 0
	EndIf
	_GDIPlus_GraphicsSetInterpolationMode($hBlurGfx, $CFG_TEXT_GLOW_INTERP)
	_GDIPlus_GraphicsSetPixelOffsetMode($hBlurGfx, 2)
	_GDIPlus_GraphicsSetCompositingMode($hBlurGfx, 1)          ; SourceCopy
	_GDIPlus_GraphicsDrawImageRectRect($hBlurGfx, $hSrc, 0, 0, $iSrcW, $iSrcH, 0, 0, $iPadW, $iPadH)
	_GDIPlus_GraphicsDispose($hBlurGfx)
	_GDIPlus_GraphicsDispose($hSrcGfx)
	_GDIPlus_ImageDispose($hSrc)

	; Recopie en blanc pur avec le seul alpha du flou. Le verrou demande le format NON
	; premultiplie : GDI+ depremultiplie a l'entree et repremultiplie a la sortie, donc
	; l'alpha lu est bien celui du flou.
	Local $hGlow = Text_WhitenAlpha($hBlur, $iPadW, $iPadH)
	_GDIPlus_ImageDispose($hBlur)
	If $hGlow = 0 Then Return 0

	$iGW = $iPadW
	$iGH = $iPadH
	Return $hGlow
EndFunc   ;==>Text_CreateGlowBitmap

; Rend un bitmap $PXF_32ARGB de meme taille dont chaque pixel est du BLANC a l'alpha du
; pixel source. C'est ce qui rend le halo teintable par la meme matrice que le coeur.
; 0 en cas d'echec.
Func Text_WhitenAlpha($hSrc, $iW, $iH)
	Local $hOut = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $PXF_32ARGB)
	If $hOut = 0 Then Return 0

	Local $tSrc = _GDIPlus_BitmapLockBits($hSrc, 0, 0, $iW, $iH, $GDIP_ILMREAD, $PXF_32ARGB)
	If @error Then
		_GDIPlus_ImageDispose($hOut)
		Return 0
	EndIf
	Local $tOut = _GDIPlus_BitmapLockBits($hOut, 0, 0, $iW, $iH, $GDIP_ILMWRITE, $PXF_32ARGB)
	If @error Then
		_GDIPlus_BitmapUnlockBits($hSrc, $tSrc)
		_GDIPlus_ImageDispose($hOut)
		Return 0
	EndIf

	Local $iSrcPitch = DllStructGetData($tSrc, "Stride") / 4
	Local $iOutPitch = DllStructGetData($tOut, "Stride") / 4
	Local $tSrcPix = DllStructCreate("dword[" & ($iSrcPitch * $iH) & "]", DllStructGetData($tSrc, "Scan0"))
	Local $tOutPix = DllStructCreate("dword[" & ($iOutPitch * $iH) & "]", DllStructGetData($tOut, "Scan0"))

	Local $iSrcRow, $iOutRow, $iAlpha
	For $y = 0 To $iH - 1
		$iSrcRow = $y * $iSrcPitch
		$iOutRow = $y * $iOutPitch
		For $x = 0 To $iW - 1
			; Canal alpha seul : l'octet de poids fort. Division plutot que BitShift, un
			; ARGB opaque depassant 2^31 (cf. Renderer_DrawTexts).
			$iAlpha = Int(DllStructGetData($tSrcPix, 1, $iSrcRow + $x + 1) / 0x1000000)
			If $iAlpha > 0 Then _
					DllStructSetData($tOutPix, 1, $iAlpha * 0x1000000 + 0xFFFFFF, $iOutRow + $x + 1)
		Next
	Next

	_GDIPlus_BitmapUnlockBits($hOut, $tOut)
	_GDIPlus_BitmapUnlockBits($hSrc, $tSrc)
	Return $hOut
EndFunc   ;==>Text_WhitenAlpha

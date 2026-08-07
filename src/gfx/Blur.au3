#include-once
#include <GDIPlus.au3>
#include "Utils.au3"

; =====================================================================================
;  Blur.au3
;  Chaine de glow facon GlowFilter Flash.
;
;  PRINCIPE
;  --------
;    1. Les particules sont dessinees dans le niveau 0 (moitie de la resolution
;       logique) via une transformation d'echelle 0.5 posee UNE FOIS sur son
;       Graphics : on reutilise exactement les memes rectangles que la couche
;       nette, sans aucun calcul CPU supplementaire.
;
;    2. On construit une chaine de reductions successives en puissances de 2 :
;       1/2 -> 1/4 -> 1/8 -> 1/16 -> 1/32, chacune faite par un StretchBlt GDI en
;       mode HALFTONE. HALFTONE moyenne les pixels sources lors d'une reduction :
;       reduire d'un facteur 2 exact est donc un filtre boite 2x2. Enchainer N
;       filtres boite converge vers une gaussienne (theoreme central limite), ce
;       qui donne un flou tres proche du BlurFilter de Flash.
;
;    3. La remontee se fait en pyramide : on re-agrandit d'un facteur 2 a la fois
;       en bilineaire GDI+, en cumulant a chaque etage le niveau de flou
;       correspondant, jusqu'a la pleine resolution (Blur_ComposeSmooth). Un
;       chemin rapide tout-GDI existe en repli (Blur_CompositeLevel).
;
;  Rayon effectif d'un niveau ~ son facteur de reduction :
;      niveau 1/2 -> rayon ~2      1/4 -> ~4      1/8 -> ~8
;      niveau 1/16 -> ~16          1/32 -> ~32
;
;  POURQUOI TOUT EST EN GDI ET PAS EN GDI+
;  ---------------------------------------
;  Mesure sur la machine de dev (bancs scratchpad/bcomp*.au3) : un DrawImageRect
;  GDI+ AVEC changement d'echelle coute ~21 ms, quels que soient la taille et le
;  mode d'interpolation (bilineaire, HighQuality, LowQuality, PixelOffset,
;  SourceCopy : tout reste entre 7 et 22 ms), contre ~0.56 ms pour un StretchBlt
;  GDI. La premiere version de ce module utilisait GDI+ et plafonnait la demo a
;  15 fps, avec 65 ms passes dans la seule composition. Le meme pipeline en GDI
;  mesure 4.2 ms par frame, soit ~240 fps.
;
;  Le prix a payer est que l'AGRANDISSEMENT de GDI duplique les pixels au lieu de
;  les interpoler - et contrairement a ce qu'on pourrait croire, ce n'est PAS sans
;  consequence : un halo agrandi x4 ou x8 par duplication se voit franchement, en
;  gros carres. C'est pour ca que la REDUCTION seule reste en GDI (ou le mode
;  HALFTONE fait le travail) et que toute la REMONTEE passe par GDI+ (cf. le pave
;  "REMONTEE PYRAMIDALE" plus bas). La ou la nettete compte - le coeur des
;  particules - rien n'est agrandi : la couche nette est dessinee directement en
;  pleine resolution.
;
;  L'intensite du glow est portee par l'alpha des brosses d'emission, via la courbe
;  de saturation $CFG_GLOW_PASSES (cf. Utils.au3), et non par une matrice de couleur
;  a la composition. La seule ImageAttributes du module ne porte QU'UN alpha
;  constant, et elle s'applique a des surfaces reduites (cf. Blur_ComposeSmooth).
; =====================================================================================

Global Const $BLUR_LEVEL_COUNT = 5                 ; 1/2, 1/4, 1/8, 1/16, 1/32

; Un layer complet par niveau, eclate en tableaux paralleles : AutoIt ne sait pas
; imbriquer des tableaux sans recopie, et ces champs sont lus a chaque frame.
Global $g_ahBlurDC[$BLUR_LEVEL_COUNT]
Global $g_ahBlurBitmap[$BLUR_LEVEL_COUNT]
Global $g_ahBlurOldBmp[$BLUR_LEVEL_COUNT]
Global $g_ahBlurGfx[$BLUR_LEVEL_COUNT]
Global $g_ahBlurGpBmp[$BLUR_LEVEL_COUNT]           ; vue GDI+ sur les memes pixels
Global $g_aiBlurW[$BLUR_LEVEL_COUNT]
Global $g_aiBlurH[$BLUR_LEVEL_COUNT]
Global $g_aiBlurScale[$BLUR_LEVEL_COUNT]           ; facteur de reduction (2,4,8,16,32)

; Layers de travail de la remontee pyramidale, un par niveau et de meme taille que
; lui. Necessaires parce que l'etage i doit recevoir DEUX apports - l'agrandissement
; bilineaire de l'etage i+1 (GDI+) et le niveau i lui-meme (GDI, en additif) - sans
; qu'aucun des deux ne detruise le niveau i, qui reste la source de reference.
Global $g_ahBlurTmpDC[$BLUR_LEVEL_COUNT]
Global $g_ahBlurTmpBitmap[$BLUR_LEVEL_COUNT]
Global $g_ahBlurTmpOldBmp[$BLUR_LEVEL_COUNT]
Global $g_ahBlurTmpGfx[$BLUR_LEVEL_COUNT]
Global $g_ahBlurTmpGpBmp[$BLUR_LEVEL_COUNT]

; ImageAttributes de la remontee, indexees par le NOMBRE de niveaux cumules.
;   MEAN : alpha 1/n, pour que chaque apport donne la moyenne courante.
;   GAIN : facteur n sur les trois canaux, applique une seule fois a la remontee
;          finale - il transforme la moyenne en SOMME (cf. Blur_ComposeSmooth).
; Creees une fois par Blur_Create, jamais dans le chemin par frame.
Global $g_ahBlurMeanAttr[$BLUR_LEVEL_COUNT + 1]
Global $g_ahBlurGainAttr[$BLUR_LEVEL_COUNT + 1]

Global $g_iBlurFullW = 0
Global $g_iBlurFullH = 0
Global $g_bBlurReady = False

; =====================================================================================
;  CREATION / LIBERATION
; =====================================================================================

; Cree la chaine de glow pour une resolution logique donnee.
; Le pattern "recreate" (Create commence par Dispose) rend l'appel repetable sans fuite.
Func Blur_Create($iFullW, $iFullH)
	Blur_Dispose()

	$g_iBlurFullW = $iFullW
	$g_iBlurFullH = $iFullH

	Local $iScale = 1
	For $i = 0 To $BLUR_LEVEL_COUNT - 1
		$iScale *= 2
		$g_aiBlurScale[$i] = $iScale

		Local $iW = Int($iFullW / $iScale)
		Local $iH = Int($iFullH / $iScale)
		If $iW < 2 Then $iW = 2
		If $iH < 2 Then $iH = 2

		; Mode d'etirement de la DESTINATION :
		;   niveau 0 : jamais cible d'une reduction, seulement de l'accumulation
		;              du halo large (un agrandissement) -> COLORONCOLOR.
		;   niveaux 1+ : cibles des reductions de la chaine -> HALFTONE, qui
		;              moyenne les pixels sources et realise donc le filtre boite.
		Local $iStretch = $STRETCH_HALFTONE
		If $i = 0 Then $iStretch = $STRETCH_COLORONCOLOR
		Local $aLayer = Layer_Create($iW, $iH, $iStretch)
		$g_ahBlurDC[$i] = $aLayer[$LYR_DC]
		$g_ahBlurBitmap[$i] = $aLayer[$LYR_BITMAP]
		$g_ahBlurOldBmp[$i] = $aLayer[$LYR_OLDBMP]
		$g_ahBlurGfx[$i] = $aLayer[$LYR_GFX]
		$g_ahBlurGpBmp[$i] = $aLayer[$LYR_GPBMP]
		$g_aiBlurW[$i] = $iW
		$g_aiBlurH[$i] = $iH

		Layer_ApplyGraphicsModes($g_ahBlurGfx[$i])

		; Jumeau de travail. Il n'est jamais la cible d'un StretchBlt (l'agrandissement
		; qui le remplit passe par GDI+, l'ajout du niveau par un BitBlt 1:1) : son
		; mode d'etirement n'a donc aucune importance.
		Local $aTmp = Layer_Create($iW, $iH)
		$g_ahBlurTmpDC[$i] = $aTmp[$LYR_DC]
		$g_ahBlurTmpBitmap[$i] = $aTmp[$LYR_BITMAP]
		$g_ahBlurTmpOldBmp[$i] = $aTmp[$LYR_OLDBMP]
		$g_ahBlurTmpGfx[$i] = $aTmp[$LYR_GFX]
		$g_ahBlurTmpGpBmp[$i] = $aTmp[$LYR_GPBMP]
		Layer_ApplyGraphicsModes($g_ahBlurTmpGfx[$i])
		; L'interpolation ne change jamais pour un jumeau. Le mode de composition, si :
		; il recoit l'agrandissement de l'etage precedent en SourceCopy puis le niveau
		; de son etage en SourceOver (cf. Blur_ComposeSmooth), qui le repose.
		_GDIPlus_GraphicsSetInterpolationMode($g_ahBlurTmpGfx[$i], $CFG_GLOW_INTERP)
		_GDIPlus_GraphicsSetCompositingMode($g_ahBlurTmpGfx[$i], 1)   ; SourceCopy

		If $i = 0 Then
			; Niveau 0 = cible d'emission des particules.
			; Transformation d'echelle 1/2 posee une fois pour toutes : les memes
			; rectangles en coordonnees logiques remplissent ce buffer moitie.
			DllCall($g_hGdiPlus, "int", "GdipScaleWorldTransform", _
					"handle", $g_ahBlurGfx[$i], "float", 1 / $iScale, "float", 1 / $iScale, "int", 0)
			; Antialiasing ACTIF ici : a l'echelle 1/2 une boite de 1 px devient un
			; demi-pixel. Sans antialiasing elle disparaitrait et le glow clignoterait.
			_GDIPlus_GraphicsSetSmoothingMode($g_ahBlurGfx[$i], 2)
		EndIf
	Next

	; Deux ImageAttributes par nombre de niveaux cumules. Pour la moyenne, n = 1 est
	; inutilise (aucun melange a faire quand l'accumulateur ne contient qu'un niveau)
	; mais gardee pour que l'index soit lisible tel quel. Pour le gain, n = 1 reste
	; NULL : un gain de 1 est l'identite, et il vaut mieux ne pas poser de matrice du
	; tout sur la remontee finale que d'en poser une qui ne fait rien.
	For $n = 1 To $BLUR_LEVEL_COUNT
		Local $hAttr = _GDIPlus_ImageAttributesCreate()
		Local $tMatrix = _GDIPlus_ColorMatrixCreateScale(1, 1, 1, 1 / $n)
		_GDIPlus_ImageAttributesSetColorMatrix($hAttr, 1, True, $tMatrix)   ; 1 = Bitmap
		$g_ahBlurMeanAttr[$n] = $hAttr

		If $n > 1 Then
			Local $hGain = _GDIPlus_ImageAttributesCreate()
			Local $tGain = _GDIPlus_ColorMatrixCreateScale($n, $n, $n, 1)
			_GDIPlus_ImageAttributesSetColorMatrix($hGain, 1, True, $tGain)
			$g_ahBlurGainAttr[$n] = $hGain
		EndIf
	Next

	$g_bBlurReady = True
	Utils_RegisterDisposer("Blur_Dispose")
EndFunc   ;==>Blur_Create

; Idempotent : appelable deux fois sans casse. Graphics libere AVANT son bitmap.
Func Blur_Dispose()
	For $n = 0 To $BLUR_LEVEL_COUNT
		If $g_ahBlurMeanAttr[$n] <> 0 Then
			_GDIPlus_ImageAttributesDispose($g_ahBlurMeanAttr[$n])
			$g_ahBlurMeanAttr[$n] = 0
		EndIf
		If $g_ahBlurGainAttr[$n] <> 0 Then
			_GDIPlus_ImageAttributesDispose($g_ahBlurGainAttr[$n])
			$g_ahBlurGainAttr[$n] = 0
		EndIf
	Next
	For $i = 0 To $BLUR_LEVEL_COUNT - 1
		If $g_ahBlurTmpGpBmp[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahBlurTmpGpBmp[$i])
			$g_ahBlurTmpGpBmp[$i] = 0
		EndIf
		If $g_ahBlurTmpGfx[$i] <> 0 Then
			_GDIPlus_GraphicsDispose($g_ahBlurTmpGfx[$i])
			$g_ahBlurTmpGfx[$i] = 0
		EndIf
		If $g_ahBlurTmpDC[$i] <> 0 Then
			If $g_ahBlurTmpOldBmp[$i] <> 0 Then _
					DllCall($g_hGdi32, "handle", "SelectObject", "handle", $g_ahBlurTmpDC[$i], "handle", $g_ahBlurTmpOldBmp[$i])
			If $g_ahBlurTmpBitmap[$i] <> 0 Then _
					DllCall($g_hGdi32, "bool", "DeleteObject", "handle", $g_ahBlurTmpBitmap[$i])
			DllCall($g_hGdi32, "bool", "DeleteDC", "handle", $g_ahBlurTmpDC[$i])
			$g_ahBlurTmpDC[$i] = 0
			$g_ahBlurTmpBitmap[$i] = 0
			$g_ahBlurTmpOldBmp[$i] = 0
		EndIf
		If $g_ahBlurGpBmp[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahBlurGpBmp[$i])
			$g_ahBlurGpBmp[$i] = 0
		EndIf
		If $g_ahBlurGfx[$i] <> 0 Then
			_GDIPlus_GraphicsDispose($g_ahBlurGfx[$i])
			$g_ahBlurGfx[$i] = 0
		EndIf
		If $g_ahBlurDC[$i] <> 0 Then
			If $g_ahBlurOldBmp[$i] <> 0 Then _
					DllCall($g_hGdi32, "handle", "SelectObject", "handle", $g_ahBlurDC[$i], "handle", $g_ahBlurOldBmp[$i])
			If $g_ahBlurBitmap[$i] <> 0 Then _
					DllCall($g_hGdi32, "bool", "DeleteObject", "handle", $g_ahBlurBitmap[$i])
			DllCall($g_hGdi32, "bool", "DeleteDC", "handle", $g_ahBlurDC[$i])
			$g_ahBlurDC[$i] = 0
			$g_ahBlurBitmap[$i] = 0
			$g_ahBlurOldBmp[$i] = 0
		EndIf
	Next
	$g_bBlurReady = False
EndFunc   ;==>Blur_Dispose

; =====================================================================================
;  UTILISATION PAR FRAME
; =====================================================================================

; Graphics dans lequel le moteur emet les particules du glow (niveau 0).
Func Blur_GetEmitGraphics()
	Return $g_ahBlurGfx[0]
EndFunc   ;==>Blur_GetEmitGraphics

; Un seul effacement par frame : les niveaux suivants sont integralement
; reecrits en SRCCOPY par Blur_Build().
Func Blur_BeginFrame()
	If Not $g_bBlurReady Then Return
	_GDIPlus_GraphicsClear($g_ahBlurGfx[0], 0x00000000)
EndFunc   ;==>Blur_BeginFrame

; Construit la chaine de reductions. Ne descend que jusqu'au niveau reellement
; consomme par les passes de glow actives (inutile de filtrer plus bas).
;
; Le flush du Graphics du niveau 0 est OBLIGATOIRE : les rectangles viennent
; d'etre emis par GDI+, qui bufferise ses commandes. Sans lui, le StretchBlt GDI
; lirait une DIB incomplete (particules manquantes, scintillement).
Func Blur_Build($iMaxLevel)
	If Not $g_bBlurReady Then Return
	If $iMaxLevel > $BLUR_LEVEL_COUNT - 1 Then $iMaxLevel = $BLUR_LEVEL_COUNT - 1

	Layer_FlushGraphics($g_ahBlurGfx[0])

	; Chaque etape reduit d'un facteur 2 exact -> filtre boite 2x2 (HALFTONE).
	For $i = 1 To $iMaxLevel
		DllCall($g_hGdi32, "bool", "StretchBlt", _
				"handle", $g_ahBlurDC[$i], "int", 0, "int", 0, "int", $g_aiBlurW[$i], "int", $g_aiBlurH[$i], _
				"handle", $g_ahBlurDC[$i - 1], "int", 0, "int", 0, "int", $g_aiBlurW[$i - 1], "int", $g_aiBlurH[$i - 1], _
				"dword", $ROP_SRCCOPY)
	Next
EndFunc   ;==>Blur_Build

; Retourne l'index du niveau dont le facteur de reduction approche le mieux le
; rayon demande (comparaison en echelle logarithmique).
;
; La recherche demarre au niveau 1, JAMAIS au niveau 0 : le niveau 0 est la cible
; d'emission des particules, aucun filtre boite ne lui a encore ete applique. Il
; contient les quadrilateres a arete dure, pas un halo. Le composer donnerait la
; silhouette elargie des particules et non une aura - c'est exactement le defaut
; que la demande "blur 2" produisait avant, le niveau 1/2 etant son meilleur
; candidat numerique. Le rayon 2 est donc servi par le niveau 1 (~4), legerement
; plus diffus que Flash mais reellement flou.
Func Blur_LevelForRadius($iRadius)
	Local $iBest = 1
	Local $fBestErr = 1.0e9
	For $i = 1 To $BLUR_LEVEL_COUNT - 1
		Local $fErr = Abs(Log($iRadius / $g_aiBlurScale[$i]))
		If $fErr < $fBestErr Then
			$fBestErr = $fErr
			$iBest = $i
		EndIf
	Next
	Return $iBest
EndFunc   ;==>Blur_LevelForRadius

; =====================================================================================
;  COMPOSITION DU GLOW
;
;  Fx.explosion empile deux GlowFilter sur chaque particule (blur 2 et blur 8).
;  On pourrait remonter chaque niveau separement en pleine resolution, mais chaque
;  remontee plein ecran coute ~0.56 ms. On accumule donc les deux passes EN BASSE
;  RESOLUTION, dans le niveau serre, puis on ne remonte qu'UNE seule fois :
;
;      niveau large (ex. 1/8)  --StretchBlt SRCPAINT-->  backbuffer (1/1)
;      niveau serre (1/2)      --StretchBlt SRCPAINT-->  backbuffer (1/1)
;
;  Le Renderer enchaine simplement deux Blur_CompositeLevel(), du plus diffus au
;  plus serre. Chaque appel fait l'agrandissement ET l'addition.
;
;  ATTENTION : SRCPAINT est un OU bit a bit, donc IDEMPOTENT. Recomposer deux fois
;  le meme niveau ne l'intensifie pas d'un iota. La force relative des deux halos
;  ne peut donc PAS se regler par un nombre de passes : elle vient de l'alpha des
;  brosses d'emission (courbe $CFG_GLOW_PASSES) et de l'energie propre de chaque
;  niveau (un niveau plus reduit est plus diffus, donc plus sombre - ce qui
;  reproduit naturellement le rapport strength 3 / strength 2 de Fx.explosion).
;
;  Ce chemin est la version RAPIDE, retenue quand $CFG_GLOW_SMOOTH vaut False : il
;  agrandit en GDI, donc par duplication de pixels, et montre des halos en blocs.
;  Le chemin de qualite est Blur_ComposeSmooth() plus bas.
; =====================================================================================

; Recompose un niveau flou en pleine resolution dans le DC destination.
; StretchBlt SRCPAINT = agrandissement ET blend additif en une seule operation.
; Conserve pour l'usage a la carte (composer un niveau isole par-dessus une scene).
Func Blur_CompositeLevel($hDestDC, $iLevel)
	If Not $g_bBlurReady Then Return
	If $iLevel < 0 Then $iLevel = 0
	If $iLevel > $BLUR_LEVEL_COUNT - 1 Then $iLevel = $BLUR_LEVEL_COUNT - 1

	DllCall($g_hGdi32, "bool", "StretchBlt", _
			"handle", $hDestDC, "int", 0, "int", 0, "int", $g_iBlurFullW, "int", $g_iBlurFullH, _
			"handle", $g_ahBlurDC[$iLevel], "int", 0, "int", 0, "int", $g_aiBlurW[$iLevel], "int", $g_aiBlurH[$iLevel], _
			"dword", $ROP_SRCPAINT)
EndFunc   ;==>Blur_CompositeLevel

; =====================================================================================
;  REMONTEE PYRAMIDALE (fidelite maximale)
;
;  LE PIEGE QUE CETTE FONCTION EVITE
;  ---------------------------------
;  La version precedente cumulait le halo large dans le halo serre par un
;  StretchBlt SRCPAINT, puis remontait le tout en un seul DrawImage bilineaire.
;  Mais ce StretchBlt est un AGRANDISSEMENT (1/8 vers 1/2, soit x4) et GDI
;  n'interpole JAMAIS en agrandissement : il duplique les pixels. Le halo large
;  arrivait donc dans le niveau serre en blocs de 4x4, et le DrawImage bilineaire
;  qui suivait n'etait qu'un x2 - il adoucissait 2 px de bord sur des blocs qui en
;  faisaient 8 a l'ecran. D'ou la mosaique de gros carres visible sur les halos.
;
;  LE PRINCIPE
;  -----------
;  On remonte donc UN FACTEUR 2 A LA FOIS, chaque agrandissement etant fait par
;  GDI+ en bilineaire, et on cumule a chaque etage le niveau de flou correspondant :
;
;      acc = niveau[large]
;      pour i de large-1 jusqu'a serre :
;          acc  --DrawImage bilineaire x2-->  jumeau[i]        (SourceCopy)
;          niveau[i]  --DrawImage 1:1, alpha 1/n-->  jumeau[i] (SourceOver)
;          acc = jumeau[i]
;      acc  --DrawImage bilineaire-->  backbuffer              (SourceCopy)
;
;  C'est la remontee classique d'une pyramide de flou : aucun palier dur ne peut
;  apparaitre puisque plus aucun agrandissement ne passe par GDI.
;
;  POURQUOI LE CUMUL N'EST PLUS UN "SRCPAINT"
;  ------------------------------------------
;  L'apport du niveau de l'etage se faisait par un BitBlt SRCPAINT, presente comme
;  un blend additif. C'en est un tant que les particules sont BLANCHES : les trois
;  canaux portent alors les memes bits, le OU leur fait subir le meme sort, et le
;  resultat ne peut pas deriver en teinte. Des que le halo est COLORE, les canaux
;  n'ont plus les memes bits et le OU les traite differemment - il n'est meme pas
;  monotone : 0x0F | 0x10 = 0x1F alors que 0x10 | 0x10 = 0x10. Un canal aux valeurs
;  plus FAIBLES peut donc ressortir plus FORT que son voisin.
;
;  Sur un halo pale et teinte - ce que produisent godLight et illuminate - ca se voit
;  franchement : mesure sur une capture de godLight en blanc rosi, les canaux G et B
;  etaient identiques (memes bits, donc stables a 107) tandis que R sautait de 107 a
;  163 par endroits et tombait a 94 a d'autres. A l'ecran : des taches rouges et des
;  taches cyan au milieu du rideau de lumiere.
;
;  Ni GDI ni GDI+ ne savent additionner deux surfaces par pixel (GDI n'a que des
;  operations logiques, GDI+ que SourceOver et SourceCopy), et une addition faite en
;  AutoIt sur les 57 600 pixels du niveau 1 est hors de question. L'addition est donc
;  obtenue en DEUX temps, tous les deux lineaires par canal - donc sans derive de
;  teinte possible :
;
;   1. accumulation en MOYENNE COURANTE. A l'etage qui porte l'accumulateur a n
;      niveaux, le niveau est dessine en SourceOver avec un alpha de 1/n :
;          (niveau + (n-1) * moyenne_des_n-1) / n  =  moyenne des n niveaux
;      Aucune valeur intermediaire ne peut donc depasser 255 : rien ne sature en
;      cours de route, contrairement a une accumulation additive etage par etage.
;   2. GAIN de n a la remontee finale, par une matrice de couleur constante. La
;      moyenne redevient la SOMME des n niveaux, clampee a 255 par canal - c'est-a-
;      dire exactement ce que ferait une addition.
;
;  Un SourceOver ne peut JAMAIS produire une valeur superieure a ses deux entrees :
;  c'est pour ca que le gain est indispensable, et qu'il ne peut pas etre fondu dans
;  l'accumulation. Il ne s'applique qu'une fois, a la toute derniere passe.
;
;  Le resultat n'est pas seulement sans franges, il est aussi SUPERIEUR OU EGAL a ce
;  que rendait le SRCPAINT en tout point, puisque a|b <= a+b pour tous a et b. Le OU
;  tombait quelque part entre le max et la somme sans regle lisible ; c'est cet
;  arbitraire qui se voyait.
;
;  Le cout mesure (profiler F1, section "glow", scene chargee) : 1.80 ms avec le
;  SRCPAINT, 1.85 ms avec ces deux passes. L'apport de l'etage est un DrawImage GDI+
;  1:1 sur une surface REDUITE (320x180 dans la configuration par defaut, un seul
;  etage), et la matrice de gain ne coute presque rien meme sur la remontee finale -
;  la mise en garde de l'en-tete du module sur les ImageAttributes vise les tables de
;  correspondance par pixel, pas une matrice constante.
;
;  Blur_CompositeLevel(), le chemin de repli $CFG_GLOW_SMOOTH = False, garde son
;  SRCPAINT et donc cette derive de teinte : c'est un chemin qui assume deja des
;  halos en blocs pour aller deux fois plus vite.
;
;  LE COUT
;  -------
;  Le prix d'un DrawImage avec mise a l'echelle suit la surface DESTINATION. Les
;  etages intermediaires sont donc presque gratuits : un etage a 1/4 de resolution
;  coute 1/16 d'une passe plein ecran, soit ~0.5 ms contre ~7.5 ms. Le budget total
;  reste domine par l'unique remontee finale, comme avant.
;
;  DEUX DETAILS QUI COMPTENT
;  -------------------------
;   - la SOURCE est la vue GDI+ du layer, declaree en 32bppRGB : un Graphics cree
;     sur un HDC n'entretient pas le canal alpha, et lire ces pixels comme
;     premultiplies donnerait une image vide.
;   - la destination finale est ecrite en SourceCopy : le halo remplace le fond au
;     lieu de s'y melanger, ce qui remplace du meme coup l'effacement du backbuffer.
;     Les coeurs nets sont traces ensuite, par-dessus, en SourceOver.
;
;  Les niveaux de flou eux-memes ne sont jamais modifies : tout s'accumule dans les
;  jumeaux. C'est ce qui rend la fonction rejouable dans une meme frame.
; =====================================================================================
Func Blur_ComposeSmooth($hDestGfx, $iWideLevel, $iTightLevel)
	If Not $g_bBlurReady Then Return False

	; Niveau 0 exclu : c'est le tampon d'emission, il n'a subi aucun filtre.
	If $iTightLevel < 1 Then $iTightLevel = 1
	If $iWideLevel > $BLUR_LEVEL_COUNT - 1 Then $iWideLevel = $BLUR_LEVEL_COUNT - 1
	If $iWideLevel < $iTightLevel Then $iWideLevel = $iTightLevel

	; Les niveaux viennent d'etre ecrits par GDI (Blur_Build) : vider sa file avant
	; que GDI+ ne lise ces pixels.
	DllCall($g_hGdi32, "bool", "GdiFlush")

	; L'accumulateur demarre sur le niveau le plus diffus, tel quel : il contient donc
	; un seul niveau, et c'est ce compte qui donne l'alpha de chaque apport.
	Local $hAcc = $g_ahBlurGpBmp[$iWideLevel]
	Local $iAccLevels = 1

	For $i = $iWideLevel - 1 To $iTightLevel Step -1
		; a) agrandissement x2 bilineaire dans le jumeau de l'etage, en ECRASANT son
		;    contenu. L'interpolation est deja posee sur ce Graphics (Blur_Create).
		_GDIPlus_GraphicsSetCompositingMode($g_ahBlurTmpGfx[$i], 1)   ; SourceCopy
		_GDIPlus_GraphicsDrawImageRect($g_ahBlurTmpGfx[$i], $hAcc, _
				0, 0, $g_aiBlurW[$i], $g_aiBlurH[$i])

		; b) apport du niveau de cet etage, a resolution identique (aucune mise a
		;    l'echelle, donc aucun palier possible) et en MOYENNE COURANTE : un alpha
		;    de 1/n sur un SourceOver donne la moyenne des n niveaux. C'est le gain de
		;    la remontee finale qui en refera une somme. Lineaire par canal, donc sans
		;    derive de teinte - voir l'en-tete pour ce que faisait le SRCPAINT d'avant.
		$iAccLevels += 1
		_GDIPlus_GraphicsSetCompositingMode($g_ahBlurTmpGfx[$i], 0)   ; SourceOver
		_GDIPlus_GraphicsDrawImageRectRect($g_ahBlurTmpGfx[$i], $g_ahBlurGpBmp[$i], _
				0, 0, $g_aiBlurW[$i], $g_aiBlurH[$i], _
				0, 0, $g_aiBlurW[$i], $g_aiBlurH[$i], _
				$g_ahBlurMeanAttr[$iAccLevels])

		; Ces pixels vont etre relus par un AUTRE Graphics (le jumeau de l'etage
		; suivant, ou la remontee finale) : la file de celui-ci doit etre videe avant.
		Layer_FlushGraphics($g_ahBlurTmpGfx[$i])

		$hAcc = $g_ahBlurTmpGpBmp[$i]
	Next

	; Remontee finale. Le gain de n rend a l'accumulateur - qui porte la MOYENNE des n
	; niveaux - la valeur de leur SOMME : c'est ici, et seulement ici, que le blend
	; redevient additif. Une multiplication par canal, donc toujours aucune derive de
	; teinte ; le depassement est clampe a 255 par canal, exactement comme le ferait
	; une addition.
	_GDIPlus_GraphicsSetInterpolationMode($hDestGfx, $CFG_GLOW_INTERP)
	_GDIPlus_GraphicsSetCompositingMode($hDestGfx, 1)      ; SourceCopy
	If $iAccLevels > 1 Then
		_GDIPlus_GraphicsDrawImageRectRect($hDestGfx, $hAcc, _
				0, 0, $g_aiBlurW[$iTightLevel], $g_aiBlurH[$iTightLevel], _
				0, 0, $g_iBlurFullW, $g_iBlurFullH, _
				$g_ahBlurGainAttr[$iAccLevels])
	Else
		; Un seul niveau : rien a moyenner, donc rien a rendre. Aucune matrice.
		_GDIPlus_GraphicsDrawImageRect($hDestGfx, $hAcc, 0, 0, $g_iBlurFullW, $g_iBlurFullH)
	EndIf
	_GDIPlus_GraphicsSetCompositingMode($hDestGfx, 0)      ; restaurer SourceOver
	Return True
EndFunc   ;==>Blur_ComposeSmooth

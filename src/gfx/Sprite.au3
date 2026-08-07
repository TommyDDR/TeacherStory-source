#include-once
#include <GDIPlus.au3>
#include "Utils.au3"
#include "Text.au3"                                ; Text_CreateGlowBitmap : le flou cuit

; =====================================================================================
;  Sprite.au3
;  Brique "sprites" de BRIQUES-BLOQUANTES.md §9 : la planche de sprites d'effets.
;
;  CE QUE FAIT LE HAXE
;  -------------------
;  Manager.hx declare la planche et la decoupe une fois pour toutes
;  (Manager.hx:32 et 362-386) :
;
;      @:bitmap("gfx/tiles.png") class GfxTiles extends BitmapData { }
;      tiles = new SpriteLib( new GfxTiles(0,0) );
;      tiles.setDefaultCenter(0.5, 0);
;      tiles.setUnit(16,16);
;      tiles.sliceUnit("hit",  0,8, 2);
;      tiles.sliceUnit("note", 2,8, 3);
;      tiles.sliceUnit("dots", 0,9, 3);
;
;  sliceUnit(groupe, xu, yu, repeatX) produit repeatX rectangles de 16x16 depuis la
;  cellule (xu, yu), vers la DROITE. D'ou les rectangles en pixels :
;
;      hit    (0,128)  (16,128)
;      note   (32,128) (48,128) (64,128)
;      dots   (0,144)  (16,144) (32,144)
;
;  La moitie haute de la planche est un atlas d'objets et d'interface : les frames
;  d'effets occupent les lignes 8 et 9 de la grille, ce qui masque leur presence.
;
;  L'ANCRE EST LE CENTRE. setDefaultCenter(0.5, 0) place l'origine en haut au centre,
;  mais TOUS les effets qui tirent de ces frames appellent s.setCenter(0.5, 0.5) juste
;  apres addChild : pour une particule, le point est donc le centre du carre de 16x16.
;
;  UNE FRAME = UN BITMAP, DECOUPE AU DEMARRAGE
;  -------------------------------------------
;  La planche entiere n'est pas gardee : chaque frame est recopiee dans son propre
;  bitmap de 16x16 et la planche est liberee. Deux raisons, dont une de correction :
;
;   1. Un blit de REGION laisse GDI+ echantillonner au-dela du rectangle source sur
;      les bords (interpolation et demi-pixel), donc baver la cellule VOISINE de
;      l'atlas dans la frame. Une frame autonome n'a pas de voisine.
;   2. C'est exactement le regime du cache de Text.au3 : un bitmap par entree, blitte
;      a sa taille naturelle, teinte et fondu par la matrice de couleur partagee.
;
;  PAS DE HALO, ET C'EST FIDELE
;  ----------------------------
;  notes - le premier effet a sprite porte - ne pose AUCUN filtre sur sa particule. Les
;  sprites ne passent donc pas par la chaine de glow : ils sont traces une seule fois,
;  avec les coeurs (cf. Renderer_DrawSprites). C'est le contraire de l'ecart assume de
;  backSnow, bombParts et streetSnow, qui n'ont pas de filtre non plus mais recoivent le
;  halo global parce qu'ils sont des BOITES et que la couche de glow est alimentee par la
;  meme liste qu'elles.
;
;  AUCUNE TEINTE NON PLUS. Les bitmaps de texte sont en blanc et la palette les colore ;
;  une frame d'atlas porte deja SES couleurs (la note de musique est dessinee), et aucun
;  des effets a sprite ne la reteinte. La matrice de couleur du blit ne sert donc qu'a
;  l'alpha (cf. Renderer_SetSpriteAlpha).
;
;  ECHELLE ET ROTATION : DES VARIANTES PRE-CUITES, JAMAIS UN BLIT TRANSFORME
;  -------------------------------------------------------------------------
;  smallExplosion, chargeBall, multiHits et slices posent un scaleX/scaleY initial
;  aleatoire sur leur sprite, et multiHits y ajoute une rotation. Un blit ne sert ni
;  l'un ni l'autre sans REECHANTILLONNER, ce que l'invariant §3.1 de PORTAGE-FX interdit
;  dans le chemin par frame (~21 ms mesures pour un seul DrawImage a l'echelle).
;
;  C'est la piste 1 de BRIQUES-BLOQUANTES §9 qui est retenue : chaque frame concernee est
;  pre-cuite en $CFG_SPRITE_SCALE_STEPS x $CFG_SPRITE_ANGLE_STEPS variantes autonomes, et
;  la frame de rendu prend la plus proche. Elle ne fait donc QUE des blits 1:1, comme pour
;  notes - qui, n'ayant ni echelle ni rotation, continue d'utiliser la frame nue et ne paie
;  rien de tout ceci.
;
;  LA CUISSON EST UNE BOUCLE DE PIXELS, PAS UN DRAWIMAGE. Trois raisons : elle ne depend
;  d'aucun reglage d'interpolation GDI+ (le voisin le plus proche est exactement ce que
;  Flash fait d'un Bitmap a smoothing=false) ; son cout est previsible et proportionnel a
;  la surface DESTINATION, quand celui du redimensionnement GDI+ ne l'est pas ; et elle
;  transporte le canal alpha tel quel, sans premultiplication a defaire. C'est le meme
;  choix que Text_WhitenAlpha, pour les memes raisons.
;
;  LE HALO EST CUIT PAR ECHELLE, PAS PAR ORIENTATION. multiHits pose un GlowFilter sur SA
;  PARTICULE (et non sur un enfant immobile comme les effets de texte) : il tourne donc
;  avec elle. Mais un flou de 4 px sur une etoile de 16 px efface l'essentiel de ce que la
;  rotation change, et cuire 16 halos par echelle doublerait la table pour un flou. Une
;  seule orientation sert les seize - l'ecart est documente, pas silencieux.
; =====================================================================================

; Les trois groupes de sliceUnit(), plus un QUATRIEME qui ne vient pas de la planche.
;
; $SPR_GROUP_HELLO est le premier groupe de frames AUTONOMES : `lib.Bonjour` est un
; symbole de la bibliotheque du SWF (une frame par langue), pas une cellule d'atlas, et
; ses trois images sont des fichiers a part dans gfx/. Le groupe se remplit donc par
; Sprite_LoadFile() et non par Sprite_SliceUnit(), mais il occupe les memes slots et se
; blitte par le meme chemin - le rendu ne sait pas d'ou vient une frame.
;
; $SPR_GROUP_PERDU et $SPR_GROUP_OBJET sont les deux autres groupes autonomes, ceux de
; floatingObject : `lib.Perdu` est une image du dossier fla, `lib.ObjetsPerdus` un clip de
; 17 images de _gfx.swf dont la timeline ne montre que sept objets (cf. le pave
; FLOATINGOBJECT d'Utils.au3). Ils sont separes parce que le source tire ENTRE les deux,
; puis une frame dans le second seulement.
Global Const $SPR_GROUP_HIT   = 0
Global Const $SPR_GROUP_NOTE  = 1
Global Const $SPR_GROUP_DOTS  = 2
Global Const $SPR_GROUP_HELLO = 3
Global Const $SPR_GROUP_PERDU = 4
Global Const $SPR_GROUP_OBJET = 5
Global Const $SPR_GROUP_COUNT = 6

; Nombre total de frames : 2 (hit) + 3 (note) + 3 (dots) + 3 (hello) + 1 (perdu)
; + 7 (objets perdus). Les slots sont numerotes a partir de 1, 0 signifiant "pas de sprite"
; cote particule - comme les slots de Text.au3.
Global Const $SPR_FRAME_COUNT = 19

Global $g_ahSpriteBmp[$SPR_FRAME_COUNT + 1]        ; bitmap 16x16 appartenant au module
Global $g_aiSpriteW[$SPR_FRAME_COUNT + 1]
Global $g_aiSpriteH[$SPR_FRAME_COUNT + 1]
; setCenter(0.5, 0.5) precalcule : le blit se fait a (x + offX, y + offY), l'emission ne
; fait donc qu'une addition. Entiers, comme le recentrage des textes.
Global $g_aiSpriteOffX[$SPR_FRAME_COUNT + 1]
Global $g_aiSpriteOffY[$SPR_FRAME_COUNT + 1]

Global $g_aiSpriteGroupBase[$SPR_GROUP_COUNT]      ; premier slot du groupe
Global $g_aiSpriteGroupCount[$SPR_GROUP_COUNT]     ; nombre de frames du groupe
Global $g_bSpriteReady = False

; ---- Variantes d'echelle et d'orientation (cf. le pave en tete) ----------------------
; Table plate : variante = slot * $SPR_VAR_PER_FRAME + echelle * ANGLE_STEPS + angle.
; Une frame sans variantes garde toutes ses entrees a 0 et se blitte nue.
Global Const $SPR_VAR_PER_FRAME = $CFG_SPRITE_SCALE_STEPS * $CFG_SPRITE_ANGLE_STEPS
Global Const $SPR_VAR_TOTAL = ($SPR_FRAME_COUNT + 1) * $SPR_VAR_PER_FRAME
Global $g_ahSpriteVarBmp[$SPR_VAR_TOTAL]           ; bitmap autonome, 0 = pas de variante
; "Cette frame a des variantes" - un booleen par frame, et non le test du premier palier :
; une frame ne cuit que la plage d'echelles qu'elle utilise, son palier 0 peut donc etre
; legitimement vide. C'est ce drapeau que lit Sprite_PickVariant pour decider entre la
; table et le blit nu.
Global $g_abSpriteHasVar[$SPR_FRAME_COUNT + 1]
Global $g_aiSpriteVarW[$SPR_VAR_TOTAL]
Global $g_aiSpriteVarH[$SPR_VAR_TOTAL]
Global $g_aiSpriteVarOffX[$SPR_VAR_TOTAL]          ; setCenter(0.5,0.5) precalcule
Global $g_aiSpriteVarOffY[$SPR_VAR_TOTAL]

; Halo cuit, une entree par (frame, echelle) : l'orientation ne le change pas assez pour
; qu'il vaille seize fois plus cher.
Global Const $SPR_GLOW_TOTAL = ($SPR_FRAME_COUNT + 1) * $CFG_SPRITE_SCALE_STEPS
Global $g_ahSpriteGlowBmp[$SPR_GLOW_TOTAL]
Global $g_aiSpriteGlowW[$SPR_GLOW_TOTAL]
Global $g_aiSpriteGlowH[$SPR_GLOW_TOTAL]
Global $g_aiSpriteGlowOffX[$SPR_GLOW_TOTAL]
Global $g_aiSpriteGlowOffY[$SPR_GLOW_TOTAL]
; Le produit alpha * strength du GlowFilter de l'effet, applique AU BLIT. Il est porte par
; le halo et non par la particule, exactement comme le "strength" des textes est porte par
; le slot de cache et pose par Text_GetSlot : ces deux nombres appartiennent au filtre, pas
; a la particule, et une frame d'atlas n'est tiree que par un effet a la fois.
Global $g_afSpriteGlowGain[$SPR_GLOW_TOTAL]

; =====================================================================================
;  DEMARRAGE / LIBERATION
; =====================================================================================

; A appeler apres _GDIPlus_Startup et avant tout emetteur a sprite. L'absence du
; fichier laisse le module simplement non pret : les emetteurs n'attachent alors aucun
; sprite a leurs particules (elles restent invisibles), jamais un handle mort - le meme
; repli que le cache de Text.au3 quand il est plein.
Func Sprite_Startup()
	Sprite_Dispose()

	; Game_ProjectPath et non @ScriptDir : le jeu tourne depuis src/, ses assets
	; vivent un cran au-dessus. C'est le meme resolveur que Render_LoadImage.
	Local $sDir = Game_ProjectPath($CFG_SPRITE_DIR) & "\"
	Local $sPath = $sDir & $CFG_SPRITE_FILE
	If Not FileExists($sPath) Then Return

	Local $hSheet = _GDIPlus_ImageLoadFromFile($sPath)
	If @error Or $hSheet = 0 Then Return

	; La table de sliceUnit() de Manager.hx, dans son ordre. Une ligne par groupe :
	; cellule de depart (xu, yu) et nombre de frames vers la droite.
	Local $iNext = 1
	$iNext = Sprite_SliceUnit($hSheet, $SPR_GROUP_HIT, 0, 8, 2, $iNext)
	$iNext = Sprite_SliceUnit($hSheet, $SPR_GROUP_NOTE, 2, 8, 3, $iNext)
	$iNext = Sprite_SliceUnit($hSheet, $SPR_GROUP_DOTS, 0, 9, 3, $iNext)

	; La planche ne sert plus : chaque frame est autonome (cf. le pave en tete).
	_GDIPlus_ImageDispose($hSheet)

	; Les trois frames de `lib.Bonjour`, qui ne viennent pas de la planche. L'ordre est
	; celui du gotoAndStop de hello : 1 = fr, 2 = en, 3 = es. Un fichier absent laisse son
	; slot vide et le groupe plus court - hello n'attachera alors rien a sa particule.
	Local $aHello[3] = [$CFG_SPRITE_HELLO_FR, $CFG_SPRITE_HELLO_EN, $CFG_SPRITE_HELLO_ES]
	$iNext = Sprite_LoadFiles($sDir, $SPR_GROUP_HELLO, $aHello, $iNext)

	; Les huit frames de floatingObject : `lib.Perdu` seule d'un cote, les sept objets du
	; clip `lib.ObjetsPerdus` de l'autre. Deux groupes et non un seul parce que le source
	; choisit d'abord entre les deux symboles, puis une frame dans le second seulement.
	Local $aPerdu[1] = [$CFG_SPRITE_PERDU]
	$iNext = Sprite_LoadFiles($sDir, $SPR_GROUP_PERDU, $aPerdu, $iNext)
	Local $aObjets[7] = [$CFG_SPRITE_OBJET_0, $CFG_SPRITE_OBJET_1, $CFG_SPRITE_OBJET_2, _
			$CFG_SPRITE_OBJET_3, $CFG_SPRITE_OBJET_4, $CFG_SPRITE_OBJET_5, $CFG_SPRITE_OBJET_6]
	$iNext = Sprite_LoadFiles($sDir, $SPR_GROUP_OBJET, $aObjets, $iNext)

	$g_bSpriteReady = ($g_ahSpriteBmp[1] <> 0)
	Utils_RegisterDisposer("Sprite_Dispose")

	; Variantes d'echelle et d'orientation : SEULES les frames que multiHits et
	; smallExplosion tirent de l'atlas en ont besoin. Les cuire toutes serait payer une
	; table entiere par frame pour des effets non portes ; slices (frame 0 du groupe "hit")
	; et chargeBall les demanderont a leur tour.
	;
	; La frame "hit" 1 cuit TOUTE la table : multiHits n'en utilise que le bas ([0.1, 1.1])
	; mais le flash de smallExplosion monte a 2.0, et celui de palmLight aussi.
	Sprite_BuildVariants(Sprite_GetFrame($SPR_GROUP_HIT, 1))
	; La frame "hit" 0 est la SEULE du portage qui ne soit pas la 1, et slices est son seul
	; client : son echelle part de rnd(0.8,2) et descend a 0.4 sous ds = -0.04, donc toute
	; la table lui sert aussi. C'est le second groupe le plus cher a cuire, pour la meme
	; raison que le premier - le cout suit le carre de l'echelle.
	Sprite_BuildVariants(Sprite_GetFrame($SPR_GROUP_HIT, 0))
	; Les trois frames "dots" n'en cuisent que le bas : leur echelle est TIREE UNE FOIS
	; entre 0.5 et 1.0 et n'est jamais animee, les paliers au-dela ne seraient jamais
	; demandes. Cf. le pave $CFG_SPRITE_SCALE_STEPS d'Utils.au3 - le cout suit le carre de
	; l'echelle, cette borne divise leur cuisson par quatre.
	For $iFrame = 0 To $g_aiSpriteGroupCount[$SPR_GROUP_DOTS] - 1
		Sprite_BuildVariants(Sprite_GetFrame($SPR_GROUP_DOTS, $iFrame), 0, $CFG_SPRITE_DOTS_MAX_STEP)
	Next

	; Les huit frames de floatingObject : UN SEUL PALIER D'ECHELLE et ses seize orientations.
	; L'objet perdu ne pose aucun ds - il ne demande la table que pour TOURNER (dr = rnd(0.2,1)
	; degres par frame) - et cuire les quatorze paliers pour un seul utile serait payer une
	; table entiere par frame pour rien. Le palier est celui que Sprite_PickVariant designe
	; pour une echelle de 1 : la formule est recopiee ici, les deux doivent se suivre.
	;
	; L'echelle CUITE de ce palier vaut 1.05 et non 1.00 - c'est la quantification de la
	; brique, la meme que subissent multiHits et smallExplosion, et non un ecart propre a cet
	; effet. Les objets sont blittes 5 % plus gros que dans le SWF.
	;
	; Sans halo : leur seul filtre est un BlurFilter (cf. le pave FLOATINGOBJECT).
	Local $iUnitStep = Int(1 / $CFG_SPRITE_SCALE_STEP + 0.5) - 1
	Sprite_BuildVariants(Sprite_GetFrame($SPR_GROUP_PERDU, 0), $iUnitStep, $iUnitStep, False)
	For $iFrame = 0 To $g_aiSpriteGroupCount[$SPR_GROUP_OBJET] - 1
		Sprite_BuildVariants(Sprite_GetFrame($SPR_GROUP_OBJET, $iFrame), $iUnitStep, $iUnitStep, False)
	Next
EndFunc   ;==>Sprite_Startup

; Decoupe $iRepeatX frames de $CFG_SPRITE_UNIT carre depuis la cellule ($iXu, $iYu) de la
; planche, vers la droite, dans les slots a partir de $iSlot. Retourne le slot suivant.
Func Sprite_SliceUnit($hSheet, $iGroup, $iXu, $iYu, $iRepeatX, $iSlot)
	$g_aiSpriteGroupBase[$iGroup] = $iSlot
	$g_aiSpriteGroupCount[$iGroup] = 0

	Local $iUnit = $CFG_SPRITE_UNIT
	Local $hBmp
	For $iFrame = 0 To $iRepeatX - 1
		If $iSlot > $SPR_FRAME_COUNT Then ExitLoop
		$hBmp = Sprite_CopyRegion($hSheet, ($iXu + $iFrame) * $iUnit, $iYu * $iUnit, $iUnit, $iUnit)
		If $hBmp = 0 Then ExitLoop

		$g_ahSpriteBmp[$iSlot] = $hBmp
		$g_aiSpriteW[$iSlot] = $iUnit
		$g_aiSpriteH[$iSlot] = $iUnit
		; s.setCenter(0.5, 0.5) : le point de la particule est le CENTRE du carre.
		$g_aiSpriteOffX[$iSlot] = Int(-$iUnit * 0.5)
		$g_aiSpriteOffY[$iSlot] = Int(-$iUnit * 0.5)

		$g_aiSpriteGroupCount[$iGroup] += 1
		$iSlot += 1
	Next
	Return $iSlot
EndFunc   ;==>Sprite_SliceUnit

; Charge un groupe de frames AUTONOMES depuis des fichiers de $sDir, dans les slots a
; partir de $iSlot. Retourne le slot suivant.
;
; C'est le pendant de Sprite_SliceUnit() pour les symboles qui ne sont pas dans l'atlas.
; Deux differences, et une seule compte :
;
;  - la taille vient de l'IMAGE et non de $CFG_SPRITE_UNIT. Le tableau de frames la portait
;    deja par slot, il n'y avait rien a changer au rendu ;
;  - L'ANCRE EST LE COIN HAUT-GAUCHE, pas le centre. Les effets d'atlas appellent tous
;    setCenter(0.5, 0.5) juste apres getSprite ; hello, lui, fait `p.addChild(mc)` et RIEN
;    d'autre - c'est donc le point d'enregistrement du symbole qui s'applique, et celui
;    d'un symbole de bibliotheque construit sur une image posee a l'origine est son coin
;    haut-gauche. C'est la seule chose que les sources ne permettent pas de verifier.
;
; Un fichier manquant est saute : le groupe est simplement plus court, jamais un slot a
; handle mort.
Func Sprite_LoadFiles($sDir, $iGroup, ByRef $asFiles, $iSlot)
	$g_aiSpriteGroupBase[$iGroup] = $iSlot
	$g_aiSpriteGroupCount[$iGroup] = 0

	Local $sPath, $hImg, $iW, $iH, $hBmp
	For $iFile = 0 To UBound($asFiles) - 1
		If $iSlot > $SPR_FRAME_COUNT Then ExitLoop
		$sPath = $sDir & $asFiles[$iFile]
		If Not FileExists($sPath) Then ContinueLoop

		$hImg = _GDIPlus_ImageLoadFromFile($sPath)
		If @error Or $hImg = 0 Then ContinueLoop

		$iW = _GDIPlus_ImageGetWidth($hImg)
		$iH = _GDIPlus_ImageGetHeight($hImg)
		; Meme recopie que pour une cellule d'atlas : la frame doit etre autonome et en
		; $PXF_32ARGB, la source d'un DrawImage a matrice de couleur.
		$hBmp = Sprite_CopyRegion($hImg, 0, 0, $iW, $iH)
		_GDIPlus_ImageDispose($hImg)
		If $hBmp = 0 Then ContinueLoop

		$g_ahSpriteBmp[$iSlot] = $hBmp
		$g_aiSpriteW[$iSlot] = $iW
		$g_aiSpriteH[$iSlot] = $iH
		$g_aiSpriteOffX[$iSlot] = 0                ; ancre : le coin haut-gauche
		$g_aiSpriteOffY[$iSlot] = 0

		$g_aiSpriteGroupCount[$iGroup] += 1
		$iSlot += 1
	Next
	Return $iSlot
EndFunc   ;==>Sprite_LoadFiles

; Recopie une region de la planche dans un bitmap autonome. 0 en cas d'echec.
;
; Format $PXF_32ARGB (NON premultiplie) et non PARGB, exactement comme les bitmaps de
; Text.au3 : ces frames sont la SOURCE d'un DrawImage avec matrice de couleur, et une
; matrice s'applique a des composantes non premultipliees.
;
; SourceCopy et NearestNeighbor : la recopie doit etre exacte, canal alpha compris. Un
; SourceOver sur une surface vide melangerait la frame avec du noir transparent.
Func Sprite_CopyRegion($hSheet, $iSrcX, $iSrcY, $iW, $iH)
	Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $PXF_32ARGB)
	If $hBmp = 0 Then Return 0
	Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBmp)
	If $hGfx = 0 Then
		_GDIPlus_ImageDispose($hBmp)
		Return 0
	EndIf

	_GDIPlus_GraphicsSetInterpolationMode($hGfx, 5)             ; NearestNeighbor
	_GDIPlus_GraphicsSetPixelOffsetMode($hGfx, 2)               ; Half
	_GDIPlus_GraphicsSetCompositingMode($hGfx, 1)               ; SourceCopy
	_GDIPlus_GraphicsClear($hGfx, 0x00000000)
	_GDIPlus_GraphicsDrawImageRectRect($hGfx, $hSheet, $iSrcX, $iSrcY, $iW, $iH, 0, 0, $iW, $iH)
	_GDIPlus_GraphicsDispose($hGfx)

	Return $hBmp
EndFunc   ;==>Sprite_CopyRegion

; =====================================================================================
;  VARIANTES D'ECHELLE ET D'ORIENTATION
;  Cf. le pave en tete pour le POURQUOI (l'invariant §3.1) et le pave
;  $CFG_SPRITE_SCALE_STEPS d'Utils.au3 pour le choix des deux quantifications.
; =====================================================================================

; Cuit les variantes d'une frame sur la plage de paliers d'echelle [$iFirstStep,
; $iLastStep], plus son halo pour chacun d'eux. Sans effet si le slot est nul (module non
; pret) ou si la plage a deja ete cuite.
;
; LA PLAGE EST UN PARAMETRE parce que le cout d'une variante suit sa SURFACE, donc le carre
; de l'echelle : cuire les quatorze paliers pour une frame qui n'en demande que sept coute
; quatre fois trop cher (cf. le pave $CFG_SPRITE_SCALE_STEPS d'Utils.au3). Les paliers hors
; plage gardent leur bitmap a zero ; Renderer_DrawSprites saute deja une variante nulle, et
; Sprite_PickGlow rend -1 pour un halo nul.
;
; A APPELER AU DEMARRAGE, jamais depuis un emetteur ni depuis la frame de rendu : c'est
; une recopie de quelques dizaines de milliers de pixels et autant de flous que de paliers.
; $bBakeGlow = False cuit les variantes SANS leur halo. Un seul client : floatingObject, dont
; le seul filtre est un BlurFilter - un flou n'est pas un halo, et lui en cuire un donnerait
; a l'objet une aura teintee que le SWF ne lui donne pas. Sprite_PickGlow rend alors -1 et
; l'objet se blitte seul (cf. le pave FLOATINGOBJECT d'Utils.au3).
Func Sprite_BuildVariants($iSlot, $iFirstStep = 0, $iLastStep = $CFG_SPRITE_SCALE_STEPS - 1, _
		$bBakeGlow = True)
	If $iSlot <= 0 Or $iSlot > $SPR_FRAME_COUNT Then Return
	If $iFirstStep < 0 Then $iFirstStep = 0
	If $iLastStep > $CFG_SPRITE_SCALE_STEPS - 1 Then $iLastStep = $CFG_SPRITE_SCALE_STEPS - 1
	Local $iBase = $iSlot * $SPR_VAR_PER_FRAME
	; Le temoin de "deja cuites" est le PREMIER palier de la plage demandee, pas le palier
	; 0 : une frame peut n'avoir cuit que le haut de la table.
	If $g_ahSpriteVarBmp[$iBase + $iFirstStep * $CFG_SPRITE_ANGLE_STEPS] <> 0 Then Return

	; La frame source est lue UNE fois dans un tableau plat : la boucle de cuisson y accede
	; des dizaines de milliers de fois, et un acces tableau AutoIt coute la moitie d'un
	; DllStructGetData.
	Local $iSrcW = $g_aiSpriteW[$iSlot], $iSrcH = $g_aiSpriteH[$iSlot]
	Local $aSrc = Sprite_ReadPixels($g_ahSpriteBmp[$iSlot], $iSrcW, $iSrcH)
	If Not IsArray($aSrc) Then Return

	Local $fAngleStep = $UTIL_TWO_PI / $CFG_SPRITE_ANGLE_STEPS
	Local $iGlowBase = $iSlot * $CFG_SPRITE_SCALE_STEPS
	Local $fScale, $iVar, $iW, $iH, $hBmp, $iPad, $iGW, $iGH, $hGlow

	For $iS = $iFirstStep To $iLastStep
		$fScale = ($iS + 1) * $CFG_SPRITE_SCALE_STEP
		For $iA = 0 To $CFG_SPRITE_ANGLE_STEPS - 1
			$iW = 0
			$iH = 0
			$hBmp = Sprite_BakeTransformed($aSrc, $iSrcW, $iSrcH, $fScale, $iA * $fAngleStep, $iW, $iH)
			If $hBmp = 0 Then ContinueLoop

			$iVar = $iBase + $iS * $CFG_SPRITE_ANGLE_STEPS + $iA
			$g_ahSpriteVarBmp[$iVar] = $hBmp
			$g_aiSpriteVarW[$iVar] = $iW
			$g_aiSpriteVarH[$iVar] = $iH
			$g_aiSpriteVarOffX[$iVar] = Int(-$iW * 0.5)
			$g_aiSpriteVarOffY[$iVar] = Int(-$iH * 0.5)
		Next

		; Halo de cette echelle, cuit sur la variante NON TOURNEE (cf. le pave en tete).
		If Not $bBakeGlow Then ContinueLoop
		$iVar = $iBase + $iS * $CFG_SPRITE_ANGLE_STEPS
		If $g_ahSpriteVarBmp[$iVar] = 0 Then ContinueLoop
		$iPad = $CFG_SPRITE_GLOW_BLUR * $CFG_TEXT_GLOW_PAD_FACTOR
		$iGW = 0
		$iGH = 0
		$hGlow = Text_CreateGlowBitmap($g_ahSpriteVarBmp[$iVar], $g_aiSpriteVarW[$iVar], _
				$g_aiSpriteVarH[$iVar], $CFG_SPRITE_GLOW_BLUR, $iPad, $iGW, $iGH)
		If $hGlow = 0 Then ContinueLoop

		$g_ahSpriteGlowBmp[$iGlowBase + $iS] = $hGlow
		$g_aiSpriteGlowW[$iGlowBase + $iS] = $iGW
		$g_aiSpriteGlowH[$iGlowBase + $iS] = $iGH
		$g_afSpriteGlowGain[$iGlowBase + $iS] = 1
		; Le halo deborde du coeur de la marge de flou, sur les deux axes.
		$g_aiSpriteGlowOffX[$iGlowBase + $iS] = $g_aiSpriteVarOffX[$iVar] - $iPad
		$g_aiSpriteGlowOffY[$iGlowBase + $iS] = $g_aiSpriteVarOffY[$iVar] - $iPad
	Next
	$g_abSpriteHasVar[$iSlot] = True
EndFunc   ;==>Sprite_BuildVariants

; Index de la variante la plus proche d'une (echelle, orientation), ou -1 si la frame n'en
; a pas ou si l'echelle est tombee sous la moitie du plus petit palier - auquel cas il n'y
; a plus rien a dessiner.
;
; SEULE FONCTION DE CE MODULE APPELEE PAR FRAME. Deux divisions, deux arrondis, deux
; bornages : c'est le prix de la quantification, et il est paye par les seules particules
; qui portent une echelle ou une rotation.
Func Sprite_PickVariant($iSlot, $fScale, $fRot)
	If $iSlot <= 0 Or $iSlot > $SPR_FRAME_COUNT Then Return -1
	If Not $g_abSpriteHasVar[$iSlot] Then Return -1  ; frame sans variantes : blit nu
	Local $iBase = $iSlot * $SPR_VAR_PER_FRAME

	Local $iS = Int($fScale / $CFG_SPRITE_SCALE_STEP + 0.5) - 1
	If $iS < 0 Then Return -1                        ; plus petit que le demi-palier
	If $iS >= $CFG_SPRITE_SCALE_STEPS Then $iS = $CFG_SPRITE_SCALE_STEPS - 1

	; L'angle est ramene dans [0, 2pi[ AVANT le decoupage : dr peut etre negatif et
	; l'accumulation depasse un tour en quelques secondes.
	Local $fTurns = $fRot / $UTIL_TWO_PI
	Local $fWrapped = ($fTurns - Floor($fTurns)) * $UTIL_TWO_PI
	Local $iA = Int($fWrapped * $CFG_SPRITE_ANGLE_STEPS / $UTIL_TWO_PI + 0.5)
	If $iA >= $CFG_SPRITE_ANGLE_STEPS Then $iA = 0   ; l'arrondi peut viser le tour complet

	Return $iBase + $iS * $CFG_SPRITE_ANGLE_STEPS + $iA
EndFunc   ;==>Sprite_PickVariant

; Index du halo cuit d'une (frame, echelle), ou -1. Meme quantification d'echelle que
; ci-dessus : les deux index se calculent ensemble a l'emission.
Func Sprite_PickGlow($iSlot, $fScale)
	If $iSlot <= 0 Or $iSlot > $SPR_FRAME_COUNT Then Return -1
	Local $iS = Int($fScale / $CFG_SPRITE_SCALE_STEP + 0.5) - 1
	If $iS < 0 Then Return -1
	If $iS >= $CFG_SPRITE_SCALE_STEPS Then $iS = $CFG_SPRITE_SCALE_STEPS - 1
	Local $i = $iSlot * $CFG_SPRITE_SCALE_STEPS + $iS
	If $g_ahSpriteGlowBmp[$i] = 0 Then Return -1
	Return $i
EndFunc   ;==>Sprite_PickGlow

; Pose le gain du halo cuit d'une frame - le produit alpha * strength du GlowFilter que
; l'effet appelant met sur sa particule. A appeler depuis l'emetteur, comme le $fStrength
; de Text_GetSlot ; il vaut 1 tant que personne ne l'a pose.
Func Sprite_SetGlowGain($iSlot, $fGain)
	If $iSlot <= 0 Or $iSlot > $SPR_FRAME_COUNT Then Return
	Local $iBase = $iSlot * $CFG_SPRITE_SCALE_STEPS
	For $iS = 0 To $CFG_SPRITE_SCALE_STEPS - 1
		$g_afSpriteGlowGain[$iBase + $iS] = $fGain
	Next
EndFunc   ;==>Sprite_SetGlowGain

; Lit un bitmap dans un tableau plat de dwords ARGB (ligne par ligne, sans padding).
; Rend 0 en cas d'echec.
Func Sprite_ReadPixels($hBmp, $iW, $iH)
	If $hBmp = 0 Or $iW < 1 Or $iH < 1 Then Return 0
	Local $tData = _GDIPlus_BitmapLockBits($hBmp, 0, 0, $iW, $iH, $GDIP_ILMREAD, $PXF_32ARGB)
	If @error Then Return 0

	Local $iPitch = DllStructGetData($tData, "Stride") / 4
	Local $tPix = DllStructCreate("dword[" & ($iPitch * $iH) & "]", DllStructGetData($tData, "Scan0"))
	Local $aOut[$iW * $iH]
	Local $iRow, $iOut = 0
	For $y = 0 To $iH - 1
		$iRow = $y * $iPitch
		For $x = 0 To $iW - 1
			$aOut[$iOut] = DllStructGetData($tPix, 1, $iRow + $x + 1)
			$iOut += 1
		Next
	Next

	_GDIPlus_BitmapUnlockBits($hBmp, $tData)
	Return $aOut
EndFunc   ;==>Sprite_ReadPixels

; Cuit une copie mise a l'echelle et tournee d'une frame lue par Sprite_ReadPixels.
; Rend un bitmap $PXF_32ARGB autonome (0 en cas d'echec) et ses dimensions par ByRef.
; L'appelant en est PROPRIETAIRE.
;
; Voisin le plus proche par cartographie INVERSE : chaque pixel de destination va chercher
; son pixel source, ce qui ne laisse aucun trou - l'inverse (parcourir la source) en
; laisserait des que l'echelle depasse 1. C'est exactement ce que Flash fait d'un Bitmap a
; smoothing = false, donc le rendu attendu pour ces frames de pixel art.
Func Sprite_BakeTransformed(ByRef $aSrc, $iSrcW, $iSrcH, $fScale, $fAngle, ByRef $iW, ByRef $iH)
	$iW = 0
	$iH = 0
	Local $fCos = Cos($fAngle), $fSin = Sin($fAngle)

	; Boite englobante du carre source tourne puis mis a l'echelle.
	Local $fAbsCos = Abs($fCos), $fAbsSin = Abs($fSin)
	Local $iDstW = Ceiling(($iSrcW * $fAbsCos + $iSrcH * $fAbsSin) * $fScale)
	Local $iDstH = Ceiling(($iSrcW * $fAbsSin + $iSrcH * $fAbsCos) * $fScale)
	If $iDstW < 1 Or $iDstH < 1 Then Return 0

	Local $hOut = _GDIPlus_BitmapCreateFromScan0($iDstW, $iDstH, $PXF_32ARGB)
	If $hOut = 0 Then Return 0
	Local $tData = _GDIPlus_BitmapLockBits($hOut, 0, 0, $iDstW, $iDstH, $GDIP_ILMWRITE, $PXF_32ARGB)
	If @error Then
		_GDIPlus_ImageDispose($hOut)
		Return 0
	EndIf

	Local $iPitch = DllStructGetData($tData, "Stride") / 4
	Local $tPix = DllStructCreate("dword[" & ($iPitch * $iDstH) & "]", DllStructGetData($tData, "Scan0"))

	; Centres des deux images : la rotation se fait autour du centre, l'ancre aussi.
	Local $fDstCx = $iDstW * 0.5, $fDstCy = $iDstH * 0.5
	Local $fSrcCx = $iSrcW * 0.5, $fSrcCy = $iSrcH * 0.5
	Local $fInv = 1 / $fScale
	Local $fCx, $fCy, $iSx, $iSy, $iArgb, $iRow

	For $y = 0 To $iDstH - 1
		$iRow = $y * $iPitch
		$fCy = $y + 0.5 - $fDstCy
		For $x = 0 To $iDstW - 1
			$fCx = $x + 0.5 - $fDstCx
			; Rotation INVERSE (l'endroit etant x*cos - y*sin, y*sin + x*cos, comme les
			; sommets des boites de Particle.au3), puis retour a l'echelle 1.
			$iSx = Int(($fCx * $fCos + $fCy * $fSin) * $fInv + $fSrcCx)
			If $iSx < 0 Or $iSx >= $iSrcW Then ContinueLoop
			$iSy = Int((-$fCx * $fSin + $fCy * $fCos) * $fInv + $fSrcCy)
			If $iSy < 0 Or $iSy >= $iSrcH Then ContinueLoop
			$iArgb = $aSrc[$iSy * $iSrcW + $iSx]
			If $iArgb <> 0 Then DllStructSetData($tPix, 1, $iArgb, $iRow + $x + 1)
		Next
	Next

	_GDIPlus_BitmapUnlockBits($hOut, $tData)
	$iW = $iDstW
	$iH = $iDstH
	Return $hOut
EndFunc   ;==>Sprite_BakeTransformed

; Cuit une copie autonome d'une frame d'atlas, a l'echelle et a l'orientation demandees.
; Meme resultat que Sprite_BakeTransformed, mais depuis un SLOT : c'est l'entree utilisee
; hors table de variantes (l'objet d'affichage de blinkMC et de teint, dont l'echelle
; depasse le plus grand palier). L'appelant est proprietaire du bitmap rendu.
Func Sprite_BakeFrame($iSlot, $fScale, $fAngle, ByRef $iW, ByRef $iH)
	$iW = 0
	$iH = 0
	If $iSlot <= 0 Or $iSlot > $SPR_FRAME_COUNT Then Return 0
	Local $aSrc = Sprite_ReadPixels($g_ahSpriteBmp[$iSlot], $g_aiSpriteW[$iSlot], $g_aiSpriteH[$iSlot])
	If Not IsArray($aSrc) Then Return 0
	Return Sprite_BakeTransformed($aSrc, $g_aiSpriteW[$iSlot], $g_aiSpriteH[$iSlot], _
			$fScale, $fAngle, $iW, $iH)
EndFunc   ;==>Sprite_BakeFrame

; Idempotent et independant de l'ordre, comme tous les disposers (PORTAGE-FX §3.8).
Func Sprite_Dispose()
	For $i = 0 To $SPR_VAR_TOTAL - 1
		If $g_ahSpriteVarBmp[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahSpriteVarBmp[$i])
			$g_ahSpriteVarBmp[$i] = 0
		EndIf
	Next
	For $i = 0 To $SPR_GLOW_TOTAL - 1
		If $g_ahSpriteGlowBmp[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahSpriteGlowBmp[$i])
			$g_ahSpriteGlowBmp[$i] = 0
		EndIf
	Next
	For $i = 1 To $SPR_FRAME_COUNT
		If $g_ahSpriteBmp[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahSpriteBmp[$i])
			$g_ahSpriteBmp[$i] = 0
		EndIf
		$g_abSpriteHasVar[$i] = False
	Next
	For $i = 0 To $SPR_GROUP_COUNT - 1
		$g_aiSpriteGroupBase[$i] = 0
		$g_aiSpriteGroupCount[$i] = 0
	Next
	$g_bSpriteReady = False
EndFunc   ;==>Sprite_Dispose

; =====================================================================================
;  ACCES AUX FRAMES
;  Les deux fonctions rendent un SLOT (>= 1), ou 0 si le module n'est pas pret - valeur
;  que Particle_SetSprite ignore, laissant la particule sans sprite.
; =====================================================================================

; getSprite(groupe, frame) de SpriteLib. La frame est bornee au groupe.
Func Sprite_GetFrame($iGroup, $iFrame)
	If Not $g_bSpriteReady Then Return 0
	If $iGroup < 0 Or $iGroup >= $SPR_GROUP_COUNT Then Return 0
	Local $iCount = $g_aiSpriteGroupCount[$iGroup]
	If $iCount <= 0 Then Return 0
	If $iFrame < 0 Then $iFrame = 0
	If $iFrame >= $iCount Then $iFrame = $iCount - 1
	Return $g_aiSpriteGroupBase[$iGroup] + $iFrame
EndFunc   ;==>Sprite_GetFrame

; getSpriteRandom(groupe, Std.random) : une frame TIREE UNIFORMEMENT parmi celles du
; groupe. Std.random(n) rend 0..n-1, donc Random(0, n-1, 1) ici.
Func Sprite_GetRandomFrame($iGroup)
	If Not $g_bSpriteReady Then Return 0
	If $iGroup < 0 Or $iGroup >= $SPR_GROUP_COUNT Then Return 0
	Local $iCount = $g_aiSpriteGroupCount[$iGroup]
	If $iCount <= 0 Then Return 0
	Return $g_aiSpriteGroupBase[$iGroup] + Random(0, $iCount - 1, 1)
EndFunc   ;==>Sprite_GetRandomFrame

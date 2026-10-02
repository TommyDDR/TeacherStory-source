#include-once
#include <GDIPlus.au3>
#include "Utils.au3"
#include "Blur.au3"
#include "Text.au3"
#include "Sprite.au3"

; =====================================================================================
;  Renderer.au3
;  Chaine de buffers, batching des particules et composition de la couche d'effets.
;
;  CHAINE DE RENDU (aucun dessin direct dans la fenetre pendant la frame) :
;
;      particules (pool CPU)
;            |
;            +--> couche NETTE   : DIB 32bpp top-down + memory DC + Graphics GDI+
;            |                     (rectangles blancs pleine resolution)
;            +--> couche GLOW    : niveau 0 de la chaine Blur (1/2 resolution)
;                                  |
;                                  +--> reductions 1/4 1/8 1/16 1/32
;                                          |
;      BACKBUFFER LOGIQUE (DIB 32bpp + memory DC + Graphics GDI+)
;            ^     ^                       |
;            |     +-----------------------+  re-agrandissement bilineaire (SourceOver)
;            |
;            +--- BitBlt SRCPAINT de la couche nette  (= dst OR src : blend ADDITIF)
;            |
;      Le backbuffer EST la sortie du moteur : il n'y a plus ni couche de
;      presentation, ni HUD, ni blit vers une fenetre. L'hote le recupere par
;      Renderer_GetBackDC() et le compose dans la zone de jeu (cf. Gfx_Composite).
;
;  Le blend additif du coeur des particules est realise par l'operation raster
;  SRCPAINT de GDI (dst = dst OR src). Sur un fond noir avec des particules
;  blanches, le OU bit a bit sature exactement comme une addition clampee, pour
;  le cout d'un unique blit plein ecran (~0.15 ms) au lieu d'une boucle par pixel.
; =====================================================================================

; Les layers (DIB 32bpp + memory DC + Graphics GDI+) et leurs constantes $LYR_*
; sont definis dans Utils.au3 : Layer_Create / Layer_Dispose / Layer_ApplyGraphicsModes.

; ---- Cibles de rendu ----------------------------------------------------------------
; Il n'y a plus de couche de presentation ni de DC de fenetre : le moteur s'arrete au
; backbuffer, et c'est l'hote (Gfx_Composite) qui le compose dans la zone de jeu.
Global $g_aBackLayer[$LYR_SIZE]                    ; backbuffer logique
Global $g_hBackGfx = 0                             ; raccourci chaud

; =====================================================================================
;  LISTE DE QUADRILATERES
;
;  Fx.explosion fait "p.drawBox(rnd(1,4), 1, ...)" puis "p.rotation = deg(a)" : la
;  particule est une boite de 1 px de HAUT, longue de 1 a 4 px, ORIENTEE dans son
;  sens de tir. Ce sont des traits radiaux.
;
;  La version precedente du moteur approchait cette boite tournee par sa boite
;  englobante axis-aligned, pour pouvoir tout dessiner avec GdipFillRectanglesI
;  (un seul appel par groupe). C'etait rapide, mais faux : a 45 degres, un trait
;  de 4x1 devenait un carre de 3.5x3.5. A l'ecran on voyait un semis de petits
;  carres la ou Flash montre des eclats orientes.
;
;  On stocke donc maintenant les 4 sommets reels de chaque boite tournee, en
;  FLOTTANT (les coordonnees entieres detruiraient un trait de 1 px de haut), et
;  on les rend par GdipFillPolygon avec antialiasing - c'est-a-dire exactement ce
;  que fait le rasteriseur vectoriel de Flash.
;
;  Cout : un appel de dessin par particule et par couche au lieu d'un par groupe.
;  C'est le prix assume de la fidelite.
; =====================================================================================
Global $g_tQuadSharp = 0                           ; float[8*MAX] : 4 sommets (x,y)
Global $g_pQuadSharp = 0
Global $g_tQuadGlow = 0                            ; idem, elargi de $CFG_GLOW_BLEED
Global $g_pQuadGlow = 0
; Ces deux tableaux et les deux structures de sommets sont dimensionnes aux DEUX pools :
; la boucle des projectiles (Projectile.au3) emet dans la meme liste que celle des
; particules, a la suite. Cf. $CFG_QUAD_DRAW_MAX dans Utils.au3.
Global $g_aiDrawCore[$CFG_QUAD_DRAW_MAX]           ; ARGB exact du coeur
Global $g_aiDrawGlow[$CFG_QUAD_DRAW_MAX]           ; ARGB exact du halo
Global $g_iDrawCount = 0
Global Const $QUAD_STRIDE_BYTES = 32               ; 4 sommets x 2 floats x 4 octets

; =====================================================================================
;  LISTE DE POLYLIGNES (brique "lines" de BRIQUES-BLOQUANTES.md §5)
;
;  Troisieme forme de trace du moteur apres les boites : la suite de sommets d'un
;  lineStyle + moveTo/lineTo cote Flash, rendue par GdipDrawLines avec un stylo
;  partage recolorie particule par particule - exactement le modele de la brosse
;  ci-dessous.
;
;  UN SEUL JEU DE SOMMETS POUR LES DEUX COUCHES, contrairement aux quadrilateres qui
;  en ont deux (nette et elargie de $CFG_GLOW_BLEED). L'elargissement du halo se fait
;  ici en changeant l'EPAISSEUR DU STYLO, ce qui est a la fois plus juste et deux fois
;  moins cher : epaissir un trait par son stylo l'elargit perpendiculairement en tout
;  point, alors qu'elargir la geometrie d'un trait tordu deplacerait ses sommets.
;
;  LES SOMMETS SONT EN COORDONNEES LOGIQUES, comme ceux des boites : le Graphics
;  d'emission du glow porte une transformation d'echelle 1/2, et cette transformation
;  s'applique AUSSI a l'epaisseur du stylo. Un stylo de largeur w y trace donc w/2
;  pixels, ce qui est le meme rapport que pour les boites - rien a corriger.
;
;  Les listes sont indexees par SLOT DE TRACE (0..$g_iPolyDrawCount-1) et non par
;  particule : une polyligne culee ou transparente n'y occupe aucune place.
; =====================================================================================
Global $g_tPolyPts = 0                             ; float[2*MAX*VERTS] : sommets ECRAN
Global $g_pPolyPts = 0
Global $g_aiPolyOffset[$CFG_MAX_PARTICLES]         ; offset en OCTETS du 1er sommet
Global $g_aiPolyVerts[$CFG_MAX_PARTICLES]          ; nombre de sommets
Global $g_afPolyPenW[$CFG_MAX_PARTICLES]           ; epaisseur du trait (lineStyle)
Global $g_aiPolyCore[$CFG_MAX_PARTICLES]           ; ARGB exact du coeur
Global $g_aiPolyGlow[$CFG_MAX_PARTICLES]           ; ARGB exact du halo
Global $g_iPolyDrawCount = 0                       ; polylignes dans la liste
Global $g_iPolyPtCount = 0                         ; sommets ecrits (curseur commun)
Global Const $POLY_VERT_BYTES = 8                  ; 1 sommet x 2 floats x 4 octets

; =====================================================================================
;  LISTE DE CERCLES (briques "circles" §4 et les CONTOURS de "lines" §5)
;
;  Quatrieme forme de trace du moteur, et la seule a servir DEUX primitives GDI+ : le
;  disque plein (GdipFillEllipse, sur la brosse partagee) et l'anneau (GdipDrawEllipse,
;  sur le stylo partage). Les deux moities etaient deux briques distinctes de
;  BRIQUES-BLOQUANTES.md, mais elles partagent la seule donnee qui compte - le RAYON PAR
;  PARTICULE - et donc cette liste : les separer aurait double le discriminant de forme
;  paye dans la boucle chaude pour rien.
;
;      $PCIRCLE_FILL    beginFill + drawCircle    done, orb (surface, fumee), row
;      $PCIRCLE_STROKE  lineStyle + drawCircle    bubbles, orb (bulles)
;      $PCIRCLE_RING_GRADIENT  beginGradientFill + drawEllipse    nova
;      $PCIRCLE_DISC_GRADIENT  beginGradientFill + drawCircle     plasmaLightning
;
;  LE TROISIEME MODE EST LA BRIQUE "gradient" (BRIQUES-BLOQUANTES.md §10), ET IL N'A PAS
;  COUTE UNE LIGNE DANS LA BOUCLE CHAUDE. nova ecrit :
;
;      m.createGradientBox(w, w*0.5, 0, -w*0.5, -w*0.25);
;      p.graphics.beginGradientFill(RADIAL, [col,col,col], [0,0,0.8], [0,160,255], m);
;      p.graphics.drawEllipse(-w*0.5, -w*0.25, w, w*0.5);
;
;  Les arrets d'alpha sont [0, 0, 0.8] aux positions [0, 160, 255] : le centre est
;  TRANSPARENT et l'opacite ne monte qu'entre 63 % et 100 % du rayon. C'est un ANNEAU en
;  fondu, pas un disque, et la boite de degrade a exactement les dimensions de l'ellipse -
;  ses lignes d'iso-alpha sont donc les ellipses HOMOTHETIQUES de l'ellipse tracee.
;
;  D'ou le rendu : une RAMPE d'ellipses concentriques au stylo, de 0.627*R a R, dont l'alpha
;  monte lineairement. Aucune brosse pre-rendue, aucun bitmap, aucun redimensionnement par
;  frame - donc rien qui touche a l'invariant §3.1 de PORTAGE-FX. Et surtout aucune donnee
;  de plus par particule : le mode reste une valeur du discriminant, et rx / ry decrivent
;  deja l'ellipse. C'est le meme raisonnement qui avait fait entrer l'anneau dans cette
;  liste plutot que dans une sixieme.
;
;  LE 0.8 DU DERNIER ARRET N'EST PAS ICI : c'est un alpha de REMPLISSAGE, il vit dans
;  $g_aPAlphaMax comme celui d'un drawBox. La rampe va donc de 0 a l'alpha porte par
;  l'entree de liste, sans facteur cache.
;
;  LE QUATRIEME MODE EST L'AUTRE MOITIE DE LA MEME BRIQUE, la forme DISQUE que §10 de
;  BRIQUES-BLOQUANTES laissait ouverte. plasmaLightning ecrit :
;
;      m.createGradientBox(w,w, 0, -w*0.5,-w*0.5);
;      p.graphics.beginGradientFill(RADIAL, [0xffffff,0xffffff], [rnd(0.3,0.6),0], [0,255], m);
;      p.graphics.drawCircle(0,0, w*0.5);
;
;  Deux arrets, aux positions 0 et 255 : le profil est LINEAIRE en rayon et DECROISSANT -
;  opaque au centre, nul au bord. C'est l'inverse exact de nova, et §10 avait raison de dire
;  qu'une rampe d'anneaux ne suffit pas : elle laisserait le centre vide. Le rendu est donc
;  la MEME rampe, alpha decroissant, POSEE SUR UN DISQUE PLEIN du rayon du premier anneau -
;  une primitive de plus par entree, sur les seules particules de cet effet. Toujours ni
;  brosse pre-rendue, ni bitmap, ni redimensionnement, et toujours aucune donnee de plus par
;  particule : plasmaLightning ne pose aucun ds, mais la forme n'aurait pas eu a le savoir.
;
;  LA RAMPE DU DISQUE PART DE ZERO ET NON DE $CFG_GRADIENT_RING_START : les deux arrets sont
;  aux extremites, il n'y a pas de plateau transparent a sauter. Les $CFG_GRADIENT_RAMP_STEPS
;  anneaux se partagent donc tout le rayon.
;
;  ECART DE FIDELITE ASSUME, ET IL ETAIT ANNONCE : BRIQUES-BLOQUANTES.md §10 note que
;  l'algorithme de rasterisation d'un degrade radial Flash (interpolation, dithering,
;  gestion de la matrice) n'est PAS dans les sources. Une rampe de N anneaux n'est donc pas
;  "le" degrade de Flash, c'en est une approximation a valider a l'oeil. Deux ecarts
;  connus : la rampe est quantifiee sur $CFG_GRADIENT_RAMP_STEPS paliers, et l'ecart entre
;  deux anneaux consecutifs est plus serre au sommet de l'ellipse qu'a ses flancs (elles
;  sont homothetiques, le stylo a une largeur unique) - le haut et le bas de l'anneau sont
;  donc legerement plus denses que ses cotes.
;
;  DEUX RAYONS PAR ENTREE, PAS UN. L'echelle d'une particule est anisotrope
;  (scaleX / scaleY), et done s'en sert : son disque au sol est un drawCircle(15) aplati
;  par scaleY = 0.5, soit une ellipse de 30x15. La liste porte donc rx et ry deja mis a
;  l'echelle, comme les quadrilateres portent leurs sommets deja tournes.
;
;  L'ANNEAU N'EST PAS ELARGI POUR LE HALO, SON STYLO L'EST - exactement comme les
;  polylignes, et pour une raison de plus : lineStyle(..., LineScaleMode.NONE) cote Flash
;  veut dire que l'epaisseur du trait ne suit PAS l'echelle de la particule. Un anneau qui
;  grossit garde son trait de 1 px. Le disque plein, lui, grandit de $CFG_GLOW_BLEED sur
;  ses deux rayons, comme une boite grandit de la meme valeur sur ses demi-dimensions.
;
;  AUCUNE ROTATION POUR LE DISQUE CENTRE. Il est isotrope, donc invariant par rotation -
;  l'ellipse est alignee sur les axes, ce qui permet de la decrire par un rectangle et
;  d'economiser la trigonometrie des quadrilateres. Les SATELLITES d'une grappe, eux,
;  tournent : ils sont decentres, et les trois effets de fumee posent un dr. La rotation
;  est faite a l'emission (cf. le pave "CERCLES" de Particle.au3), la liste ne recoit que
;  des centres deja tournes - elle reste donc sans trigonometrie.
;
;  UNE PARTICULE PEUT OCCUPER PLUSIEURS ENTREES. La grappe de smokeBomb, smoke et
;  groundSmoke est un amas de 2 a 5 disques, emis comme autant d'entrees ordinaires : le
;  trace ne sait pas qu'ils appartiennent a la meme particule. D'ou le dimensionnement a
;  $CFG_CIRCLE_DRAW_MAX = $CFG_MAX_PARTICLES * $CFG_CIRCLE_DISCS_MAX, le pire cas exact ou
;  tout le pool serait des grappes pleines - c'est ce qui permet de n'avoir aucune garde de
;  capacite dans la boucle chaude.
;
;  La liste est indexee par SLOT DE TRACE et non par particule, comme celles des
;  polylignes et des textes : un cercle cule ou transparent n'y occupe aucune place.
; =====================================================================================
Global Const $PCIRCLE_NONE   = 0                   ; la particule n'est pas un cercle
Global Const $PCIRCLE_FILL   = 1                   ; disque plein (beginFill)
Global Const $PCIRCLE_STROKE = 2                   ; anneau (lineStyle)
Global Const $PCIRCLE_RING_GRADIENT = 3            ; ellipse en degrade radial (nova)
Global Const $PCIRCLE_DISC_GRADIENT = 4            ; disque en degrade radial (plasmaLightning)

Global $g_afCircleX[$CFG_CIRCLE_DRAW_MAX]          ; centre, en pixels logiques
Global $g_afCircleY[$CFG_CIRCLE_DRAW_MAX]
Global $g_afCircleRx[$CFG_CIRCLE_DRAW_MAX]         ; rayons DEJA mis a l'echelle
Global $g_afCircleRy[$CFG_CIRCLE_DRAW_MAX]
Global $g_aiCircleMode[$CFG_CIRCLE_DRAW_MAX]       ; $PCIRCLE_* ci-dessus
Global $g_afCirclePenW[$CFG_CIRCLE_DRAW_MAX]       ; anneaux seulement : largeur du stylo
Global $g_aiCircleCore[$CFG_CIRCLE_DRAW_MAX]       ; ARGB exact du coeur
Global $g_aiCircleGlow[$CFG_CIRCLE_DRAW_MAX]       ; ARGB exact du halo
Global $g_aiCircleDark[$CFG_CIRCLE_DRAW_MAX]       ; ARGB de la couche sombre, 0 = aucun
Global $g_iCircleDrawCount = 0
; Au moins un cercle de ce pas va dans la couche sombre. Pose par l'emission, remis a
; False avec la liste (cf. Renderer_ResetDrawList).
Global $g_bCircleDarkAny = False

; =====================================================================================
;  COUCHE SOMBRE (US #1051)
;
;  La couche du moteur est ADDITIONNEE a la scene (cf. Gfx_Composite) : un effet ne peut
;  qu'eclaircir, une particule noire n'ecrit rien. Le noir de « Demotivation »
;  ($FX_COL_ATTACK_BLACK) passe donc par une seconde couche, que l'hote SOUSTRAIT de la
;  scene juste apres l'addition. Ce qu'elle porte n'est pas une couleur mais une QUANTITE
;  d'ombre : un cercle sombre y est trace en BLANC a son alpha, et chaque composante
;  recouverte devient max(0, scene - 255 * alpha).
;
;  ELLE REUTILISE LA LISTE DE CERCLES TELLE QUELLE. Un cercle sombre y occupe une entree
;  ordinaire, dont le coeur et le halo portent la sentinelle 0 (les deux passes de la couche
;  additive le sautent) et dont $g_aiCircleDark porte l'ARGB blanc. Un cercle ordinaire
;  porte la sentinelle 0 dans $g_aiCircleDark. Renderer_DrawCircles sert donc les trois
;  passes sans rien savoir de la couche sombre, et les quatre modes de cercle (dont l'anneau
;  en degrade de nova) y sont disponibles d'office.
;
;  MEME CHAINE QUE LA COUCHE ADDITIVE : trace a la resolution du monde, agrandie au plus
;  proche voisin une fois par pas de simulation, composee 1:1 par un proc machine. L'ombre
;  est donc du pixel art au meme pas que le reste. Pas de halo : aucun emetteur sombre n'en
;  pose.
;
;  RIEN NE TOURNE TANT QU'AUCUN CERCLE SOMBRE N'EST TRACE : ni effacement, ni trace, ni
;  agrandissement, ni soustraction ($g_bDarkLive).
; =====================================================================================
Global $g_aDarkLayer = 0
Global $g_hDarkGfx = 0
Global $g_aDarkScaledLayer = 0
; La couche sombre porte une image a soustraire. Fige pour toutes les frames d'un meme pas
; de simulation, comme l'image de la couche additive.
Global $g_bDarkLive = False

; =====================================================================================
;  LISTE DE SPRITES (brique "sprites" de BRIQUES-BLOQUANTES.md §9)
;
;  Cinquieme forme de trace, et le second BLIT du moteur apres les textes : une frame de
;  l'atlas d'effets, decoupee au demarrage par Sprite.au3.
;
;  ELLE NE PASSE PAS PAR LA CHAINE DE GLOW, et c'est vrai des deux facons dont un sprite
;  peut avoir un halo. notes n'en pose aucun - rien a dessiner. multiHits en pose un sur sa
;  particule, mais il est CUIT par Sprite.au3 (une entree par echelle) et blitte ici, comme
;  celui des textes : la pyramide ecran est bien trop grossiere pour une etoile de 16 px, et
;  elle est alignee sur l'ecran donc le halo ramperait au lieu de suivre le sprite. Cette
;  liste est donc consommee une seule fois par frame, par Renderer_DrawSharpParticles.
;
;  LE COEUR NE PORTE PAS DE COULEUR, seulement un alpha : une frame d'atlas a deja ses
;  pixels (la matrice de couleur est reduite a son coefficient A, cf.
;  Renderer_SetSpriteAlpha). LE HALO, LUI, EN PORTE UNE : il est cuit en blanc comme celui
;  des textes, donc teinte au blit par l'ARGB deja resolu de l'emission.
;
;  LA LISTE PORTE LE CENTRE, PAS LE COIN. Le coeur et le halo n'ont pas les memes
;  decalages de recentrage (le halo deborde de la marge de flou) et une variante n'a pas
;  les memes dimensions que la frame nue : c'est donc le trace qui ajoute le decalage du
;  bitmap qu'il blitte, ce qui fait une ecriture de moins par sprite a l'emission.
;
;  LES POSITIONS SONT ENTIERES, pour la meme raison que celles des textes : un blit a une
;  destination fractionnaire en NearestNeighbor fait sauter des colonnes de pixels
;  differentes a chaque frame, et la note tremblerait en montant. Flash arrondit aussi -
;  p.pixel vaut true par defaut et reset() n'y touche pas.
; =====================================================================================
Global $g_aiSpriteDrawSlot[$CFG_MAX_PARTICLES]     ; slot de frame de Sprite.au3 (>= 1)
Global $g_aiSpriteDrawVar[$CFG_MAX_PARTICLES]      ; variante echelle/orientation, -1 = nue
Global $g_aiSpriteDrawGlow[$CFG_MAX_PARTICLES]     ; halo cuit, -1 = aucun
Global $g_aiSpriteDrawCx[$CFG_MAX_PARTICLES]       ; CENTRE, entier (setCenter(0.5,0.5))
Global $g_aiSpriteDrawCy[$CFG_MAX_PARTICLES]
Global $g_afSpriteDrawA[$CFG_MAX_PARTICLES]        ; alpha 0..1
Global $g_aiSpriteDrawGlowArgb[$CFG_MAX_PARTICLES] ; ARGB exact du halo cuit
Global $g_iSpriteDrawCount = 0

; =====================================================================================
;  LISTE DE TEXTES (brique "text" de BRIQUES-BLOQUANTES.md §8)
;
;  Quatrieme forme de trace du moteur apres les boites et les polylignes : le champ de
;  texte que six fonctions de Fx.hx attachent a leur particule par addChild(). Ce n'est
;  pas une primitive vectorielle mais un BLIT : la chaine est deja rasterisee dans un
;  bitmap par Text.au3, et la frame ne fait plus que la reporter.
;
;  LE TEXTE NE PASSE PAS PAR LA CHAINE DE GLOW, et c'est le point structurant de cette
;  liste. Les GlowFilter des effets de texte sont poses sur le CHAMP, pas sur la
;  particule : le champ ne changeant jamais, son halo est CUIT une fois pour toutes dans
;  le cache de Text.au3, dans l'espace de l'objet. Il suit donc le texte rigidement, comme
;  un neon. Les trois raisons chiffrees pour lesquelles la pyramide ecran ne pouvait pas le
;  faire sont dans le pave $CFG_TEXT_GLOW_* d'Utils.au3 et en tete de Text.au3.
;
;  Consequence sur cette liste : elle n'est consommee QU'UNE FOIS par frame, par
;  Renderer_DrawSharpParticles, qui blitte le halo puis le coeur de chaque texte. Les deux
;  autres listes, elles, sont consommees deux fois (une pour le glow, une pour le coeur).
;
;  DEUX BITMAPS PAR CHAINE, tous deux en BLANC : les glyphes et leur silhouette floue. La
;  teinte (coeur ou halo) et l'alpha anime sont appliques AU BLIT par une matrice de
;  couleur (cf. Renderer_DrawTexts), donc un seul jeu sert les quatre couleurs de la
;  palette et tous les alphas - la cle du cache ne porte que la police, le rayon de flou
;  et la chaine.
;
;  LES POSITIONS SONT ENTIERES. Elles le sont deja a l'emission (cf. Particle.au3) : un
;  blit a une destination fractionnaire en NearestNeighbor fait sauter des colonnes de
;  pixels differentes a chaque frame, et les glyphes tremblent. Flash fait la meme chose,
;  et pour la meme raison - p.pixel vaut true par defaut et reset() n'y touche pas.
;
;  La liste est indexee par SLOT DE TRACE et non par particule, comme celle des
;  polylignes : un texte transparent n'y occupe aucune place.
; =====================================================================================
Global $g_aiTextDrawSlot[$CFG_MAX_PARTICLES]       ; slot du cache Text.au3 (>= 1)
Global $g_afTextDrawX[$CFG_MAX_PARTICLES]          ; coin haut-gauche, deja recentre
Global $g_afTextDrawY[$CFG_MAX_PARTICLES]
Global $g_aiTextDrawCore[$CFG_MAX_PARTICLES]       ; ARGB exact du coeur
Global $g_aiTextDrawGlow[$CFG_MAX_PARTICLES]       ; ARGB exact du halo
Global $g_iTextDrawCount = 0

; ---- Matrice de couleur partagee (aucune allocation dans le chemin chaud) ------------
; Les bitmaps de texte sont en blanc opaque : teinter et fondre un blit se fait donc en
; multipliant ses quatre composantes. Une seule ImageAttributes et une seule matrice
; existent, dont quatre coefficients sont reecrits avant chaque texte - exactement le
; regime des brosses et des stylos ci-dessus.
;
; La mise en garde de Blur.au3 sur les ImageAttributes visait les TABLES par pixel, pas
; une matrice constante : Blur_ComposeSmooth en pose deja une a chaque frame.
Global $g_hTextAttr = 0
Global $g_tTextMatrix = 0

; ---- Brosses partagees (aucune allocation dans le chemin chaud) ---------------------
; Une seule brosse par couche : sa couleur est reaffectee avant chaque particule
; (GdipSetSolidFillColor), ce qui donne un alpha EXACT au lieu des 16 paliers
; quantifies de la version batchee.
Global $g_hBrushCore = 0
Global $g_hBrushGlow = 0

; ---- Stylos partages (meme principe que les brosses) --------------------------------
; Un par couche. Couleur ET largeur sont reaffectees avant chaque polyligne : la
; largeur est celle du lineStyle du source, que rien n'oblige a etre la meme d'un effet
; a l'autre (lightning trace a 1 px, le chevron d'attention a 2).
Global $g_hPenCore = 0
Global $g_hPenGlow = 0

; ---- Sortie vers l'hote : couche AGRANDIE ---------------------------------------------
; La couche est a la resolution du monde ; l'hote la compose a l'echelle
; $WORLD_RENDER_SCALE. Cet agrandissement est fait ICI, une fois par pas de simulation,
; dans un calque aux dimensions de la game view : l'hote n'a plus alors qu'une addition
; 1:1 a faire sur des lignes de meme longueur (cf. Gfx_Composite), sans avoir a
; rechantillonner en meme temps qu'il additionne.
;
; StretchBlt en COLORONCOLOR : c'est du plus proche voisin, l'effet reste du pixel art
; net au meme pas que le decor.
Global $g_aBackScaledLayer = 0
Global $g_iBackScaledW = 0
Global $g_iBackScaledH = 0

; ---- Etat -----------------------------------------------------------------------------
Global $g_bRendererReady = False

; =====================================================================================
;  DEMARRAGE
; =====================================================================================
Func Renderer_Startup()
	; Backbuffer en DIB section 32bpp (cf. Utils.au3). Il n'y a plus de couche
	; "particules nettes" separee : les coeurs sont traces directement par-dessus
	; les halos, ce qui evite un blit plein ecran ET permet un vrai blend alpha des
	; bords antialiases (un OU bit a bit les aurait hachures).
	$g_aBackLayer = Layer_Create($CFG_LOGICAL_WIDTH, $CFG_LOGICAL_HEIGHT)
	$g_hBackGfx = $g_aBackLayer[$LYR_GFX]
	Layer_ApplyGraphicsModes($g_hBackGfx)

	; Antialiasing ACTIF : Flash rasterise ses boites en vectoriel. Sans lui, un
	; trait de 1 px tourne de 30 degres devient un escalier de pixels durs.
	_GDIPlus_GraphicsSetSmoothingMode($g_hBackGfx, 2)

	Blur_Create($CFG_LOGICAL_WIDTH, $CFG_LOGICAL_HEIGHT)

	Renderer_CreateDrawList()
	Renderer_CreateBrushes()
	Renderer_CreatePens()
	Renderer_CreateTextAttr()

	; Calque de sortie, aux dimensions de la game view : la couche y est agrandie de
	; $WORLD_RENDER_SCALE une fois par pas de simulation (cf. Renderer_ScaleBackToView).
	$g_iBackScaledW = $CFG_LOGICAL_WIDTH * $WORLD_RENDER_SCALE
	$g_iBackScaledH = $CFG_LOGICAL_HEIGHT * $WORLD_RENDER_SCALE
	$g_aBackScaledLayer = Layer_Create($g_iBackScaledW, $g_iBackScaledH)

	; Couche sombre et son calque agrandi, aux memes dimensions que les deux ci-dessus et
	; avec le meme antialiasing que le coeur net.
	$g_aDarkLayer = Layer_Create($CFG_LOGICAL_WIDTH, $CFG_LOGICAL_HEIGHT)
	$g_hDarkGfx = $g_aDarkLayer[$LYR_GFX]
	Layer_ApplyGraphicsModes($g_hDarkGfx)
	_GDIPlus_GraphicsSetSmoothingMode($g_hDarkGfx, 2)
	$g_aDarkScaledLayer = Layer_Create($g_iBackScaledW, $g_iBackScaledH)
	$g_bDarkLive = False

	$g_bRendererReady = True
	Utils_RegisterDisposer("Renderer_Dispose")
EndFunc   ;==>Renderer_Startup

Func Renderer_Dispose()
	Renderer_DisposeTextAttr()
	Renderer_DisposePens()
	Renderer_DisposeBrushes()
	Renderer_DisposeDrawList()
	If IsArray($g_aBackScaledLayer) Then
		Layer_Dispose($g_aBackScaledLayer)
		$g_aBackScaledLayer = 0
	EndIf
	If IsArray($g_aDarkScaledLayer) Then
		Layer_Dispose($g_aDarkScaledLayer)
		$g_aDarkScaledLayer = 0
	EndIf
	If IsArray($g_aDarkLayer) Then
		Layer_Dispose($g_aDarkLayer)
		$g_aDarkLayer = 0
	EndIf
	$g_hDarkGfx = 0
	$g_bDarkLive = False
	Layer_Dispose($g_aBackLayer)
	$g_hBackGfx = 0
	$g_bRendererReady = False
EndFunc   ;==>Renderer_Dispose

; Le DC du backbuffer : c'est la seule sortie du moteur. L'hote y prend la couche
; d'effets pour la composer dans la zone de jeu (cf. Gfx_Composite).
Func Renderer_GetBackDC()
	Return $g_aBackLayer[$LYR_DC]
EndFunc   ;==>Renderer_GetBackDC

; La MEME couche vue en bitmap GDI+ (aucune copie : les deux pointent sur les bits
; de la DIB). Sert de SOURCE aux DrawImage de qualite ; l'hote, lui, compose le calque
; agrandi ci-dessous.
Func Renderer_GetBackBitmap()
	Return $g_aBackLayer[$LYR_GPBMP]
EndFunc   ;==>Renderer_GetBackBitmap

; Agrandit la couche dans le calque de sortie, au plus proche voisin. A appeler apres
; chaque reconstruction, une fois les files GDI+ et GDI videes.
Func Renderer_ScaleBackToView()
	If Not IsArray($g_aBackScaledLayer) Then Return

	DllCall($g_hGdi32, "bool", "StretchBlt", _
			"handle", $g_aBackScaledLayer[$LYR_DC], "int", 0, "int", 0, _
			"int", $g_iBackScaledW, "int", $g_iBackScaledH, _
			"handle", $g_aBackLayer[$LYR_DC], "int", 0, "int", 0, _
			"int", $CFG_LOGICAL_WIDTH, "int", $CFG_LOGICAL_HEIGHT, "dword", $ROP_SRCCOPY)

	; La couche sombre suit le meme chemin, et seulement quand elle porte une image.
	If $g_bDarkLive And IsArray($g_aDarkScaledLayer) Then
		DllCall($g_hGdi32, "bool", "StretchBlt", _
				"handle", $g_aDarkScaledLayer[$LYR_DC], "int", 0, "int", 0, _
				"int", $g_iBackScaledW, "int", $g_iBackScaledH, _
				"handle", $g_aDarkLayer[$LYR_DC], "int", 0, "int", 0, _
				"int", $CFG_LOGICAL_WIDTH, "int", $CFG_LOGICAL_HEIGHT, "dword", $ROP_SRCCOPY)
	EndIf
EndFunc   ;==>Renderer_ScaleBackToView

; Les bits du calque agrandi, et ses dimensions : c'est ce que l'hote additionne dans
; son propre buffer (cf. Gfx_Composite). Calque top-down, pas de ligne = largeur * 4.
Func Renderer_GetScaledBits()
	If Not IsArray($g_aBackScaledLayer) Then Return 0
	Return $g_aBackScaledLayer[$LYR_BITS]
EndFunc   ;==>Renderer_GetScaledBits

Func Renderer_GetScaledWidth()
	Return $g_iBackScaledW
EndFunc   ;==>Renderer_GetScaledWidth

Func Renderer_GetScaledHeight()
	Return $g_iBackScaledH
EndFunc   ;==>Renderer_GetScaledHeight

; La couche sombre agrandie, que l'hote SOUSTRAIT de son buffer (cf. Gfx_Composite) : memes
; dimensions et meme pas que le calque ci-dessus. 0 quand elle ne porte rien a soustraire.
Func Renderer_GetDarkScaledBits()
	If Not $g_bDarkLive Or Not IsArray($g_aDarkScaledLayer) Then Return 0
	Return $g_aDarkScaledLayer[$LYR_BITS]
EndFunc   ;==>Renderer_GetDarkScaledBits


; =====================================================================================
;  LISTE DE QUADRILATERES
; =====================================================================================
Func Renderer_CreateDrawList()
	Renderer_DisposeDrawList()
	; Alloue UNE fois au pire cas, jamais de ReDim dans le chemin chaud. Le pire cas est
	; celui des DEUX pools reunis : un projectile emis est une boite comme une autre
	; (cf. $CFG_QUAD_DRAW_MAX dans Utils.au3).
	$g_tQuadSharp = DllStructCreate("float[" & ($CFG_QUAD_DRAW_MAX * 8) & "]")
	$g_pQuadSharp = DllStructGetPtr($g_tQuadSharp)
	$g_tQuadGlow = DllStructCreate("float[" & ($CFG_QUAD_DRAW_MAX * 8) & "]")
	$g_pQuadGlow = DllStructGetPtr($g_tQuadGlow)
	; Pire cas des polylignes : tout le pool en polylignes pleines. Un seul tampon, les
	; deux couches partageant les memes sommets (cf. le pave ci-dessus).
	$g_tPolyPts = DllStructCreate("float[" & ($CFG_MAX_PARTICLES * $CFG_POLY_STRIDE) & "]")
	$g_pPolyPts = DllStructGetPtr($g_tPolyPts)
	$g_iDrawCount = 0
	$g_iPolyDrawCount = 0
	$g_iPolyPtCount = 0
	$g_iTextDrawCount = 0
	$g_iCircleDrawCount = 0
	$g_iSpriteDrawCount = 0
EndFunc   ;==>Renderer_CreateDrawList

Func Renderer_DisposeDrawList()
	$g_tQuadSharp = 0
	$g_pQuadSharp = 0
	$g_tQuadGlow = 0
	$g_pQuadGlow = 0
	$g_tPolyPts = 0
	$g_pPolyPts = 0
	$g_iDrawCount = 0
	$g_iPolyDrawCount = 0
	$g_iPolyPtCount = 0
	$g_iTextDrawCount = 0
	$g_iCircleDrawCount = 0
	$g_iSpriteDrawCount = 0
EndFunc   ;==>Renderer_DisposeDrawList

Func Renderer_ResetDrawList()
	$g_iDrawCount = 0
	$g_iPolyDrawCount = 0
	$g_iPolyPtCount = 0
	$g_iTextDrawCount = 0
	$g_iCircleDrawCount = 0
	$g_bCircleDarkAny = False
	$g_iSpriteDrawCount = 0
EndFunc   ;==>Renderer_ResetDrawList

; =====================================================================================
;  BROSSES PARTAGEES
;  Une par couche. La couleur est reaffectee particule par particule, ce qui donne
;  un alpha exact sans jamais allouer de brosse dans le chemin chaud.
; =====================================================================================
Func Renderer_CreateBrushes()
	Renderer_DisposeBrushes()
	$g_hBrushCore = _GDIPlus_BrushCreateSolid(0xFFFFFFFF)
	$g_hBrushGlow = _GDIPlus_BrushCreateSolid(0xFFFFFFFF)
EndFunc   ;==>Renderer_CreateBrushes

Func Renderer_DisposeBrushes()
	If $g_hBrushCore <> 0 Then
		_GDIPlus_BrushDispose($g_hBrushCore)
		$g_hBrushCore = 0
	EndIf
	If $g_hBrushGlow <> 0 Then
		_GDIPlus_BrushDispose($g_hBrushGlow)
		$g_hBrushGlow = 0
	EndIf
EndFunc   ;==>Renderer_DisposeBrushes

; =====================================================================================
;  STYLOS PARTAGES
;  Un par couche, comme les brosses. Couleur et largeur sont reaffectees polyligne par
;  polyligne dans Renderer_DrawPolylines : rien n'est alloue dans le chemin chaud.
;
;  JOINTURES ET EXTREMITES RONDES, et ce n'est pas un choix esthetique : c'est le defaut
;  de flash.display.Graphics.lineStyle(), dont les parametres joints et caps valent
;  JointStyle.ROUND et CapsStyle.ROUND quand on ne les precise pas - ce qu'aucun des
;  lineStyle de Fx.hx ne fait. Une jointure en pointe (le defaut de GDI+, MiterJoin)
;  ferait saillir un dard a chaque sommet des eclairs les plus tordus.
; =====================================================================================
Func Renderer_CreatePens()
	Renderer_DisposePens()
	; Unite 2 = UnitPixel : la largeur est en pixels du Graphics, pas en points.
	$g_hPenCore = _GDIPlus_PenCreate(0xFFFFFFFF, 1, 2)
	$g_hPenGlow = _GDIPlus_PenCreate(0xFFFFFFFF, 1, 2)
	; 2 = LineJoinRound / LineCapRound.
	_GDIPlus_PenSetLineJoin($g_hPenCore, 2)
	_GDIPlus_PenSetLineCap($g_hPenCore, 2, 2, 0)
	_GDIPlus_PenSetLineJoin($g_hPenGlow, 2)
	_GDIPlus_PenSetLineCap($g_hPenGlow, 2, 2, 0)
EndFunc   ;==>Renderer_CreatePens

Func Renderer_DisposePens()
	If $g_hPenCore <> 0 Then
		_GDIPlus_PenDispose($g_hPenCore)
		$g_hPenCore = 0
	EndIf
	If $g_hPenGlow <> 0 Then
		_GDIPlus_PenDispose($g_hPenGlow)
		$g_hPenGlow = 0
	EndIf
EndFunc   ;==>Renderer_DisposePens

; =====================================================================================
;  MATRICE DE COULEUR PARTAGEE DES TEXTES
;  Une seule ImageAttributes et une seule matrice pour tous les textes des deux couches.
;  Cf. le pave "LISTE DE TEXTES" plus haut.
; =====================================================================================
Func Renderer_CreateTextAttr()
	Renderer_DisposeTextAttr()
	$g_hTextAttr = _GDIPlus_ImageAttributesCreate()
	; Les quatre facteurs d'echelle sont aux elements 1, 7, 13 et 19 de la matrice 5x5
	; (R, G, B, A) ; l'element 25 vaut 1 et n'est jamais retouche.
	$g_tTextMatrix = _GDIPlus_ColorMatrixCreateScale(1, 1, 1, 1)
EndFunc   ;==>Renderer_CreateTextAttr

Func Renderer_DisposeTextAttr()
	If $g_hTextAttr <> 0 Then
		_GDIPlus_ImageAttributesDispose($g_hTextAttr)
		$g_hTextAttr = 0
	EndIf
	$g_tTextMatrix = 0
EndFunc   ;==>Renderer_DisposeTextAttr

; =====================================================================================
;  API DE DESSIN DES PARTICULES
; =====================================================================================

; Dessine la liste de quadrilateres dans un Graphics, une particule a la fois.
; La liste n'est PAS videe apres usage : elle reste valable tant que la simulation
; n'a pas avance (cf. le decouplage simulation / rendu dans ParticleEngine.au3),
; et sert donc deux fois par frame - une fois pour le glow, une fois pour le coeur.
Func Renderer_DrawQuads($hGfx, $pQuads, ByRef $aiArgb, $hBrush)
	Local $iCount = $g_iDrawCount
	If $iCount = 0 Then Return
	Local $p = $pQuads
	For $i = 0 To $iCount - 1
		; Un ARGB sous 0x1000000 est d'alpha nul : c'est la sentinelle qu'ecrit l'emission
		; pour une particule SANS halo (cf. le pave "HALO PAR PARTICULE" de Particle.au3) -
		; sa geometrie elargie n'a meme pas ete ecrite, il ne faut pas la lire. La passe du
		; coeur paye ce test pour rien (son alpha est toujours >= 1), mais il coute moins
		; qu'un second corps de boucle.
		If $aiArgb[$i] >= 0x1000000 Then
			DllCall($g_hGdiPlus, "int", "GdipSetSolidFillColor", "handle", $hBrush, "dword", $aiArgb[$i])
			; fillMode 0 = FillModeAlternate ; 4 sommets = la boite tournee.
			DllCall($g_hGdiPlus, "int", "GdipFillPolygon", _
					"handle", $hGfx, "handle", $hBrush, "ptr", $p, "int", 4, "int", 0)
		EndIf
		$p += $QUAD_STRIDE_BYTES
	Next
EndFunc   ;==>Renderer_DrawQuads

; Trace la liste de polylignes dans un Graphics, une polyligne a la fois. Meme regime
; que Renderer_DrawQuads : la liste survit aux frames sans simulation et sert donc deux
; fois - une fois pour le glow, une fois pour le coeur.
;
; $fWidthAdd est l'elargissement du trait, en pixels logiques. Il vaut 0 pour la couche
; nette et 2 * $CFG_GLOW_BLEED pour le halo : c'est l'equivalent exact de ce que les
; boites obtiennent en ajoutant $CFG_GLOW_BLEED a chacune de leurs demi-dimensions.
Func Renderer_DrawPolylines($hGfx, ByRef $aiArgb, $hPen, $fWidthAdd)
	Local $iCount = $g_iPolyDrawCount
	If $iCount = 0 Then Return
	For $i = 0 To $iCount - 1
		; Meme sentinelle d'alpha nul que Renderer_DrawQuads : une polyligne sans halo.
		If $aiArgb[$i] < 0x1000000 Then ContinueLoop
		DllCall($g_hGdiPlus, "int", "GdipSetPenColor", "handle", $hPen, "dword", $aiArgb[$i])
		DllCall($g_hGdiPlus, "int", "GdipSetPenWidth", _
				"handle", $hPen, "float", $g_afPolyPenW[$i] + $fWidthAdd)
		DllCall($g_hGdiPlus, "int", "GdipDrawLines", _
				"handle", $hGfx, "handle", $hPen, _
				"ptr", $g_pPolyPts + $g_aiPolyOffset[$i], "int", $g_aiPolyVerts[$i])
	Next
EndFunc   ;==>Renderer_DrawPolylines

; Trace la liste de cercles dans un Graphics : les disques a la brosse partagee, les
; anneaux au stylo partage. Meme regime que Renderer_DrawQuads : la liste survit aux
; frames sans simulation et sert donc deux fois - une fois pour le glow, une fois pour le
; coeur.
;
; $fGrow est l'elargissement des DISQUES, en pixels logiques (0 pour la couche nette,
; $CFG_GLOW_BLEED pour le halo) : c'est l'equivalent exact de ce que les boites
; obtiennent en ajoutant la meme valeur a chacune de leurs demi-dimensions.
; $fWidthAdd est l'elargissement du STYLO des anneaux (0 puis 2 * $CFG_GLOW_BLEED), comme
; pour les polylignes. Les deux ne se melangent pas : un anneau ne grandit pas, il
; epaissit - LineScaleMode.NONE (cf. le pave "LISTE DE CERCLES").
;
; Un rayon nul ou negatif n'est pas dessine. L'echelle animee n'a AUCUN clamp par
; specification (elle peut passer sous zero, c'est la vie qui coupe) : la garde est donc
; ici, au dessin, et non dans la simulation.
Func Renderer_DrawCircles($hGfx, ByRef $aiArgb, $hBrush, $hPen, $fGrow, $fWidthAdd)
	Local $iCount = $g_iCircleDrawCount
	If $iCount = 0 Then Return
	Local $fRx, $fRy, $iMode
	Local $iArgb, $iRgb, $iBaseA, $iRingA, $fT, $fStepX
	For $i = 0 To $iCount - 1
		; Meme sentinelle d'alpha nul que Renderer_DrawQuads : un cercle sans halo.
		If $aiArgb[$i] < 0x1000000 Then ContinueLoop
		$iMode = $g_aiCircleMode[$i]
		If $iMode = $PCIRCLE_FILL Then
			$fRx = $g_afCircleRx[$i] + $fGrow
			$fRy = $g_afCircleRy[$i] + $fGrow
			If $fRx <= 0 Or $fRy <= 0 Then ContinueLoop
			DllCall($g_hGdiPlus, "int", "GdipSetSolidFillColor", "handle", $hBrush, "dword", $aiArgb[$i])
			DllCall($g_hGdiPlus, "int", "GdipFillEllipse", _
					"handle", $hGfx, "handle", $hBrush, _
					"float", $g_afCircleX[$i] - $fRx, "float", $g_afCircleY[$i] - $fRy, _
					"float", $fRx * 2, "float", $fRy * 2)
		ElseIf $iMode = $PCIRCLE_RING_GRADIENT Then
			; La rampe d'ellipses homothetiques qui tient lieu de degrade radial (cf. le
			; pave "LISTE DE CERCLES"). Elle part de $CFG_GRADIENT_RING_START * R - la
			; position 160/255 du deuxieme arret de nova, le dernier a alpha nul - et monte
			; lineairement jusqu'au bord.
			$fRx = $g_afCircleRx[$i]
			$fRy = $g_afCircleRy[$i]
			If $fRx <= 0 Or $fRy <= 0 Then ContinueLoop

			; Decomposition par DIVISION et non par BitAND / BitShift : un ARGB dont l'alpha
			; depasse 127 sort du domaine des operateurs binaires 32 bits signes d'AutoIt,
			; alors qu'il tient sans perte dans l'entier 64 bits que porte la liste.
			$iArgb = $aiArgb[$i]
			$iBaseA = Int($iArgb / 0x1000000)
			$iRgb = $iArgb - $iBaseA * 0x1000000

			; Largeur du stylo : l'ecart RADIAL entre deux anneaux, mesure sur le grand axe.
			; Sur le petit, les anneaux se recouvrent d'autant que l'ellipse est aplatie -
			; c'est l'ecart documente en tete de fichier. Un plancher de 1 px garde la rampe
			; continue quand l'ellipse est encore petite.
			$fStepX = $fRx * (1 - $CFG_GRADIENT_RING_START) / $CFG_GRADIENT_RAMP_STEPS
			If $fStepX < 1 Then $fStepX = 1
			DllCall($g_hGdiPlus, "int", "GdipSetPenWidth", _
					"handle", $hPen, "float", $fStepX + $fWidthAdd)

			For $k = 1 To $CFG_GRADIENT_RAMP_STEPS
				$fT = $CFG_GRADIENT_RING_START _
						+ (1 - $CFG_GRADIENT_RING_START) * $k / $CFG_GRADIENT_RAMP_STEPS
				$iRingA = Int($iBaseA * $k / $CFG_GRADIENT_RAMP_STEPS)
				If $iRingA < 1 Then ContinueLoop
				DllCall($g_hGdiPlus, "int", "GdipSetPenColor", _
						"handle", $hPen, "dword", $iRingA * 0x1000000 + $iRgb)
				DllCall($g_hGdiPlus, "int", "GdipDrawEllipse", _
						"handle", $hGfx, "handle", $hPen, _
						"float", $g_afCircleX[$i] - $fRx * $fT, _
						"float", $g_afCircleY[$i] - $fRy * $fT, _
						"float", $fRx * $fT * 2, "float", $fRy * $fT * 2)
			Next
		ElseIf $iMode = $PCIRCLE_DISC_GRADIENT Then
			; Le profil INVERSE : opaque au centre, nul au bord (cf. le pave "LISTE DE
			; CERCLES"). Le disque grandit avec le halo comme un $PCIRCLE_FILL - c'est un
			; remplissage, pas un trait, LineScaleMode.NONE ne le concerne pas.
			$fRx = $g_afCircleRx[$i] + $fGrow
			$fRy = $g_afCircleRy[$i] + $fGrow
			If $fRx <= 0 Or $fRy <= 0 Then ContinueLoop

			$iArgb = $aiArgb[$i]
			$iBaseA = Int($iArgb / 0x1000000)
			$iRgb = $iArgb - $iBaseA * 0x1000000

			; La rampe couvre TOUT le rayon (pas de plateau transparent a sauter) : l'ecart
			; radial est donc R / N, avec le meme plancher de 1 px que l'anneau.
			$fStepX = $fRx / $CFG_GRADIENT_RAMP_STEPS
			If $fStepX < 1 Then $fStepX = 1
			DllCall($g_hGdiPlus, "int", "GdipSetPenWidth", _
					"handle", $hPen, "float", $fStepX + $fWidthAdd)

			; LE COEUR D'ABORD : un disque plein a l'alpha de l'arret central, du rayon du
			; premier anneau. Sans lui la rampe laisserait un trou au milieu - c'est
			; exactement le point que BRIQUES-BLOQUANTES.md §10 signalait.
			$fT = 1 / $CFG_GRADIENT_RAMP_STEPS
			DllCall($g_hGdiPlus, "int", "GdipSetSolidFillColor", "handle", $hBrush, "dword", $iArgb)
			DllCall($g_hGdiPlus, "int", "GdipFillEllipse", _
					"handle", $hGfx, "handle", $hBrush, _
					"float", $g_afCircleX[$i] - $fRx * $fT, _
					"float", $g_afCircleY[$i] - $fRy * $fT, _
					"float", $fRx * $fT * 2, "float", $fRy * $fT * 2)

			; Puis les anneaux, de l'interieur vers le bord, alpha DECROISSANT jusqu'a zero.
			For $k = 1 To $CFG_GRADIENT_RAMP_STEPS
				$fT = $k / $CFG_GRADIENT_RAMP_STEPS
				$iRingA = Int($iBaseA * (1 - $fT))
				If $iRingA < 1 Then ContinueLoop
				DllCall($g_hGdiPlus, "int", "GdipSetPenColor", _
						"handle", $hPen, "dword", $iRingA * 0x1000000 + $iRgb)
				DllCall($g_hGdiPlus, "int", "GdipDrawEllipse", _
						"handle", $hGfx, "handle", $hPen, _
						"float", $g_afCircleX[$i] - $fRx * $fT, _
						"float", $g_afCircleY[$i] - $fRy * $fT, _
						"float", $fRx * $fT * 2, "float", $fRy * $fT * 2)
			Next
		Else
			$fRx = $g_afCircleRx[$i]
			$fRy = $g_afCircleRy[$i]
			If $fRx <= 0 Or $fRy <= 0 Then ContinueLoop
			DllCall($g_hGdiPlus, "int", "GdipSetPenColor", "handle", $hPen, "dword", $aiArgb[$i])
			DllCall($g_hGdiPlus, "int", "GdipSetPenWidth", _
					"handle", $hPen, "float", $g_afCirclePenW[$i] + $fWidthAdd)
			DllCall($g_hGdiPlus, "int", "GdipDrawEllipse", _
					"handle", $hGfx, "handle", $hPen, _
					"float", $g_afCircleX[$i] - $fRx, "float", $g_afCircleY[$i] - $fRy, _
					"float", $fRx * 2, "float", $fRy * 2)
		EndIf
	Next
EndFunc   ;==>Renderer_DrawCircles

; Blitte la liste de sprites dans un Graphics. Une seule couche - les sprites ne passent
; pas par la chaine de glow (cf. le pave "LISTE DE SPRITES").
;
; Les destinations font exactement la taille des frames et les positions sont entieres :
; aucun reechantillonnage, donc ces blits sortent de la mise en garde §3.1 de PORTAGE-FX,
; comme ceux des textes.
;
; Le halo cuit se dessine SANS drapeau : la fidelite au source est deja dans l'atlas -
; Sprite_PickGlow rend -1 pour les effets dont le source ne pose pas de GlowFilter, et
; c'est l'emission qui a resolu ce choix par particule (cf. Particle_UpdateAndEmit).
Func Renderer_DrawSprites($hGfx)
	Local $iCount = $g_iSpriteDrawCount
	If $iCount = 0 Or $g_hTextAttr = 0 Then Return

	Local $iSlot, $iVar, $iGlow, $hBmp, $iW, $iH
	For $i = 0 To $iCount - 1
		; --- halo cuit, sous le coeur ------------------------------------------------
		$iGlow = $g_aiSpriteDrawGlow[$i]
		If $iGlow >= 0 Then
			$hBmp = $g_ahSpriteGlowBmp[$iGlow]
			If $hBmp <> 0 Then
				$iW = $g_aiSpriteGlowW[$iGlow]
				$iH = $g_aiSpriteGlowH[$iGlow]
				; L'alpha resolu a l'emission est celui de la PARTICULE ; le produit
				; alpha * strength du GlowFilter est porte par le halo, comme le
				; "strength" d'un texte est porte par son slot de cache.
				Renderer_SetTextTint($g_aiSpriteDrawGlowArgb[$i], $g_afSpriteGlowGain[$iGlow])
				_GDIPlus_GraphicsDrawImageRectRect($hGfx, $hBmp, 0, 0, $iW, $iH, _
						$g_aiSpriteDrawCx[$i] + $g_aiSpriteGlowOffX[$iGlow], _
						$g_aiSpriteDrawCy[$i] + $g_aiSpriteGlowOffY[$iGlow], _
						$iW, $iH, $g_hTextAttr)
			EndIf
		EndIf

		; --- coeur : la variante quand il y en a une, la frame nue sinon --------------
		$iVar = $g_aiSpriteDrawVar[$i]
		If $iVar >= 0 Then
			$hBmp = $g_ahSpriteVarBmp[$iVar]
			If $hBmp = 0 Then ContinueLoop
			$iW = $g_aiSpriteVarW[$iVar]
			$iH = $g_aiSpriteVarH[$iVar]
			Renderer_SetSpriteAlpha($g_afSpriteDrawA[$i])
			_GDIPlus_GraphicsDrawImageRectRect($hGfx, $hBmp, 0, 0, $iW, $iH, _
					$g_aiSpriteDrawCx[$i] + $g_aiSpriteVarOffX[$iVar], _
					$g_aiSpriteDrawCy[$i] + $g_aiSpriteVarOffY[$iVar], _
					$iW, $iH, $g_hTextAttr)
		Else
			$iSlot = $g_aiSpriteDrawSlot[$i]
			If $g_ahSpriteBmp[$iSlot] = 0 Then ContinueLoop
			$iW = $g_aiSpriteW[$iSlot]
			$iH = $g_aiSpriteH[$iSlot]
			Renderer_SetSpriteAlpha($g_afSpriteDrawA[$i])
			_GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_ahSpriteBmp[$iSlot], 0, 0, $iW, $iH, _
					$g_aiSpriteDrawCx[$i] + $g_aiSpriteOffX[$iSlot], _
					$g_aiSpriteDrawCy[$i] + $g_aiSpriteOffY[$iSlot], _
					$iW, $iH, $g_hTextAttr)
		EndIf
	Next
EndFunc   ;==>Renderer_DrawSprites

; Charge la matrice partagee avec un alpha SEUL : les trois facteurs de couleur restent a
; 1, la frame d'atlas garde donc ses pixels. C'est la meme ImageAttributes que les textes,
; reutilisee plutot que dupliquee - les deux listes sont consommees l'une apres l'autre
; dans la meme passe, et la matrice est reecrite avant chaque blit de toute facon.
Func Renderer_SetSpriteAlpha($fAlpha)
	If $fAlpha > 1 Then $fAlpha = 1
	DllStructSetData($g_tTextMatrix, "m", 1, 1)                                        ; R
	DllStructSetData($g_tTextMatrix, "m", 1, 7)                                        ; G
	DllStructSetData($g_tTextMatrix, "m", 1, 13)                                       ; B
	DllStructSetData($g_tTextMatrix, "m", $fAlpha, 19)                                 ; A
	_GDIPlus_ImageAttributesSetColorMatrix($g_hTextAttr, 1, True, $g_tTextMatrix)      ; 1 = Bitmap
EndFunc   ;==>Renderer_SetSpriteAlpha

; Blitte la liste de textes dans un Graphics : pour chaque texte, son halo cuit puis son
; coeur, a leurs positions entieres. Contrairement aux deux autres listes, celle-ci n'est
; consommee QU'UNE FOIS par frame - le halo du texte ne passe pas par la chaine de glow,
; il est deja calcule (cf. le pave "LISTE DE TEXTES").
;
; Les bitmaps sont en blanc : c'est la matrice de couleur qui porte la teinte ET l'alpha.
; On decompose donc l'ARGB deja resolu par la boucle d'emission en quatre facteurs
; d'echelle. Cette decomposition ne coute que par TEXTE trace (il y en a un par effet, pas
; des centaines), jamais par particule.
;
; Le "strength" du GlowFilter multiplie l'alpha du halo APRES le flou cote Flash : il est
; donc applique ici, sur le facteur d'alpha, et GDI+ le borne naturellement a 1.
; Le halo cuit se dessine SANS drapeau, comme celui des sprites : $g_ahTextGlowBmp vaut 0
; pour les effets dont le source ne pose pas de GlowFilter sur le champ - la fidelite est
; deja dans le cache.
Func Renderer_DrawTexts($hGfx)
	Local $iCount = $g_iTextDrawCount
	If $iCount = 0 Or $g_hTextAttr = 0 Then Return

	Local $iSlot, $hBmp, $iPad, $iGW, $iGH
	For $i = 0 To $iCount - 1
		$iSlot = $g_aiTextDrawSlot[$i]

		$hBmp = $g_ahTextGlowBmp[$iSlot]
		If $hBmp <> 0 Then
			; Le halo est plus grand que le coeur de la marge de debordement du flou,
			; et centre sur lui : il se dessine donc a (coeur - marge) sur les deux axes.
			$iPad = $g_aiTextGlowPad[$iSlot]
			$iGW = $g_aiTextGlowW[$iSlot]
			$iGH = $g_aiTextGlowH[$iSlot]
			Renderer_SetTextTint($g_aiTextDrawGlow[$i], $g_afTextGlowGain[$iSlot])
			_GDIPlus_GraphicsDrawImageRectRect($hGfx, $hBmp, 0, 0, $iGW, $iGH, _
					$g_afTextDrawX[$i] - $iPad, $g_afTextDrawY[$i] - $iPad, _
					$iGW, $iGH, $g_hTextAttr)
		EndIf

		Renderer_SetTextTint($g_aiTextDrawCore[$i], 1)
		_GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_ahTextBmp[$iSlot], _
				0, 0, $g_aiTextW[$iSlot], $g_aiTextH[$iSlot], _
				$g_afTextDrawX[$i], $g_afTextDrawY[$i], _
				$g_aiTextW[$iSlot], $g_aiTextH[$iSlot], $g_hTextAttr)
	Next
EndFunc   ;==>Renderer_DrawTexts

; Charge la matrice partagee avec la COLORISATION de Color.getColorizeMatrixFilter :
;
;     r,g,b = ratioNew * col.{r,g,b}/255
;     sortie R = ratioOld*R + r*(R+G+B), et de meme sur les deux autres canaux.
;
; LA MATRICE DE FLASH EST TRANSPOSEE DE CELLE DE GDI+. Flash range une ligne par canal de
; SORTIE (R_out = m[0]*R + m[1]*G + ...), GDI+ une ligne par canal d'ENTREE (out = in * M) :
; le coefficient qui vaut "r" en ligne R colonne G chez Flash se pose donc en ligne G
; colonne R ici. Sur cette matrice-ci la transposition se voit - les trois lignes ne sont
; pas identiques.
;
; Sert l'objet d'affichage de teint, une fois par frame : jamais un chemin par particule.
Func Renderer_SetColorizeTint($iRgb, $fRatioNew, $fRatioOld, $fAlpha)
	Local $iRed = Int($iRgb / 0x10000)
	Local $fR = $fRatioNew * $iRed / 255
	Local $fG = $fRatioNew * (Int($iRgb / 0x100) - $iRed * 0x100) / 255
	Local $fB = $fRatioNew * Mod($iRgb, 0x100) / 255
	If $fAlpha > 1 Then $fAlpha = 1

	DllStructSetData($g_tTextMatrix, "m", $fRatioOld + $fR, 1)    ; R -> R
	DllStructSetData($g_tTextMatrix, "m", $fG, 2)                 ; R -> G
	DllStructSetData($g_tTextMatrix, "m", $fB, 3)                 ; R -> B
	DllStructSetData($g_tTextMatrix, "m", $fR, 6)                 ; G -> R
	DllStructSetData($g_tTextMatrix, "m", $fRatioOld + $fG, 7)    ; G -> G
	DllStructSetData($g_tTextMatrix, "m", $fB, 8)                 ; G -> B
	DllStructSetData($g_tTextMatrix, "m", $fR, 11)                ; B -> R
	DllStructSetData($g_tTextMatrix, "m", $fG, 12)                ; B -> G
	DllStructSetData($g_tTextMatrix, "m", $fRatioOld + $fB, 13)   ; B -> B
	DllStructSetData($g_tTextMatrix, "m", $fAlpha, 19)            ; A -> A
	_GDIPlus_ImageAttributesSetColorMatrix($g_hTextAttr, 1, True, $g_tTextMatrix)
EndFunc   ;==>Renderer_SetColorizeTint

; Remet a zero les six coefficients CROISES que Renderer_SetColorizeTint ecrit. Les deux
; autres chargeurs de matrice (teinte et alpha) ne touchent que la diagonale : sans ce
; nettoyage, un blit de teint laisserait sa colorisation sur tous les suivants.
Func Renderer_ResetTintMatrix()
	DllStructSetData($g_tTextMatrix, "m", 0, 2)
	DllStructSetData($g_tTextMatrix, "m", 0, 3)
	DllStructSetData($g_tTextMatrix, "m", 0, 6)
	DllStructSetData($g_tTextMatrix, "m", 0, 8)
	DllStructSetData($g_tTextMatrix, "m", 0, 11)
	DllStructSetData($g_tTextMatrix, "m", 0, 12)
EndFunc   ;==>Renderer_ResetTintMatrix

; Rectangle plein a la brosse partagee du coeur. Sert le voile de flashBang, une fois par
; frame au plus : c'est le seul dessin du moteur qui ne vienne pas d'une particule.
Func Renderer_FillRect($hGfx, $fX, $fY, $fW, $fH, $iArgb)
	DllCall($g_hGdiPlus, "int", "GdipSetSolidFillColor", "handle", $g_hBrushCore, "dword", $iArgb)
	DllCall($g_hGdiPlus, "int", "GdipFillRectangle", "handle", $hGfx, "handle", $g_hBrushCore, _
			"float", $fX, "float", $fY, "float", $fW, "float", $fH)
EndFunc   ;==>Renderer_FillRect

; Blit d'un bitmap deja rasterise, teinte par la matrice partagee. Sert les objets
; d'affichage de Tween.au3 (banniere, sprite temoin) : quelques blits par frame, jamais un
; chemin par particule. La destination fait exactement la taille de la source - aucun
; reechantillonnage, l'invariant §3.1 est respecte comme pour les textes.
Func Renderer_BlitTinted($hGfx, $hBmp, $iX, $iY, $iW, $iH)
	_GDIPlus_GraphicsDrawImageRectRect($hGfx, $hBmp, 0, 0, $iW, $iH, $iX, $iY, $iW, $iH, $g_hTextAttr)
EndFunc   ;==>Renderer_BlitTinted

; Charge la matrice partagee avec la teinte et l'alpha d'un ARGB, l'alpha multiplie par
; $fGain (le "strength" du GlowFilter ; 1 pour un coeur).
;
; Decomposition par DIVISIONS et non par BitAND / BitShift : un ARGB opaque depasse 2^31
; et les operateurs binaires d'AutoIt travaillent sur 32 bits signes.
Func Renderer_SetTextTint($iArgb, $fGain)
	Local $iRgb = Mod($iArgb, 0x1000000)
	Local $iRed = Int($iRgb / 0x10000)
	Local $fAlpha = Int($iArgb / 0x1000000) / 255 * $fGain
	If $fAlpha > 1 Then $fAlpha = 1

	DllStructSetData($g_tTextMatrix, "m", $iRed / 255, 1)                              ; R
	DllStructSetData($g_tTextMatrix, "m", (Int($iRgb / 0x100) - $iRed * 0x100) / 255, 7) ; G
	DllStructSetData($g_tTextMatrix, "m", Mod($iRgb, 0x100) / 255, 13)                 ; B
	DllStructSetData($g_tTextMatrix, "m", $fAlpha, 19)                                 ; A
	_GDIPlus_ImageAttributesSetColorMatrix($g_hTextAttr, 1, True, $g_tTextMatrix)      ; 1 = Bitmap
EndFunc   ;==>Renderer_SetTextTint

; Emission des particules ELARGIES dans le niveau 0 de la chaine de glow.
; Ce Graphics porte une transformation d'echelle 1/2 : on lui passe les memes
; coordonnees logiques que la couche nette.
;
; LES TEXTES N'Y SONT PAS : leur halo est cuit dans le cache de Text.au3, dans l'espace du
; champ, et trace avec le coeur par Renderer_DrawSharpParticles. LES SPRITES NON PLUS, et
; pour la meme raison depuis multiHits : leur halo est cuit par echelle dans Sprite.au3
; (notes, lui, n'en a aucun - son source ne pose pas de filtre).
Func Renderer_DrawGlowParticles()
	Local $hEmitGfx = Blur_GetEmitGraphics()
	Renderer_DrawQuads($hEmitGfx, $g_pQuadGlow, $g_aiDrawGlow, $g_hBrushGlow)
	Renderer_DrawPolylines($hEmitGfx, $g_aiPolyGlow, $g_hPenGlow, 2 * $CFG_GLOW_BLEED)
	Renderer_DrawCircles($hEmitGfx, $g_aiCircleGlow, $g_hBrushGlow, $g_hPenGlow, _
			$CFG_GLOW_BLEED, 2 * $CFG_GLOW_BLEED)
EndFunc   ;==>Renderer_DrawGlowParticles

; Coeur net des particules, trace directement dans le backbuffer PAR-DESSUS les
; halos deja composes.
;
; Le blend est un SourceOver alpha, pas une addition. Flash utilise BlendMode.ADD,
; mais aucune operation GDI/GDI+ ne fait d'addition par pixel a un cout tenable :
; le OU bit a bit qui servait avant approche l'addition sur fond noir, sauf qu'il
; hache les bords antialiases (0x80 OU 0x7F = 0xFF). Sur fond noir - le cas de
; cette demo - SourceOver et ADD donnent le meme resultat pour une particule
; isolee ; ils ne different qu'en cas de recouvrement, ou ADD sature plus vite.
; Les halos cuits (sprites, textes) se dessinent sans drapeau : leur fidelite au source
; est portee par l'atlas et le cache, par effet, et resolue par particule a l'emission.
Func Renderer_DrawSharpParticles()
	Layer_FlushGraphicsGdi()
	Renderer_DrawQuads($g_hBackGfx, $g_pQuadSharp, $g_aiDrawCore, $g_hBrushCore)
	Renderer_DrawPolylines($g_hBackGfx, $g_aiPolyCore, $g_hPenCore, 0)
	Renderer_DrawCircles($g_hBackGfx, $g_aiCircleCore, $g_hBrushCore, $g_hPenCore, 0, 0)
	; Les sprites ne passent pas par la pyramide de glow : leur halo est cuit par echelle
	; dans Sprite.au3, comme celui des textes l'est par chaine. Une seule passe, ici.
	Renderer_DrawSprites($g_hBackGfx)
	; Les textes portent leur propre halo, cuit dans le cache : ils sont donc traces ICI et
	; nulle part ailleurs, halo puis coeur. Les destinations font exactement la taille des
	; bitmaps et les positions sont entieres, donc aucun reechantillonnage - c'est ce qui
	; garde les glyphes nets et ce qui exclut ces blits de la mise en garde §3.1.
	Renderer_DrawTexts($g_hBackGfx)
EndFunc   ;==>Renderer_DrawSharpParticles

; Couche sombre : les cercles detournes par l'emission, traces en blanc a leur alpha sur
; fond noir (cf. le pave "COUCHE SOMBRE"). Le drapeau est relu ICI, une fois par pas de
; simulation : sans cercle sombre la couche n'est ni effacee ni tracee, et l'hote cesse de
; la soustraire des le pas ou le dernier disparait.
Func Renderer_DrawDarkParticles()
	$g_bDarkLive = $g_bCircleDarkAny
	If Not $g_bDarkLive Then Return
	Renderer_ClearDC($g_aDarkLayer[$LYR_DC], $CFG_LOGICAL_WIDTH, $CFG_LOGICAL_HEIGHT)
	Layer_FlushGraphicsGdi()                       ; l'effacement GDI avant le trace GDI+
	Renderer_DrawCircles($g_hDarkGfx, $g_aiCircleDark, $g_hBrushCore, $g_hPenCore, 0, 0)
EndFunc   ;==>Renderer_DrawDarkParticles

; Le backbuffer vient d'etre ecrit par GDI (composition du glow) et va l'etre par
; GDI+ : il faut vider la file GDI avant, sinon GDI+ peut peindre sous des pixels
; encore en attente.
Func Layer_FlushGraphicsGdi()
	DllCall($g_hGdi32, "bool", "GdiFlush")
EndFunc   ;==>Layer_FlushGraphicsGdi

; =====================================================================================
;  FRAME
; =====================================================================================

; Prepare les couches pour la frame.
;
; L'effacement passe par un BitBlt BLACKNESS plutot que par _GDIPlus_GraphicsClear :
; c'est un memset pur cote GDI, sans passer par la file de commandes GDI+ (donc
; sans flush a payer derriere). Le noir est aussi l'element neutre du OU bit a bit
; utilise pour le blend additif.
Func Renderer_BeginFrame($bGlow)
	GfxPerf_Begin($PERF_CLEAR)
	Renderer_ClearDC($g_aBackLayer[$LYR_DC], $CFG_LOGICAL_WIDTH, $CFG_LOGICAL_HEIGHT)
	If $bGlow Then Blur_BeginFrame()
	; Les couches vont maintenant recevoir du GDI+ : on vide la file GDI d'abord.
	DllCall($g_hGdi32, "bool", "GdiFlush")
	GfxPerf_End($PERF_CLEAR)
EndFunc   ;==>Renderer_BeginFrame

; Efface un DC en noir opaque (dst = 0), sans source ni brosse.
Func Renderer_ClearDC($hDC, $iW, $iH)
	DllCall($g_hGdi32, "bool", "BitBlt", "handle", $hDC, "int", 0, "int", 0, _
			"int", $iW, "int", $iH, "handle", 0, "int", 0, "int", 0, "dword", $ROP_BLACKNESS)
EndFunc   ;==>Renderer_ClearDC

; =====================================================================================
;  COMPOSITION FINALE
;
;  Tout se fait en GDI, en blend ADDITIF (SRCPAINT : dst = dst OR src). Sur un fond
;  noir avec des sources claires, le OU bit a bit sature exactement comme une
;  addition clampee - c'est le rendu de BlendMode.ADD de Flash, pour le prix d'un
;  blit par couche.
;
;  Consequence a garder en tete : le OU est IDEMPOTENT. Recomposer deux fois la
;  meme passe de glow ne l'intensifie pas. La force des halos ne peut donc pas etre
;  reglee par un nombre de passes : elle est portee par l'alpha des brosses
;  d'emission (courbe $CFG_GLOW_PASSES), et par l'energie propre de chaque niveau de
;  flou (un niveau large est naturellement plus diffus donc plus sombre, ce qui
;  reproduit bien le rapport strength 3 / strength 2 de Fx.explosion).
; =====================================================================================
Func Renderer_ComposeFrame($bGlow)
	Local $hBackDC = $g_aBackLayer[$LYR_DC]

	; 1. Halos : chaque niveau de flou est agrandi ET additionne en une seule
	;    operation StretchBlt SRCPAINT. Passe large d'abord, passe serree ensuite.
	GfxPerf_Begin($PERF_GLOW)
	If $bGlow Then
		Local $iLevelWide = Blur_LevelForRadius($CFG_GLOW_RADIUS_2)
		Local $iLevelTight = Blur_LevelForRadius($CFG_GLOW_RADIUS_1)
		Local $iMax = $iLevelWide
		If $iLevelTight > $iMax Then $iMax = $iLevelTight
		Blur_Build($iMax)

		If $CFG_GLOW_SMOOTH Then
			; Remontee pyramidale : chaque agrandissement est un x2 bilineaire,
			; plus aucun palier dur. Cf. le pave dans Blur.au3.
			Blur_ComposeSmooth($g_hBackGfx, $iLevelWide, $iLevelTight)
		Else
			; Remontee GDI : deux fois plus rapide, mais halos en blocs.
			Blur_CompositeLevel($hBackDC, $iLevelWide)
			Blur_CompositeLevel($hBackDC, $iLevelTight)
		EndIf
	EndIf
	GfxPerf_End($PERF_GLOW)

	; 2. Le coeur net n'est plus blitte depuis une couche separee : il est trace
	;    directement dans le backbuffer par Renderer_DrawSharpParticles(), appele
	;    juste apres par Engine_Frame(). Voir le commentaire de cette fonction pour
	;    le choix SourceOver plutot que OU bit a bit.
EndFunc   ;==>Renderer_ComposeFrame


; Vide la file GDI+ du backbuffer. A appeler avant toute lecture GDI de sa DIB :
; GDI+ met ses traces en file et un BitBlt fait a la place ne les verrait pas.
Func Renderer_FlushBack()
	Layer_FlushGraphics($g_hBackGfx)
	If $g_bDarkLive Then Layer_FlushGraphics($g_hDarkGfx)
EndFunc   ;==>Renderer_FlushBack

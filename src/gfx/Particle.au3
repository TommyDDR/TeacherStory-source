#include-once
#include "Utils.au3"
#include "Renderer.au3"

; =====================================================================================
;  Particle.au3
;  Pool de particules + boucle de mise a jour, portage de mt.deepnight.Particle.
;
;  STRUCTURE
;  ---------
;  La "structure Particle" est stockee en SoA (Structure of Arrays) : un tableau
;  1D par champ, tous indexes par le meme identifiant de particule.
;
;      Particle {                        represente par
;        x, y              ->  $g_aPX[i], $g_aPY[i]
;        dx, dy            ->  $g_aPDX[i], $g_aPDY[i]
;        gx, gy            ->  $g_aPGX[i], $g_aPGY[i]        (gravite, ajoutee a dx/dy)
;        frictX, frictY    ->  $g_aPFrictX[i], $g_aPFrictY[i]
;        rotation          ->  $g_aPRotation[i]              (radians)
;        rotationSpeed(dr) ->  $g_aPRotSpeed[i]              (radians / frame Flash)
;        scale (boite)     ->  $g_aPBoxW[i], $g_aPBoxH[i]    (drawBox(w,h) avant rotation)
;        scaleX, scaleY    ->  $g_aPScaleX[i], $g_aPScaleY[i]
;        ds + dsx / dsy    ->  $g_aPDScaleX[i], $g_aPDScaleY[i], $g_aPScaleMode[i]
;                              (cf. le pave "ECHELLE ANIMEE")
;        life              ->  $g_aPLife[i]                  (frames Flash, fractionnaire)
;        maxLife           ->  $g_aPMaxLife[i]
;        alpha             ->  $g_aPAlpha[i]                 (0..1, anime par da)
;        da                ->  $g_aPDA[i]                    (increment d'alpha / frame)
;        alphaMax          ->  $g_aPAlphaMax[i]              (alpha du remplissage drawBox)
;        delay             ->  $g_aPDelay[i]                 (frames avant apparition)
;        color             ->  $g_aPColor[i]                 (slot de palette : la
;                                                            variante de l'effet ET
;                                                            l'index de couleur, cf.
;                                                            Palette_Slot dans Utils.au3)
;        friction          ->  cf. frictX / frictY
;        alive             ->  $g_aPAlive[i]
;        graphics (trait)  ->  $g_aPPolyCount[i], $g_aPPolyWidth[i], $g_afPolyLocal[]
;                              (lineStyle + moveTo/lineTo ; cf. le pave "POLYLIGNES")
;        addChild(TextField) ->  $g_aPTextId[i]              (cf. le pave "TEXTES")
;        drawCircle(r,...) ->  $g_aPCircleR[i], $g_aPCircleMode[i]
;                              (plein OU contour ; cf. le pave "CERCLES")
;        addChild(Bitmap)  ->  $g_aPSpriteId[i]              (cf. le pave "SPRITES")
;        groundY, bounce   ->  $g_aPGroundY[i], $g_aPBounce[i], $g_aPBounceMode[i],
;        onBounce                $g_aPBounceGroundY[i]       (cf. le pave "COLLISION SOL")
;        onUpdate          ->  $g_aPUpdMode[i], $g_aPUpdAX[i], $g_aPUpdAY[i]
;                              (cf. le pave "MISE A JOUR TYPEE")
;      }
;
;  Champs derives (evitent de refaire la trigo a chaque frame) :
;        $g_aPCos[i], $g_aPSin[i]  = cosinus et sinus de l'orientation, qui
;        placent les 4 sommets de la boite tournee. Calcules une fois au spawn ;
;        recalcules par frame uniquement si dr <> 0.
;
;  Pourquoi SoA plutot qu'un tableau 2D : AutoIt facture chaque acces tableau
;  (~0.35 us) et l'indexation 2D coute davantage. Dans une boucle qui traite des
;  centaines de particules par frame a 200 fps, c'est le facteur dominant. Les
;  tableaux sont prealloues a $CFG_MAX_PARTICLES : aucun ReDim pendant le jeu.
;
;  DUREE DE VIE
;  ------------
;  Les particules vivantes occupent toujours les indices [0 .. count-1]. La mort
;  d'une particule est traitee par compactage en place pendant la boucle de mise
;  a jour : le survivant suivant ecrase le trou. Pas de free-list, pas de trous,
;  et la boucle de rendu reste une plage contigue.
; =====================================================================================

Global $g_aPX[$CFG_MAX_PARTICLES]
Global $g_aPY[$CFG_MAX_PARTICLES]
Global $g_aPDX[$CFG_MAX_PARTICLES]
Global $g_aPDY[$CFG_MAX_PARTICLES]
Global $g_aPGX[$CFG_MAX_PARTICLES]
Global $g_aPGY[$CFG_MAX_PARTICLES]
Global $g_aPFrictX[$CFG_MAX_PARTICLES]
Global $g_aPFrictY[$CFG_MAX_PARTICLES]
Global $g_aPRotation[$CFG_MAX_PARTICLES]
Global $g_aPRotSpeed[$CFG_MAX_PARTICLES]
Global $g_aPBoxW[$CFG_MAX_PARTICLES]
Global $g_aPBoxH[$CFG_MAX_PARTICLES]
Global $g_aPCos[$CFG_MAX_PARTICLES]
Global $g_aPSin[$CFG_MAX_PARTICLES]
Global $g_aPLife[$CFG_MAX_PARTICLES]
Global $g_aPMaxLife[$CFG_MAX_PARTICLES]
Global $g_aPAlpha[$CFG_MAX_PARTICLES]
Global $g_aPDA[$CFG_MAX_PARTICLES]
Global $g_aPAlphaMax[$CFG_MAX_PARTICLES]
Global $g_aPDelay[$CFG_MAX_PARTICLES]
Global $g_aPColor[$CFG_MAX_PARTICLES]
Global $g_aPAlive[$CFG_MAX_PARTICLES]

; =====================================================================================
;  ECHELLE ANIMEE (brique "scale" de BRIQUES-BLOQUANTES.md §2)
;
;  Le modele d'origine anime l'echelle par TROIS champs et deux additions
;  (Particle.hx, update()) :
;
;      scaleX += (ds + dsx) * step
;      scaleY += (ds + dsy) * step
;
;  ds est le terme commun, dsx / dsy les corrections par axe, et AUCUN effet de Fx.hx
;  ne modifie ds en cours de vie autrement que par onUpdate (verifie : seuls nova et
;  hit le font, tous deux non portes). Les deux sommes sont donc CONSTANTES sur la vie
;  d'une particule : le moteur ne stocke pas ds, dsx et dsy mais directement les deux
;  increments deja additionnes, $g_aPDScaleX / $g_aPDScaleY. Trois champs deviennent
;  deux, et la boucle garde ses deux additions.
;
;  AUCUN CLAMP, AUCUNE BORNE. L'echelle peut passer sous zero - c'est la mort par life
;  qui coupe, jamais l'echelle. Un garde-fou "utile" changerait l'aspect.
;
;  DEUX LOIS, ET LA SECONDE N'EST PAS UN INCREMENT. divineDoor pose
;  scaleX = 1 - p.time() dans un onUpdate, et time() n'est PAS une fonction de la vie
;  seule (PORTAGE-FX §4) :
;
;      time() = 1 - (rlife + alpha) / (maxLife + 1)
;
;  L'alpha en fait partie, et les deux termes sont de l'etat DEJA present : la loi se
;  reduit donc a un champ derive, sans hook par particule. $g_aPScaleMode[i] departage
;  les deux, et sert en meme temps de discriminant de forme :
;      $PSCALE_NONE   pas d'echelle animee - le cas de tous les effets d'avant #17
;      $PSCALE_LINEAR scaleX/Y += increment*step
;      $PSCALE_TIME   scaleX = (life + alpha) / (maxLife + 1), scaleY par increment
;      $PSCALE_DAMPED scaleX/Y += increment*step, PUIS increment *= amortissement^step
;
;  LA TROISIEME LOI EST UN onUpdate QUI TOMBE (BRIQUES-BLOQUANTES.md §3). nova fait
;  `p.ds *= 0.90` et hit `p.ds *= 0.95` dans un hook par particule et par frame ; c'est le
;  seul contenu de ces deux onUpdate qui touche l'echelle, et il ne lit rien d'autre que
;  l'increment lui-meme. Un champ "amortissement d'echelle" le remplace donc integralement,
;  sans un seul Call() - c'est exactement ce qu'annoncait la §3 de BRIQUES-BLOQUANTES.md
;  ("deux champs de friction debloqueraient nova et hit").
;
;  L'AMORTISSEMENT EST APPLIQUE APRES LA MISE A JOUR DE L'ECHELLE, jamais avant : onUpdate()
;  s'execute a la toute fin de Particle.update(), donc la premiere frame utilise l'increment
;  NU. Inverser les deux lignes fait perdre une frame de croissance a nova, dont l'echelle
;  est le seul mouvement.
;
;  Sur un pas fractionnaire, l'amortissement se compose comme la friction :
;  amortissement^step = Exp(step * Log(amortissement)), memoise sur une entree pour la meme
;  raison (toutes les particules d'un meme effet partagent la valeur).
;
;  MEME REGIME DE COUT QUE LES POLYLIGNES ET LES TEXTES, et pour la meme raison (cf.
;  PORTAGE-FX §5, le bilan du portage de lightning) : un discriminant lu par particule
;  se paye meme quand la forme est absente. Le compte de particules a echelle animee est
;  donc tenu par increment / decrement, hoiste en booleen en tete de passe, et TOUT le
;  chemin de l'echelle est derriere ce seul test - y compris la recopie du discriminant
;  au compactage et la multiplication des demi-dimensions a l'emission. Quand une
;  echelle EST vivante, une particule qui n'en a pas ne paie qu'une lecture
;  ($g_aPScaleMode) : les quatre autres champs ne sont lus que si le mode est non nul.
;
;  DEUX FORMES SUR TROIS LA CONSOMMENT. Les boites multiplient leurs demi-dimensions, les
;  polylignes leurs coefficients de transformation ; les TEXTES l'ignorent, et aucune des
;  six fonctions de texte de Fx.hx ne pose d'echelle - la mettre a l'echelle demanderait
;  de rasteriser une taille de plus par chaine, pas une multiplication.
; =====================================================================================
Global Const $PSCALE_NONE   = 0                    ; pas d'echelle animee
Global Const $PSCALE_LINEAR = 1                    ; scaleX/Y += (ds + ds[xy])*step
Global Const $PSCALE_TIME   = 2                    ; scaleX = 1 - time()   (divineDoor)
Global Const $PSCALE_DAMPED = 3                    ; increment amorti chaque frame (nova, hit)

Global $g_aPScaleX[$CFG_MAX_PARTICLES]             ; echelle courante, 1 = taille de drawBox
Global $g_aPScaleY[$CFG_MAX_PARTICLES]
Global $g_aPDScaleX[$CFG_MAX_PARTICLES]            ; (ds + dsx), deja additionne au spawn
Global $g_aPDScaleY[$CFG_MAX_PARTICLES]            ; (ds + dsy)
Global $g_aPScaleMode[$CFG_MAX_PARTICLES]          ; $PSCALE_* ci-dessus
Global $g_aPScaleDamp[$CFG_MAX_PARTICLES]          ; $PSCALE_DAMPED : increment *= ceci par frame

; Nombre de particules a echelle animee. Meme contrat que $g_iPolyLiveCount et
; $g_iTextLiveCount : tenu par increment (Particle_SetScale) et decrement (la mort, dans
; Particle_UpdateAndEmit), jamais par recomptage.
Global $g_iScaleLiveCount = 0

; =====================================================================================
;  POLYLIGNES (brique "lines" de BRIQUES-BLOQUANTES.md §5)
;
;  Une particule est soit une BOITE (le cas de tous les effets portes jusqu'a
;  lightning : $g_aPBoxW / $g_aPBoxH, rendue en GdipFillPolygon), soit une POLYLIGNE
;  (lineStyle + moveTo/lineTo cote Flash, rendue en GdipDrawLines avec un stylo
;  partage). $g_aPPolyCount[i] departage : 0 = boite, N > 0 = polyligne de N sommets.
;
;  Les sommets sont stockes en coordonnees LOCALES - relatives au centre de la
;  particule, exactement comme les quatre coins d'une boite le sont implicitement.
;  Ils sont transformes en coordonnees ecran a l'emission, par la MEME rotation que
;  les boites : une polyligne suit donc dr si un effet en pose un.
;
;  POURQUOI UN EMPLACEMENT DE TAILLE FIXE PAR PARTICULE, ET PAS UN POOL DE SOMMETS.
;  Un pool a curseur (allouer $CFG_POLY_STRIDE flottants au spawn, avancer un curseur)
;  serait quatre fois plus petit en memoire, mais il faudrait le COMPACTER en meme
;  temps que le pool de particules - la boucle de mise a jour comble les trous laisses
;  par les morts en place, et les index de sommets suivraient. Cela ajoute un second
;  curseur et un second cas de recopie a la boucle la plus chaude du moteur, pour
;  economiser ~1,5 Mo dans un programme qui alloue plusieurs couches 32bpp plein ecran.
;  Le compromis est donc inverse : l'emplacement est indexe par la particule
;  ($i * $CFG_POLY_STRIDE), il se deplace avec elle, et il n'y a rien a allouer.
;
;  COUT DANS LA BOUCLE CHAUDE. Une seule lecture de tableau par particule et par frame
;  ($g_aPPolyCount[$i]), et elle est elle-meme evitee par un test booleen tant
;  qu'aucune polyligne n'est vivante ($g_iPolyLiveCount, cf. Particle_UpdateAndEmit) -
;  c'est-a-dire dans tous les effets portes sauf lightning.
; =====================================================================================
Global $g_aPPolyCount[$CFG_MAX_PARTICLES]          ; 0 = boite, sinon nb de sommets
Global $g_aPPolyWidth[$CFG_MAX_PARTICLES]          ; epaisseur du stylo (lineStyle)
Global $g_afPolyLocal[$CFG_MAX_PARTICLES * $CFG_POLY_STRIDE] ; sommets LOCAUX, x,y entrelaces

; Nombre de polylignes vivantes. Tenu par increment (Particle_SetPolyline) et decrement
; (la mort, dans Particle_UpdateAndEmit), jamais par recomptage : sa seule raison d'etre
; est de sauter toute la gestion des polylignes quand il n'y en a aucune, et le recompter
; aurait demande une lecture de tableau par particule et par frame - exactement le cout
; qu'il sert a eviter.
Global $g_iPolyLiveCount = 0

; =====================================================================================
;  TEXTES (brique "text" de BRIQUES-BLOQUANTES.md §8)
;
;  Troisieme forme qu'une particule peut porter, apres la boite et la polyligne : le
;  champ de texte que six fonctions de Fx.hx lui attachent par addChild(). La particule
;  n'en garde qu'UN ENTIER, l'index de slot du bitmap deja rasterise dans le cache de
;  Text.au3 ; les dimensions et le recentrage vivent dans le cache, pas ici. 0 = pas de
;  texte.
;
;  MEME REGIME DE COUT QUE LES POLYLIGNES, et pour la meme raison (cf. PORTAGE-FX §5,
;  le bilan du portage de lightning) : un discriminant de forme se paye par particule
;  meme quand la forme est absente. Le compte de textes vivants est donc tenu par
;  increment / decrement, hoiste en booleen en tete de passe, et TOUT le chemin du texte
;  est derriere ce seul test - y compris la recopie du discriminant au compactage.
;
;  Le texte n'est PAS TOURNE : aucune des six fonctions ne pose rotation ni dr sur la
;  particule qui porte le champ, et le blit se fait donc droit. C'est ce qui permet a la
;  liste de trace des textes de n'avoir ni cos ni sin.
; =====================================================================================
Global $g_aPTextId[$CFG_MAX_PARTICLES]             ; 0 = pas de texte, sinon slot de cache

; Nombre de textes vivants. Meme contrat que $g_iPolyLiveCount : tenu par increment
; (Particle_SetText) et decrement (la mort, dans Particle_UpdateAndEmit), jamais par
; recomptage - recompter demanderait une lecture de tableau par particule et par frame,
; c'est-a-dire exactement le cout que ce compteur sert a eviter.
Global $g_iTextLiveCount = 0

; =====================================================================================
;  CERCLES (briques "circles" §4 et CONTOURS de "lines" §5 de BRIQUES-BLOQUANTES.md)
;
;  Quatrieme forme qu'une particule peut porter : un disque plein (beginFill +
;  drawCircle) ou un anneau (lineStyle + drawCircle). $g_aPCircleMode[i] departage les
;  deux et sert de discriminant ; $g_aPCircleR[i] est le rayon AVANT echelle.
;
;  LES DEUX MOITIES N'EN FONT QU'UNE ICI, et c'etait annonce : BRIQUES-BLOQUANTES.md §5
;  note que le contour de cercle "a besoin d'un rayon par particule, c'est-a-dire de la
;  moitie de la brique circles". Les deux partagent donc ce rayon, cette liste de trace
;  et ce discriminant - un anneau n'est pas une forme de plus dans la boucle chaude, il
;  n'est qu'une valeur de mode.
;
;  L'ANNEAU REUTILISE $g_aPPolyWidth pour la largeur de son stylo. Une particule est soit
;  une polyligne, soit un cercle, jamais les deux : le champ est deja "la largeur du
;  lineStyle de cette particule", il n'y avait pas de raison d'en ajouter un second. Les
;  cinq usages de contour de Fx.hx tracent tous a 1 px, mais la largeur reste un
;  parametre - comme pour les polylignes, ou lightning trace a 1 et attention a 2.
;
;  MEME REGIME DE COUT QUE LES TROIS FORMES PRECEDENTES : compte tenu par increment /
;  decrement, hoiste en booleen en tete de passe, et tout le chemin derriere ce test - y
;  compris la recopie du discriminant au compactage.
;
;  L'ECHELLE ANIMEE LES CONSOMME, comme les boites et les polylignes : rx = r*scaleX et
;  ry = r*scaleY, calcules a l'emission. C'est ce qui donne l'ellipse 30x15 du disque au
;  sol de done (scaleY = 0.5) et le disque qui double de row (ds = 0.3).
;
;  LA GRAPPE (forme 2 de la brique "circles", BRIQUES-BLOQUANTES.md §4). Les trois effets
;  de fumee - smokeBomb, smoke, groundSmoke - n'ecrivent pas UN drawCircle par particule
;  mais un AMAS : un disque centre, puis 1 a 4 disques decentres tires au hasard. C'est de
;  la que vient la silhouette irreguliere de la fumee ; un disque unique donnerait des
;  bulles regulieres.
;
;      p.graphics.beginFill(col, alpha);
;      p.graphics.drawCircle(0,0, 6);
;      for(j in 0...irnd(1,4)) {
;          p.graphics.endFill();
;          p.graphics.beginFill(col, alpha);        // groundSmoke : alpha*0.8
;          p.graphics.drawCircle(rnd(2,3,true), rnd(2,3,true), rnd(2,3));
;      }
;
;  UN SATELLITE N'EST PAS UNE PARTICULE, C'EST UNE ENTREE DE LISTE DE PLUS. Les deux
;  options que BRIQUES-BLOQUANTES.md §4 laissait ouvertes etaient "N entrees de liste" et
;  "une brosse nuage pre-rendue" ; c'est la premiere qui est ecrite, parce que la seconde
;  fige l'alea de la grappe a la cuisson et qu'il faudrait alors un jeu de variantes pour
;  le retrouver. La liste de trace est deja indexee par SLOT DE TRACE et non par particule
;  (cf. Renderer.au3) : il n'y avait donc rien a decoupler, seulement une boucle a ajouter
;  dans la branche d'emission des cercles.
;
;  QUATRE FLOTTANTS PAR SATELLITE, ET LE QUATRIEME N'EST PAS DECORATIF : groundSmoke pose
;  alpha sur son disque central et alpha*0.8 sur ses satellites. Un facteur d'alpha par
;  satellite est donc necessaire, et il tient dans le meme emplacement.
;
;  LE STOCKAGE EST CELUI DES POLYLIGNES, et c'est le precedent de $g_aPPolyWidth : une
;  particule est un trace ou un cercle, jamais les deux. $g_afPolyLocal offre
;  $CFG_POLY_STRIDE = 16 flottants par particule, soit EXACTEMENT 4 satellites de 4
;  flottants (lx, ly, r, facteur d'alpha). Rien a allouer, rien a compacter de plus qu'un
;  emplacement qui suit deja sa particule.
;
;  AUCUN COMPTEUR DE PLUS, ET AUCUN DRAPEAU DE PASSE DE PLUS. Le compte de satellites n'est
;  lu que dans la branche des cercles, elle-meme derriere $bAnyCircle : une particule qui
;  n'est pas un cercle ne le paye jamais, et un cercle sans grappe ne paye qu'une lecture.
;  C'est pour la meme raison que Particle_SetCircle() remet ce compte a zero : c'est le seul
;  chemin vers la forme cercle, donc le seul endroit ou un slot recycle pourrait ressusciter
;  la grappe de son occupant precedent.
;
;  LES SATELLITES TOURNENT AVEC LA PARTICULE, contrairement au disque centre - qui est
;  invariant par rotation, d'ou le "AUCUNE ROTATION" de Renderer.au3. Les trois effets de
;  fumee posent un dr de 2 a 10 degres par frame et leurs satellites sont a 2 ou 3 px du
;  centre : c'est visible. Leurs coordonnees sont donc LOCALES et transformees par le meme
;  cos/sin que les sommets d'une polyligne.
; =====================================================================================
Global $g_aPCircleR[$CFG_MAX_PARTICLES]            ; rayon de drawCircle, AVANT echelle
Global $g_aPCircleMode[$CFG_MAX_PARTICLES]         ; $PCIRCLE_* (cf. Renderer.au3)
Global $g_aPCircleSat[$CFG_MAX_PARTICLES]          ; 0 = disque seul, N = grappe de N satellites

; Nombre de cercles vivants. Meme contrat que $g_iPolyLiveCount.
Global $g_iCircleLiveCount = 0

; =====================================================================================
;  SPRITES (brique "sprites" de BRIQUES-BLOQUANTES.md §9)
;
;  Cinquieme forme : la frame d'atlas que sept fonctions de Fx.hx attachent a leur
;  particule par addChild(Bitmap). Comme pour un texte, la particule n'en garde qu'UN
;  ENTIER - l'index du slot decoupe par Sprite.au3, ou 0 pour "pas de sprite".
;
;  Meme regime de cout que les quatre autres formes, et meme invariant de compactage.
;
;  LE SPRITE N'EST NI TOURNE NI MIS A L'ECHELLE. notes, le seul effet a sprite porte, ne
;  pose ni rotation ni dr ni ds ; et une echelle sur un blit demanderait un
;  reechantillonnage par frame, ce que l'invariant §3.1 de PORTAGE-FX interdit. C'est ce
;  qui permet a la liste de trace des sprites de n'avoir ni cos ni sin ni rayon.
; =====================================================================================
Global $g_aPSpriteId[$CFG_MAX_PARTICLES]           ; 0 = pas de sprite, sinon slot d'atlas

; Nombre de sprites vivants. Meme contrat que $g_iPolyLiveCount.
Global $g_iSpriteLiveCount = 0

; =====================================================================================
;  HALO PAR PARTICULE (le p.filters = [ GlowFilter(...) ] de Fx.hx)
;
;  Fx.hx ne connait aucun interrupteur de halo : chaque effet pose - ou ne pose pas -
;  un GlowFilter sur SES particules, et certains effets melangent les deux dans la meme
;  emission (illuminate, row, column, done : un groupe flou, un groupe a halo). La
;  granularite du source est donc LA PARTICULE, pas l'effet, et encore moins le moteur.
;
;  Le drapeau est pose par Particle_SetGlow(), a l'emission, par les seuls effets dont
;  le source ecrit un GlowFilter COLORE sur une boite, un cercle ou une polyligne. Les
;  BlurFilter, les GlowFilter noirs (0x0 : invisibles dans une composition additive,
;  cf. Fx_Word) et les effets sans filtre ne posent rien - defaut False, exactement
;  comme p.filters reste vide par defaut cote Flash. Les textes et les sprites ne
;  passent PAS par ce drapeau : leur halo est cuit par slot de cache (Text.au3,
;  Sprite.au3), ou "0 = l'effet n'en pose pas" encode deja la meme information.
;
;  MEME REGIME DE COUT QUE LES FORMES : compte tenu par increment (Particle_SetGlow) et
;  decrement (la mort), hoiste en booleen en tete de passe. Quand aucune particule a
;  halo ne vit, l'emission ne paye qu'un test booleen par particule et une ecriture de
;  sentinelle 0 dans la liste de glow - cette ecriture n'est pas optionnelle : les
;  listes de trace survivent aux frames sans simulation et un slot recycle
;  ressusciterait le halo de son occupant precedent (cf. Renderer_DrawQuads, qui saute
;  les entrees d'alpha nul).
; =====================================================================================
Global $g_aPGlow[$CFG_MAX_PARTICLES]               ; True = GlowFilter colore dans le source

; Nombre de particules a halo vivantes. Meme contrat que $g_iPolyLiveCount. Il sert
; aussi au moteur : la chaine de flou entiere (effacement, emission, pyramide,
; remontee) est sautee quand il est nul - c'est lui qui a remplace la bascule globale.
Global $g_iGlowLiveCount = 0

; =====================================================================================
;  ANCRAGE A L'ECRAN PAR PARTICULE
;
;  Fx.hx range chaque particule dans un conteneur d'affichage : celui de la scene pour
;  presque tous les effets, celui du HUD pour les deux que le jeu pose sur la jauge
;  (`fx.orb(hud, ...)` et `fx.shineMC(hud, ...)`, via registerInto). Une particule du
;  HUD ne suit donc pas la camera.
;
;  Ce moteur n'a qu'une couche : c'est l'hote qui decale les particules vivantes quand
;  la camera bouge (Particle_ShiftAll). Le drapeau dit lesquelles il doit laisser en
;  place. Il est pose AU SPAWN, d'apres le mode d'emission courant
;  (Particle_SetSpawnScreenAnchored) : l'appelant encadre son emetteur, comme il
;  choisissait le conteneur cote Flash, et aucun emetteur ne change de signature.
;
;  MEME REGIME DE COUT QUE LE HALO : compte tenu par increment (le spawn) et decrement
;  (la mort), hoiste en booleen en tete de passe. L'invariant du compactage est le
;  meme aussi - Particle_Spawn ecrit le drapeau pour TOUTE particule, et une passe ou
;  il en vit au moins une le recopie a chaque deplacement, meme FAUX.
; =====================================================================================
Global $g_aPScreen[$CFG_MAX_PARTICLES]             ; True = ancree a l'ecran (conteneur HUD)

; Nombre de particules ancrees vivantes. Meme contrat que $g_iGlowLiveCount.
Global $g_iScreenLiveCount = 0

; Mode d'emission courant : True entre Particle_SetSpawnScreenAnchored(True) et (False).
Global $g_bParticleSpawnScreen = False

; Marge du rectangle englobant des particules ancrees, en unites de couche : ce que
; le trace d'une particule peut depasser de son centre. Le plus large est le halo de
; la passe large ($CFG_GLOW_RADIUS_2), que la remontee bilineaire etale encore.
Global Const $PART_SCREEN_BOUNDS_PAD = 2 * $CFG_GLOW_RADIUS_2

; =====================================================================================
;  COLLISION SOL (brique "ground" de BRIQUES-BLOQUANTES.md §1)
;
;  mt.deepnight.Particle.update() teste un plan horizontal APRES le mouvement et AVANT
;  l'arrondi pixel :
;
;      if( groundY!=null && dy>0 && ry>=groundY ) {
;          dy = -dy*bounce;
;          ry = groundY-1;
;          if( onBounce!=null ) onBounce();
;      }
;
;  Trois details qui comptent, tous reproduits tels quels :
;   - dy > 0 EST OBLIGATOIRE. Sans lui, une particule qui traverse le plan en MONTANT
;     serait renvoyee vers le bas.
;   - ry = groundY - 1, pas groundY : un pixel AU-DESSUS du plan.
;   - le sol est PAR PARTICULE, et la plupart n'en ont pas. Un groundY "absent" est code
;     par une SENTINELLE hors champ ($PART_NO_GROUND) plutot que par un test de nullite :
;     la comparaison reste numerique, et il n'y a rien de special a tester.
;
;  bounce VAUT 0.85 AU CONSTRUCTEUR ET reset() NE LE REMET PAS (PORTAGE-FX §4). Les
;  emetteurs le posent donc explicitement ; Particle_SetGround l'exige en parametre pour
;  qu'aucun ne l'oublie.
;
;  onBounce EST PORTE EN RECETTE TYPEE, PAS EN Call(). Aucun des cinq hooks de rebond
;  portes n'est reductible a un champ : celui de sand retire dx et dy au hasard a CHAQUE
;  rebond, en plus de deplacer le sol et d'annuler la gravite ; celui de rainDots tue la
;  vie et remplace la chute par un glissement lateral ; celui de dotsExplosion detruit ;
;  celui de papers freine, ralentit la rotation et eteint ; celui d'itemRain, seul de son
;  espece, ACCELERE la rotation et l'inverse a chaque contact. Un
;  Call() par rebond serait pourtant peu couteux - un grain rebondit une fois ou deux. Ce
;  qui coute, c'est le DISCRIMINANT : le lire par particule et par frame est exactement ce
;  que le regime de compte hoiste cherche a eviter. $g_aPBounceMode n'est donc lu que dans
;  la branche de rebond, elle meme derriere le drapeau de passe ET derriere le test de sol.
;
;  $g_aPBounceGroundY porte le sol que la recette REAFFECTE (p.groundY = y chez sand) :
;  c'est le seul etat dont elle ait besoin en plus de ses constantes.
;
;  LA SIXIEME RECETTE EST LA PREMIERE A COMPTER. BRIQUES-BLOQUANTES.md §3 classait
;  l'onBounce de dustCeil "irreductible, meme a une recette - etat par particule", et c'est
;  a moitie vrai : il lui faut bien un etat, mais UN SEUL ENTIER, et il ne se lit que dans
;  la branche de rebond. Ce n'est donc pas un Call() par particule et par frame, c'est un
;  champ de plus dans le bloc froid - le meme regime que $g_aPBounceGroundY. Le compteur
;  vit dans $g_aPBounceCount, il est mis a zero par Particle_SetGround() et incremente au
;  contact ; les deux paliers du source (1er rebond, puis 2e et suivants) se lisent dessus.
;
;  LA DESTRUCTION IMMEDIATE N'EXISTE PAS DANS CETTE BOUCLE, et c'est sans consequence
;  visible. Le destroy() de dotsExplosion est porte en posant l'alpha ET la vie a zero :
;  la particule n'est plus emise dans aucune liste de trace des cette frame (le test
;  "$iA < 1" la saute), et la passe suivante la retire du pool par le chemin de mort
;  ordinaire. Un slot de plus pendant une frame, jamais un pixel de plus.
; =====================================================================================
Global Const $PBOUNCE_NONE     = 0                 ; rebond nu : dy = -dy*bounce
Global Const $PBOUNCE_SAND     = 1                 ; la recette de Fx.sand
Global Const $PBOUNCE_RAINDOTS = 2                 ; la recette de Fx.rainDots : le glissement
Global Const $PBOUNCE_KILL     = 3                 ; l'onBounce de Fx.dotsExplosion : destroy()
Global Const $PBOUNCE_PAPERS   = 4                 ; la recette de Fx.papers : la feuille se pose
Global Const $PBOUNCE_ITEMRAIN = 5                 ; la recette de Fx.itemRain : le coup de pied
Global Const $PBOUNCE_DUSTCEIL = 6                 ; la recette de Fx.dustCeil : elle COMPTE

; Sentinelle "pas de sol". Hors du buffer logique par plusieurs ordres de grandeur : le
; test ry >= groundY ne peut donc jamais passer, sans qu'aucun cas particulier soit ecrit.
Global Const $PART_NO_GROUND = 1000000000

Global $g_aPGroundY[$CFG_MAX_PARTICLES]            ; plan de collision, ou la sentinelle
Global $g_aPBounce[$CFG_MAX_PARTICLES]             ; coefficient de restitution
Global $g_aPBounceMode[$CFG_MAX_PARTICLES]         ; $PBOUNCE_* : la recette d'onBounce
Global $g_aPBounceGroundY[$CFG_MAX_PARTICLES]      ; sol que la recette reaffecte
Global $g_aPBounceCount[$CFG_MAX_PARTICLES]        ; $PBOUNCE_DUSTCEIL : rebonds deja subis

; Nombre de particules a sol. Meme contrat que $g_iPolyLiveCount.
Global $g_iGroundLiveCount = 0

; =====================================================================================
;  MISE A JOUR TYPEE (le p.onUpdate de mt.deepnight.Particle)
;
;  Douze effets de Fx.hx posent un onUpdate. Onze se sont reduits a de l'etat deja present,
;  sans une ligne dans la boucle : divineDoor en champ DERIVE ($PSCALE_TIME), orb et nova
;  par un calcul de vie A L'EMISSION, papers en dr, nova et hit en echelle AMORTIE
;  ($PSCALE_DAMPED), et la moitie dr de celui de hit ne se voit tout simplement pas.
;
;  IL EN RESTE DEUX QUI NE SE REDUISENT A RIEN, ceux de hello et de floatingObject, et ils
;  ont le meme trait : ils TIRENT DU HASARD A CHAQUE FRAME. Aucune loi derivee d'un champ
;  ne produit une suite aleatoire ; il faut donc bien executer quelque chose par frame.
;
;  LA REPONSE EST CELLE DE L'onBounce : UNE RECETTE TYPEE, PAS UNE CLOTURE. Un discriminant
;  par particule, lu dans la boucle, et une branche ecrite en dur par recette. Aucun Call()
;  - il coute ~7 us en AutoIt, soit plus que la mise a jour complete d'une particule.
;
;  ET ELLE NE COUTE RIEN AUX AUTRES EFFETS : tout le chemin est derriere le drapeau hoiste
;  $bAnyUpd, exactement comme les cinq formes et la collision sol. Tant qu'aucune particule
;  a recette n'est vivante, la boucle ne lit meme pas le discriminant.
;
;  LA RECETTE DE hello N'ECRIT PAS DANS LA POSITION STOCKEE, et ce n'est pas un detail :
;  son setPos repart du point d'ANCRAGE capture par la cloture, jamais de p.x. Ecrire le
;  tremblement dans $g_aPX le ferait s'accumuler et la chaine partirait en derive. La
;  recette decale donc uniquement les coordonnees d'EMISSION, apres l'ecriture compactee -
;  ce qui est aussi la seule position ou elle puisse etre : le point stocke doit rester le
;  point d'ancrage pour toutes les frames suivantes.
;
;  Les deux amplitudes sont par particule ($g_aPUpdAX / $g_aPUpdAY) : c'est ce qui permet a
;  floatingObject de reutiliser le meme couple de champs sans en ajouter.
;
;  CE QUE floatingObject A DEMANDE EN PLUS, ET C'EST UNE SECONDE RECETTE ET NON LA MEME :
;  son onUpdate ne tire PAS du hasard, il lit une HORLOGE - `mc.y = sin(man.time*0.04)*10`,
;  ou man.time est le compteur de frames du Manager. Le pronostic de BRIQUES-BLOQUANTES.md §3
;  ("il la reutilisera telle quelle") etait donc juste sur les champs et faux sur la loi. Les
;  deux recettes partagent tout le reste : meme discriminant, meme drapeau hoiste, meme
;  position dans la boucle, et le meme principe - decaler l'EMISSION, jamais la position
;  stockee. L'horloge, elle, est GLOBALE ($g_fParticleTime) : aucun champ de plus.
; =====================================================================================
Global Const $PUPD_NONE  = 0                       ; aucun onUpdate : le cas general
Global Const $PUPD_JITTER = 1                      ; la recette de Fx.hello : le tremblement
;                                                    amorti par time(), retire par frame
Global Const $PUPD_FLOAT = 2                       ; floatingObject : l'oscillation en Y,
;                                                    sin(temps global * ampX) * ampY

Global $g_aPUpdMode[$CFG_MAX_PARTICLES]            ; $PUPD_* : la recette d'onUpdate
Global $g_aPUpdAX[$CFG_MAX_PARTICLES]              ; amplitude X, avant amortissement
Global $g_aPUpdAY[$CFG_MAX_PARTICLES]              ; amplitude Y, avant amortissement

; Nombre de particules a recette. Meme contrat que $g_iPolyLiveCount.
Global $g_iUpdLiveCount = 0

; L'HORLOGE GLOBALE, en frames Flash - le `man.time` de Manager.hx, qui fait `time += 1` a
; chaque passe de son update(). Elle avance ici de $fStep et non de 1 : le moteur simule en
; pas fractionnaires, et a la cadence nominale les deux coincident au bit pres. Une seule
; addition par frame, hors de toute boucle - elle ne coute rien a personne.
;
; Elle n'est PAS remise a zero par Particle_Clear : le temps du jeu ne repart pas parce que
; l'ecran se vide, et l'oscillation de floatingObject n'a pas de phase d'origine a retrouver.
Global $g_fParticleTime = 0

Global $g_iParticleCount = 0

; =====================================================================================
;  PLAFOND (Particle.LIMIT de mt.deepnight.Particle, issue #1297)
;
;  Fx.update pose Particle.LIMIT = Const.LOWQ ? 40 : 130 avant chaque Particle.update().
;  La boucle de la librairie ne tue rien au-dela du plafond : elle EFFACE les plus vieilles.
;  Toute particule d'index i < ALL.length - LIMIT (et sans ignoreLimit) perd 0.10 d'alpha
;  par frame, EN PLUS de son da, meme quand sa vie n'est pas finie ; elle n'est detruite
;  qu'a la fin de sa vie, alpha alors deja nul. Les particules vivantes occupent ici
;  [0 .. count-1] dans leur ordre de naissance, comme ALL : le meme test d'index suffit.
;  Le compactage n'y change rien (index d'origine j = i - morts deja retirees, longueur
;  courante = j + count - i, d'ou i < count - LIMIT).
;
;  0 = aucun plafond : c'est la qualite normale du portage (cf. $CFG_PARTICLE_LIMIT_LOWQ).
;  ignoreLimit n'est pas porte : seul floatingObject le pose, et le jeu ne le joue pas
;  (les objets perdus de l'ambiance hors classe ne passent pas par ce moteur).
; =====================================================================================
Global $g_iParticleLimit = 0

; Bornes de culling : une particule entierement hors champ n'est pas emise.
Global Const $PART_CULL_MARGIN = 8

; =====================================================================================
;  CREATION / DESTRUCTION
; =====================================================================================

; Cree une particule. Retourne l'index alloue, ou -1 si le pool est plein (la
; particule est alors simplement ignoree : jamais de reallocation a chaud).
;
;  $fBoxW / $fBoxH : dimensions de drawBox() AVANT rotation.
;  $fRotation      : en RADIANS (Fx.hx stocke des degres, la conversion est faite
;                    a l'appel ; on travaille en radians pour eviter deg->rad par frame).
;  $fAlpha         : alpha de depart (Fx.explosion part de 0).
;  $fAlphaMax      : alpha du remplissage passe a drawBox().
Func Particle_Spawn($fX, $fY, $fDX, $fDY, $fBoxW, $fBoxH, $fLife, $iColor, _
		$fAlpha = 1, $fDA = 0, $fAlphaMax = 1, $fFrictX = 1, $fFrictY = 1, _
		$fRotation = 0, $fRotSpeed = 0, $fDelay = 0, $fGX = 0, $fGY = 0)

	If $g_iParticleCount >= $CFG_MAX_PARTICLES Then Return -1
	Local $i = $g_iParticleCount

	$g_aPX[$i] = $fX
	$g_aPY[$i] = $fY
	$g_aPDX[$i] = $fDX
	$g_aPDY[$i] = $fDY
	$g_aPGX[$i] = $fGX
	$g_aPGY[$i] = $fGY
	$g_aPFrictX[$i] = $fFrictX
	$g_aPFrictY[$i] = $fFrictY
	$g_aPRotation[$i] = $fRotation
	$g_aPRotSpeed[$i] = $fRotSpeed
	$g_aPBoxW[$i] = $fBoxW
	$g_aPBoxH[$i] = $fBoxH
	$g_aPLife[$i] = $fLife
	$g_aPMaxLife[$i] = $fLife
	$g_aPAlpha[$i] = $fAlpha
	$g_aPDA[$i] = $fDA
	$g_aPAlphaMax[$i] = $fAlphaMax
	$g_aPDelay[$i] = $fDelay
	$g_aPColor[$i] = $iColor
	$g_aPAlive[$i] = True

	; Forme par defaut : une boite. Le slot a pu appartenir a une polyligne ou a un texte
	; mort, il faut donc annuler les deux discriminants explicitement - sinon la nouvelle
	; particule heriterait de ses sommets ou de sa chaine. Particle_SetPolyline() et
	; Particle_SetText() reposent ces champs juste apres, pour les formes concernees.
	$g_aPPolyCount[$i] = 0
	$g_aPTextId[$i] = 0
	$g_aPCircleMode[$i] = $PCIRCLE_NONE
	$g_aPSpriteId[$i] = 0

	; Pas de halo par defaut : p.filters est vide cote Flash tant que l'effet n'y pose
	; rien. Meme raisonnement d'annulation que les formes - le slot a pu appartenir a une
	; particule a halo morte.
	$g_aPGlow[$i] = False

	; L'ancrage, lui, est ecrit pour TOUTE particule d'apres le mode d'emission courant
	; (cf. le pave "ANCRAGE A L'ECRAN PAR PARTICULE") : le slot ne garde donc jamais
	; celui d'un occupant mort.
	$g_aPScreen[$i] = $g_bParticleSpawnScreen
	If $g_bParticleSpawnScreen Then $g_iScreenLiveCount += 1

	; Echelle FIXE par defaut, et c'est le meme raisonnement : le slot a pu porter une
	; echelle animee morte. Un seul champ a annuler et non cinq - les quatre autres ne sont
	; jamais lus quand le mode est nul, et Particle_SetScale() les repose tous les quatre
	; pour les particules concernees.
	$g_aPScaleMode[$i] = $PSCALE_NONE

	; Pas de sol par defaut, et c'est encore le meme raisonnement. La sentinelle rend
	; l'invariant du compactage TRIVIAL pour cette brique : tout slot vivant porte soit un
	; vrai sol, soit cette valeur, quel que soit l'etat du drapeau de passe.
	$g_aPGroundY[$i] = $PART_NO_GROUND

	; Aucune recette de mise a jour par defaut. Meme raisonnement que l'echelle : un seul
	; champ a annuler, les deux amplitudes n'etant jamais lues quand le mode est nul.
	$g_aPUpdMode[$i] = $PUPD_NONE

	; Cosinus et sinus de l'orientation : ce sont eux qui placent les 4 sommets de
	; la boite tournee au moment de l'emission. Calcules une fois ici car dr = 0
	; dans Fx.explosion (et dans la quasi-totalite des effets de Fx.hx).
	$g_aPCos[$i] = Cos($fRotation)
	$g_aPSin[$i] = Sin($fRotation)

	$g_iParticleCount = $i + 1
	Return $i
EndFunc   ;==>Particle_Spawn

; Transforme une particule deja creee en POLYLIGNE de $iVertCount sommets, tracee au
; stylo d'epaisseur $fPenWidth (le premier argument de lineStyle cote Flash).
;
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu, puis a remplir
; sommet par sommet par Particle_SetPolyVertex(). Les dimensions de boite passees a
; Particle_Spawn() sont alors ignorees par le rendu.
;
; $iVertCount est borne a $CFG_POLY_MAX_VERTS : un emetteur qui demande plus voit sa
; polyligne tronquee, jamais deborder sur la particule voisine.
Func Particle_SetPolyline($iIndex, $iVertCount, $fPenWidth)
	If $iIndex < 0 Then Return                     ; pool plein : Particle_Spawn a rendu -1
	If $iVertCount > $CFG_POLY_MAX_VERTS Then $iVertCount = $CFG_POLY_MAX_VERTS
	$g_aPPolyCount[$iIndex] = $iVertCount
	$g_aPPolyWidth[$iIndex] = $fPenWidth
	$g_iPolyLiveCount += 1
EndFunc   ;==>Particle_SetPolyline

; Pose le sommet $iVert (0 = le moveTo) d'une polyligne, en coordonnees LOCALES.
; Les sommets au-dela de la capacite sont ignores, comme le troncage ci-dessus.
Func Particle_SetPolyVertex($iIndex, $iVert, $fLocalX, $fLocalY)
	If $iIndex < 0 Or $iVert >= $CFG_POLY_MAX_VERTS Then Return
	Local $iAt = $iIndex * $CFG_POLY_STRIDE + $iVert * 2
	$g_afPolyLocal[$iAt] = $fLocalX
	$g_afPolyLocal[$iAt + 1] = $fLocalY
EndFunc   ;==>Particle_SetPolyVertex

; Attache a une particule deja creee le TEXTE dont le bitmap occupe le slot $iTextId du
; cache de Text.au3 (l'equivalent de p.addChild(tf) cote Flash). Les dimensions de boite
; passees a Particle_Spawn() sont alors ignorees par le rendu.
;
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu et un slot obtenu de
; Text_GetSlot(). Un slot nul (cache plein, police absente, chaine vide) laisse la
; particule sans texte : elle est simplement invisible, sans handle mort.
Func Particle_SetText($iIndex, $iTextId)
	If $iIndex < 0 Or $iTextId <= 0 Then Return     ; pool plein, ou rien a attacher
	$g_aPTextId[$iIndex] = $iTextId
	$g_iTextLiveCount += 1
EndFunc   ;==>Particle_SetText

; Anime l'ECHELLE d'une particule deja creee (brique "scale", cf. le pave du meme nom).
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu.
;
;  $fIncX / $fIncY : les sommes (ds + dsx) et (ds + dsy) du source, DEJA additionnees -
;                    le moteur ne stocke pas ds separement.
;  $iMode          : $PSCALE_LINEAR (le cas general), $PSCALE_TIME ou scaleX suit
;                    1 - time() au lieu d'un increment (divineDoor ; en mode TIME,
;                    $fIncX est ignore et $fIncY reste un increment ordinaire), ou
;                    $PSCALE_DAMPED ou les deux increments sont multiplies par
;                    $fDamp a chaque frame APRES avoir servi (nova, hit).
;  $fStartX / $fStartY : l'echelle de DEPART, 1 par defaut.
;  $fDamp          : le facteur d'amortissement de $PSCALE_DAMPED, ignore par les deux
;                    autres modes. 1 = pas d'amortissement.
;
; L'echelle part de 1 dans presque tous les cas : les effets de Fx.hx posent ds / dsx /
; dsy, pas scaleX / scaleY, et reset() n'y touche pas (PORTAGE-FX §4). La seule exception
; portee est le disque au sol de done, qui pose scaleY = 0.5 SANS aucun increment : une
; echelle STATIQUE et anisotrope, d'ou les deux derniers parametres. Le mode reste
; $PSCALE_LINEAR avec des increments nuls - le modele "un rayon, que l'echelle multiplie"
; est ainsi preserve, plutot que d'aplatir le rayon a l'emission.
Func Particle_SetScale($iIndex, $fIncX, $fIncY, $iMode = $PSCALE_LINEAR, _
		$fStartX = 1, $fStartY = 1, $fDamp = 1)
	If $iIndex < 0 Then Return                     ; pool plein : Particle_Spawn a rendu -1
	; Un mode nul laisserait le compteur monter sans que la mort le redescende (elle ne
	; decremente que pour un mode non nul) : on refuse plutot que de fuir.
	If $iMode <= $PSCALE_NONE Then Return
	$g_aPScaleMode[$iIndex] = $iMode
	$g_aPScaleX[$iIndex] = $fStartX
	$g_aPScaleY[$iIndex] = $fStartY
	$g_aPDScaleX[$iIndex] = $fIncX
	$g_aPDScaleY[$iIndex] = $fIncY
	; Ecrit pour TOUS les modes : le slot a pu porter une echelle amortie morte, et le bloc
	; de compactage ne recopie ce champ que sous $PSCALE_DAMPED. Un 1 y est neutre.
	$g_aPScaleDamp[$iIndex] = $fDamp
	$g_iScaleLiveCount += 1
EndFunc   ;==>Particle_SetScale

; Transforme une particule deja creee en CERCLE de rayon $fRadius (brique "circles" et
; contours de "lines", cf. le pave "CERCLES"). Les dimensions de boite passees a
; Particle_Spawn() sont alors ignorees par le rendu.
;
;  $iMode      : $PCIRCLE_FILL   un disque plein   (beginFill + drawCircle)
;                $PCIRCLE_STROKE un anneau         (lineStyle + drawCircle)
;                $PCIRCLE_RING_GRADIENT  l'ellipse en degrade radial de nova
;                $PCIRCLE_DISC_GRADIENT  le disque en degrade radial de plasmaLightning
;  $fPenWidth  : le premier argument du lineStyle, pour un anneau seulement.
;
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu.
Func Particle_SetCircle($iIndex, $fRadius, $iMode = $PCIRCLE_FILL, $fPenWidth = 1)
	If $iIndex < 0 Then Return                     ; pool plein : Particle_Spawn a rendu -1
	; Meme garde que Particle_SetScale : un mode nul ferait fuir le compteur.
	If $iMode <= $PCIRCLE_NONE Then Return
	$g_aPCircleMode[$iIndex] = $iMode
	$g_aPCircleR[$iIndex] = $fRadius
	; Disque SEUL par defaut. C'est ici, et nulle part ailleurs, que le compte de satellites
	; d'un slot recycle est annule : Particle_SetCircle est le seul chemin vers la forme
	; cercle, donc le seul endroit ou la grappe d'un occupant precedent pourrait
	; ressusciter (cf. le pave "CERCLES").
	$g_aPCircleSat[$iIndex] = 0
	; Le stylo partage son champ avec celui des polylignes : une particule est l'une ou
	; l'autre, jamais les deux (cf. le pave "CERCLES").
	If $iMode = $PCIRCLE_STROKE Then $g_aPPolyWidth[$iIndex] = $fPenWidth
	$g_iCircleLiveCount += 1
EndFunc   ;==>Particle_SetCircle

; Pose le satellite $iSat d'une GRAPPE de disques (forme 2 de la brique "circles").
;
;  $fLocalX / $fLocalY : le centre du satellite, en coordonnees LOCALES - le
;                    drawCircle(rnd(2,3,true), rnd(2,3,true), ...) du source. Elles sont
;                    tournees par le meme cos/sin que les sommets d'une polyligne.
;  $fRadius        : son rayon, AVANT echelle.
;  $fAlphaFactor   : le rapport entre l'alpha de remplissage de CE disque et celui de la
;                    particule. Vaut 1 chez smokeBomb et smoke, 0.8 chez groundSmoke, dont
;                    les satellites sont plus pales que le disque central.
;
; A appeler apres Particle_SetCircle(), qui pose le disque central et remet le compte a
; zero. Les satellites au-dela de $CFG_CIRCLE_SAT_MAX sont ignores, comme les sommets d'une
; polyligne trop longue : jamais de debordement sur la particule voisine.
Func Particle_SetCircleSat($iIndex, $iSat, $fLocalX, $fLocalY, $fRadius, $fAlphaFactor = 1)
	If $iIndex < 0 Or $iSat < 0 Or $iSat >= $CFG_CIRCLE_SAT_MAX Then Return
	Local $iAt = $iIndex * $CFG_POLY_STRIDE + $iSat * $CFG_CIRCLE_SAT_FIELDS
	$g_afPolyLocal[$iAt] = $fLocalX
	$g_afPolyLocal[$iAt + 1] = $fLocalY
	$g_afPolyLocal[$iAt + 2] = $fRadius
	$g_afPolyLocal[$iAt + 3] = $fAlphaFactor
	; Le compte suit le plus grand index pose : l'emetteur remplit de 0 a N-1, dans l'ordre
	; du source.
	If $iSat + 1 > $g_aPCircleSat[$iIndex] Then $g_aPCircleSat[$iIndex] = $iSat + 1
EndFunc   ;==>Particle_SetCircleSat

; Attache a une particule deja creee la FRAME D'ATLAS dont le bitmap occupe le slot
; $iSpriteId de Sprite.au3 (l'equivalent de p.addChild(sprite) cote Flash). Les dimensions
; de boite passees a Particle_Spawn() sont alors ignorees par le rendu.
;
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu et un slot obtenu de
; Sprite_GetFrame() ou Sprite_GetRandomFrame(). Un slot nul (planche absente, groupe vide)
; laisse la particule sans sprite : elle est simplement invisible, jamais un handle mort.
Func Particle_SetSprite($iIndex, $iSpriteId)
	If $iIndex < 0 Or $iSpriteId <= 0 Then Return   ; pool plein, ou rien a attacher
	$g_aPSpriteId[$iIndex] = $iSpriteId
	$g_iSpriteLiveCount += 1
EndFunc   ;==>Particle_SetSprite

; Donne un SOL a une particule deja creee (brique "ground", cf. le pave "COLLISION SOL").
;
;  $fGroundY   : le plan de collision, en pixels logiques.
;  $fBounce    : le coefficient de restitution. Obligatoire : le constructeur Haxe le pose
;                a 0.85 et reset() ne le remet pas, un defaut implicite serait donc un
;                piege.
;  $iMode      : la recette d'onBounce, $PBOUNCE_NONE par defaut.
;  $fBounceGroundY : le sol que la recette reaffecte (p.groundY = y chez sand). Ignore par
;                $PBOUNCE_NONE.
;
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu.
Func Particle_SetGround($iIndex, $fGroundY, $fBounce, $iMode = $PBOUNCE_NONE, _
		$fBounceGroundY = 0)
	If $iIndex < 0 Then Return                     ; pool plein : Particle_Spawn a rendu -1
	$g_aPGroundY[$iIndex] = $fGroundY
	$g_aPBounce[$iIndex] = $fBounce
	$g_aPBounceMode[$iIndex] = $iMode
	$g_aPBounceGroundY[$iIndex] = $fBounceGroundY
	; Le compteur de $PBOUNCE_DUSTCEIL, remis a zero pour toute particule a sol : le slot a
	; pu porter un grain deja retombe deux fois, qui sauterait alors directement au second
	; palier de la recette.
	$g_aPBounceCount[$iIndex] = 0
	$g_iGroundLiveCount += 1
EndFunc   ;==>Particle_SetGround

; Donne une RECETTE DE MISE A JOUR a une particule deja creee (cf. le pave "MISE A JOUR
; TYPEE"). C'est le p.onUpdate du modele, reduit a un discriminant et a deux amplitudes.
;
;  $iMode  : $PUPD_JITTER, la recette de hello, ou $PUPD_FLOAT, celle de floatingObject.
;  $fAmpX / $fAmpY : les deux amplitudes. $PUPD_JITTER en tire Utils_Rnd(0, amp, True) par
;            frame et par axe, puis multiplie par le facteur d'amortissement tire de time().
;            $PUPD_FLOAT n'oscille qu'en Y : $fAmpX y porte la FREQUENCE de l'horloge
;            globale et $fAmpY l'amplitude du sinus.
;
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu.
Func Particle_SetUpdate($iIndex, $iMode, $fAmpX, $fAmpY)
	If $iIndex < 0 Then Return                     ; pool plein : Particle_Spawn a rendu -1
	$g_aPUpdMode[$iIndex] = $iMode
	$g_aPUpdAX[$iIndex] = $fAmpX
	$g_aPUpdAY[$iIndex] = $fAmpY
	$g_iUpdLiveCount += 1
EndFunc   ;==>Particle_SetUpdate

; Donne un HALO a une particule deja creee : le p.filters = [ GlowFilter(colore) ] de
; Fx.hx (cf. le pave "HALO PAR PARTICULE"). A appeler uniquement quand le SOURCE ecrit ce
; filtre - un GlowFilter noir ou un BlurFilter n'en posent pas.
;
; A appeler juste apres Particle_Spawn(), avec l'index qu'il a rendu.
Func Particle_SetGlow($iIndex)
	If $iIndex < 0 Then Return                     ; pool plein : Particle_Spawn a rendu -1
	$g_aPGlow[$iIndex] = True
	$g_iGlowLiveCount += 1
EndFunc   ;==>Particle_SetGlow

; Vide le pool (touche num -).
Func Particle_Clear()
	For $i = 0 To $g_iParticleCount - 1
		$g_aPAlive[$i] = False
	Next
	$g_iParticleCount = 0
	$g_iPolyLiveCount = 0
	$g_iTextLiveCount = 0
	$g_iScaleLiveCount = 0
	$g_iCircleLiveCount = 0
	$g_iSpriteLiveCount = 0
	$g_iGroundLiveCount = 0
	$g_iUpdLiveCount = 0
	$g_iGlowLiveCount = 0
	$g_iScreenLiveCount = 0
EndFunc   ;==>Particle_Clear

; La chaine de flou entiere du moteur est derriere ce test : effacement de la couche
; d'emission, trace des formes elargies, pyramide et remontee (cf. Engine_Frame).
Func Particle_AnyGlow()
	Return $g_iGlowLiveCount > 0
EndFunc   ;==>Particle_AnyGlow

; Reteinte TOUTES les particules vivantes (touche num +). L'index de palette est stocke
; par particule, pas globalement : un changement de couleur doit donc repeindre le
; pool, sinon les effets deja en vol garderaient l'ancienne teinte jusqu'a leur mort.
; L'appelant doit forcer une simulation derriere (le batch de rendu porte des ARGB
; deja resolus, cf. $g_bSimDirty dans ParticleEngine.au3).
;
; $iColor est un index de COULEUR (0..$CFG_PALETTE_COUNT-1), pas un slot : la
; variante de chaque particule est conservee. Ecraser le slot entier repeindrait
; les etincelles et les rayons de lumiere avec le coeur blanc de la variante
; standard (cf. le pave "VARIANTES" dans Utils.au3).
Func Particle_SetAllColor($iColor)
	For $i = 0 To $g_iParticleCount - 1
		$g_aPColor[$i] = Palette_Slot(Palette_Variant($g_aPColor[$i]), $iColor)
	Next
EndFunc   ;==>Particle_SetAllColor

Func Particle_GetCount()
	Return $g_iParticleCount
EndFunc   ;==>Particle_GetCount

; Plafond de particules (cf. le pave "PLAFOND") ; 0 le retire.
Func Particle_SetLimit($iLimit)
	$g_iParticleLimit = ($iLimit > 0) ? Int($iLimit) : 0
EndFunc   ;==>Particle_SetLimit

; Decale les particules vivantes (position et plans de sol) de ($fDx, $fDy) unites de
; couche. L'hote s'en sert quand la camera bouge : les coordonnees de couche sont
; relatives a la camera, les particules restent ainsi fixes dans le monde
; (issue #1179). Celles du HUD sont ancrees a l'ecran et ne bougent pas (issue #1303).
Func Particle_ShiftAll($fDx, $fDy)
	For $i = 0 To $g_iParticleCount - 1
		If $g_aPScreen[$i] Then ContinueLoop
		$g_aPX[$i] += $fDx
		$g_aPY[$i] += $fDy
		If $g_aPGroundY[$i] <> $PART_NO_GROUND Then $g_aPGroundY[$i] += $fDy
		If $g_aPBounceGroundY[$i] <> $PART_NO_GROUND Then $g_aPBounceGroundY[$i] += $fDy
	Next
EndFunc   ;==>Particle_ShiftAll

; Pose le mode d'emission : tant qu'il est vrai, toute particule creee est ancree a
; l'ecran. L'appelant encadre son emetteur et le referme lui-meme.
Func Particle_SetSpawnScreenAnchored($bAnchored)
	$g_bParticleSpawnScreen = ($bAnchored = True)
EndFunc   ;==>Particle_SetSpawnScreenAnchored

Func Particle_AnyScreenAnchored()
	Return $g_iScreenLiveCount > 0
EndFunc   ;==>Particle_AnyScreenAnchored

; Rectangle englobant des particules ancrees vivantes, en unites de couche, marge de
; trace comprise. Retourne False quand il n'y en a aucune. Chemin froid : une passe
; par pas de simulation, et seulement tant qu'une particule ancree vit.
Func Particle_GetScreenAnchoredBounds(ByRef $fLeft, ByRef $fTop, ByRef $fRight, ByRef $fBottom)
	If $g_iScreenLiveCount <= 0 Then Return False

	Local $bAny = False, $fX, $fY
	For $i = 0 To $g_iParticleCount - 1
		If Not $g_aPScreen[$i] Then ContinueLoop
		$fX = $g_aPX[$i]
		$fY = $g_aPY[$i]
		If Not $bAny Then
			$fLeft = $fX
			$fRight = $fX
			$fTop = $fY
			$fBottom = $fY
			$bAny = True
			ContinueLoop
		EndIf
		If $fX < $fLeft Then $fLeft = $fX
		If $fX > $fRight Then $fRight = $fX
		If $fY < $fTop Then $fTop = $fY
		If $fY > $fBottom Then $fBottom = $fY
	Next
	If Not $bAny Then Return False

	$fLeft -= $PART_SCREEN_BOUNDS_PAD
	$fTop -= $PART_SCREEN_BOUNDS_PAD
	$fRight += $PART_SCREEN_BOUNDS_PAD
	$fBottom += $PART_SCREEN_BOUNDS_PAD
	Return True
EndFunc   ;==>Particle_GetScreenAnchoredBounds

Func Particle_IsFull()
	Return $g_iParticleCount >= $CFG_MAX_PARTICLES
EndFunc   ;==>Particle_IsFull

; =====================================================================================
;  MISE A JOUR + EMISSION
;
;  Une SEULE passe fait tout : delai, integration, friction, gravite, fondu, mort,
;  compactage et ecriture du rectangle dans le batch de rendu. Chaque champ n'est
;  lu qu'une fois.
;
;  $fStep est exprime en frames Flash (1.0 = une frame de la timeline d'origine).
;  Il vaut donc dt_ms * $CFG_SIM_FPS / 1000 : la simulation reproduit exactement le
;  comportement image par image du SWF tout en restant fluide a 200 fps.
;
;  Modele de mt.deepnight.Particle reproduit, dans SON ordre exact
;  (datas/libs-haxe2/mt/deepnight/Particle.hx, update() lignes 222-275) :
;      delay -= step                        <- INCONDITIONNEL, avant le test
;      if( delay>0 ) return                    (la particule reste invisible)
;      dx += gx*step ; dy += gy*step        <- 1. gravite
;      dx *= frictX^step ; dy *= frictY^step   2. friction
;      x  += dx*step  ; y  += dy*step          3. mouvement
;      rotation += dr*step
;      if( life>0 ) { life -= step ; alpha += da*step }
;      else         { alpha -= fadeOut*step ; si alpha<=0 -> destruction }
;
;  L'ordre gravite -> friction -> mouvement n'est pas interchangeable : la gravite
;  doit etre amortie dans la frame ou elle est ajoutee, et le deplacement doit
;  utiliser la vitesse DE CETTE FRAME. Deplacer d'abord avec la vitesse de la frame
;  precedente fait parcourir 1/friction fois trop de distance, soit +25 % a
;  friction 0.80 et +8.7 % a 0.92, et releve d'autant la vitesse terminale.
;
;  Application de la friction sur un pas fractionnaire :
;      dx *= friction^step   avec  friction^step = Exp(step * Log(friction))
;  Exp/Log est cher, mais toutes les particules d'un meme effet partagent la meme
;  friction : un memo a une entree suffit a ne le calculer qu'une fois par frame.
;
;  CINQ FORMES, CINQ LISTES DE TRACE. Cette meme passe remplit soit la liste de
;  quadrilateres (les boites, cf. Renderer.au3), soit celle des polylignes, soit celle des
;  textes, soit celle des cercles, soit celle des sprites. Aucun de ces branchements ne
;  coute quoi que ce soit tant que la forme correspondante n'est pas vivante : les tests
;  portent sur des booleens hoistes ($bAnyPoly, $bAnyText, $bAnyCircle, $bAnySprite), pas
;  sur des acces tableau par particule.
;
;  LA COLLISION SOL suit le meme regime ($bAnyGround) : un test et deux ecritures dans la
;  boucle, mais uniquement tant qu'une particule a sol est vivante.
;
;  L'ECHELLE ANIMEE suit exactement le meme regime, avec son propre booleen hoiste
;  ($bAnyScale) : elle ajoute deux additions a la mise a jour et deux multiplications a
;  l'emission, mais UNIQUEMENT tant qu'une particule mise a l'echelle est vivante.
; =====================================================================================
Func Particle_UpdateAndEmit($fStep, $bEmit)
	Local $iCount = $g_iParticleCount
	If $iCount = 0 Then Return

	Local $j = 0                                   ; curseur d'ecriture (compactage)
	Local $fMemoFrict = -1                         ; memo friction -> friction^step
	Local $fMemoPow = 1
	; Meme memo, meme raison, pour l'amortissement d'echelle de $PSCALE_DAMPED : toutes les
	; particules d'un meme effet partagent la valeur, un Exp/Log par passe suffit.
	Local $fMemoDamp = -1
	Local $fMemoDampPow = 1
	Local $fFadeStep = $CFG_FADE_OUT_SPEED * $fStep
	; Plafond (cf. le pave "PLAFOND") : les particules d'index inferieur s'effacent. -1 quand
	; il n'y en a pas, aucun index ne passe alors le test.
	Local $iLimitBelow = -1
	If $g_iParticleLimit > 0 Then $iLimitBelow = $iCount - $g_iParticleLimit

	; Polylignes : tant qu'il n'y en a aucune, la passe n'en lit meme pas le compte. Ce
	; drapeau est fige pour TOUTE la passe, meme si la derniere polyligne meurt en cours
	; de route - cf. l'invariant du compactage plus bas, qui repose la-dessus.
	Local $bAnyPoly = ($g_iPolyLiveCount > 0)
	; Textes : meme regime et meme invariant.
	Local $bAnyText = ($g_iTextLiveCount > 0)
	; Echelles animees : meme regime et meme invariant.
	Local $bAnyScale = ($g_iScaleLiveCount > 0)
	; Cercles (pleins ou en contour) : meme regime et meme invariant.
	Local $bAnyCircle = ($g_iCircleLiveCount > 0)
	; Sprites d'atlas : meme regime et meme invariant.
	Local $bAnySprite = ($g_iSpriteLiveCount > 0)
	; Collision sol : meme regime, invariant TRIVIAL - Particle_Spawn ecrit la sentinelle
	; pour toute particule, le compactage n'a donc rien a garantir de plus.
	Local $bAnyGround = ($g_iGroundLiveCount > 0)
	; Recettes de mise a jour : meme regime et meme invariant que les formes.
	Local $bAnyUpd = ($g_iUpdLiveCount > 0)
	; Halos : meme regime et meme invariant. Quand il est faux, l'emission n'ecrit que la
	; sentinelle 0 dans les listes de glow (cf. le pave "HALO PAR PARTICULE").
	Local $bAnyGlow = ($g_iGlowLiveCount > 0)
	; Ancrage a l'ecran : meme regime et meme invariant.
	Local $bAnyScreen = ($g_iScreenLiveCount > 0)

	; L'horloge globale avance d'un pas, une fois par passe - le `time += 1` de Manager.hx.
	; Seule $PUPD_FLOAT la lit, mais elle avance toujours : c'est un temps, pas un compteur
	; d'effet, et une addition par frame ne se met pas derriere un drapeau.
	$g_fParticleTime += $fStep

	Local $iCullMinX = -$PART_CULL_MARGIN
	Local $iCullMinY = -$PART_CULL_MARGIN
	Local $iCullMaxX = $CFG_LOGICAL_WIDTH + $PART_CULL_MARGIN
	Local $iCullMaxY = $CFG_LOGICAL_HEIGHT + $PART_CULL_MARGIN

	; Toutes les variables de travail sont declarees ICI, hors de la boucle.
	; Une instruction Local dans un corps de boucle re-cree l'entree de portee a
	; chaque tour : mesure sur ce moteur, ~20 declarations par particule coutaient
	; a elles seules 24 us/particule (5.6 ms pour 230 particules). Hoistees, la
	; meme boucle tombe a quelques microsecondes par particule.
	Local $fDelay, $fLife, $fAlpha, $fFX, $fFY, $fPowX, $fPowY
	Local $fDX, $fDY, $fX, $fY, $fRotSpeed, $fRot, $fCos, $fSin
	Local $iColor, $fAlphaMax, $iA, $iAG, $iSlot, $iBase
	Local $fHW, $fHH, $fXc, $fXs, $fYc, $fYs
	Local $iPolyVerts, $iPolySlot, $iPolyBase, $iPolyOut, $iPolyVert, $fLx, $fLy
	Local $iTextId, $iTextSlot
	Local $iScaleMode, $fScaleX, $fScaleY, $fPolyA, $fPolyB, $fPolyC, $fPolyD
	Local $fGroundY, $iCircleMode, $iCircleSlot, $fRx, $fRy
	Local $iSpriteId, $iSpriteSlot, $iSpriteVar, $iSpriteGlow, $fSpriteRot
	Local $fDamp, $fIncX, $fIncY, $iBounces, $iUpdMode, $fUpdT
	Local $iSat, $iSatBase, $iSatIdx, $fSatLx, $fSatLy, $fSatR, $fSatAf, $iSatA
	Local $iCoreArgb, $iGlowArgb, $iDarkArgb

	For $i = 0 To $iCount - 1

		; ---- delai : la particule existe mais n'est ni simulee ni dessinee ---------
		; Le delai est decremente AVANT le test, comme dans Particle.hx:222. Une
		; particule a delay=1 avec step=1 est donc simulee des CETTE frame, pas la
		; suivante : tester avant de decrementer ajoutait une frame de latence a
		; chaque particule retardee, et tous les effets en delay=i*n s'en trouvaient
		; etales d'une frame de trop.
		$fDelay = $g_aPDelay[$i]
		If $fDelay > 0 Then
			$fDelay -= $fStep
			If $fDelay > 0 Then
				$g_aPDelay[$j] = $fDelay
				If $j <> $i Then Particle_MoveSlot($i, $j, $bAnyPoly, $bAnyText, $bAnyScale, _
						$bAnyCircle, $bAnySprite, $bAnyGround, $bAnyUpd, $bAnyGlow, $bAnyScreen)
				$j += 1
				ContinueLoop
			EndIf
			; Le delai vient d'expirer : on l'annule et la particule est simulee des
			; cette frame. Sans cette remise a zero, le slot resterait a une valeur
			; positive et la particule serait redecrementee indefiniment.
			$g_aPDelay[$i] = 0
		EndIf

		; ---- vie et alpha ----------------------------------------------------------
		$fLife = $g_aPLife[$i]
		$fAlpha = $g_aPAlpha[$i]
		If $fLife > 0 Then
			$fLife -= $fStep
			$fAlpha += $g_aPDA[$i] * $fStep
			If $fAlpha > 1 Then $fAlpha = 1
			; Au-dela du plafond : effacee, mais detruite seulement en fin de vie.
			If $i < $iLimitBelow Then $fAlpha -= $fFadeStep
		Else
			; life epuisee : disparition progressive, puis destruction.
			$fAlpha -= $fFadeStep
			If $fAlpha <= 0 Then
				$g_aPAlive[$i] = False
				; Le compte de polylignes vivantes est tenu par INCREMENT au spawn et
				; DECREMENT ici, jamais par un recomptage : recompter aurait demande de
				; lire $g_aPPolyCount pour chacune des centaines de particules de chaque
				; frame, alors que les morts se comptent sur les doigts. Le test externe
				; evite meme cette lecture tant qu'aucune polyligne n'existe.
				If $bAnyPoly Then
					If $g_aPPolyCount[$i] > 0 Then $g_iPolyLiveCount -= 1
				EndIf
				If $bAnyText Then
					If $g_aPTextId[$i] > 0 Then $g_iTextLiveCount -= 1
				EndIf
				If $bAnyScale Then
					If $g_aPScaleMode[$i] > $PSCALE_NONE Then $g_iScaleLiveCount -= 1
				EndIf
				If $bAnyCircle Then
					If $g_aPCircleMode[$i] > $PCIRCLE_NONE Then $g_iCircleLiveCount -= 1
				EndIf
				If $bAnySprite Then
					If $g_aPSpriteId[$i] > 0 Then $g_iSpriteLiveCount -= 1
				EndIf
				If $bAnyGround Then
					If $g_aPGroundY[$i] <> $PART_NO_GROUND Then $g_iGroundLiveCount -= 1
				EndIf
				If $bAnyUpd Then
					If $g_aPUpdMode[$i] > $PUPD_NONE Then $g_iUpdLiveCount -= 1
				EndIf
				If $bAnyGlow Then
					If $g_aPGlow[$i] Then $g_iGlowLiveCount -= 1
				EndIf
				If $bAnyScreen Then
					If $g_aPScreen[$i] Then $g_iScreenLiveCount -= 1
				EndIf
				ContinueLoop                      ; le trou sera comble par le suivant
			EndIf
		EndIf

		; ---- friction (memoisee sur une entree) ------------------------------------
		$fFX = $g_aPFrictX[$i]
		$fFY = $g_aPFrictY[$i]
		If $fFX <> $fMemoFrict Then
			$fMemoFrict = $fFX
			If $fFX <= 0 Then
				$fMemoPow = 0
			ElseIf $fFX = 1 Then
				$fMemoPow = 1
			Else
				$fMemoPow = Exp($fStep * Log($fFX))
			EndIf
		EndIf
		$fPowX = $fMemoPow
		$fPowY = $fPowX
		If $fFY <> $fFX Then
			If $fFY <= 0 Then
				$fPowY = 0
			ElseIf $fFY = 1 Then
				$fPowY = 1
			Else
				$fPowY = Exp($fStep * Log($fFY))
			EndIf
		EndIf

		; ---- integration -----------------------------------------------------------
		; Ordre de Particle.hx:233-242 : gravite, PUIS friction, PUIS mouvement.
		; La gravite est donc amortie dans la frame ou elle est ajoutee, et le
		; deplacement utilise la vitesse deja mise a jour. Voir l'en-tete pour le
		; cout d'une inversion. Meme nombre d'operations que la version fausse.
		$fDX = ($g_aPDX[$i] + $g_aPGX[$i] * $fStep) * $fPowX   ; dx += gx ; dx *= friction
		$fDY = ($g_aPDY[$i] + $g_aPGY[$i] * $fStep) * $fPowY
		$fX = $g_aPX[$i] + $fDX * $fStep           ; x += dx  (vitesse de CETTE frame)
		$fY = $g_aPY[$i] + $fDY * $fStep

		; ---- collision sol -----------------------------------------------------------
		; Position exacte de Particle.hx : APRES le mouvement, AVANT la rotation. Tout ce
		; chemin est derriere UN SEUL test booleen, et la branche de rebond elle-meme est
		; derriere le test de sol - le discriminant de recette n'est donc lu que la frame
		; ou un rebond a vraiment lieu.
		;
		; La recette ecrit dans le slot SOURCE ($i) et non le slot compacte ($j) : les deux
		; champs qu'elle change (le sol et la gravite) sont des champs "constants", que le
		; bloc de compactage plus bas recopie de $i vers $j. Ecrire en $i les fait donc
		; suivre la particule sans ajouter une seule ecriture au chemin commun, et le cas
		; $j = $i est deja le bon slot.
		If $bAnyGround Then
			$fGroundY = $g_aPGroundY[$i]
			If $fDY > 0 And $fY >= $fGroundY Then
				$fDY = -$fDY * $g_aPBounce[$i]
				$fY = $fGroundY - 1                ; un pixel AU-DESSUS du plan
				Switch $g_aPBounceMode[$i]
					Case $PBOUNCE_SAND
						; onBounce de Fx.sand, applique APRES le rebond nu qu'il ecrase :
						;   dx = rnd(0.1,0.3,true) ; dy = rnd(0.1,0.3) ; groundY = y ; gy = 0
						$fDX = Utils_Rnd($CFG_SAND_BOUNCE_DX_MIN, $CFG_SAND_BOUNCE_DX_MAX, True)
						$fDY = Random($CFG_SAND_BOUNCE_DY_MIN, $CFG_SAND_BOUNCE_DY_MAX)
						$g_aPGroundY[$i] = $g_aPBounceGroundY[$i]
						$g_aPGY[$i] = 0
					Case $PBOUNCE_RAINDOTS
						; onBounce de Fx.rainDots :
						;   life = 0 ; dy = gy = 0 ; dx = rnd(0.1,0.6,true)
						; La goutte s'ecrase : elle part en fondu sur place et GLISSE. dy
						; retombant a zero, le test de sol ne repasse plus - c'est l'inverse
						; exact de la recette de sand, qui se redeclenche a chaque frame.
						$fLife = 0
						$fDY = 0
						$fDX = Utils_Rnd($CFG_RAINDOTS_SLIDE_MIN, $CFG_RAINDOTS_SLIDE_MAX, True)
						$g_aPGY[$i] = 0
					Case $PBOUNCE_KILL
						; onBounce de Fx.dotsExplosion : p.destroy(). Alpha ET vie a zero -
						; la particule ne sera emise dans aucune liste cette frame et le
						; chemin de mort ordinaire la retirera a la passe suivante.
						$fLife = 0
						$fAlpha = 0
					Case $PBOUNCE_PAPERS
						; onBounce de Fx.papers :
						;   r *= 0.5 ; frictX = 0.8 ; gy = 0 ; life = 0
						; La feuille se POSE : elle perd la moitie de son tournoiement, sa
						; derive laterale est freinee, sa gravite est annulee et elle part
						; en fondu sur place. Comme chez rainDots, dy retombe (bounce = 0)
						; et le test de sol ne repasse plus.
						;
						; PREMIERE RECETTE A TOUCHER LA ROTATION ET LA FRICTION. La rotation
						; est ecrite dans le slot SOURCE : le bloc de rotation, quelques
						; lignes plus bas, relit $g_aPRotSpeed[$i] et propage la nouvelle
						; valeur. La friction, elle, a DEJA ete lue pour cette frame ($fFX) :
						; il faut donc ecrire les deux, sans quoi le compactage reecrirait
						; l'ancienne valeur par-dessus.
						$g_aPRotSpeed[$i] *= $CFG_PAPERS_BOUNCE_SPIN
						$fFX = $CFG_PAPERS_BOUNCE_FRICTX
						$g_aPFrictX[$i] = $fFX
						$g_aPGY[$i] = 0
						$fLife = 0
					Case $PBOUNCE_ITEMRAIN
						; onBounce de Fx.itemRain :
						;   if( dx==0 ) dx = rnd(0.5,2,true) ; dr *= -1.3
						; L'inverse exact de la recette precedente : elle AMPLIFIE. Le test
						; dx==0 n'est vrai qu'au PREMIER rebond (frictX = 0.95 ne ramene
						; jamais une derive exactement a zero), l'objet part donc de biais
						; des qu'il touche ; et le tournoiement s'inverse en gagnant 30 % a
						; chaque contact. bounce, lui, est un VRAI coefficient ici : le
						; rebond nu au-dessus n'est pas ecrase, c'est le seul cas du portage.
						If $fDX = 0 Then _
								$fDX = Utils_Rnd($CFG_ITEMRAIN_KICK_MIN, $CFG_ITEMRAIN_KICK_MAX, True)
						$g_aPRotSpeed[$i] *= $CFG_ITEMRAIN_SPIN_GAIN
					Case $PBOUNCE_DUSTCEIL
						; onBounce de Fx.dustCeil, LA SEULE RECETTE QUI COMPTE :
						;   n++
						;   if( n==1 )  { dx = rnd(0.3,0.5,true) ; alpha *= 0.6 }
						;   if( n>=2 )  { gy = dy = 0 ; bounce = 0 ; life = rnd(10,20) }
						;
						; Le grain touche le sol une premiere fois, part de biais et palit ;
						; a la deuxieme, il se couche : plus de gravite, plus de rebond, et
						; une vie courte qui remplace celle qui lui restait. Les deux paliers
						; sont exclusifs dans le temps, pas dans le code - le source ecrit
						; deux `if` et non un `else`, et n ne peut valoir 1 qu'une fois.
						;
						; Le compteur est ecrit dans le slot SOURCE, comme le sol de sand :
						; le bloc de compactage plus bas le recopie de $i vers $j.
						$iBounces = $g_aPBounceCount[$i] + 1
						$g_aPBounceCount[$i] = $iBounces
						If $iBounces = 1 Then
							$fDX = Utils_Rnd($CFG_DUSTCEIL_KICK_MIN, $CFG_DUSTCEIL_KICK_MAX, True)
							$fAlpha *= $CFG_DUSTCEIL_BOUNCE_FADE
						EndIf
						If $iBounces >= 2 Then
							$fDY = 0
							$g_aPGY[$i] = 0
							$g_aPBounce[$i] = 0
							$fLife = Random($CFG_DUSTCEIL_LIFE2_MIN, $CFG_DUSTCEIL_LIFE2_MAX)
						EndIf
				EndSwitch
			EndIf
		EndIf

		; ---- rotation ---------------------------------------------------------------
		; On ne garde pas un angle mais son cosinus et son sinus : ce sont eux qui
		; servent a placer les 4 sommets de la boite tournee. Dans Fx.explosion, dr
		; vaut 0 : ils sont calcules une seule fois, au spawn.
		$fRotSpeed = $g_aPRotSpeed[$i]
		If $fRotSpeed = 0 Then
			$fCos = $g_aPCos[$i]
			$fSin = $g_aPSin[$i]
		Else
			$fRot = $g_aPRotation[$i] + $fRotSpeed * $fStep
			$g_aPRotation[$j] = $fRot
			$fCos = Cos($fRot)
			$fSin = Sin($fRot)
			$g_aPCos[$j] = $fCos
			$g_aPSin[$j] = $fSin
		EndIf

		; ---- echelle animee ---------------------------------------------------------
		; Placee ici, apres la rotation, comme dans Particle.hx - et donc APRES la mise a
		; jour de la vie et de l'alpha, ce qui est exactement la position de onUpdate()
		; dont le mode TIME est la transcription.
		;
		; Tout ce chemin est derriere UN SEUL test booleen. Les valeurs par defaut ne sont
		; posees QUE sous ce test : les branches d'emission ne lisent $fScaleX / $fScaleY
		; que sous le meme drapeau, il n'y a donc rien a initialiser pour les effets qui
		; n'ont pas d'echelle animee - pas meme deux affectations locales.
		If $bAnyScale Then
			$iScaleMode = $g_aPScaleMode[$i]
			If $iScaleMode = $PSCALE_NONE Then
				$fScaleX = 1
				$fScaleY = 1
			Else
				If $iScaleMode = $PSCALE_TIME Then
					; divineDoor : scaleX = 1 - p.time(), et time() COMPTE L'ALPHA
					;     time() = 1 - (rlife + alpha) / (maxLife + 1)
					; Ce n'est donc PAS 1 - life/maxLife. Les deux termes viennent d'etre
					; mis a jour au-dessus (cf. PORTAGE-FX §4, point 3).
					$fScaleX = ($fLife + $fAlpha) / ($g_aPMaxLife[$i] + 1)
					$fScaleY = $g_aPScaleY[$i] + $g_aPDScaleY[$i] * $fStep
				ElseIf $iScaleMode = $PSCALE_DAMPED Then
					; nova (ds *= 0.90) et hit (ds *= 0.95) : l'increment sert D'ABORD, puis
					; il est amorti - c'est la position de onUpdate(), a la toute fin de
					; Particle.update(). La premiere frame croit donc de l'increment NU.
					$fIncX = $g_aPDScaleX[$i]
					$fIncY = $g_aPDScaleY[$i]
					$fScaleX = $g_aPScaleX[$i] + $fIncX * $fStep
					$fScaleY = $g_aPScaleY[$i] + $fIncY * $fStep

					$fDamp = $g_aPScaleDamp[$i]
					If $fDamp <> $fMemoDamp Then
						$fMemoDamp = $fDamp
						If $fDamp <= 0 Then
							$fMemoDampPow = 0
						ElseIf $fDamp = 1 Then
							$fMemoDampPow = 1
						Else
							$fMemoDampPow = Exp($fStep * Log($fDamp))
						EndIf
					EndIf
					; Ecrit directement dans le slot COMPACTE : le bloc de compactage plus
					; bas saute ces deux champs pour ce mode, sans quoi il reecrirait
					; l'increment d'avant amortissement par-dessus.
					$g_aPDScaleX[$j] = $fIncX * $fMemoDampPow
					$g_aPDScaleY[$j] = $fIncY * $fMemoDampPow
				Else
					$fScaleX = $g_aPScaleX[$i] + $g_aPDScaleX[$i] * $fStep
					$fScaleY = $g_aPScaleY[$i] + $g_aPDScaleY[$i] * $fStep
				EndIf
				; Aucun clamp : l'echelle peut passer sous zero, c'est la vie qui coupe.
				$g_aPScaleX[$j] = $fScaleX
				$g_aPScaleY[$j] = $fScaleY
			EndIf
		EndIf

		; ---- ecriture compactee des champs mutables ---------------------------------
		$g_aPX[$j] = $fX
		$g_aPY[$j] = $fY
		$g_aPDX[$j] = $fDX
		$g_aPDY[$j] = $fDY
		$g_aPLife[$j] = $fLife
		$g_aPAlpha[$j] = $fAlpha

		$iColor = $g_aPColor[$i]
		$fAlphaMax = $g_aPAlphaMax[$i]
		If $j <> $i Then
			; Champs constants : recopies uniquement quand la particule se deplace
			; reellement dans le tableau (donc seulement apres une mort).
			$g_aPGX[$j] = $g_aPGX[$i]
			$g_aPGY[$j] = $g_aPGY[$i]
			$g_aPFrictX[$j] = $fFX
			$g_aPFrictY[$j] = $fFY
			$g_aPRotSpeed[$j] = $fRotSpeed
			$g_aPBoxW[$j] = $g_aPBoxW[$i]
			$g_aPBoxH[$j] = $g_aPBoxH[$i]
			$g_aPCos[$j] = $fCos
			$g_aPSin[$j] = $fSin
			$g_aPRotation[$j] = $g_aPRotation[$i]
			$g_aPMaxLife[$j] = $g_aPMaxLife[$i]
			$g_aPDA[$j] = $g_aPDA[$i]
			$g_aPAlphaMax[$j] = $fAlphaMax
			$g_aPDelay[$j] = 0
			$g_aPColor[$j] = $iColor
			$g_aPAlive[$j] = True
			; La forme suit le slot, mais UNIQUEMENT quand des polylignes sont vivantes.
			; Le compte est alors recopie meme NUL, car le slot de destination a pu
			; appartenir a une polyligne et il ressusciterait ses sommets.
			;
			; Le sauter sinon n'est pas une approximation, c'est un INVARIANT : le seul
			; producteur de compte non nul est Particle_SetPolyline(), Particle_Spawn()
			; remet a zero le slot qu'il occupe, et une passe a $bAnyPoly = True recopie
			; le compte a CHAQUE deplacement - c'est aussi pourquoi ce drapeau est fige
			; pour toute la passe et ne retombe pas des la mort de la derniere polyligne.
			; A la fin d'une telle passe, tout slot de [0, count) porte donc un compte
			; exact ; si le total est retombe a zero, ils valent TOUS zero, et compacter
			; des zeros les y laisse. L'ecriture ne servirait alors qu'a reecrire zero sur
			; zero, pour 0,35 us par particule deplacee.
			If $bAnyPoly Then
				$iPolyVerts = $g_aPPolyCount[$i]
				$g_aPPolyCount[$j] = $iPolyVerts
				If $iPolyVerts > 0 Then Particle_MovePolyline($i, $j)
			EndIf
			; Le slot de texte suit exactement le meme invariant, y compris la recopie
			; d'un zero : le slot de destination a pu porter un texte et il le
			; ressusciterait.
			If $bAnyText Then $g_aPTextId[$j] = $g_aPTextId[$i]
			; L'echelle suit le meme invariant que les deux autres formes. Seuls le mode
			; et les deux increments sont recopies : scaleX / scaleY viennent d'etre
			; ecrits en $j par le bloc d'echelle ci-dessus.
			If $bAnyScale Then
				$g_aPScaleMode[$j] = $iScaleMode
				If $iScaleMode = $PSCALE_DAMPED Then
					; Les deux increments viennent d'etre ecrits en $j par le bloc d'echelle,
					; DEJA amortis : les recopier de $i les ferait revenir en arriere d'une
					; frame. Seul le facteur d'amortissement reste a suivre.
					$g_aPScaleDamp[$j] = $g_aPScaleDamp[$i]
				ElseIf $iScaleMode > $PSCALE_NONE Then
					$g_aPDScaleX[$j] = $g_aPDScaleX[$i]
					$g_aPDScaleY[$j] = $g_aPDScaleY[$i]
				EndIf
			EndIf
			; Le cercle suit le meme invariant que les trois autres formes, y compris la
			; recopie d'un mode nul : le slot de destination a pu porter un cercle et il le
			; ressusciterait.
			If $bAnyCircle Then
				$iCircleMode = $g_aPCircleMode[$i]
				$g_aPCircleMode[$j] = $iCircleMode
				If $iCircleMode > $PCIRCLE_NONE Then
					$g_aPCircleR[$j] = $g_aPCircleR[$i]
					; La largeur du stylo est partagee avec les polylignes : elle n'est
					; recopiee ici que pour un anneau, et par le chemin polyligne sinon.
					If $iCircleMode = $PCIRCLE_STROKE Then $g_aPPolyWidth[$j] = $g_aPPolyWidth[$i]
					; La grappe suit son disque central. Le compte est recopie meme NUL,
					; pour la meme raison que celui des sommets d'une polyligne : le slot de
					; destination a pu porter une grappe morte.
					Particle_MoveCircleSat($i, $j)
				EndIf
			EndIf
			; Le slot de sprite suit exactement le meme invariant que celui du texte.
			If $bAnySprite Then $g_aPSpriteId[$j] = $g_aPSpriteId[$i]
			; Le drapeau de halo suit exactement le meme invariant : recopie meme FAUX,
			; car le slot de destination a pu porter un halo qu'il ressusciterait.
			If $bAnyGlow Then $g_aPGlow[$j] = $g_aPGlow[$i]
			; L'ancrage a l'ecran, comme le halo : recopie meme FAUX.
			If $bAnyScreen Then $g_aPScreen[$j] = $g_aPScreen[$i]
			; Le sol, lui, est ecrit par Particle_Spawn pour TOUTE particule (la
			; sentinelle) : la recopie n'a donc aucun invariant a maintenir, elle ne fait
			; que suivre le deplacement. Le sol lui-meme a pu etre reaffecte par la recette
			; de rebond juste au-dessus, en $i - c'est bien cette valeur qui part en $j.
			If $bAnyGround Then
				$fGroundY = $g_aPGroundY[$i]
				$g_aPGroundY[$j] = $fGroundY
				If $fGroundY <> $PART_NO_GROUND Then
					$g_aPBounce[$j] = $g_aPBounce[$i]
					$g_aPBounceMode[$j] = $g_aPBounceMode[$i]
					$g_aPBounceGroundY[$j] = $g_aPBounceGroundY[$i]
					$g_aPBounceCount[$j] = $g_aPBounceCount[$i]
				EndIf
			EndIf
			; La recette de mise a jour suit le meme invariant que les formes, y compris la
			; recopie d'un mode NUL : le slot de destination a pu porter une recette morte
			; et il la ressusciterait.
			If $bAnyUpd Then
				$iUpdMode = $g_aPUpdMode[$i]
				$g_aPUpdMode[$j] = $iUpdMode
				If $iUpdMode > $PUPD_NONE Then
					$g_aPUpdAX[$j] = $g_aPUpdAX[$i]
					$g_aPUpdAY[$j] = $g_aPUpdAY[$i]
				EndIf
			EndIf
		EndIf
		$j += 1

		; ---- recette de mise a jour (le p.onUpdate du modele) -------------------------
		; Position exacte de Particle.hx : la TOUTE FIN de update(), apres la vie, l'alpha,
		; le mouvement et l'echelle. Tout ce chemin est derriere UN SEUL test booleen.
		;
		; ELLE EST APRES L'ECRITURE COMPACTEE, ET C'EST OBLIGATOIRE : le tremblement de
		; hello repart du point d'ANCRAGE a chaque frame (le setPos du source lit les
		; variables capturees, pas p.x). Le decalage ne doit donc PAS entrer dans la
		; position stockee - seules les coordonnees d'emission le portent, et le slot garde
		; son point d'ancrage pour la frame suivante. Cf. le pave "MISE A JOUR TYPEE".
		If $bAnyUpd Then
			Switch $g_aPUpdMode[$i]
				Case $PUPD_JITTER
					; t = 0.5 - time()*0.5, avec time() = 1 - (rlife + alpha)/(maxLife + 1).
					; Apres simplification : t = 0.5 * (life + alpha)/(maxLife + 1), soit
					; exactement le numerateur que $PSCALE_TIME calcule pour divineDoor.
					$fUpdT = $CFG_HELLO_TIME_AMP * ($fLife + $fAlpha) / ($g_aPMaxLife[$i] + 1)
					$fX += $fUpdT * Utils_Rnd(0, $g_aPUpdAX[$i], True)
					$fY += $fUpdT * Utils_Rnd(0, $g_aPUpdAY[$i], True)
				Case $PUPD_FLOAT
					; mc.y = sin(man.time * freq) * amp : l'oscillation de floatingObject.
					; La frequence loge dans l'amplitude X, qui n'a pas d'autre emploi ici -
					; la recette ne decale que Y, comme le source. Elle ne DEPEND PAS de la
					; particule : deux objets nes a des instants differents oscillent en
					; phase, ce qui est exactement ce que fait le source avec son horloge
					; globale.
					$fY += Sin($g_fParticleTime * $g_aPUpdAX[$i]) * $g_aPUpdAY[$i]
			EndSwitch
		EndIf

		; ---- emission dans la liste de trace ---------------------------------------
		If Not $bEmit Then ContinueLoop

		; --- Polyligne ----------------------------------------------------------------
		; Tout ce chemin est derriere UN SEUL test booleen : dans tous les effets portes
		; sauf lightning, il ne coute que ce test. La branche est placee AVANT le culling
		; parce qu'elle ne le subit pas, et elle refait le calcul d'alpha des boites
		; plutot que de le partager - trois lignes dupliquees valent mieux qu'un test de
		; forme supplementaire paye par toutes les particules de tous les effets.
		If $bAnyPoly Then
			$iPolyVerts = $g_aPPolyCount[$i]
			If $iPolyVerts > 0 Then
				$iA = Int($fAlpha * $fAlphaMax * 255 + 0.5)
				If $iA < 1 Then ContinueLoop       ; totalement transparent
				If $iA > 255 Then $iA = 255

				; PAS DE CULLING PONCTUEL ICI. Une boite tient dans quelques pixels
				; autour de son centre, une polyligne s'etend loin du sien : celui d'un
				; eclair est a la tete du lanceur et sa pointe touche la cible, a
				; plusieurs centaines de pixels. Un centre hors champ ne dit donc rien
				; de ce qui est visible. Elles sont assez rares pour etre laissees au
				; clipping de GDI+.
				$iPolySlot = $g_iPolyDrawCount
				$iPolyBase = $i * $CFG_POLY_STRIDE
				$iPolyOut = $g_iPolyPtCount
				$g_aiPolyOffset[$iPolySlot] = $iPolyOut * $POLY_VERT_BYTES
				$g_aiPolyVerts[$iPolySlot] = $iPolyVerts
				$g_afPolyPenW[$iPolySlot] = $g_aPPolyWidth[$i]

				; Meme transformation que les sommets d'une boite : un sommet local
				; (lx, ly) va en ( x + lx*cos - ly*sin , y + lx*sin + ly*cos ). Une
				; polyligne suit donc dr comme le reste, meme si aucun effet porte
				; n'en pose. Un SEUL jeu de sommets sert les deux couches,
				; contrairement aux boites qui en ont deux (nette et elargie) :
				; l'elargissement du halo se fait au STYLO, pas sur la geometrie.
				;
				; L'ECHELLE ENTRE DANS LES QUATRE COEFFICIENTS, pas dans la boucle : un
				; sommet mis a l'echelle vaut (lx*sx, ly*sy), donc
				;     x + lx*(sx*cos) - ly*(sy*sin)
				;     y + lx*(sx*sin) + ly*(sy*cos)
				; Quatre multiplications une fois par polyligne au lieu de deux par
				; sommet, et le corps de boucle ne change pas d'un iota. C'est ce qui
				; fait tourner le dsx de sacredHalo : ses deux sommets sont a 14 px du
				; centre, les rapprocher EST l'effet.
				;
				; La LARGEUR DU STYLO n'est pas mise a l'echelle. Flash le ferait
				; (LineScaleMode.NORMAL par defaut), mais sous une echelle anisotrope son
				; resultat n'est pas defini par une largeur unique, et sacredHalo - le
				; seul trace a echelle animee - est un segment de 1 px dont l'orbite
				; rentre : c'est le rayon qui doit changer, pas l'epaisseur.
				$fPolyA = $fCos
				$fPolyB = $fSin
				$fPolyC = $fSin
				$fPolyD = $fCos
				If $bAnyScale Then
					$fPolyA *= $fScaleX
					$fPolyB *= $fScaleY
					$fPolyC *= $fScaleX
					$fPolyD *= $fScaleY
				EndIf

				For $iPolyVert = 0 To $iPolyVerts - 1
					$fLx = $g_afPolyLocal[$iPolyBase]
					$fLy = $g_afPolyLocal[$iPolyBase + 1]
					$iPolyBase += 2
					DllStructSetData($g_tPolyPts, 1, $fX + $fLx * $fPolyA - $fLy * $fPolyB, $iPolyOut * 2 + 1)
					DllStructSetData($g_tPolyPts, 1, $fY + $fLx * $fPolyC + $fLy * $fPolyD, $iPolyOut * 2 + 2)
					$iPolyOut += 1
				Next
				$g_iPolyPtCount = $iPolyOut

				$g_aiPolyCore[$iPolySlot] = $iA * 0x1000000 + $g_aPaletteCore[$iColor]
				; La sentinelle 0 n'est pas optionnelle : la liste survit aux frames sans
				; simulation et le slot a pu porter le halo d'un occupant precedent.
				If $bAnyGlow And $g_aPGlow[$i] Then
					$g_aiPolyGlow[$iPolySlot] = $g_aiGlowAlphaLut[$iA] * 0x1000000 + $g_aPaletteGlow[$iColor]
				Else
					$g_aiPolyGlow[$iPolySlot] = 0
				EndIf
				$g_iPolyDrawCount = $iPolySlot + 1
				ContinueLoop
			EndIf
		EndIf

		; --- Texte --------------------------------------------------------------------
		; Meme construction que la branche polyligne, et pour les memes raisons : un seul
		; test booleen dans tous les effets qui n'ont pas de texte, la branche placee
		; AVANT le culling, et le calcul d'alpha duplique plutot qu'un test de forme de
		; plus paye par toutes les particules.
		;
		; PAS DE CULLING PONCTUEL ICI NON PLUS. Le point de la particule est le milieu du
		; bord SUPERIEUR du texte (tf.x = -textWidth*0.5, tf.y = 0) : un centre juste hors
		; champ laisse encore la moitie de la chaine visible. Les textes sont assez rares
		; pour etre laisses au clipping de GDI+.
		If $bAnyText Then
			$iTextId = $g_aPTextId[$i]
			If $iTextId > 0 Then
				$iA = Int($fAlpha * $fAlphaMax * 255 + 0.5)
				If $iA < 1 Then ContinueLoop       ; totalement transparent
				If $iA > 255 Then $iA = 255

				$iTextSlot = $g_iTextDrawCount
				$g_aiTextDrawSlot[$iTextSlot] = $iTextId

				; POSITION ENTIERE, et ce n'est pas un arrondi de confort. Un blit a une
				; destination fractionnaire en NearestNeighbor fait sauter des colonnes et
				; des lignes de pixels DIFFERENTES a chaque frame : les glyphes tremblent
				; et se deforment en montant. Flash arrondit pour la meme raison - p.pixel
				; vaut true par defaut dans le constructeur et reset() n'y touche pas
				; (PORTAGE-FX §4). Les boites, elles, restent en flottant : ce sont des
				; polygones antialiases, pas des pixels a recopier.
				;
				; Le recentrage tf.x = Std.int(-textWidth*0.5) est precalcule par slot de
				; cache : l'emission ne fait qu'une addition. tf.y vaut 0.
				$g_afTextDrawX[$iTextSlot] = Int($fX) + $g_aiTextOffX[$iTextId]
				$g_afTextDrawY[$iTextSlot] = Int($fY)

				$g_aiTextDrawCore[$iTextSlot] = $iA * 0x1000000 + $g_aPaletteCore[$iColor]
				; ALPHA BRUT et non $g_aiGlowAlphaLut : cette courbe ne compense que la
				; perte d'energie de la pyramide de glow, par ou le texte ne passe pas. Son
				; halo est cuit, et son intensite est reglee par le "strength" du
				; GlowFilter du source (cf. Renderer_DrawTexts). Ecrit SANS drapeau : la
				; fidelite au source est deja dans le cache - $g_ahTextGlowBmp vaut 0 pour
				; les effets dont le source ne pose pas de GlowFilter sur le champ.
				$g_aiTextDrawGlow[$iTextSlot] = $iA * 0x1000000 + $g_aPaletteGlow[$iColor]
				$g_iTextDrawCount = $iTextSlot + 1
				ContinueLoop
			EndIf
		EndIf

		; --- Cercle -------------------------------------------------------------------
		; Meme construction que les deux branches precedentes : un seul test booleen pour
		; les effets qui n'en posent pas, et le calcul d'alpha duplique plutot qu'un test
		; de forme de plus dans le tronc commun.
		;
		; LE CULLING EST FAIT ICI, ET IL TIENT COMPTE DU RAYON - contrairement aux
		; polylignes et aux textes, qui n'en ont pas du tout. Un cercle est borne par son
		; rayon autour de son centre, exactement comme une boite : le culling a donc un
		; sens, mais le disque au sol de done fait 30 px de large et le test ponctuel des
		; boites (marge de 8 px) le ferait disparaitre alors qu'il mord encore l'ecran.
		If $bAnyCircle Then
			$iCircleMode = $g_aPCircleMode[$i]
			If $iCircleMode > $PCIRCLE_NONE Then
				$fRx = $g_aPCircleR[$i]
				$fRy = $fRx
				; L'echelle multiplie les deux rayons, et seulement sous son drapeau :
				; c'est ce qui aplatit le disque de done (scaleY = 0.5) et fait grossir
				; celui de row (ds = 0.3).
				If $bAnyScale Then
					$fRx *= $fScaleX
					$fRy *= $fScaleY
				EndIf

				If $fX + $fRx < $iCullMinX Or $fX - $fRx > $iCullMaxX _
						Or $fY + $fRy < $iCullMinY Or $fY - $fRy > $iCullMaxY Then ContinueLoop

				$iA = Int($fAlpha * $fAlphaMax * 255 + 0.5)
				If $iA < 1 Then ContinueLoop       ; totalement transparent
				If $iA > 255 Then $iA = 255

				$iCircleSlot = $g_iCircleDrawCount
				$g_afCircleX[$iCircleSlot] = $fX
				$g_afCircleY[$iCircleSlot] = $fY
				$g_afCircleRx[$iCircleSlot] = $fRx
				$g_afCircleRy[$iCircleSlot] = $fRy
				$g_aiCircleMode[$iCircleSlot] = $iCircleMode
				; La largeur du stylo ne sert qu'aux anneaux : un disque ne la lit pas.
				If $iCircleMode = $PCIRCLE_STROKE Then _
						$g_afCirclePenW[$iCircleSlot] = $g_aPPolyWidth[$i]

				; LE NOIR (US #1051) : un cercle de la couleur $FX_COL_ATTACK_BLACK ne passe
				; pas par la couche additive, ou il n'ecrirait rien. Son coeur et son halo
				; prennent la sentinelle 0 et la couche SOMBRE recoit du blanc a son alpha
				; (cf. le pave "COUCHE SOMBRE" de Renderer.au3). $iDarkArgb sert aussi de
				; discriminant aux satellites, comme $iGlowArgb.
				If $g_abPaletteDark[$iColor] Then
					$iCoreArgb = 0
					$iGlowArgb = 0
					$iDarkArgb = $iA * 0x1000000 + 0xFFFFFF
					$g_bCircleDarkAny = True
				Else
					$iCoreArgb = $iA * 0x1000000 + $g_aPaletteCore[$iColor]
					; $iGlowArgb reste 0 pour une particule sans halo : c'est a la fois la
					; sentinelle de la liste (slot recycle, cf. la branche polyligne) et le
					; discriminant que les satellites relisent plus bas.
					$iGlowArgb = 0
					If $bAnyGlow And $g_aPGlow[$i] Then _
							$iGlowArgb = $g_aiGlowAlphaLut[$iA] * 0x1000000 + $g_aPaletteGlow[$iColor]
					$iDarkArgb = 0
				EndIf
				$g_aiCircleCore[$iCircleSlot] = $iCoreArgb
				$g_aiCircleGlow[$iCircleSlot] = $iGlowArgb
				$g_aiCircleDark[$iCircleSlot] = $iDarkArgb
				$g_iCircleDrawCount = $iCircleSlot + 1

				; --- La GRAPPE (forme 2 de "circles", cf. le pave "CERCLES") -------------
				; Une lecture de tableau de plus pour un cercle, et rien du tout pour les
				; quatre autres formes. Les satellites sont des entrees de liste ordinaires :
				; le rendu ne sait pas qu'ils appartiennent a la meme particule.
				;
				; PAS DE CULLING PAR SATELLITE. Le disque central vient de passer le test, et
				; un satellite est a 3 px de lui au plus : le tester une seconde fois
				; couterait plus que ce qu'il economiserait.
				;
				; PAS DE GARDE DE CAPACITE NON PLUS, et ce n'est pas un oubli : la liste est
				; dimensionnee a $CFG_MAX_PARTICLES * $CFG_CIRCLE_DISCS_MAX, soit le pire cas
				; exact ou toutes les particules du pool seraient des grappes pleines.
				$iSat = $g_aPCircleSat[$i]
				If $iSat > 0 Then
					$iSatBase = $i * $CFG_POLY_STRIDE
					For $iSatIdx = 0 To $iSat - 1
						$fSatLx = $g_afPolyLocal[$iSatBase]
						$fSatLy = $g_afPolyLocal[$iSatBase + 1]
						$fSatR = $g_afPolyLocal[$iSatBase + 2]
						$fSatAf = $g_afPolyLocal[$iSatBase + 3]
						$iSatBase += $CFG_CIRCLE_SAT_FIELDS

						; Le centre est LOCAL et tourne avec la particule, comme un sommet de
						; polyligne : les trois effets de fumee posent un dr de 2 a 10 degres
						; par frame et leurs satellites sont a 2 ou 3 px du centre.
						$iCircleSlot = $g_iCircleDrawCount
						If $bAnyScale Then
							$g_afCircleX[$iCircleSlot] = $fX + $fSatLx * $fScaleX * $fCos _
									- $fSatLy * $fScaleY * $fSin
							$g_afCircleY[$iCircleSlot] = $fY + $fSatLx * $fScaleX * $fSin _
									+ $fSatLy * $fScaleY * $fCos
							$g_afCircleRx[$iCircleSlot] = $fSatR * $fScaleX
							$g_afCircleRy[$iCircleSlot] = $fSatR * $fScaleY
						Else
							$g_afCircleX[$iCircleSlot] = $fX + $fSatLx * $fCos - $fSatLy * $fSin
							$g_afCircleY[$iCircleSlot] = $fY + $fSatLx * $fSin + $fSatLy * $fCos
							$g_afCircleRx[$iCircleSlot] = $fSatR
							$g_afCircleRy[$iCircleSlot] = $fSatR
						EndIf
						$g_aiCircleMode[$iCircleSlot] = $iCircleMode
						; Les trois effets a grappe posent tous des disques PLEINS, donc cette
						; ligne ne sert jamais aujourd'hui. Elle est ecrite quand meme : le
						; mode d'un satellite est celui de son disque central, une grappe
						; d'anneaux est donc representable, et sans elle son stylo lirait la
						; largeur laissee par l'occupant precedent du slot de trace.
						If $iCircleMode = $PCIRCLE_STROKE Then _
								$g_afCirclePenW[$iCircleSlot] = $g_aPPolyWidth[$i]

						; groundSmoke remplit ses satellites a alpha*0.8 et son disque central
						; a alpha : le facteur vaut 1 chez les deux autres effets, et la
						; couleur du disque central est alors reprise telle quelle.
						If $fSatAf = 1 Then
							$g_aiCircleCore[$iCircleSlot] = $iCoreArgb
							$g_aiCircleGlow[$iCircleSlot] = $iGlowArgb
							$g_aiCircleDark[$iCircleSlot] = $iDarkArgb
						Else
							$iSatA = Int($iA * $fSatAf)
							If $iSatA < 1 Then $iSatA = 1
							If $iDarkArgb <> 0 Then
								; Un satellite sombre reste sombre, a son propre alpha.
								$g_aiCircleCore[$iCircleSlot] = 0
								$g_aiCircleGlow[$iCircleSlot] = 0
								$g_aiCircleDark[$iCircleSlot] = $iSatA * 0x1000000 + 0xFFFFFF
							Else
								$g_aiCircleCore[$iCircleSlot] = $iSatA * 0x1000000 + $g_aPaletteCore[$iColor]
								; $iGlowArgb sert de discriminant : nul, la particule n'a pas
								; de halo et le satellite herite de la sentinelle.
								If $iGlowArgb = 0 Then
									$g_aiCircleGlow[$iCircleSlot] = 0
								Else
									$g_aiCircleGlow[$iCircleSlot] = $g_aiGlowAlphaLut[$iSatA] * 0x1000000 _
											+ $g_aPaletteGlow[$iColor]
								EndIf
								$g_aiCircleDark[$iCircleSlot] = 0
							EndIf
						EndIf
						$g_iCircleDrawCount = $iCircleSlot + 1
					Next
				EndIf
				ContinueLoop
			EndIf
		EndIf

		; --- Sprite -------------------------------------------------------------------
		; Meme construction que la branche texte, et le meme blit : la frame est deja
		; decoupee dans son bitmap, la frame de rendu ne fait que la reporter.
		;
		; PAS DE COULEUR : la liste ne porte qu'un alpha, la frame gardant ses pixels (cf.
		; le pave "LISTE DE SPRITES" dans Renderer.au3). $g_aPColor n'est donc pas lu ici,
		; et le $iColor du tronc commun reste inutilise pour cette forme.
		;
		; PAS DE CULLING PONCTUEL, comme pour les textes : le point de la particule est le
		; CENTRE d'un carre de 16x16, un centre juste hors champ en laisse donc encore la
		; moitie visible. Les sprites sont assez rares pour etre laisses au clipping de GDI+.
		If $bAnySprite Then
			$iSpriteId = $g_aPSpriteId[$i]
			If $iSpriteId > 0 Then
				$iA = Int($fAlpha * $fAlphaMax * 255 + 0.5)
				If $iA < 1 Then ContinueLoop       ; totalement transparent
				If $iA > 255 Then $iA = 255

				; VARIANTE D'ECHELLE ET D'ORIENTATION. Elle n'est cherchee que pour une
				; particule qui a une echelle animee - notes n'en a pas et retombe sur la
				; frame nue, sans une division de plus. La table est cuite au demarrage
				; (Sprite.au3) : la frame de rendu ne fait toujours que des blits 1:1.
				$iSpriteVar = -1
				$iSpriteGlow = -1
				If $bAnyScale And $iScaleMode > $PSCALE_NONE Then
					; L'angle : $fRot n'a ete calcule que si la particule tourne.
					$fSpriteRot = $fRot
					If $fRotSpeed = 0 Then $fSpriteRot = $g_aPRotation[$i]
					$iSpriteVar = Sprite_PickVariant($iSpriteId, $fScaleX, $fSpriteRot)
					If $iSpriteVar < 0 Then ContinueLoop   ; echelle retombee sous le palier
					$iSpriteGlow = Sprite_PickGlow($iSpriteId, $fScaleX)
				EndIf

				$iSpriteSlot = $g_iSpriteDrawCount
				$g_aiSpriteDrawSlot[$iSpriteSlot] = $iSpriteId
				$g_aiSpriteDrawVar[$iSpriteSlot] = $iSpriteVar
				$g_aiSpriteDrawGlow[$iSpriteSlot] = $iSpriteGlow
				; POSITION ENTIERE, pour la meme raison que les textes : un blit a une
				; destination fractionnaire ferait trembler la frame en montant. C'est le
				; CENTRE qui part dans la liste - le recentrage setCenter(0.5,0.5) depend du
				; bitmap reellement blitte (frame nue, variante ou halo), il est donc ajoute
				; au trace (cf. le pave "LISTE DE SPRITES" dans Renderer.au3).
				$g_aiSpriteDrawCx[$iSpriteSlot] = Int($fX)
				$g_aiSpriteDrawCy[$iSpriteSlot] = Int($fY)
				$g_afSpriteDrawA[$iSpriteSlot] = $iA / 255
				; ALPHA BRUT et non $g_aiGlowAlphaLut, comme pour les textes : cette courbe
				; ne compense que la perte d'energie de la pyramide, par ou un halo cuit ne
				; passe pas. Son intensite est reglee par le gain pose sur le halo. Pas de
				; drapeau par particule ici : la fidelite au source est deja dans l'atlas -
				; Sprite_PickGlow rend -1 pour les effets sans GlowFilter (cf. notes).
				If $iSpriteGlow >= 0 Then _
						$g_aiSpriteDrawGlowArgb[$iSpriteSlot] = $iA * 0x1000000 + $g_aPaletteGlow[$iColor]
				$g_iSpriteDrawCount = $iSpriteSlot + 1
				ContinueLoop
			EndIf
		EndIf

		If $fX < $iCullMinX Or $fX > $iCullMaxX Or $fY < $iCullMinY Or $fY > $iCullMaxY Then ContinueLoop

		; Alpha effectif = alpha anime * alpha du remplissage passe a drawBox().
		; Aucune quantification : la brosse est recoloriee particule par particule.
		$iA = Int($fAlpha * $fAlphaMax * 255 + 0.5)
		If $iA < 1 Then ContinueLoop               ; totalement transparent
		If $iA > 255 Then $iA = 255

		$iSlot = $g_iDrawCount
		$iBase = $iSlot * 8                        ; 8 floats par particule

		; --- Sommets de la boite TOURNEE -------------------------------------------
		; Un sommet local (lx, ly) va en :
		;     ( x + lx*cos - ly*sin ,  y + lx*sin + ly*cos )
		; Les quatre coins sont (-hw,-hh) (+hw,-hh) (+hw,+hh) (-hw,+hh). On factorise
		; les quatre produits une seule fois.
		; L'echelle multiplie les demi-dimensions, et seulement sous son drapeau : les
		; effets sans echelle animee ne paient pas deux multiplications par 1.
		$fHW = $g_aPBoxW[$i] * 0.5
		$fHH = $g_aPBoxH[$i] * 0.5
		If $bAnyScale Then
			$fHW *= $fScaleX
			$fHH *= $fScaleY
		EndIf
		$fXc = $fHW * $fCos
		$fXs = $fHW * $fSin
		$fYc = $fHH * $fCos
		$fYs = $fHH * $fSin

		DllStructSetData($g_tQuadSharp, 1, $fX - $fXc + $fYs, $iBase + 1)
		DllStructSetData($g_tQuadSharp, 1, $fY - $fXs - $fYc, $iBase + 2)
		DllStructSetData($g_tQuadSharp, 1, $fX + $fXc + $fYs, $iBase + 3)
		DllStructSetData($g_tQuadSharp, 1, $fY + $fXs - $fYc, $iBase + 4)
		DllStructSetData($g_tQuadSharp, 1, $fX + $fXc - $fYs, $iBase + 5)
		DllStructSetData($g_tQuadSharp, 1, $fY + $fXs + $fYc, $iBase + 6)
		DllStructSetData($g_tQuadSharp, 1, $fX - $fXc - $fYs, $iBase + 7)
		DllStructSetData($g_tQuadSharp, 1, $fY - $fXs + $fYc, $iBase + 8)

		$g_aiDrawCore[$iSlot] = $iA * 0x1000000 + $g_aPaletteCore[$iColor]

		; --- Meme boite, legerement elargie, pour la chaine de glow ------------------
		; L'elargissement ne sert qu'a garantir qu'un trait de 1 px de haut survive
		; au sous-echantillonnage ; l'energie du halo, elle, vient de la courbe de
		; saturation appliquee a l'alpha juste en dessous. Cf. les paves
		; $CFG_GLOW_BLEED et $CFG_GLOW_PASSES dans Utils.au3.
		;
		; Les sommets elargis, eux, ne sont PAS ecrits pour une particule sans halo :
		; l'ARGB nul suffit, Renderer_DrawQuads saute l'entree sans lire sa geometrie.
		If $bAnyGlow And $g_aPGlow[$i] Then
			$fHW += $CFG_GLOW_BLEED
			$fHH += $CFG_GLOW_BLEED
			$fXc = $fHW * $fCos
			$fXs = $fHW * $fSin
			$fYc = $fHH * $fCos
			$fYs = $fHH * $fSin

			DllStructSetData($g_tQuadGlow, 1, $fX - $fXc + $fYs, $iBase + 1)
			DllStructSetData($g_tQuadGlow, 1, $fY - $fXs - $fYc, $iBase + 2)
			DllStructSetData($g_tQuadGlow, 1, $fX + $fXc + $fYs, $iBase + 3)
			DllStructSetData($g_tQuadGlow, 1, $fY + $fXs - $fYc, $iBase + 4)
			DllStructSetData($g_tQuadGlow, 1, $fX + $fXc - $fYs, $iBase + 5)
			DllStructSetData($g_tQuadGlow, 1, $fY + $fXs + $fYc, $iBase + 6)
			DllStructSetData($g_tQuadGlow, 1, $fX - $fXc - $fYs, $iBase + 7)
			DllStructSetData($g_tQuadGlow, 1, $fY - $fXs + $fYc, $iBase + 8)

			; Saturation douce au lieu d'un gain clampe : le degrade d'alpha du
			; halo survit au lieu d'etre ecrase sur du blanc pur. $iA est deja
			; borne a [1,255] plus haut, l'indexation est donc sure.
			$iAG = $g_aiGlowAlphaLut[$iA]
			$g_aiDrawGlow[$iSlot] = $iAG * 0x1000000 + $g_aPaletteGlow[$iColor]
		Else
			; Sentinelle : la liste survit aux frames sans simulation, un slot recycle
			; ressusciterait le halo de son occupant precedent.
			$g_aiDrawGlow[$iSlot] = 0
		EndIf

		$g_iDrawCount = $iSlot + 1
	Next

	$g_iParticleCount = $j
EndFunc   ;==>Particle_UpdateAndEmit

; Recopie integrale d'un slot vers un autre. Utilisee uniquement pour les
; particules encore en delai (chemin froid), la boucle principale faisant sa
; propre recopie champ par champ pour eviter un appel de fonction.
;
; $bMovePolyline et les suivants sont les drapeaux de passe de Particle_UpdateAndEmit
; ($bAnyPoly, $bAnyText, ...) : la forme n'est recopiee que s'il existe au moins une
; polyligne, un texte, un cercle ou un sprite vivant. Les lui passer plutot que de les
; relire ici garde l'invariant du compactage (des drapeaux FIGES pour toute la passe) et
; evite un acces tableau par brique a chaque particule en delai de chaque effet - cry,
; godLight, column et charge en ont des dizaines par frame.
Func Particle_MoveSlot($iFrom, $iTo, $bMovePolyline = False, $bMoveText = False, _
		$bMoveScale = False, $bMoveCircle = False, $bMoveSprite = False, $bMoveGround = False, _
		$bMoveUpd = False, $bMoveGlow = False, $bMoveScreen = False)
	$g_aPX[$iTo] = $g_aPX[$iFrom]
	$g_aPY[$iTo] = $g_aPY[$iFrom]
	$g_aPDX[$iTo] = $g_aPDX[$iFrom]
	$g_aPDY[$iTo] = $g_aPDY[$iFrom]
	$g_aPGX[$iTo] = $g_aPGX[$iFrom]
	$g_aPGY[$iTo] = $g_aPGY[$iFrom]
	$g_aPFrictX[$iTo] = $g_aPFrictX[$iFrom]
	$g_aPFrictY[$iTo] = $g_aPFrictY[$iFrom]
	$g_aPRotation[$iTo] = $g_aPRotation[$iFrom]
	$g_aPRotSpeed[$iTo] = $g_aPRotSpeed[$iFrom]
	$g_aPBoxW[$iTo] = $g_aPBoxW[$iFrom]
	$g_aPBoxH[$iTo] = $g_aPBoxH[$iFrom]
	$g_aPCos[$iTo] = $g_aPCos[$iFrom]
	$g_aPSin[$iTo] = $g_aPSin[$iFrom]
	$g_aPLife[$iTo] = $g_aPLife[$iFrom]
	$g_aPMaxLife[$iTo] = $g_aPMaxLife[$iFrom]
	$g_aPAlpha[$iTo] = $g_aPAlpha[$iFrom]
	$g_aPDA[$iTo] = $g_aPDA[$iFrom]
	$g_aPAlphaMax[$iTo] = $g_aPAlphaMax[$iFrom]
	$g_aPColor[$iTo] = $g_aPColor[$iFrom]
	$g_aPAlive[$iTo] = True
	If $bMovePolyline Then Particle_MovePolyline($iFrom, $iTo)
	; Recopie meme NULLE, pour la meme raison que le compte de sommets : le slot de
	; destination a pu porter un texte, et il le ressusciterait.
	If $bMoveText Then $g_aPTextId[$iTo] = $g_aPTextId[$iFrom]
	; Idem pour l'echelle. Ici les quatre champs suivent le mode, contrairement au
	; compactage de la boucle principale : une particule EN DELAI n'a pas encore vu son
	; echelle mise a jour, personne n'a donc ecrit scaleX / scaleY dans le slot cible.
	If $bMoveScale Then
		Local $iMode = $g_aPScaleMode[$iFrom]
		$g_aPScaleMode[$iTo] = $iMode
		If $iMode > $PSCALE_NONE Then
			$g_aPScaleX[$iTo] = $g_aPScaleX[$iFrom]
			$g_aPScaleY[$iTo] = $g_aPScaleY[$iFrom]
			$g_aPDScaleX[$iTo] = $g_aPDScaleX[$iFrom]
			$g_aPDScaleY[$iTo] = $g_aPDScaleY[$iFrom]
			; Ici l'increment amorti se recopie comme les autres : une particule EN DELAI
			; n'a pas vu son echelle mise a jour, le bloc d'echelle n'a donc rien ecrit en
			; $iTo - c'est l'inverse exact du compactage de la boucle principale.
			If $iMode = $PSCALE_DAMPED Then $g_aPScaleDamp[$iTo] = $g_aPScaleDamp[$iFrom]
		EndIf
	EndIf
	; Le cercle, comme la polyligne : le mode est recopie meme NUL, sinon le slot de
	; destination ressusciterait le sien.
	If $bMoveCircle Then
		Local $iCircle = $g_aPCircleMode[$iFrom]
		$g_aPCircleMode[$iTo] = $iCircle
		If $iCircle > $PCIRCLE_NONE Then
			$g_aPCircleR[$iTo] = $g_aPCircleR[$iFrom]
			If $iCircle = $PCIRCLE_STROKE Then $g_aPPolyWidth[$iTo] = $g_aPPolyWidth[$iFrom]
			Particle_MoveCircleSat($iFrom, $iTo)
		EndIf
	EndIf
	If $bMoveSprite Then $g_aPSpriteId[$iTo] = $g_aPSpriteId[$iFrom]
	; Le sol n'a pas d'invariant a maintenir (Particle_Spawn ecrit la sentinelle pour
	; toute particule) : la recopie ne fait que suivre le deplacement.
	If $bMoveGround Then
		Local $fGround = $g_aPGroundY[$iFrom]
		$g_aPGroundY[$iTo] = $fGround
		If $fGround <> $PART_NO_GROUND Then
			$g_aPBounce[$iTo] = $g_aPBounce[$iFrom]
			$g_aPBounceMode[$iTo] = $g_aPBounceMode[$iFrom]
			$g_aPBounceGroundY[$iTo] = $g_aPBounceGroundY[$iFrom]
			$g_aPBounceCount[$iTo] = $g_aPBounceCount[$iFrom]
		EndIf
	EndIf
	; La recette de mise a jour, comme la polyligne : le mode est recopie meme NUL, sinon
	; le slot de destination ressusciterait la sienne.
	If $bMoveUpd Then
		Local $iUpd = $g_aPUpdMode[$iFrom]
		$g_aPUpdMode[$iTo] = $iUpd
		If $iUpd > $PUPD_NONE Then
			$g_aPUpdAX[$iTo] = $g_aPUpdAX[$iFrom]
			$g_aPUpdAY[$iTo] = $g_aPUpdAY[$iFrom]
		EndIf
	EndIf
	; Le drapeau de halo, comme le texte : recopie meme FAUX, sinon le slot de
	; destination ressusciterait le sien. Les paillettes de done sont LE cas chaud de ce
	; chemin froid - delai par particule ET halo.
	If $bMoveGlow Then $g_aPGlow[$iTo] = $g_aPGlow[$iFrom]
	; L'ancrage a l'ecran, comme le halo : recopie meme FAUX.
	If $bMoveScreen Then $g_aPScreen[$iTo] = $g_aPScreen[$iFrom]
EndFunc   ;==>Particle_MoveSlot

; Deplace la FORME d'une particule d'un slot a l'autre : le compte de sommets, le
; stylo, et les sommets eux-memes si c'en est une. Le compte est recopie meme quand il
; vaut zero - le slot de destination a pu appartenir a une polyligne morte, et il
; ressusciterait ses sommets.
;
; Les sommets sont indexes par la particule ($iIndex * $CFG_POLY_STRIDE) : il n'y a
; donc rien a allouer ni a liberer, seulement cette recopie, et elle ne coute que pour
; les polylignes. Cf. le pave "POLYLIGNES" en tete de fichier.
Func Particle_MovePolyline($iFrom, $iTo)
	Local $iVerts = $g_aPPolyCount[$iFrom]
	$g_aPPolyCount[$iTo] = $iVerts
	If $iVerts = 0 Then Return

	$g_aPPolyWidth[$iTo] = $g_aPPolyWidth[$iFrom]
	Local $iSrc = $iFrom * $CFG_POLY_STRIDE
	Local $iDst = $iTo * $CFG_POLY_STRIDE
	For $v = 0 To $iVerts * 2 - 1
		$g_afPolyLocal[$iDst + $v] = $g_afPolyLocal[$iSrc + $v]
	Next
EndFunc   ;==>Particle_MovePolyline

; Deplace la GRAPPE d'un cercle d'un slot a l'autre : le compte de satellites, et leurs
; quatre flottants s'il y en a. Le jumeau exact de Particle_MovePolyline, sur le meme
; emplacement de $g_afPolyLocal - une particule est un trace ou un cercle, jamais les deux
; (cf. le pave "CERCLES").
;
; Le compte est recopie meme NUL, pour la meme raison que celui des sommets : le slot de
; destination a pu porter une grappe morte, et il la ressusciterait.
Func Particle_MoveCircleSat($iFrom, $iTo)
	Local $iSat = $g_aPCircleSat[$iFrom]
	$g_aPCircleSat[$iTo] = $iSat
	If $iSat = 0 Then Return

	Local $iSrc = $iFrom * $CFG_POLY_STRIDE
	Local $iDst = $iTo * $CFG_POLY_STRIDE
	For $v = 0 To $iSat * $CFG_CIRCLE_SAT_FIELDS - 1
		$g_afPolyLocal[$iDst + $v] = $g_afPolyLocal[$iSrc + $v]
	Next
EndFunc   ;==>Particle_MoveCircleSat

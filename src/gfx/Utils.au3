#include-once
#include <GDIPlus.au3>
; =====================================================================================
;  Utils.au3
;  Configuration globale, constantes reglables, helpers math / timing / ressources.
;
;  Tout ce qui se regle pour changer le "feeling" des explosions est ICI.
; =====================================================================================

; -------------------------------------------------------------------------------------
;  FENETRE / BOUCLE
; -------------------------------------------------------------------------------------
; RESOLUTION DE LA COUCHE D'EFFETS
;
; Le moteur n'a plus de fenetre a lui : il est integre au jeu et sa couche est
; compositee dans la zone de jeu (cf. Gfx.au3). Sa resolution est celle du MONDE,
; AVANT le grossissement $WORLD_RENDER_SCALE : la couche est ensuite agrandie du
; meme facteur que le decor et les personnages, au plus proche voisin.
;
; Un effet est donc du pixel art au meme pas que le reste du jeu - un point de
; particule est un bloc de $WORLD_RENDER_SCALE px a l'ecran, pas un pixel isole
; deux fois plus fin que tout ce qui l'entoure. Les tailles portees par les
; emetteurs (rayons, longueurs de traits, corps de police) sont en UNITES MONDE.
Global Const $CFG_LOGICAL_WIDTH  = Int($GAME_VIEW_WIDTH / $WORLD_RENDER_SCALE)
Global Const $CFG_LOGICAL_HEIGHT = Int($GAME_VIEW_HEIGHT / $WORLD_RENDER_SCALE)
Global Const $CFG_FPS            = $GAME_TARGET_FPS ; cadence de l'hote

; -------------------------------------------------------------------------------------
;  SIMULATION
;  Flash tourne a 30 fps : la logique d'explosion (life en "frames", friction par
;  frame) est calibree sur cette base. On rend a 200 fps mais on simule en temps
;  continu ramene a la base Flash -> mouvement identique, mais fluide.
; -------------------------------------------------------------------------------------
Global Const $CFG_SIM_FPS        = 30              ; base de temps Flash (frames/s)
; Periode d'un pas de simulation. Le rendu tourne librement a $CFG_FPS, mais la
; simulation n'avance qu'a cette cadence : c'est celle du SWF d'origine, et
; reconstruire le batch de rendu 200 fois par seconde couterait 3 ms par frame
; pour rien (cf. Engine_Frame).
Global Const $CFG_SIM_STEP_MS    = 1000 / $CFG_SIM_FPS
Global Const $CFG_MAX_STEP       = 3.0             ; clamp anti-hoquet (en frames Flash)
Global Const $CFG_MAX_PARTICLES  = 3000            ; capacite du pool (preallouee)

; -------------------------------------------------------------------------------------
;  BRIQUE "PROJECTILE" - CAPACITE DU SECOND POOL
;
;  Un projectile n'est PAS une particule : sa trajectoire est pilotee par une CIBLE et non
;  par une vitesse, il n'a ni vie ni fondu, et il meurt d'etre arrive. Il a donc son propre
;  pool et sa propre boucle (Projectile.au3), exactement comme le prevoit
;  BRIQUES-BLOQUANTES.md §6 - rien n'a ete ajoute a la boucle chaude des particules.
;
;  300 et non 3000 : le plus gros effet de la famille en tire 30 d'un coup (projHoming,
;  projLines, projDots), et le clic MAINTENU de la demo les empile a la cadence de
;  $CFG_HOLD_SPAWN_MS. Dix rafales simultanees est deja une situation qui n'existe pas
;  dans le jeu.
;
;  LES DEUX POOLS PARTAGENT LA LISTE DE TRACE des quadrilateres : un projectile est une
;  boite comme une autre une fois emis, et le rendu ne sait pas d'ou elle vient. La liste
;  est donc dimensionnee au pire cas EXACT des deux pools reunis, ce qui lui garde son
;  absence de garde de capacite - meme raisonnement que $CFG_CIRCLE_DRAW_MAX.
; -------------------------------------------------------------------------------------
Global Const $CFG_MAX_PROJECTILES = 300            ; capacite du pool (preallouee)
Global Const $CFG_QUAD_DRAW_MAX   = $CFG_MAX_PARTICLES + $CFG_MAX_PROJECTILES

; Les cinq constantes du MODE GUIDE, toutes tirees du constructeur et de _homing() de
; datas/TeacherStory/client/src/Projectile.hx. Elles ne sont pas "reglables" : les changer
; change la courbe d'approche de projHoming, qui est l'effet lui-meme.
Global Const $CFG_PROJ_ANG_START     = 6.28   ; ang = Math.random()*6.28
Global Const $CFG_PROJ_RECAL_BASE    = 0.005  ; angRecalSpeed = 0.005 + random()*0.05
Global Const $CFG_PROJ_RECAL_RND     = 0.05
Global Const $CFG_PROJ_RECAL_GAIN    = 0.003  ; angRecalSpeed += 0.003 + speed*0.005
Global Const $CFG_PROJ_RECAL_SPD     = 0.005
Global Const $CFG_PROJ_RECAL_MAX     = 1      ; plafond dur du source
; normAng() du source compare a 3.1416 et non a Pi, exactement comme Lib.rad(). L'ecart
; est de 0,005 % : il est conserve par principe, pas parce qu'il se verrait.
Global Const $CFG_PROJ_LIB_PI        = 3.1416
; setEaseOut() : s = max(0.5, min(tdist()/5, speed)), arrive a tdist() <= 0.5.
Global Const $CFG_PROJ_EASE_DIV      = 5
Global Const $CFG_PROJ_EASE_MIN      = 0.5

; -------------------------------------------------------------------------------------
;  BRIQUE "LINES" - CAPACITE DES POLYLIGNES
;
;  Une particule peut porter, au lieu d'une boite, une POLYLIGNE : la suite de sommets
;  d'un lineStyle + moveTo/lineTo cote Flash (cf. BRIQUES-BLOQUANTES.md §5). Les
;  sommets sont stockes en coordonnees LOCALES, dans un emplacement de taille fixe par
;  particule - c'est ce qui evite un pool a compacter en plus de celui des particules
;  (cf. le pave "POLYLIGNES" dans Particle.au3).
;
;  Le cout de ce choix est en MEMOIRE, pas en temps : l'emplacement est reserve pour
;  les 3000 particules du pool, qu'elles soient des polylignes ou non. A 8 sommets
;  cela fait 48000 flottants, soit ~2 Mo - a comparer aux 3,7 Mo d'UNE seule des
;  couches 32bpp plein ecran du renderer. Monter cette valeur est donc sans risque de
;  perf, mais elle n'a aucune raison d'etre plus grande que le besoin : la polyligne la
;  plus longue de Fx.hx est celle de lightning, 1 moveTo + 7 lineTo = 8 sommets.
; -------------------------------------------------------------------------------------
Global Const $CFG_POLY_MAX_VERTS = 8               ; sommets par polyligne (lightning : 8)
Global Const $CFG_POLY_STRIDE    = $CFG_POLY_MAX_VERTS * 2   ; x,y entrelaces

; -------------------------------------------------------------------------------------
;  BRIQUE "CIRCLES" FORME 2 - CAPACITE DES GRAPPES
;
;  Les trois effets de fumee (smokeBomb, smoke, groundSmoke) ne posent pas UN disque par
;  particule mais un AMAS : le disque centre, puis irnd(1,4) - irnd(2,4) chez groundSmoke -
;  disques decentres de 2 a 3 px. Quatre satellites au plus, donc, et c'est le maximum du
;  fichier entier.
;
;  QUATRE FLOTTANTS PAR SATELLITE : lx, ly, rayon, et un FACTEUR D'ALPHA - groundSmoke
;  remplit ses satellites a alpha*0.8 quand son disque central est a alpha. Soit 16
;  flottants par grappe, c'est-a-dire EXACTEMENT $CFG_POLY_STRIDE : les grappes se logent
;  dans l'emplacement des polylignes, qu'elles ne peuvent jamais partager (une particule
;  est un trace ou un cercle, cf. le pave "CERCLES" de Particle.au3). Zero octet de plus.
;
;  $CFG_CIRCLE_DRAW_MAX est le PIRE CAS EXACT de la liste de trace : tout le pool en
;  grappes pleines. C'est ce qui permet a la boucle d'emission de n'avoir aucune garde de
;  capacite - et donc aucun troncage silencieux.
; -------------------------------------------------------------------------------------
Global Const $CFG_CIRCLE_SAT_MAX    = 4            ; satellites par grappe : irnd(1,4)
Global Const $CFG_CIRCLE_SAT_FIELDS = 4            ; lx, ly, rayon, facteur d'alpha
Global Const $CFG_CIRCLE_DISCS_MAX  = $CFG_CIRCLE_SAT_MAX + 1   ; + le disque centre
Global Const $CFG_CIRCLE_DRAW_MAX   = $CFG_MAX_PARTICLES * $CFG_CIRCLE_DISCS_MAX

; -------------------------------------------------------------------------------------
;  BRIQUE "GRADIENT" - LA RAMPE QUI TIENT LIEU DE DEGRADE RADIAL
;
;  DEUX effets posent un beginGradientFill, et leurs profils sont INVERSES l'un de l'autre.
;
;  nova : arrets d'alpha [0, 0, 0.8] aux positions [0, 160, 255] - un ANNEAU en fondu,
;  transparent jusqu'a 160/255 du rayon puis montant lineairement jusqu'au bord. Le rendu
;  en est une rampe d'ellipses concentriques au stylo (cf. le pave "LISTE DE CERCLES" de
;  Renderer.au3).
;
;  plasmaLightning : arrets [rnd(0.3,0.6), 0] aux positions [0, 255] - un DISQUE opaque au
;  centre et nul au bord. La meme rampe le sert, alpha decroissant, mais elle laisserait le
;  centre vide : un DISQUE PLEIN est trace dessous, du rayon du premier anneau.
;
;  Douze paliers : au-dela, la rampe ne se lit plus a l'oeil sur une forme que le glow
;  global adoucit deja ; en dessous, les paliers deviennent visibles quand nova a fini de
;  grossir (son echelle est multipliee par ~14 sur sa vie).
; -------------------------------------------------------------------------------------
Global Const $CFG_GRADIENT_RAMP_STEPS = 12         ; anneaux de la rampe
Global Const $CFG_GRADIENT_RING_START = 160 / 255  ; le 2e arret de nova : dernier alpha nul

; -------------------------------------------------------------------------------------
;  EXPLOSION - transcription LITTERALE de Fx.hx : Fx.explosion(iso, col, power)
;
;    for(i in 0...40) {
;        var a = rnd(0, 6.28);
;        var d = rnd(30,80)*power;
;        var p = new Particle(pt.x-Math.cos(a)*d, pt.y-Math.sin(a)*d);
;        p.reset();
;        p.drawBox(rnd(1,4), 1, 0xffffff, rnd(0.7, 1));
;        p.rotation = deg(a);
;        p.alpha = 0;
;        p.da = rnd(0.005, 0.100);
;        var s = rnd(0.8, 1) * d*0.2 * power;
;        p.dx = Math.cos(a)*s;
;        p.dy = Math.sin(a)*s;
;        p.life = rnd(16,32) * power;
;        p.frictX = p.frictY = 0.92;
;        p.filters = [
;            new flash.filters.GlowFilter(col, 1, 2,2, 3),
;            new flash.filters.GlowFilter(col, 1, 8,8, 2),
;        ];
;        register(p);            // BlendMode.ADD
;    }
;
;  Points a NE PAS "corriger" :
;   - la particule nait sur le cercle a l'OPPOSE de la direction (centre - dir*d)
;     mais sa vitesse vaut +dir*s : elle converge vers le centre, le traverse, puis
;     ressort. Course totale = s/(1-0.92) = 12.5*s ~ 2.25*d. C'est CE mouvement
;     (implosion suivie d'expansion) qui donne le "coup de flash" de TeacherStory.
;   - le coeur est BLANC, seul le glow porte la couleur de l'effet.
;   - la boite fait rnd(1,4) de large sur 1 px de haut, tournee de l'angle de tir :
;     ce sont des traits radiaux, pas des carres.
;   - alpha part de 0 et MONTE de da par frame : beaucoup de particules meurent
;     avant d'avoir atteint leur pleine opacite -> melange de traits vifs et ternes.
; -------------------------------------------------------------------------------------
Global Const $CFG_EXPLOSION_COUNT       = 40       ; for(i in 0...(Const.LOWQ ? 20 : 40))
Global Const $CFG_EXPLOSION_COUNT_LOWQ  = 20       ; qualite reduite (issue #1297)
Global Const $CFG_EXPLOSION_RADIUS_MIN  = 30       ; rnd(30,80) - distance de naissance
Global Const $CFG_EXPLOSION_RADIUS_MAX  = 80
Global Const $CFG_EXPLOSION_SPEED_MIN   = 0.8      ; rnd(0.8, 1)
Global Const $CFG_EXPLOSION_SPEED_MAX   = 1.0
Global Const $CFG_EXPLOSION_SPEED_SCALE = 0.2      ; s = rnd(0.8,1) * d * 0.2
Global Const $CFG_EXPLOSION_SIZE_MIN    = 1        ; drawBox(rnd(1,4), 1, ...)
Global Const $CFG_EXPLOSION_SIZE_MAX    = 4
Global Const $CFG_EXPLOSION_BOX_HEIGHT  = 1        ; hauteur de la boite avant rotation
Global Const $CFG_EXPLOSION_LIFE_MIN    = 16       ; rnd(16,32) frames Flash
Global Const $CFG_EXPLOSION_LIFE_MAX    = 32
Global Const $CFG_EXPLOSION_ALPHA_MIN   = 0.7      ; rnd(0.7, 1) - alpha du remplissage
Global Const $CFG_EXPLOSION_ALPHA_MAX   = 1.0
Global Const $CFG_EXPLOSION_DA_MIN      = 0.005    ; rnd(0.005, 0.100) - fondu entrant
Global Const $CFG_EXPLOSION_DA_MAX      = 0.100
Global Const $CFG_FRICTION              = 0.92     ; frictX = frictY = 0.92

; Vitesse de disparition une fois life epuisee (mt.deepnight.Particle : quand
; life <= 0 l'alpha decroit jusqu'a 0 puis la particule est detruite).
Global Const $CFG_FADE_OUT_SPEED        = 0.10     ; alpha -= 0.10 par frame Flash

; Plafond de particules de Fx.update : Particle.LIMIT = Const.LOWQ ? 40 : 130. Au-dela,
; les plus VIEILLES particules s'effacent de 0.10 par frame meme vivantes (cf. le pave
; "PLAFOND" de Particle.au3). Le portage n'applique que celui de la qualite reduite
; (issue #1297) : en qualite normale le pool reste sans plafond, comme avant.
Global Const $CFG_PARTICLE_LIMIT_LOWQ    = 40

; -------------------------------------------------------------------------------------
;  DIRECTIONS ISOMETRIQUES - Fx.getDirs(dir)
;
;      function getDirs(dir) {
;          return switch(dir) {
;              case 0 : {dx:1,  dy:-0.5}
;              case 1 : {dx:1,  dy:0.5}
;              case 2 : {dx:-1, dy:0.5}
;              case 3 : {dx:-1, dy:-0.5}
;          }
;      }
;
;  Ce sont les quatre diagonales de la grille isometrique de TeacherStory : une
;  case fait deux fois plus large que haute, d'ou le dy a +/-0.5.
;
;  A NE PAS "corriger" : ce vecteur N'EST PAS unitaire (sa norme vaut 1.118). La
;  vitesse reelle d'une particule vaut donc s * 1.118, et non s. Normaliser
;  ralentirait tous les effets qui passent par getDirs() de 11 %.
; -------------------------------------------------------------------------------------
Global Const $FX_DIR_UP_RIGHT   = 0
Global Const $FX_DIR_DOWN_RIGHT = 1
Global Const $FX_DIR_DOWN_LEFT  = 2
Global Const $FX_DIR_UP_LEFT    = 3
Global Const $FX_DIR_COUNT      = 4
Global $g_aFxDirX[4] = [1, 1, -1, -1]
Global $g_aFxDirY[4] = [-0.5, 0.5, 0.5, -0.5]

; -------------------------------------------------------------------------------------
;  AIR WAVE - transcription LITTERALE de Fx.hx : Fx.airWave(iso, dir, sound, offY)
;
;    var x = iso.sprite.x;
;    var y = iso.sprite.y+12;
;    var d = getDirs(dir);
;    for(i in 0...10) {
;        var p = new Particle(x + rnd(0,10,true), y + offY + rnd(0,5,true));
;        p.reset();
;        p.drawBox(8 + irnd(0,10), 1, 0xFFFFFF, rnd(0.3, 0.8));
;        p.rotation = Math.atan2(d.dy, d.dx)*180 / 3.14;
;        var s = rnd(3,10);
;        p.dx = d.dx * s;
;        p.dy = d.dy * s;
;        p.life = irnd(0,5);
;        p.frictX = p.frictY = 0.80;
;        p.filters = [ new flash.filters.BlurFilter(8,2) ];
;        register(p);            // BlendMode.ADD
;    }
;
;  Points a NE PAS "corriger" :
;   - l'alpha ne part PAS de 0 et il n'y a pas de da : contrairement a
;     Fx.explosion, p.reset() laisse alpha a 1 et la particule est pleinement
;     visible des la premiere frame. Tout le fondu vient de $CFG_FADE_OUT_SPEED
;     une fois life epuisee.
;   - life = irnd(0,5) est TRES court, et 0 est un tirage valide : une bonne part
;     du lot entre en disparition des la frame suivante. Avec fadeOut = 0.10, une
;     particule a life=0 vit 10 frames Flash, une a life=5 en vit 15. C'est une
;     bouffee brutale, pas une trainee.
;   - la boite est LARGE et plate (8 a 18 px sur 1), tournee de l'angle de tir :
;     ce sont des traits fuselés couches dans la direction du vent.
;   - la rotation est la MEME pour les dix particules (elle ne depend que de dir) :
;     elle est calculee une seule fois avant la boucle.
;
;  ECART ASSUME : Fx.hx applique un BlurFilter(8,2) PAR PARTICULE, donc un flou
;  anisotrope (8 px en X, 2 px en Y) et AUCUN coeur net. Le moteur n'a qu'une
;  chaine de glow globale et isotrope (cf. PORTAGE-FX.md §9), et trace toujours un
;  coeur net. Le trait rendu est donc plus dur que dans le SWF. Corriger cela
;  demanderait un flou par particule, hors de portee du budget par frame.
; -------------------------------------------------------------------------------------
Global Const $CFG_AIRWAVE_COUNT      = 10      ; for(i in 0...10)
Global Const $CFG_AIRWAVE_OFFSET_Y   = 12      ; y = iso.sprite.y + 12
Global Const $CFG_AIRWAVE_SPREAD_X   = 10      ; rnd(0,10,true) autour de x
Global Const $CFG_AIRWAVE_SPREAD_Y   = 5       ; rnd(0,5,true) autour de y
Global Const $CFG_AIRWAVE_SIZE_BASE  = 8       ; drawBox(8 + irnd(0,10), 1, ...)
Global Const $CFG_AIRWAVE_SIZE_RND   = 10
Global Const $CFG_AIRWAVE_BOX_HEIGHT = 1       ; hauteur de la boite avant rotation
Global Const $CFG_AIRWAVE_ALPHA_MIN  = 0.3     ; rnd(0.3, 0.8) - alpha du remplissage
Global Const $CFG_AIRWAVE_ALPHA_MAX  = 0.8
Global Const $CFG_AIRWAVE_SPEED_MIN  = 3       ; s = rnd(3,10)
Global Const $CFG_AIRWAVE_SPEED_MAX  = 10
Global Const $CFG_AIRWAVE_LIFE_MIN   = 0       ; life = irnd(0,5)
Global Const $CFG_AIRWAVE_LIFE_MAX   = 5
Global Const $CFG_AIRWAVE_FRICTION   = 0.80    ; frictX = frictY = 0.80

; -------------------------------------------------------------------------------------
;  EARTH AIR WAVE - transcription LITTERALE de Fx.hx : Fx.earthAirWave(iso)
;
;    var x = iso.sprite.x;
;    var y = iso.sprite.y;
;    var d = getDirs(1);
;    for(i in 0...5) {
;        var p = new Particle(x + rnd(0,5,true), y + rnd(0,5,true));
;        p.reset();
;        p.drawBox(4 + irnd(0,10), 1, 0xFFFFFF, rnd(0.3, 0.8));
;        p.rotation = Math.atan2(d.dy, d.dx)*180 / 3.14;
;        var s = rnd(3,6);
;        p.dx = d.dx * s;
;        p.dy = d.dy * s;
;        p.life = irnd(0,5);
;        p.frictX = p.frictY = 0.73;
;        p.filters = [ new flash.filters.BlurFilter(8,2) ];
;        register(p);            // BlendMode.ADD
;    }
;
;  C'est airWave en plus petit : meme loi de mouvement, mais deux fois moins de
;  particules, un souffle plus court et un ancrage differents. Les quatre ecarts
;  avec airWave sont tous VOULUS par le source, aucun n'est a aligner :
;   - la direction est FIGEE a getDirs(1), soit bas-droite : l'effet accompagne un
;     impact au sol, il ne tourne pas avec l'orientation d'un personnage. Il n'y a
;     donc pas de parametre `dir` (l'exposer serait une extension, pas un portage).
;   - PAS de decalage vertical : y = iso.sprite.y, la ou airWave prend +12. Le
;     souffle part du sol, pas de la taille du sprite.
;   - la dispersion est isotrope (5 px en X comme en Y) alors que airWave etale
;     deux fois plus en X (10) qu'en Y (5).
;   - la friction est PLUS FORTE (0.73 contre 0.80) et la vitesse plafonne a 6 au
;     lieu de 10 : les traits s'arretent bien plus court. Combine a une boite de
;     base plus petite (4 au lieu de 8), c'est une bouffee au ras du sol, pas une
;     rafale traversante.
;
;  Le reste est commun a airWave, y compris ses points a NE PAS "corriger"
;  (alpha a 1 sans da, life = irnd(0,5) ou 0 est un tirage valide, rotation
;  identique pour tout le lot) et son ECART ASSUME sur le BlurFilter(8,2) par
;  particule, approxime par la chaine de glow globale.
; -------------------------------------------------------------------------------------
Global Const $CFG_EARTHWAVE_COUNT      = 5       ; for(i in 0...5)
Global Const $CFG_EARTHWAVE_DIR        = 1       ; getDirs(1) figé = $FX_DIR_DOWN_RIGHT
Global Const $CFG_EARTHWAVE_SPREAD_X   = 5       ; rnd(0,5,true) autour de x
Global Const $CFG_EARTHWAVE_SPREAD_Y   = 5       ; rnd(0,5,true) autour de y
Global Const $CFG_EARTHWAVE_SIZE_BASE  = 4       ; drawBox(4 + irnd(0,10), 1, ...)
Global Const $CFG_EARTHWAVE_SIZE_RND   = 10
Global Const $CFG_EARTHWAVE_BOX_HEIGHT = 1       ; hauteur de la boite avant rotation
Global Const $CFG_EARTHWAVE_ALPHA_MIN  = 0.3     ; rnd(0.3, 0.8) - alpha du remplissage
Global Const $CFG_EARTHWAVE_ALPHA_MAX  = 0.8
Global Const $CFG_EARTHWAVE_SPEED_MIN  = 3       ; s = rnd(3,6)
Global Const $CFG_EARTHWAVE_SPEED_MAX  = 6
Global Const $CFG_EARTHWAVE_LIFE_MIN   = 0       ; life = irnd(0,5)
Global Const $CFG_EARTHWAVE_LIFE_MAX   = 5
Global Const $CFG_EARTHWAVE_FRICTION   = 0.73    ; frictX = frictY = 0.73

; -------------------------------------------------------------------------------------
;  CRY - transcription LITTERALE de Fx.hx : Fx.cry(iso, ?count=40)
;
;    var pt = iso.getHead();
;    for(i in 0...count) {
;        var dir = (i%2==0 ? -1 : 1);
;        var p = new Particle(pt.x+dir*3, pt.y);
;        p.drawBox(1,1, 0xFFFFFF);
;        p.dx = dir * rnd(0.1,2);
;        p.dy = -rnd(1,3);
;        p.gy = 0.2;
;        p.delay = i;
;        p.frictX = p.frictY = 0.96;
;        p.life = rnd(5,10);
;        register(p);            // BlendMode.ADD
;    }
;
;  Les larmes d'un personnage : deux filets de pixels qui jaillissent des deux yeux,
;  montent, puis retombent. C'est le premier effet porte qui n'est PAS une gerbe
;  instantanee, et tout son caractere vient de la, donc :
;
;   - delay = i : UNE particule par frame. Les 40 particules s'etalent sur 40 frames
;     Flash, soit ~1.3 s a 30 img/s. L'appel ne produit rien de visible a la frame
;     ou il a lieu ; il alimente un filet continu qui dure plus d'une seconde. Les
;     particules en attente occupent un slot du pool sans etre simulees ni dessinees.
;     Avec une vie de 5 a 10 frames plus ~10 frames de fondu, seule une quinzaine
;     est visible a un instant donne, jamais les 40.
;   - dir alterne a chaque tour (i%2) et sert DEUX FOIS : il place la particule a
;     pt.x +/- 3 et il donne son signe a dx. Les deux jets divergent donc depuis
;     deux points distincts ; ce n'est jamais un jet unique qui s'ouvrirait en V.
;   - dy est NEGATIF (-rnd(1,3)) : la larme est projetee VERS LE HAUT, et c'est gy
;     qui la fait retomber. Un arc, pas un ecoulement. Avec gy = 0.2 et une friction
;     de 0.96, la vitesse terminale de chute vaut gy*frict/(1-frict) = 4.8 px/frame,
;     jamais atteinte sur une vie aussi courte.
;   - la friction 0.96 est la plus FAIBLE des effets portes (0.92 pour explosion,
;     0.80 pour airWave) : les larmes gardent leur elan, elles ne s'arretent pas net.
;   - la boite fait 1x1, sans rotation, et drawBox OMET son parametre d'alpha : le
;     defaut de Particle.hx:121 est 1.0, donc remplissage opaque. C'est le plus petit
;     element que le moteur ait a tracer.
;   - life = rnd(5,10) est un FLOTTANT, pas irnd : contrairement a airWave et
;     earthAirWave qui tirent des entiers.
;   - pas de p.reset() dans le source, et ce n'est pas un oubli exploitable : le
;     constructeur de Particle.hx le fait deja (AUTO_RESET_SETTINGS = true), et cry
;     repose de toute facon gy, frictX, frictY, dx et dy. Le tirage de gravite
;     aleatoire du constructeur ne se voit donc pas ici.
;
;  ECART ASSUME : Particle.hx pose pixel = DEFAULT_SNAP_PIXELS = true, donc Flash
;  AFFICHE la particule a des coordonnees entieres (rx/ry gardent la precision
;  flottante, cf. Particle.hx:251). Le moteur trace en flottant avec antialiasing :
;  une boite 1x1 a cheval sur deux pixels s'etale sur 2x2 pixels plus ternes au lieu
;  d'un pixel franc. L'ecart existe pour tous les effets, mais c'est sur une boite
;  1x1 qu'il se voit le plus. Le corriger demande le champ p.pixel (PORTAGE-FX.md
;  §5), pas une retouche de cet effet.
; -------------------------------------------------------------------------------------
Global Const $CFG_CRY_COUNT       = 40      ; ?count = 40
Global Const $CFG_CRY_OFFSET_X    = 3       ; new Particle(pt.x + dir*3, pt.y)
Global Const $CFG_CRY_BOX_WIDTH   = 1       ; drawBox(1, 1, 0xFFFFFF)
Global Const $CFG_CRY_BOX_HEIGHT  = 1
Global Const $CFG_CRY_SPEED_X_MIN = 0.1     ; dx = dir * rnd(0.1, 2)
Global Const $CFG_CRY_SPEED_X_MAX = 2
Global Const $CFG_CRY_SPEED_Y_MIN = 1       ; dy = -rnd(1, 3)
Global Const $CFG_CRY_SPEED_Y_MAX = 3
Global Const $CFG_CRY_GRAVITY_Y   = 0.2     ; gy = 0.2
Global Const $CFG_CRY_FRICTION    = 0.96    ; frictX = frictY = 0.96
Global Const $CFG_CRY_LIFE_MIN    = 5       ; life = rnd(5, 10)
Global Const $CFG_CRY_LIFE_MAX    = 10

; -------------------------------------------------------------------------------------
;  SPARKS - transcription LITTERALE de Fx.hx : Fx.sparks(iso, offX, offY, count, color)
;
;    var pt = iso.getHead();
;    for(i in 0...count) {
;        var dir = (i%2==0 ? -1 : 1);
;        var p = new Particle(pt.x+offX, pt.y+offY);
;        p.drawBox(1,1, color);
;        p.dx = dir * rnd(0.2, 1);
;        p.dy = -rnd(1, 2);
;        p.gy = 0.2;
;        p.delay = i;
;        p.frictX = p.frictY = 0.96;
;        p.life = rnd(5,10);
;        p.filters = [ new GlowFilter(Color.brightnessInt(color,-0.5), 1, 2,2, 8) ];
;        register(p, BlendMode.NORMAL);
;    }
;
;  Meme squelette que cry (delay = i, gy = 0.2, friction 0.96, vie rnd(5,10), boite
;  1x1) mais avec quatre ecarts qui changent completement ce qu'on voit :
;
;   - dir ne sert PLUS qu'au signe de dx. Les deux jets partent du MEME point
;     (pt + off) au lieu de pt +/- 3 : c'est une gerbe qui s'ouvre en V depuis un
;     point unique, la ou cry a deux filets paralleles issus des deux yeux.
;   - dx est deux fois plus lent (rnd(0.2,1) contre rnd(0.1,2)) et dy aussi
;     (-rnd(1,2) contre -rnd(1,3)) : des etincelles courtes, pas des larmes lancees.
;   - la couleur est un PARAMETRE et elle porte la BOITE, pas seulement le halo.
;     C'est le premier effet porte dont le coeur n'est pas blanc (cf. la variante
;     $PAL_VAR_SPARKS de la palette), et le halo est la meme couleur assombrie de
;     -0.5 en luminosite HSL.
;   - offX / offY sont fournis par l'appelant. Le seul site d'appel du jeu
;     (datas/iso/Student.hx:957) fait sparks(this, -3, 11, irnd(1,4), 0xE9E7DC) :
;     un decalage vers le bas du sprite, et seulement UNE A QUATRE particules.
;
;  ECART ASSUME : le GlowFilter est ici a strength 8, largement le plus eleve des
;  effets portes (3 et 2 pour explosion). Le glow du moteur etant global, la force
;  se regle par $CFG_GLOW_PASSES pour TOUS les effets a la fois : on ne peut pas
;  monter celui de sparks seul. Le halo sort donc plus discret que dans Flash.
;
;  ECART ASSUME : BlendMode.NORMAL au lieu de l'ADD des autres effets. Le blend du
;  moteur est global (cf. Renderer_DrawSharpParticles) ; sur fond noir et pour une
;  particule isolee les deux donnent le meme resultat, ils ne divergent qu'en cas
;  de recouvrement.
;
;  Le defaut de count est mis a 4 (le haut de l'irnd(1,4) du jeu) : en dessous
;  l'effet ne pose qu'un ou deux pixels et il n'y a rien a juger a l'oeil.
; -------------------------------------------------------------------------------------
Global Const $CFG_SPARKS_COUNT       = 4      ; irnd(1,4) au site d'appel du jeu
Global Const $CFG_SPARKS_OFFSET_X    = 0      ; offX (le jeu passe -3)
Global Const $CFG_SPARKS_OFFSET_Y    = 0      ; offY (le jeu passe 11)
Global Const $CFG_SPARKS_BOX_WIDTH   = 1      ; drawBox(1, 1, color)
Global Const $CFG_SPARKS_BOX_HEIGHT  = 1
Global Const $CFG_SPARKS_SPEED_X_MIN = 0.2    ; dx = dir * rnd(0.2, 1)
Global Const $CFG_SPARKS_SPEED_X_MAX = 1
Global Const $CFG_SPARKS_SPEED_Y_MIN = 1      ; dy = -rnd(1, 2)
Global Const $CFG_SPARKS_SPEED_Y_MAX = 2
Global Const $CFG_SPARKS_GRAVITY_Y   = 0.2    ; gy = 0.2
Global Const $CFG_SPARKS_FRICTION    = 0.96   ; frictX = frictY = 0.96
Global Const $CFG_SPARKS_LIFE_MIN    = 5      ; life = rnd(5, 10)
Global Const $CFG_SPARKS_LIFE_MAX    = 10
Global Const $CFG_SPARKS_DARKEN      = -0.5   ; brightnessInt(color, -0.5) du halo

; -------------------------------------------------------------------------------------
;  GODLIGHT - transcription LITTERALE de Fx.hx : Fx.godLight(iso, col)
;
;    var col = Color.saturationInt(col, 0.5);
;    var a = 70;
;    var ar = a * 3.14/180;
;    for(i in 0...40) {
;        var p = new Particle(iso.sprite.x -8 + rnd(0,6,true), iso.sprite.y - 17 + rnd(0,20));
;        p.drawBox(20,1, Color.lighten(col, 0.7), rnd(0.3, 0.6));
;        p.reset();
;        p.delay = i*2 + rnd(0,5);
;        p.rotation = a;
;        var s = rnd(0.2, 0.3);
;        p.dx = Math.cos(ar)*s;
;        p.dy = Math.sin(ar)*s;
;        p.alpha = 0;
;        p.da = 0.05;
;        p.life = irnd(20,40);
;        p.filters = [ new BlurFilter(8,8) ];
;        register(p);            // BlendMode.ADD
;    }
;
;  Un rideau de rayons obliques qui descend lentement sur le sprite. Ce qui fait
;  l'effet, et qu'aucun resume ne conserve :
;
;   - delay = i*2 + rnd(0,5) : l'eventail met 80 frames Flash a s'ouvrir en entier,
;     soit ~2.7 s a 30 img/s. C'est de LOIN l'effet le plus etale des portes (cry
;     tient en 40 frames). Avec une vie de 20 a 40 frames, une vingtaine de rayons
;     seulement coexistent : le rideau se renouvelle en continu au lieu d'apparaitre
;     d'un bloc. Le rnd(0,5) casse la regularite du pas de 2, sinon on verrait un
;     metronome.
;   - la vitesse est MINUSCULE : s = rnd(0.2,0.3) et AUCUNE friction (reset() met
;     frictX = frictY = 1). Un rayon parcourt donc s*life = 4 a 12 px sur toute sa
;     vie, pour une boite qui en fait deja 20 de long. Le rideau ne "tombe" pas, il
;     derive. Poser une friction ici l'immobiliserait completement.
;   - alpha part de 0 avec da = 0.05 : 20 frames pour saturer, soit la vie MINIMALE.
;     La moitie des rayons meurt donc avant d'atteindre la pleine opacite ; ce sont
;     les alphas intermediaires qui donnent au rideau sa profondeur.
;   - la rotation vaut 70 DEGRES et l'angle de tir se calcule avec le meme 70 : le
;     trait de 20x1 est couche exactement dans son sens de deplacement. Fx.hx passe
;     par 3.14/180 et non PI/180, d'ou un ecart de 0.05 % conserve tel quel ici.
;   - la dispersion est ASYMETRIQUE : rnd(0,6,true) est signe (donc -6..+6 autour de
;     x-8), mais rnd(0,20) ne l'est PAS (0..+20 sous y-17). Les rayons naissent dans
;     une bande verticale sous le point d'ancrage, jamais au-dessus.
;   - la couleur passe par saturationInt(col, 0.5) puis lighten(col, 0.7), et c'est
;     la BOITE qui la porte : les rayons sont des traits pales teintes, pas blancs.
;     Comme le seul filtre est un BlurFilter (sans teinte propre), le halo prend la
;     meme couleur que le trait - cf. la variante $PAL_VAR_GODLIGHT de la palette.
;
;  ECART ASSUME : saturationInt AJOUTE 0.5 a la saturation HSL (ce n'est pas un
;  reglage a 0.5). Sur un gris - donc sur l'entree $PAL_WHITE de la palette, qui
;  vaut 0xFFFFFF - la teinte HSL est indefinie et vaut 0 par defaut : le blanc
;  ressort donc ROSE (0xFF8080) avant le lighten. C'est le comportement exact du
;  Haxe ; le jeu n'appelle jamais godLight avec du blanc.
;
;  ECART ASSUME : le BlurFilter(8,8) par particule est isotrope et de meme rayon
;  que la passe large du glow global ($CFG_GLOW_RADIUS_2 = 8) : il est couvert sans
;  brique nouvelle. Un rayon a donc un coeur net que Flash n'a pas, puisque Flash
;  ne dessine QUE la version floue.
; -------------------------------------------------------------------------------------
Global Const $CFG_GODLIGHT_COUNT      = 40     ; for(i in 0...40)
Global Const $CFG_GODLIGHT_ANGLE_DEG  = 70     ; var a = 70
; ar = a * 3.14/180 : le 3.14 du Haxe est conserve (cf. le pave de Utils_ATan2).
Global Const $CFG_GODLIGHT_ANGLE_RAD  = $CFG_GODLIGHT_ANGLE_DEG * 3.14 / 180
Global Const $CFG_GODLIGHT_OFFSET_X   = -8     ; iso.sprite.x - 8
Global Const $CFG_GODLIGHT_OFFSET_Y   = -17    ; iso.sprite.y - 17
Global Const $CFG_GODLIGHT_SPREAD_X   = 6      ; rnd(0,6,true) - SIGNE
Global Const $CFG_GODLIGHT_SPREAD_Y   = 20     ; rnd(0,20) - NON signe
Global Const $CFG_GODLIGHT_BOX_WIDTH  = 20     ; drawBox(20, 1, ...)
Global Const $CFG_GODLIGHT_BOX_HEIGHT = 1
Global Const $CFG_GODLIGHT_ALPHA_MIN  = 0.3    ; rnd(0.3, 0.6) - alpha du remplissage
Global Const $CFG_GODLIGHT_ALPHA_MAX  = 0.6
Global Const $CFG_GODLIGHT_DELAY_STEP = 2      ; delay = i*2 + rnd(0,5)
Global Const $CFG_GODLIGHT_DELAY_RND  = 5
Global Const $CFG_GODLIGHT_SPEED_MIN  = 0.2    ; s = rnd(0.2, 0.3)
Global Const $CFG_GODLIGHT_SPEED_MAX  = 0.3
Global Const $CFG_GODLIGHT_DA         = 0.05   ; p.alpha = 0 ; p.da = 0.05
Global Const $CFG_GODLIGHT_LIFE_MIN   = 20     ; life = irnd(20,40)
Global Const $CFG_GODLIGHT_LIFE_MAX   = 40
Global Const $CFG_GODLIGHT_SATURATION = 0.5    ; Color.saturationInt(col, 0.5)
Global Const $CFG_GODLIGHT_LIGHTEN    = 0.7    ; Color.lighten(col, 0.7) - les traits

; -------------------------------------------------------------------------------------
;  ILLUMINATE - transcription LITTERALE de Fx.hx : Fx.illuminate(iso, col)
;
;    var col = Color.saturationInt(col, 0.5);
;    var a = 70;
;    var ar = a * 3.14/180;
;    for(i in 0...20) {                                    // 1. les rayons
;        var p = new Particle(iso.sprite.x -10 + rnd(0,6,true), iso.sprite.y - 30 + rnd(0,20));
;        p.drawBox(20,1, Color.lighten(col, 0.7), rnd(0.3, 0.6));
;        p.reset();
;        p.delay = rnd(0,5);
;        p.rotation = a;
;        var s = rnd(0.2, 0.3);
;        p.dx = Math.cos(ar)*s;
;        p.dy = Math.sin(ar)*s;
;        p.alpha = 0;
;        p.da = 0.05;
;        p.life = irnd(20,40);
;        p.filters = [ new BlurFilter(8,8) ];
;        register(p);
;    }
;    for(i in 0...20) {                                    // 2. les poussieres
;        var p = new Particle(iso.sprite.x + rnd(0,8,true), iso.sprite.y + 3 + rnd(0,8));
;        p.drawBox(1,1, Color.lighten(col, 0.9), rnd(0.5, 1));
;        p.reset();
;        p.delay = rnd(0,5);
;        p.dy = -rnd(0.2, 0.7);
;        p.gx = 0.02;
;        p.life = irnd(10,30);
;        p.filters = [ new GlowFilter(Color.lighten(col,0.3), 1, 4,4, 6) ];
;        register(p);
;    }
;
;  Le meme rideau que godLight, mais en flash court, DOUBLE d'un nuage de
;  poussieres qui montent. Premier effet porte a deux boucles.
;
;  Boucle 1 - les rayons. Strictement les reglages de godLight, a trois details :
;   - delay = rnd(0,5) au lieu de i*2 + rnd(0,5) : les 20 rayons arrivent TOUS dans
;     les 5 premieres frames. C'est un flash de ~1 s, pas un rideau de 2.7 s.
;   - deux fois moins de rayons (20) et un ancrage plus haut (x-10, y-30).
;   - la dispersion en X reste rnd(0,6,true) et celle en Y rnd(0,20) non signee.
;
;  Boucle 2 - les poussieres. C'est elle qui donne l'effet "ascension" :
;   - gx = 0.02 et AUCUNE friction : la derive laterale n'est jamais amortie, donc
;     elle s'accumule. Sur 30 frames une poussiere gagne 0.02*30 = 0.6 px/frame de
;     vitesse horizontale et derive de ~9 px vers la droite, en courbe. C'est la
;     seule utilisation de gx des effets portes, et le premier effet ou la gravite
;     n'est PAS verticale.
;   - dy = -rnd(0.2,0.7) et pas de gy : les poussieres montent et ne retombent
;     JAMAIS. A l'oppose de cry / sparks, ou gy rattrape le dy negatif.
;   - alpha reste a 1 des la naissance (ni alpha = 0 ni da) : elles apparaissent
;     franches, contrairement aux rayons de la boucle 1.
;   - la boite fait 1x1 avec un remplissage rnd(0.5,1), et sa couleur est plus
;     claire que celle des rayons (lighten 0.9 contre 0.7) alors que son halo est
;     plus SOMBRE (lighten 0.3) : le point brille, l'aura reste teintee. D'ou une
;     variante de palette a part, $PAL_VAR_ILLUM_DOT.
;   - dx n'est pas pose : reset() l'a mis a 0. La derive vient uniquement de gx.
;
;  ECARTS ASSUMES : les memes que godLight pour la couleur (saturationInt ajoute
;  0.5, donc le blanc rosit) et pour le BlurFilter par particule. Le GlowFilter
;  (4,4, strength 6) des poussieres tombe entre les deux rayons du glow global
;  ($CFG_GLOW_RADIUS_1 = 2 et $CFG_GLOW_RADIUS_2 = 8) : il est approxime, sa force
;  ne peut pas etre reglee par effet.
; -------------------------------------------------------------------------------------
Global Const $CFG_ILLUM_RAY_COUNT     = 20     ; for(i in 0...20) - boucle 1
Global Const $CFG_ILLUM_RAY_OFFSET_X  = -10    ; iso.sprite.x - 10
Global Const $CFG_ILLUM_RAY_OFFSET_Y  = -30    ; iso.sprite.y - 30
Global Const $CFG_ILLUM_RAY_DELAY_RND = 5      ; delay = rnd(0,5) - PAS de i*2 ici
Global Const $CFG_ILLUM_DOT_COUNT     = 20     ; for(i in 0...20) - boucle 2
Global Const $CFG_ILLUM_DOT_OFFSET_Y  = 3      ; iso.sprite.y + 3
Global Const $CFG_ILLUM_DOT_SPREAD_X  = 8      ; rnd(0,8,true) - SIGNE
Global Const $CFG_ILLUM_DOT_SPREAD_Y  = 8      ; rnd(0,8) - NON signe
Global Const $CFG_ILLUM_DOT_BOX_WIDTH  = 1     ; drawBox(1, 1, ...)
Global Const $CFG_ILLUM_DOT_BOX_HEIGHT = 1
Global Const $CFG_ILLUM_DOT_ALPHA_MIN = 0.5    ; rnd(0.5, 1) - alpha du remplissage
Global Const $CFG_ILLUM_DOT_ALPHA_MAX = 1
Global Const $CFG_ILLUM_DOT_SPEED_MIN = 0.2    ; dy = -rnd(0.2, 0.7)
Global Const $CFG_ILLUM_DOT_SPEED_MAX = 0.7
Global Const $CFG_ILLUM_DOT_GRAVITY_X = 0.02   ; gx = 0.02 - derive laterale
Global Const $CFG_ILLUM_DOT_LIFE_MIN  = 10     ; life = irnd(10,30)
Global Const $CFG_ILLUM_DOT_LIFE_MAX  = 30
Global Const $CFG_ILLUM_DOT_LIGHTEN   = 0.9    ; Color.lighten(col, 0.9) - le point
Global Const $CFG_ILLUM_DOT_GLOW_LIGHTEN = 0.3 ; Color.lighten(col, 0.3) - son halo

; -------------------------------------------------------------------------------------
;  LA FAMILLE SHINE - objectShine, shine, shineMC
;
;  Trois variations sur le meme motif : des points 1x1 qui montent lentement depuis un
;  point d'ancrage, en apparaissant de facon etalee (delay tire au sort ou en escalier).
;  C'est exactement la boucle 2 d'illuminate, et les trois partagent avec elle leur
;  loi de mouvement : dy negatif, AUCUN gy (les points ne retombent jamais), aucune
;  friction, vie irnd(10,30), remplissage rnd(0.5,1).
;
;  Ce qui les separe vraiment - a lire avant de croire que trois fonctions font
;  doublon :
;
;   | | objectShine | shine | shineMC |
;   |---|---|---|---|
;   | points        | 2               | 20              | n (10 au site d'appel) |
;   | ancrage       | les PIEDS       | sprite.y + 24   | (x, y) libres |
;   | dispersion    | +/-4 x, -0..10 y| +/-8 x, -0..10 y| +/-6 x, +0..5 y |
;   | delai         | rnd(0,10)       | rnd(0,10)       | i*2 - REGULIER |
;   | montee        | -rnd(0.2,0.4)   | -rnd(0.2,0.7)   | -rnd(0.2,0.7) |
;   | fondu entrant | non (alpha 1)   | non (alpha 1)   | OUI (alpha 0, da 0.1) |
;   | derive gx     | non             | non             | rnd(0, 0.05) PAR POINT |
;   | teinte boite  | lighten 0.9     | lighten 0.9     | lighten 0.3 - SOMBRE |
;
;  Les deux premieres partagent donc la variante de palette des poussieres
;  d'illuminate ($PAL_VAR_ILLUM_DOT : coeur lighten 0.9, halo lighten 0.3), la
;  troisieme a la sienne ($PAL_VAR_SHINE_MC), et c'est la seule des trois dont le
;  point est plus SOMBRE que son propre halo.
; -------------------------------------------------------------------------------------
;  OBJECTSHINE - transcription LITTERALE de Fx.hx : Fx.objectShine(iso, col)
;
;    var col = Color.saturationInt(col,0.5);
;    for(i in 0...2) {
;        var p = new Particle(iso.getFeet().x + rnd(0,4,true), iso.getFeet().y - rnd(0,10));
;        p.drawBox(1,1, Color.lighten( col ,0.9 ), rnd(0.5, 1));
;        p.reset();
;        p.delay = rnd(0,10);
;        p.dy = -rnd(0.2, 0.4);
;        p.life = irnd(10,30);
;        p.filters = [ new GlowFilter(Color.lighten(col,0.3), 0.5, 4,4, 6) ];
;        register(p);
;    }
;
;  Le plus petit effet de Fx.hx : DEUX points. Ce qu'il faut comprendre pour ne pas
;  le juger a tort, c'est qu'il n'est jamais joue seul. Son unique site d'appel
;  (datas/iso/DroppedObject.hx:62) le rejoue UNE FRAME SUR DEUX tant que l'objet
;  ramasse est visible :
;
;      if( fl_visible && man.time%2==0 ) man.fx.objectShine(this, 0xFFDF00);
;
;  Soit ~30 points/s en regime permanent, pas une gerbe de deux. Dans la demo, c'est
;  le clic MAINTENU ($CFG_HOLD_SPAWN_MS = 55 ms) qui reproduit ce regime ; un clic
;  simple ne pose que les deux points du source, ce qui est correct mais invisible.
;  Le compte reste donc a 2 - contrairement a sparks, dont le defaut avait ete releve
;  au haut de l'irnd du jeu - et $iCount est ouvert en parametre pour pouvoir juger
;  la forme sans tenir le bouton.
;
;   - la dispersion est ASYMETRIQUE comme celle de godLight, mais dans l'autre sens :
;     rnd(0,4,true) est signe en X, et le rnd(0,10) en Y est SOUSTRAIT. Les points
;     naissent donc dans une bande AU-DESSUS des pieds, jamais en dessous - c'est
;     l'objet au sol qu'ils doivent souligner.
;   - la montee est la plus lente de la famille : -rnd(0.2,0.4) contre -rnd(0.2,0.7).
;     Sur une vie de 10 a 30 frames un point ne remonte que de 2 a 12 px.
;   - alpha reste a 1 des la naissance : les points apparaissent francs, et c'est le
;     delay tire dans rnd(0,10) qui fait le scintillement.
;
;  ECART ASSUME : le GlowFilter est ici a alpha 0.5, la moitie de celui de shine
;  (1.0) pour des rayons et une teinte par ailleurs identiques. Le glow du moteur
;  etant global, cette force ne se regle pas par effet : le halo d'objectShine sort
;  donc deux fois trop present. Meme limite que le strength 8 de sparks.
; -------------------------------------------------------------------------------------
Global Const $CFG_OBJSHINE_COUNT      = 2      ; for(i in 0...2)
Global Const $CFG_OBJSHINE_SPREAD_X   = 4      ; rnd(0,4,true) - SIGNE
Global Const $CFG_OBJSHINE_SPREAD_Y   = 10     ; rnd(0,10) - SOUSTRAIT (vers le haut)
Global Const $CFG_OBJSHINE_BOX_WIDTH  = 1      ; drawBox(1, 1, ...)
Global Const $CFG_OBJSHINE_BOX_HEIGHT = 1
Global Const $CFG_OBJSHINE_ALPHA_MIN  = 0.5    ; rnd(0.5, 1) - alpha du remplissage
Global Const $CFG_OBJSHINE_ALPHA_MAX  = 1
Global Const $CFG_OBJSHINE_DELAY_RND  = 10     ; delay = rnd(0,10)
Global Const $CFG_OBJSHINE_SPEED_MIN  = 0.2    ; dy = -rnd(0.2, 0.4)
Global Const $CFG_OBJSHINE_SPEED_MAX  = 0.4
Global Const $CFG_OBJSHINE_LIFE_MIN   = 10     ; life = irnd(10,30)
Global Const $CFG_OBJSHINE_LIFE_MAX   = 30

; -------------------------------------------------------------------------------------
;  SHINE - transcription LITTERALE de Fx.hx : Fx.shine(iso, col, ?dx=0)
;
;    var col = Color.saturationInt(col,0.5);
;    for(i in 0...20) {
;        var p = new Particle(iso.sprite.x + rnd(0,8,true) + dx, iso.sprite.y + 24 - rnd(0,10));
;        p.drawBox(1,1, Color.lighten( col ,0.9 ), rnd(0.5, 1));
;        p.reset();
;        p.delay = rnd(0,10);
;        p.dy = -rnd(0.2, 0.7);
;        p.life = irnd(10,30);
;        p.filters = [ new GlowFilter(Color.lighten(col,0.3), 1, 4,4, 6) ];
;        register(p);
;    }
;
;  objectShine en dix fois plus dense, et le seul des trois joue en UN SEUL coup :
;  ses sites d'appel (Manager.hx:5032, 6749, 7346) l'accompagnent d'un texte de soin
;  ou d'apprentissage qui monte. C'est une colonne de vingt points qui s'allume sous
;  le personnage et remonte le long de lui.
;
;   - l'ancrage est sprite.y + 24, soit BIEN EN DESSOUS du sprite : le +24 vise les
;     pieds a partir de l'origine du sprite (la ou objectShine part deja des pieds).
;     Le - rnd(0,10) remonte ensuite chaque point, comme dans objectShine.
;   - la montee va jusqu'a -0.7 (contre -0.4) : sur 30 frames un point peut remonter
;     de 21 px, assez pour traverser le personnage. C'est ce que le +24 prepare.
;   - le parametre dx du Haxe est un decalage horizontal supplementaire, utilise a
;     un seul site (Manager.hx:5032, ou il suit la position du texte de soin). Il
;     reste un parametre ici, avec 0 par defaut comme dans le source.
;   - la dispersion en X est deux fois plus large qu'objectShine (+/-8 contre +/-4)
;     pour un point d'ancrage plus haut : la colonne est franchement plus etalee.
;
;  Meme couleur qu'objectShine, au GlowFilter pres (alpha 1 ici) : les deux
;  partagent la variante $PAL_VAR_ILLUM_DOT.
; -------------------------------------------------------------------------------------
Global Const $CFG_SHINE_COUNT      = 20     ; for(i in 0...20)
Global Const $CFG_SHINE_SPREAD_X   = 8      ; rnd(0,8,true) - SIGNE
Global Const $CFG_SHINE_OFFSET_Y   = 24     ; iso.sprite.y + 24 - vise les pieds
Global Const $CFG_SHINE_SPREAD_Y   = 10     ; rnd(0,10) - SOUSTRAIT (vers le haut)
Global Const $CFG_SHINE_BOX_WIDTH  = 1      ; drawBox(1, 1, ...)
Global Const $CFG_SHINE_BOX_HEIGHT = 1
Global Const $CFG_SHINE_ALPHA_MIN  = 0.5    ; rnd(0.5, 1) - alpha du remplissage
Global Const $CFG_SHINE_ALPHA_MAX  = 1
Global Const $CFG_SHINE_DELAY_RND  = 10     ; delay = rnd(0,10)
Global Const $CFG_SHINE_SPEED_MIN  = 0.2    ; dy = -rnd(0.2, 0.7)
Global Const $CFG_SHINE_SPEED_MAX  = 0.7
Global Const $CFG_SHINE_LIFE_MIN   = 10     ; life = irnd(10,30)
Global Const $CFG_SHINE_LIFE_MAX   = 30

; -------------------------------------------------------------------------------------
;  SHINEMC - transcription LITTERALE de Fx.hx : Fx.shineMC(mc, x, y, col, n)
;
;    var col = Color.saturationInt(col,0.5);
;    for(i in 0...n) {
;        var p = new Particle(x + rnd(0,6,true), y + rnd(0,5));
;        p.drawBox(1,1, Color.lighten( col ,0.3 ), rnd(0.5, 1));
;        p.reset();
;        p.delay = i*2;
;        p.alpha = 0;
;        p.da = 0.1;
;        p.dy = -rnd(0.2, 0.7);
;        p.gx = rnd(0, 0.05);
;        p.life = irnd(10,30);
;        p.filters = [ new GlowFilter(col, 1, 8,8, 5) ];
;        registerInto(mc, p);
;    }
;
;  La variante "interface" de la famille : ses deux sites d'appel (Manager.hx:4930 et
;  4939) la posent sur la jauge du HUD, pas sur un personnage - d'ou les coordonnees
;  libres et le conteneur d'accueil explicite. Quatre traits la distinguent des deux
;  autres :
;
;   - delay = i*2, SANS aleatoire : les n points s'allument un par un a intervalle
;     regulier. C'est le seul de la famille a faire un balayage plutot qu'un
;     scintillement - a 10 points, 20 frames Flash, soit ~0.7 s.
;   - alpha part de 0 avec da = 0.1 : 10 frames pour saturer, la vie MINIMALE. Comme
;     dans godLight, une partie des points meurt avant la pleine opacite.
;   - gx = rnd(0, 0.05) est tire PAR POINT et n'est jamais amorti (pas de friction) :
;     chaque point derive vers la droite en courbe, mais d'une quantite differente,
;     donc l'ensemble s'evase. illuminate, seul autre effet porte a utiliser gx, le
;     fixe a 0.02 pour tout le lot : la derive y est parallele, ici elle s'ouvre.
;     Le tirage n'est PAS signe : la derive va toujours vers la droite.
;   - la dispersion en Y est ADDITIVE (rnd(0,5), vers le bas) alors qu'objectShine et
;     shine la soustraient. Les points naissent donc SOUS le point d'ancrage.
;   - la boite est lighten(col, 0.3) et le halo est col NU (le saturationInt seul) :
;     un point sombre sous un halo plus vif, l'inverse exact des deux autres. D'ou la
;     variante $PAL_VAR_SHINE_MC.
;
;  ECART ASSUME : le parametre `mc` disparait. registerInto(mc, p) place la particule
;  dans un conteneur d'affichage donne au lieu du calque d'effets global ; le moteur
;  n'a qu'un seul calque et un blend global, il n'y a rien a router. Les deux sites
;  d'appel visent le HUD, que la demo n'a pas de toute facon.
;
;  ECART ASSUME : le GlowFilter est a blur 8,8 strength 5, la passe LARGE du glow
;  global ($CFG_GLOW_RADIUS_2 = 8) : le rayon tombe juste, la force non - elle est
;  commune a tous les effets. C'est le seul de la famille a viser le halo large ; les
;  deux autres sont a 4,4, entre les deux rayons du moteur.
;
;  Le defaut de n est mis a 10, la valeur des deux sites d'appel.
; -------------------------------------------------------------------------------------
Global Const $CFG_SHINEMC_COUNT       = 10     ; n = 10 aux deux sites d'appel du jeu
Global Const $CFG_SHINEMC_SPREAD_X    = 6      ; rnd(0,6,true) - SIGNE
Global Const $CFG_SHINEMC_SPREAD_Y    = 5      ; rnd(0,5) - ADDITIF (vers le bas)
Global Const $CFG_SHINEMC_BOX_WIDTH   = 1      ; drawBox(1, 1, ...)
Global Const $CFG_SHINEMC_BOX_HEIGHT  = 1
Global Const $CFG_SHINEMC_ALPHA_MIN   = 0.5    ; rnd(0.5, 1) - alpha du remplissage
Global Const $CFG_SHINEMC_ALPHA_MAX   = 1
Global Const $CFG_SHINEMC_DELAY_STEP  = 2      ; delay = i*2 - aucun aleatoire
Global Const $CFG_SHINEMC_DA          = 0.1    ; p.alpha = 0 ; p.da = 0.1
Global Const $CFG_SHINEMC_SPEED_MIN   = 0.2    ; dy = -rnd(0.2, 0.7)
Global Const $CFG_SHINEMC_SPEED_MAX   = 0.7
Global Const $CFG_SHINEMC_GRAVITY_X   = 0.05   ; gx = rnd(0, 0.05) - tire PAR point
Global Const $CFG_SHINEMC_LIFE_MIN    = 10     ; life = irnd(10,30)
Global Const $CFG_SHINEMC_LIFE_MAX    = 30
Global Const $CFG_SHINEMC_LIGHTEN     = 0.3    ; Color.lighten(col, 0.3) - le point

; -------------------------------------------------------------------------------------
;  COLUMN - transcription LITTERALE de Fx.hx : Fx.column(x, y1, y2, col)
;
;    var n = 0;
;    var y = y2;
;    while( y>=y1 ) {
;        // smoke
;        back();
;        for(i in 0...20) {
;            var pt = Iso.isoToScreenStatic(x,y);
;            var p = new Particle(pt.x + rnd(0,8,true), pt.y + 24 - rnd(0,4));
;            p.reset();
;            p.drawBox(irnd(2,5),irnd(2,5), 0x171C20, rnd(0.4, 0.9));
;            p.gx = 0.03;
;            p.dr = rnd(5,20,true);
;            p.dy = -rnd(0.3, 0.4);
;            p.delay = n*1 + rnd(0,15);
;            p.life = irnd(0,16);
;            p.filters = [ new flash.filters.BlurFilter(4,4) ];
;            register(p, BlendMode.NORMAL);
;        }
;        front();
;        // fire
;        for(i in 0...10) {
;            var pt = Iso.isoToScreenStatic(x,y);
;            var p = new Particle(pt.x + rnd(0,8,true), pt.y + 24 - rnd(0,8));
;            p.reset();
;            p.drawBox(1,irnd(1,8), col);
;            p.dy = -rnd(0.5, 5);
;            p.frictY = 0.9;
;            p.delay = n*1 + rnd(0,5);
;            p.life = irnd(0,16);
;            p.filters = [ new flash.filters.GlowFilter(Color.lighten(col,0.3),1, 4,4, 2) ];
;            register(p);
;        }
;        n++;
;        y--;
;    }
;
;  Une colonne de feu qui court le long d'une RANGEE de la grille isometrique. Son
;  seul site d'appel (Manager.hx:6643) est la grosse attaque du professeur :
;
;      fx.column(x, 1, teacher.cy-1, a==TAction.BigHardTeach ? 0xFF8000 : 0x00FFFF);
;
;  soit la rangee x, depuis la case juste devant le professeur (y2 = cy-1) jusqu'a la
;  case 1 du fond. Ce qui fait l'effet :
;
;   - C'EST UNE VAGUE, PAS UNE GERBE. La boucle descend y de y2 vers y1 et n compte
;     les cases parcourues ; delay = n*1 retarde donc chaque case d'une frame Flash de
;     plus que la precedente. Le feu part du professeur et FILE vers le fond de la
;     salle, une case par frame. C'est le seul effet porte dont le delai depend d'une
;     coordonnee de scene et non de l'index de particule.
;   - Chaque case avance de (+14, -7) PIXELS ECRAN a l'ecart d'une case en y
;     (isoToScreenStatic(cx,cy) = (185 + cx*14 - cy*14, 30 + cx*7 + cy*7), cf.
;     PORTAGE-FX §10.2) : la colonne monte donc vers la DROITE a l'ecran, elle n'est
;     ni verticale ni horizontale.
;   - DEUX populations par case, et elles ne se ressemblent pas. 20 boites de fumee
;     irnd(2,5) carrees, sombres, en ROTATION, etalees sur rnd(0,15) frames ; puis 10
;     traits verticaux 1 x irnd(1,8) colores, dix fois plus rapides (jusqu'a
;     -5 px/frame contre -0.4) et etales sur rnd(0,5) frames seulement. Le feu jaillit,
;     la fumee traine derriere lui.
;   - dr = rnd(5,20,true) est en DEGRES PAR FRAME (Flash stocke rotation en degres) :
;     la conversion en radians est faite A L'APPEL, pas par frame (PORTAGE-FX §4).
;     Premier effet porte a utiliser dr : le moteur le supportait deja, mais ses cos /
;     sin sont desormais recalcules par frame pour ces particules-la (cf. le bloc
;     "rotation" de Particle_UpdateAndEmit).
;   - life = irnd(0,16) peut valoir ZERO. Une particule nee a life 0 entre directement
;     dans la phase de disparition (alpha -= $CFG_FADE_OUT_SPEED par frame) : elle vit
;     donc quand meme 10 frames, mais en s'effacant du premier instant. C'est voulu -
;     c'est ce qui donne la frange de fumee a peine visible sur les bords.
;   - la fumee derive avec gx = 0.03 JAMAIS amorti (reset() met les frictions a 1),
;     comme les poussieres d'illuminate mais 50 % plus fort.
;
;  ECART ASSUME : la couleur de la fumee est FIXE (0x171C20) dans le Haxe, elle ne
;  derive pas de col. Sa variante de palette ($PAL_VAR_COLUMN_SMOKE) porte donc la
;  meme couleur pour les quatre entrees de la palette, et la touche num + ne la change
;  pas. C'est fidele, mais avec une consequence visuelle : 0x171C20 est un gris tres
;  sombre, pense pour etre pose EN BLEND NORMAL sur un decor eclaire. Sur le fond noir
;  de la demo et en additif, la fumee est a la limite du visible. Ne pas l'eclaircir
;  pour "corriger" : c'est le fond qui manque, pas la couleur.
;
;  ECART ASSUME : back() / front(). Le Haxe pose la fumee sur le calque DP_BG_FX et le
;  feu sur DP_FX, donc la fumee est DERRIERE. Le moteur n'a qu'un calque et les
;  particules sont dessinees dans l'ordre d'emission : la fumee etant emise en
;  premier, l'ordre se trouve conserve, mais par accident et non par construction.
;
;  ECART ASSUME : le BlurFilter(4,4) par particule de la fumee n'a pas d'equivalent
;  (PORTAGE-FX §9). Les boites de fumee ont donc une arete nette que Flash n'a pas.
;
;  Le nombre de cases est un parametre ($CFG_COLUMN_CELLS) : le y2 du jeu depend de la
;  position du professeur et son y1 vaut 1, ce qui donne teacher.cy-1 cases. Const.RHEI
;  valant -1 a la compilation (il est pose a l'execution, cf. PORTAGE-FX §10.4), la
;  valeur exacte du jeu n'est pas dans les sources : 6 cases est un ordre de grandeur
;  plausible pour une salle de classe, et cela reste lisible dans une scene de 640x360.
; -------------------------------------------------------------------------------------
Global Const $CFG_COLUMN_CELLS       = 6      ; cases parcourues (y2 - y1 + 1 dans le jeu)
; Pas d'une case en y, en pixels ecran : isoToScreenStatic(cx, cy-1) - isoToScreenStatic(cx, cy).
Global Const $CFG_COLUMN_STEP_X      = 14     ; -cy*14 : y decroit -> x augmente
Global Const $CFG_COLUMN_STEP_Y      = -7     ; +cy*7  : y decroit -> y diminue
Global Const $CFG_COLUMN_OFFSET_Y    = 24     ; pt.y + 24 : le sol de la case
Global Const $CFG_COLUMN_DELAY_STEP  = 1      ; delay = n*1 - une frame par case
Global Const $CFG_COLUMN_LIFE_MAX    = 16     ; life = irnd(0,16) - le minimum est 0
; --- la fumee (20 boites sombres en rotation, calque du fond) ---
Global Const $CFG_COLUMN_SMOKE_COUNT     = 20   ; for(i in 0...20)
Global Const $CFG_COLUMN_SMOKE_SPREAD_X  = 8    ; rnd(0,8,true) - SIGNE
Global Const $CFG_COLUMN_SMOKE_SPREAD_Y  = 4    ; rnd(0,4) - SOUSTRAIT
Global Const $CFG_COLUMN_SMOKE_SIZE_MIN  = 2    ; drawBox(irnd(2,5), irnd(2,5), ...)
Global Const $CFG_COLUMN_SMOKE_SIZE_MAX  = 5
Global Const $CFG_COLUMN_SMOKE_COLOR     = 0x171C20 ; couleur FIXE, independante de col
Global Const $CFG_COLUMN_SMOKE_ALPHA_MIN = 0.4  ; rnd(0.4, 0.9) - alpha du remplissage
Global Const $CFG_COLUMN_SMOKE_ALPHA_MAX = 0.9
Global Const $CFG_COLUMN_SMOKE_GRAVITY_X = 0.03 ; gx = 0.03 - derive jamais amortie
Global Const $CFG_COLUMN_SMOKE_SPIN_MIN  = 5    ; dr = rnd(5,20,true) - DEGRES / frame
Global Const $CFG_COLUMN_SMOKE_SPIN_MAX  = 20
Global Const $CFG_COLUMN_SMOKE_SPEED_MIN = 0.3  ; dy = -rnd(0.3, 0.4)
Global Const $CFG_COLUMN_SMOKE_SPEED_MAX = 0.4
Global Const $CFG_COLUMN_SMOKE_DELAY_RND = 15   ; delay = n + rnd(0,15)
; --- le feu (10 traits verticaux colores, calque de devant) ---
Global Const $CFG_COLUMN_FIRE_COUNT      = 10   ; for(i in 0...10)
Global Const $CFG_COLUMN_FIRE_SPREAD_X   = 8    ; rnd(0,8,true) - SIGNE
Global Const $CFG_COLUMN_FIRE_SPREAD_Y   = 8    ; rnd(0,8) - SOUSTRAIT
Global Const $CFG_COLUMN_FIRE_BOX_WIDTH  = 1    ; drawBox(1, irnd(1,8), col)
Global Const $CFG_COLUMN_FIRE_HEIGHT_MIN = 1
Global Const $CFG_COLUMN_FIRE_HEIGHT_MAX = 8
Global Const $CFG_COLUMN_FIRE_SPEED_MIN  = 0.5  ; dy = -rnd(0.5, 5)
Global Const $CFG_COLUMN_FIRE_SPEED_MAX  = 5
Global Const $CFG_COLUMN_FIRE_FRICTION_Y = 0.9  ; frictY = 0.9 (frictX reste a 1)
Global Const $CFG_COLUMN_FIRE_DELAY_RND  = 5    ; delay = n + rnd(0,5)
Global Const $CFG_COLUMN_FIRE_LIGHTEN    = 0.3  ; Color.lighten(col, 0.3) - son halo

; -------------------------------------------------------------------------------------
;  BUFF - transcription LITTERALE de Fx.hx : Fx.buff(iso)
;
;    var pt = iso.getHead();
;    for(i in 0...2) {
;        var dist = rnd(5,10);
;        var p = new Particle(pt.x+rnd(6,8,true), pt.y+rnd(0,12,true));
;        p.drawBox(1,1, 0xFFFF80, rnd(0.6,1));
;        p.dx = rnd(0.1, 0.3, true);
;        p.dy = rnd(0.1, 0.3, true);
;        p.frictX = 1;
;        p.frictY = 1;
;        p.life = rnd(5, 15);
;        p.alpha = 0;
;        p.da = 0.1;
;        p.filters = [ new flash.filters.GlowFilter(0xFFCC00,0.7, 4,4, 8) ];
;        register(p);
;    }
;    iso.sprite.filters = [
;        new flash.filters.GlowFilter(0xFFFF80,0.5, 2,2, 4),
;        new flash.filters.GlowFilter(0xFFBE37,0.5, 8,8, 2),
;    ];
;
;  Deux etincelles jaune pale autour de la tete d'un personnage "buffe". Comme
;  objectShine, il ne se juge pas sur un appel isole : son site d'appel
;  (iso/Teacher.hx:477) le rejoue UNE FRAME SUR QUATRE tant que l'etat dure,
;
;      if( buffed && man.time%4==0 ) man.fx.buff(this);
;
;  soit ~15 points par seconde en regime permanent. Dans la demo, c'est le clic
;  MAINTENU qui donne ce regime.
;
;  Ce que la fonction cache, et qui ne se lit nulle part dans ses onze lignes :
;
;   - ELLE N'APPELLE PAS reset(), et ca ne change RIEN. Le constructeur de
;     mt.deepnight.Particle tire une gravite (gy = 0.4 + Std.random(4)/10) puis
;     l'ecrase lui-meme : sa derniere ligne fait `if( AUTO_RESET_SETTINGS ) reset();`,
;     et le drapeau vaut true partout dans le jeu (PORTAGE-FX §4). Les etincelles
;     naissent donc a gy = 0 et ne TOMBENT PAS : leur seul mouvement est le dy de
;     +/-0.3 du source, non amorti (frictX = frictY = 1 poses explicitement), soit une
;     derive rectiligne a hauteur de tete jusqu'a la mort de la particule.
;   - `dist` est tire puis JAMAIS UTILISE. Le tirage est conserve dans le portage
;     (l'ordre des tirages doit rester comparable ligne a ligne), avec le meme sort :
;     rien n'en est fait.
;   - la dispersion en X est rnd(6,8,true), un signe applique a un intervalle qui ne
;     contient PAS zero : les points naissent a 6-8 px a gauche OU a droite de la tete,
;     jamais dessus. Deux petits paquets lateraux, pas un nuage centre.
;   - dx ET dy sont signes : la derive initiale part dans un des quatre quadrants.
;   - alpha part de 0 avec da = 0.1 (10 frames pour saturer) pour une vie rnd(5,15) :
;     la moitie des etincelles meurt avant la pleine opacite.
;
;  ECART ASSUME : le GlowFilter pose sur le SPRITE du personnage (les deux dernieres
;  lignes) n'a aucun equivalent. Le moteur n'eclaire que des particules ; il n'y a pas
;  de sprite a border d'un halo. C'est la moitie visuelle de l'effet dans le jeu - le
;  personnage lui-meme s'allume - et elle est simplement absente ici. La brique
;  manquante n'est pas un filtre par particule mais un filtre sur un OBJET DE SCENE,
;  ce que le moteur n'a pas du tout.
;
;  ECART ASSUME : les deux couleurs sont FIXES dans le Haxe (buff n'a meme pas de
;  parametre col). Comme pour la fumee de column, la variante $PAL_VAR_BUFF porte donc
;  la meme paire pour les quatre entrees de la palette et la touche num + ne l'affecte pas.
; -------------------------------------------------------------------------------------
Global Const $CFG_BUFF_COUNT       = 2        ; for(i in 0...2)
Global Const $CFG_BUFF_DIST_MIN    = 5        ; var dist = rnd(5,10) - TIRAGE MORT
Global Const $CFG_BUFF_DIST_MAX    = 10
Global Const $CFG_BUFF_SPREAD_X_MIN = 6       ; rnd(6,8,true) - SIGNE, sans le zero
Global Const $CFG_BUFF_SPREAD_X_MAX = 8
Global Const $CFG_BUFF_SPREAD_Y    = 12       ; rnd(0,12,true) - SIGNE
Global Const $CFG_BUFF_BOX_WIDTH   = 1        ; drawBox(1, 1, ...)
Global Const $CFG_BUFF_BOX_HEIGHT  = 1
Global Const $CFG_BUFF_CORE_COLOR  = 0xFFFF80 ; couleur FIXE de la boite
Global Const $CFG_BUFF_GLOW_COLOR  = 0xFFCC00 ; couleur FIXE du GlowFilter
Global Const $CFG_BUFF_ALPHA_MIN   = 0.6      ; rnd(0.6, 1) - alpha du remplissage
Global Const $CFG_BUFF_ALPHA_MAX   = 1
Global Const $CFG_BUFF_SPEED_MIN   = 0.1      ; dx = dy = rnd(0.1, 0.3, true)
Global Const $CFG_BUFF_SPEED_MAX   = 0.3
Global Const $CFG_BUFF_DA          = 0.1      ; p.alpha = 0 ; p.da = 0.1
Global Const $CFG_BUFF_LIFE_MIN    = 5        ; life = rnd(5, 15)
Global Const $CFG_BUFF_LIFE_MAX    = 15

; -------------------------------------------------------------------------------------
;  SURPRISE - transcription LITTERALE de Fx.hx : Fx.surprise(iso, ?col=0xFFFFFF)
;
;    for( i in 0...5 ) {
;        var a = -50 - i*30;
;        var ar = rad(a);
;        var p = new Particle(iso.sprite.x + Math.cos(ar)*5,
;                             iso.sprite.y + Math.sin(ar)*5 + iso.headY);
;        p.drawBox(irnd(3,5),1, col);
;        p.reset();
;        p.life = 5;
;        p.moveAng(ar, rnd(2,3));
;        p.frictX = p.frictY = 0.7;
;        p.rotation = a;
;        p.filters = [ new flash.filters.GlowFilter(col,0.7, 4,4, 1) ];
;        register(p);
;    }
;
;  Le "!" de bande dessinee : cinq traits qui jaillissent au-dessus de la tete. De loin
;  l'effet le plus appele du jeu (une trentaine de sites, cf. Manager.hx, et le chien
;  qui aboie dans iso/h/Dog.hx:14).
;
;   - les cinq angles sont FIXES : -50, -80, -110, -140, -170 degres. En coordonnees
;     ecran (y vers le bas) les negatifs pointent vers le HAUT : l'eventail balaye 120
;     degres, du haut-droite au haut-gauche. Ce n'est pas un cercle et il n'y a aucun
;     aleatoire dans la direction - seuls la longueur du trait et sa vitesse sont
;     tires au sort.
;   - LA PARTICULE NAIT A 5 PX DU CENTRE, dans sa propre direction, et part vers
;     l'exterieur : le trait demarre deja decolle de la tete, contrairement a
;     l'explosion qui nait a l'OPPOSE de sa direction et traverse le centre.
;   - life = 5 avec frictX = frictY = 0.7 : c'est l'effet le plus BREF des portes.
;     Une vitesse de 2 a 3 amortie a 0.7 parcourt 2.3 a 3.5 px en tout - le trait ne
;     se deplace presque pas, il apparait et s'eteint sur place en ~0.5 s (5 frames de
;     vie + 10 de disparition).
;   - la boite fait irnd(3,5) x 1, couchee dans son sens de deplacement (rotation = a) :
;     ce sont des traits radiaux courts, comme ceux de l'explosion.
;   - la couleur porte la BOITE et le GlowFilter la reprend TELLE QUELLE, sans aucune
;     derivee : d'ou la variante $PAL_VAR_SURPRISE (coeur = halo = col), que risingDots
;     et rainLines partagent.
;
;  DEUX conversions degres -> radians, et elles ne sont pas identiques : le Haxe
;  calcule sa direction par rad(a) = a*3.1416/180 (Lib.hx:268) mais pose rotation = a,
;  que Flash convertit exactement. L'ecart est de 0.005 %, invisible, mais les deux
;  sont conserves tels quels - $UTIL_LIB_RAD pour la direction, $UTIL_DEG_TO_RAD pour
;  l'orientation de la boite.
;
;  ECART ASSUME : iso.headY, ajoute au y de naissance, depend du type de personnage
;  (0 par defaut, 12 pour un Student, 24 pour le chien qui fait headY += 12 par-dessus
;  celui d'un Student). Il disparait de la signature : l'appelant fournit un point deja
;  resolu, comme pour tous les autres emetteurs.
; -------------------------------------------------------------------------------------
Global Const $CFG_SURPRISE_COUNT      = 5     ; for(i in 0...5)
Global Const $CFG_SURPRISE_ANGLE_BASE = -50   ; a = -50 - i*30 (degres)
Global Const $CFG_SURPRISE_ANGLE_STEP = -30
Global Const $CFG_SURPRISE_BIRTH_DIST = 5     ; naissance a cos(ar)*5, sin(ar)*5
Global Const $CFG_SURPRISE_SIZE_MIN   = 3     ; drawBox(irnd(3,5), 1, col)
Global Const $CFG_SURPRISE_SIZE_MAX   = 5
Global Const $CFG_SURPRISE_BOX_HEIGHT = 1
Global Const $CFG_SURPRISE_LIFE       = 5     ; life = 5 - fixe
Global Const $CFG_SURPRISE_SPEED_MIN  = 2     ; moveAng(ar, rnd(2,3))
Global Const $CFG_SURPRISE_SPEED_MAX  = 3
Global Const $CFG_SURPRISE_FRICTION   = 0.7   ; frictX = frictY = 0.7

; -------------------------------------------------------------------------------------
;  RISINGDOTS - transcription LITTERALE de Fx.hx : Fx.risingDots(x, y, col)
;
;    var n = 20;
;    for(i in 0...n) {
;        var p = new Particle(x + rnd(0,3,true), y - rnd(0,4));
;        p.drawBox(1,1, col, rnd(0.5,1));
;        p.reset();
;        p.gy = -rnd(0.03, 0.035);
;        p.dy = -rnd(1,3);
;        p.alpha = 0;
;        p.da = 0.1;
;        p.frictY = 0.85;
;        p.delay = i*1.2 + rnd(0,3);
;        p.life = rnd(15,30);
;        p.filters = [ new flash.filters.GlowFilter(col,1, 4,4, 4) ];
;        register(p);
;    }
;
;  Une colonne etroite de points qui montent en continu. Ses sites d'appel
;  (Manager.hx:6226 et 6229) la posent en coordonnees ECRAN deja resolues, comme
;  shineMC : c'est le deuxieme effet porte a ne pas partir d'un point d'ancrage de
;  personnage.
;
;  Le mouvement est le point interessant - c'est le seul effet porte dont la vitesse
;  converge vers une valeur non nulle :
;
;   - gy est NEGATIF (-rnd(0.03,0.035)) : la "gravite" pousse vers le HAUT. Combinee a
;     frictY = 0.85 elle ne diverge pas, elle tend vers un point fixe :
;         dy* = gy*f/(1-f) = -0.0325*0.85/0.15 ~ -0.18 px/frame.
;     Le dy initial de -1 a -3 est donc une IMPULSION, amortie en ~15 frames (0.85^15
;     ~ 0.09), apres quoi le point continue de monter indefiniment a vitesse constante
;     et lente. Un point parcourt une dizaine de pixels dans son elan, puis deux a cinq
;     de plus au rythme regulier - d'ou l'impression de colonne qui s'etire.
;     Retirer gy ou la friction casse les deux moitiees du mouvement.
;   - delay = i*1.2 + rnd(0,3) : les 20 points s'allument sur 24 frames Flash (~0.8 s),
;     avec un pas FRACTIONNAIRE. Le moteur stocke le delai en frames flottantes, il n'y
;     a rien a arrondir.
;   - alpha part de 0 avec da = 0.1 pour une vie de rnd(15,30) : ici la vie minimale
;     laisse largement le temps de saturer, contrairement a godLight ou shineMC.
;   - la dispersion en X est minuscule (rnd(0,3,true), soit +/-3) : la colonne est
;     etroite, ce qui la distingue des semis de la famille shine.
;
;  Couleur : boite = col et GlowFilter = col, sans aucune derivee. Variante
;  $PAL_VAR_SURPRISE, partagee avec surprise et rainLines.
; -------------------------------------------------------------------------------------
Global Const $CFG_RISINGDOTS_COUNT       = 20   ; var n = 20
Global Const $CFG_RISINGDOTS_SPREAD_X    = 3    ; rnd(0,3,true) - SIGNE
Global Const $CFG_RISINGDOTS_SPREAD_Y    = 4    ; rnd(0,4) - SOUSTRAIT
Global Const $CFG_RISINGDOTS_BOX_WIDTH   = 1    ; drawBox(1, 1, col, ...)
Global Const $CFG_RISINGDOTS_BOX_HEIGHT  = 1
Global Const $CFG_RISINGDOTS_ALPHA_MIN   = 0.5  ; rnd(0.5, 1) - alpha du remplissage
Global Const $CFG_RISINGDOTS_ALPHA_MAX   = 1
Global Const $CFG_RISINGDOTS_GRAVITY_MIN = 0.03 ; gy = -rnd(0.03, 0.035) - vers le HAUT
Global Const $CFG_RISINGDOTS_GRAVITY_MAX = 0.035
Global Const $CFG_RISINGDOTS_SPEED_MIN   = 1    ; dy = -rnd(1,3)
Global Const $CFG_RISINGDOTS_SPEED_MAX   = 3
Global Const $CFG_RISINGDOTS_DA          = 0.1  ; p.alpha = 0 ; p.da = 0.1
Global Const $CFG_RISINGDOTS_FRICTION_Y  = 0.85 ; frictY = 0.85 (frictX reste a 1)
Global Const $CFG_RISINGDOTS_DELAY_STEP  = 1.2  ; delay = i*1.2 + rnd(0,3)
Global Const $CFG_RISINGDOTS_DELAY_RND   = 3
Global Const $CFG_RISINGDOTS_LIFE_MIN    = 15   ; life = rnd(15,30)
Global Const $CFG_RISINGDOTS_LIFE_MAX    = 30

; -------------------------------------------------------------------------------------
;  RAINLINES - transcription LITTERALE de Fx.hx : Fx.rainLines(iso, col)
;
;    var n = 40;
;    var pt = iso.getHead();
;    for(i in 0...n) {
;        var p = new Particle(pt.x + rnd(0,8,true), pt.y - 18 - rnd(0,6));
;        p.drawBox(1,rnd(3,8), col, rnd(0.5,1));
;        p.reset();
;        p.dy = rnd(1,2);
;        //p.gy = rnd(0.02, 0.025);
;        p.alpha = 0;
;        p.da = 0.1;
;        p.delay = i*1.2 + rnd(0,4);
;        p.life = 10;
;        p.filters = [ new flash.filters.GlowFilter(col,1, 4,4, 2) ];
;        register(p);
;    }
;
;  Une averse de traits verticaux au-dessus d'un personnage. Son site d'appel
;  (Manager.hx:6729) la joue sur chaque eleve affecte par le grand nettoyage.
;
;   - C'EST LA VARIANTE NON REBONDISSANTE DE rainDots, et c'est ce qui la rend portable
;     des maintenant : la ligne gy est COMMENTEE dans le source, il n'y a donc ni
;     gravite ni sol a heurter (groundY / bounce sont l'une des briques manquantes,
;     PORTAGE-FX §5). Les traits tombent a vitesse CONSTANTE, rnd(1,2) px/frame, sans
;     friction (reset() met 1). Sur life = 10 puis 10 frames de disparition, un trait
;     descend de 20 a 40 px, guere plus que sa propre hauteur multipliee par cinq.
;   - la hauteur de la boite est rnd(3,8), un tirage FLOTTANT et non un irnd : les 40
;     traits n'ont pas de longueur entiere, et le rendu en quadrilateres flottants
;     restitue cette fraction telle quelle.
;   - delay = i*1.2 + rnd(0,4) : 48 frames Flash pour poser les 40 traits (~1.6 s), une
;     duree six fois superieure a la vie d'un trait. L'averse n'apparait donc JAMAIS
;     d'un bloc - il n'y a qu'une trentaine de traits vivants a la fois, et c'est le
;     flux qui se lit, pas le nombre.
;   - la naissance est haute et resserree : pt.y - 18 - rnd(0,6) place les traits
;     nettement AU-DESSUS de la tete, dans une bande de 6 px, pour une dispersion en X
;     de +/-8 seulement.
;   - alpha part de 0 avec da = 0.1 pour une vie de 10 : un trait atteint tout juste sa
;     pleine opacite au moment ou sa vie s'epuise. Chaque trait est donc en fondu
;     entrant sur toute sa vie, puis en fondu sortant - il n'est jamais franc.
;
;  Couleur : boite = col, GlowFilter = col. Variante $PAL_VAR_SURPRISE, la meme que
;  surprise et risingDots.
; -------------------------------------------------------------------------------------
Global Const $CFG_RAINLINES_COUNT      = 40   ; var n = 40
Global Const $CFG_RAINLINES_SPREAD_X   = 8    ; rnd(0,8,true) - SIGNE
Global Const $CFG_RAINLINES_OFFSET_Y   = -18  ; pt.y - 18 : bien au-dessus de la tete
Global Const $CFG_RAINLINES_SPREAD_Y   = 6    ; rnd(0,6) - SOUSTRAIT
Global Const $CFG_RAINLINES_BOX_WIDTH  = 1    ; drawBox(1, rnd(3,8), col, ...)
Global Const $CFG_RAINLINES_HEIGHT_MIN = 3    ; tirage FLOTTANT, pas un irnd
Global Const $CFG_RAINLINES_HEIGHT_MAX = 8
Global Const $CFG_RAINLINES_ALPHA_MIN  = 0.5  ; rnd(0.5, 1) - alpha du remplissage
Global Const $CFG_RAINLINES_ALPHA_MAX  = 1
Global Const $CFG_RAINLINES_SPEED_MIN  = 1    ; dy = rnd(1,2) - vers le BAS
Global Const $CFG_RAINLINES_SPEED_MAX  = 2
Global Const $CFG_RAINLINES_DA         = 0.1  ; p.alpha = 0 ; p.da = 0.1
Global Const $CFG_RAINLINES_DELAY_STEP = 1.2  ; delay = i*1.2 + rnd(0,4)
Global Const $CFG_RAINLINES_DELAY_RND  = 4
Global Const $CFG_RAINLINES_LIFE       = 10   ; life = 10 - fixe

; -------------------------------------------------------------------------------------
;  SCOOTERSMOKE - transcription LITTERALE de Fx.hx :
;  Fx.scooterSmoke(x, y, ?col=0xE3DEDB, ?scale=1.0)
;
;    init();
;    front();
;    var n = 2;
;    for(i in 0...n) {
;        var p = new Particle(x+rnd(0,5,true), y+rnd(0,1,true));
;        p.reset();
;        var w = rnd(1,5);
;        p.drawBox(w,w, col, rnd(0.3, 0.7));
;        p.filters = [ new flash.filters.BlurFilter(2,2) ];
;        p.delay = rnd(0, n*0.8);
;        p.life = rnd(20,30);
;        p.dx = rnd(0, 0.3);
;        p.scaleX = p.scaleY = scale;
;        p.gx = 0.1*rnd(0.005, 0.010);
;        p.gy = -rnd(0.008, 0.020);
;        register(p, BlendMode.NORMAL);
;    }
;
;  Deux bouffees de fumee par appel, pour le scooter du jeu : c'est un REGIME, pas une
;  gerbe. Comme objectShine et buff, l'effet ne se juge qu'au clic maintenu.
;
;   - la boite est CARREE : un seul tirage w = rnd(1,5) sert aux deux cotes.
;   - gy est NEGATIF (la fumee monte) mais SANS friction, contrairement a risingDots :
;     rien ne borne la vitesse, elle croit lineairement. A -0.014 par frame sur une vie
;     de 20 a 30 frames plus 10 frames de disparition, la bouffee ne s'eleve que d'une
;     demi-douzaine de pixels en tout.
;   - dx = rnd(0, 0.3) est NON signe : toutes les bouffees partent vers la droite, et
;     comme la vitesse n'est pas amortie non plus, cette derive (jusqu'a 9 px sur la
;     vie de la particule) DOMINE la montee. Le panache part de cote, pas en haut.
;   - gx = 0.1*rnd(0.005, 0.010), soit 0.0005 a 0.001 : vingt fois plus faible que gy,
;     donc moins d'un pixel sur toute la vie. Le facteur 0.1 est conserve tel quel,
;     comme le source l'ecrit.
;   - delay = rnd(0, n*0.8) depend du COMPTE et non de l'indice : les deux bouffees
;     s'etalent sur 1.6 frame. Le facteur reste une constante, donc ouvrir $iCount
;     etale l'emission d'autant - c'est le comportement du source.
;   - `scale` fixe scaleX et scaleY UNE fois et ne les anime jamais (ni ds ni dsx/dsy) :
;     ce n'est donc pas la brique "animation d'echelle" qui manque au moteur, juste un
;     facteur applique a la boite au moment de l'emission.
;
;  Couleur : la boite porte col et le seul filtre est un BlurFilter, qui n'a pas de
;  teinte propre - le halo est donc la boite floutee, de la meme couleur. C'est la
;  variante $PAL_VAR_SURPRISE (coeur = halo = col), partagee avec surprise, risingDots,
;  rainLines, charge, chargeGround (colonne) et cloud.
;
;  ECART ASSUME : le BlurFilter(2,2) par particule. Le glow global (rayon 2) rend un
;  halo comparable, mais la particule Flash n'a AUCUN coeur net alors que le portage en
;  garde un - meme ecart que sur airWave et sur la fumee de column.
; -------------------------------------------------------------------------------------
Global Const $CFG_SCOOTERSMOKE_COUNT       = 2      ; var n = 2
Global Const $CFG_SCOOTERSMOKE_SPREAD_X    = 5      ; rnd(0,5,true) - SIGNE
Global Const $CFG_SCOOTERSMOKE_SPREAD_Y    = 1      ; rnd(0,1,true) - SIGNE
Global Const $CFG_SCOOTERSMOKE_SIZE_MIN    = 1      ; w = rnd(1,5), boite CARREE w x w
Global Const $CFG_SCOOTERSMOKE_SIZE_MAX    = 5
Global Const $CFG_SCOOTERSMOKE_ALPHA_MIN   = 0.3    ; rnd(0.3, 0.7) - alpha du remplissage
Global Const $CFG_SCOOTERSMOKE_ALPHA_MAX   = 0.7
Global Const $CFG_SCOOTERSMOKE_DELAY_FACTOR = 0.8   ; delay = rnd(0, n*0.8) - suit le COMPTE
Global Const $CFG_SCOOTERSMOKE_LIFE_MIN    = 20     ; life = rnd(20,30)
Global Const $CFG_SCOOTERSMOKE_LIFE_MAX    = 30
Global Const $CFG_SCOOTERSMOKE_SPEED_X_MAX = 0.3    ; dx = rnd(0, 0.3) - NON signe
Global Const $CFG_SCOOTERSMOKE_GX_FACTOR   = 0.1    ; gx = 0.1*rnd(0.005, 0.010)
Global Const $CFG_SCOOTERSMOKE_GX_MIN      = 0.005
Global Const $CFG_SCOOTERSMOKE_GX_MAX      = 0.010
Global Const $CFG_SCOOTERSMOKE_GY_MIN      = 0.008  ; gy = -rnd(0.008, 0.020) - vers le HAUT
Global Const $CFG_SCOOTERSMOKE_GY_MAX      = 0.020
Global Const $CFG_SCOOTERSMOKE_SCALE       = 1.0    ; ?scale=1.0 - facteur sur la boite

; -------------------------------------------------------------------------------------
;  DUSTGROUND - transcription LITTERALE de Fx.hx : Fx.dustGround(x, y, ?n=4)
;
;    init();
;    back();
;    for(i in 0...n) {
;        var p = new Particle(x+rnd(0,5,true), y+rnd(0,1,true));
;        p.reset();
;        var w = rnd(1,3);
;        p.drawBox(w,w, 0xAD9D92, rnd(0.3, 0.7));
;        p.filters = [ new flash.filters.BlurFilter(2,2) ];
;        p.delay = rnd(0, n*0.8);
;        p.life = rnd(20,30);
;        p.dx = rnd(0, 0.3);
;        p.gx = 0.1*rnd(0.005, 0.010);
;        p.gy = -rnd(0.008, 0.020);
;        register(p, BlendMode.MULTIPLY);
;    }
;
;  La JUMELLE de scooterSmoke : meme loi de mouvement au tirage pres, trois seules
;  differences - quatre particules au lieu de deux, une boite plus petite (rnd(1,3)),
;  et une couleur CABLEE que le blend MULTIPLY est cense poser en negatif. Tout ce qui
;  est dit du mouvement dans le pave $CFG_SCOOTERSMOKE_* vaut ici.
;
;  ECART ASSUME, ET IL EST STRUCTUREL : le blend est MULTIPLY, le seul de tout Fx.hx.
;  0xAD9D92 est une poussiere SOMBRE, dont le role est d'ASSOMBRIR le decor qu'elle
;  recouvre - en MULTIPLY, une couleur claire ne fait rien et une couleur sombre creuse.
;  Le moteur ne sait faire que l'equivalent additif sur fond noir (PORTAGE-FX.md §9) et
;  la demo n'a pas de decor a assombrir : la geometrie est donc portee fidelement, mais
;  la poussiere APPARAIT en beige clair la ou Flash la ferait disparaitre dans une
;  ombre. C'est l'effet le plus eloigne de son original parmi tous les portes.
;
;  Couleur : elle ne derive pas de col (dustGround n'a meme pas de parametre col), d'ou
;  la variante $PAL_VAR_DUST, dont les quatre entrees sont identiques - comme
;  $PAL_VAR_COL_SMOKE et $PAL_VAR_BUFF, la touche num + ne la repeint pas.
; -------------------------------------------------------------------------------------
Global Const $CFG_DUSTGROUND_COUNT       = 4        ; ?n=4
Global Const $CFG_DUSTGROUND_SPREAD_X    = 5        ; rnd(0,5,true) - SIGNE
Global Const $CFG_DUSTGROUND_SPREAD_Y    = 1        ; rnd(0,1,true) - SIGNE
Global Const $CFG_DUSTGROUND_SIZE_MIN    = 1        ; w = rnd(1,3), boite CARREE w x w
Global Const $CFG_DUSTGROUND_SIZE_MAX    = 3
Global Const $CFG_DUSTGROUND_COLOR       = 0xAD9D92 ; couleur FIXE, en blend MULTIPLY
Global Const $CFG_DUSTGROUND_ALPHA_MIN   = 0.3      ; rnd(0.3, 0.7) - alpha du remplissage
Global Const $CFG_DUSTGROUND_ALPHA_MAX   = 0.7
Global Const $CFG_DUSTGROUND_DELAY_FACTOR = 0.8     ; delay = rnd(0, n*0.8) - suit le COMPTE
Global Const $CFG_DUSTGROUND_LIFE_MIN    = 20       ; life = rnd(20,30)
Global Const $CFG_DUSTGROUND_LIFE_MAX    = 30
Global Const $CFG_DUSTGROUND_SPEED_X_MAX = 0.3      ; dx = rnd(0, 0.3) - NON signe
Global Const $CFG_DUSTGROUND_GX_FACTOR   = 0.1      ; gx = 0.1*rnd(0.005, 0.010)
Global Const $CFG_DUSTGROUND_GX_MIN      = 0.005
Global Const $CFG_DUSTGROUND_GX_MAX      = 0.010
Global Const $CFG_DUSTGROUND_GY_MIN      = 0.008    ; gy = -rnd(0.008, 0.020) - vers le HAUT
Global Const $CFG_DUSTGROUND_GY_MAX      = 0.020

; -------------------------------------------------------------------------------------
;  CHARGE - transcription LITTERALE de Fx.hx : Fx.charge(iso, col, ?n=30)
;
;    var pt = iso.getBodyCenter();
;    for(i in 0...n) {
;        var a = rnd(0, 6.28);
;        var d = 30;
;        var p = new Particle(pt.x + Math.cos(a)*d, pt.y + Math.sin(a)*d );
;        p.reset();
;        p.drawBox(rnd(3,8), 1, col );
;        p.moveAng(a, -rnd(2.8,3.3));
;        p.rotation = deg(Math.atan2(p.dy,p.dx));
;        p.delay = i+rnd(0,7);
;        p.alpha = 0;
;        p.da = 0.15;
;        p.life = irnd(10,15);
;        p.frictX = p.frictY = 0.92;
;        p.filters = [ new flash.filters.GlowFilter(col,1, 8,8, 4) ];
;        register(p, col==0x0 ? BlendMode.NORMAL : BlendMode.ADD);
;    }
;
;  L'IMPLOSION : trente traits nes sur un cercle de 30 px qui RENTRENT vers le centre.
;  C'est le premier effet porte a mouvement convergent - l'explosion, elle, nait a
;  l'oppose de sa direction et RESSORT apres avoir traverse le centre.
;
;   - la vitesse de moveAng est NEGATIVE (-rnd(2.8,3.3)) : le vecteur est celui de
;     l'angle de naissance, retourne. La particule suit donc exactement son rayon, vers
;     l'interieur.
;   - sous frictX = frictY = 0.92, le trajet total tend vers s*f/(1-f) = 35 px, mais la
;     vie (irnd(10,15) plus 10 frames de disparition) n'en laisse parcourir que ~28 :
;     le trait arrive au centre juste comme il s'eteint. Il ne le traverse jamais.
;   - rotation = deg(atan2(dy,dx)) : la boite est couchee dans son sens de deplacement,
;     donc pointee vers le centre. Comme dx et dy sont deja le vecteur retourne, cet
;     angle vaut a - PI et non a. Le portage passe par Utils_ATan2 plutot que par cette
;     simplification, pour rester lisible ligne a ligne.
;   - delay = i + rnd(0,7) : une frame Flash par particule, donc les trente traits
;     s'allument sur ~37 frames (1.2 s) pour une vie de 10 a 15. Il n'y a jamais plus
;     d'une quinzaine de traits vivants : c'est une aspiration continue, pas une gerbe.
;   - alpha part de 0 avec da = 0.15 (7 frames pour saturer) sur une vie de 10 a 15 : le
;     trait apparait pendant sa premiere moitie de vie.
;
;  Couleur : la boite porte col et le GlowFilter reprend col tel quel, sans derivee -
;  variante $PAL_VAR_SURPRISE, la meme que surprise, risingDots et rainLines.
;
;  ECART ASSUME : le GlowFilter(blur 8, strength 4) par particule est servi par le glow
;  global, dont la passe large fait justement 8 - seul le strength manque.
; -------------------------------------------------------------------------------------
Global Const $CFG_CHARGE_COUNT      = 30     ; ?n=30
Global Const $CFG_CHARGE_RADIUS     = 30     ; var d = 30 - rayon de NAISSANCE
Global Const $CFG_CHARGE_SIZE_MIN   = 3      ; drawBox(rnd(3,8), 1, col) - tirage FLOTTANT
Global Const $CFG_CHARGE_SIZE_MAX   = 8
Global Const $CFG_CHARGE_BOX_HEIGHT = 1
Global Const $CFG_CHARGE_SPEED_MIN  = 2.8    ; moveAng(a, -rnd(2.8,3.3)) - NEGATIVE
Global Const $CFG_CHARGE_SPEED_MAX  = 3.3
Global Const $CFG_CHARGE_DELAY_STEP = 1      ; delay = i + rnd(0,7)
Global Const $CFG_CHARGE_DELAY_RND  = 7
Global Const $CFG_CHARGE_DA         = 0.15   ; p.alpha = 0 ; p.da = 0.15
Global Const $CFG_CHARGE_LIFE_MIN   = 10     ; life = irnd(10,15)
Global Const $CFG_CHARGE_LIFE_MAX   = 15
Global Const $CFG_CHARGE_FRICTION   = 0.92   ; frictX = frictY = 0.92
; Instant ou le DERNIER trait entame son fondu, en ms depuis l'appel : le plus long
; delai possible (n-1 pas plus le tirage maximal) plus la plus longue vie, en frames
; Flash. C'est un PIRE CAS - le dernier trait tire rarement le maximum des deux, son
; fondu commence donc quelques frames plus tot. Derive et non ecrit en dur : regler la
; charge recale tout ce qui attend sa fin (l'eclair d'« Eclair », issue #1053).
Global Const $CFG_CHARGE_LAST_FADE_MS = Round((($CFG_CHARGE_COUNT - 1) * $CFG_CHARGE_DELAY_STEP _
		+ $CFG_CHARGE_DELAY_RND + $CFG_CHARGE_LIFE_MAX) * $CFG_SIM_STEP_MS)   ; 51 frames = 1700 ms

; -------------------------------------------------------------------------------------
;  CHARGEGROUND - transcription LITTERALE de Fx.hx : Fx.chargeGround(iso, col)
;
;    init();
;    // Au sol
;    back();
;    var c = Color.brightnessInt(col, -0.4);
;    for(i in 0...50) {
;        var a = rnd(0, 6.28);
;        var d = 35;
;        var p = new Particle(iso.sprite.x + Math.cos(a)*d,
;                             iso.sprite.y + 24 + Math.sin(a)*d*0.4 );
;        p.reset();
;        p.drawBox(rnd(4,8), 1, c, rnd(0.6,1) );
;        p.moveAng(a, -rnd(2.8,3.3));
;        p.dy*=0.4;
;        p.rotation = deg(Math.atan2(p.dy,p.dx));
;        p.delay = rnd(0,25);
;        p.alpha = 0;
;        p.da = 0.15;
;        p.life = irnd(10,15);
;        p.frictX = p.frictY = 0.95;
;        p.filters = [ new flash.filters.GlowFilter(c,1, 4,4, 2) ];
;        register(p);
;    }
;    // Colonne
;    front();
;    var n = 80;
;    for(i in 0...n) {
;        var atFront = i<n/2;
;        if( !atFront )
;            back();
;        var a = rnd(0.5, 2.6) + (atFront ? 0 : 3.14);
;        var d = 7;
;        var p = new Particle(iso.sprite.x + Math.cos(a)*d*1.6,
;                             iso.sprite.y + 16 + Math.sin(a)*d + (atFront?0:10) );
;        p.reset();
;        p.drawBox(1, rnd(3,5), col, atFront ? rnd(0.85,1) : rnd(0.3,0.5) );
;        p.delay = (atFront ? 10 : 0) + 5 + rnd(0,25);
;        p.gy = -0.07;
;        p.life = irnd(10,15);
;        p.filters = [ new flash.filters.GlowFilter(col,1, 4,4, 2) ];
;        register(p);
;    }
;
;  Le grand frere de charge, et LE PLUS DENSE des effets portes : 130 particules par
;  appel, en deux groupes qui ne partagent ni couleur, ni loi de mouvement, ni calque.
;
;  GROUPE 1, l'anneau au sol (50 traits). C'est charge, aplati et pose aux pieds :
;   - le cercle de naissance est ECRASE de 0.4 en y (cos(a)*35, sin(a)*35*0.4) : c'est
;     la projection isometrique du sol, un disque vu de biais.
;   - dy est multiplie par 0.4 APRES moveAng, donc la trajectoire est aplatie du meme
;     facteur que le cercle : les traits rampent au sol vers le centre.
;   - rotation = deg(atan2(dy,dx)) est calculee APRES cet aplatissement : l'orientation
;     de la boite suit la trajectoire ecrasee, pas le rayon d'origine. Ne pas inverser
;     ces deux lignes.
;   - le delai est rnd(0,25) et non i+rnd(0,7) : les 50 traits ne s'allument pas dans
;     l'ordre, l'anneau se remplit au hasard sur 25 frames.
;
;  GROUPE 2, la colonne (80 traits verticaux). Moitie devant le personnage, moitie
;  derriere, et c'est l'indice i qui tranche (atFront = i < n/2) :
;   - les traits de DEVANT tirent leur angle dans rnd(0.5, 2.6), ceux de DERRIERE dans
;     le meme intervalle decale de 3.14 : deux arcs opposes autour du personnage.
;   - le rayon 7 est etire de 1.6 en x seulement, et les traits de derriere sont en plus
;     descendus de 10 px - c'est ce qui donne la perspective de la colonne.
;   - l'alpha du remplissage distingue les deux moities : rnd(0.85,1) devant contre
;     rnd(0.3,0.5) derriere. Le portage n'ayant pas de calques, c'est la SEULE chose
;     qui separe encore les deux moities a l'ecran (cf. l'ecart assume ci-dessous).
;   - le delai des traits de devant est decale de 10 frames de plus : la colonne
;     s'allume par l'arriere. Avec 5 + rnd(0,25), le dernier trait de devant part a la
;     40e frame Flash - l'effet dure 1.3 s a lui seul.
;   - gy = -0.07 sans friction : les traits montent en accelerant, ~15 px sur leur vie.
;     Aucun dx ni dy n'est pose, reset() les ayant mis a zero : la montee est le seul
;     mouvement de ce groupe.
;
;  ECART ASSUME : les calques. Le Haxe alterne back() et front() a trois reprises pour
;  intercaler le personnage entre les deux moities de la colonne. Le moteur n'a qu'une
;  liste de quadrilateres, dans l'ordre d'emission, et pas de personnage - l'ordre de
;  dessin est donc conserve (sol, puis colonne) mais rien ne passe DERRIERE quoi que ce
;  soit. Meme ecart que sur column.
;
;  Couleur : deux variantes. Le sol porte c = brightnessInt(col, -0.4) sur la boite ET
;  sur son GlowFilter, d'ou $PAL_VAR_CHARGE_GND ; la colonne porte col nu des deux
;  cotes, donc $PAL_VAR_SURPRISE. brightnessInt travaille en HSL et n'est pas une
;  multiplication par composante (cf. Utils_ColorBrightness).
; -------------------------------------------------------------------------------------
Global Const $CFG_CHARGEGROUND_COUNT      = 50    ; for(i in 0...50) - l'anneau au sol
Global Const $CFG_CHARGEGROUND_OFFSET_Y   = 24    ; iso.sprite.y + 24 : les PIEDS
Global Const $CFG_CHARGEGROUND_RADIUS     = 35    ; var d = 35 - rayon de naissance
Global Const $CFG_CHARGEGROUND_FLATTEN    = 0.4   ; sin(a)*d*0.4 ET dy *= 0.4 - l'isometrie
Global Const $CFG_CHARGEGROUND_SIZE_MIN   = 4     ; drawBox(rnd(4,8), 1, c, ...)
Global Const $CFG_CHARGEGROUND_SIZE_MAX   = 8
Global Const $CFG_CHARGEGROUND_BOX_HEIGHT = 1
Global Const $CFG_CHARGEGROUND_ALPHA_MIN  = 0.6   ; rnd(0.6,1) - alpha du remplissage
Global Const $CFG_CHARGEGROUND_ALPHA_MAX  = 1
Global Const $CFG_CHARGEGROUND_SPEED_MIN  = 2.8   ; moveAng(a, -rnd(2.8,3.3)) - NEGATIVE
Global Const $CFG_CHARGEGROUND_SPEED_MAX  = 3.3
Global Const $CFG_CHARGEGROUND_DELAY_RND  = 25    ; delay = rnd(0,25) - sans terme en i
Global Const $CFG_CHARGEGROUND_DA         = 0.15  ; p.alpha = 0 ; p.da = 0.15
Global Const $CFG_CHARGEGROUND_LIFE_MIN   = 10    ; life = irnd(10,15)
Global Const $CFG_CHARGEGROUND_LIFE_MAX   = 15
Global Const $CFG_CHARGEGROUND_FRICTION   = 0.95  ; frictX = frictY = 0.95
Global Const $CFG_CHARGEGROUND_DARKEN     = -0.4  ; c = Color.brightnessInt(col, -0.4)
; La colonne : 80 traits verticaux, moitie devant / moitie derriere le personnage.
Global Const $CFG_CHARGEGROUND_COL_COUNT       = 80   ; var n = 80
Global Const $CFG_CHARGEGROUND_COL_OFFSET_Y    = 16   ; iso.sprite.y + 16 - le TRONC
Global Const $CFG_CHARGEGROUND_COL_ANGLE_MIN   = 0.5  ; a = rnd(0.5, 2.6) + (atFront ? 0 : 3.14)
Global Const $CFG_CHARGEGROUND_COL_ANGLE_MAX   = 2.6
Global Const $CFG_CHARGEGROUND_COL_ANGLE_BACK  = 3.14 ; le demi-tour des traits de derriere
Global Const $CFG_CHARGEGROUND_COL_RADIUS      = 7    ; var d = 7
Global Const $CFG_CHARGEGROUND_COL_STRETCH_X   = 1.6  ; cos(a)*d*1.6 - etire en X seulement
Global Const $CFG_CHARGEGROUND_COL_BACK_OFFSET_Y = 10 ; + (atFront ? 0 : 10)
Global Const $CFG_CHARGEGROUND_COL_BOX_WIDTH   = 1    ; drawBox(1, rnd(3,5), col, ...)
Global Const $CFG_CHARGEGROUND_COL_HEIGHT_MIN  = 3
Global Const $CFG_CHARGEGROUND_COL_HEIGHT_MAX  = 5
Global Const $CFG_CHARGEGROUND_COL_FRONT_ALPHA_MIN = 0.85 ; devant : rnd(0.85,1)
Global Const $CFG_CHARGEGROUND_COL_FRONT_ALPHA_MAX = 1
Global Const $CFG_CHARGEGROUND_COL_BACK_ALPHA_MIN  = 0.3  ; derriere : rnd(0.3,0.5)
Global Const $CFG_CHARGEGROUND_COL_BACK_ALPHA_MAX  = 0.5
Global Const $CFG_CHARGEGROUND_COL_FRONT_DELAY = 10   ; (atFront ? 10 : 0) + 5 + rnd(0,25)
Global Const $CFG_CHARGEGROUND_COL_DELAY_BASE  = 5
Global Const $CFG_CHARGEGROUND_COL_DELAY_RND   = 25
Global Const $CFG_CHARGEGROUND_COL_GRAVITY_Y   = -0.07 ; gy = -0.07 - la montee, sans friction
Global Const $CFG_CHARGEGROUND_COL_LIFE_MIN    = 10   ; life = irnd(10,15)
Global Const $CFG_CHARGEGROUND_COL_LIFE_MAX    = 15

; -------------------------------------------------------------------------------------
;  CLOUD - transcription LITTERALE de Fx.hx : Fx.cloud(iso, col)
;
;    var pt = iso.getHead();
;    for(i in 0...20) {
;        var p = new Particle(pt.x + rnd(0,7,true), pt.y-8-rnd(0,7));
;        p.reset();
;        var w = rnd(3,5);
;        p.gy = -0.006;
;        p.drawBox(w,w, col, rnd(0.5,1));
;        p.delay = rnd(0,10);
;        p.dr = rnd(5,15, true);
;        p.filters = [new flash.filters.BlurFilter(2,2)];
;        register(p, BlendMode.NORMAL);
;    }
;
;  Vingt boites carrees en rotation au-dessus de la tete : le petit nuage de l'humeur
;  maussade. C'est le deuxieme effet porte dont les particules TOURNENT, apres la fumee
;  de column, et le seul dont le nuage entier tourne (column n'en fait tourner que la
;  fumee).
;
;   - LA VIE N'EST PAS POSEE PAR L'EFFET. reset() ne touche pas a life, et le
;     constructeur de mt.deepnight.Particle pose life = 32 + Std.random(32) : chaque
;     boite vit donc 32 a 63 frames Flash (1.1 a 2.1 s), plus 10 frames de disparition.
;     C'est de loin l'effet le plus LONG des portes - ne pas le confondre avec un effet
;     sans vie, qui partirait directement en fondu.
;   - dr = rnd(5,15,true) est en DEGRES PAR FRAME, comme p.rotation : la conversion en
;     radians est faite a l'appel, jamais par frame. Signe, donc le nuage tourne dans
;     les deux sens - jusqu'a un demi-tour sur la vie d'une boite.
;   - gy = -0.006 sans friction : sur 60 frames la boite ne remonte que d'une dizaine de
;     pixels, et aucun dx / dy n'est pose. Le nuage flotte sur place, il ne monte pas.
;   - la boite est CARREE (un seul tirage w = rnd(3,5) pour les deux cotes) et le tirage
;     est FLOTTANT, pas un irnd : les carres n'ont pas de cote entier.
;   - delay = rnd(0,10) : le nuage se forme en un tiers de seconde, sans ordre.
;
;  Couleur : boite = col, et le seul filtre est un BlurFilter, sans teinte propre - le
;  halo est donc la boite floutee, meme couleur. Variante $PAL_VAR_SURPRISE.
;
;  ECART ASSUME : le BlurFilter(2,2) par particule, comme scooterSmoke.
; -------------------------------------------------------------------------------------
Global Const $CFG_CLOUD_COUNT      = 20     ; for(i in 0...20)
Global Const $CFG_CLOUD_SPREAD_X   = 7      ; rnd(0,7,true) - SIGNE
Global Const $CFG_CLOUD_OFFSET_Y   = -8     ; pt.y - 8 : juste au-dessus de la tete
Global Const $CFG_CLOUD_SPREAD_Y   = 7      ; rnd(0,7) - SOUSTRAIT
Global Const $CFG_CLOUD_SIZE_MIN   = 3      ; w = rnd(3,5), boite CARREE w x w
Global Const $CFG_CLOUD_SIZE_MAX   = 5
Global Const $CFG_CLOUD_ALPHA_MIN  = 0.5    ; rnd(0.5,1) - alpha du remplissage
Global Const $CFG_CLOUD_ALPHA_MAX  = 1
Global Const $CFG_CLOUD_GRAVITY_Y  = -0.006 ; gy = -0.006 - une derive, pas une montee
Global Const $CFG_CLOUD_DELAY_RND  = 10     ; delay = rnd(0,10)
Global Const $CFG_CLOUD_SPIN_MIN   = 5      ; dr = rnd(5,15,true) en degres par frame
Global Const $CFG_CLOUD_SPIN_MAX   = 15
; life n'est PAS posee par l'effet : c'est celle du constructeur, 32 + Std.random(32).
Global Const $CFG_CLOUD_LIFE_MIN   = 32
Global Const $CFG_CLOUD_LIFE_STEPS = 31     ; Std.random(32) -> 0..31

; -------------------------------------------------------------------------------------
;  LEAVES - transcription LITTERALE de Fx.hx : Fx.leaves(col, spd)
;
;    init();
;    bg();
;    var start = Particle.ALL.length<10;
;    var n = start ? 20 : irnd(1,3);
;    for(i in 0...n) {
;        var p = new Particle( rnd(-20,man.buffer.width), rnd(-20,man.buffer.height) );
;        p.drawBox(1,1, 0xffffff, rnd(0.4,1));
;        p.gx = rnd(0.03, 0.12)*spd;
;        p.gy = rnd(0.01, 0.06)*spd;
;        p.frictX = p.frictY = 0.94;
;        if( !start ) {
;            p.alpha = 0;
;            p.delay = rnd(0,16);
;            p.da = 0.01;
;        }
;        p.life = rnd(96,200);
;        p.filters = [ new flash.filters.GlowFilter(col, 0.9, 8,8, 1) ];
;        register(p, BlendMode.ADD);
;    }
;
;  Le premier effet porte qui n'est pas ANCRE : ses points naissent n'importe ou sur
;  l'ecran, pas autour d'un personnage. C'est un effet D'AMBIANCE - son site d'appel
;  (Manager.hx:8827, fx.leaves(0xA2DEF0, s) avec s = 0.9) le rejoue une frame Flash sur
;  deux tant que le joueur est au QG, en meme temps que le plasma de fond.
;
;   - LA PREMIERE PASSE EST DIFFERENTE DES SUIVANTES. `start` est vrai tant que le pool
;     GLOBAL contient moins de 10 particules : le champ se remplit alors d'un coup (20
;     points, opaques et immediats), ensuite il ne s'entretient qu'a 1 a 3 points par
;     appel, qui naissent transparents et montent en alpha de 0.01 par frame - 100
;     frames pour saturer, sur une vie de 96 a 200. Une feuille passe donc l'essentiel
;     de sa vie a apparaitre.
;     Le test porte sur Particle.ALL, la liste de TOUTES les particules du jeu et non
;     sur celles de leaves : dans la demo, n'importe quel autre effet en vol suffit a le
;     rendre faux. C'est le comportement du source, conserve tel quel.
;   - LE MOUVEMENT EST ENTIEREMENT DANS gx / gy - aucun dx / dy n'est pose. Sous
;     frictX = frictY = 0.94 la vitesse tend vers g*f/(1-f) = g*15.7 : environ
;     +1.1 px/frame en x et +0.5 px/frame en y pour spd = 0.9. Les feuilles derivent donc
;     vers la DROITE en descendant doucement, et il leur faut ~30 frames pour atteindre
;     ce regime.
;   - la marge de -20 sur les DEUX axes fait naitre une partie du champ hors de l'ecran,
;     en haut et a gauche : c'est ce qui alimente la derive sans laisser de bord vide.
;
;  Couleur : la boite est 0xFFFFFF FIXE et seul le GlowFilter porte col - exactement le
;  modele de Fx.explosion, donc la variante $PAL_VAR_STANDARD, sans rien a ajouter.
;  L'alpha 0.9 du GlowFilter n'a pas d'equivalent (le glow est global).
; -------------------------------------------------------------------------------------
Global Const $CFG_LEAVES_START_LIMIT = 10   ; Particle.ALL.length<10 - pool GLOBAL
Global Const $CFG_LEAVES_START_COUNT = 20   ; n = start ? 20 : irnd(1,3)
Global Const $CFG_LEAVES_COUNT_MIN   = 1
Global Const $CFG_LEAVES_COUNT_MAX   = 3
Global Const $CFG_LEAVES_SPEED       = 0.9  ; le `s` du site d'appel (Manager.hx:8827)
Global Const $CFG_LEAVES_MARGIN      = 20   ; rnd(-20, w) et rnd(-20, h) : naissance hors champ
Global Const $CFG_LEAVES_BOX         = 1    ; drawBox(1,1, ...)
Global Const $CFG_LEAVES_ALPHA_MIN   = 0.4  ; rnd(0.4,1) - alpha du remplissage
Global Const $CFG_LEAVES_ALPHA_MAX   = 1
Global Const $CFG_LEAVES_GX_MIN      = 0.03 ; gx = rnd(0.03,0.12)*spd
Global Const $CFG_LEAVES_GX_MAX      = 0.12
Global Const $CFG_LEAVES_GY_MIN      = 0.01 ; gy = rnd(0.01,0.06)*spd
Global Const $CFG_LEAVES_GY_MAX      = 0.06
Global Const $CFG_LEAVES_FRICTION    = 0.94 ; frictX = frictY = 0.94
Global Const $CFG_LEAVES_DELAY_RND   = 16   ; delay = rnd(0,16) - hors passe de demarrage
Global Const $CFG_LEAVES_DA          = 0.01 ; da = 0.01 - 100 frames pour saturer
Global Const $CFG_LEAVES_LIFE_MIN    = 96   ; life = rnd(96,200)
Global Const $CFG_LEAVES_LIFE_MAX    = 200

; -------------------------------------------------------------------------------------
;  BACKSNOW - transcription LITTERALE de Fx.hx : Fx.backSnow()
;
;    init();
;    bg();
;    var start = Particle.ALL.length<10;
;    var n = start ? 20 : irnd(1,3);
;    for(i in 0...n) {
;        var w = irnd(1,2);
;        var p = new Particle( rnd(0,man.buffer.width), rnd(-20,man.buffer.height) );
;        p.drawBox(w,w, 0xffffff, rnd(0.4,1));
;        p.gx = -rnd(0, 0.05);
;        p.gy = rnd(0.03, 0.06);
;        p.frictX = p.frictY = 0.94;
;        if( !start ) {
;            p.alpha = 0;
;            p.delay = rnd(0,16);
;            p.da = 0.01;
;        }
;        p.life = rnd(96,200);
;        register(p, NORMAL);
;    }
;
;  La jumelle hivernale de leaves : meme squelette exact (passe de demarrage a 20 points,
;  entretien a 1-3, meme friction, meme fondu entrant, meme vie), quatre differences.
;
;   - gx est NEGATIF : la neige derive vers la GAUCHE la ou les feuilles vont a droite.
;     Et gy est cinq fois plus fort en proportion (0.03-0.06 contre 0.01-0.06*0.9) : la
;     chute est nettement plus verticale.
;   - il n'y a pas de facteur spd : backSnow ne prend AUCUN parametre.
;   - la boite est un carre de cote irnd(1,2), un tirage ENTIER (2 px de cote la moitie
;     du temps) la ou leaves est toujours en 1x1.
;   - la naissance en x part de 0 et non de -20 : seule la marge du haut est conservee.
;
;  Couleur : 0xFFFFFF FIXE, et AUCUN filtre. Le halo n'existe pas dans le source - la
;  variante $PAL_VAR_SNOW porte donc du blanc sur ses deux couleurs et sur ses quatre
;  entrees, et la touche num + ne repeint pas la neige.
;
;  ECART ASSUME : le glow du moteur est GLOBAL, il ne peut pas etre coupe par effet. La
;  neige a donc un halo blanc que Flash ne lui donne pas. C'est le premier effet porte
;  sans aucun filtre, et il partage cet ecart avec bombParts et streetSnow.
; -------------------------------------------------------------------------------------
Global Const $CFG_BACKSNOW_START_LIMIT = 10   ; Particle.ALL.length<10 - pool GLOBAL
Global Const $CFG_BACKSNOW_START_COUNT = 20   ; n = start ? 20 : irnd(1,3)
Global Const $CFG_BACKSNOW_COUNT_MIN   = 1
Global Const $CFG_BACKSNOW_COUNT_MAX   = 3
Global Const $CFG_BACKSNOW_MARGIN_Y    = 20   ; rnd(-20, h) : seul l'axe Y a une marge
Global Const $CFG_BACKSNOW_SIZE_MIN    = 1    ; w = irnd(1,2) - tirage ENTIER, boite carree
Global Const $CFG_BACKSNOW_SIZE_MAX    = 2
Global Const $CFG_BACKSNOW_COLOR       = 0xFFFFFF ; drawBox(w,w, 0xffffff, ...) - FIXE
Global Const $CFG_BACKSNOW_ALPHA_MIN   = 0.4  ; rnd(0.4,1) - alpha du remplissage
Global Const $CFG_BACKSNOW_ALPHA_MAX   = 1
Global Const $CFG_BACKSNOW_GX_MAX      = 0.05 ; gx = -rnd(0,0.05) - vers la GAUCHE
Global Const $CFG_BACKSNOW_GY_MIN      = 0.03 ; gy = rnd(0.03,0.06)
Global Const $CFG_BACKSNOW_GY_MAX      = 0.06
Global Const $CFG_BACKSNOW_FRICTION    = 0.94 ; frictX = frictY = 0.94
Global Const $CFG_BACKSNOW_DELAY_RND   = 16   ; delay = rnd(0,16) - hors passe de demarrage
Global Const $CFG_BACKSNOW_DA          = 0.01 ; da = 0.01 - 100 frames pour saturer
Global Const $CFG_BACKSNOW_LIFE_MIN    = 96   ; life = rnd(96,200)
Global Const $CFG_BACKSNOW_LIFE_MAX    = 200

; -------------------------------------------------------------------------------------
;  BOMBPARTS - transcription LITTERALE de Fx.hx : Fx.bombParts(x, y)
;
;    init();
;    var p = new Particle(x+rnd(0,1,true), y+rnd(0,1,true));
;    p.drawBox(1,1, 0xFFFF80, rnd(0.4,0.8));
;    p.dx = rnd(0,0.5,true);
;    p.dy = rnd(0,0.5,true);
;    p.frictX = p.frictY = 0.95;
;    p.life = rnd(5,15);
;    register(p);
;
;  Le plus court effet de tout Fx.hx : UNE particule, sept lignes, pas de boucle. C'EST
;  L'APPELANT QUI BOUCLE - son unique site d'appel (Manager.hx:7708) le pose dans le
;  onUpdate d'un Projectile, donc une etincelle par frame Flash tant que la bombe vole.
;  La trainee est le cumul de ces appels, jamais le resultat d'un seul.
;
;   - dx et dy sont SIGNES et minuscules (+-0.5 px/frame au plus) sous une friction de
;     0.95 : le trajet total tend vers s*f/(1-f) = 19*s, soit moins de 10 px. L'etincelle
;     ne s'eloigne pratiquement pas du point ou elle est nee.
;   - life = rnd(5,15) est un tirage FLOTTANT, pas un irnd : plus 10 frames de
;     disparition, l'etincelle vit 0.5 a 0.8 s.
;   - aucun filtre, aucun delai, aucune gravite (reset() est applique par le
;     constructeur, cf. §4 de PORTAGE-FX.md).
;
;  Couleur : 0xFFFF80 FIXE, un jaune tres pale, et rien d'autre - variante $PAL_VAR_BOMB.
;
;  ECART ASSUME : pas de filtre dans le source, mais le glow du moteur est GLOBAL. Meme
;  ecart que backSnow et streetSnow.
; -------------------------------------------------------------------------------------
Global Const $CFG_BOMBPARTS_COUNT     = 1      ; le source n'en pose qu'UNE (pas de boucle)
Global Const $CFG_BOMBPARTS_SPREAD    = 1      ; rnd(0,1,true) sur x ET sur y - SIGNE
Global Const $CFG_BOMBPARTS_BOX       = 1      ; drawBox(1,1, ...)
Global Const $CFG_BOMBPARTS_COLOR     = 0xFFFF80 ; couleur FIXE du source
Global Const $CFG_BOMBPARTS_ALPHA_MIN = 0.4    ; rnd(0.4,0.8) - alpha du remplissage
Global Const $CFG_BOMBPARTS_ALPHA_MAX = 0.8
Global Const $CFG_BOMBPARTS_SPEED     = 0.5    ; dx = dy = rnd(0,0.5,true) - SIGNES
Global Const $CFG_BOMBPARTS_FRICTION  = 0.95   ; frictX = frictY = 0.95
Global Const $CFG_BOMBPARTS_LIFE_MIN  = 5      ; life = rnd(5,15) - tirage FLOTTANT
Global Const $CFG_BOMBPARTS_LIFE_MAX  = 15

; -------------------------------------------------------------------------------------
;  CHANGEFURNCOLOR - transcription LITTERALE de Fx.hx : Fx.changeFurnColor(iso)
;
;    for(i in 0...10) {
;        var d = rnd(0,30);
;        var p = new Particle(iso.sprite.x+iso.furnMc.x + d,
;                             iso.sprite.y+iso.furnMc.y + d*0.5 + rnd(0,5,true));
;        p.drawBox(1,1, 0x00FFFF, 1);
;        p.dy = -rnd(0.5, 2);
;        p.frictY = 0.94;
;        p.life = rnd(5,15);
;        p.filters = [ new flash.filters.GlowFilter(0x119BEE,0.8, 8,8,8) ];
;        register(p);
;    }
;
;  Dix points cyan qui montent le long d'une ARETE du meuble qu'on repeint. La position
;  n'est pas un nuage : un seul tirage d, reutilise en x ET en y avec un facteur 0.5,
;  place les points sur la diagonale isometrique (28 px de large pour 14 de haut, cf.
;  §10.2) - la meme pente que les cases de la grille. Seul le rnd(0,5,true) en y
;  epaissit un peu la ligne.
;
;   - la friction n'est posee QUE sur Y (frictX reste a 1), mais il n'y a aucun dx : ca
;     ne change rien ici, c'est une ligne du source sans effet.
;   - dy = -rnd(0.5,2) sous frictY = 0.94 : la montee totale tend vers s*f/(1-f) = 15.7*s,
;     soit 8 a 31 px. La vie (rnd(5,15) plus 10 frames de disparition) en laisse parcourir
;     l'essentiel : le point s'eteint en haut de sa course.
;   - alpha plein des la naissance, aucun delai : les dix points partent ENSEMBLE. C'est
;     un des rares effets portes qui se juge sur une image isolee.
;   - aucun init() dans le source (il ne reinitialise donc pas `lasts`), ce qui ne change
;     rien ici : cet effet n'utilise aucun des helpers qui s'en servent.
;
;  Couleur : boite 0x00FFFF, GlowFilter 0x119BEE - DEUX couleurs FIXES et differentes,
;  comme buff. D'ou la variante $PAL_VAR_FURN, insensible a la touche num +.
;
;  ECART ASSUME : le GlowFilter est en strength 8, le plus fort de tout Fx.hx (le glow
;  global du moteur ne regle pas le strength par effet, cf. $CFG_GLOW_PASSES). Son halo
;  est donc plus discret ici que dans le SWF.
; -------------------------------------------------------------------------------------
Global Const $CFG_FURNCOLOR_COUNT      = 10   ; for(i in 0...10)
Global Const $CFG_FURNCOLOR_SPREAD     = 30   ; d = rnd(0,30) - le MEME d en x et en y
Global Const $CFG_FURNCOLOR_SLOPE_Y    = 0.5  ; d*0.5 : la pente isometrique (28 x 14)
Global Const $CFG_FURNCOLOR_JITTER_Y   = 5    ; rnd(0,5,true) - SIGNE, epaissit la ligne
Global Const $CFG_FURNCOLOR_BOX        = 1    ; drawBox(1,1, 0x00FFFF, 1)
Global Const $CFG_FURNCOLOR_CORE_COLOR = 0x00FFFF ; la boite - couleur FIXE
Global Const $CFG_FURNCOLOR_GLOW_COLOR = 0x119BEE ; le GlowFilter - autre couleur FIXE
Global Const $CFG_FURNCOLOR_SPEED_MIN  = 0.5  ; dy = -rnd(0.5,2) - vers le HAUT
Global Const $CFG_FURNCOLOR_SPEED_MAX  = 2
Global Const $CFG_FURNCOLOR_FRICTION_Y = 0.94 ; frictY = 0.94 (frictX reste a 1)
Global Const $CFG_FURNCOLOR_LIFE_MIN   = 5    ; life = rnd(5,15) - tirage FLOTTANT
Global Const $CFG_FURNCOLOR_LIFE_MAX   = 15

; -------------------------------------------------------------------------------------
;  HIGHLIGHTSEAT - transcription LITTERALE de Fx.hx : Fx.highlightSeat(cx, cy)
;
;    var n = 17;
;    var pt = Iso.isoToScreenStatic(cx,cy+1);
;    for(i in 0...n) {
;        var a = rnd(0, 6.28);
;        var d = rnd(3,10);
;        var p = new Particle(pt.x+Math.cos(a)*d+5, pt.y+Math.sin(a)*d*0.5 + 15);
;        p.drawBox(1, 1, 0x00FFFF, rnd(0.5, 0.7));
;        p.gy = -rnd(0.01, 0.02);
;        p.frictX = p.frictY = 0.92;
;        p.alpha = 0;
;        p.da = 0.1;
;        p.delay = 30 * i/(n-1);
;        p.life = rnd(15,20);
;        p.filters = [ new flash.filters.GlowFilter(0x00FFFF,0.8, 4,4,2) ];
;        register(p);
;    }
;
;  Dix-sept points cyan qui balisent une chaise libre pour le surveillant. Son site
;  d'appel (iso/h/Supervisor.hx:13) le rejoue toutes les 30 frames Flash sur CHAQUE siege
;  a signaler, tant que le surveillant est a l'arret : le delai qui etale l'effet sur 30
;  frames est exactement la periode de rappel, l'anneau ne s'interrompt donc jamais.
;
;   - LE DELAI EST REGULIER, PAS ALEATOIRE. delay = 30*i/(n-1) repartit les 17 points a
;     intervalle EXACTEMENT egal (1.875 frame) sur 30 frames : le premier part tout de
;     suite, le dernier a la 30e. C'est la seule forme de delai rencontree jusqu'ici qui
;     ne tire rien - ni i*k, ni rnd(0,k), ni rnd(0,n*k).
;   - l'anneau est APLATI de moitie en Y (sin(a)*d*0.5) : c'est un cercle vu en
;     isometrie, la meme pente que changeFurnColor et que la grille (§10.2).
;   - gy est NEGATIF sous friction 0.92, donc le point monte en tendant vers
;     gy*f/(1-f) = -0.12 a -0.23 px/frame : un flottement, pas une ascension. Aucun dx /
;     dy n'est pose, tout le mouvement est dans cette gravite inversee.
;   - alpha part de 0 avec da = 0.1 (10 frames pour saturer) sur une vie de 15 a 20 : le
;     point apparait pendant sa premiere moitie de vie et s'eteint aussitot apres.
;   - pas d'init() dans le source : la fonction ne reinitialise pas `lasts`. Sans
;     consequence ici, elle n'utilise aucun helper qui s'en sert.
;
;  Couleur : boite 0x00FFFF et GlowFilter 0x00FFFF, la MEME couleur FIXE des deux cotes -
;  variante $PAL_VAR_SEAT. Le coeur de changeFurnColor est le meme cyan mais son halo
;  differe : les deux effets ne peuvent pas partager une variante.
;
;  ECART ASSUME : le GlowFilter est en blur 4, entre les deux rayons du glow global
;  (2 et 8), et son strength 2 n'a pas d'equivalent.
; -------------------------------------------------------------------------------------
Global Const $CFG_SEAT_COUNT       = 17   ; var n = 17
Global Const $CFG_SEAT_RADIUS_MIN  = 3    ; d = rnd(3,10) - rayon de l'anneau
Global Const $CFG_SEAT_RADIUS_MAX  = 10
Global Const $CFG_SEAT_FLATTEN_Y   = 0.5  ; sin(a)*d*0.5 : anneau vu en isometrie
Global Const $CFG_SEAT_OFFSET_X    = 5    ; pt.x + ... + 5
Global Const $CFG_SEAT_OFFSET_Y    = 15   ; pt.y + ... + 15 : le sol de la case
Global Const $CFG_SEAT_BOX         = 1    ; drawBox(1,1, ...)
Global Const $CFG_SEAT_COLOR       = 0x00FFFF ; boite ET GlowFilter - couleur FIXE
Global Const $CFG_SEAT_ALPHA_MIN   = 0.5  ; rnd(0.5,0.7) - alpha du remplissage
Global Const $CFG_SEAT_ALPHA_MAX   = 0.7
Global Const $CFG_SEAT_GY_MIN      = 0.01 ; gy = -rnd(0.01,0.02) - vers le HAUT
Global Const $CFG_SEAT_GY_MAX      = 0.02
Global Const $CFG_SEAT_FRICTION    = 0.92 ; frictX = frictY = 0.92
Global Const $CFG_SEAT_DA          = 0.1  ; p.alpha = 0 ; p.da = 0.1
Global Const $CFG_SEAT_DELAY_SPAN  = 30   ; delay = 30*i/(n-1) - REGULIER, aucun tirage
Global Const $CFG_SEAT_LIFE_MIN    = 15   ; life = rnd(15,20) - tirage FLOTTANT
Global Const $CFG_SEAT_LIFE_MAX    = 20

; -------------------------------------------------------------------------------------
;  STREETSNOW - transcription LITTERALE de Fx.hx : Fx.streetSnow()
;
;    for( i in 0...3) {
;        var w = irnd(1,2);
;        var pt = Iso.isoToScreenStatic(Const.RWID+irnd(0,6), rnd(0,Const.RHEI));
;        var p = new Particle(pt.x+rnd(0,5,true), pt.y+rnd(0,5,true));
;        p.drawBox(w,w, 0xE4ECEF, 1);
;        p.dx = -rnd(0, 0.1);
;        p.dy = rnd(0.2, 0.3);
;        p.frictX = rnd(0.85, 0.95);
;        p.frictY = rnd(0.85, 0.95);
;        p.gx = -rnd(0,0.15);
;        p.gy = rnd(0.1,0.15);
;        p.alpha = 0;
;        p.da = 0.1;
;        p.life = rnd(5, 45);
;        register(p, NORMAL);
;    }
;
;  La neige de la rue, troisieme effet d'ambiance de ce lot avec leaves et backSnow. Son
;  site d'appel (Manager.hx:8817) le rejoue une frame Flash sur TROIS quand le mod "xmas"
;  est actif et que le joueur est en classe : trois flocons a chaque fois, indefiniment.
;
;   - LES FLOCONS ENTRENT PAR LA DROITE DE LA GRILLE, pas par le haut de l'ecran.
;     isoToScreenStatic(Const.RWID + irnd(0,6), rnd(0,Const.RHEI)) : la colonne est de
;     zero a six cases AU-DELA du bord droit de la salle, la profondeur est tiree sur
;     toute la piece. C'est la seule difference structurelle avec backSnow, qui, lui,
;     seme sur le rectangle de l'ecran.
;   - LA FRICTION EST TIREE PAR PARTICULE, ET LES DEUX AXES SEPAREMENT (deux rnd(0.85,
;     0.95) distincts) : chaque flocon a sa propre inertie. Aucun effet porte jusqu'ici
;     n'avait fait ca - la friction y etait toujours une constante du lot.
;   - dx et gx sont NEGATIFS tous les deux (vers la gauche) alors que dy et gy sont
;     positifs : le flocon entre en descendant vers la gauche, exactement a contresens de
;     la diagonale isometrique qu'il vient de longer.
;   - life = rnd(5,45) est un ecart de 1 a 9 : certains flocons traversent la rue, la
;     plupart fondent en chemin. C'est ce qui donne au rideau son irregularite.
;   - alpha part de 0 avec da = 0.1 : dix frames pour saturer, soit deux fois la vie du
;     flocon le plus court.
;
;  Couleur : 0xE4ECEF FIXE (un blanc legerement bleute) et AUCUN filtre - variante
;  $PAL_VAR_STREET_SNOW, insensible a la touche num +.
;
;  ECART ASSUME : pas de filtre dans le source, glow GLOBAL dans le moteur. Meme ecart
;  que backSnow et bombParts.
;
;  RWID / RHEI valent -1 dans Const.hx : ils sont poses a l'EXECUTION (PORTAGE-FX §10.4),
;  la taille reelle de la salle n'est donc pas dans les sources. Comme pour les cases de
;  column, la profondeur ci-dessous est un ordre de grandeur plausible et non une valeur
;  relevee. RWID lui-meme n'apparait pas : l'emetteur recoit le point ecran de la case
;  d'entree deja resolu, et ne travaille qu'en ECARTS de cases (cf. l'emetteur).
; -------------------------------------------------------------------------------------
Global Const $CFG_STREETSNOW_COUNT       = 3    ; for(i in 0...3)
Global Const $CFG_STREETSNOW_ENTRY_CELLS = 6    ; irnd(0,6) cases au-dela du bord droit
Global Const $CFG_STREETSNOW_ROOM_DEPTH  = 12   ; rnd(0, Const.RHEI) - RHEI = 12 en classe (updateConstants, issue #1200)
; Pas d'une case en pixels ecran, tire de isoToScreenStatic (§10.2) :
;   +1 en cx -> (+14, +7)   |   +1 en cy -> (-14, +7)
Global Const $CFG_STREETSNOW_STEP_X      = 14
Global Const $CFG_STREETSNOW_STEP_Y      = 7
Global Const $CFG_STREETSNOW_JITTER      = 5    ; rnd(0,5,true) sur x ET sur y - SIGNE
Global Const $CFG_STREETSNOW_SIZE_MIN    = 1    ; w = irnd(1,2) - tirage ENTIER, boite carree
Global Const $CFG_STREETSNOW_SIZE_MAX    = 2
Global Const $CFG_STREETSNOW_COLOR       = 0xE4ECEF ; couleur FIXE du source
Global Const $CFG_STREETSNOW_SPEED_X_MAX = 0.1  ; dx = -rnd(0,0.1) - vers la GAUCHE
Global Const $CFG_STREETSNOW_SPEED_Y_MIN = 0.2  ; dy = rnd(0.2,0.3)
Global Const $CFG_STREETSNOW_SPEED_Y_MAX = 0.3
Global Const $CFG_STREETSNOW_FRICT_MIN   = 0.85 ; frictX et frictY : DEUX tirages distincts
Global Const $CFG_STREETSNOW_FRICT_MAX   = 0.95
Global Const $CFG_STREETSNOW_GX_MAX      = 0.15 ; gx = -rnd(0,0.15) - vers la GAUCHE
Global Const $CFG_STREETSNOW_GY_MIN      = 0.1  ; gy = rnd(0.1,0.15)
Global Const $CFG_STREETSNOW_GY_MAX      = 0.15
Global Const $CFG_STREETSNOW_DA          = 0.1  ; p.alpha = 0 ; p.da = 0.1
Global Const $CFG_STREETSNOW_LIFE_MIN    = 5    ; life = rnd(5,45) - tirage FLOTTANT
Global Const $CFG_STREETSNOW_LIFE_MAX    = 45

; -------------------------------------------------------------------------------------
;  LIGHTNING - transcription LITTERALE de Fx.hx : Fx.lightning(ifrom, ito, ?col=0x00BFFF)
;
;    init();
;    var from = ifrom.getHead();
;    var to = {x:ito.sprite.x, y:ito.sprite.y}
;    var d = Lib.distance(from.x, from.y, to.x, to.y);
;    var a = Math.atan2(to.y-from.y, to.x-from.x);
;    var n = 7;
;    for(sub in 0...5) {
;        var p = new Particle(from.x, from.y);
;        p.graphics.moveTo(0,0);
;        p.graphics.lineStyle(1, 0xFFFFFF, 1);
;        for(i in 0...n) {
;            var x = Math.cos(a) * (d * (i+1)/n);
;            var y = Math.sin(a) * (d * (i+1)/n);
;            p.graphics.lineTo(x+rnd(1,5,true), y+rnd(1,5,true));
;        }
;        p.filters = [ new flash.filters.GlowFilter(col, 1, 8,16, 4) ];
;        p.life = rnd(2,4);
;        p.delay = sub*2;
;        register(p);
;    }
;
;  Le premier effet porte qui n'est pas fait de BOITES : c'est la brique "lines" de
;  BRIQUES-BLOQUANTES.md §5, moitie polyligne (le stylo et la liste de trace sont dans
;  Renderer.au3, le stockage des sommets dans Particle.au3).
;
;  LE moveTo(0,0) QUI PRECEDE LE lineStyle NE CHANGE RIEN, et c'est le point qu'il
;  fallait trancher avant d'ecrire une ligne de portage (l'issue #79 et la §5 de
;  BRIQUES-BLOQUANTES.md soupconnaient ce desordre de supprimer le premier segment).
;  Cote flash.display.Graphics :
;    - moveTo() ne trace rien, il DEPLACE le point courant. Il n'a donc rien a faire
;      d'un style de trait.
;    - le point courant vaut deja (0,0) a la naissance du Sprite : ce moveTo est
;      redondant, pas fautif.
;    - lineStyle() s'applique aux commandes de trace SUIVANTES et peut etre appele en
;      cours de chemin sans le rompre (c'est meme documente comme la facon de changer
;      de style au milieu d'un trace).
;  Le trace est donc bien la polyligne complete (0,0) -> v1 -> ... -> v7 : 8 sommets,
;  SEPT segments, tous a 1 px de blanc. Aucun segment ne manque, il n'y a rien a
;  "corriger" et rien a reproduire du desordre.
;
;  Ce qui fait le look, et qui ne se lit pas dans le source :
;   - CINQ eclairs SUPERPOSES sur le meme trajet, decales de 2 frames (delay = sub*2)
;     et vivant 2 a 4 frames chacun. Chaque eclair est donc mort, ou presque, quand le
;     suivant apparait : l'effet n'est pas un faisceau epais mais un CLIGNOTEMENT, une
;     succession de sept-segments qui ne se ressemblent pas. Le tout dure ~8 frames de
;     delai + 4 de vie + 10 de fondu, soit ~0,7 s.
;   - LES SOMMETS SONT DEVIES, PAS L'ANGLE. Les sept sommets sont poses exactement sur
;     la droite from-to, a d*(i+1)/n, puis chacun deplace de rnd(1,5,true) en x ET en y
;     - deux tirages independants, signes, et de norme MINIMALE 1 : aucun sommet ne
;     reste sur la droite. L'ecart est un ABSOLU en pixels, il ne suit pas la longueur :
;     un eclair court est proportionnellement bien plus tordu qu'un eclair long.
;   - LE PREMIER SOMMET N'EST PAS DEVIE (c'est le moveTo(0,0)) et le DERNIER l'est :
;     l'eclair part exactement de la tete du lanceur et rate sa cible de 1 a 5 px.
;   - AUCUN MOUVEMENT. Pas de dx/dy, pas de gravite (cf. l'encadre AUTO_RESET_SETTINGS
;     de PORTAGE-FX §4 : lightning est l'un des huit effets qui n'appellent pas reset(),
;     et n'herite pourtant d'aucune gravite), pas de friction, pas de rotation. La
;     polyligne est figee de sa naissance a sa mort ; seul l'alpha bouge, et seulement
;     dans la phase de fondu (alpha = 1 des la naissance, da = 0).
;
;  ASYMETRIE DES DEUX ANCRES, et elle est dans le source : le depart est la TETE du
;  lanceur (getHead(), donc sprite.y + headY) mais l'arrivee est le sprite NU de la
;  cible (sprite.y, ni tete ni pieds). L'eclair descend donc legerement plus qu'on ne
;  l'attendrait d'un tir tete-a-tete. Les deux points arrivent deja resolus dans
;  l'emetteur (PORTAGE-FX §10.3), qui ne prend pas d'Iso.
;
;  Couleur : coeur 0xFFFFFF cable dans le lineStyle, halo = "col" porte par le seul
;  GlowFilter - c'est exactement $PAL_VAR_STANDARD, le modele d'explosion. Le defaut
;  0x00BFFF du source (un bleu ciel) n'est donc pas reproduit tel quel : l'eclair suit
;  la couleur courante, comme tous les autres emetteurs.
;
;  ECART ASSUME : le GlowFilter est ANISOTROPE (blurX 8, blurY 16) et le seul de tout
;  Fx.hx a l'etre. Le glow du moteur est isotrope et global (rayons 2 + 8) : l'eclair
;  recoit donc un halo rond la ou Flash l'etire verticalement. C'est la brique
;  blocked:blur-aniso, hors de portee ici. Son strength 4 subit le meme ecart que
;  partout ailleurs (halo global, cf. sparks et charge).
; -------------------------------------------------------------------------------------
Global Const $CFG_LIGHTNING_SUBS       = 5    ; for(sub in 0...5) - eclairs superposes
Global Const $CFG_LIGHTNING_SEGMENTS   = 7    ; n = 7 - donc 8 sommets avec le moveTo
Global Const $CFG_LIGHTNING_JITTER_MIN = 1    ; rnd(1,5,true) - le MINIMUM est 1, pas 0
Global Const $CFG_LIGHTNING_JITTER_MAX = 5    ; ... et le tirage est SIGNE, en x et en y
Global Const $CFG_LIGHTNING_PEN_WIDTH  = 1    ; lineStyle(1, ...) - epaisseur du trait
Global Const $CFG_LIGHTNING_LIFE_MIN   = 2    ; life = rnd(2,4) - tirage FLOTTANT
Global Const $CFG_LIGHTNING_LIFE_MAX   = 4
Global Const $CFG_LIGHTNING_DELAY_STEP = 2    ; delay = sub*2

; -------------------------------------------------------------------------------------
;  BRIQUE "TEXT" - LES DEUX POLICES DE Manager.createField()
;  (BRIQUES-BLOQUANTES.md §8 ; implementation dans Text.au3)
;
;      createField(html, ?font, ?size, ?adjustSize=false)
;          FSmall -> TextFormat.font = "small", size 8
;          FBig   -> TextFormat.font = "big",   size 16
;          embedFonts = true
;
;  Les deux polices sont EMBARQUEES DANS LE SWF. Elles ont ete extraites et sont
;  VERSIONNEES dans fonts/ : les prefixes numeriques des fichiers sont les identifiants
;  de caractere SWF, et leur nom de famille INTERNE vaut exactement "small" et "big",
;  c'est-a-dire les valeurs de TextFormat.font ci-dessus. L'appariement est certain, et
;  c'est pourquoi Text.au3 cree la famille par son nom sans avoir a l'interroger.
;
;  Le corps est en PIXELS et non en points (unite 2 = UnitPixel a la creation du Font) :
;  TextFormat.size cote Flash est une taille en pixels, et l'em des deux .ttf vaut 1024
;  unites, donc un corps de 16 donne bien un em de 16 px.
; -------------------------------------------------------------------------------------
Global Const $CFG_TEXT_FONT_DIR   = "assets/fonts"        ; relatif au dossier du jeu (Game_ProjectPath)
Global Const $CFG_TEXT_FILE_SMALL = "1893_small.ttf"
Global Const $CFG_TEXT_FILE_BIG   = "1894_big.ttf"
Global Const $CFG_TEXT_NAME_SMALL = "small"        ; nom de famille interne du .ttf
Global Const $CFG_TEXT_NAME_BIG   = "big"
Global Const $CFG_TEXT_SIZE_SMALL = 8              ; corps par defaut de FSmall
Global Const $CFG_TEXT_SIZE_BIG   = 16             ; corps par defaut de FBig

; LES TEXTES FLOTTANTS DU JEU (issue #1137). Les effets de texte de Fx.hx sont dessines
; dans la couche d'effets, a la resolution du MONDE, puis agrandis x2 avec elle. Les
; mots (word, wordEvent), les symboles (« Zzz ») et les « bla » (words) y sortaient trop
; grands : ils prennent la police « small » au corps de 6 px monde -- le corps 2 des
; textes flottants du jeu (12 px logiques, Render_GetSmallFont), dont le trait fait 1 px
; monde. La note (grade) et l'XP (xp) gardent la police « big » de l'original, a son
; corps natif de 16 px, ou son trait fait lui aussi 1 px monde. La banniere de bigText
; garde le corps de l'original : c'est son echelle 5 qui en fait un titre.
Global Const $CFG_TEXT_FILE_FLOAT = $CFG_TEXT_FILE_SMALL
Global Const $CFG_TEXT_NAME_FLOAT = $CFG_TEXT_NAME_SMALL
Global Const $CFG_TEXT_SIZE_FLOAT = 6

; Mode de rendu du texte : 1 = SingleBitPerPixelGridFit. Les deux polices sont des
; polices PIXEL : sans anticrenelage, chaque trait tombe sur la grille du monde et fait
; exactement un pixel, net une fois la couche agrandie x2. L'anticrenelage (4) laissait
; des bords gris qui, doubles par l'agrandissement, rendaient le texte flou. Le canal
; alpha reste propre sur un fond transparent (0 ou 255) et alimente toujours le halo,
; floute a part (Text_CreateGlowBitmap). Les variantes ClearType, elles, supposent un
; fond opaque.
Global Const $CFG_TEXT_HINT       = 1

; Boite de mise en page passee a MeasureString / DrawString. Elle ne sert qu'a ne rien
; tronquer : la mesure fait foi et le bitmap est dimensionne sur elle. Le source donne
; 500x50 au champ avant de le retailler (createField, adjustSize).
Global Const $CFG_TEXT_LAYOUT_W   = 500
Global Const $CFG_TEXT_LAYOUT_H   = 50

; Nombre de chaines distinctes gardees en cache. Une fois plein, le cache REFUSE les
; nouvelles chaines au lieu de se vider : des particules vivantes portent des index de
; slot et un vidage en bloc leur laisserait des handles morts. Cf. Text.au3.
Global Const $CFG_TEXT_CACHE_MAX  = 128

; -------------------------------------------------------------------------------------
;  HALO DES CHAMPS DE TEXTE - CUIT DANS LE CACHE, PAS DANS LA CHAINE DE GLOW
;
;  Les GlowFilter des six effets de texte sont poses sur le CHAMP (tf.filters) et non sur
;  la particule. Le champ ne bouge ni ne change jamais : son halo est donc calcule UNE
;  fois, dans l'espace de l'objet, et il suit ensuite le texte rigidement.
;
;  Passer le texte par la pyramide de glow ecran ne marchait pas, et pour trois raisons
;  qui se chiffrent (detail dans Text.au3) :
;    - les deux niveaux servis sont le 1/4 et le 1/8 du buffer logique, ou un mot de
;      80x17 px pese 20x4 puis 10x2 pixels : le halo large etait un pate reagrandi 8 fois ;
;    - la pyramide est alignee sur l'ECRAN, donc la forme de ce pate change des que le mot
;      se deplace d'un pixel logique - le halo rampait au lieu de suivre le texte ;
;    - $CFG_GLOW_BLEED dilate le bitmap entier au lieu d'epaissir les jambages, il ne
;      compense donc rien de ce que la reduction fait perdre (contrairement aux boites).
;
;  Le texte n'est par consequent PAS emis dans la chaine de glow. Son halo cuit est par
;  effet : $g_ahTextGlowBmp vaut 0 pour les chaines dont le source ne pose pas de
;  GlowFilter, exactement comme p.filters reste vide cote Flash.
; -------------------------------------------------------------------------------------
; Marge de debordement du flou autour du coeur, en multiples du rayon. Le pyramidal porte
; a environ 2^steps ~ rayon ; deux fois le rayon garantit que rien n'est rogne.
Global Const $CFG_TEXT_GLOW_PAD_FACTOR = 2

; Plafond du nombre de reductions par 2. A 5, la portee atteint 32 px, au-dela de tout ce
; que Fx.hx demande (le plus large est le blur 16 de grade).
Global Const $CFG_TEXT_GLOW_MAX_STEPS  = 5

; Mode d'interpolation GDI+ du flou : 6 = HighQualityBilinear, comme la remontee de la
; chaine de glow. Le cout ne se paie qu'une fois par chaine, sur quelques milliers de
; pixels - la mise en garde de §3.1 sur les DrawImage a l'echelle ne vise que le chemin
; PAR FRAME.
Global Const $CFG_TEXT_GLOW_INTERP     = 6

; -------------------------------------------------------------------------------------
;  GRADE - transcription LITTERALE de Fx.hx : Fx.grade(iso, n)  ([Fx.hx:152])
;
;    init();
;    var pt = iso.getHead();
;    var tf = man.createField(Tx.LevelUp({_gain:n}), FBig, true);
;    tf.textColor = 0xFFFFFF;
;    tf.filters = [
;        new flash.filters.GlowFilter(0xFFB300,1, 4,4, 4),
;        new flash.filters.GlowFilter(0xE66200,1, 16,16, 2),
;    ];
;    tf.x = Std.int( -tf.textWidth*0.5 );
;
;    var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;    var p = new Particle(pt.x, pt.y);
;    p.reset();
;    p.dy = -12;
;    p.life = 60;
;    p.alpha = 0;
;    p.da = 0.3;
;    p.frictY = 0.8;
;    p.addChild(tf);
;    registerGlobal(p, BlendMode.NORMAL);
;
;  PREMIER EFFET PORTE FAIT D'UN CHAMP DE TEXTE. C'est la brique "text" de
;  BRIQUES-BLOQUANTES.md §8 : polices privees et cache de bitmaps par chaine dans
;  Text.au3, quatrieme liste de trace dans Renderer.au3, un index de slot par particule
;  dans Particle.au3.
;
;  UNE SEULE PARTICULE, et son mouvement est entier dans ces cinq lignes :
;   - elle MONTE puis s'ARRETE. dy = -12 sous frictY = 0.8 : la course totale vaut
;     12*0.8/(1-0.8) = 48 px, mais elle est parcourue en une quinzaine de frames. Le
;     texte passe donc les ~45 frames suivantes IMMOBILE avant de partir en fondu. Ce
;     n'est pas un texte qui derive, c'est un texte qui jaillit et qui reste.
;   - frictX vaut 1 (reset() le pose) et dx vaut 0 : aucun mouvement horizontal.
;   - alpha part de 0 et monte de 0.3 : il sature en 4 frames sur une vie de 60. Le
;     fondu entrant est bref, contrairement a celui des effets d'ambiance.
;   - la vie de 60 frames Flash fait ~2 s, plus 10 frames de fondu sortant. C'est le
;     plus long des effets portes apres cloud.
;
;  LE CHAMP EST RECENTRE PAR L'APPELANT, pas par le champ lui-meme :
;  tf.x = Std.int(-tf.textWidth*0.5). Le point de la particule est donc le milieu du
;  BORD SUPERIEUR du texte (tf.y reste a 0), et non son centre. Precalcule par slot de
;  cache dans Text.au3.
;
;  ECARTS ASSUMES
;   - DEUX GlowFilter SUR LE CHAMP, a deux teintes DIFFERENTES et cablees (aucune ne
;     derive d'un parametre col : grade n'en a pas). Le halo est cuit dans le cache de
;     Text.au3, donc ses rayons sont respectes, mais un slot ne porte qu'UN bitmap de
;     halo : le serre et dominant (0xFFB300, blur 4, strength 4) est conserve, le large
;     (0xE66200, blur 16, strength 2) est perdu. Cuire les deux demanderait deux bitmaps
;     par slot et deux teintes par particule - c'est faisable, ce n'est pas fait.
;   - LE TEXTE N'EST PAS TOURNE. Le source ne pose ni rotation ni dr, et le champ est un
;     enfant du Sprite : la liste de trace des textes n'a donc pas de cos/sin, elle
;     blitte le bitmap droit. Un effet de texte qui tournerait demanderait une
;     transformation par blit.
;   - LA CHAINE Tx.LevelUp N'EXISTE PAS dans les sources fournies : il n'y a pas de
;     dossier lang/ dans datas/, le clientTexts.xml que les .hxml declarent en
;     -resource est absent et Tx.hx n'est qu'un stub genere de 63 octets. Elle est donc
;     RECONSTITUEE ici. C'est le seul contenu manquant des six issues de texte - les
;     cinq autres recoivent leur chaine en parametre.
;     Le site d'appel (Manager.hx:4634, fx.grade(s, noteDiv(gain))) confirme que n est
;     un GAIN DE NOTE flottant, divise par le diviseur de langue, et que l'effet
;     accompagne SBANK.levelUp() : d'ou ce libelle.
; -------------------------------------------------------------------------------------
Global Const $CFG_GRADE_TEXT_PREFIX = "Note +"     ; Tx.LevelUp({_gain:n}), reconstitue
Global Const $CFG_GRADE_OFFSET_Y    = 6            ; pt.y - 6
; p.dy = -12 dans l'original : avec frictY 0.8, le texte montait de 48 px et sortait de
; l'ecran au-dessus d'un eleve du premier rang (issue #1137). Moitie moins haut ici
; (24 px), et l'emetteur le garde en plus sous le haut de la vue ($CFG_GRADE_TOP_MARGIN).
Global Const $CFG_GRADE_DY          = -6
Global Const $CFG_GRADE_TOP_MARGIN  = 2            ; px de couche entre le texte arrive et le haut
Global Const $CFG_GRADE_LIFE        = 60           ; p.life = 60
Global Const $CFG_GRADE_DA          = 0.3          ; p.da = 0.3
Global Const $CFG_GRADE_FRICT_Y     = 0.8          ; p.frictY = 0.8 (frictX reste a 1)
Global Const $CFG_GRADE_COLOR       = 0xFFFFFF     ; tf.textColor
Global Const $CFG_GRADE_GLOW_COLOR  = 0xFFB300     ; GlowFilter serre, celui qui domine
Global Const $CFG_GRADE_GLOW_BLUR   = 4            ; ... son blurX / blurY
Global Const $CFG_GRADE_GLOW_GAIN   = 4            ; ... son strength

; Le gain de la DEMO. Le source le recoit de noteDiv(gain) ; la demo n'a pas d'eleve a
; qui prendre une note, une valeur fractionnaire fixe exerce le formatage a une decimale.
Global Const $CFG_GRADE_DEMO_GAIN   = 1.5

; -------------------------------------------------------------------------------------
;  XP - transcription LITTERALE de Fx.hx : Fx.xp(iso, n)  ([Fx.hx:177])
;
;    init();
;    var pt = iso.getHead();
;    var tf = man.createField("+"+n+" XP", FBig, true);
;    tf.textColor = 0xFFFF00;
;    tf.filters = [
;        new flash.filters.GlowFilter(0xFF9900,1, 2,2, 4),
;        new flash.filters.GlowFilter(0xB75700,1, 2,2, 4),
;        new flash.filters.GlowFilter(0xFFD24A,0.9, 16,16, 2,2),
;    ];
;    tf.x = Std.int( -tf.textWidth*0.5 );
;
;    var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;    var p = new Particle(pt.x, pt.y);
;    p.reset();
;    p.dy = -7;
;    p.life = 40;
;    p.alpha = 0;
;    p.da = 0.3;
;    p.frictY = 0.8;
;    p.addChild(tf);
;    registerGlobal(p, BlendMode.NORMAL);
;
;  MEME STRUCTURE QUE GRADE, ligne pour ligne : un champ FBig recentre, une particule qui
;  monte sous friction puis s'arrete, un fondu entrant de da = 0.3. Seuls quatre nombres
;  changent, et ils vont dans le meme sens : dy = -7 au lieu de -12 et life = 40 au lieu
;  de 60. La course totale vaut 7*0.8/(1-0.8) = 28 px (48 px pour grade), parcourue en une
;  quinzaine de frames : le texte passe donc la moitie de sa vie IMMOBILE, comme grade.
;
;  ECARTS ASSUMES
;   - TROIS GlowFilter sur le champ, le maximum de Fx.hx. Un slot de cache ne porte qu'UN
;     bitmap de halo (cf. le pave de la brique text) : le premier de la liste est conserve
;     (0xFF9900, blur 2, strength 4), les deux autres sont perdus. Le deuxieme a exactement
;     les memes rayons que le premier et ne fait que l'assombrir (0xB75700), le troisieme
;     est le halo large et anisotrope (blur 16x16 avec un quality 2 en sixieme argument).
;   - LA VALEUR AFFICHEE est un ENTIER cote source (n:Int), pas un flottant comme le gain
;     de grade : aucun formatage a reconstituer ici.
;   - LA CHAINE, elle, n'a rien a reconstituer non plus : "+"+n+" XP" est litterale dans
;     Fx.hx. C'est le seul des six effets de texte dont le libelle ne vient ni de Tx ni
;     d'un parametre.
; -------------------------------------------------------------------------------------
Global Const $CFG_XP_TEXT_PREFIX  = "+"            ; "+"+n+" XP"
Global Const $CFG_XP_TEXT_SUFFIX  = " XP"
Global Const $CFG_XP_OFFSET_Y     = 6              ; pt.y - 6
Global Const $CFG_XP_DY           = -7             ; p.dy = -7
Global Const $CFG_XP_LIFE         = 40             ; p.life = 40
Global Const $CFG_XP_DA           = 0.3            ; p.da = 0.3
Global Const $CFG_XP_FRICT_Y      = 0.8            ; p.frictY = 0.8 (frictX reste a 1)
Global Const $CFG_XP_COLOR        = 0xFFFF00       ; tf.textColor
Global Const $CFG_XP_GLOW_COLOR   = 0xFF9900       ; premier GlowFilter, le seul cuit
Global Const $CFG_XP_GLOW_BLUR    = 2              ; ... son blurX / blurY
Global Const $CFG_XP_GLOW_GAIN    = 4              ; ... son strength

; Le gain de la DEMO. Le source le recoit du calcul d'experience du jeu (Manager.hx:5970,
; fx.xp(teacher, n)) ; la demo n'a pas de partie en cours.
Global Const $CFG_XP_DEMO_GAIN    = 12

; -------------------------------------------------------------------------------------
;  WORD_EVENT - transcription LITTERALE de Fx.hx : Fx.wordEvent(iso, str, ?col)
;  ([Fx.hx:204])
;
;    init();
;    var pt = iso.getHead();
;    var tf = man.createField(str, FBig, true);
;    tf.textColor = col;
;    tf.filters = [ new flash.filters.GlowFilter(Color.brightnessInt(col, -0.8),1, 2,2, 4) ];
;    tf.x = Std.int( -tf.textWidth*0.5 );
;
;    var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;    var p = new Particle(pt.x, pt.y);
;    p.reset();
;    p.dy = -14;
;    p.life = 20;
;    p.alpha = 0;
;    p.da = 0.3;
;    p.frictY = 0.7;
;    p.addChild(tf);
;    registerGlobal(p, BlendMode.NORMAL);
;
;  LE PREMIER EFFET DE TEXTE DONT LA COULEUR EST UN PARAMETRE. grade et xp ont leurs deux
;  teintes cablees ; ici le champ porte col et son unique halo en derive
;  (brightnessInt(col, -0.8), soit la meme couleur ramenee a 20 % de sa luminosite HSV).
;  C'est donc une VRAIE variante de palette, et la touche num + repeint ce texte -
;  contrairement a grade.
;
;  UN SEUL GlowFilter : c'est le seul des six effets de texte dont le halo soit reproduit
;  EN ENTIER, sans perte.
;
;  LE MOUVEMENT EST BEAUCOUP PLUS COURT QUE CELUI DE GRADE. dy = -14 sous frictY = 0.7
;  donne 14*0.7/(1-0.7) = 33 px, atteints en une dizaine de frames, sur une vie de 20 :
;  le texte jaillit, s'arrete et meurt presque aussitot (~0,7 s en tout avec le fondu
;  sortant). C'est un flash de combat, pas une recompense qui s'affiche.
;
;  ECART ASSUME : LA CHAINE. Les deux sites d'appel du source passent des libelles de
;  Tx (Manager.hx:6001-6002, fx.wordEvent(s, Tx.Resist, 0xFF9300) et
;  fx.wordEvent(s, Tx.Critic, 0x0AD2F5)), or Tx n'existe pas dans les sources fournies
;  (cf. l'ecart correspondant de grade). Le libelle de la demo est donc RECONSTITUE, sur
;  celui des deux sites qui est le plus lisible. La COULEUR, elle, n'est pas reconstituee :
;  c'est un parametre, la demo passe celle du moteur.
; -------------------------------------------------------------------------------------
Global Const $CFG_WORDEVENT_DEMO_TEXT = "Critique !"   ; Tx.Critic, reconstitue
Global Const $CFG_WORDEVENT_OFFSET_Y  = 6          ; pt.y - 6
Global Const $CFG_WORDEVENT_DY        = -14        ; p.dy = -14
Global Const $CFG_WORDEVENT_LIFE      = 20         ; p.life = 20
Global Const $CFG_WORDEVENT_DA        = 0.3        ; p.da = 0.3
Global Const $CFG_WORDEVENT_FRICT_Y   = 0.7        ; p.frictY = 0.7 (frictX reste a 1)
Global Const $CFG_WORDEVENT_DARKEN    = -0.8       ; Color.brightnessInt(col, -0.8)
Global Const $CFG_WORDEVENT_GLOW_BLUR = 2          ; ... blurX / blurY du GlowFilter
Global Const $CFG_WORDEVENT_GLOW_GAIN = 4          ; ... son strength

; -------------------------------------------------------------------------------------
;  WORD - transcription LITTERALE de Fx.hx : Fx.word(iso, str, ?col, ?xOffset)
;  ([Fx.hx:224])
;
;    init();
;    var pt = iso.getHead();
;    var tf = man.createField(str, FBig, true);
;    tf.textColor = col;
;    //tf.filters = [ new flash.filters.GlowFilter(col,0.8, 4,4, 1) ];
;    tf.filters = [ new flash.filters.GlowFilter(0x0,0.7, 2,2, 4) ];
;    tf.x = Std.int( -tf.textWidth*0.5 + xOffset );
;
;    var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;    var p = new Particle(pt.x, pt.y);
;    p.reset();
;    p.dy = -14;
;    p.life = 20;
;    p.alpha = 0;
;    p.da = 0.3;
;    p.frictY = 0.7;
;    p.addChild(tf);
;    register(p);
;
;  MEME LOI DE MOUVEMENT QUE wordEvent, aux trois nombres pres qui sont identiques : les
;  deux fonctions ne different que par leur HALO et par le decalage xOffset. C'est aussi
;  le seul des six a passer par register() et non registerGlobal().
;
;  LE HALO EST NOIR, ET C'EST UN NO-OP ICI. GlowFilter(0x0, 0.7, 2,2, 4) sert cote Flash
;  a detacher le mot d'un fond clair : le halo ASSOMBRIT ce qui est derriere. La
;  composition du moteur est ADDITIVE sur fond noir (cf. §3.5 de PORTAGE-FX.md) : y
;  ajouter du noir n'ecrit rien, quel que soit son alpha. Le halo n'est donc PAS cuit
;  ($iBlur = 0 a l'appel de Text_GetSlot) - le cuire couterait un bitmap dans le cache et
;  un blit par frame pour un resultat identique au pixel pres. La ligne commentee du
;  source, elle, montre un halo colore essaye puis abandonne : elle n'est pas portee non
;  plus.
;
;  xOffset EST UN DECALAGE DU CHAMP, PAS DE LA PARTICULE, dans le source :
;  tf.x = Std.int(-textWidth*0.5 + xOffset). Le recentrage etant precalcule par slot de
;  cache (Text.au3), il est ici ajoute a l'abscisse de la PARTICULE. L'ecart tient a
;  l'arrondi : Int(-w*0.5 + xOffset) cote Haxe contre Int(x + xOffset) + Int(-w*0.5) ici,
;  soit au plus 1 px quand xOffset est fractionnaire - le seul site d'appel qui l'utilise
;  tire justement Lib.rnd(0,10,true) (iso/Student.hx:941).
;
;  ECART ASSUME SUR LA CHAINE : aucun. Contrairement a wordEvent, plusieurs sites d'appel
;  passent des litteraux ("...", "Oops!", "*chomp chomp*", "Awwww..." dans Manager.hx) :
;  le libelle de la demo est l'un d'eux, rien n'est reconstitue.
; -------------------------------------------------------------------------------------
Global Const $CFG_WORD_DEMO_TEXT  = "Oops!"        ; litteral de Manager.hx:5646
Global Const $CFG_WORD_OFFSET_Y   = 6              ; pt.y - 6
Global Const $CFG_WORD_DY         = -14            ; p.dy = -14
Global Const $CFG_WORD_LIFE       = 20             ; p.life = 20
Global Const $CFG_WORD_DA         = 0.3            ; p.da = 0.3
Global Const $CFG_WORD_FRICT_Y    = 0.7            ; p.frictY = 0.7 (frictX reste a 1)

; -------------------------------------------------------------------------------------
;  SYMBOLS - transcription LITTERALE de Fx.hx :
;  Fx.symbols(iso, c, count, ?col, ?slow, ?dx, ?dy)  ([Fx.hx:245])
;
;    init();
;    var pt = iso.getHead();
;    for(i in 0...count) {
;        var xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)];
;        var tf = man.createField(c, FSmall, true);
;        tf.textColor = col;
;        tf.x = Std.int( -tf.textWidth*0.5 );
;
;        var pt = man.buffer.localToGlobal(pt.x+xs[i%xs.length], pt.y);
;        var p = new Particle(pt.x+dx, pt.y+dy);
;        p.reset();
;        p.alpha = rnd(0.5, 1);
;        if( slow ) {
;            p.delay = rnd(0,3) + i*7;
;            p.dy = -rnd(0.8,1.5);
;            p.frictY = 0.96;
;            p.life = irnd(30,40);
;        }
;        else {
;            p.delay = rnd(0,1) + i*3;
;            p.dy = -rnd(6,12);
;            p.frictY = 0.7;
;            p.life = irnd(15,20);
;        }
;        p.addChild(tf);
;        registerGlobal(p);
;    }
;
;  LE PREMIER EFFET DE TEXTE A PLUSIEURS PARTICULES, et le premier a n'avoir AUCUN
;  filtre : le champ est nu, donc $iBlur = 0 et le cache ne cuit pas de halo. Le glow
;  global du moteur ne le rattrape pas non plus - le texte ne passe pas par la pyramide
;  (cf. le pave "HALO DES CHAMPS DE TEXTE" plus haut). Ces symboles n'ont donc, a juste
;  titre, aucun halo du tout.
;
;  LE MOTIF DE DISPERSION xs EST UN CYCLE, PAS UN TIRAGE. Le tableau vaut
;  [gauche, centre, droite] et la particule i prend l'entree i%3 : trois colonnes
;  regulieres, pas un nuage. Mais ATTENTION - le tableau est RECONSTRUIT a chaque tour,
;  donc ses TROIS tirages sont consommes a chaque particule alors qu'un seul est utilise.
;  Le portage les refait tous les trois pour garder la sequence aleatoire alignee sur
;  celle du Haxe (§6, etape 3).
;
;  DEUX REGIMES, ET ILS NE DIFFERENT PAS QUE PAR LA VITESSE :
;   - lent (slow = true, le regime de TOUS les sites d'appel du jeu) : dy de -0.8 a -1.5
;     sous frictY = 0.96, donc une montee de 20 a 37 px etalee sur une trentaine de
;     frames - le symbole flotte. delay = rnd(0,3) + i*7 espace les particules de 7
;     frames : six symboles couvrent 35 frames de naissances, plus 30 a 40 de vie
;     chacune, soit ~2,5 s pour l'effet entier.
;   - rapide : dy de -6 a -12 sous frictY = 0.7, donc 14 a 28 px en une dizaine de
;     frames, et delay = rnd(0,1) + i*3. C'est une gerbe, pas un flottement. AUCUN site
;     d'appel du jeu ne l'utilise (les six passent tous slow = true) ; il est porte parce
;     qu'il est dans le source.
;
;  LES DEUX DECALAGES dx / dy SONT DES CONSTANTES DU SITE D'APPEL, pas des vitesses :
;  Fx.hx les ajoute au point de naissance (Manager.hx:6511 passe dx = 34 pour decaler les
;  symboles sur un clavier, 6890 et 7043 passent dy = -25 et -14 pour les remonter).
;
;  L'ALPHA EST FIXE ET TIRE, cas unique parmi les effets de texte : rnd(0.5,1) sans da.
;  Les cinq autres partent de 0 avec da = 0.3. Les symboles ne font donc pas de fondu
;  entrant, ils apparaissent a une opacite deja etablie et inegale d'un symbole a l'autre.
; -------------------------------------------------------------------------------------
Global Const $CFG_SYMBOLS_XS_SIDE_MIN = 3          ; rnd(3,6) - les deux colonnes laterales
Global Const $CFG_SYMBOLS_XS_SIDE_MAX = 6
Global Const $CFG_SYMBOLS_XS_MID      = 1          ; rnd(0,1,true) - la colonne centrale, SIGNEE
Global Const $CFG_SYMBOLS_ALPHA_MIN   = 0.5        ; p.alpha = rnd(0.5,1), et da reste a 0
Global Const $CFG_SYMBOLS_ALPHA_MAX   = 1

; Regime LENT. Partage tel quel par words, qui rejoue exactement ces quatre lois (cf. le
; pave WORDS ci-dessous) : ce ne sont donc pas des constantes propres a symbols.
Global Const $CFG_SYMBOLS_SLOW_DELAY_MAX  = 3      ; delay = rnd(0,3) + i*7
Global Const $CFG_SYMBOLS_SLOW_DELAY_STEP = 7
Global Const $CFG_SYMBOLS_SLOW_DY_MIN     = 0.8    ; dy = -rnd(0.8,1.5)
Global Const $CFG_SYMBOLS_SLOW_DY_MAX     = 1.5
Global Const $CFG_SYMBOLS_SLOW_FRICT_Y    = 0.96
Global Const $CFG_SYMBOLS_SLOW_LIFE_MIN   = 30     ; life = irnd(30,40)
Global Const $CFG_SYMBOLS_SLOW_LIFE_MAX   = 40

; Regime RAPIDE. Aucun site d'appel du jeu ne l'emprunte.
Global Const $CFG_SYMBOLS_FAST_DELAY_MAX  = 1      ; delay = rnd(0,1) + i*3
Global Const $CFG_SYMBOLS_FAST_DELAY_STEP = 3
Global Const $CFG_SYMBOLS_FAST_DY_MIN     = 6      ; dy = -rnd(6,12)
Global Const $CFG_SYMBOLS_FAST_DY_MAX     = 12
Global Const $CFG_SYMBOLS_FAST_FRICT_Y    = 0.7
Global Const $CFG_SYMBOLS_FAST_LIFE_MIN   = 15     ; life = irnd(15,20)
Global Const $CFG_SYMBOLS_FAST_LIFE_MAX   = 20

; Le symbole et le compte de la DEMO : Manager.hx:8131, fx.symbols(ts(0), "z", 6, true) -
; le "z" du dormeur. C'est le seul site d'appel du jeu dont le libelle soit un LITTERAL
; et non un Tx (les cinq autres passent Tx.T_Speach, Tx.S_Whisper, ...).
Global Const $CFG_SYMBOLS_DEMO_TEXT  = "z"
Global Const $CFG_SYMBOLS_DEMO_COUNT = 6

; -------------------------------------------------------------------------------------
;  WORDS - transcription LITTERALE de Fx.hx : Fx.words(iso, wlist, count, spd)
;  ([Fx.hx:275])
;
;    init();
;    var pt = iso.getHead();
;    for(i in 0...count) {
;        var xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)];
;        var tf = man.createField(wlist[Std.random(wlist.length)], FSmall, true);
;        tf.x = Std.int( -tf.textWidth*0.5 );
;
;        var pt = man.buffer.localToGlobal(pt.x+xs[i%xs.length], pt.y);
;        var p = new Particle(pt.x, pt.y-20);
;        p.reset();
;        p.alpha = rnd(0.5, 1);
;        p.delay = (1/spd) * (rnd(0,3) + i*7);
;        p.dy = -rnd(0.8,1.5);
;        p.frictY = 0.96;
;        p.life = irnd(30,40);
;        p.addChild(tf);
;        registerGlobal(p);
;    }
;
;  C'EST symbols EN REGIME LENT, a trois differences pres - d'ou le partage des
;  $CFG_SYMBOLS_SLOW_* ci-dessus plutot qu'un second jeu de constantes identiques :
;   1. LE MOT EST TIRE dans une liste, une fois PAR PARTICULE. Chaque mot distinct occupe
;      son propre slot de cache (la cle est la chaine), et le tirage vient APRES les trois
;      de xs : l'ordre compte pour la comparaison ligne a ligne.
;   2. LE DELAI EST DIVISE PAR spd. C'est le seul parametre de cadence des six effets de
;      texte : a spd = 2 les naissances sont deux fois plus serrees, la vie et la vitesse
;      ne changent pas. Les sites d'appel vont de 1 a 2.
;   3. LA NAISSANCE EST 20 PX PLUS HAUT que la tete (pt.y - 20), et les decalages dx / dy
;      de symbols n'existent pas. Noter que le -20 s'applique APRES localToGlobal, donc
;      en pixels ecran comme le -6 de grade, xp, word et wordEvent.
;
;  LE CHAMP N'A PAS DE textColor, seul cas des six : il garde donc le 0xFFFFFF que
;  createField pose dans son TextFormat (Manager.hx:4417). Ce blanc n'est pas une valeur
;  par defaut de TextField - c'est bien celle du jeu. Aucun filtre ici non plus.
; -------------------------------------------------------------------------------------
Global Const $CFG_WORDS_BIRTH_OFFSET_Y = 20        ; new Particle(pt.x, pt.y-20)

; La liste, le compte et la cadence de la DEMO : Manager.hx:5151,
; fx.words(teacher, ["Bip"], 6, 2) - le seul site d'appel dont la liste soit litterale.
; AutoIt n'a pas de constante de type tableau : la liste arrive donc sous forme de chaine
; a separateurs et n'est decoupee qu'une fois, avant la boucle de l'emetteur.
Global Const $CFG_WORDS_LIST_SEP   = "|"
Global Const $CFG_WORDS_DEMO_LIST  = "Bip"
Global Const $CFG_WORDS_DEMO_COUNT = 6
Global Const $CFG_WORDS_DEMO_SPD   = 2

; -------------------------------------------------------------------------------------
;  ATTENTION - transcription LITTERALE de Fx.hx : Fx.attention(iso, raise)
;  ([Fx.hx:900])
;
;    init();
;    var col = raise ? 0x80FF00 : 0xD83027;
;    var a = new Sprite();
;    a.graphics.lineStyle(2, col, 1);
;    var w = 2;
;    a.graphics.moveTo(-w,0);
;    a.graphics.lineTo(0,-w);
;    a.graphics.lineTo(w,0);
;
;    a.graphics.moveTo(0,-w);
;    a.graphics.lineTo(0,w);
;
;    a.scaleY = raise ? 1 : -1;
;
;    var p = new Particle(iso.sprite.x-6, iso.sprite.y + iso.headY + (raise?5:-1));
;    p.addChild(a);
;    p.reset();
;    p.alpha = 0;
;    p.da = 0.15;
;    p.gy = 0.02 * (raise?-1:1);
;    p.life = 20;
;    p.filters = [new flash.filters.GlowFilter(0x0,1, 2,2, 3)];
;    register(p, BlendMode.NORMAL);
;
;  DEUX PARTICULES POUR UN SEUL EFFET, et c'est la regle de la brique polyligne : une
;  polyligne portee = un SOUS-CHEMIN, et ce graphics en compte deux (le chevron
;  moveTo/lineTo/lineTo, puis la tige moveTo/lineTo). Elles partagent la meme position, la
;  meme loi de mouvement et la meme vie : rien ne peut les desynchroniser.
;
;  LA FLECHE EST MINUSCULE : w = 2, donc un chevron de 4 px de large sur 2 de haut et une
;  tige de 4 px, tracee au stylo de 2 px. C'est le plus petit trace de tout le portage -
;  il se juge glow coupe et zoome, jamais a l'echelle 1:1.
;
;  ELLE N'A AUCUNE VITESSE INITIALE, seulement une gravite : dy = 0, gy = 0.02 SIGNE par
;  raise. Une fleche montante tombe vers le haut, une descendante vers le bas, et les deux
;  accelerent au lieu de ralentir - il n'y a pas de friction (reset() met frictX = frictY
;  = 1). Sur 20 frames de vie la derive totale ne fait que 0.02*20*21/2 = 4 px : la fleche
;  bouge a peine, elle se lit surtout par son fondu entrant (da = 0.15, donc ~7 frames
;  pour saturer, le plus lent des effets portes).
;
;  scaleY = -1 RETOURNE LE TRACE, il ne le deplace pas. Le portage nie donc les ordonnees
;  LOCALES des sommets, ce que le decalage vertical du point de naissance
;  (raise ? +5 : -1) vient ensuite completer.
;
;  ECART ASSUME : LE HALO NOIR EST UN NO-OP, exactement comme celui de word (cf. son
;  pave). GlowFilter(0x0, 1, 2,2, 3) est ici pose sur la PARTICULE et non sur un enfant,
;  mais le raisonnement ne change pas : la composition du moteur est additive sur fond
;  noir, ajouter du noir n'ecrit rien. Le halo des deux variantes est donc 0x000000, ce
;  qui fait passer le stylo de halo sans rien peindre - et c'est fidele, la fleche du SWF
;  n'a pas de lueur, elle a un contour sombre sur un decor clair.
; -------------------------------------------------------------------------------------
Global Const $CFG_ATTENTION_UP_COLOR    = 0x80FF00 ; raise = true
Global Const $CFG_ATTENTION_DOWN_COLOR  = 0xD83027 ; raise = false
Global Const $CFG_ATTENTION_GLOW_COLOR  = 0x000000 ; GlowFilter(0x0, ...) - no-op additif
Global Const $CFG_ATTENTION_HALF_W      = 2        ; var w = 2
Global Const $CFG_ATTENTION_PEN_WIDTH   = 2        ; lineStyle(2, col, 1)
Global Const $CFG_ATTENTION_OFFSET_X    = -6       ; iso.sprite.x - 6
Global Const $CFG_ATTENTION_OFFSET_UP   = 5        ; + (raise ? 5 : -1)
Global Const $CFG_ATTENTION_OFFSET_DOWN = -1
Global Const $CFG_ATTENTION_DA          = 0.15     ; p.da = 0.15
Global Const $CFG_ATTENTION_GY          = 0.02     ; p.gy = 0.02 * (raise ? -1 : 1)
Global Const $CFG_ATTENTION_LIFE        = 20       ; p.life = 20

; -------------------------------------------------------------------------------------
;  WATERSHINE - transcription LITTERALE de Fx.hx : Fx.waterShine(x, y, col)
;  ([Fx.hx:432])
;
;    var col = Color.saturationInt(col,0.5);
;    init();
;    var n = 50;
;    for(i in 0...n) {
;        var p = new Particle(x + 5 + rnd(0,6,true), y + rnd(0,20));
;        p.drawBox( rnd(10,15), 1, Color.lighten( col ,0.7 ), rnd(0.3, 0.6) );
;        p.reset();
;        p.delay = i*2 + rnd(0,5);
;        p.dsx = rnd(0, 0.05, true);
;        p.dx = rnd(0,0.5,true);
;        p.frictX = 0.9;
;        p.alpha = 0;
;        p.da = 0.05;
;        p.life = irnd(20,40);
;        p.filters = [ GlowFilter(col,1, 2,2, 2), GlowFilter(col,1, 8,8, 2) ];
;        register(p);
;    }
;
;  LE PREMIER EFFET PORTE DONT L'ECHELLE S'ANIME (brique "scale",
;  BRIQUES-BLOQUANTES.md §2), et le cas le plus simple qui soit : dsx seul, dsy et ds
;  nuls, donc seule la LARGEUR change. Le tirage est SIGNE (rnd(0,0.05,true)) : la moitie
;  des traits s'etirent, l'autre moitie se resorbent, et sur 40 frames de vie le facteur
;  va de 0 a 3 - certains traits doublent ou triplent, d'autres disparaissent avant leur
;  mort. C'est ce melange qui donne le miroitement.
;
;  UN RIDEAU, PAS UNE GERBE. delay = i*2 tient les 50 traits sur 100 frames Flash, soit
;  ~3,3 s : c'est le plus long etalement de tous les effets portes (godLight tenait
;  ~2,7 s), et une image isolee n'en montre qu'une poignee.
;
;  LE SEUL AMORTISSEMENT EST HORIZONTAL : frictX = 0.9, frictY reste a 1 (reset()). Comme
;  dy = 0 et gy = 0, il n'y a de toute facon aucun mouvement vertical - le trait glisse de
;  quelques pixels a gauche ou a droite puis s'immobilise.
;
;  Couleur : la boite porte lighten(saturationInt(col,0.5), 0.7), ses deux GlowFilter la
;  couleur saturee NUE - d'ou la variante $PAL_VAR_WATER_SHINE, dont le coeur est celui de
;  GODLIGHT et le halo celui de SHINE_MC. divineDoor a exactement la meme formule et
;  partage donc cette variante.
; -------------------------------------------------------------------------------------
Global Const $CFG_WATERSHINE_COUNT      = 50       ; var n = 50
Global Const $CFG_WATERSHINE_OFFSET_X   = 5        ; x + 5
Global Const $CFG_WATERSHINE_JITTER_X   = 6        ; + rnd(0,6,true)
Global Const $CFG_WATERSHINE_SPREAD_Y   = 20       ; y + rnd(0,20)
Global Const $CFG_WATERSHINE_SIZE_MIN   = 10       ; drawBox(rnd(10,15), 1, ...)
Global Const $CFG_WATERSHINE_SIZE_MAX   = 15
Global Const $CFG_WATERSHINE_BOX_HEIGHT = 1
Global Const $CFG_WATERSHINE_ALPHA_MIN  = 0.3      ; alpha du drawBox : rnd(0.3,0.6)
Global Const $CFG_WATERSHINE_ALPHA_MAX  = 0.6
Global Const $CFG_WATERSHINE_DELAY_STEP = 2        ; delay = i*2 + rnd(0,5)
Global Const $CFG_WATERSHINE_DELAY_RND  = 5
Global Const $CFG_WATERSHINE_DSX_MAX    = 0.05     ; dsx = rnd(0, 0.05, true) - SIGNE
Global Const $CFG_WATERSHINE_DX_MAX     = 0.5      ; dx = rnd(0, 0.5, true)  - SIGNE
Global Const $CFG_WATERSHINE_FRICT_X    = 0.9      ; frictX = 0.9 (frictY reste a 1)
Global Const $CFG_WATERSHINE_DA         = 0.05     ; p.da = 0.05
Global Const $CFG_WATERSHINE_LIFE_MIN   = 20       ; life = irnd(20,40)
Global Const $CFG_WATERSHINE_LIFE_MAX   = 40
Global Const $CFG_WATERSHINE_SATURATION = 0.5      ; Color.saturationInt(col, 0.5)
Global Const $CFG_WATERSHINE_LIGHTEN    = 0.7      ; Color.lighten(col, 0.7) - la boite

; -------------------------------------------------------------------------------------
;  DIVINEDOOR - transcription LITTERALE de Fx.hx : Fx.divineDoor(iso, col)
;  ([Fx.hx:457])
;
;    var col = Color.saturationInt(col,0.5);
;    init();
;    var ad = 150;
;    var ar = rad(ad);
;    var n = 50;
;    for(i in 0...n) {
;        var p = new Particle(iso.sprite.x + 5 + rnd(0,6,true), iso.sprite.y + rnd(0,20));
;        p.drawBox( rnd(10,30), 1, Color.lighten( col ,0.7 ), rnd(0.3, 0.6) );
;        p.reset();
;        p.delay = i*2 + rnd(0,5);
;        p.rotation = ad;
;        var s = rnd(0.1, 0.3);
;        p.dx = Math.cos(ar)*s;
;        p.dy = Math.sin(ar)*s;
;        p.alpha = 0;
;        p.da = 0.05;
;        p.life = irnd(20,40);
;        p.filters = [ GlowFilter(col,1, 2,2, 2), GlowFilter(col,1, 8,8, 2) ];
;        p.onUpdate = function() { p.scaleX = 1-p.time(); }
;        register(p);
;    }
;
;  LE JUMEAU DE waterShine, a trois differences pres : ses traits sont deux fois plus
;  longs (rnd(10,30) contre rnd(10,15)), ils sont tous ORIENTES ET LANCES a 150 degres
;  (waterShine ne pose aucune rotation et derive a l'horizontale), et leur echelle ne
;  suit pas un increment mais la VIE RESTANTE.
;
;  scaleX = 1 - time(), ET time() COMPTE L'ALPHA :
;
;      time() = 1 - (rlife + alpha) / (maxLife + 1)
;
;  Ce n'est donc pas 1 - life/maxLife. Le trait nait presque a sa pleine largeur
;  (maxLife/(maxLife+1), soit 0,95 a 0,98 selon la vie tiree), se resorbe a mesure qu'il
;  vit, et son fondu ENTRANT le fait meme s'allonger legerement au depart - l'alpha monte
;  de 0,05 par frame pendant que la vie descend de 1. Le portage n'a donc pas besoin du
;  hook onUpdate : les deux termes sont de l'etat deja present, c'est un champ DERIVE
;  ($PSCALE_TIME, cf. le pave "ECHELLE ANIMEE" de Particle.au3).
;
;  DEUX CONVERSIONS D'ANGLE SUR LE MEME 150 DEGRES, comme surprise : la direction passe
;  par le rad() du Haxe ($UTIL_LIB_RAD, avec son 3.1416), l'orientation de la boite par
;  la conversion exacte de Flash ($UTIL_DEG_TO_RAD).
;
;  Couleur : formule identique a waterShine, variante $PAL_VAR_WATER_SHINE partagee.
; -------------------------------------------------------------------------------------
Global Const $CFG_DIVINEDOOR_COUNT      = 50       ; var n = 50
Global Const $CFG_DIVINEDOOR_ANGLE_DEG  = 150      ; var ad = 150
Global Const $CFG_DIVINEDOOR_OFFSET_X   = 5        ; iso.sprite.x + 5
Global Const $CFG_DIVINEDOOR_JITTER_X   = 6        ; + rnd(0,6,true)
Global Const $CFG_DIVINEDOOR_SPREAD_Y   = 20       ; iso.sprite.y + rnd(0,20)
Global Const $CFG_DIVINEDOOR_SIZE_MIN   = 10       ; drawBox(rnd(10,30), 1, ...)
Global Const $CFG_DIVINEDOOR_SIZE_MAX   = 30
Global Const $CFG_DIVINEDOOR_BOX_HEIGHT = 1
Global Const $CFG_DIVINEDOOR_ALPHA_MIN  = 0.3      ; alpha du drawBox : rnd(0.3,0.6)
Global Const $CFG_DIVINEDOOR_ALPHA_MAX  = 0.6
Global Const $CFG_DIVINEDOOR_DELAY_STEP = 2        ; delay = i*2 + rnd(0,5)
Global Const $CFG_DIVINEDOOR_DELAY_RND  = 5
Global Const $CFG_DIVINEDOOR_SPEED_MIN  = 0.1      ; var s = rnd(0.1, 0.3)
Global Const $CFG_DIVINEDOOR_SPEED_MAX  = 0.3
Global Const $CFG_DIVINEDOOR_DA         = 0.05     ; p.da = 0.05
Global Const $CFG_DIVINEDOOR_LIFE_MIN   = 20       ; life = irnd(20,40)
Global Const $CFG_DIVINEDOOR_LIFE_MAX   = 40

; -------------------------------------------------------------------------------------
;  SACREDHALO - transcription LITTERALE de Fx.hx : Fx.sacredHalo(iso, col)
;  ([Fx.hx:487])
;
;    init();
;    var pt = iso.getHead();
;    for( i in 0...70 ) {
;        var p = new Particle( pt.x, pt.y-4 );
;        var a = -rnd(-1, 4.14);
;        p.reset();
;        p.graphics.lineStyle(1, 0xffffff, rnd(0.5, 1));
;        p.graphics.moveTo(14, 1);
;        p.graphics.lineTo(14, 0);
;        p.dr = rnd(0.1, 2) * (a<-1.57 ? 1 : -1);
;        p.dsx = -rnd(0.008, 0.010);
;        p.alpha = 0;
;        p.da = 0.07;
;        p.delay = i*0.3;
;        p.rotation = deg(a);
;        p.filters = [ GlowFilter(col,1, 8,8,5) ];
;        register(p);
;    }
;
;  UN POINT EN ORBITE, ET C'EST LA POLYLIGNE QUI LE PORTE. Le trace est
;  moveTo(14,1) / lineTo(14,0) : un segment de 1 px de long, a 1 px de large, DECALE de
;  14 px du centre. La particule, elle, nait sur la tete et ne bouge pas (dx = dy = 0,
;  aucune gravite) - elle TOURNE sur elle-meme (dr), et c'est cette rotation appliquee a
;  un sommet excentre qui fait tourner le point autour de la tete. Les sommets etant
;  stockes en coordonnees LOCALES, il n'y a eu aucun champ "rayon d'orbite" a ajouter.
;
;  L'ECHELLE FAIT RENTRER L'ORBITE. dsx = -rnd(0.008,0.010) reduit la coordonnee x des
;  deux sommets, donc le rayon : sur les 32 a 63 frames de vie du constructeur, le facteur
;  tombe a ~0,5 - la couronne se resserre en tournant. C'est le seul trace du portage dont
;  l'echelle s'anime, et la largeur du stylo n'y est PAS mise a l'echelle (cf. la boucle
;  d'emission des polylignes dans Particle.au3).
;
;  LE SENS DE ROTATION DEPEND DE L'ANGLE, et ce n'est pas un tirage de plus : a = -rnd(-1,
;  4.14) couvre [-4.14, 1] radians, et le signe de dr est +1 sous -1.57 rad, -1 au-dessus.
;  Les points de la moitie gauche de la couronne tournent donc dans un sens, ceux de la
;  moitie droite dans l'autre : les deux flux CONVERGENT au lieu de defiler.
;
;  LA VIE VIENT DU CONSTRUCTEUR, comme celle de cloud : l'effet ne pose pas life, et
;  reset() n'y touche pas (PORTAGE-FX §4) - donc 32 + Std.random(32), soit 32 a 63 frames.
;
;  delay = i*0.3 etale les 70 points sur 21 frames Flash (~0,7 s) : la couronne
;  s'allume presque d'un coup, contrairement au rideau de waterShine.
;
;  Couleur : le lineStyle est BLANC et le seul GlowFilter porte col - c'est exactement le
;  modele de Fx.explosion, donc $PAL_VAR_STANDARD, sans rien a ajouter a la palette.
; -------------------------------------------------------------------------------------
Global Const $CFG_SACREDHALO_COUNT      = 70       ; for( i in 0...70 )
Global Const $CFG_SACREDHALO_OFFSET_Y   = -4       ; new Particle(pt.x, pt.y-4)
Global Const $CFG_SACREDHALO_ANGLE_MIN  = -1       ; a = -rnd(-1, 4.14)
Global Const $CFG_SACREDHALO_ANGLE_MAX  = 4.14
Global Const $CFG_SACREDHALO_FLIP_ANGLE = -1.57    ; (a < -1.57 ? 1 : -1) - signe de dr
Global Const $CFG_SACREDHALO_ALPHA_MIN  = 0.5      ; alpha du lineStyle : rnd(0.5,1)
Global Const $CFG_SACREDHALO_ALPHA_MAX  = 1
Global Const $CFG_SACREDHALO_ORBIT_X    = 14       ; moveTo(14,1) / lineTo(14,0)
Global Const $CFG_SACREDHALO_SEG_Y0     = 1
Global Const $CFG_SACREDHALO_SEG_Y1     = 0
Global Const $CFG_SACREDHALO_PEN_WIDTH  = 1        ; lineStyle(1, ...)
Global Const $CFG_SACREDHALO_DR_MIN     = 0.1      ; dr = rnd(0.1, 2) * signe, en DEGRES
Global Const $CFG_SACREDHALO_DR_MAX     = 2
Global Const $CFG_SACREDHALO_DSX_MIN    = 0.008    ; dsx = -rnd(0.008, 0.010)
Global Const $CFG_SACREDHALO_DSX_MAX    = 0.010
Global Const $CFG_SACREDHALO_DA         = 0.07     ; p.da = 0.07
Global Const $CFG_SACREDHALO_DELAY_STEP = 0.3      ; delay = i*0.3
; life n'est PAS posee par l'effet : c'est celle du constructeur, 32 + Std.random(32),
; exactement comme cloud.
Global Const $CFG_SACREDHALO_LIFE_MIN   = 32
Global Const $CFG_SACREDHALO_LIFE_STEPS = 31       ; Std.random(32) -> 0..31

; -------------------------------------------------------------------------------------
;  NOTES - transcription LITTERALE de Fx.hx : Fx.notes(iso, count, spd)
;
;    var pt = iso.getHead();
;    for(i in 0...count) {
;        var xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)];
;        var pt = man.buffer.localToGlobal(pt.x+xs[i%xs.length], pt.y);
;        var p = new Particle(pt.x, pt.y-20);
;        var s = man.tiles.getSpriteRandom("note", Std.random);
;        s.setCenter(0.5,0.5);
;        p.addChild(s);
;        p.reset();
;        p.alpha = rnd(0.5, 1);
;        p.delay = (1/spd) * (rnd(0,3) + i*7);
;        p.dy = -rnd(0.8,1.5);
;        p.frictY = 0.96;
;        p.life = irnd(30,40);
;        p.onKill = function() { s.destroy(); }
;        registerGlobal(p);
;    }
;
;  Le PREMIER effet porte dont la particule est un SPRITE D'ATLAS et non une forme
;  vectorielle (brique "sprites", cf. Sprite.au3). Cinq points a ne pas lisser :
;
;   - LES TROIS COLONNES SONT TIREES A CHAQUE TOUR, et une seule est utilisee. xs est
;     reconstruit dans la boucle : trois rnd() par note, dont le seul retenu est
;     xs[i%3]. Les deux autres tirages sont consommes pour rien - les reproduire est
;     ce qui garde la comparaison ligne a ligne possible (PORTAGE-FX §6 etape 3).
;     Les colonnes sont donc, en cycle : a gauche (-rnd(3,6)), au centre a un pixel
;     pres (rnd(0,1,true)), a droite (rnd(3,6)).
;   - L'ALPHA EST TIRE UNE FOIS ET NE MONTE PAS. C'est le premier effet porte sans
;     da : rnd(0.5,1) tient toute la vie, puis la mort par life fait le fondu. Les
;     notes n'apparaissent donc pas, elles sont deja la.
;   - LE DELAI EST DIVISE PAR LA VITESSE, pas multiplie : spd = 1.2 au site d'appel
;     resserre les huit notes a 5,8 frames d'ecart au lieu de 7. C'est le seul
;     parametre de vitesse d'un effet porte qui agisse sur le TEMPS et non sur une
;     distance.
;   - frictY = 0.96 SANS gravite : la note monte de rnd(0.8,1.5) px/frame en
;     ralentissant asymptotiquement. Sa course totale vaut dy/(1-0.96) = 25*dy, soit
;     20 a 37 px - elle s'arrete, elle ne retombe pas.
;   - onKill NE FAIT QUE DETRUIRE LE SPRITE FLASH. Le moteur partage un slot d'atlas
;     immuable entre toutes les particules : il n'y a rien a liberer, et le hook tombe
;     sans Call(). C'est le deuxieme callback porte a cout nul apres l'onUpdate de
;     divineDoor (BRIQUES-BLOQUANTES §3).
;
;  Couleur : AUCUNE. La frame d'atlas porte ses propres pixels et l'effet ne la
;  reteinte pas ; l'index de palette de la particule n'est jamais lu. Aucun filtre non
;  plus, et les sprites ne passent pas par la chaine de glow : pas de halo ajoute,
;  contrairement a backSnow et bombParts (cf. le pave en tete de Sprite.au3).
;
;  localToGlobal est une conversion de repere Flash entre le buffer du jeu et la scene :
;  le moteur n'a qu'un repere, il n'y a rien a porter.
; -------------------------------------------------------------------------------------
Global Const $CFG_NOTES_COUNT         = 8     ; fx.notes(s, 8, 1.2) - le seul site d'appel
Global Const $CFG_NOTES_SPEED         = 1.2   ; spd : DIVISE le delai
Global Const $CFG_NOTES_OFFSET_Y      = -20   ; new Particle(pt.x, pt.y-20)
Global Const $CFG_NOTES_SPREAD_MIN    = 3     ; xs[0] = -rnd(3,6) ; xs[2] = rnd(3,6)
Global Const $CFG_NOTES_SPREAD_MAX    = 6
Global Const $CFG_NOTES_CENTER_JITTER = 1     ; xs[1] = rnd(0,1,true) - SIGNE
Global Const $CFG_NOTES_ALPHA_MIN     = 0.5   ; p.alpha = rnd(0.5,1), et PAS de da
Global Const $CFG_NOTES_ALPHA_MAX     = 1
Global Const $CFG_NOTES_DELAY_RND     = 3     ; delay = (1/spd) * (rnd(0,3) + i*7)
Global Const $CFG_NOTES_DELAY_STEP    = 7
Global Const $CFG_NOTES_SPEED_Y_MIN   = 0.8   ; dy = -rnd(0.8,1.5)
Global Const $CFG_NOTES_SPEED_Y_MAX   = 1.5
Global Const $CFG_NOTES_FRICT_Y       = 0.96
Global Const $CFG_NOTES_LIFE_MIN      = 30    ; life = irnd(30,40)
Global Const $CFG_NOTES_LIFE_MAX      = 40

; -------------------------------------------------------------------------------------
;  DONE - transcription LITTERALE de Fx.hx : Fx.done(iso, col)
;
;    // Paillettes tombantes
;    var pt = iso.getHead();
;    for(i in 0...15) {
;        var p = new Particle(pt.x + rnd(0,10,true), pt.y - rnd(15,35));
;        p.reset();
;        p.drawBox(1,1, 0xffffff, rnd(0.5,1));
;        p.dy = rnd(0.3, 0.7);
;        p.alpha = 0;
;        p.da = 0.1;
;        p.frictY = rnd(0.97, 0.99);
;        p.delay = i*1.2 + rnd(0,4);
;        p.life = rnd(32,64);
;        p.filters = [ new GlowFilter(col,1, 4,4, 4) ];
;        register(p, BlendMode.ADD);
;    }
;    // Lumiere divine
;    var a = 1.57;
;    for(i in 0...10) {
;        var p = new Particle(iso.sprite.x + rnd(0,8,true), iso.sprite.y - rnd(10,40));
;        p.drawBox(rnd(15,20),1, Color.lighten( col ,0.4 ), rnd(0.5, 1));
;        p.reset();
;        p.delay = rnd(0,5);
;        p.rotation = deg(a);
;        var s = rnd(0.2, 0.3);
;        p.dx = Math.cos(a)*s;
;        p.dy = Math.sin(a)*s;
;        p.alpha = 0;
;        p.da = 0.05;
;        p.delay = i*3 + rnd(0,3);
;        p.life = irnd(40,80);
;        p.filters = [ new BlurFilter(8,8), new GlowFilter(col,1, 8,8, 1) ];
;        register(p);
;    }
;    // lumiere au sol
;    back();
;    var pt = iso.getFeet();
;    var p = new Particle(pt.x, pt.y);
;    p.reset();
;    p.drawCircle(15, 0xffffff, 0.7);
;    p.alpha = 0;
;    p.da = 0.05;
;    p.scaleY = 0.5;
;    p.life = 140;
;    p.filters = [ new BlurFilter(16,8) ];
;    register(p, BlendMode.OVERLAY);
;
;  TROIS GROUPES ET TROIS ANCRAGES DIFFERENTS, ce qui est unique parmi les effets
;  portes : les paillettes partent de la TETE, les rayons du SPRITE NU, le disque des
;  PIEDS. Le site d'appel (Manager.hx:4632, une montee de niveau) passe un Student,
;  dont headY vaut 12 (PORTAGE-FX §10.3) : l'emetteur recoit donc le point du sprite et
;  applique lui-meme +12 et +24.
;
;  Points a ne pas lisser :
;
;   - LE DELAI DES RAYONS EST TIRE DEUX FOIS. p.delay = rnd(0,5) puis, cinq lignes plus
;     bas, p.delay = i*3 + rnd(0,3) : le premier tirage est consomme et ECRASE. Il est
;     reproduit pour garder l'ordre des tirages (cf. notes ci-dessus).
;   - LES RAYONS SONT VERTICAUX ET DESCENDENT. a = 1.57 rad, donc rotation = deg(a) et
;     (dx, dy) = (cos a, sin a)*s ~ (0, +s) : une barre de 15 a 20 px DEBOUT qui glisse
;     vers le bas de 0,2 a 0,3 px/frame. Ce n'est pas une gerbe, c'est un rideau.
;   - LE DISQUE AU SOL EST UNE ELLIPSE. scaleY = 0.5 sur un drawCircle(15) : 30 px de
;     large, 15 de haut. C'est le premier usage porte d'une echelle STATIQUE (aucun ds),
;     et il passe par la brique "scale" plutot que par un rayon pre-aplati - le modele
;     reste "un rayon, que l'echelle multiplie".
;   - SA VIE EST DE 140 FRAMES, soit ~4,7 s : il survit largement aux deux autres
;     groupes, qui s'eteignent en 2 a 3 s.
;
;  Couleurs : les paillettes sont blanches sous un halo col ($PAL_VAR_STANDARD, le
;  modele de Fx.explosion) ; les rayons portent lighten(col, 0.4) avec un halo col nu
;  ($PAL_VAR_DONE_RAY) ; le disque est blanc et son seul filtre est un BlurFilter, sans
;  teinte propre - son halo est donc le disque floute, blanc lui aussi, ce qui est
;  exactement $PAL_VAR_SNOW (coeur et halo 0xFFFFFF fixes) : il la reutilise.
;
;  ECART ASSUME - LE BLEND OVERLAY DU DISQUE N'EST PAS PORTE. Le moteur n'a qu'un blend
;  global, additif. Ce n'est pas seulement une simplification : sur le fond NOIR de la
;  demo, overlay(0, s) = 0 pour tout s, donc le disque de Flash n'ecrirait rien du tout
;  et l'effet serait invisible. Le porter en additif est le seul moyen de le verifier a
;  l'oeil ; dans le jeu il se pose sur un decor clair, ou OVERLAY renforce le contraste
;  du sol au lieu de l'eclaircir. Meme nature d'ecart que le MULTIPLY de dustGround.
; -------------------------------------------------------------------------------------
Global Const $CFG_DONE_HEAD_Y          = 12   ; getHead() d'un Student : sprite.y + 12
Global Const $CFG_DONE_FEET_Y          = 24   ; getFeet() : sprite.y + 24
; Groupe 1 - les paillettes tombantes.
Global Const $CFG_DONE_DUST_COUNT      = 15   ; for(i in 0...15)
Global Const $CFG_DONE_DUST_JITTER_X   = 10   ; pt.x + rnd(0,10,true) - SIGNE
Global Const $CFG_DONE_DUST_RISE_MIN   = 15   ; pt.y - rnd(15,35)
Global Const $CFG_DONE_DUST_RISE_MAX   = 35
Global Const $CFG_DONE_DUST_SIZE       = 1    ; drawBox(1,1, 0xffffff, rnd(0.5,1))
Global Const $CFG_DONE_DUST_ALPHA_MIN  = 0.5
Global Const $CFG_DONE_DUST_ALPHA_MAX  = 1
Global Const $CFG_DONE_DUST_SPEED_Y_MIN = 0.3 ; dy = rnd(0.3,0.7) - vers le BAS
Global Const $CFG_DONE_DUST_SPEED_Y_MAX = 0.7
Global Const $CFG_DONE_DUST_DA         = 0.1
Global Const $CFG_DONE_DUST_FRICT_Y_MIN = 0.97 ; frictY = rnd(0.97,0.99), par particule
Global Const $CFG_DONE_DUST_FRICT_Y_MAX = 0.99
Global Const $CFG_DONE_DUST_DELAY_STEP = 1.2  ; delay = i*1.2 + rnd(0,4)
Global Const $CFG_DONE_DUST_DELAY_RND  = 4
Global Const $CFG_DONE_DUST_LIFE_MIN   = 32   ; life = rnd(32,64) - tirage FLOTTANT
Global Const $CFG_DONE_DUST_LIFE_MAX   = 64
; Groupe 2 - la lumiere divine.
Global Const $CFG_DONE_RAY_COUNT       = 10   ; for(i in 0...10)
Global Const $CFG_DONE_RAY_JITTER_X    = 8    ; sprite.x + rnd(0,8,true)
Global Const $CFG_DONE_RAY_RISE_MIN    = 10   ; sprite.y - rnd(10,40)
Global Const $CFG_DONE_RAY_RISE_MAX    = 40
Global Const $CFG_DONE_RAY_SIZE_MIN    = 15   ; drawBox(rnd(15,20), 1, ...)
Global Const $CFG_DONE_RAY_SIZE_MAX    = 20
Global Const $CFG_DONE_RAY_BOX_HEIGHT  = 1
Global Const $CFG_DONE_RAY_ALPHA_MIN   = 0.5  ; alpha du drawBox : rnd(0.5,1)
Global Const $CFG_DONE_RAY_ALPHA_MAX   = 1
Global Const $CFG_DONE_RAY_ANGLE       = 1.57 ; var a = 1.57 : la barre est DEBOUT
Global Const $CFG_DONE_RAY_SPEED_MIN   = 0.2  ; s = rnd(0.2,0.3)
Global Const $CFG_DONE_RAY_SPEED_MAX   = 0.3
Global Const $CFG_DONE_RAY_DA          = 0.05
Global Const $CFG_DONE_RAY_DELAY_FIRST = 5    ; p.delay = rnd(0,5) - tirage ECRASE
Global Const $CFG_DONE_RAY_DELAY_STEP  = 3    ; p.delay = i*3 + rnd(0,3)
Global Const $CFG_DONE_RAY_DELAY_RND   = 3
Global Const $CFG_DONE_RAY_LIFE_MIN    = 40   ; life = irnd(40,80)
Global Const $CFG_DONE_RAY_LIFE_MAX    = 80
Global Const $CFG_DONE_RAY_LIGHTEN     = 0.4  ; Color.lighten(col, 0.4) sur la boite
; Groupe 3 - le disque au sol.
Global Const $CFG_DONE_DISC_RADIUS     = 15   ; drawCircle(15, 0xffffff, 0.7)
Global Const $CFG_DONE_DISC_ALPHA      = 0.7
Global Const $CFG_DONE_DISC_DA         = 0.05
Global Const $CFG_DONE_DISC_SCALE_Y    = 0.5  ; p.scaleY = 0.5 : une ellipse 30x15
Global Const $CFG_DONE_DISC_LIFE       = 140

; -------------------------------------------------------------------------------------
;  ORB - transcription LITTERALE de Fx.hx : Fx.orb(mc, cx, cy)
;
;    if( Const.LOWQ ) return;
;    mc.cacheAsBitmap = false;
;    var r = man.hud._maskFeu.scaleY;
;    // Bulles
;    for(i in 0...irnd(1,2)) {
;        var a = rnd(0.3, 2.84);
;        var d = rnd(15, 22);
;        var x = cx+Math.cos(a)*d;
;        var p = new Particle(x, cy+Math.sin(a)*d);
;        p.reset();
;        p.graphics.lineStyle(1, 0xFFFFFF, rnd(0.2, 0.6), LineScaleMode.NONE);
;        p.graphics.drawCircle(0, 0, rnd(0.5, 1.2));
;        p.delay = i*2;
;        p.alpha = 0;
;        p.da = 0.1;
;        p.dy = r<=0.6 ? -rnd(0.3, 0.5) : -rnd(0.1, 0.3);
;        p.life = irnd(20,40);
;        p.pixel = false;
;        registerInto(mc, p, BlendMode.OVERLAY);
;        var t = rnd(0,3.14);
;        var os = r<=0.7 ? rnd(0.5, 1) : 0;
;        p.onUpdate = function() {
;            t+=rnd(0.07,0.14);
;            p.x = x+Math.cos(t*3.14)*os;
;            if( p.y<= cy+22-man.hud._maskFeu.height ) p.destroy();
;        }
;    }
;    // Surface
;    var n = r<=0.6 ? irnd(5,8) : irnd(1,3);
;    var tries = 20;
;    if( r>0.95 || r<0.05 ) n = 0;
;    while(n>0 && tries-->0) {
;        var x = cx + rnd(0,20,true);
;        var y = cy + 21-man.hud._maskFeu.height+2;
;        if( Lib.distance(x,y,cx,cy)>=21 ) continue;
;        var p = new Particle(x,y);
;        p.reset();
;        p.pixel = false;
;        p.graphics.beginFill(Color.capBrightnessInt(Const.HEAL_TXT_COLOR, 0.9), rnd(0.7,0.9));
;        p.graphics.drawCircle(0, 0, r<=0.6 ? rnd(0.7, 2) : rnd(0.5, 1.6));
;        p.alpha = 0;
;        p.da = rnd(0.1, 0.2);
;        p.gy = -rnd(0, 0.008);
;        p.life = irnd(5,15);
;        p.filters = [ new BlurFilter(2,4) ];
;        registerInto(mc, p, BlendMode.NORMAL);
;        n--;
;    }
;    // Fumee
;    if( r < 0.7 ) {
;        var tries = 20;
;        var n = (r<=0.6) ? irnd(2,6) : Std.random(2);
;        if( r>0.95 || r<0.02 ) n = 0;
;        while(n>0 && tries-->0) {
;            var x = cx + rnd(0,18,true);
;            var y = cy + 21-man.hud._maskFeu.height+1;
;            if( Lib.distance(x,y,cx,cy)>=21 ) continue;
;            var p = new Particle(x,y);
;            p.reset();
;            p.pixel = false;
;            p.graphics.beginFill(0xffffff, (r<=0.5 ? 0.2 : 0) + rnd(0.1, 0.2));
;            p.graphics.drawCircle(0, 0, rnd(1, 3));
;            p.alpha = 0;
;            p.da = rnd(0.05, 0.10);
;            p.gy = -rnd(0.03, 0.04);
;            p.life = irnd(10,20);
;            p.filters = [ new BlurFilter(8,8) ];
;            registerInto(mc, p, BlendMode.NORMAL);
;            n--;
;        }
;    }
;
;  L'EFFET LE PLUS LIE AU HUD DU JEU, et le seul dont la geometrie doive etre RECONSTITUEE
;  plutot que recopiee. Tout depend de _maskFeu, le masque qui remplit la jauge de vie :
;  son scaleY est le TAUX DE REMPLISSAGE r, et sa height la hauteur du liquide en pixels.
;  Aucun des deux n'est dans les sources - ils viennent du .fla. Deux choses s'en
;  deduisent pourtant sans ambiguite :
;
;   - LE RAYON DE L'ORBE EST 21. Les deux boucles de placement rejettent tout point a
;     distance >= 21 du centre (Lib.distance(x,y,cx,cy)>=21) : l'orbe est un disque de
;     21 px de rayon centre sur (cx, cy).
;   - LA HAUTEUR DU MASQUE A PLEIN VAUT 42, soit le DIAMETRE. La surface du liquide est
;     posee a y = cy + 21 - height : a r = 1 elle doit atteindre le haut de l'orbe, donc
;     cy - 21, ce qui impose height(1) = 42. La hauteur suit ensuite le remplissage
;     (height = 42*r), et la surface descend de cy-21 a cy+21 quand r tombe de 1 a 0.
;
;  Le taux de remplissage devient donc un PARAMETRE EXPLICITE de l'emetteur, comme les
;  RWID / RHEI inconnus de row et de streetSnow. C'est lui qui commande tout le reste :
;
;      r <= 0.6   jauge basse : 5 a 8 gouttes de surface, 2 a 6 bouffees de fumee,
;                 bulles rapides. L'orbe "bouillonne".
;      r <= 0.7   la fumee existe encore, mais 0 ou 1 bouffee ; les bulles oscillent.
;      r > 0.7    plus de fumee, plus d'oscillation : 1 a 3 gouttes, bulles lentes.
;      r > 0.95   ni gouttes ni fumee : la jauge pleine est calme.
;      r < 0.05   ni gouttes ; r < 0.02 : ni fumee non plus. La jauge vide s'eteint.
;
;  Points a ne pas lisser :
;
;   - LES BULLES NAISSENT SUR UN ARC, PAS N'IMPORTE OU. a = rnd(0.3, 2.84) balaye ~145
;     degres et d = rnd(15,22) reste pres du bord : elles apparaissent dans la moitie
;     BASSE de l'orbe (sin a > 0 sur tout l'arc, donc cy + sin(a)*d est sous le centre).
;   - LE TIRAGE tries EST DECREMENTE A CHAQUE TOUR, succes compris (tries-- > 0), et n
;     seulement sur un succes : un remplissage qui rejette beaucoup de points rend moins
;     de particules que demande. Ce n'est pas un bug a corriger, c'est le budget.
;   - capBrightnessInt(0xE32857, 0.9) NE CHANGE RIEN. Le cap porte sur la luminosite HSL
;     au sens de Color.hx, c'est-a-dire max(r,g,b)/255 = 0xE3/255 = 0.890 < 0.9 : la
;     couleur ressort telle quelle. Aucune fonction de couleur a ajouter.
;   - pixel = false. Le moteur n'arrondit JAMAIS les positions des formes vectorielles
;     (seuls les blits de texte et de sprite le font, et pour une autre raison) : ce
;     champ est donc deja satisfait, il n'y a rien a porter.
;
;  ECARTS ASSUMES, les trois premiers sur les bulles :
;
;   1. L'OSCILLATION HORIZONTALE DE onUpdate N'EST PAS PORTEE. Elle vaut
;      x = x0 + cos(t*3.14)*os avec os = rnd(0.5,1) sous r = 0.7 et ZERO au-dessus,
;      soit un tremblement de MOINS D'UN PIXEL sur une bulle de 1 a 2 px de diametre,
;      nul des que la jauge passe 70 %. Le porter demanderait quatre champs par
;      particule (amplitude, frequence, phase, abscisse d'origine) pour un effet
;      invisible a l'echelle 1:1.
;   2. LE p.destroy() DU PLAFOND EST PORTE, MAIS PAR LA VIE. La bulle meurt quand elle
;      atteint la surface du liquide (y <= cy + 22 - height). Or son mouvement est
;      EXACTEMENT lineaire - reset() met gy a 0, frictY a 1, et rien ne les change -
;      donc le nombre de frames jusqu'au plafond se calcule a l'emission :
;      (y - plafond) / |dy|. La vie est plafonnee a cette valeur : la bulle s'arrete au
;      meme endroit, a ceci pres qu'elle s'y eteint en fondu au lieu de disparaitre net.
;      C'est le troisieme callback porte sans Call(), et le premier a l'etre par un
;      calcul a l'emission plutot que par un champ derive.
;   3. LE BLEND OVERLAY DES BULLES n'est pas porte, comme le disque de done : sur fond
;      noir il n'ecrirait rien.
;   4. LE DISQUE CONFINE AUSSI LA SUITE DU VOL, pas seulement la naissance (issue
;      #1004). Le source ne testait la distance qu'au placement, et sur le seul CENTRE
;      de la particule : une bulle nee pres du bord en sortait par le cote des les
;      premieres frames de montee, la fumee (gy = -0.03 a -0.04, vie jusqu'a 20) par le
;      haut, et les disques de 3 px de rayon debordaient de leur propre bord. Rien de
;      cela ne se voyait tant qu'un patch de hudOver etait re-blitte par-dessus l'orbe :
;      son pourtour opaque faisait masque. Le patch supprime, le debordement est apparu
;      a l'ecran. La contrainte est donc devenue une contrainte de VIE, dans l'esprit de
;      l'ecart 2 : le rayon du cercle dessine est retire du rayon utile, et chaque
;      particule connait a l'emission le nombre de frames qui la separent du bord
;      (Fx_OrbFramesToRise / Fx_OrbTopY, dans OrbGeom.au3, avec leur suite de tests).
;      Consequence a ne pas prendre pour un bug : les bulles nees pres du bord vivent
;      moins longtemps que celles du centre.
; -------------------------------------------------------------------------------------
Global Const $CFG_ORB_RADIUS           = 21   ; Lib.distance(...) >= 21 : rayon de l'orbe
Global Const $CFG_ORB_MASK_HEIGHT      = 42   ; hauteur du masque a plein = le DIAMETRE
Global Const $CFG_ORB_SURFACE_Y        = 21   ; y = cy + 21 - height (+2 ou +1 ensuite)
Global Const $CFG_ORB_TRIES            = 20   ; var tries = 20, pour les deux boucles
Global Const $CFG_ORB_DEMO_FILL        = 0.5  ; r par defaut : la jauge qui bouillonne
; DILATATION DU TEMPS DE L'EFFET (US #944). Seul ecart volontaire au portage : le SWF
; tournait a 1:1, l'orbe du HUD est agrandie deux fois par $WORLD_RENDER_SCALE et son
; bouillonnement paraissait donc deux fois trop nerveux. Le facteur multiplie les
; VITESSES (dy, gy), les FONDUS (da) et le decalage d'eclosion des bulles, et divise les
; VIES d'autant : chaque particule parcourt exactement le meme chemin, en deux fois plus
; de temps. 1 = les valeurs du SWF, telles quelles. Ne jamais mettre 0 (division).
Global Const $CFG_ORB_SPEED_SCALE      = 0.5
; ALPHA GLOBAL DE L'EFFET (US #944), second ecart volontaire. Multiplie l'alphaMax des
; trois couches, donc l'alpha FINAL de chaque particule ($fAlpha * $fAlphaMax au trace) :
; c'est un simple facteur d'opacite, sans effet sur les durees (da anime $fAlpha, pas
; alphaMax). La composition etant ADDITIVE, la moitie d'alpha vaut la moitie de ce que
; l'effet ajoute au HUD. 1 = les valeurs du SWF.
Global Const $CFG_ORB_ALPHA_SCALE      = 0x40 / 0xFF
; Les bulles.
Global Const $CFG_ORB_BUBBLE_MIN       = 1    ; for(i in 0...irnd(1,2))
Global Const $CFG_ORB_BUBBLE_MAX       = 2
Global Const $CFG_ORB_BUBBLE_ANGLE_MIN = 0.3  ; a = rnd(0.3, 2.84) : la moitie BASSE
Global Const $CFG_ORB_BUBBLE_ANGLE_MAX = 2.84
Global Const $CFG_ORB_BUBBLE_DIST_MIN  = 15   ; d = rnd(15,22)
Global Const $CFG_ORB_BUBBLE_DIST_MAX  = 22
Global Const $CFG_ORB_BUBBLE_R_MIN     = 0.5  ; drawCircle(0,0, rnd(0.5,1.2)) - CONTOUR
Global Const $CFG_ORB_BUBBLE_R_MAX     = 1.2
Global Const $CFG_ORB_BUBBLE_PEN_ALPHA_MIN = 0.2 ; lineStyle(1, 0xFFFFFF, rnd(0.2,0.6))
Global Const $CFG_ORB_BUBBLE_PEN_ALPHA_MAX = 0.6
Global Const $CFG_ORB_BUBBLE_PEN_WIDTH = 1
Global Const $CFG_ORB_BUBBLE_DELAY_STEP = 2   ; delay = i*2
Global Const $CFG_ORB_BUBBLE_DA        = 0.1
Global Const $CFG_ORB_BUBBLE_FAST_FILL = 0.6  ; r<=0.6 ? -rnd(0.3,0.5) : -rnd(0.1,0.3)
Global Const $CFG_ORB_BUBBLE_FAST_MIN  = 0.3
Global Const $CFG_ORB_BUBBLE_FAST_MAX  = 0.5
Global Const $CFG_ORB_BUBBLE_SLOW_MIN  = 0.1
Global Const $CFG_ORB_BUBBLE_SLOW_MAX  = 0.3
Global Const $CFG_ORB_BUBBLE_LIFE_MIN  = 20   ; life = irnd(20,40), PLAFONNEE au plafond
Global Const $CFG_ORB_BUBBLE_LIFE_MAX  = 40
Global Const $CFG_ORB_BUBBLE_CEIL_Y    = 22   ; destroy si y <= cy + 22 - height
; La surface.
Global Const $CFG_ORB_SURF_DENSE_FILL  = 0.6  ; r<=0.6 ? irnd(5,8) : irnd(1,3)
Global Const $CFG_ORB_SURF_DENSE_MIN   = 5
Global Const $CFG_ORB_SURF_DENSE_MAX   = 8
Global Const $CFG_ORB_SURF_N_MIN       = 1
Global Const $CFG_ORB_SURF_N_MAX       = 3
Global Const $CFG_ORB_SURF_FILL_HI     = 0.95 ; if( r>0.95 || r<0.05 ) n = 0
Global Const $CFG_ORB_SURF_FILL_LO     = 0.05
Global Const $CFG_ORB_SURF_JITTER_X    = 20   ; x = cx + rnd(0,20,true)
Global Const $CFG_ORB_SURF_OFFSET_Y    = 2    ; y = cy + 21 - height + 2
Global Const $CFG_ORB_SURF_R_DENSE_MIN = 0.7  ; r<=0.6 ? rnd(0.7,2) : rnd(0.5,1.6)
Global Const $CFG_ORB_SURF_R_DENSE_MAX = 2
Global Const $CFG_ORB_SURF_R_MIN       = 0.5
Global Const $CFG_ORB_SURF_R_MAX       = 1.6
Global Const $CFG_ORB_SURF_ALPHA_MIN   = 0.7  ; beginFill(..., rnd(0.7,0.9))
Global Const $CFG_ORB_SURF_ALPHA_MAX   = 0.9
Global Const $CFG_ORB_SURF_DA_MIN      = 0.1  ; da = rnd(0.1,0.2)
Global Const $CFG_ORB_SURF_DA_MAX      = 0.2
Global Const $CFG_ORB_SURF_GY_MAX      = 0.008 ; gy = -rnd(0, 0.008) : monte tres lentement
Global Const $CFG_ORB_SURF_LIFE_MIN    = 5    ; life = irnd(5,15)
Global Const $CFG_ORB_SURF_LIFE_MAX    = 15
; capBrightnessInt(HEAL_TXT_COLOR, 0.9) = HEAL_TXT_COLOR : le cap ne mord pas, cf. le pave.
Global Const $CFG_ORB_SURF_COLOR       = 0xE32857
; La fumee.
Global Const $CFG_ORB_SMOKE_FILL_MAX   = 0.7  ; if( r < 0.7 )
Global Const $CFG_ORB_SMOKE_DENSE_FILL = 0.6  ; r<=0.6 ? irnd(2,6) : Std.random(2)
Global Const $CFG_ORB_SMOKE_DENSE_MIN  = 2
Global Const $CFG_ORB_SMOKE_DENSE_MAX  = 6
Global Const $CFG_ORB_SMOKE_N_MAX      = 1    ; Std.random(2) -> 0 ou 1
Global Const $CFG_ORB_SMOKE_FILL_HI    = 0.95 ; if( r>0.95 || r<0.02 ) n = 0
Global Const $CFG_ORB_SMOKE_FILL_LO    = 0.02
Global Const $CFG_ORB_SMOKE_JITTER_X   = 18   ; x = cx + rnd(0,18,true)
Global Const $CFG_ORB_SMOKE_OFFSET_Y   = 1    ; y = cy + 21 - height + 1
Global Const $CFG_ORB_SMOKE_R_MIN      = 1    ; drawCircle(0,0, rnd(1,3))
Global Const $CFG_ORB_SMOKE_R_MAX      = 3
Global Const $CFG_ORB_SMOKE_BOOST_FILL = 0.5  ; (r<=0.5 ? 0.2 : 0) + rnd(0.1,0.2)
Global Const $CFG_ORB_SMOKE_BOOST      = 0.2
Global Const $CFG_ORB_SMOKE_ALPHA_MIN  = 0.1
Global Const $CFG_ORB_SMOKE_ALPHA_MAX  = 0.2
Global Const $CFG_ORB_SMOKE_DA_MIN     = 0.05 ; da = rnd(0.05,0.10)
Global Const $CFG_ORB_SMOKE_DA_MAX     = 0.10
Global Const $CFG_ORB_SMOKE_GY_MIN     = 0.03 ; gy = -rnd(0.03,0.04)
Global Const $CFG_ORB_SMOKE_GY_MAX     = 0.04
Global Const $CFG_ORB_SMOKE_LIFE_MIN   = 10   ; life = irnd(10,20)
Global Const $CFG_ORB_SMOKE_LIFE_MAX   = 20

; -------------------------------------------------------------------------------------
;  SAND - transcription LITTERALE de Fx.hx : Fx.sand(mc, x, y, col)
;
;    for(i in 0...15) {
;        var p = new Particle(x+rnd(0,1,true), y+rnd(0,1,true)-19);
;        p.reset();
;        p.drawBox(1,1,col, rnd(0.2,0.4));
;        p.groundY = man.hud._bottom.y-2-22;
;        p.bounce = 0.1;
;        p.life = 35;
;        p.onBounce = function() {
;            p.dx = rnd(0.1, 0.3, true);
;            p.dy = rnd(0.1, 0.3);
;            p.groundY = y;
;            p.gy = 0;
;        }
;        p.gy = rnd(0.03, 0.05);
;        p.delay = i*2+rnd(0,8);
;        registerInto(mc, p, BlendMode.NORMAL);
;    }
;
;  Le PREMIER effet porte a COLLISION SOL (brique "ground", BRIQUES-BLOQUANTES §1), et
;  le seul des cinq qu'elle debloque a poser aussi un onBounce.
;
;  CE QUE FAIT LE REBOND, DANS L'ORDRE. La boucle de mt.deepnight.Particle applique
;  d'abord son propre rebond (dy = -dy*bounce ; ry = groundY-1), PUIS appelle onBounce -
;  qui reecrit dy par-dessus. Le coefficient 0.1 ne sert donc qu'a une chose : rien.
;  Ce qui reste du rebond, c'est le recentrage a groundY-1 et le passage par la recette :
;
;      dx = rnd(0.1,0.3) SIGNE     un pas lateral aleatoire, retire a CHAQUE rebond
;      dy = rnd(0.1,0.3)           vers le BAS, donc le grain repart aussitot en appui
;      groundY = y                 le sol devient l'ordonnee de l'appelant
;      gy = 0                      plus de gravite : la vitesse ne monte plus
;
;  Comme dy redevient positif et que le grain est deja sous le nouveau sol, le test
;  repasse a chaque frame : le grain GRENAILLE sur place, un pas de 0,1 a 0,3 px a
;  gauche ou a droite par frame, jusqu'a ce que ses 35 frames de vie s'epuisent. C'est
;  du sable qui se pose, pas une balle qui rebondit - et c'est pour cela que le hook
;  n'est pas reductible a un champ : la recette retire ses tirages a chaque appel.
;
;  PORTE EN RECETTE TYPEE, PAS EN Call(). Le rebond est un chemin FROID (la branche
;  n'est atteinte que sous un sol reel, et le test lui-meme est derriere le drapeau
;  hoiste de la brique) : ce qui compte est que le discriminant de recette reste hors du
;  tronc commun, pas le cout d'un appel. Cf. le pave "COLLISION SOL" de Particle.au3.
;
;  LE SOL N'EST PAS DANS LES SOURCES. hud._bottom.y vient du .fla, comme le _maskFeu de
;  orb et les RWID / RHEI de row : la valeur ci-dessous est un ordre de grandeur
;  plausible (le grain nait 19 px au-dessus de y, il tombe donc d'une quarantaine de
;  pixels avant le premier contact), pas un releve. Le SECOND sol, lui, est exact :
;  c'est l'ordonnee passee a l'emetteur.
;
;  Couleur : boite = col, aucun filtre - le halo est donc la boite floutee, meme
;  couleur : variante $PAL_VAR_SURPRISE. Meme ecart assume que backSnow et streetSnow
;  (pas de filtre dans le source, glow global dans le moteur).
;
;  L'ALPHA NE MONTE PAS et ne part pas de zero : ni p.alpha ni p.da ne sont poses, et
;  reset() n'y touche pas. Seul l'alpha du drawBox (rnd(0.2,0.4)) fait du grain une
;  poussiere discrete, presente des sa premiere frame - comme les notes.
; -------------------------------------------------------------------------------------
Global Const $CFG_SAND_COUNT         = 15   ; for(i in 0...15)
Global Const $CFG_SAND_JITTER        = 1    ; rnd(0,1,true) sur x ET sur y - SIGNE
Global Const $CFG_SAND_OFFSET_Y      = -19  ; new Particle(..., y + jitter - 19)
Global Const $CFG_SAND_SIZE          = 1    ; drawBox(1,1, col, rnd(0.2,0.4))
Global Const $CFG_SAND_ALPHA_MIN     = 0.2
Global Const $CFG_SAND_ALPHA_MAX     = 0.4
Global Const $CFG_SAND_BOUNCE        = 0.1  ; p.bounce = 0.1 - ECRASE par onBounce
Global Const $CFG_SAND_LIFE          = 35   ; p.life = 35 (le rnd(16,30) est commente)
Global Const $CFG_SAND_GY_MIN        = 0.03 ; gy = rnd(0.03,0.05), annule au rebond
Global Const $CFG_SAND_GY_MAX        = 0.05
Global Const $CFG_SAND_DELAY_STEP    = 2    ; delay = i*2 + rnd(0,8)
Global Const $CFG_SAND_DELAY_RND     = 8
; hud._bottom.y-2-22 : hors des sources, cf. le pave. Ecart sous l'ordonnee de l'appelant.
Global Const $CFG_SAND_GROUND_DROP   = 24
Global Const $CFG_SAND_BOUNCE_DX_MIN = 0.1  ; onBounce : dx = rnd(0.1,0.3,true) - SIGNE
Global Const $CFG_SAND_BOUNCE_DX_MAX = 0.3
Global Const $CFG_SAND_BOUNCE_DY_MIN = 0.1  ; onBounce : dy = rnd(0.1,0.3) - vers le BAS
Global Const $CFG_SAND_BOUNCE_DY_MAX = 0.3

; -------------------------------------------------------------------------------------
;  BUBBLES - transcription LITTERALE de Fx.hx : Fx.bubbles(iso, ?xoff=0, ?alpha=1.0)
;
;    for(i in 0...5) {
;        var p = new Particle(iso.sprite.x + rnd(0,8,true)+xoff,
;                             iso.sprite.y + iso.headY + rnd(0,5));
;        p.graphics.lineStyle(1, 0xFFFFFF, rnd(0.4, 0.8)*alpha);
;        p.graphics.drawCircle(0,0, rnd(1,2));
;        p.reset();
;        p.alpha = 0;
;        p.da = 0.1;
;        p.delay = rnd(0,24);
;        p.dy = -rnd(0.1, 0.4);
;        p.life = irnd(10,30);
;        register(p);
;    }
;
;  Le PREMIER effet porte trace en CONTOUR DE CERCLE (la seconde moitie de la brique
;  "lines", BRIQUES-BLOQUANTES §5) : cinq anneaux de 1 a 2 px de rayon, au stylo de 1 px,
;  qui montent lentement.
;
;   - LES CINQ BULLES SONT TRES ETALEES. delay = rnd(0,24) est un tirage PLEIN, pas un
;     i*n : les naissances sont dispersees sur 24 frames sans ordre, et deux bulles
;     peuvent apparaitre ensemble. C'est un filet irregulier, pas une file.
;   - ELLES MONTENT SANS RIEN QUI LES FREINE : dy = -rnd(0.1,0.4), reset() a mis gy a 0
;     et frictY a 1, donc la vitesse est constante. Sur 10 a 30 frames de vie, une bulle
;     parcourt 1 a 12 px - certaines bougent a peine.
;   - L'ANCRAGE EST LA TETE, ET PAS AU MEME ENDROIT SELON LE PERSONNAGE. Le source lit
;     sprite.y + iso.headY, et les deux sites d'appel sont un Student (headY = 12,
;     Manager.hx) et un Teacher (headY = 6, Teacher.hx) : l'emetteur recoit donc le point
;     de TETE deja resolu, et n'ajoute que le rnd(0,5).
;   - LE PARAMETRE alpha MULTIPLIE L'ALPHA DU STYLO, pas celui de la particule :
;     Teacher.hx appelle bubbles(this, 6, 0.6), soit un contour a 0,24-0,48 au lieu de
;     0,4-0,8. C'est un facteur d'opacite de l'ENCRE.
;
;  Couleur : lineStyle blanc FIXE, et aucun filtre (le GlowFilter du source est en
;  commentaire) - variante $PAL_VAR_SNOW, dont le coeur et le halo valent 0xFFFFFF, donc
;  insensible a la touche num +. Meme ecart assume que backSnow : le glow du moteur est
;  global, il ajoute un halo que le source n'a pas.
; -------------------------------------------------------------------------------------
Global Const $CFG_BUBBLES_COUNT         = 5   ; for(i in 0...5)
Global Const $CFG_BUBBLES_JITTER_X      = 8   ; sprite.x + rnd(0,8,true) + xoff
Global Const $CFG_BUBBLES_SPREAD_Y      = 5   ; tete + rnd(0,5)
Global Const $CFG_BUBBLES_R_MIN         = 1   ; drawCircle(0,0, rnd(1,2)) - CONTOUR
Global Const $CFG_BUBBLES_R_MAX         = 2
Global Const $CFG_BUBBLES_PEN_ALPHA_MIN = 0.4 ; lineStyle(1, 0xFFFFFF, rnd(0.4,0.8)*alpha)
Global Const $CFG_BUBBLES_PEN_ALPHA_MAX = 0.8
Global Const $CFG_BUBBLES_PEN_WIDTH     = 1
Global Const $CFG_BUBBLES_DA            = 0.1
Global Const $CFG_BUBBLES_DELAY_MAX     = 24  ; delay = rnd(0,24) - tirage PLEIN
Global Const $CFG_BUBBLES_SPEED_Y_MIN   = 0.1 ; dy = -rnd(0.1,0.4)
Global Const $CFG_BUBBLES_SPEED_Y_MAX   = 0.4
Global Const $CFG_BUBBLES_LIFE_MIN      = 10  ; life = irnd(10,30)
Global Const $CFG_BUBBLES_LIFE_MAX      = 30

; -------------------------------------------------------------------------------------
;  ROW - transcription LITTERALE de Fx.hx : Fx.row(y, col)
;
;    var center = Std.int(Const.RWID*0.5);
;    for(dx in 0...center) {
;        for(x in [center+dx, center-dx]) {
;            var pt = Iso.isoToScreenStatic(x,y);
;            var p = new Particle(pt.x, pt.y+20);
;            p.drawCircle(2, col, 1);
;            p.filters = [ new BlurFilter(4,4) ];
;            p.life = rnd(2,3);
;            p.ds = 0.3;
;            p.delay = dx*3;
;            register(p);
;            for(i in 0...8) {
;                var p = new Particle(pt.x, pt.y + 15);
;                p.moveAng( rnd(0,6.28), rnd(4,5) );
;                p.drawBox(1,1, col);
;                p.frictX = p.frictY = 0.8;
;                p.delay = dx*3;
;                p.life = irnd(0,16);
;                p.filters = [ new GlowFilter(col,1, 8,8, 5) ];
;                register(p);
;            }
;        }
;    }
;
;  UN BALAYAGE SYMETRIQUE, PAS UNE VAGUE. Les deux colonnes center+dx et center-dx sont
;  traitees dans le MEME tour de boucle et portent le meme delai (dx*3) : la rangee
;  s'allume depuis son milieu vers ses deux bouts en meme temps. C'est la seule
;  construction de ce genre parmi les effets portes.
;
;  NEUF PARTICULES PAR CASE, DEUX CASES PAR TOUR. Un disque floute qui grossit (ds = 0.3
;  sur 2 a 3 frames de vie : il double presque) plus huit eclats 1x1 tires dans toutes
;  les directions a rnd(4,5) px/frame, freines a 0.8 sur les deux axes - donc une course
;  totale de 5*s, soit ~20 a 25 px. Le disque est au sol (+20 en y), les eclats un peu
;  au-dessus (+15).
;
;  LE DISQUE MEURT EN 2 A 3 FRAMES, les eclats en 0 a 16 : un tiers des eclats naissent
;  deja morts (irnd(0,16) inclut 0) et ne font qu'un fondu. C'est ce qui donne son
;  crepitement a la rangee.
;
;  LE COUT EST LE VRAI SUJET, et l'issue le signalait : center * 2 * 9 particules. La
;  largeur de la salle (Const.RWID) vaut -1 dans Const.hx - elle est posee a l'execution
;  (PORTAGE-FX §10.4), donc absente des sources, exactement comme la profondeur de
;  streetSnow. La valeur ci-dessous est un ordre de grandeur plausible : 10 cases de
;  demi-largeur, soit 180 particules etalees sur 30 frames Flash (1 s) - loin du plafond
;  du pool, et le profiler ne bouge pas.
;
;  L'EMETTEUR TRAVAILLE EN ECARTS DE CASES, comme streetSnow : il recoit le point ECRAN
;  de la case du milieu et avance de (+14, +7) par case vers center+dx, de (-14, -7) vers
;  center-dx (isoToScreenStatic, PORTAGE-FX §10.2). Rien ne depend donc de l'origine
;  (185, 30) de la grille, que la demo n'a pas.
;
;  Couleur : le disque et les eclats portent col NU, et leurs filtres n'ont pas d'autre
;  teinte (BlurFilter sans teinte propre pour le disque, GlowFilter(col) pour les
;  eclats) : les deux sont en $PAL_VAR_SURPRISE.
; -------------------------------------------------------------------------------------
Global Const $CFG_ROW_CELLS           = 10  ; center = Std.int(RWID*0.5) - RWID inconnu
; Pas d'une case en pixels ecran, tire de isoToScreenStatic (§10.2) : +1 en cx -> (+14, +7).
Global Const $CFG_ROW_STEP_X          = 14
Global Const $CFG_ROW_STEP_Y          = 7
Global Const $CFG_ROW_DELAY_STEP      = 3   ; delay = dx*3, pour les DEUX colonnes
Global Const $CFG_ROW_DISC_OFFSET_Y   = 20  ; new Particle(pt.x, pt.y+20)
Global Const $CFG_ROW_DISC_RADIUS     = 2   ; drawCircle(2, col, 1) - disque PLEIN
Global Const $CFG_ROW_DISC_ALPHA      = 1
Global Const $CFG_ROW_DISC_LIFE_MIN   = 2   ; life = rnd(2,3) - tirage FLOTTANT
Global Const $CFG_ROW_DISC_LIFE_MAX   = 3
Global Const $CFG_ROW_DISC_DS         = 0.3 ; ds = 0.3 : ISOTROPE, les deux axes
Global Const $CFG_ROW_SPARK_COUNT     = 8   ; for(i in 0...8)
Global Const $CFG_ROW_SPARK_OFFSET_Y  = 15  ; new Particle(pt.x, pt.y+15)
Global Const $CFG_ROW_SPARK_SPEED_MIN = 4   ; moveAng(rnd(0,6.28), rnd(4,5))
Global Const $CFG_ROW_SPARK_SPEED_MAX = 5
Global Const $CFG_ROW_SPARK_SIZE      = 1   ; drawBox(1,1, col)
Global Const $CFG_ROW_SPARK_FRICT     = 0.8 ; frictX = frictY = 0.8
Global Const $CFG_ROW_SPARK_LIFE_MIN  = 0   ; life = irnd(0,16) : 0 est INCLUS
Global Const $CFG_ROW_SPARK_LIFE_MAX  = 16

; -------------------------------------------------------------------------------------
;  TWEEN (brique "tween" de BRIQUES-BLOQUANTES.md §7, cf. Tween.au3)
;
;  mt.deepnight.Tweenie interpole une propriete d'un objet d'affichage vers une cible,
;  a une cadence de reference de 30 frames par seconde - la meme base de temps que les
;  particules ($CFG_SIM_FPS). Une duree en millisecondes de Fx.hx se convertit donc
;  directement en frames Flash, et un tween avance du meme $fStep que la simulation.
;
;      speed = 1 / (duree_ms * baseFPS / 1000)      ln += speed * step
;
;  LES QUATRE COURBES UTILES sont des Bezier cubiques sur la progression normalisee
;  (Tweenie.hx:getInterpolateFunction) - les treize autres ne servent a aucun des effets
;  a porter :
;
;      TLinear  : t                        TEase    : bezier(t, 0, 0,   1,   1)
;      TEaseIn  : bezier(t, 0, 0, 0.5, 1)  TEaseOut : bezier(t, 0, 0.5, 1,   1)
;
;  DEUX DEFAUTS DU SOURCE A NE PAS PERDRE : un tween sans type est un TEase, un tween
;  sans duree dure 1000 ms (Tweenie.DEFAULT_DURATION). C'est ce qui donne sa courbe au
;  fondu de bigText, dont l'appel ne passe que la duree.
;
;  ET UN PIEGE : onUpdateT recoit `ln`, la progression BRUTE, pas la valeur interpolee
;  (Tweenie.update : `onUpdate(t, t.ln)`). Les effets qui n'utilisent que ce callback -
;  blink, blinkMC, teint - sont donc insensibles a leur propre courbe : teint cree un
;  TEaseOut dont l'easing ne se voit nulle part.
; -------------------------------------------------------------------------------------
Global Const $CFG_TWEEN_MAX      = 8        ; tweens simultanes (bigText en pose 3 au pic)
; Delais en attente. bigText en pose UN, mais multiHits en pose un PAR IMPACT (son onStart
; est inscrit a l'emission, cf. Tween.au3) : il en faut au moins autant que d'impacts.
Global Const $CFG_DELAYER_MAX    = 16
Global Const $CFG_OVERLAY_MAX    = 4        ; objets d'affichage simultanes

; -------------------------------------------------------------------------------------
;  FLASHBANG (Fx.hx:1912) - le voile plein ecran
;
;      public function flashBang(alpha:Float, duration:Float) {
;          if( man.cm.turbo || man.fps<20 ) return;
;          var spr = man.flashBang;
;          if( spr.visible && spr.alpha>alpha ) return;
;          man.tw.terminate(spr);
;          spr.visible = true;
;          spr.alpha = alpha;
;          man.tw.create(spr, "alpha", 0, TEaseIn, duration).onEnd = function() {
;              spr.visible = false;
;          }
;      }
;
;  L'objet est construit une fois par Manager.hx:327 - un rectangle 0xFFFF80 de la taille
;  du buffer, en BlendMode.ADD, invisible au repos.
;
;  DEUX GARDE-FOUS A REPRODUIRE, et ils ne sont pas cosmetiques : le premier coupe l'effet
;  quand la cadence s'effondre (un voile plein ecran est ce qui coute le plus cher a
;  composer), le second empeche un flash FAIBLE d'ecraser un flash FORT deja en cours -
;  multiHits en declenche un par impact, a 3 frames d'intervalle.
; -------------------------------------------------------------------------------------
Global Const $CFG_FLASHBANG_COLOR   = 0xFFFF80  ; beginFill(0xFFFF80, 1) de Manager.hx
Global Const $CFG_FLASHBANG_MIN_FPS = 20        ; if( man.fps<20 ) return
Global Const $CFG_FLASHBANG_DEMO_ALPHA = 0.5    ; fx.flashBang(0.5, 1700) de Manager.hx:1227
Global Const $CFG_FLASHBANG_DEMO_MS    = 1700
; Lissage de la cadence mesuree qui alimente ce garde-fou : une frame longue isolee ne doit
; pas couper les flashs, une chute durable doit les couper.
Global Const $CFG_ENGINE_FPS_SMOOTH    = 0.1

; -------------------------------------------------------------------------------------
;  BIGTEXT (Fx.hx:1602) - la banniere plein ecran
;
;      var tf = man.createField(str, true);
;      tf.textColor = col;
;      tf.filters = [
;          new DropShadowFilter(1,90, 0xFFFFFF,0.1, 0,0,1, 1, true),
;          new DropShadowFilter(1,90, Color.brightnessInt(col, -0.3),1, 0,0,1),
;          new GlowFilter(Color.brightnessInt(col, -0.6), 1, 2,2,8),
;      ];
;      var wrapper = new Sprite();
;      man.dm.add(wrapper, Const.DP_INTERF);
;      wrapper.y = Std.int( Const.HEI*0.3 );
;      var bmp = Lib.flatten(tf);
;      wrapper.addChild(bmp);
;      bmp.scaleX = bmp.scaleY = 5;
;      bmp.x = Std.int(-bmp.width*0.5);
;      man.tw.create(bmp, "x", bmp.x+20, TEaseOut, 1500);
;      man.tw.create(wrapper, "x", Std.int(Const.WID*0.5), TLinear, 200).onEnd = function() {
;          man.delayer.add( function() {
;              bmp.transform.colorTransform = new ColorTransform(1,1,1,1, 255,255,255);
;              man.tw.create(wrapper, "alpha", 0, 400).onEnd = function() {
;                  bmp.bitmapData.dispose();
;                  wrapper.parent.removeChild(wrapper);
;              }
;          }, duration);
;      }
;
;  CE N'EST PAS UN EFFET DE PARTICULES : c'est le seul des 82 a n'en emettre aucune. Une
;  banniere d'interface qui entre par la gauche, tient une seconde, blanchit et s'efface.
;
;  LA POLICE EST LA PETITE, ET C'EST L'ECHELLE 5 QUI FAIT LE TITRE. createField(str, true)
;  ne passe pas de police : le `true` se lie a adjustSize (cf. le pave POLICES), donc FSmall
;  corps 8 - puis le bitmap aplati est agrandi cinq fois. Un texte de 40 px de haut fait de
;  pixels de 5x5, pas un corps 40 lisse. L'agrandissement est donc en NEAREST NEIGHBOR
;  (smoothing = false par defaut sur un Bitmap Flash) et il est CUIT une fois par chaine :
;  l'invariant §3.1 de PORTAGE-FX interdit un changement d'echelle GDI+ par frame.
;
;  TROIS COUCHES, TROIS TEINTES, dans cet ordre : le halo (col assombri de 0.6), l'ombre
;  portee (col assombri de 0.3, decalee de 1 px vers le bas AVANT l'echelle, donc de 5 px
;  apres) et le coeur (col). L'ombre n'a pas de bitmap propre - c'est le coeur reblitte
;  plus bas, son DropShadowFilter etant a flou NUL.
;
;  DEUX ECARTS ASSUMES, tous deux dans la chaine de filtres. Le premier
;  DropShadowFilter (blanc, alpha 0.1, INNER) n'est pas porte : c'est un lisere interieur
;  de 1 px a 10 % d'opacite, qui demanderait un masquage par les glyphes eux-memes. Et le
;  halo est cuit sur les GLYPHES SEULS, alors que Flash enchaine les filtres - le sien
;  entoure aussi l'ombre portee, donc il descend d'un pixel de plus (cinq apres l'echelle)
;  sous le texte. Le reste - les deux teintes derivees, le decalage de l'ombre, le flou de
;  2 et son strength de 8 - est reproduit exactement.
;
;  DEUX TWEENS EN PARALLELE, ET ILS NE PORTENT PAS SUR LE MEME OBJET. Le wrapper glisse de
;  x=0 (son defaut) au milieu de l'ecran en 200 ms LINEAIRE ; le bitmap, LUI, derive de
;  20 px vers la droite en 1500 ms en TEaseOut - une derive lente qui survit au fondu et
;  qui n'est jamais terminee. Le tween de fondu, enfin, n'a pas de type : c'est un TEase.
;
;  LA CHAINE EST RECONSTITUEE. bigText n'a AUCUN site d'appel dans les sources fournies -
;  ni chaine, ni couleur, ni duree. Le libelle de la demo est donc invente, comme celui de
;  wordEvent, et la couleur suit la touche num + par la convention des emetteurs.
; -------------------------------------------------------------------------------------
Global Const $CFG_BIGTEXT_DEMO_TEXT  = "Bravo !"   ; reconstitue : aucun site d'appel
Global Const $CFG_BIGTEXT_SCALE      = 5           ; bmp.scaleX = bmp.scaleY = 5
Global Const $CFG_BIGTEXT_GLOW_BLUR  = 2           ; GlowFilter(..., 2,2, 8)
Global Const $CFG_BIGTEXT_GLOW_GAIN  = 8           ; son "strength"
Global Const $CFG_BIGTEXT_SHADOW_DY  = 1           ; DropShadowFilter(distance 1, angle 90)
Global Const $CFG_BIGTEXT_GLOW_DARKEN   = -0.6     ; brightnessInt(col, -0.6) : le halo
Global Const $CFG_BIGTEXT_SHADOW_DARKEN = -0.3     ; brightnessInt(col, -0.3) : l'ombre
Global Const $CFG_BIGTEXT_Y_RATIO    = 0.3         ; wrapper.y = Std.int(HEI*0.3)
Global Const $CFG_BIGTEXT_X_RATIO    = 0.5         ; cible du wrapper : Std.int(WID*0.5)
Global Const $CFG_BIGTEXT_SLIDE_MS   = 200         ; tween du wrapper, TLinear
Global Const $CFG_BIGTEXT_DRIFT_X    = 20          ; tween du bitmap : bmp.x + 20
Global Const $CFG_BIGTEXT_DRIFT_MS   = 1500        ; TEaseOut, plus long que l'effet entier
Global Const $CFG_BIGTEXT_HOLD_MS    = 1000        ; ?duration=1000 : le delai avant fondu
Global Const $CFG_BIGTEXT_FADE_MS    = 400         ; tween sans type : TEase par defaut

; -------------------------------------------------------------------------------------
;  MULTIHITS (Fx.hx:1979) - la rafale d'impacts
;
;      var pt = i.getHead();
;      for(i in 0...n) {
;          var p = new Particle(pt.x + rnd(0,6,true), pt.y+rnd(0,9,true));
;          p.reset();
;          var s = man.tiles.getSprite("hit",1);
;          s.setCenter(0.5,0.5);
;          p.addChild( s );
;          p.rotation = rnd(0,360);
;          p.life = 0;
;          p.ds = -0.04;
;          p.dr = rnd(0,2);
;          p.scaleX = p.scaleY = rnd(0.5, 1.1);
;          p.delay = i*3 + rnd(0,2);
;          p.onStart = function() { flashBang(rnd(0.05,0.10), rnd(100,200)); }
;          p.filters = [ new GlowFilter(color, 0.7, 4,4,2) ];
;          register(p);
;      }
;
;  LE PREMIER EFFET A SPRITE MIS A L'ECHELLE ET TOURNE, c'est-a-dire le premier qui bute
;  sur le conflit central de la brique "sprites" (§9 de BRIQUES-BLOQUANTES) : un blit ne
;  sert une echelle qu'en reechantillonnant, et l'invariant §3.1 l'interdit par frame. La
;  reponse est la piste 1 du document - des variantes PRE-CUITES (cf. le pave suivant).
;
;  LIFE = 0 : chaque impact nait deja mourant et ne vit que son fondu, soit 10 frames a
;  $CFG_FADE_OUT_SPEED. Avec ds = -0.04 il perd 0.4 d'echelle sur cette duree : ne, entre
;  0.5 et 1.1, il finit entre 0.1 et 0.7. C'est ce qui borne la table d'echelles.
;
;  LE DELAI EST LA STRUCTURE DE L'EFFET : i*3 + rnd(0,2) etale n impacts sur 3 frames
;  chacun, et CHAQUE naissance declenche un flashBang. La rafale est donc autant une
;  succession de flashs qu'une succession de sprites - c'est le premier effet porte dont un
;  onStart fasse quelque chose.
;
;  Couleur : le GlowFilter porte `color`, dont le defaut du source est 0xFFAC00. C'est un
;  PARAMETRE, donc la touche num + le repeint comme celui de wordEvent - la variante
;  STANDARD suffit, seul son halo est lu (une frame d'atlas porte ses propres pixels).
; -------------------------------------------------------------------------------------
Global Const $CFG_MULTIHITS_COUNT      = 5     ; n : aucun site d'appel, valeur de demo
Global Const $CFG_MULTIHITS_SPREAD_X   = 6     ; rnd(0,6,true) - signe
Global Const $CFG_MULTIHITS_SPREAD_Y   = 9     ; rnd(0,9,true) - signe aussi
Global Const $CFG_MULTIHITS_SCALE_MIN  = 0.5   ; scaleX = scaleY = rnd(0.5,1.1)
Global Const $CFG_MULTIHITS_SCALE_MAX  = 1.1
Global Const $CFG_MULTIHITS_DS         = -0.04 ; ISOTROPE : ds, ni dsx ni dsy
Global Const $CFG_MULTIHITS_DR_MAX     = 2     ; dr = rnd(0,2), en DEGRES par frame
Global Const $CFG_MULTIHITS_DELAY_STEP = 3     ; delay = i*3 + rnd(0,2)
Global Const $CFG_MULTIHITS_DELAY_RND  = 2
Global Const $CFG_MULTIHITS_GLOW_GAIN  = 0.7   ; l'ALPHA du filtre, pas son strength
; onStart : flashBang(rnd(0.05,0.10), rnd(100,200))
Global Const $CFG_MULTIHITS_FLASH_MIN  = 0.05
Global Const $CFG_MULTIHITS_FLASH_MAX  = 0.10
Global Const $CFG_MULTIHITS_FLASH_MS_MIN = 100
Global Const $CFG_MULTIHITS_FLASH_MS_MAX = 200

; -------------------------------------------------------------------------------------
;  TEINT (Fx.hx:886) et BLINKMC (Fx.hx:874) - deux filtres animes sur un objet d'affichage
;
;      public function blinkMC(mc:DisplayObject, col:Int, ?count=1, ?duration=700) {
;          var o = {t:0.}
;          var a = man.tw.create(o, "t", 1, TLinear, duration);
;          a.onUpdateT = function(t) {
;              if( t<1 )
;                  mc.filters = [ new GlowFilter(col, 1 * Math.abs(Math.sin(count*3.14*t)), 8,8,2) ];
;              else
;                  mc.filters = [];
;          }
;      }
;
;      public function teint(iso:Iso, col:Int, ratio:Float, ?duration=700) {
;          var o = {t:0.}
;          var a = man.tw.create(o, "t", 1, TEaseOut, duration);
;          a.onUpdateT = function(t) {
;              var f = ratio * Math.sin(t*3.14);
;              if( t<1 )
;                  iso.sprite.filters = [ Color.getColorizeMatrixFilter(col, f, 1-f) ];
;              else
;                  iso.sprite.filters = [];
;          }
;      }
;
;  NI L'UN NI L'AUTRE N'EMET DE PARTICULE, et surtout : ni l'un ni l'autre n'a d'objet a
;  filtrer dans cette demo. Le source recoit un personnage du jeu ; PORTAGE-FX §7 les
;  classait pour cette raison "hors perimetre tant qu'il n'y a rien a faire clignoter".
;  L'OBJET D'AFFICHAGE EST DONC RECONSTITUE : une frame de l'atlas (la premiere note de
;  musique, la seule image du jeu dont le moteur dispose) posee au curseur et agrandie,
;  qui vit le temps du tween. C'est le meme genre de reconstitution que le point de
;  lancement fixe de lightning ou le libelle de wordEvent - documente, pas silencieux.
;
;  LES DEUX TWEENS N'ANIMENT AUCUNE PROPRIETE : ils portent sur un objet anonyme {t:0} et
;  tout se passe dans onUpdateT, qui recoit la progression BRUTE (cf. le pave TWEEN). Le
;  TEaseOut de teint ne se voit donc nulle part, et les deux effets sont exactement leur
;  courbe interne : |sin(count*pi*t)| pour le halo, sin(pi*t) pour la teinte.
;
;  3.14 ET NON PI, dans les deux sources. L'ecart (0.05 %) est conserve par principe, comme
;  celui de Lib.rad() : a mi-parcours l'aller-retour de teint ne revient pas tout a fait a
;  zero. C'est la meme discipline que $UTIL_LIB_RAD.
;
;  LA COLORISATION est getColorizeMatrixFilter(col, f, 1-f) (Color.hx:444) :
;
;      r,g,b = f * col.{r,g,b}/255
;      | 1-f+r   r      r    |     applique a du blanc, chaque canal vaut
;      |   g   1-f+g    g    |     (1-f) + 3*f*canal/255 : la teinte SATURE
;      |   b     b    1-f+b  |     au-dela de f = 0.33. C'est le comportement du SWF.
;
;  Attention en la transposant : la matrice de Flash a une ligne par canal de SORTIE,
;  celle de GDI+ une ligne par canal d'ENTREE. Elles sont TRANSPOSEES l'une de l'autre.
; -------------------------------------------------------------------------------------
Global Const $CFG_BLINK_PI          = 3.14  ; le litteral des deux sources, pas $UTIL_PI
Global Const $CFG_BLINKMC_COUNT     = 1     ; ?count=1
Global Const $CFG_BLINKMC_MS        = 700   ; ?duration=700
Global Const $CFG_BLINKMC_ALPHA     = 1     ; le "1 *" du source
Global Const $CFG_BLINKMC_GLOW_BLUR = 8     ; GlowFilter(col, ..., 8,8, 2)
Global Const $CFG_BLINKMC_GLOW_GAIN = 2     ; son strength
Global Const $CFG_TEINT_MS          = 700   ; ?duration=700
Global Const $CFG_TEINT_DEMO_RATIO  = 1     ; ratio n'a pas de defaut : aucun site d'appel
; L'objet d'affichage reconstitue de la demo : la note de musique de l'atlas, agrandie.
Global Const $CFG_STANDIN_SCALE     = 4

; -------------------------------------------------------------------------------------
;  BLINK - transcription LITTERALE de Fx.hx : Fx.blink(iso, col, ?count=1, ?duration=700)
;
;    public function blink(iso:Iso, col:Int, ?count=1, ?duration=700) {
;        var o = {t:0.}
;        var a = man.tw.create(o, "t", 1, TLinear, duration);
;        a.onUpdateT = function(t) {
;            if( t<1 )
;                iso.sprite.filters = [ new flash.filters.GlowFilter(col, 0.9 * Math.abs(Math.sin(count*3.14*t)), 2,2,5) ];
;            else
;                iso.sprite.filters = [];
;        }
;        return a;
;    }
;
;  LE JUMEAU DE blinkMC, ET IL NE DIFFERE QUE PAR SON FILTRE. Meme tween lineaire de
;  700 ms sur le meme {t:0.} anonyme, meme courbe |sin(count*3.14*t)|, meme "filters = []"
;  final. Trois nombres changent, et tous les trois sont dans le GlowFilter :
;
;    | source  | amplitude | blurX,blurY | strength |
;    |---------|-----------|-------------|----------|
;    | blinkMC | 1 *       | 8, 8        | 2        |
;    | blink   | 0.9 *     | 2, 2        | 5        |
;
;  Autrement dit blink a un halo QUATRE FOIS PLUS SERRE et DEUX FOIS ET DEMIE plus fort :
;  un lisere franc autour de la silhouette, la ou blinkMC pose une aura large et molle.
;  C'est ce qui interdisait de les faire partager un seul bitmap de halo cuit - le temoin
;  en porte donc deux, cuits au meme moment (cf. Tween_BuildStandIn).
;
;  LA SEULE DIFFERENCE DE SIGNATURE est celle de blinkMC : `iso` devient (x, y), le point
;  ou poser l'objet temoin reconstitue. blink filtre `iso.sprite`, blinkMC un
;  DisplayObject quelconque - la demo n'a ni l'un ni l'autre, les deux tombent donc sur le
;  meme temoin.
; -------------------------------------------------------------------------------------
Global Const $CFG_BLINK_COUNT       = 1     ; ?count=1
Global Const $CFG_BLINK_MS          = 700   ; ?duration=700
Global Const $CFG_BLINK_ALPHA       = 0.9   ; le "0.9 *" du source (blinkMC a 1)
Global Const $CFG_BLINK_GLOW_BLUR   = 2     ; GlowFilter(col, ..., 2,2, 5)
Global Const $CFG_BLINK_GLOW_GAIN   = 5     ; son strength

; -------------------------------------------------------------------------------------
;  RAINDOTS - transcription LITTERALE de Fx.hx : Fx.rainDots(iso, col, ?blend)
;
;    var n = 40;
;    var pt = iso.getHead();
;    for(i in 0...n) {
;        var p = new Particle(pt.x + rnd(0,8,true), pt.y - 18 - rnd(0,6));
;        p.drawBox(1,1, col, rnd(0.5,1));
;        p.reset();
;        p.gy = rnd(0.02, 0.025);
;        p.dy = rnd(0,0.2);
;        p.groundY = iso.getFeet().y - 1 + rnd(0,2);
;        p.alpha = 0;
;        p.da = 0.1;
;        p.delay = i*1.2 + rnd(0,4);
;        p.bounce = 0;
;        p.life = rnd(32,64);
;        p.onBounce = function() {
;            p.life = 0;
;            p.dy = p.gy = 0;
;            p.dx = rnd(0.1, 0.6, true);
;        }
;        p.filters = [ new flash.filters.GlowFilter(col,1, 4,4, 2) ];
;        register(p, blend);
;    }
;
;  LA JUMELLE REBONDISSANTE DE rainLines, dont le pave ci-dessus dit qu'elle etait la
;  seule des deux a rester bloquee : ici la ligne gy n'est PAS commentee. Meme naissance
;  (au-dessus de la tete, +/-8 en x, une bande de 6 px en y), meme fondu entrant
;  (alpha = 0, da = 0.1), meme etalement (i*1.2 + rnd(0,4)) - mais des POINTS 1x1 au lieu
;  de traits, et une chute qui finit au sol.
;
;   - LA CHUTE EST TRES LENTE. dy part de rnd(0,0.2) et gy vaut 0.02 a 0.025 sans aucune
;     friction : au bout de 30 frames Flash la vitesse n'atteint que ~0,8 px/frame et le
;     point n'est descendu que d'une douzaine de pixels. Sur une vie de rnd(32,64) il
;     parcourt 25 a 90 px - c'est ce qui rend le sol atteignable pour les uns et pas pour
;     les autres, et le lot ne touche donc JAMAIS le sol d'un seul bloc.
;   - BOUNCE = 0, DONC AUCUN REBOND AU SENS PHYSIQUE. Le rebond nu du moteur
;     (dy = -dy*bounce) donne 0 : le point s'arrete net sur le plan. Tout ce qui se voit
;     ensuite vient de l'onBounce.
;   - L'ONBOUNCE FAIT GLISSER, PAS REBONDIR. Il met life a 0 (donc le point part
;     immediatement en fondu, 10 frames a $CFG_FADE_OUT_SPEED), annule dy ET gy, et pose
;     un dx lateral SIGNE de 0,1 a 0,6 px/frame. Le point file donc a plat sur une
;     dizaine de pixels pendant qu'il s'eteint - une goutte qui s'ecrase et s'etale.
;     Comme dy retombe a 0, le test de sol ne repasse plus : c'est l'inverse exact de la
;     recette de sand, qui elle se redeclenche a chaque frame pour grenailler sur place.
;   - LE SOL EST TIRE PAR PARTICULE : getFeet().y - 1 + rnd(0,2), donc une bande de 2 px.
;     Les quarante points ne s'arretent pas sur la meme ligne, ce qui evite l'alignement
;     au pixel qu'un sol unique donnerait.
;
;  Couleur : boite = col, GlowFilter = col. Variante $PAL_VAR_SURPRISE, comme rainLines.
;
;  Le `blend` du source (ADD par defaut) n'a pas d'equivalent : le moteur n'a qu'un blend
;  global, additif - c'est justement celui-la.
; -------------------------------------------------------------------------------------
Global Const $CFG_RAINDOTS_COUNT      = 40   ; var n = 40
Global Const $CFG_RAINDOTS_SPREAD_X   = 8    ; rnd(0,8,true) - SIGNE
Global Const $CFG_RAINDOTS_OFFSET_Y   = -18  ; pt.y - 18 : bien au-dessus de la tete
Global Const $CFG_RAINDOTS_SPREAD_Y   = 6    ; rnd(0,6) - SOUSTRAIT
Global Const $CFG_RAINDOTS_SIZE       = 1    ; drawBox(1,1, col, rnd(0.5,1))
Global Const $CFG_RAINDOTS_ALPHA_MIN  = 0.5
Global Const $CFG_RAINDOTS_ALPHA_MAX  = 1
Global Const $CFG_RAINDOTS_GY_MIN     = 0.02 ; gy = rnd(0.02,0.025) - la ligne que
Global Const $CFG_RAINDOTS_GY_MAX     = 0.025 ; rainLines a en commentaire
Global Const $CFG_RAINDOTS_DY_MAX     = 0.2  ; dy = rnd(0,0.2) - vers le BAS
Global Const $CFG_RAINDOTS_DA         = 0.1  ; p.alpha = 0 ; p.da = 0.1
Global Const $CFG_RAINDOTS_DELAY_STEP = 1.2  ; delay = i*1.2 + rnd(0,4)
Global Const $CFG_RAINDOTS_DELAY_RND  = 4
Global Const $CFG_RAINDOTS_BOUNCE     = 0    ; p.bounce = 0 : arret net, pas un rebond
Global Const $CFG_RAINDOTS_LIFE_MIN   = 32   ; life = rnd(32,64) - tirage FLOTTANT
Global Const $CFG_RAINDOTS_LIFE_MAX   = 64
; getFeet().y - 1 + rnd(0,2). L'appelant fournit la TETE comme pour rainLines ; l'ecart
; tete -> pieds est celui d'un Student, deja releve pour done ($CFG_DONE_*_Y : 24 - 12).
Global Const $CFG_RAINDOTS_FEET_DY    = $CFG_DONE_FEET_Y - $CFG_DONE_HEAD_Y
Global Const $CFG_RAINDOTS_GROUND_UP  = -1   ; le "- 1" du source
Global Const $CFG_RAINDOTS_GROUND_RND = 2    ; le "+ rnd(0,2)"
Global Const $CFG_RAINDOTS_SLIDE_MIN  = 0.1  ; onBounce : dx = rnd(0.1,0.6,true) - SIGNE
Global Const $CFG_RAINDOTS_SLIDE_MAX  = 0.6

; -------------------------------------------------------------------------------------
;  MOVEFEEDBACK - transcription LITTERALE de Fx.hx : Fx.moveFeedBack(x, y)
;
;    init();
;    var p = new Particle(x,y);
;    p.graphics.lineStyle(1, 0x926FFB, 1);
;    p.graphics.drawCircle(0,0, 5);
;    p.scaleY = 0.6;
;    p.ds = 0.1;
;    p.life = 0;
;    registerGlobal(p);
;
;  L'EFFET LE PLUS COURT DE TOUT Fx.hx : UNE seule particule, et elle nait deja mourante.
;  life = 0 la met d'emblee en fondu, soit 10 frames a $CFG_FADE_OUT_SPEED (~0,33 s) :
;  tout ce qu'on voit est un anneau qui s'ouvre en s'effacant. C'est un retour visuel de
;  deplacement, pose sous les pieds du personnage qu'on vient d'ordonner de bouger.
;
;   - ANNEAU ISOMETRIQUE, ET IL LE RESTE. scaleY = 0.6 est pose UNE fois a la naissance,
;     puis ds = 0.1 ajoute le meme increment aux DEUX axes par frame : l'ecart de 0,4
;     entre scaleX et scaleY est donc constant, pas proportionnel. Sur les 10 frames de
;     fondu, l'anneau passe de 5 x 3 px a 10 x 8 px - il s'arrondit en s'ouvrant, il ne
;     reste pas homothetique. Reproduire ca demande deux echelles de depart differentes
;     et le MEME increment, pas un facteur.
;   - LA LARGEUR DU STYLO NE SUIT PAS L'ECHELLE. lineStyle(1, ...) sans LineScaleMode
;     vaut NORMAL cote Flash, donc le trait devrait s'epaissir avec l'objet ; le moteur
;     garde un stylo de 1 px, exactement comme pour sacredHalo. L'ecart se compte en
;     dixiemes de pixel sur une vie de 10 frames.
;   - registerGlobal AU LIEU DE register : le source pose l'anneau dans un calque qui ne
;     suit pas la camera. Le moteur n'a pas de calques (PORTAGE-FX §5), c'est donc sans
;     objet ici comme pour les back() / front() de column et chargeGround.
;
;  Couleur : 0x926FFB (un violet) CABLE dans le source, sur le lineStyle et rien d'autre.
;  moveFeedBack n'a pas de parametre col - sa variante porte donc la meme paire pour les
;  quatre entrees de la palette, comme COL_SMOKE, BUFF ou DUST, et la touche num + ne le
;  repeint pas. Il ne pose aucun filtre : le halo est le violet lui-meme, faute de pouvoir
;  couper le glow par effet.
; -------------------------------------------------------------------------------------
Global Const $CFG_MOVEFB_COLOR      = 0x926FFB ; lineStyle(1, 0x926FFB, 1) - CABLE
Global Const $CFG_MOVEFB_PEN_WIDTH  = 1        ; le premier argument du lineStyle
Global Const $CFG_MOVEFB_PEN_ALPHA  = 1        ; le troisieme
Global Const $CFG_MOVEFB_RADIUS     = 5        ; drawCircle(0,0, 5)
Global Const $CFG_MOVEFB_SCALE_Y    = 0.6      ; p.scaleY = 0.6 (scaleX reste a 1)
Global Const $CFG_MOVEFB_DS         = 0.1      ; ds : ISOTROPE, le meme increment aux deux
Global Const $CFG_MOVEFB_LIFE       = 0        ; p.life = 0 : que le fondu

; -------------------------------------------------------------------------------------
;  SMOKENOVA - transcription LITTERALE de Fx.hx :
;  Fx.smokeNova(pt, ?col=0xAD9D92, sizeRatio=1.0, ?shrink=false, ?spd=1.0)
;
;    init();
;    back();
;    for( i in 0...(Const.LOWQ ? 20 : 50) ) {
;        var a = rnd(0, 6.28);
;        var s = 7*sizeRatio*spd;
;        var d = shrink ? 100*sizeRatio : 0;
;        var p = new Particle(pt.x+Math.cos(a)*d, pt.y+Math.sin(a)*d*0.5);
;        p.reset();
;        p.drawCircle( rnd(1,4), col, rnd(0.4, 0.8) );
;        p.dr = rnd(1,5,true);
;        p.dx = Math.cos(a)*s * (shrink?-1:1);
;        p.dy = Math.sin(a)*s*0.5 * (shrink?-1:1);
;        p.delay = rnd(0,3);
;        //p.gy = -0.05;
;        p.frictX = p.frictY = 0.94;
;        p.life = rnd(8,20)*(1/spd);
;        p.filters = [ new flash.filters.BlurFilter(4,4) ];
;        register(p, BlendMode.NORMAL);
;    }
;
;  UNE ONDE DE FUMEE, et le premier effet porte dont un BOOLEEN inverse tout le mouvement.
;  Le pave "CERCLES" le rangeait en grappes par erreur : il ne pose QU'UN drawCircle par
;  particule, il n'attendait donc plus rien du moteur.
;
;   - SHRINK RETOURNE L'EFFET COMPLET. A false (le defaut), les cinquante disques naissent
;     au point et s'ecartent a 7 px/frame sous une friction de 0,94 : le trajet total tend
;     vers s*f/(1-f) ~ 110 px, une onde qui s'ouvre. A true, ils naissent sur un cercle de
;     100 px ET leur vitesse change de signe : la meme onde, jouee a l'envers, qui converge
;     vers le point. Ce sont deux lectures du meme code, pas deux branches.
;   - L'ISOMETRIE EST APPLIQUEE DEUX FOIS, ET AU MEME FACTEUR 0.5 : sur le rayon de
;     naissance (sin(a)*d*0.5) et sur la vitesse (sin(a)*s*0.5). Le cercle de depart et la
;     trajectoire sont donc aplatis pareil - l'onde reste une ellipse a tout instant, elle
;     ne se deforme pas en s'ouvrant. Meme discipline que chargeGround, a ceci pres que
;     smokeNova n'a pas d'orientation a en deriver.
;   - SPD JOUE DANS LES DEUX SENS. Il multiplie la vitesse (s = 7*sizeRatio*spd) et DIVISE
;     la vie (life = rnd(8,20)/spd) : la distance parcourue est donc a peu pres invariante,
;     seul le TEMPS que l'onde met a s'ouvrir change. Ce n'est pas un reglage de portee.
;   - LA GRAVITE EST COMMENTEE dans le source, comme celle de rainLines. La fumee ne monte
;     pas ; elle s'ouvre et s'arrete.
;
;  Couleur : le disque porte col et le seul filtre est un BlurFilter, sans teinte propre -
;  le halo est donc le disque floute, de la meme couleur. C'est exactement
;  $PAL_VAR_SURPRISE, comme scooterSmoke et cloud, pour la meme raison. Le defaut du source
;  (0xAD9D92, un gris chaud) n'est pas reproduit : col est un parametre, il suit donc la
;  couleur courante comme partout ailleurs.
; -------------------------------------------------------------------------------------
Global Const $CFG_SMOKENOVA_COUNT     = 50   ; Const.LOWQ ? 20 : 50
Global Const $CFG_SMOKENOVA_COUNT_LOWQ = 20  ; qualite reduite (issue #1297)
Global Const $CFG_SMOKENOVA_SPEED     = 7    ; s = 7*sizeRatio*spd
Global Const $CFG_SMOKENOVA_SHRINK_R  = 100  ; d = shrink ? 100*sizeRatio : 0
Global Const $CFG_SMOKENOVA_ISO_Y     = 0.5  ; l'aplatissement, sur le rayon ET la vitesse
Global Const $CFG_SMOKENOVA_R_MIN     = 1    ; drawCircle(rnd(1,4), col, rnd(0.4,0.8))
Global Const $CFG_SMOKENOVA_R_MAX     = 4
Global Const $CFG_SMOKENOVA_ALPHA_MIN = 0.4
Global Const $CFG_SMOKENOVA_ALPHA_MAX = 0.8
Global Const $CFG_SMOKENOVA_DR_MIN    = 1    ; dr = rnd(1,5,true), en DEGRES par frame
Global Const $CFG_SMOKENOVA_DR_MAX    = 5
Global Const $CFG_SMOKENOVA_DELAY_RND = 3    ; delay = rnd(0,3)
Global Const $CFG_SMOKENOVA_FRICT     = 0.94
Global Const $CFG_SMOKENOVA_LIFE_MIN  = 8    ; life = rnd(8,20)*(1/spd)
Global Const $CFG_SMOKENOVA_LIFE_MAX  = 20
Global Const $CFG_SMOKENOVA_DEMO_SHRINK = False ; le defaut du source

; -------------------------------------------------------------------------------------
;  DOTSEXPLOSION - transcription LITTERALE de Fx.hx :
;  Fx.dotsExplosion(iso, col, ?power=1.0)
;
;    init();
;    var pt = iso.getHead();
;    for(i in 0...(Const.LOWQ ? 20 : 40)) {
;        var a = rnd(0, 6.28);
;        var d = rnd(30,80)*power;
;        var p = new Particle(pt.x+rnd(0,5,true), pt.y+rnd(0,5,true));
;        p.drawBox(1,1, col, rnd(0.7, 1));
;        p.dx = rnd(0.5, 3, true);
;        p.dy = -rnd(1, 6);
;        p.delay = rnd(0,3);
;        p.life = rnd(5,20) * power;
;        p.frictX = p.frictY = 0.94;
;        p.gy = rnd(0.2, 0.5);
;        p.groundY = p.y + 20;
;        p.onBounce = function() { p.destroy(); }
;        p.filters = [
;            new flash.filters.GlowFilter(col, 1, 2,2, 3),
;            new flash.filters.GlowFilter(col, 1, 8,8, 2),
;        ];
;        register(p);
;    }
;
;  UNE GERBE DE POINTS QUI RETOMBE ET DISPARAIT AU SOL. C'est la variante en points 1x1
;  d'explosion - memes deux GlowFilter (2,2,3 et 8,8,2), meme friction - mais avec une
;  vraie gravite et un plan de coupe 20 px sous la naissance.
;
;   - DEUX TIRAGES SONT CONSOMMES POUR RIEN, et ils sont conserves. `a` et `d` sont tires
;     en tete de boucle puis JAMAIS relus : le source garde la, telle quelle, la carcasse
;     d'explosion dont il derive (ou la naissance se calcule en centre - dir*d). Les
;     supprimer ne changerait rien statistiquement mais casserait la lecture ligne a ligne
;     que tout ce portage entretient. Ils sont donc tires ici aussi.
;   - LA GRAVITE DOMINE, ET DE LOIN. gy vaut 0,2 a 0,5 sous une friction de 0,94, soit un
;     point fixe de gy*f/(1-f) ~ 3 a 8 px/frame vers le bas, atteint en une quinzaine de
;     frames. L'impulsion initiale (dy = -rnd(1,6)) est amortie bien avant : les points
;     montent a peine et retombent vite. C'est l'inverse de risingDots, ou la meme
;     mecanique converge VERS LE HAUT.
;   - LE SOL EST A 20 PX SOUS LA NAISSANCE, donc a peu pres au niveau des epaules du
;     personnage - pas a ses pieds. Il est relu de p.y APRES la dispersion de rnd(0,5,true)
;     en y : chaque point a le sien, decale comme lui.
;   - L'ONBOUNCE DETRUIT. C'est le seul des cinq onBounce de Fx.hx qui ne modifie rien :
;     il appelle destroy(), le point disparait a l'instant du contact. Porte en recette
;     typee ($PBOUNCE_KILL), comme celle de sand - aucun Call() par frame.
;   - `bounce` N'EST PAS POSE. Le constructeur le laisse a 0.85 et reset() n'y touche pas
;     (PORTAGE-FX §4) ; le rebond nu s'appliquerait donc... si la destruction ne le rendait
;     pas invisible. La valeur est passee telle quelle par fidelite.
;
;  Couleur : boite = col, les deux GlowFilter = col. Variante $PAL_VAR_SURPRISE.
; -------------------------------------------------------------------------------------
Global Const $CFG_DOTSEXPL_COUNT      = 40   ; Const.LOWQ ? 20 : 40
Global Const $CFG_DOTSEXPL_COUNT_LOWQ = 20   ; qualite reduite (issue #1297)
Global Const $CFG_DOTSEXPL_UNUSED_D_MIN = 30 ; d = rnd(30,80)*power - TIRE ET JAMAIS RELU
Global Const $CFG_DOTSEXPL_UNUSED_D_MAX = 80
Global Const $CFG_DOTSEXPL_JITTER     = 5    ; rnd(0,5,true) sur x ET sur y - SIGNE
Global Const $CFG_DOTSEXPL_SIZE       = 1    ; drawBox(1,1, col, rnd(0.7,1))
Global Const $CFG_DOTSEXPL_ALPHA_MIN  = 0.7
Global Const $CFG_DOTSEXPL_ALPHA_MAX  = 1
Global Const $CFG_DOTSEXPL_DX_MIN     = 0.5  ; dx = rnd(0.5,3,true) - SIGNE
Global Const $CFG_DOTSEXPL_DX_MAX     = 3
Global Const $CFG_DOTSEXPL_DY_MIN     = 1    ; dy = -rnd(1,6) - vers le HAUT
Global Const $CFG_DOTSEXPL_DY_MAX     = 6
Global Const $CFG_DOTSEXPL_DELAY_RND  = 3    ; delay = rnd(0,3)
Global Const $CFG_DOTSEXPL_LIFE_MIN   = 5    ; life = rnd(5,20)*power
Global Const $CFG_DOTSEXPL_LIFE_MAX   = 20
Global Const $CFG_DOTSEXPL_FRICT      = 0.94
Global Const $CFG_DOTSEXPL_GY_MIN     = 0.2  ; gy = rnd(0.2,0.5)
Global Const $CFG_DOTSEXPL_GY_MAX     = 0.5
Global Const $CFG_DOTSEXPL_GROUND_DY  = 20   ; groundY = p.y + 20
Global Const $CFG_DOTSEXPL_BOUNCE     = 0.85 ; le defaut du constructeur, jamais pose

; -------------------------------------------------------------------------------------
;  SMALLEXPLOSION - transcription LITTERALE de Fx.hx : Fx.smallExplosion(iso, col)
;
;    init();
;    var pt = iso.getHead();
;    var p = new Particle(pt.x, pt.y);
;    p.reset();
;    var s = man.tiles.getSprite("hit",1);
;    s.setCenter(0.5, 0.5);
;    p.addChild(s);
;    p.alpha = 0.7;
;    p.rotation = rnd(0,360);
;    p.scaleX = p.scaleY = rnd(1.6, 2);
;    p.ds = -0.15;
;    p.life = 10;
;    p.filters = [ new flash.filters.GlowFilter(col, 1, 8,8,2) ];
;    register(p);
;
;    for(i in 0...(Const.LOWQ ? 15 : 30)) {
;        var a = rnd(0, 6.28);
;        var d = rnd(0,5);
;        var p = new Particle(pt.x+Math.cos(a)*d, pt.y+Math.sin(a)*d);
;        p.reset();
;        var s = man.tiles.getSprite("dots", man.tiles.getRandomFrame("dots"));
;        s.alpha = rnd(0.3, 1);
;        s.setCenter(0.5, 0.5);
;        p.addChild(s);
;        p.alpha = 0;
;        p.dr = rnd(2,6,true);
;        p.da = rnd(0.005, 0.100);
;        var s = rnd(0.4, 1.5);
;        p.dx = Math.cos(a)*s;
;        p.dy = Math.sin(a)*s;
;        p.life = rnd(20,32);
;        p.frictX = p.frictY = 0.96;
;        p.scaleX = p.scaleY = rnd(0.5, 1);
;        p.filters = [
;            new flash.filters.GlowFilter(col, 1, 2,2, 4),
;            new flash.filters.GlowFilter(col, 1, 8,8, 4),
;        ];
;        register(p);
;    }
;
;  DEUX GROUPES, ET LES DEUX SONT DES SPRITES D'ATLAS. Un flash central issu de la frame
;  "hit" 1 - la meme que multiHits - plus trente eclats tires au hasard parmi les trois
;  frames "dots". C'est le premier effet porte a tirer de DEUX groupes de la planche.
;
;   - LE FLASH NAIT ENORME ET S'EFFONDRE. scale = rnd(1.6,2) avec ds = -0.15 sur une vie
;     de 10 frames plus 10 de fondu : il perd 0,15 d'echelle par frame et retombe a ~0,1
;     au moment ou il s'eteint. C'est ce qui a demande d'etendre la table de variantes
;     d'echelle de Sprite.au3 jusqu'a 2.1 - multiHits ne montait qu'a 1.1.
;   - LE SHADOW `var s` DU SOURCE. Dans la seconde boucle, `s` designe D'ABORD le sprite
;     d'atlas, PUIS un flottant de vitesse (`var s = rnd(0.4, 1.5)`) qui l'ecrase. Ce n'est
;     pas une erreur de lecture : Haxe autorise la redeclaration dans le meme bloc, et le
;     sprite a deja ete attache par addChild. Les deux sont bien deux choses differentes.
;   - LES ECLATS N'ONT PAS D'ECHELLE ANIMEE. scaleX = scaleY = rnd(0.5,1) est pose une
;     fois, sans ds : la variante d'atlas choisie ne change donc jamais pendant leur vie.
;     Seule leur ORIENTATION bouge (dr = rnd(2,6,true), en degres par frame).
;   - DEUX ALPHAS SE MULTIPLIENT. s.alpha = rnd(0.3,1) est pose sur l'ENFANT et
;     p.alpha = 0 / da = rnd(0.005,0.1) sur la particule : le premier est un plafond, le
;     second la montee. C'est exactement le couple (alphaMax, alpha/da) du moteur, le meme
;     que l'alpha de remplissage d'un drawBox. Avec da tire aussi bas que 0.005, un eclat
;     peut passer toute sa vie de 20 a 32 frames sous 16 % d'opacite : le semis est tres
;     inegal, et c'est voulu.
;
;  ECART ASSUME - UN SEUL RAYON DE HALO CUIT POUR LES SPRITES. Le moteur cuit les halos
;  d'atlas a $CFG_SPRITE_GLOW_BLUR (4), le blur de multiHits ; smallExplosion demande 8
;  pour ses deux groupes. Doubler la table pour un flou n'a pas ete fait - c'est le meme
;  arbitrage que "le halo est cuit par echelle, pas par orientation" (cf. Sprite.au3). Les
;  STRENGTHS, eux, sont respectes : 2 pour le flash, 4 pour les eclats, poses par
;  Sprite_SetGlowGain sur les frames concernees.
;
;  Couleur : les GlowFilter portent col et les frames d'atlas portent leurs propres
;  pixels. Variante $PAL_VAR_STANDARD, comme multiHits - seul le halo est lu.
; -------------------------------------------------------------------------------------
; Groupe 1 - le flash central.
Global Const $CFG_SMALLEXPL_FLASH_ALPHA     = 0.7  ; p.alpha = 0.7 (pas de da)
Global Const $CFG_SMALLEXPL_FLASH_SCALE_MIN = 1.6  ; scaleX = scaleY = rnd(1.6,2)
Global Const $CFG_SMALLEXPL_FLASH_SCALE_MAX = 2
Global Const $CFG_SMALLEXPL_FLASH_DS        = -0.15 ; ISOTROPE
Global Const $CFG_SMALLEXPL_FLASH_LIFE      = 10
Global Const $CFG_SMALLEXPL_FLASH_GLOW_GAIN = 2    ; GlowFilter(col, 1, 8,8, 2)
; Groupe 2 - les eclats.
Global Const $CFG_SMALLEXPL_DOT_COUNT     = 30   ; Const.LOWQ ? 15 : 30
Global Const $CFG_SMALLEXPL_DOT_COUNT_LOWQ = 15  ; qualite reduite (issue #1297)
Global Const $CFG_SMALLEXPL_DOT_DIST      = 5    ; d = rnd(0,5) - NON aplati
Global Const $CFG_SMALLEXPL_DOT_ALPHA_MIN = 0.3  ; s.alpha = rnd(0.3,1) : l'alpha de l'ENFANT
Global Const $CFG_SMALLEXPL_DOT_ALPHA_MAX = 1
Global Const $CFG_SMALLEXPL_DOT_DR_MIN    = 2    ; dr = rnd(2,6,true), en DEGRES par frame
Global Const $CFG_SMALLEXPL_DOT_DR_MAX    = 6
Global Const $CFG_SMALLEXPL_DOT_DA_MIN    = 0.005 ; da = rnd(0.005, 0.100)
Global Const $CFG_SMALLEXPL_DOT_DA_MAX    = 0.100
Global Const $CFG_SMALLEXPL_DOT_SPEED_MIN = 0.4  ; var s = rnd(0.4,1.5) : la VITESSE
Global Const $CFG_SMALLEXPL_DOT_SPEED_MAX = 1.5
Global Const $CFG_SMALLEXPL_DOT_LIFE_MIN  = 20   ; life = rnd(20,32)
Global Const $CFG_SMALLEXPL_DOT_LIFE_MAX  = 32
Global Const $CFG_SMALLEXPL_DOT_FRICT     = 0.96
Global Const $CFG_SMALLEXPL_DOT_SCALE_MIN = 0.5  ; scaleX = scaleY = rnd(0.5,1), FIGE
Global Const $CFG_SMALLEXPL_DOT_SCALE_MAX = 1
Global Const $CFG_SMALLEXPL_DOT_GLOW_GAIN = 4    ; GlowFilter(col, 1, 8,8, 4)

; -------------------------------------------------------------------------------------
;  PSYATTACK (Fx.hx:1377) et PSYATTACKTEACHER (Fx.hx:1395) - transcription LITTERALE
;
;    public function psyAttack(iso:Iso, col:Int, ?n=5) {
;        init();
;        var pt = iso.getHead();
;        for( i in 0...n ) {
;            var p = new Particle(pt.x, pt.y);
;            p.reset();
;            p.graphics.lineStyle(1, col, 0.5, flash.display.LineScaleMode.NONE);
;            p.graphics.drawCircle(0,0, 3);
;            p.ds = 0.05;
;            p.dx = -0.5;
;            p.dy = -p.dx*0.5;
;            p.life = 20;
;            p.delay = i*10;
;            register(p);
;        }
;    }
;
;    public function psyAttackTeacher(iso:Iso, col:Int, ?n=5) {
;        init();
;        var pt = iso.getHead();
;        for( i in 0...n ) {
;            var p = new Particle(pt.x+5, pt.y-2);
;            p.reset();
;            p.graphics.lineStyle(1, col, 0.7, flash.display.LineScaleMode.NONE);
;            p.graphics.drawCircle(0,0, 3);
;            p.ds = 0.05;
;            p.dx = 0.5;
;            p.dy = -p.dx*0.5;
;            p.life = 20;
;            p.delay = i*10;
;            register(p);
;        }
;    }
;
;  DEUX FONCTIONS, UN SEUL EFFET MIROIR. Elles ne different que par quatre nombres, et
;  l'issue #52 demandait explicitement de les porter ensemble :
;
;    | source           | naissance | dx   | alpha du stylo |
;    |------------------|-----------|------|----------------|
;    | psyAttack        | (x, y)    | -0.5 | 0.5            |
;    | psyAttackTeacher | (x+5,y-2) | +0.5 | 0.7            |
;
;   - LA DIAGONALE EST ISOMETRIQUE, ET ELLE EST DERIVEE DE dx. dy = -dx*0.5 : ce n'est pas
;     un tirage mais la pente de la §10.2, celle des cases de la grille. Cote eleve
;     (dx = -0.5) l'anneau part vers la GAUCHE et vers le BAS ; cote professeur
;     (dx = +0.5) vers la DROITE et vers le HAUT. Les deux s'eloignent l'un de l'autre.
;   - LE MOUVEMENT EST MINUSCULE ET LE GROSSISSEMENT NE L'EST PAS. Sur les 20 frames de
;     vie plus 10 de fondu, l'anneau ne parcourt que 15 px - mais ds = 0.05 le fait passer
;     de 3 px de rayon a 7,5 px. Ce qui se lit est le gonflement, pas la derive.
;   - DELAY = i*10 : les cinq anneaux sont separes de dix frames Flash, soit un tiers de
;     seconde chacun. Pour une vie de 20 + 10, il n'y en a JAMAIS plus de trois vivants a
;     la fois, et la sequence entiere dure ~1,7 s. C'est un chapelet, pas une gerbe.
;   - LineScaleMode.NONE EST DEJA CE QUE FAIT LE MOTEUR : le stylo reste a 1 px quelle que
;     soit l'echelle. C'est le seul lineStyle de Fx.hx a le demander explicitement, et
;     c'est le seul ou le portage est exact plutot qu'approche (cf. sacredHalo et
;     moveFeedBack, ou le mode par defaut NORMAL n'est pas suivi).
;
;  Couleur : le lineStyle porte col et aucun filtre n'est pose. Variante
;  $PAL_VAR_SURPRISE, comme partout ou le coeur et le halo valent col.
; -------------------------------------------------------------------------------------
Global Const $CFG_PSYATTACK_COUNT      = 5    ; ?n=5
Global Const $CFG_PSYATTACK_RADIUS     = 3    ; drawCircle(0,0, 3)
Global Const $CFG_PSYATTACK_PEN_WIDTH  = 1    ; lineStyle(1, col, ..., NONE)
Global Const $CFG_PSYATTACK_DS         = 0.05 ; ISOTROPE
Global Const $CFG_PSYATTACK_LIFE       = 20
Global Const $CFG_PSYATTACK_DELAY_STEP = 10   ; delay = i*10
Global Const $CFG_PSYATTACK_ISO_Y      = -0.5 ; dy = -dx*0.5
; Cote eleve.
Global Const $CFG_PSYATTACK_DX         = -0.5
Global Const $CFG_PSYATTACK_PEN_ALPHA  = 0.5
; Cote professeur : meme boucle, quatre nombres changes.
Global Const $CFG_PSYTEACH_OFFSET_X    = 5    ; new Particle(pt.x+5, pt.y-2)
Global Const $CFG_PSYTEACH_OFFSET_Y    = -2
Global Const $CFG_PSYTEACH_DX          = 0.5
Global Const $CFG_PSYTEACH_PEN_ALPHA   = 0.7

; -------------------------------------------------------------------------------------
;  PAPERS (Fx.hx:1458) - les feuilles qui retombent et s'immobilisent
;
;      var pt = iso.getFeet();
;      for(i in 0...n) {
;          var r = rnd(8,20,true);
;          var w = rnd(3,6);
;          var h = w*1.3;
;          var p = new Particle(pt.x+rnd(0,5,true), pt.y-rnd(0,5));
;          p.reset();
;          var spr = new Sprite();
;          spr.graphics.beginFill(Color.brightnessInt(0xDFDAD0, -rnd(0,0.3)), 1);
;          spr.graphics.drawRect(-w*0.5, -h*0.5, w, h);
;          p.addChild(spr);
;          p.dy = -rnd(2,4);
;          p.dx = rnd(0.1,1,true);
;          p.delay = rnd(0, n*0.1);
;          p.scaleY = rnd(0.4,0.6);
;          p.gy = 0.2;
;          p.groundY = pt.y - 15 + rnd(0,25);
;          p.bounce = 0;
;          p.onBounce = function() { r *= 0.5; p.frictX = 0.8; p.gy = 0; p.life = 0; }
;          p.onUpdate = function() { spr.rotation += r; }
;          register(p);
;      }
;
;  L'onUpdate NE FAIT QUE TOURNER LE RECTANGLE, et c'est pour cela qu'il ne demande aucun
;  Call() : `spr` est un enfant immobile qui ne porte qu'un drawRect centre, donc le faire
;  tourner de r degres par frame revient exactement au dr d'une boite de particule. Le
;  rectangle DEVIENT la boite, le sixieme hook de Fx.hx porte sans callback.
;
;  L'onBounce, LUI, EST UNE RECETTE ($PBOUNCE_PAPERS) - et c'est la premiere a toucher la
;  ROTATION et la FRICTION, la ou les trois precedentes ne touchaient que la vitesse, le sol
;  et la vie. La feuille se pose : elle perd la moitie de son tournoiement, sa derive
;  laterale est freinee a 0.8, sa gravite est annulee et sa vie tombe a zero - dix frames de
;  fondu sur place. bounce = 0 : le rebond nu ne laisse que le recentrage a groundY - 1.
;
;  LE SOL EST TIRE PAR FEUILLE SUR UNE BANDE DE 25 px qui commence 15 px AU-DESSUS des
;  pieds : une partie du tas se pose donc plus haut que le point d'ancrage, ce qui donne son
;  epaisseur a la pile. C'est le seul effet porte dont le plan de coupe puisse etre au-dessus
;  de la naissance.
;
;  ECART ASSUME - L'ORDRE DE L'ECHELLE ET DE LA ROTATION EST INVERSE. Cote Flash, scaleY
;  est pose sur la PARTICULE et la rotation sur son ENFANT : la transformation est donc
;  Echelle(1, sy) o Rotation, et le rectangle qui tourne s'aplatit dans l'espace ECRAN -
;  c'est ce qui fait le battement d'une feuille vue de trois quarts. Le moteur, lui, met
;  l'echelle sur les demi-dimensions de la boite AVANT de la tourner (Rotation o Echelle) :
;  il fait tourner un rectangle deja aplati, d'epaisseur apparente constante. Corriger
;  demanderait un cisaillement dans le chemin par frame, paye par toutes les particules de
;  tous les effets pour le seul cas ou une echelle ANISOTROPE rencontre une rotation - les
;  deux autres echelles anisotropes portees (le disque de done, l'anneau de moveFeedBack)
;  ne tournent pas.
;
;  Couleur : 0xDFDAD0 CABLE dans le source (un blanc casse), assombri par particule de 0 a
;  30 % en HSL, et AUCUN filtre. La touche num + ne repeint donc pas les feuilles - mais
;  l'assombrissement, lui, est un tirage PAR PARTICULE, ce qu'un couple de palette ne sait
;  pas porter. La reponse tient dans la table existante : la variante $PAL_VAR_PAPERS a ses
;  QUATRE entrees de couleur differentes (0 %, 10 %, 20 %, 30 %), et l'emetteur tire l'une
;  des quatre au lieu de resoudre la couleur courante. Ecart assume : quatre nuances au lieu
;  d'un continuum, pour zero champ de particule ajoute.
;
;  CONSEQUENCE A CONNAITRE : Particle_SetAllColor preserve la VARIANTE et remplace la
;  COULEUR. Appuyer sur num + pendant qu'un tas de feuilles est en vol les ramene donc
;  toutes a la meme nuance. C'est le seul endroit ou cette touche agisse sur un effet cense
;  y etre insensible, et c'est sans consequence : elle ne change pas la teinte, seulement
;  l'uniformite du tas deja emis.
; -------------------------------------------------------------------------------------
Global Const $CFG_PAPERS_COUNT       = 10    ; ?n=10
Global Const $CFG_PAPERS_SPREAD_X    = 5     ; rnd(0,5,true) - SIGNE
Global Const $CFG_PAPERS_SPREAD_Y    = 5     ; - rnd(0,5) : au-dessus des pieds
Global Const $CFG_PAPERS_SPIN_MIN    = 8     ; r = rnd(8,20,true), en DEGRES par frame
Global Const $CFG_PAPERS_SPIN_MAX    = 20
Global Const $CFG_PAPERS_W_MIN       = 3     ; w = rnd(3,6)
Global Const $CFG_PAPERS_W_MAX       = 6
Global Const $CFG_PAPERS_H_RATIO     = 1.3   ; h = w*1.3
Global Const $CFG_PAPERS_DY_MIN      = 2     ; dy = -rnd(2,4) : vers le HAUT
Global Const $CFG_PAPERS_DY_MAX      = 4
Global Const $CFG_PAPERS_DX_MIN      = 0.1   ; dx = rnd(0.1,1,true)
Global Const $CFG_PAPERS_DX_MAX      = 1
Global Const $CFG_PAPERS_DELAY_RATIO = 0.1   ; delay = rnd(0, n*0.1)
Global Const $CFG_PAPERS_SCALE_Y_MIN = 0.4   ; scaleY = rnd(0.4,0.6), SANS increment
Global Const $CFG_PAPERS_SCALE_Y_MAX = 0.6
Global Const $CFG_PAPERS_GY          = 0.2
Global Const $CFG_PAPERS_GROUND_UP   = -15   ; groundY = pt.y - 15 + rnd(0,25)
Global Const $CFG_PAPERS_GROUND_RND  = 25
Global Const $CFG_PAPERS_BOUNCE      = 0     ; p.bounce = 0 : la feuille se pose
; life n'est PAS posee par l'effet : c'est celle du constructeur, 32 + Std.random(32).
Global Const $CFG_PAPERS_LIFE_MIN    = 32
Global Const $CFG_PAPERS_LIFE_STEPS  = 31
; onBounce : r *= 0.5 ; frictX = 0.8 ; gy = 0 ; life = 0
Global Const $CFG_PAPERS_BOUNCE_SPIN   = 0.5
Global Const $CFG_PAPERS_BOUNCE_FRICTX = 0.8
; La couleur cablee et le pas d'assombrissement de ses quatre nuances (cf. le pave).
Global Const $CFG_PAPERS_COLOR       = 0xDFDAD0
Global Const $CFG_PAPERS_DARKEN_STEP = -0.1  ; brightnessInt(col, -rnd(0,0.3)), 4 paliers

; -------------------------------------------------------------------------------------
;  ITEMRAIN (Fx.hx:1577) - la pluie d'objets qui rebondit
;
;      var pt = iso.getHead();
;      for(i in 0...n) {
;          var p = new Particle(pt.x + rnd(0,8,true), pt.y - 30 - rnd(0,5));
;          p.drawBox(2,1, col);
;          p.alpha = 0;
;          p.da = 0.2;
;          p.dr = rnd(5,15);
;          p.gy = 0.2;
;          p.delay = i*2;
;          p.dy = rnd(0,1);
;          p.groundY = iso.getFeet().y;
;          p.bounce = rnd(0.4, 0.8);
;          p.frictX = 0.95;
;          p.frictY = 0.96;
;          p.onBounce = function() {
;              if( p.dx==0 ) p.dx = rnd(0.5,2,true);
;              p.dr *= -1.3;
;          }
;          register(p);
;      }
;
;  LE SEUL EFFET DE Fx.hx QUI UTILISE UN VRAI COEFFICIENT DE RESTITUTION. Les quatre autres
;  effets a sol posent bounce = 0 ou 0.1 ; celui-ci tire rnd(0.4,0.8) par objet, et c'est
;  donc le seul cas ou le rebond nu de Particle.hx se voit vraiment (cf. BRIQUES-BLOQUANTES
;  §1). Le sol, lui, est le meme pour tout le lot : les pieds du personnage.
;
;  L'onBounce est la recette $PBOUNCE_ITEMRAIN, et elle AMPLIFIE au lieu d'amortir :
;   - dx ne recoit son coup de pied QU'AU PREMIER REBOND (le test `dx==0` du source, vrai
;     une seule fois puisque frictX = 0.95 ne ramene jamais une derive exactement a zero).
;     L'objet tombe donc a la verticale, puis part de biais des qu'il touche.
;   - dr *= -1.3 INVERSE le sens de rotation ET l'accelere de 30 % a chaque rebond. Trois
;     rebonds suffisent a doubler la vitesse de tournoiement.
;
;  L'objet NAIT INVISIBLE 30 a 35 px AU-DESSUS de la tete et monte a pleine opacite en cinq
;  frames (da = 0.2) : le lot apparait en tombant, il ne surgit pas.
;
;  Differences de SIGNATURE : `iso` devient (x, y) - le source lit getHead() - et le SOL
;  s'ouvre en parametre, comme pour rainDots : le source lit getFeet() sur le meme
;  personnage, et le defaut est l'ecart tete -> pieds d'un Student.
;
;  Couleur : la boite porte col nu et aucun filtre n'est pose. Variante $PAL_VAR_SURPRISE.
; -------------------------------------------------------------------------------------
Global Const $CFG_ITEMRAIN_COUNT      = 10   ; n : aucun defaut cote Haxe, valeur de demo
Global Const $CFG_ITEMRAIN_SPREAD_X   = 8    ; rnd(0,8,true) - SIGNE
Global Const $CFG_ITEMRAIN_OFFSET_Y   = -30  ; pt.y - 30 - rnd(0,5)
Global Const $CFG_ITEMRAIN_SPREAD_Y   = 5
Global Const $CFG_ITEMRAIN_BOX_W      = 2    ; drawBox(2,1, col)
Global Const $CFG_ITEMRAIN_BOX_H      = 1
Global Const $CFG_ITEMRAIN_DA         = 0.2  ; alpha = 0 -> plein en cinq frames
Global Const $CFG_ITEMRAIN_DR_MIN     = 5    ; dr = rnd(5,15), en DEGRES, NON signe
Global Const $CFG_ITEMRAIN_DR_MAX     = 15
Global Const $CFG_ITEMRAIN_GY         = 0.2
Global Const $CFG_ITEMRAIN_DELAY_STEP = 2    ; delay = i*2
Global Const $CFG_ITEMRAIN_DY_MAX     = 1    ; dy = rnd(0,1)
Global Const $CFG_ITEMRAIN_BOUNCE_MIN = 0.4  ; bounce = rnd(0.4,0.8) : LE vrai rebond
Global Const $CFG_ITEMRAIN_BOUNCE_MAX = 0.8
Global Const $CFG_ITEMRAIN_FRICT_X    = 0.95
Global Const $CFG_ITEMRAIN_FRICT_Y    = 0.96
; life n'est PAS posee par l'effet : c'est celle du constructeur, 32 + Std.random(32).
Global Const $CFG_ITEMRAIN_LIFE_MIN   = 32
Global Const $CFG_ITEMRAIN_LIFE_STEPS = 31
; Defaut du sol : l'ecart tete -> pieds d'un Student, le meme que celui de rainDots.
Global Const $CFG_ITEMRAIN_FEET_DY    = $CFG_DONE_FEET_Y - $CFG_DONE_HEAD_Y
; onBounce : dx = rnd(0.5,2,true) au premier rebond, puis dr *= -1.3 a chacun.
Global Const $CFG_ITEMRAIN_KICK_MIN   = 0.5
Global Const $CFG_ITEMRAIN_KICK_MAX   = 2
Global Const $CFG_ITEMRAIN_SPIN_GAIN  = -1.3

; -------------------------------------------------------------------------------------
;  FADEIN (Fx.hx:1872), FADEOUT (Fx.hx:1885) et CROSSFADE (Fx.hx:1896) - les trois voiles
;
;      public function fadeIn(col:Int, duration:Float) {
;          var spr = new Sprite();
;          man.dm.add(spr, Const.DP_INTERF);
;          spr.graphics.beginFill(col, 1);
;          spr.graphics.drawRect(0,0,Const.WID, Const.HEI);
;          man.tw.create(spr, "alpha", 0, TEase, duration).onEnd = function() {
;              spr.parent.removeChild(spr);
;          }
;      }
;
;      public function fadeOut(col:Int, duration:Float) {
;          ... meme voile, mais spr.alpha = 0 puis tween vers 1, et AUCUN onEnd.
;      }
;
;      public function crossFade(col:Int, fadeDuration:Float, gapDuration:Float) {
;          ... le voile de fadeOut, puis
;          man.delayer.add(function() {
;              man.tw.create(spr, "alpha", 0, TEase, fadeDuration).onEnd = function() {
;                  spr.parent.removeChild(spr);
;              }
;          }, gapDuration+fadeDuration);
;      }
;
;  LES TROIS SONT LE MEME OBJET D'AFFICHAGE QUE flashBang - un quad aux dimensions du
;  buffer - et ils n'ont demande AUCUNE ligne dans la boucle de particules. Ils ne
;  partagent pourtant pas son slot : le source cree un `new Sprite()` a chaque appel la ou
;  flashBang reutilise `man.flashBang`, et les deux garde-fous de flashBang (le fps et
;  l'alpha deja en cours) ne doivent surtout pas s'appliquer a un fondu. D'ou un genre
;  d'objet distinct, $OVL_FADE, que Overlay_Find($OVL_VEIL) ne voit pas.
;
;  LE VOILE DE fadeOut NE DISPARAIT JAMAIS, et c'est le source qui le veut : son tween n'a
;  pas d'onEnd, l'ecran reste couvert. Dans le jeu c'est exactement le point : la scene
;  change dessous. Dans la demo, le pave num. - le retire avec le reste (Engine_Reset
;  appelle Tween_Clear).
;
;  crossFade EST LE SEUL DES TROIS A DEMANDER LE DELAYER, et le delai est
;  gapDuration + fadeDuration - donc mesure depuis le DEBUT du premier fondu, pas depuis sa
;  fin. C'est la deuxieme entree de delayer du portage apres celle de bigText.
;
;  LA COULEUR ET LES DUREES SONT RECONSTITUEES : `col` et `duration` n'ont pas de defaut
;  cote Haxe et aucun site d'appel n'est fourni. Le blanc est retenu plutot que le noir des
;  transitions de scene - sur le fond noir de la demo, un voile noir serait invisible.
; -------------------------------------------------------------------------------------
Global Const $CFG_FADE_COLOR         = 0xFFFFFF ; reconstitue (cf. le pave)
Global Const $CFG_FADEIN_DEMO_MS     = 1000     ; duration : reconstitue
Global Const $CFG_FADEOUT_DEMO_MS    = 1000
Global Const $CFG_CROSSFADE_DEMO_MS  = 600      ; fadeDuration
Global Const $CFG_CROSSFADE_DEMO_GAP = 400      ; gapDuration

; -------------------------------------------------------------------------------------
;  PALMLIGHT (Fx.hx:1926) - le flash de paume, ses huit points et ses quatre traits
;
;      var pt = t.getHead();  pt.x+=16;  pt.y+=-8+3;
;      var p = new Particle(pt.x, pt.y);
;      p.reset();
;      var s = man.tiles.getSprite("hit",1);  s.setCenter(0.5, 0.5);  p.addChild(s);
;      p.rotation = rnd(0,360);
;      p.scaleX = p.scaleY = rnd(1.6, 2);
;      p.ds = -0.15;
;      p.life = 4;
;      p.filters = [ new GlowFilter(c, 1, 8,8,2) ];
;      register(p);
;
;      for(i in 0...dots) {                        // Points
;          var p = new Particle(pt.x+rnd(0,3,true), pt.y+rnd(0,3,true));
;          var a = rnd(0,6.28);
;          p.reset();
;          p.drawBox(3,1, c, rnd(0.5,1));
;          p.rotation = deg(a);
;          var s = rnd(1,2);
;          p.dx = Math.cos(a)*s;  p.dy = Math.sin(a)*s;
;          p.frictX = p.frictY = 0.9;
;          p.life = rnd(2,10);
;          p.filters = [ new GlowFilter(c,1, 4,4,2) ];
;          register(p);
;      }
;
;      for(i in 0...lines) {                       // Lignes
;          var p = new Particle(pt.x+rnd(0,3,true), pt.y+rnd(0,3,true));
;          var a = rnd(0,6.28);
;          p.reset();
;          p.drawBox(rnd(3,6), 1, c, rnd(0.5,1));
;          p.rotation = deg(a);
;          p.dx = rnd(2,4);
;          p.dy = -p.dx*0.5;
;          p.rotation = -33;                       // <- ECRASE la ligne du dessus
;          p.frictX = p.frictY = 0.9;
;          p.life = rnd(2,10);
;          p.filters = [ new GlowFilter(c,1, 4,4,2) ];
;          register(p);
;      }
;
;  LE BUG DU SOURCE EST REPRODUIT TEL QUEL, et l'issue #73 demandait de trancher : dans la
;  boucle des lignes, `p.rotation = -33` ecrase l'orientation aleatoire posee deux lignes
;  plus haut. Les quatre traits sont donc TOUS inclines de -33 degres, quelle que soit leur
;  direction de deplacement - qui, elle, reste la diagonale isometrique (dx = rnd(2,4),
;  dy = -dx*0.5, soit +-26,6 degres). Le tirage de `a` est quand meme consomme : il ne sert
;  plus qu'a garder la sequence aleatoire alignee sur celle du Haxe.
;
;  LE FLASH CENTRAL EST LE MEME SPRITE QUE CELUI DE smallExplosion (frame "hit" 1, echelle
;  1.6 a 2.0, ds = -0.15) : sa table de variantes est deja cuite, palier par palier, jusqu'a
;  2.1. Seul le gain du halo differe (2 ici, 2 la-bas - identique en fait), et l'ecart de
;  rayon (8 demande, 4 cuit) est le meme que celui deja documente pour smallExplosion.
;
;  DEUX ANCRAGES DANS UN SEUL : pt part de la tete, puis +16 en x et -5 en y (le -8+3 du
;  source). C'est la main tendue du professeur, pas sa tete.
;
;  Couleur : `c` est un PARAMETRE (defaut 0xFFAE40), la touche num + le repeint donc. Les
;  boites portent c et leur GlowFilter porte c : variante $PAL_VAR_SURPRISE. Le flash, lui,
;  ne lit que son halo (la frame d'atlas porte ses pixels) : variante $PAL_VAR_STANDARD.
; -------------------------------------------------------------------------------------
; ECART ASSUME au source (16 / -8+3) : recale sur la main tendue du sprite de
; James, dont la frame n'a pas les proportions du professeur d'origine (US #785).
Global Const $CFG_PALMLIGHT_OFFSET_X    = 15   ; pt.x += 16
Global Const $CFG_PALMLIGHT_OFFSET_Y    = 6    ; pt.y += -8+3
Global Const $CFG_PALMLIGHT_FLASH_SCALE_MIN = 1.6 ; scaleX = scaleY = rnd(1.6,2)
Global Const $CFG_PALMLIGHT_FLASH_SCALE_MAX = 2
Global Const $CFG_PALMLIGHT_FLASH_DS    = -0.15 ; ISOTROPE
Global Const $CFG_PALMLIGHT_FLASH_LIFE  = 4
Global Const $CFG_PALMLIGHT_FLASH_GLOW_GAIN = 2 ; GlowFilter(c, 1, 8,8, 2)
Global Const $CFG_PALMLIGHT_DOTS        = 8    ; ?dots=8
Global Const $CFG_PALMLIGHT_LINES       = 4    ; ?lines=4
Global Const $CFG_PALMLIGHT_JITTER      = 3    ; rnd(0,3,true) sur les DEUX axes
Global Const $CFG_PALMLIGHT_BOX_H       = 1    ; drawBox(w, 1, ...)
Global Const $CFG_PALMLIGHT_DOT_W       = 3    ; drawBox(3,1, ...)
Global Const $CFG_PALMLIGHT_ALPHA_MIN   = 0.5  ; alpha du remplissage : rnd(0.5,1)
Global Const $CFG_PALMLIGHT_ALPHA_MAX   = 1
Global Const $CFG_PALMLIGHT_DOT_SPEED_MIN = 1  ; s = rnd(1,2), moveAng manuel
Global Const $CFG_PALMLIGHT_DOT_SPEED_MAX = 2
Global Const $CFG_PALMLIGHT_FRICT       = 0.9  ; frictX = frictY = 0.9, les DEUX boucles
Global Const $CFG_PALMLIGHT_LIFE_MIN    = 2    ; life = rnd(2,10), les DEUX boucles
Global Const $CFG_PALMLIGHT_LIFE_MAX    = 10
Global Const $CFG_PALMLIGHT_LINE_W_MIN  = 3    ; drawBox(rnd(3,6), 1, ...)
Global Const $CFG_PALMLIGHT_LINE_W_MAX  = 6
Global Const $CFG_PALMLIGHT_LINE_DX_MIN = 2    ; dx = rnd(2,4) - NON signe
Global Const $CFG_PALMLIGHT_LINE_DX_MAX = 4
Global Const $CFG_PALMLIGHT_LINE_ISO_Y  = -0.5 ; dy = -dx*0.5
Global Const $CFG_PALMLIGHT_LINE_ROT    = -33  ; ECRASE deg(a) - le bug du source, reproduit

; -------------------------------------------------------------------------------------
;  CHARGEBALL (Fx.hx:2004) - les quatre halos superposes de la boule de charge
;
;      for(i in 0...4) {
;          var large = i<=1;
;          var p = new Particle(x,y);
;          p.reset();
;          var s = man.tiles.getSprite("hit",1);  s.setCenter(0.5,0.5);  p.addChild(s);
;          p.rotation = rnd(0,360);
;          p.scaleX = p.scaleY = scale * (large ? 1.3 : rnd(0.6, 0.8));
;          p.alpha = large ? 0.15 : rnd(0.5,0.7);
;          p.dr = rnd(2,9, true);
;          p.ds = large ? 0.01 : -0.01;
;          p.life = frames;
;          p.filters = [ new GlowFilter(color,1, 4,4,1) ];
;          register(p);
;      }
;
;  DEUX TIRAGES SUR QUATRE NE SONT PAS CONSOMMES POUR LES DEUX PREMIERS. Le ternaire de
;  Haxe est paresseux : `large ? 1.3 : rnd(0.6,0.8)` n'evalue le rnd que si large est faux.
;  Les deux grands halos ne tirent donc que leur rotation et leur dr ; les deux petits en
;  tirent quatre. C'est le seul effet du portage dont le NOMBRE de tirages depende de
;  l'iteration, et le respecter est ce qui garde la sequence alignee sur celle du Haxe.
;
;  DEUX COUCHES QUI VONT EN SENS INVERSE, au sens propre comme au figure : les grands
;  naissent a 1.3 et GROSSISSENT (ds = +0.01) a 15 % d'opacite, les petits naissent entre
;  0.6 et 0.8 et RETRECISSENT (ds = -0.01) a 50-70 %. Avec dr = rnd(2,9,true), chacun des
;  quatre tourne a sa vitesse et dans son sens : c'est ce battement qui fait la boule.
;
;  LA VIE EST IMPOSEE PAR L'APPELANT (`frames`), sans defaut cote Haxe : c'est une charge
;  qu'on tient, pas un impact. La valeur de demo est dans $CFG_CHARGEBALL_DEMO_FRAMES.
;
;  Couleur : `color` est un PARAMETRE (defaut 0xFFAC00) et seul son halo est lu, la frame
;  d'atlas portant ses pixels - variante $PAL_VAR_STANDARD, comme multiHits.
; -------------------------------------------------------------------------------------
Global Const $CFG_CHARGEBALL_COUNT       = 4     ; for(i in 0...4)
Global Const $CFG_CHARGEBALL_LARGE_LAST  = 1     ; large = i<=1
Global Const $CFG_CHARGEBALL_LARGE_SCALE = 1.3
Global Const $CFG_CHARGEBALL_SMALL_SCALE_MIN = 0.6
Global Const $CFG_CHARGEBALL_SMALL_SCALE_MAX = 0.8
Global Const $CFG_CHARGEBALL_LARGE_ALPHA = 0.15
Global Const $CFG_CHARGEBALL_SMALL_ALPHA_MIN = 0.5
Global Const $CFG_CHARGEBALL_SMALL_ALPHA_MAX = 0.7
Global Const $CFG_CHARGEBALL_DR_MIN      = 2     ; dr = rnd(2,9,true), en DEGRES
Global Const $CFG_CHARGEBALL_DR_MAX      = 9
Global Const $CFG_CHARGEBALL_LARGE_DS    = 0.01  ; les grands GROSSISSENT
Global Const $CFG_CHARGEBALL_SMALL_DS    = -0.01 ; les petits RETRECISSENT
Global Const $CFG_CHARGEBALL_GLOW_GAIN   = 1     ; GlowFilter(color, 1, 4,4, 1)
Global Const $CFG_CHARGEBALL_DEMO_FRAMES = 40    ; `frames` : impose par l'appelant
Global Const $CFG_CHARGEBALL_DEMO_SCALE  = 1     ; ?scale=1.0

; -------------------------------------------------------------------------------------
;  SLICES (Fx.hx:2026) - les entailles orientees
;
;      var pt = i.getHead();
;      var a = rnd(0, 6.28);
;      for(i in 0...n) {
;          var p = new Particle(pt.x + rnd(0,2,true), pt.y+rnd(0,4,true)+3);
;          p.reset();
;          var s = man.tiles.getSprite("hit",0);  s.setCenter(0.5,0.5);  p.addChild(s);
;          p.alpha = rnd(0.7, 1);
;          p.rotation = deg(a);
;          p.life = 0;
;          p.ds = -0.04;
;          p.dr = rnd(0,2);
;          p.delay = i*1.5 + rnd(0,1.5);
;          p.scaleX = p.scaleY = rnd(0.8, 2);
;          p.dx = Math.cos(a+1.6)*1;
;          p.dy = Math.sin(a+1.6)*1;
;          p.onStart = function() { flashBang(rnd(0.05,0.10), rnd(100,200)); }
;          p.filters = [ new GlowFilter(color, 1, 8,8,3) ];
;          a+=rnd(0.5, 2);
;          register(p);
;      }
;
;  L'ANGLE S'ACCUMULE, IL N'EST PAS TIRE A CHAQUE TOUR. `a` part d'un tirage unique avant la
;  boucle et avance de rnd(0.5,2) radians a CHAQUE iteration : les entailles balayent donc
;  un eventail qui tourne toujours dans le meme sens, de 30 a 115 degres par coup. Retirer
;  `a` a chaque tour donnerait un desordre uniforme - ce n'est pas le meme effet.
;
;  LE DEPLACEMENT EST PERPENDICULAIRE A L'ENTAILLE : dx/dy sont calcules sur `a+1.6`, soit
;  un quart de tour (1.6 rad ~ 91,7 degres) apres l'orientation du sprite. Chaque entaille
;  glisse donc de cote, jamais dans le sens de sa longueur.
;
;  MEME REGIME QUE multiHits POUR LE RESTE : life = 0 (dix frames de fondu), ds = -0.04, et
;  un onStart qui declenche un flashBang par entaille. Cet onStart est INSCRIT AU DELAYER a
;  l'emission, exactement comme celui de multiHits (son instant est connu : delay =
;  i*1.5 + rnd(0,1.5)) - c'est le sixieme hook de Fx.hx porte sans un seul Call(), et les
;  deux tirages du flash sont donc consommes ici et non deux frames plus tard.
;
;  LA FRAME EST LA "hit" 0, la seule de tout le portage : les quatre autres effets a sprite
;  d'impact tirent la frame 1. Ses variantes sont cuites au demarrage comme celles de la
;  frame 1, sur toute la table - l'echelle part de rnd(0.8,2) et descend jusqu'a 0.4.
;
;  Couleur : `color` est un PARAMETRE (defaut 0xFFAC00), seul son halo est lu - variante
;  $PAL_VAR_STANDARD, comme multiHits et chargeBall.
; -------------------------------------------------------------------------------------
Global Const $CFG_SLICES_COUNT       = 6     ; n : aucun defaut cote Haxe, valeur de demo
Global Const $CFG_SLICES_SPREAD_X    = 2     ; rnd(0,2,true)
Global Const $CFG_SLICES_SPREAD_Y    = 4     ; rnd(0,4,true)
; Valeur du source, retrouvee. L'ecart assume qui descendait les entailles sur la
; tete de l'eleve du jeu (+5, US #785) est remonte dans l'ancre commune des
; effets poses sur un eleve ($GFX_STUDENT_ANCHOR_OFFSET_Y, US #796) : il valait
; pour tous les emetteurs, pas pour celui-ci seul.
Global Const $CFG_SLICES_OFFSET_Y    = 3     ; pt.y + rnd(0,4,true) + 3
Global Const $CFG_SLICES_ALPHA_MIN   = 0.7   ; p.alpha = rnd(0.7,1)
Global Const $CFG_SLICES_ALPHA_MAX   = 1
Global Const $CFG_SLICES_DS          = -0.04 ; ISOTROPE
Global Const $CFG_SLICES_DR_MAX      = 2     ; dr = rnd(0,2), en DEGRES par frame
Global Const $CFG_SLICES_DELAY_STEP  = 1.5   ; delay = i*1.5 + rnd(0,1.5)
Global Const $CFG_SLICES_DELAY_RND   = 1.5
Global Const $CFG_SLICES_SCALE_MIN   = 0.8   ; scaleX = scaleY = rnd(0.8,2)
Global Const $CFG_SLICES_SCALE_MAX   = 2
Global Const $CFG_SLICES_SPEED       = 1     ; cos(a+1.6)*1
Global Const $CFG_SLICES_PERP        = 1.6   ; le quart de tour, en RADIANS
Global Const $CFG_SLICES_ANGLE_MIN   = 0.5   ; a += rnd(0.5,2) : ACCUMULATION
Global Const $CFG_SLICES_ANGLE_MAX   = 2
Global Const $CFG_SLICES_GLOW_GAIN   = 3     ; GlowFilter(color, 1, 8,8, 3)
; onStart : flashBang(rnd(0.05,0.10), rnd(100,200)), le meme que celui de multiHits.
Global Const $CFG_SLICES_FLASH_MIN   = 0.05
Global Const $CFG_SLICES_FLASH_MAX   = 0.10
Global Const $CFG_SLICES_FLASH_MS_MIN = 100
Global Const $CFG_SLICES_FLASH_MS_MAX = 200

; -------------------------------------------------------------------------------------
;  BOMB (Fx.hx:2070) - les deux vagues de disques qui retrecissent
;
;      for(i in 0...10) {
;          var p = new Particle(x + rnd(0,3,true), y+rnd(0,3,true));
;          p.drawCircle(rnd(2,4),0xFFFFFF);
;          p.dx = rnd(1, 8, true);
;          p.dy = rnd(1, 8, true);
;          p.frictX = p.frictY = rnd(0.80, 0.90);
;          p.life = rnd(5,20);
;          p.ds = -0.01;
;          p.filters = [ new GlowFilter(0xFFAC00, 1, 4,4, 3) ];
;          register(p);
;      }
;      for(i in 0...6) {
;          var p = new Particle(x + rnd(0,3,true), y+rnd(0,3,true));
;          p.drawCircle(rnd(5,10),0xFFFFFF);
;          p.dx = rnd(0.5, 2, true);
;          p.dy = rnd(0.5, 2, true);
;          p.frictX = p.frictY = 0.9;
;          p.life = rnd(10,20);
;          p.ds = -0.02;
;          p.filters = [ new GlowFilter(0xFFAC00, 1, 8,8, 3) ];
;          register(p);
;      }
;
;  UN SEUL drawCircle PAR PARTICULE, ET C'EST TOUT LE SUJET. bomb figurait dans la famille
;  des "grappes" de fumee (2 a 5 disques decentres) par erreur ; un grep l'a sorti de la,
;  comme smokeNova. Il ne demande donc que la brique circles telle qu'elle est ecrite.
;
;  DEUX VAGUES QUI NE SE MELANGENT PAS : dix petits disques (rayon 2 a 4) projetes jusqu'a
;  8 px/frame et freines au hasard entre 0.80 et 0.90, puis six gros (rayon 5 a 10) qui ne
;  partent qu'a 2 px/frame et vivent deux fois plus longtemps. Les premiers font la gerbe,
;  les seconds le coeur.
;
;  AUCUN reset(), DONC AUCUNE GRAVITE - c'est le AUTO_RESET_SETTINGS du constructeur qui
;  s'en charge (PORTAGE-FX §4, encadre de correction). Les disques flottent et s'eteignent
;  sur place, ils ne retombent pas.
;
;  Couleur : le disque est BLANC PUR et le GlowFilter porte 0xFFAC00, tous deux CABLES -
;  bomb n'a pas de parametre col. D'ou la variante $PAL_VAR_BOMB_DISC, dont les quatre
;  entrees sont identiques : la touche num + ne repeint pas cette explosion.
; -------------------------------------------------------------------------------------
Global Const $CFG_BOMB_JITTER          = 3    ; rnd(0,3,true) sur les DEUX axes
Global Const $CFG_BOMB_SMALL_COUNT     = 10   ; for(i in 0...10)
Global Const $CFG_BOMB_SMALL_R_MIN     = 2    ; drawCircle(rnd(2,4), 0xFFFFFF)
Global Const $CFG_BOMB_SMALL_R_MAX     = 4
Global Const $CFG_BOMB_SMALL_SPEED_MIN = 1    ; dx = dy = rnd(1,8,true), tires SEPAREMENT
Global Const $CFG_BOMB_SMALL_SPEED_MAX = 8
Global Const $CFG_BOMB_SMALL_FRICT_MIN = 0.80 ; frictX = frictY = rnd(0.80,0.90)
Global Const $CFG_BOMB_SMALL_FRICT_MAX = 0.90
Global Const $CFG_BOMB_SMALL_LIFE_MIN  = 5    ; life = rnd(5,20)
Global Const $CFG_BOMB_SMALL_LIFE_MAX  = 20
Global Const $CFG_BOMB_SMALL_DS        = -0.01
Global Const $CFG_BOMB_BIG_COUNT       = 6    ; for(i in 0...6)
Global Const $CFG_BOMB_BIG_R_MIN       = 5    ; drawCircle(rnd(5,10), 0xFFFFFF)
Global Const $CFG_BOMB_BIG_R_MAX       = 10
Global Const $CFG_BOMB_BIG_SPEED_MIN   = 0.5  ; dx = dy = rnd(0.5,2,true)
Global Const $CFG_BOMB_BIG_SPEED_MAX   = 2
Global Const $CFG_BOMB_BIG_FRICT       = 0.9
Global Const $CFG_BOMB_BIG_LIFE_MIN    = 10   ; life = rnd(10,20)
Global Const $CFG_BOMB_BIG_LIFE_MAX    = 20
Global Const $CFG_BOMB_BIG_DS          = -0.02
Global Const $CFG_BOMB_CORE_COLOR      = 0xFFFFFF ; drawCircle(..., 0xFFFFFF)
Global Const $CFG_BOMB_GLOW_COLOR      = 0xFFAC00 ; GlowFilter(0xFFAC00, ...)

; -------------------------------------------------------------------------------------
;  AIRWAVE VERTICAL (Fx.hx:356) - le souffle qui monte
;
;      for(i in 0...10) {
;          var p = new Particle(iso.sprite.x + 2 + rnd(0,4,true), iso.sprite.y + 24 - rnd(0,5));
;          p.reset();
;          p.drawBox(1, irnd(5,10), 0xFFFFFF, rnd(0.3, 0.8));
;          p.dy = -rnd(5,10);
;          p.life = irnd(0,10);
;          p.frictY = 0.80;
;          p.filters = [ new flash.filters.BlurFilter(2,8) ];
;          register(p);            // BlendMode.ADD
;      }
;
;  LE JUMEAU RETOURNE DE airWave, ET C'EST LITTERAL : memes dix traits, meme plage
;  d'alpha, meme friction de 0.80, meme absence de gravite. Trois choses seulement
;  changent, et toutes les trois disent "vertical" :
;   - la boite est 1 x irnd(5,10) au lieu de 8+irnd(0,10) x 1 - un trait DEBOUT ;
;   - il n'y a pas de rotation du tout, donc pas de getDirs ni d'atan2 : le mouvement est
;     l'axe Y pur, dy = -rnd(5,10) ;
;   - la friction n'est posee que sur Y. frictX reste a 1, celui de reset() - mais dx vaut
;     zero, la particule ne derive donc jamais et l'ecart n'est pas observable.
;
;  LE - rnd(0,5) DE L'ORDONNEE N'A PAS DE SIGNE ALEATOIRE, contrairement au rnd(0,4,true)
;  de l'abscisse : la dispersion verticale est TOUJOURS vers le haut, les traits naissent
;  entre y+19 et y+24. C'est la seule dissymetrie du lot.
;
;  ECART ASSUME - LE BlurFilter(2,8). C'est l'anisotropie INVERSE de celle d'airWave
;  (8,2), et le moteur n'a qu'un glow global isotrope (BRIQUES-BLOQUANTES.md §11) : le
;  trait sort net avec un halo rond, la ou le SWF le fond en un souffle continu etire vers
;  le haut. Meme ecart, deja documente, que airWave et earthAirWave.
;
;  Couleur : la boite est cablee sur 0xFFFFFF et le BlurFilter n'a pas de teinte, donc
;  variante $PAL_VAR_STANDARD - exactement comme airWave.
; -------------------------------------------------------------------------------------
Global Const $CFG_AIRWAVEV_COUNT      = 10   ; for(i in 0...10)
Global Const $CFG_AIRWAVEV_OFFSET_X   = 2    ; iso.sprite.x + 2
Global Const $CFG_AIRWAVEV_SPREAD_X   = 4    ; + rnd(0,4,true)
Global Const $CFG_AIRWAVEV_OFFSET_Y   = 24   ; iso.sprite.y + 24
Global Const $CFG_AIRWAVEV_RISE_Y     = 5    ; - rnd(0,5) : SANS signe aleatoire
Global Const $CFG_AIRWAVEV_BOX_WIDTH  = 1    ; drawBox(1, ...)
Global Const $CFG_AIRWAVEV_SIZE_MIN   = 5    ; ... irnd(5,10)
Global Const $CFG_AIRWAVEV_SIZE_MAX   = 10
Global Const $CFG_AIRWAVEV_ALPHA_MIN  = 0.3  ; rnd(0.3,0.8)
Global Const $CFG_AIRWAVEV_ALPHA_MAX  = 0.8
Global Const $CFG_AIRWAVEV_SPEED_MIN  = 5    ; dy = -rnd(5,10)
Global Const $CFG_AIRWAVEV_SPEED_MAX  = 10
Global Const $CFG_AIRWAVEV_LIFE_MIN   = 0    ; life = irnd(0,10)
Global Const $CFG_AIRWAVEV_LIFE_MAX   = 10
Global Const $CFG_AIRWAVEV_FRICTION_Y = 0.80 ; frictY SEUL : frictX reste a 1

; -------------------------------------------------------------------------------------
;  LA GRAPPE DE FUMEE - geometrie commune a smokeBomb, smoke et groundSmoke
;
;      for(j in 0...irnd(1,4)) {
;          p.graphics.endFill();
;          p.graphics.beginFill(col, alpha);
;          p.graphics.drawCircle(rnd(2,3,true), rnd(2,3,true), rnd(2,3));
;      }
;
;  Les trois effets ecrivent CES TROIS TIRAGES A L'IDENTIQUE - decalage de 2 a 3 px sur
;  chaque axe, rayon de 2 a 3 - et ne different que par le NOMBRE de satellites
;  (irnd(1,4) pour smokeBomb et smoke, irnd(2,4) pour groundSmoke), par le rayon du disque
;  CENTRE (6 pour smokeBomb, 4 pour les deux autres) et par l'alpha des satellites (le
;  meme que le centre sauf chez groundSmoke, qui les pose a 0.8 fois).
;
;  C'est de cet amas irregulier que vient la silhouette de la fumee : un disque unique
;  donnerait des bulles regulieres, et c'est exactement ce que la brique "circles" rendait
;  avant cette forme (cf. BRIQUES-BLOQUANTES.md §4).
; -------------------------------------------------------------------------------------
Global Const $CFG_SMOKE_SAT_OFF_MIN = 2      ; rnd(2,3,true), sur CHAQUE axe
Global Const $CFG_SMOKE_SAT_OFF_MAX = 3
Global Const $CFG_SMOKE_SAT_R_MIN   = 2      ; rnd(2,3)
Global Const $CFG_SMOKE_SAT_R_MAX   = 3

; -------------------------------------------------------------------------------------
;  SMOKE BOMB (Fx.hx:926) - l'amas qui se disperse
;
;      var pt = iso.getBodyCenter();
;      for(i in 0...20) {
;          var p = new Particle(pt.x+rnd(0,8,true), pt.y+rnd(0,10,true) + offsetY);
;          var alpha = rnd(0.4, 0.8);
;          p.graphics.beginFill(col, alpha);
;          p.graphics.drawCircle(0,0, 6);
;          for(j in 0...irnd(1,4)) { ... }          // la grappe, cf. le pave ci-dessus
;          p.dr = rnd(3,10,true);
;          p.dx = rnd(0.6, 1.5, true);
;          p.dy = rnd(0.6, 1.5, true);
;          p.frictX = p.frictY = 0.92;
;          p.life = rnd(10,30);
;          p.filters = [ new flash.filters.BlurFilter(2,2) ];
;          register(p, BlendMode.NORMAL);
;      }
;
;  AUCUN reset(), DONC AUCUNE GRAVITE : c'est le AUTO_RESET_SETTINGS du constructeur qui
;  s'en charge (PORTAGE-FX §4, encadre de correction). smokeBomb figurait justement dans la
;  liste des huit effets qu'on croyait heriter d'une gravite aleatoire ; il n'en herite
;  aucune, ses amas s'ecartent et s'eteignent sur place.
;
;  LE SEUL DES TROIS QUI SE DISPERSE DANS TOUTES LES DIRECTIONS : dx ET dy sont tires avec
;  un signe aleatoire. smoke monte, groundSmoke s'ouvre en anneau ; celui-ci explose.
;
;  ECART ASSUME - le BlurFilter(2,2), isotrope, couvert par le glow global.
;
;  Couleur : beginFill(col) et un flou sans teinte, donc coeur = halo = col - la variante
;  $PAL_VAR_SURPRISE, partagee avec surprise, risingDots et rainLines.
; -------------------------------------------------------------------------------------
Global Const $CFG_SMOKEBOMB_COUNT     = 20   ; for(i in 0...20)
Global Const $CFG_SMOKEBOMB_SPREAD_X  = 8    ; rnd(0,8,true)
Global Const $CFG_SMOKEBOMB_SPREAD_Y  = 10   ; rnd(0,10,true)
Global Const $CFG_SMOKEBOMB_ALPHA_MIN = 0.4  ; alpha = rnd(0.4,0.8)
Global Const $CFG_SMOKEBOMB_ALPHA_MAX = 0.8
Global Const $CFG_SMOKEBOMB_CORE_R    = 6    ; drawCircle(0,0, 6)
Global Const $CFG_SMOKEBOMB_SAT_MIN   = 1    ; irnd(1,4)
Global Const $CFG_SMOKEBOMB_SAT_MAX   = 4
Global Const $CFG_SMOKEBOMB_DR_MIN    = 3    ; dr = rnd(3,10,true), en DEGRES par frame
Global Const $CFG_SMOKEBOMB_DR_MAX    = 10
Global Const $CFG_SMOKEBOMB_SPEED_MIN = 0.6  ; dx = dy = rnd(0.6,1.5,true), tires SEPAREMENT
Global Const $CFG_SMOKEBOMB_SPEED_MAX = 1.5
Global Const $CFG_SMOKEBOMB_FRICTION  = 0.92
Global Const $CFG_SMOKEBOMB_LIFE_MIN  = 10   ; life = rnd(10,30)
Global Const $CFG_SMOKEBOMB_LIFE_MAX  = 30

; -------------------------------------------------------------------------------------
;  SMOKE (Fx.hx:952) - les trente bouffees qui montent
;
;      for(i in 0...30) {
;          var p = new Particle(iso.sprite.x + xOffset, iso.sprite.y+28 - rnd(0,3));
;          p.reset();
;          var alpha = rnd(0.4, 0.8);
;          p.graphics.beginFill(col, alpha);
;          p.graphics.drawCircle(0,0, 4);
;          for(j in 0...irnd(1,4)) { ... }          // la grappe
;          p.dr = rnd(3,10,true);
;          p.dx = rnd(0.05, 0.2, true);
;          p.dy = -rnd(0.6, 1.5);
;          p.gx = 0.01;
;          p.alpha = 0;
;          p.da = 0.05;
;          p.delay = i*0.5 + rnd(0,10);
;          p.life = irnd(40,64);
;          p.frictY = 0.97;
;          p.scaleX = p.scaleY = scale;
;          p.filters = [ new flash.filters.BlurFilter(2,2,1) ];
;          register(p, BlendMode.NORMAL);
;      }
;
;  L'EFFET LE PLUS LONG DU PORTAGE : irnd(40,64) frames de vie, plus un delai qui peut
;  atteindre i*0.5 + 10, soit ~25 frames pour la derniere bouffee. Une colonne de fumee
;  tient donc ~3 s a l'ecran, et trente particules y restent presque tout du long - c'est
;  le seul effet dont l'issue notait qu'il est "sensible au plafond $CFG_MAX_PARTICLES".
;  A 3000, il en faudrait cent simultanes pour le saturer.
;
;  gx = 0.01 EST UNE DERIVE JAMAIS AMORTIE : frictX reste a 1 (reset()), la bouffee part
;  donc lentement mais indefiniment vers la droite. Meme mecanique que celle d'illuminate,
;  le premier effet a avoir utilise gx.
;
;  scaleX = scaleY = scale EST FIXE, POSE UNE FOIS, SANS AUCUN INCREMENT. L'issue le disait
;  deja : "multiplier les rayons a l'emission suffit". C'est pourtant l'echelle STATIQUE du
;  moteur qui est utilisee ici, comme pour le disque au sol de done - et seulement quand
;  scale differe de 1, pour ne pas allumer le drapeau d'echelle animee sur le cas par
;  defaut. Le modele "un rayon, que l'echelle multiplie" reste ainsi intact pour la grappe,
;  dont les DECALAGES des satellites doivent suivre l'echelle autant que leurs rayons.
;
;  ECART ASSUME - le BlurFilter(2,2,1), isotrope, de qualite 1 : couvert par le glow global.
;
;  Couleur : comme smokeBomb, coeur = halo = col ($PAL_VAR_SURPRISE).
; -------------------------------------------------------------------------------------
Global Const $CFG_SMOKE_COUNT       = 30     ; for(i in 0...30)
Global Const $CFG_SMOKE_OFFSET_Y    = 28     ; iso.sprite.y + 28
Global Const $CFG_SMOKE_RISE_Y      = 3      ; - rnd(0,3) : SANS signe aleatoire
Global Const $CFG_SMOKE_ALPHA_MIN   = 0.4    ; alpha = rnd(0.4,0.8)
Global Const $CFG_SMOKE_ALPHA_MAX   = 0.8
Global Const $CFG_SMOKE_CORE_R      = 4      ; drawCircle(0,0, 4)
Global Const $CFG_SMOKE_SAT_MIN     = 1      ; irnd(1,4)
Global Const $CFG_SMOKE_SAT_MAX     = 4
Global Const $CFG_SMOKE_DR_MIN      = 3      ; dr = rnd(3,10,true), en DEGRES par frame
Global Const $CFG_SMOKE_DR_MAX      = 10
Global Const $CFG_SMOKE_DRIFT_MIN   = 0.05   ; dx = rnd(0.05,0.2,true)
Global Const $CFG_SMOKE_DRIFT_MAX   = 0.2
Global Const $CFG_SMOKE_SPEED_MIN   = 0.6    ; dy = -rnd(0.6,1.5) : TOUJOURS vers le haut
Global Const $CFG_SMOKE_SPEED_MAX   = 1.5
Global Const $CFG_SMOKE_GX          = 0.01   ; derive laterale jamais amortie
Global Const $CFG_SMOKE_DA          = 0.05   ; alpha part de 0
Global Const $CFG_SMOKE_DELAY_STEP  = 0.5    ; delay = i*0.5 + rnd(0,10)
Global Const $CFG_SMOKE_DELAY_RND   = 10
Global Const $CFG_SMOKE_LIFE_MIN    = 40     ; life = irnd(40,64)
Global Const $CFG_SMOKE_LIFE_MAX    = 64
Global Const $CFG_SMOKE_FRICTION_Y  = 0.97   ; frictY seul : frictX reste a 1

; -------------------------------------------------------------------------------------
;  GROUND SMOKE (Fx.hx:983) - l'anneau de fumee au sol
;
;      for(i in 0...30) {
;          var a = rnd(0, 2*3.1416);
;          var p = new Particle(iso.sprite.x + iso.sprite.scaleX*6 + Math.cos(a)*rnd(0,3),
;                               iso.sprite.y+24 + Math.sin(a)*rnd(0,5));
;          p.reset();
;          var alpha = rnd(0.5, 0.8);
;          p.graphics.beginFill(col, alpha);
;          p.graphics.drawCircle(0,0, 4);
;          for(j in 0...irnd(2,4)) {
;              p.graphics.endFill();
;              p.graphics.beginFill(col, alpha*0.8);      // PLUS PALES que le centre
;              p.graphics.drawCircle(rnd(2,3,true), rnd(2,3,true), rnd(2,3));
;          }
;          p.gy = -rnd(0, 0.005);
;          p.dr = rnd(2,3,true);
;          p.ds = -0.005;
;          p.moveAng(a, rnd(0.65, 0.7));
;          p.dy*=0.5; // transfo iso
;          p.alpha = 0;
;          p.da = 0.05;
;          p.delay = i + rnd(0,15);
;          p.life = irnd(50,74);
;          p.scaleX = p.scaleY = scale;
;          p.filters = [ new flash.filters.BlurFilter(2,2,1) ];
;          register(p, BlendMode.NORMAL);
;      }
;
;  L'ANGLE SERT DEUX FOIS, ET C'EST TOUT L'EFFET : il place la particule sur une ellipse
;  autour du point d'ancrage, PUIS il oriente son deplacement (moveAng) dans la meme
;  direction. Chaque bouffee part donc du centre vers l'exterieur en ligne droite - c'est
;  ce qui fait l'anneau qui s'ouvre. Le dy*=0.5 qui suit ecrase la moitie de la composante
;  verticale : la perspective isometrique, comme le rnd(0,5) contre le rnd(0,3) de la
;  position de depart.
;
;  gy NEGATIF, ET MINUSCULE : -rnd(0, 0.005). La fumee ne retombe pas, elle monte
;  imperceptiblement - 0,005 px/frame^2 pendant 74 frames font moins de 14 px au total, et
;  la friction est a 1. C'est le seul gy negatif du portage.
;
;  ds = -0.005 SUR 74 FRAMES fait perdre 37 % de la taille. Le disque central ET les
;  satellites retrecissent ensemble, decalages compris : c'est l'echelle du moteur qui
;  multiplie les deux, pas un rayon corrige a l'emission.
;
;  LE SEUL EFFET A DEUX ALPHAS DE REMPLISSAGE DANS LA MEME PARTICULE, d'ou le quatrieme
;  flottant par satellite (cf. le pave "BRIQUE CIRCLES FORME 2" en tete de fichier).
;
;  iso.sprite.scaleX vaut +1 ou -1 dans le jeu : c'est l'ORIENTATION du personnage. Elle
;  devient un parametre de signe cote portage, faute de scene isometrique.
;
;  ECART ASSUME - le BlurFilter(2,2,1), comme smoke.
;
;  Couleur : coeur = halo = col ($PAL_VAR_SURPRISE), comme les deux autres fumees.
; -------------------------------------------------------------------------------------
Global Const $CFG_GROUNDSMOKE_COUNT      = 30    ; for(i in 0...30)
Global Const $CFG_GROUNDSMOKE_OFFSET_X   = 6     ; iso.sprite.scaleX*6 : signe = orientation
Global Const $CFG_GROUNDSMOKE_RING_X     = 3     ; cos(a)*rnd(0,3)
Global Const $CFG_GROUNDSMOKE_OFFSET_Y   = 24    ; iso.sprite.y + 24
Global Const $CFG_GROUNDSMOKE_RING_Y     = 5     ; sin(a)*rnd(0,5)
Global Const $CFG_GROUNDSMOKE_ALPHA_MIN  = 0.5   ; alpha = rnd(0.5,0.8)
Global Const $CFG_GROUNDSMOKE_ALPHA_MAX  = 0.8
Global Const $CFG_GROUNDSMOKE_CORE_R     = 4     ; drawCircle(0,0, 4)
Global Const $CFG_GROUNDSMOKE_SAT_MIN    = 2     ; irnd(2,4) : DEUX au minimum
Global Const $CFG_GROUNDSMOKE_SAT_MAX    = 4
Global Const $CFG_GROUNDSMOKE_SAT_ALPHA  = 0.8   ; beginFill(col, alpha*0.8)
Global Const $CFG_GROUNDSMOKE_GY_MAX     = 0.005 ; gy = -rnd(0, 0.005) : vers le HAUT
Global Const $CFG_GROUNDSMOKE_DR_MIN     = 2     ; dr = rnd(2,3,true), en DEGRES par frame
Global Const $CFG_GROUNDSMOKE_DR_MAX     = 3
Global Const $CFG_GROUNDSMOKE_DS         = -0.005
Global Const $CFG_GROUNDSMOKE_SPEED_MIN  = 0.65  ; moveAng(a, rnd(0.65,0.7))
Global Const $CFG_GROUNDSMOKE_SPEED_MAX  = 0.7
Global Const $CFG_GROUNDSMOKE_ISO_Y      = 0.5   ; dy *= 0.5 : la transfo iso
Global Const $CFG_GROUNDSMOKE_DA         = 0.05  ; alpha part de 0
Global Const $CFG_GROUNDSMOKE_DELAY_RND  = 15    ; delay = i + rnd(0,15)
Global Const $CFG_GROUNDSMOKE_LIFE_MIN   = 50    ; life = irnd(50,74)
Global Const $CFG_GROUNDSMOKE_LIFE_MAX   = 74

; -------------------------------------------------------------------------------------
;  NOVA (Fx.hx:1175) - l'anneau en degrade qui grossit en ralentissant
;
;      back();
;      var w = 7*sizeRatio;
;      var p = new Particle(pt.x, pt.y);
;      p.reset();
;      var m = new flash.geom.Matrix();
;      m.createGradientBox(w, w*0.5, 0, -w*0.5, -w*0.25);
;      var c = Color.brightnessInt(col, 0.6);
;      p.graphics.beginGradientFill(RADIAL, [col,col,col], [0,0,0.8], [0,160,255], m);
;      p.graphics.drawEllipse(-w*0.5, -w*0.25, w, w*0.5);
;      p.life = 999;
;      p.da = -0.05;
;      p.delay = 5;
;      p.ds = 1.5;
;      p.onUpdate = function() {
;          p.ds*=0.90;
;          if( p.alpha<=0 ) p.life = 0;
;      }
;      register(p, blend!=null ? blend : BlendMode.NORMAL);
;
;  UNE SEULE PARTICULE, ET SON onUpdate TOMBE EN DEUX MORCEAUX, sans un seul Call() :
;   - `ds *= 0.90` devient $PSCALE_DAMPED, un champ d'amortissement d'increment (cf. le
;     pave "ECHELLE ANIMEE" de Particle.au3). C'etait annonce mot pour mot par
;     BRIQUES-BLOQUANTES.md §3 : "un champ friction d'echelle".
;   - `if( alpha<=0 ) life = 0` devient une VIE CALCULEE A L'EMISSION, le precedent de orb.
;     alpha part de 1 et perd 0.05 par frame : il atteint zero en exactement 20 frames, et
;     life = 999 n'a jamais servi qu'a laisser l'alpha decider. $CFG_NOVA_LIFE = 20 donne
;     donc la meme mort, une frame de fondu plus tard, sans hook.
;
;  LE life = 999 DU SOURCE N'EST PAS UNE DUREE, C'EST UN "JAMAIS PAR LA VIE". Le lire comme
;  une duree laisserait la particule occuper un slot pendant 999 frames apres s'etre
;  eteinte a la vingtieme.
;
;  L'ECHELLE DE DEPART EST ANISOTROPE ET L'INCREMENT DOIT L'ETRE AUSSI. Flash dessine une
;  ellipse w x w*0.5 a scaleX = scaleY = 1, et ds ajoute la meme chose aux deux. Ici le
;  rayon est unique (rx = R*scaleX, ry = R*scaleY) : l'aplatissement est porte par
;  scaleY = 0.5, et l'increment de Y doit donc valoir la MOITIE de celui de X pour que le
;  rapport 2:1 tienne toute la vie. Un increment isotrope ferait tendre l'ellipse vers le
;  cercle en grossissant. C'est le cas symetrique de moveFeedBack, qui avait apporte
;  l'echelle de depart anisotrope sous increment isotrope.
;
;  LE `var c = Color.brightnessInt(col, 0.6)` DU SOURCE NE SERT A RIEN : il est calcule
;  puis jamais utilise, le degrade prend [col,col,col]. Reproduit tel quel - c'est-a-dire
;  pas reproduit du tout, comme les deux tirages morts de dotsExplosion sont conserves
;  parce qu'ils consomment du hasard, alors que celui-ci n'en consomme pas.
;
;  ECART ASSUME - la rampe de $CFG_GRADIENT_RAMP_STEPS anneaux qui tient lieu de degrade
;  radial, et l'absence de calques back() / front(). Cf. le pave "LISTE DE CERCLES" de
;  Renderer.au3 pour le detail des deux ecarts du degrade.
;
;  Couleur : le degrade est [col,col,col] et il n'y a aucun filtre, donc coeur = halo = col
;  ($PAL_VAR_SURPRISE).
; -------------------------------------------------------------------------------------
Global Const $CFG_NOVA_WIDTH      = 7      ; w = 7*sizeRatio
Global Const $CFG_NOVA_FLATTEN    = 0.5    ; l'ellipse fait w x w*0.5
Global Const $CFG_NOVA_FILL_ALPHA = 0.8    ; le 3e arret du degrade
Global Const $CFG_NOVA_DA         = -0.05  ; alpha part de 1 et descend
Global Const $CFG_NOVA_LIFE       = 20     ; DEDUIT : 1 / 0.05, l'instant ou alpha atteint 0
Global Const $CFG_NOVA_DELAY      = 5
Global Const $CFG_NOVA_DS         = 1.5
Global Const $CFG_NOVA_DS_DAMP    = 0.90   ; onUpdate : ds *= 0.90

; -------------------------------------------------------------------------------------
;  HIT (Fx.hx:1494) - l'anneau d'impact
;
;      var p = new Particle(x,y);
;      if( randPos ) p.setPos( x+rnd(0,4,true), y+rnd(0,4,true) );
;      p.reset();
;      p.graphics.lineStyle(1, Color.brightnessInt(col, 0.6), alpha*rnd(0.6,1), LineScaleMode.NONE);
;      var r = 2;
;      p.graphics.drawCircle(0,0,r);
;      p.rotation = rnd(0,360);
;      p.dr = rnd(30,50);
;      p.ds = 0.15;
;      p.life = rnd(2,6);
;      p.onUpdate = function() {
;          p.ds*=0.95;
;          p.dr*=0.85;
;      }
;      p.filters = [new flash.filters.GlowFilter(col, 0.5, 4,4, 2)];
;      register(p, BlendMode.HARDLIGHT);
;
;  DEUX A SIX FRAMES DE VIE : l'effet le plus court du portage. Un anneau de 2 px qui
;  grossit d'un sixieme par frame en ralentissant, et qui a disparu avant qu'on l'ait vu -
;  c'est voulu, hit est un accent, pas une forme.
;
;  SON onUpdate TOMBE EN DEUX MORCEAUX, ET LE SECOND NE COUTE RIEN DU TOUT :
;   - `ds *= 0.95` devient $PSCALE_DAMPED, le meme champ que celui de nova.
;   - `dr *= 0.85` N'EST PAS PORTE, ET NE PEUT PAS ETRE OBSERVE. La particule est un anneau
;     ISOTROPE centre sur elle-meme, sous une echelle isotrope : la tourner est l'identite.
;     C'est le meme argument que le "AUCUNE ROTATION" de la liste de cercles, pousse d'un
;     cran. Le p.rotation = rnd(0,360) n'est pas pose non plus, pour la meme raison - et
;     poser un dr non nul couterait un Cos et un Sin par frame pour un resultat identique
;     au pixel pres. Aucun champ "friction de rotation" n'a donc ete ajoute au moteur.
;
;  A PORTER AVANT LA FAMILLE PROJECTILE, ET C'EST DEJA VRAI : projHoming, projLines,
;  projDots, projHit et dustCeil l'appellent tous. dustCeil est porte en meme temps que lui
;  et son appel est COMMENTE dans le source (`//hit(x,y);`) - il n'est donc pas rejoue.
;
;  ECART ASSUME - LE BLEND HARDLIGHT. C'est le SEUL usage de ce mode dans tout Fx.hx, et le
;  moteur ne compose qu'en additif sur fond noir (PORTAGE-FX §5). Sur le fond noir de la
;  demo, hardLight(0, s) vaut 0 pour tout s < 0.5 et 2s-1 au-dela : Flash n'y ecrirait donc
;  presque rien. L'anneau est compose en additif comme le reste - c'est le seul moyen de le
;  verifier a l'oeil, et l'ecart est le meme que celui des trois OVERLAY deja documentes.
;
;  ECART ASSUME - le `strength 2` et l'`alpha 0.5` du GlowFilter, absorbes par le glow
;  global comme pour tous les effets a halo non cuit.
;
;  Couleur : le TRAIT est Color.brightnessInt(col, 0.6) et le GlowFilter porte col nu. Deux
;  teintes differentes dans le meme effet, donc une variante a part - $PAL_VAR_HIT. `col`
;  vaut 0xFF9F35 par defaut cote Haxe ; ici il suit la couleur courante du moteur comme
;  partout ailleurs, la touche num + repeint donc l'anneau.
; -------------------------------------------------------------------------------------
Global Const $CFG_HIT_RAND_POS    = 4      ; randPos : rnd(0,4,true) sur les deux axes
Global Const $CFG_HIT_RADIUS      = 2      ; var r = 2
Global Const $CFG_HIT_PEN_WIDTH   = 1      ; lineStyle(1, ...)
Global Const $CFG_HIT_ALPHA_MIN   = 0.6    ; alpha * rnd(0.6,1)
Global Const $CFG_HIT_ALPHA_MAX   = 1
Global Const $CFG_HIT_DS          = 0.15
Global Const $CFG_HIT_DS_DAMP     = 0.95   ; onUpdate : ds *= 0.95
Global Const $CFG_HIT_LIFE_MIN    = 2      ; life = rnd(2,6)
Global Const $CFG_HIT_LIFE_MAX    = 6
Global Const $CFG_HIT_CORE_BRIGHT = 0.6    ; Color.brightnessInt(col, 0.6) sur le trait

; -------------------------------------------------------------------------------------
;  DUST CEIL (Fx.hx:1515) - la poussiere qui tombe du plafond
;
;      var h = 40;
;      var a = rnd(0, 6.28);                          // TIRAGE MORT : ecrase des la boucle
;      var n = Math.max( 6, Math.ceil(25*radius/120) );
;      for( j in 0...Std.int(n) ) {
;          a = 3.14 * j/n + rnd(0,0.2);
;          var x = centerX + Math.cos(a) * rnd(0,radius);
;          var y = centerY - h + Math.sin(a) * rnd(0,radius*0.5);
;          //hit(x,y);
;          for( i in 0...irnd(2,5) ) {
;              var p = new Particle(x,y);
;              p.reset();
;              p.alpha = 0;
;              p.da = 0.1;
;              p.drawBox(1,1, 0xC0C0C0, rnd(0.2,0.8));
;              p.gy = rnd(0.08, 0.20);
;              p.frictX = 0.95;
;              p.frictY = 0.93;
;              p.groundY = y + h;
;              p.life = rnd(40,55);
;              register(p, BlendMode.NORMAL);
;              p.filters = [ new flash.filters.BlurFilter(0,2) ];
;              var n = 0;
;              p.onBounce = function() {
;                  n++;
;                  if( n==1 ) { p.dx = rnd(0.3,0.5,true); p.alpha *= 0.6; }
;                  if( n>=2 ) { p.gy = p.dy = 0; p.bounce = 0; p.life = rnd(10,20); }
;                  p.filters = [ new DropShadowFilter(1,90, 0x0,0.5, 2,2) ];
;              }
;          }
;          var p = new Particle(x,y);                 // HORS de la boucle interne
;          p.reset();
;          p.drawBox(rnd(2,5),1, 0xC0C0C0, rnd(0.2,0.3));
;          p.life = rnd(5,10);
;          p.ds = -0.02;
;          register(p, BlendMode.NORMAL);
;          p.filters = [ new flash.filters.BlurFilter(0,2) ];
;      }
;
;  DEUX POPULATIONS PAR POINT D'ANCRAGE, ET LA SECONDE EST FACILE A MANQUER : le dernier
;  `var p` est ecrit avec l'indentation de la boucle interne mais il est HORS d'elle. Il y
;  a donc, par point de l'arc, deux a cinq GRAINS qui tombent et UNE TRAINEE horizontale
;  qui s'efface en 5 a 10 frames. La trainee ne tombe pas (aucune gravite) et retrecit
;  (ds = -0.02) : c'est le petit nuage de platre laisse au point d'impact.
;
;  L'ARC EST UN DEMI-TOUR, ET IL EST REGULIER : a = 3.14 * j/n + rnd(0,0.2). Les n points
;  balaient 0 a Pi dans l'ordre, avec un jitter de 0,2 rad - ce n'est pas un tirage
;  uniforme sur un cercle. Le rayon, lui, est tire (rnd(0,radius)), donc les points
;  remplissent un demi-disque aplati de moitie en Y. Et 3.14 n'est pas Pi : le source ecrit
;  la constante en dur, elle est recopiee telle quelle.
;
;  LE PREMIER `var a = rnd(0, 6.28)` EST UN TIRAGE MORT, ecrase par la premiere iteration.
;  Il est CONSERVE, comme les deux tirages morts de dotsExplosion : il consomme du hasard,
;  et le sauter decalerait toute la suite.
;
;  n = max(6, ceil(25*radius/120)) : six points au minimum, un de plus par tranche de
;  4,8 px de rayon au-dela de 28,8 px.
;
;  LE HOOK QUI COMPTE, ET LA SIXIEME RECETTE DE REBOND. BRIQUES-BLOQUANTES.md §3 le
;  classait "irreductible, meme a une recette - etat par particule" : c'est bien un etat,
;  mais UN SEUL ENTIER lu dans la seule branche de rebond ($PBOUNCE_DUSTCEIL, cf. le pave
;  "COLLISION SOL" de Particle.au3). Aucun Call() n'a ete ecrit ici non plus. Le grain
;  touche, part de biais et palit ; il retouche, et il se couche.
;
;  bounce VAUT 0.85 ET LE SOURCE NE LE POSE PAS : c'est la valeur du constructeur, que
;  reset() ne remet pas (PORTAGE-FX §4). Le `//p.bounce = 0;` est commente. Les grains
;  rebondissent donc vraiment, et c'est ce qui donne son sens au compteur.
;
;  ECART ASSUME - LES DEUX FILTRES. Le BlurFilter(0,2) est un flou VERTICAL PUR, la
;  troisieme anisotropie du fichier apres celles d'airWave et d'airWaveVertical
;  (BRIQUES-BLOQUANTES.md §11) : les grains sortent nets avec un halo rond. Et le
;  DropShadowFilter que l'onBounce substitue au rebond n'est pas porte du tout - le moteur
;  n'a pas de filtre par particule, et une ombre portee noire n'ecrit rien en composition
;  additive, exactement comme les GlowFilter noirs de word et attention.
;
;  Couleur : 0xC0C0C0 CABLE des deux cotes (la boite le porte, le flou n'a pas de teinte),
;  d'ou la variante $PAL_VAR_DUSTCEIL dont les quatre entrees sont identiques : la touche
;  num + ne repeint pas cette poussiere.
; -------------------------------------------------------------------------------------
Global Const $CFG_DUSTCEIL_HEIGHT       = 40    ; var h = 40
Global Const $CFG_DUSTCEIL_ARC_MIN      = 6     ; max(6, ...)
Global Const $CFG_DUSTCEIL_ARC_NUM      = 25    ; ceil(25*radius/120)
Global Const $CFG_DUSTCEIL_ARC_DEN      = 120
Global Const $CFG_DUSTCEIL_HALF_TURN    = 3.14  ; a = 3.14 * j/n : la constante EN DUR
Global Const $CFG_DUSTCEIL_ANGLE_RND    = 0.2   ; + rnd(0,0.2)
Global Const $CFG_DUSTCEIL_DEAD_ANGLE   = 6.28  ; le tirage mort de la premiere ligne
Global Const $CFG_DUSTCEIL_RADIUS_Y     = 0.5   ; sin(a) * rnd(0, radius*0.5)
Global Const $CFG_DUSTCEIL_GRAIN_MIN    = 2     ; irnd(2,5)
Global Const $CFG_DUSTCEIL_GRAIN_MAX    = 5
Global Const $CFG_DUSTCEIL_DA           = 0.1   ; alpha part de 0
Global Const $CFG_DUSTCEIL_BOX          = 1     ; drawBox(1,1, ...)
Global Const $CFG_DUSTCEIL_ALPHA_MIN    = 0.2   ; rnd(0.2,0.8)
Global Const $CFG_DUSTCEIL_ALPHA_MAX    = 0.8
Global Const $CFG_DUSTCEIL_GY_MIN       = 0.08  ; gy = rnd(0.08,0.20)
Global Const $CFG_DUSTCEIL_GY_MAX       = 0.20
Global Const $CFG_DUSTCEIL_FRICT_X      = 0.95
Global Const $CFG_DUSTCEIL_FRICT_Y      = 0.93
Global Const $CFG_DUSTCEIL_BOUNCE       = 0.85  ; le constructeur, que reset() ne remet pas
Global Const $CFG_DUSTCEIL_LIFE_MIN     = 40    ; life = rnd(40,55)
Global Const $CFG_DUSTCEIL_LIFE_MAX     = 55
Global Const $CFG_DUSTCEIL_KICK_MIN     = 0.3   ; onBounce n==1 : dx = rnd(0.3,0.5,true)
Global Const $CFG_DUSTCEIL_KICK_MAX     = 0.5
Global Const $CFG_DUSTCEIL_BOUNCE_FADE  = 0.6   ; onBounce n==1 : alpha *= 0.6
Global Const $CFG_DUSTCEIL_LIFE2_MIN    = 10    ; onBounce n>=2 : life = rnd(10,20)
Global Const $CFG_DUSTCEIL_LIFE2_MAX    = 20
Global Const $CFG_DUSTCEIL_STREAK_W_MIN = 2     ; drawBox(rnd(2,5), 1, ...)
Global Const $CFG_DUSTCEIL_STREAK_W_MAX = 5
Global Const $CFG_DUSTCEIL_STREAK_H     = 1
Global Const $CFG_DUSTCEIL_STREAK_A_MIN = 0.2   ; ..., rnd(0.2,0.3))
Global Const $CFG_DUSTCEIL_STREAK_A_MAX = 0.3
Global Const $CFG_DUSTCEIL_STREAK_LIFE_MIN = 5  ; life = rnd(5,10)
Global Const $CFG_DUSTCEIL_STREAK_LIFE_MAX = 10
Global Const $CFG_DUSTCEIL_STREAK_DS    = -0.02
Global Const $CFG_DUSTCEIL_COLOR        = 0xC0C0C0 ; drawBox(..., 0xC0C0C0, ...) : CABLE
Global Const $CFG_DUSTCEIL_DEMO_RADIUS  = 60    ; `radius` : valeur de demo, aucun defaut Haxe

; -------------------------------------------------------------------------------------
;  HELLO (Fx.hx:85) - le "Bonjour" qui tremble en se calmant
;
;      init();
;      var pt = Iso.isoToScreenStatic(Const.RWID*0.5, Const.RHEI*0.5);
;      var x = pt.x+20;
;      var y = pt.y-10;
;      var mc = new lib.Bonjour();
;      mc.gotoAndStop( switch( Const.LANG ) {
;          case "fr" : 1;
;          case "en" : 2;
;          case "es" : 3;
;          default : 2;
;      });
;      var p = new Particle(x,y);
;      p.addChild(mc);
;      p.reset();
;      p.life = 32;
;      p.onUpdate = function() {
;          var t = 0.5-p.time()*0.5;
;          p.setPos( x+t*rnd(0,1,true), y+t*rnd(0,3,true) );
;      }
;      register(p, BlendMode.NORMAL);
;
;  LE DERNIER onUpdate DE Fx.hx A NE PAS SE REDUIRE A UN CHAMP, avec celui de
;  floatingObject : il retire UN COUPLE DE TIRAGES PAR FRAME, ce qu'aucune loi derivee ne
;  sait produire. C'est donc la premiere - et pour l'instant la seule - RECETTE DE MISE A
;  JOUR du moteur ($PUPD_HELLO, cf. le pave "MISE A JOUR TYPEE" de Particle.au3), sur le
;  meme principe que les six recettes de rebond : un discriminant lu sous un drapeau
;  hoiste, jamais un Call().
;
;  LE TREMBLEMENT S'AMORTIT, ET IL S'AMORTIT PAR time() : t vaut 0.5 a la naissance et
;  tombe a 0 a la mort, donc l'amplitude passe de +-0.5 px en X / +-1.5 px en Y a zero. Et
;  time() N'EST PAS UNE FONCTION DE LA VIE SEULE (PORTAGE-FX §4) :
;      time() = 1 - (rlife + alpha) / (maxLife + 1)
;  d'ou, apres simplification, t = 0.5 * (life + alpha) / (maxLife + 1) - exactement le
;  numerateur que $PSCALE_TIME calcule deja pour divineDoor.
;
;  setPos REPART TOUJOURS DU POINT D'ANCRAGE, jamais de la position courante : `x` et `y`
;  sont les variables CAPTUREES par la cloture, pas p.x et p.y. Le tremblement ne derive
;  donc pas, et la recette n'ecrit rien dans la position stockee - elle ne decale que les
;  coordonnees d'EMISSION (cf. le pave de Particle.au3).
;
;  LE MOVIECLIP EST LE VRAI. `lib.Bonjour` est un symbole de la bibliotheque du SWF, une
;  frame par langue, mais ses trois images SONT dans les sources du jeu
;  (client/fla/sprites/bonjour-{FR,EN,ES}.png) : ce sont des bannieres de ~126x60, et elles
;  sont versionnees dans gfx/ a cote de tiles.png. Le `gotoAndStop(langue)` se reduit donc
;  a un choix de fichier, et hello ne reconstitue rien - a la difference des chaines de
;  grade et de bigText.
;
;  Elles ont demande un QUATRIEME GROUPE DE SPRITES, le premier qui ne vienne pas de la
;  planche (Sprite_LoadFiles dans Sprite.au3). Le rendu, lui, n'a pas bouge : le tableau
;  de frames portait deja la largeur et la hauteur par slot, seule la decoupe les
;  supposait carrees.
;
;  LE SEUL POINT INVERIFIABLE EST L'ANCRE. Tous les effets d'atlas appellent
;  setCenter(0.5, 0.5) juste apres getSprite ; hello, lui, fait `p.addChild(mc)` et rien
;  d'autre - c'est donc le point d'enregistrement du symbole qui s'applique, et il n'est
;  pas dans les sources. Le portage prend le coin HAUT-GAUCHE, qui est celui d'un symbole
;  construit sur une image posee a l'origine.
;
;  Couleur : aucune. Le sprite porte ses propres pixels, son coeur n'est jamais lu, et il
;  ne pose aucun filtre - donc pas de halo cuit non plus. L'index de palette est passe par
;  convention, comme pour notes.
; -------------------------------------------------------------------------------------
Global Const $CFG_HELLO_OFF_X       = 20    ; x = pt.x + 20
Global Const $CFG_HELLO_OFF_Y       = -10   ; y = pt.y - 10
Global Const $CFG_HELLO_LIFE        = 32    ; p.life = 32
Global Const $CFG_HELLO_JITTER_X    = 1     ; rnd(0,1,true), amorti par t
Global Const $CFG_HELLO_JITTER_Y    = 3     ; rnd(0,3,true), amorti par t
Global Const $CFG_HELLO_TIME_AMP    = 0.5   ; t = 0.5 - time()*0.5
; Les trois frames de lib.Bonjour. Les valeurs sont celles du gotoAndStop, donc a partir
; de 1 ; le groupe de sprites, lui, numerote ses frames a partir de 0.
Global Const $CFG_HELLO_LANG_FR     = 1
Global Const $CFG_HELLO_LANG_EN     = 2
Global Const $CFG_HELLO_LANG_ES     = 3
; `default : 2` du switch : toute langue inconnue tombe sur l'anglais.
Global Const $CFG_HELLO_LANG_DEFAULT = $CFG_HELLO_LANG_EN

; -------------------------------------------------------------------------------------
;  PAPER (Fx.hx:1414) - la feuille qui vole d'un point a un autre
;
;      var fpt = from.getHead();
;      var tpt = to.getHead;
;      for(i in 0...n) {
;          var w = 8;
;          var h = w*1.3;
;          var p = new Projectile(from.getHead().x, from.getHead().y, rnd(3,4));
;          p.setTarget(to.getHead().x, to.getHead().y);
;          var spr = new Sprite();
;          spr.graphics.beginFill(0xDFDAD0, 1);
;          spr.graphics.drawRect(-w*0.5, -h*0.5, w, h);
;          p.addChild(spr);
;          p.scaleY = rnd(0.4, 0.5);
;          p.filters = [
;              new flash.filters.DropShadowFilter(1,90, 0xffffff,1, 0,0,1),
;              new flash.filters.DropShadowFilter(9,90, 0x0,0.5, 4,4,1),
;          ];
;          var r = rnd(5,15);
;          p.onUpdate = function() {
;              spr.rotation+=r;
;          }
;          pregister(p, BlendMode.NORMAL);
;      }
;
;  LE PREMIER PROJECTILE PORTE, et le plus simple des sept : mode LINEAIRE (celui du
;  constructeur, le source n'appelle aucun set*), une cible figee, aucun delai, aucun
;  callback de fin. Il ne sert qu'a valider la brique.
;
;  SES DEUX PREMIERES LIGNES SONT MORTES. `fpt` n'est jamais lu, et `tpt = to.getHead`
;  (sans parentheses) est une REFERENCE DE METHODE, pas un point : le source recalcule
;  from.getHead() et to.getHead() dans la boucle. Aucun tirage n'est en jeu, ces deux
;  lignes n'ont donc rien a consommer - contrairement aux tirages morts de dotsExplosion
;  et de dustCeil, qui, eux, sont conserves.
;
;  L'onUpdate NE FAIT QUE TOURNER LE RECTANGLE, exactement comme celui de papers : `spr`
;  est un enfant immobile qui ne porte qu'un drawRect centre, donc le faire tourner de r
;  degres par frame revient au dr du projectile. Septieme hook de Fx.hx porte sans
;  callback, et la RECETTE DE MISE A JOUR de la brique projectile n'a pas eu a servir ici.
;
;  scaleY EST REPLIE DANS LA HAUTEUR DE LA BOITE, et c'est exact et non une approximation :
;  l'echelle est CONSTANTE sur la vie du projectile, et le moteur applique de toute facon
;  l'echelle aux demi-dimensions AVANT de tourner. Poser h*scaleY a l'emission donne donc
;  la meme geometrie qu'un champ d'echelle, pour zero champ de plus.
;
;  ECART ASSUME, LE MEME QUE PAPERS - L'ORDRE DE L'ECHELLE ET DE LA ROTATION EST INVERSE.
;  Cote Flash scaleY est sur le PROJECTILE et la rotation sur son ENFANT : la feuille
;  s'aplatit dans l'espace ECRAN en tournant, ce qui donne son battement. Le moteur tourne
;  un rectangle deja aplati, d'epaisseur apparente constante. Cf. le pave PAPERS.
;
;  ECART ASSUME - LES DEUX DROPSHADOWFILTER. Un liseré blanc colle (distance 0) et une
;  ombre portee noire a 4 px. Le moteur n'a pas de filtre par particule, et l'ombre NOIRE
;  n'ecrirait rien en composition additive de toute facon - comme les GlowFilter noirs de
;  word et d'attention. Le liseré blanc, lui, manque vraiment : la feuille est plus plate
;  que dans le SWF.
;
;  Couleur : 0xDFDAD0 CABLE, alpha 1, sans nuance par feuille - c'est exactement la
;  premiere entree de $PAL_VAR_PAPERS. La touche num + ne repeint donc pas ces feuilles.
; -------------------------------------------------------------------------------------
Global Const $CFG_PAPER_COUNT      = 1     ; ?n=1
Global Const $CFG_PAPER_W          = 8     ; var w = 8
Global Const $CFG_PAPER_H_RATIO    = 1.3   ; var h = w*1.3
Global Const $CFG_PAPER_SPEED_MIN  = 3     ; new Projectile(..., rnd(3,4))
Global Const $CFG_PAPER_SPEED_MAX  = 4
Global Const $CFG_PAPER_SCALE_Y_MIN = 0.4  ; p.scaleY = rnd(0.4,0.5)
Global Const $CFG_PAPER_SCALE_Y_MAX = 0.5
Global Const $CFG_PAPER_SPIN_MIN   = 5     ; var r = rnd(5,15), en DEGRES par frame
Global Const $CFG_PAPER_SPIN_MAX   = 15
Global Const $CFG_PAPER_ALPHA      = 1     ; beginFill(0xDFDAD0, 1)
; La feuille est la premiere nuance de PAPERS : 0xDFDAD0 non assombri.
Global Const $CFG_PAPER_SHADE      = 0

; -------------------------------------------------------------------------------------
;  PROJHOMING (Fx.hx:1642) - les projectiles guides qui poursuivent le curseur
;
;      for(i in 0...n) {
;          var p = new Projectile(from.sprite.x, from.sprite.y+from.headY, 3);
;          pregister(p);
;          p.drawBox(rnd(2,3),2, Color.lighten(col,0.5), rnd(0.4,1));
;          p.setHoming();
;          p.delay = rnd(0, n*0.8);
;          p.speed = rnd(2,3);
;          p.setTarget( to.sprite.x, to.sprite.y+to.headY);
;          p.filters = [ new flash.filters.GlowFilter(col, 1, 4,4,2) ];
;          p.onUpdate = function() {
;              var pt = man.buffer.globalToLocal(stage.mouseX, stage.mouseY);
;              p.setTarget(pt.x, pt.y);
;          }
;          p.onEnd = function() hit(p.x, p.y, col, 0.5);
;      }
;
;  LE SEUL EFFET GUIDE DU FICHIER, et le seul dont la cible soit RECALCULEE A CHAQUE
;  FRAME : le setTarget initial est ecrase des la premiere mise a jour par celui de
;  l'onUpdate. Il ne sert donc a rien d'autre qu'a figer totalDist - que cet effet ne lit
;  pas. C'est la premiere RECETTE DE MISE A JOUR de la brique projectile
;  ($PRJ_UPD_MOUSE) : le curseur est un etat GLOBAL, la recette n'a donc aucun champ par
;  projectile a porter.
;
;  L'INERTIE ANGULAIRE EST TIREE AU CONSTRUCTEUR, ce qui compte pour l'ordre des tirages :
;  `ang = random()*6.28` et `angRecalSpeed = 0.005 + random()*0.05` sont consommes AVANT
;  le drawBox. Chaque projectile part donc dans une direction quelconque et met un temps
;  different a se retourner vers sa cible - c'est ce qui fait la gerbe qui s'enroule, et
;  non un tir groupe.
;
;  angRecalSpeed CROIT SANS RETOUR (+= 0.003 + speed*0.005 par frame, plafonne a 1) : la
;  reaction du missile s'affermit jusqu'a devenir instantanee. Un projectile qui a rate sa
;  cible fait donc des boucles de plus en plus serrees autour d'elle jusqu'a la toucher.
;
;  LA VITESSE EST POSEE DEUX FOIS : 3 au constructeur, puis rnd(2,3) juste apres. La
;  premiere valeur ne sert jamais - mais elle n'est pas un tirage, il n'y a rien a
;  consommer.
;
;  L'onEnd APPELLE hit(), DEJA PORTE : la recette de fin $PRJ_END_HIT ne fait qu'appeler
;  Fx_Hit() avec la couleur d'origine du projectile et alpha 0.5. C'est le premier pont
;  entre les deux pools - un projectile qui meurt seme des particules.
;
;  Couleur : boite lighten(col,0.5), GlowFilter col NU, d'ou $PAL_VAR_PROJ. La touche
;  num + repeint donc ces projectiles, comme la plupart des effets a parametre col.
; -------------------------------------------------------------------------------------
Global Const $CFG_PROJ_LIGHTEN         = 0.5  ; Color.lighten(col, 0.5) sur la boite
Global Const $CFG_PROJHOMING_COUNT     = 30   ; ?n=30
Global Const $CFG_PROJHOMING_W_MIN     = 2    ; drawBox(rnd(2,3), 2, ...)
Global Const $CFG_PROJHOMING_W_MAX     = 3
Global Const $CFG_PROJHOMING_H         = 2
Global Const $CFG_PROJHOMING_ALPHA_MIN = 0.4  ; ..., rnd(0.4,1))
Global Const $CFG_PROJHOMING_ALPHA_MAX = 1
Global Const $CFG_PROJHOMING_DELAY_RATIO = 0.8 ; delay = rnd(0, n*0.8)
; new Projectile(..., 3) : la vitesse du constructeur, ecrasee par rnd(2,3) quatre lignes
; plus bas. Elle n'est jamais lue - elle est ici pour que le portage soit litteral.
Global Const $CFG_PROJHOMING_SPEED_CTOR = 3
Global Const $CFG_PROJHOMING_SPEED_MIN = 2    ; speed = rnd(2,3)
Global Const $CFG_PROJHOMING_SPEED_MAX = 3
Global Const $CFG_PROJHOMING_HIT_ALPHA = 0.5  ; onEnd : hit(p.x, p.y, col, 0.5)

; -------------------------------------------------------------------------------------
;  PROJLINES (Fx.hx:1661) - la gerbe de traits qui file vers une cible
;
;      for(i in 0...n) {
;          var pt = from.getHead();
;          var p = new Projectile(pt.x+rnd(0,4,true), pt.y+rnd(0,4,true), 3);
;          pregister(p);
;          p.drawBox(rnd(5,9), rnd(0.3,1), Color.lighten(col,0.5), rnd(0.5,1));
;          var pt = to.getHead();
;          p.setTarget( pt.x+rnd(0,4,true), pt.y+rnd(0,4,true));
;          p.setLinear();
;          p.rotation = deg( Math.atan2(p.ty-p.y, p.tx-p.x) );
;          p.delay = rnd(0,n*0.5);
;          p.speed = rnd(5,8)*spd;
;          p.filters = [ new flash.filters.GlowFilter(col, 1, 4,4,2) ];
;          p.onEnd = function() hit(p.x, p.y, col, 0.5);
;      }
;
;  LE PLUS SIMPLE DES CINQ PROJECTILES, et celui que BRIQUES-BLOQUANTES.md §6 designait
;  comme le premier a porter : mode LINEAIRE, cible figee, aucune recette de mise a jour,
;  et sa recette de fin est $PRJ_END_HIT, deja ecrite pour projHoming.
;
;  SON ORIENTATION EST FIGEE A L'EMISSION, et c'est la difference visible avec projHoming :
;  _linear() ne touche pas rotation, l'emetteur la pose une fois par atan2 et le trait garde
;  cet angle jusqu'a l'arrivee. C'est ce qui fait des traits et non des batonnets qui
;  tournent - et c'est exactement pour ce cas que la boite n'est PAS englobante (§4 de
;  PORTAGE-FX : drawBox(7, 0.6) tourne doit rester un trait).
;
;  L'ANGLE EST PRIS DEPUIS LA POSITION DE DEPART VERS LA CIBLE - `p.y` et `p.x` sont les
;  proprietes d'AFFICHAGE, que le constructeur vient de poser a (x, y). Le tirage de
;  dispersion de la cible est donc DEJA consomme quand l'angle se calcule, ce qui compte :
;  chaque trait vise son propre point de +-4 px, pas le centre de la tete.
;
;  UNE HAUTEUR DE BOITE FRACTIONNAIRE, rnd(0.3,1), et elle est portee telle quelle : le
;  moteur trace un quadrilatere en FLOTTANT, une boite de 0.3 px de haut est donc un trait
;  fin antialiase et non un trait de 1 px. Le Std.int du drawRect du source, lui, ne porte
;  que sur le RECENTRAGE (-Std.int(h*0.5)), pas sur la hauteur - un h de 0.3 y donne un
;  rectangle de 0.3 px pose sur l'origine, non centre. Cet ecart d'un demi-pixel n'est pas
;  reproduit : le moteur centre toutes ses boites.
;
;  Couleur : boite lighten(col,0.5), GlowFilter col NU - la variante $PAL_VAR_PROJ, partagee
;  avec projHoming et projDots.
; -------------------------------------------------------------------------------------
Global Const $CFG_PROJLINES_COUNT     = 30    ; ?n=30
Global Const $CFG_PROJLINES_SPREAD    = 4     ; rnd(0,4,true) sur le depart ET sur la cible
Global Const $CFG_PROJLINES_W_MIN     = 5     ; drawBox(rnd(5,9), ...)
Global Const $CFG_PROJLINES_W_MAX     = 9
Global Const $CFG_PROJLINES_H_MIN     = 0.3   ; ..., rnd(0.3,1), ...
Global Const $CFG_PROJLINES_H_MAX     = 1
Global Const $CFG_PROJLINES_ALPHA_MIN = 0.5   ; ..., rnd(0.5,1))
Global Const $CFG_PROJLINES_ALPHA_MAX = 1
Global Const $CFG_PROJLINES_DELAY_RATIO = 0.5 ; delay = rnd(0, n*0.5)
Global Const $CFG_PROJLINES_SPEED_MIN = 5     ; speed = rnd(5,8)*spd
Global Const $CFG_PROJLINES_SPEED_MAX = 8
Global Const $CFG_PROJLINES_SPEED_SCALE = 1   ; ?spd=1.0
; new Projectile(..., 3) : ecrasee par le rnd(5,8) six lignes plus bas, comme chez
; projHoming. Elle n'est jamais lue et n'est pas un tirage.
Global Const $CFG_PROJLINES_SPEED_CTOR = 3

; -------------------------------------------------------------------------------------
;  PROJDOTS (Fx.hx:1679) - la meme gerbe, en points de 1x1
;
;      for(i in 0...n) {
;          var pt = from.getHead();
;          var p = new Projectile(pt.x+rnd(0,4,true), pt.y+rnd(0,4,true), 3);
;          pregister(p);
;          p.drawBox(1,1, Color.lighten(col,0.5), rnd(0.6, 1));
;          var pt = to.getHead();
;          p.setTarget( pt.x+rnd(0,4,true), pt.y+rnd(0,4,true));
;          if( ease ) p.setEaseOut(); else p.setLinear();
;          p.pixel = true;
;          p.delay = rnd(0,n*0.5);
;          p.speed = rnd(4.5,7)*spd;
;          p.filters = [ new flash.filters.GlowFilter(col, 1, 4,4,8) ];
;          if( !Const.LOWQ ) p.onEnd = function() hit(p.x, p.y, col, 0.5);
;      }
;
;  LE JUMEAU EN POINTS DE projLines : meme dispersion de +-4 px aux deux bouts, meme delai,
;  vitesse a peine plus lente. Trois differences, et chacune amene une brique :
;
;   - AUCUNE ROTATION N'EST POSEE. Un carre de 1x1 est invariant par rotation, le source ne
;     s'embarrasse donc pas de l'atan2 de projLines ;
;   - c'est LE SEUL CLIENT DE setEaseOut() du fichier. Le parametre `ease` decide entre les
;     deux moveFunc a l'emission ; la demo l'expose en deux entrees plutot qu'en drapeau
;     cache, comme les quatre diagonales d'airWave ;
;   - c'est LE SEUL p.pixel = true de tout Fx.hx cote projectile. Il accroche la position
;     AFFICHEE au pixel et laisse la trajectoire fractionnaire (cf. Projectile.au3) : le
;     point ne bave pas entre deux pixels, ce qui est exactement l'interet d'un 1x1.
;
;  SON GLOW EST QUATRE FOIS PLUS FORT que celui de projLines (strength 8 contre 2) pour un
;  coeur neuf fois plus petit : dans le SWF, projDots est une trainee de halos et projLines
;  une gerbe de traits nets. Le moteur n'a qu'une intensite de glow, GLOBALE - l'ecart entre
;  les deux effets ne peut donc pas etre rendu. Meme nature d'ecart que les BlurFilter
;  anisotropes (BRIQUES-BLOQUANTES.md §11).
;
;  LE GARDE `if( !Const.LOWQ )` EST TOUJOURS VRAI ICI : le portage ne connait pas de mode
;  basse qualite (cf. le pave de Const.hx, PORTAGE-FX §10.4). La recette de fin est donc
;  toujours posee.
;
;  Couleur : la meme que projLines et projHoming - $PAL_VAR_PROJ.
; -------------------------------------------------------------------------------------
Global Const $CFG_PROJDOTS_COUNT     = 30     ; ?n=30
Global Const $CFG_PROJDOTS_SPREAD    = 4      ; rnd(0,4,true), aux deux bouts
Global Const $CFG_PROJDOTS_SIZE      = 1      ; drawBox(1,1, ...)
Global Const $CFG_PROJDOTS_ALPHA_MIN = 0.6    ; ..., rnd(0.6,1))
Global Const $CFG_PROJDOTS_ALPHA_MAX = 1
Global Const $CFG_PROJDOTS_DELAY_RATIO = 0.5  ; delay = rnd(0, n*0.5)
Global Const $CFG_PROJDOTS_SPEED_MIN = 4.5    ; speed = rnd(4.5,7)*spd
Global Const $CFG_PROJDOTS_SPEED_MAX = 7
Global Const $CFG_PROJDOTS_SPEED_SCALE = 1    ; ?spd=1.0
Global Const $CFG_PROJDOTS_SPEED_CTOR = 3     ; ecrasee, comme chez projLines

; -------------------------------------------------------------------------------------
;  PROJLAUNCH (Fx.hx:1700) - l'objet lance EN CLOCHE vers une cible
;
;      var fpt = from.getHead();
;      var p = new Projectile(fpt.x+dx, fpt.y+dy);
;      p.drawBox(w,h, col, 1);
;      var tpt = to.getHead();
;      p.setTarget(tpt.x, tpt.y+6);
;      p.speed = p.tdist()>40 ? 2 : 1;
;      p.setLinear();
;      var h = curv * rnd(30,40);
;      p.onUpdate = function() {
;          var d = Math.sin( p.progress()*3.14 ) * h;
;          p.y -= d;
;          p.filters = [
;              new flash.filters.GlowFilter(0x0,0.8, 2,2, 3),
;              new flash.filters.DropShadowFilter(d+16,90, 0x0,0.3, 4,4,1)
;          ];
;      }
;      p.dr = rnd(8,15,true);
;      p.onEnd = function() man.cm.signal("projEnd");
;      pregister(p, BlendMode.NORMAL);
;      return p;
;
;  LE PREMIER EFFET QUI LISE progress(), et c'est lui qui a fait naitre totalDist dans la
;  brique projectile - le champ que BRIQUES-BLOQUANTES.md §6 disait "il arrivera avec le
;  premier effet qui le lise". La cloche est un pur decalage d'AFFICHAGE : le source ecrit
;  p.y, l'ordonnee du Sprite, que la boucle reecrit depuis ry a la frame suivante. La
;  trajectoire au sol reste donc rigoureusement lineaire, et l'objet culmine a mi-course.
;
;  UN SEUL PROJECTILE, PAS UNE GERBE : c'est un lancer, pas un tir. Et il RETOURNE le
;  projectile - le seul de la famille avec projObject a le faire, parce que l'appelant du
;  jeu en garde la main pour lui poser un projHit quand il touche (cf. le pave PROJHIT).
;
;  SA VITESSE EST BINAIRE : 2 au-dela de 40 px de cible, 1 en deca. Ce n'est donc pas la
;  duree du vol qui est constante mais presque la vitesse - un lancer lointain ne met que
;  deux fois moins de temps qu'il ne le devrait. tdist() est lu AVANT tout deplacement,
;  l'emetteur le prend donc de Projectile_TDist() juste apres le setTarget.
;
;  ECART ASSUME - LES DEUX FILTRES RECALCULES PAR FRAME. Le GlowFilter est NOIR (il n'ecrit
;  rien en composition additive, comme ceux de word et d'attention) mais le
;  DropShadowFilter, lui, porte toute la lisibilite du lancer : son decalage vaut d+16, donc
;  l'ombre au sol S'ELOIGNE de l'objet a mesure qu'il monte, et c'est ce qui donne
;  l'altitude a l'oeil. Le moteur n'a pas de filtre par particule et encore moins de filtre
;  recalcule par frame : l'objet monte et redescend sans ombre. C'est le seul ecart de cet
;  effet, et il est visible.
;
;  L'onEnd EST UN SIGNAL, PAS UN EFFET : `man.cm.signal("projEnd")` previent la machine a
;  etats du jeu que le lancer est arrive. Il n'a aucun destinataire ici, la recette reste
;  donc $PRJ_END_NONE - et c'est le douzieme hook de Fx.hx a tomber sans un Call().
;
;  Couleur : la boite porte col NU et le seul filtre teinte est NOIR. D'ou la variante
;  $PAL_VAR_PROJ_OBJ (coeur col, halo noir), partagee avec projObject : c'est le seul moyen
;  de ne PAS donner un halo a un effet, le glow etant global.
; -------------------------------------------------------------------------------------
Global Const $CFG_PROJLAUNCH_OFF_X    = 0     ; ?dx=0
Global Const $CFG_PROJLAUNCH_OFF_Y    = 6     ; ?dy=6
Global Const $CFG_PROJLAUNCH_TARGET_DY = 6    ; setTarget(tpt.x, tpt.y+6)
Global Const $CFG_PROJLAUNCH_FAR_DIST = 40    ; speed = tdist()>40 ? 2 : 1
Global Const $CFG_PROJLAUNCH_SPEED_FAR = 2
Global Const $CFG_PROJLAUNCH_SPEED_NEAR = 1
Global Const $CFG_PROJLAUNCH_ARC_MIN  = 30    ; var h = curv * rnd(30,40)
Global Const $CFG_PROJLAUNCH_ARC_MAX  = 40
Global Const $CFG_PROJLAUNCH_SPIN_MIN = 8     ; p.dr = rnd(8,15,true), en DEGRES par frame
Global Const $CFG_PROJLAUNCH_SPIN_MAX = 15
Global Const $CFG_PROJLAUNCH_ALPHA    = 1     ; drawBox(w,h, col, 1)
; Le GlowFilter(0x0, ...) des deux lancers : un halo NOIR, qui n'ecrit rien en composition
; additive. Meme valeur et meme role que $CFG_ATTENTION_GLOW_COLOR, mais recopiee ici -
; deux effets qui tombent d'accord ne sont pas un effet qui depend de l'autre.
Global Const $CFG_PROJ_OBJ_GLOW_COLOR = 0x000000
; Le lancer de la demo. w, h et curv n'ont AUCUN defaut dans le source - ses appelants sont
; hors des sources fournies, comme le rayon de dustCeil. Ce sont donc des valeurs de demo,
; choisies pour que la cloche se voie : une caisse de 10x8 et une courbure de 1.
Global Const $CFG_PROJLAUNCH_DEMO_W   = 10
Global Const $CFG_PROJLAUNCH_DEMO_H   = 8
Global Const $CFG_PROJLAUNCH_DEMO_CURV = 1

; -------------------------------------------------------------------------------------
;  PROJOBJECT (Fx.hx:1725) - la meme cloche, vitesse et boite parametrees
;
;      var p = new Projectile(from.sprite.x, from.sprite.y+from.headY+6);
;      p.drawBox(w,h, col);
;      p.setTarget(to.sprite.x, to.sprite.y+to.headY);
;      p.speed = spd;
;      p.setLinear();
;      p.filters = [
;          new flash.filters.GlowFilter(0x0,1, 2,2, 3),
;          new flash.filters.DropShadowFilter(h*0.5,-90, 0x0,0.5, 0,0,1, 1,true)
;      ];
;      p.onUpdate = function() {
;          var d = Math.sin( p.progress()*3.14 ) * 25 * curve;
;          p.y -= d;
;      }
;      p.dr = (8+Std.random(5)) * (Std.random(2)*2-1);
;      p.onEnd = function() { man.cm.signal("projEnd"); }
;      pregister(p, BlendMode.NORMAL);
;      return p;
;
;  LE JUMEAU DE projLaunch, et l'issue #63 disait de les porter ensemble : ils partagent la
;  cloche, le sens de rotation tire au hasard, le signal de fin et la variante de palette.
;  Quatre differences, toutes des simplifications :
;
;   - LA VITESSE EST UN PARAMETRE au lieu du test binaire sur tdist() ;
;   - LA HAUTEUR DE CLOCHE AUSSI : 25*curve, sans le rnd(30,40) de projLaunch. Deux lancers
;     identiques y decrivent exactement la meme parabole ;
;   - SES FILTRES NE SONT PAS RECALCULES par frame - l'ombre est posee une fois, a une
;     distance FIXE de h*0.5 et vers le HAUT (angle -90, `hideObject` a true). Ce n'est donc
;     pas l'ombre au sol de projLaunch mais un liseré, et sa disparition coute beaucoup
;     moins : meme ecart assume, effet bien moindre ;
;   - LE TIRAGE DE ROTATION EST ENTIER : (8+random(5)) * (random(2)*2-1), soit 8 a 12 degres
;     par frame dans un sens ou dans l'autre, la ou projLaunch tire un flottant de 8 a 15.
;
;  Couleur : comme projLaunch - boite col nu, GlowFilter noir, $PAL_VAR_PROJ_OBJ.
; -------------------------------------------------------------------------------------
Global Const $CFG_PROJOBJECT_START_DY = 6     ; from.sprite.y + from.headY + 6
Global Const $CFG_PROJOBJECT_ARC_BASE = 25    ; d = sin(progress*3.14) * 25 * curve
Global Const $CFG_PROJOBJECT_SPIN_BASE = 8    ; dr = (8 + Std.random(5)) * signe
Global Const $CFG_PROJOBJECT_SPIN_RND  = 5    ; Std.random(5) : 0..4 ENTIER
Global Const $CFG_PROJOBJECT_ALPHA     = 1    ; drawBox(w,h,col) : l'alpha par defaut
; Le lancer de la demo : spd, curve, w et h n'ont pas plus de defaut que chez projLaunch.
Global Const $CFG_PROJOBJECT_DEMO_SPEED = 3
Global Const $CFG_PROJOBJECT_DEMO_CURVE = 1
Global Const $CFG_PROJOBJECT_DEMO_W     = 12
Global Const $CFG_PROJOBJECT_DEMO_H     = 12

; Le 3.14 de `Math.sin( p.progress()*3.14 )`, partage par les deux cloches. Ce n'est ni PI
; ni le 3.1416 de Lib.rad() : c'est un troisieme litteral, et il est conserve tel quel comme
; les deux autres. Il ecourte la cloche de 0.05 % - le sinus n'est pas tout a fait retombe a
; zero quand le projectile touche.
Global Const $CFG_PROJ_ARC_PI = 3.14

; -------------------------------------------------------------------------------------
;  PROJHIT (Fx.hx:1856) - le projectile mourant devient un debris qui retombe
;
;      public function projHit(pr:Projectile) {
;          init();
;          hit(pr.x, pr.y);
;          var p = new Particle(pr.x, pr.y);
;          p.reset();
;          p.graphics.copyFrom(pr.graphics);
;          p.dr = -rnd(20,25);
;          p.dx = -rnd(1.5, 2);
;          p.dy = -rnd(5,6);
;          p.gy = 0.6;
;          p.life = 8;
;          p.filters = pr.filters;
;          register(p, BlendMode.NORMAL);
;          return p;
;      }
;
;  LE SEUL EFFET DE Fx.hx QUI PRENNE UN PROJECTILE EN PARAMETRE, et le seul qui recopie la
;  forme d'un objet d'affichage dans un autre (`graphics.copyFrom`). Il n'est declenche par
;  aucun autre effet : c'est le JEU qui le declenche, sur le projectile que projLaunch ou
;  projObject lui ont retourne, a l'instant ou il juge que la cible est touchee.
;
;  copyFrom SE REDUIT A QUATRE CHAMPS. La "graphics" d'un projectile porte exactement ce
;  qu'y a mis drawBox : une boite, ses deux dimensions, sa couleur et son alpha de
;  remplissage. Le debris reprend donc la boite et le slot de palette du projectile, et rien
;  d'autre - pas sa rotation, qui est une propriete du Sprite et non de sa graphics : le
;  debris part droit, meme si le projectile tournait.
;
;  ET p.filters = pr.filters SE REDUIT AU MEME SLOT. Le halo d'une particule vient de son
;  entree de palette ; reprendre le slot du projectile, c'est reprendre ses deux couleurs -
;  donc ses filtres, dans le modele du moteur. C'est le SEPTIEME mecanisme par lequel un
;  hook de Fx.hx tombe sans Call() : ici, il ne restait rien a porter.
;
;  IL EST CABLE COMME UNE RECETTE DE FIN ($PRJ_END_PROJHIT) et non comme un appel de
;  l'emetteur, pour une raison de duree de vie : le projectile doit encore exister quand on
;  lit sa boite, et le seul instant ou le moteur le garantit est celui de sa destruction,
;  dans la boucle. La demo cable donc la recette sur le projectile que Fx_ProjObject lui
;  rend, exactement comme le ferait l'appelant du jeu.
;
;  Couleur : celle du projectile, reprise telle quelle. L'impact hit(), lui, est appele SANS
;  couleur - il prend donc la couleur courante du moteur et resout sa propre variante
;  $PAL_VAR_HIT, comme quand la demo le joue seul.
; -------------------------------------------------------------------------------------
Global Const $CFG_PROJHIT_SPIN_MIN = 20   ; p.dr = -rnd(20,25), en DEGRES par frame
Global Const $CFG_PROJHIT_SPIN_MAX = 25
Global Const $CFG_PROJHIT_DX_MIN   = 1.5  ; p.dx = -rnd(1.5,2) : le debris part a GAUCHE
Global Const $CFG_PROJHIT_DX_MAX   = 2
Global Const $CFG_PROJHIT_DY_MIN   = 5    ; p.dy = -rnd(5,6) : et vers le HAUT
Global Const $CFG_PROJHIT_DY_MAX   = 6
Global Const $CFG_PROJHIT_GY       = 0.6  ; une gravite forte : la chute est breve
Global Const $CFG_PROJHIT_LIFE     = 8    ; p.life = 8 - un quart de seconde

; -------------------------------------------------------------------------------------
;  PLASMALIGHTNING (Fx.hx:1801) - les halos diffus de l'orage de plasma
;
;      var x = rnd(0,man.buffer.width);
;      var y = rnd(0,man.buffer.height);
;      for(i in 0...irnd(2,4)) {
;          var p = new Particle(x+rnd(0,15,true), y+rnd(0,15,true));
;          p.reset();
;          var w = rnd(80,200);
;          var m = new flash.geom.Matrix();
;          m.createGradientBox(w,w, 0, -w*0.5,-w*0.5);
;          p.graphics.beginGradientFill(RADIAL, [0xffffff,0xffffff], [rnd(0.3,0.6),0], [0,255], m);
;          p.graphics.drawCircle(0,0,w*0.5);
;          p.alpha = 0;
;          p.delay = rnd(0,20);
;          p.da = rnd(0.1,0.3);
;          p.gy = 0.01;
;          p.life = rnd(16,40);
;          register(p, BlendMode.OVERLAY);
;      }
;
;  LA FORME DISQUE DE LA BRIQUE "gradient" (BRIQUES-BLOQUANTES.md §10), et le PROFIL INVERSE
;  de celui de nova : opaque au centre, nul au bord. C'est ce que §10 annoncait - "un profil
;  decroissant vers l'exterieur ne se rend pas par des anneaux au stylo, qui laisseraient le
;  centre vide". La reponse est un DISQUE PLEIN au centre plus la meme rampe d'anneaux
;  par-dessus, alpha decroissant : ni brosse pre-rendue, ni bitmap, ni redimensionnement -
;  et une valeur de plus du discriminant de cercle, pas une sixieme forme.
;
;  DEUX ARRETS SEULEMENT, aux positions 0 et 255 : le profil est LINEAIRE en rayon, ce qui
;  est plus simple que les trois arrets de nova. L'alpha du centre est tire par particule
;  entre 0.3 et 0.6 - c'est un alpha de REMPLISSAGE, il vit dans $g_aPAlphaMax comme le 0.8
;  de nova, et la rampe va donc de lui a zero sans facteur cache.
;
;  DES HALOS ENORMES ET TRES PALES : 80 a 200 px de large pour un alpha de 0.3 a 0.6 qui
;  monte de 0.1 a 0.3 par frame - ils apparaissent en deux a six frames, tiennent une demie
;  a une seconde et demie, et derivent a peine (gy = 0.01). C'est une lueur de fond, pas un
;  eclair : l'eclair proprement dit est lightning, deja porte.
;
;  ECART ASSUME - BlendMode.OVERLAY. C'est le seul effet du fichier a le demander, et le
;  moteur n'a qu'une composition, GLOBALE et additive. Un OVERLAY assombrit les fonds clairs
;  autant qu'il eclaircit les fonds sombres ; l'additif ne fait qu'eclaircir. Sur le fond
;  noir de la demo les deux coincident, sur une salle de classe non. Meme nature d'ecart que
;  le BlendMode.NORMAL des dizaines d'effets deja portes.
;
;  bg() : le source pousse ces halos dans la couche DE FOND (Const.DP_BG). Le moteur n'a
;  qu'une couche de particules - meme ecart, deja assume, que leaves et backSnow.
;
;  Couleur : 0xFFFFFF des deux cotes du degrade, et AUCUN filtre. C'est exactement
;  $PAL_VAR_SNOW, que l'effet reutilise - la touche num + ne repeint donc pas ces halos.
; -------------------------------------------------------------------------------------
Global Const $CFG_PLASMA_COUNT_MIN = 2     ; irnd(2,4) halos par appel
Global Const $CFG_PLASMA_COUNT_MAX = 4
Global Const $CFG_PLASMA_SPREAD    = 15    ; rnd(0,15,true) autour du point tire
Global Const $CFG_PLASMA_W_MIN     = 80    ; var w = rnd(80,200) - le DIAMETRE
Global Const $CFG_PLASMA_W_MAX     = 200
Global Const $CFG_PLASMA_ALPHA_MIN = 0.3   ; l'arret CENTRAL du degrade
Global Const $CFG_PLASMA_ALPHA_MAX = 0.6
Global Const $CFG_PLASMA_DELAY_MAX = 20    ; delay = rnd(0,20)
Global Const $CFG_PLASMA_DA_MIN    = 0.1   ; da = rnd(0.1,0.3)
Global Const $CFG_PLASMA_DA_MAX    = 0.3
Global Const $CFG_PLASMA_GY        = 0.01
Global Const $CFG_PLASMA_LIFE_MIN  = 16    ; life = rnd(16,40)
Global Const $CFG_PLASMA_LIFE_MAX  = 40

; -------------------------------------------------------------------------------------
;  FLOATINGOBJECT (Fx.hx:1823) - l'objet perdu qui traverse l'ecran en oscillant
;
;      var mc : flash.display.MovieClip = null;
;      if( rnd(0,100)<0.5 )
;          mc = new lib.Perdu();
;      else {
;          mc = new lib.ObjetsPerdus();
;          mc.gotoAndStop( Std.random(mc.totalFrames)+1 );
;      }
;      var a = -rnd(1.2, 3.6);
;      var p = new Particle(50 + Math.cos(a)*100, 50+Math.sin(a)*100);
;      p.ignoreLimit = true;
;      p.reset();
;      p.addChild(mc);
;      p.dx = 0.3;
;      p.dr = rnd(0.2, 1);
;      p.rotation = rnd(0,360);
;      p.dy = p.dx*0.5;
;      p.life = 999999;
;      p.onUpdate = function() { if( p.x>man.buffer.width ) p.life = 0; }
;      p.filters = [ new flash.filters.BlurFilter(2,2) ];
;      p.onUpdate = function() { mc.y = Math.sin(man.time*0.04) * 10; }
;      register(p, BlendMode.NORMAL);
;
;  LE DERNIER ASSET INTROUVABLE DU PROJET NE L'ETAIT PAS. BRIQUES-BLOQUANTES.md §9 le
;  cherchait dans `client/swf/_library.swf`, qui ne contient que trois planches ; `lib.Perdu`
;  ET `lib.ObjetsPerdus` sont dans `client/swf/_gfx.swf`, ou ce dernier est un clip de 17
;  images. Ses 17 images ne montrent QUE SEPT objets - la timeline en garde chacun quelques
;  images - et les sept sont extraites dans gfx/ : reveil, casquette, chaise, tondeuse,
;  poule, dentier, vache. `lib.Perdu` vient, lui, de client/fla/sprites/perdu.png.
;
;  DEUX ECARTS SUR CES IMAGES, tous deux du meme genre que ceux de hello :
;
;   - LE TIRAGE PORTE SUR SEPT FRAMES ET NON DIX-SEPT. Std.random(totalFrames) n'est donc
;     pas equiprobable dans le source (un objet garde quatre images, un autre une seule) et
;     il l'est ici. Reconstituer la table de repetition de la timeline demanderait de
;     rejouer les PlaceObject du clip, pour une difference de frequence d'apparition ;
;   - LES SOUS-ANIMATIONS SONT FIGEES. Deux des sept objets sont eux-memes des clips animes ;
;     le portage prend leur premiere image. gotoAndStop sur le parent ne les arrete pas cote
;     Flash, ils continuent de tourner.
;
;  LE BUG DES DEUX onUpdate EST REPRODUIT, ET C'EST UN CHOIX. Le second ECRASE le premier :
;  le test de sortie d'ecran n'est jamais execute, et `life = 999999` reste le seul terme -
;  soit plus de neuf heures a 30 images/s. L'objet ne meurt donc jamais, ni dans le SWF ni
;  ici, et `ignoreLimit` l'exempte en plus du fondu force que Fx.update applique aux plus
;  vieilles particules au-dela de 130. Le corriger changerait le comportement du SWF sur le
;  seul point que le source rend observable ; il est conserve, et la consequence est
;  nommee : chaque appel laisse une particule vivante hors champ pour la seance entiere.
;  Le moteur n'a pas de plafond a 130 particules (cf. PORTAGE-FX §4), `ignoreLimit` n'a donc
;  rien a porter.
;
;  L'OSCILLATION EST UNE RECETTE DE MISE A JOUR, la seconde apres le tremblement de hello -
;  et BRIQUES-BLOQUANTES.md §3 avait raison de dire que #67 la reutiliserait "telle quelle" a
;  un detail pres : elle ne tire pas de hasard, elle lit une HORLOGE GLOBALE (`man.time`, le
;  compteur de frames du Manager). Comme le tremblement, elle decale mc.y - donc la position
;  d'AFFICHAGE - et jamais la position stockee, qui continue sa diagonale.
;
;  LA DIAGONALE, JUSTEMENT : dx = 0.3 et dy = dx*0.5, sans gravite ni friction (reset()).
;  L'objet descend vers la droite a la moitie de sa vitesse horizontale - la pente
;  isometrique du jeu. Il part d'un point tire sur un ARC de cercle de rayon 100 centre sur
;  (50,50), avec un angle entre -1.2 et -3.6 radians : donc en haut a gauche, au-dessus et a
;  gauche du coin, et il entre dans le champ par la diagonale.
;
;  ECART ASSUME - le BlurFilter(2,2). Le sprite est blitte net ; c'est le meme ecart, deja
;  documente, qu'airWave et dustCeil (BRIQUES-BLOQUANTES.md §11). Le halo global n'est pas
;  cuit pour ces frames : un flou n'est pas un halo, et lui en donner un serait pire que de
;  n'en donner aucun.
;
;  DEUX POINTS MINEURS, tous deux inverifiables comme l'ancre de hello :
;
;   - L'ANCRE EST LE CENTRE et non le coin haut-gauche. Elle n'est pas choisie : une frame a
;     variantes d'orientation est cuite centree, sans quoi elle tournerait autour de son
;     coin. hello, qui ne tourne pas, garde le coin ;
;   - L'OSCILLATION EST EN COORDONNEES ECRAN. Cote Flash, mc.y est l'ordonnee de l'ENFANT,
;     donc dans le repere TOURNE de la particule : l'objet oscille le long de son propre axe
;     vertical, qui tourne avec lui. Ici le decalage est vertical a l'ecran. Sur un dr de
;     0.2 a 1 degre par frame, la difference met plusieurs secondes a se voir.
;
;  Couleur : aucune. Le sprite porte ses propres pixels, comme hello et notes - l'index de
;  palette est passe par convention ($PAL_VAR_STANDARD) et n'est jamais lu.
; -------------------------------------------------------------------------------------
Global Const $CFG_FLOATOBJ_PERDU_CHANCE = 0.5  ; if( rnd(0,100) < 0.5 ) : 1 fois sur 200
Global Const $CFG_FLOATOBJ_CHANCE_RANGE = 100  ; rnd(0,100)
Global Const $CFG_FLOATOBJ_ANG_MIN = 1.2       ; var a = -rnd(1.2, 3.6), en RADIANS
Global Const $CFG_FLOATOBJ_ANG_MAX = 3.6
Global Const $CFG_FLOATOBJ_ORIGIN_X = 50       ; 50 + cos(a)*100
Global Const $CFG_FLOATOBJ_ORIGIN_Y = 50
Global Const $CFG_FLOATOBJ_RADIUS   = 100
Global Const $CFG_FLOATOBJ_DX       = 0.3      ; p.dx = 0.3
Global Const $CFG_FLOATOBJ_DY_RATIO = 0.5      ; p.dy = p.dx*0.5
Global Const $CFG_FLOATOBJ_SPIN_MIN = 0.2      ; p.dr = rnd(0.2,1), en DEGRES par frame
Global Const $CFG_FLOATOBJ_SPIN_MAX = 1
Global Const $CFG_FLOATOBJ_ROT_MAX  = 360      ; p.rotation = rnd(0,360), en DEGRES
Global Const $CFG_FLOATOBJ_LIFE     = 999999   ; p.life = 999999 - le bug, conserve
Global Const $CFG_FLOATOBJ_WAVE_FREQ = 0.04    ; mc.y = sin(man.time*0.04) * 10
Global Const $CFG_FLOATOBJ_WAVE_AMP  = 10

; -------------------------------------------------------------------------------------
;  PLANCHE DE SPRITES (brique "sprites", cf. Sprite.au3 pour la decoupe et l'ancre)
;
;  Le fichier est celui du jeu, VERSIONNE ici comme les deux polices du SWF : c'est la
;  seconde dependance de donnees du moteur. Sa moitie haute est un atlas d'objets et
;  d'interface ; seules les lignes 8 et 9 de la grille portent des frames d'effets.
; -------------------------------------------------------------------------------------
Global Const $CFG_SPRITE_DIR  = "assets/images/gfx"
Global Const $CFG_SPRITE_FILE = "tiles.png"
Global Const $CFG_SPRITE_UNIT = 16                 ; tiles.setUnit(16,16)

; ---- Les frames AUTONOMES, qui ne viennent pas de la planche --------------------------
;  `lib.Bonjour` n'est pas un sprite d'atlas : c'est un symbole de la bibliotheque du SWF,
;  une frame par langue, et le source y va par gotoAndStop(1|2|3) et non par getSprite().
;  Les trois images sont dans les sources du jeu
;  (client/fla/sprites/bonjour-{FR,EN,ES}.png) : le `gotoAndStop` se reduit donc a un
;  CHOIX DE FICHIER, et hello n'a rien a reconstituer.
;
;  Elles sont versionnees dans gfx/ a cote de tiles.png, comme les deux polices dans
;  fonts/ : meme statut de dependance de donnees, meme repli si le fichier manque (la
;  particule n'attache aucun sprite et reste invisible, jamais un handle mort).
;
;  ELLES NE SONT NI CARREES NI DE 16 px : ce sont des bannieres de ~126x60. C'est ce qui
;  a fait sortir la largeur et la hauteur de la constante $CFG_SPRITE_UNIT - le tableau de
;  frames les portait deja par slot, la decoupe seule les supposait carrees.
Global Const $CFG_SPRITE_HELLO_FR = "bonjour-FR.png"
Global Const $CFG_SPRITE_HELLO_EN = "bonjour-EN.png"
Global Const $CFG_SPRITE_HELLO_ES = "bonjour-ES.png"

;  Les DEUX AUTRES symboles hors atlas, ceux de floatingObject. `lib.Perdu` vient du meme
;  dossier que les bannieres de hello (client/fla/sprites/perdu.png) ; `lib.ObjetsPerdus`
;  n'existe pas en fichier - c'est un clip de 17 images de client/swf/_gfx.swf, dont la
;  timeline ne montre en tout que SEPT objets. Les sept bitmaps sont extraits du SWF et
;  versionnes dans gfx/ comme les autres (cf. le pave FLOATINGOBJECT pour les deux ecarts).
;
;  Ce sont les PREMIERES frames autonomes a demander des variantes d'ORIENTATION : hello
;  ne tourne pas, l'objet perdu si (dr = rnd(0.2,1) degres par frame).
Global Const $CFG_SPRITE_PERDU = "perdu.png"
Global Const $CFG_SPRITE_OBJET_0 = "objetsperdus-0.png"   ; reveil
Global Const $CFG_SPRITE_OBJET_1 = "objetsperdus-1.png"   ; casquette
Global Const $CFG_SPRITE_OBJET_2 = "objetsperdus-2.png"   ; chaise
Global Const $CFG_SPRITE_OBJET_3 = "objetsperdus-3.png"   ; tondeuse
Global Const $CFG_SPRITE_OBJET_4 = "objetsperdus-4.png"   ; poule
Global Const $CFG_SPRITE_OBJET_5 = "objetsperdus-5.png"   ; dentier
Global Const $CFG_SPRITE_OBJET_6 = "objetsperdus-6.png"   ; vache

; ---- Variantes d'echelle et d'orientation (le conflit central de la brique) ----------
;  Un blit ne sert une echelle ou une rotation qu'en REECHANTILLONNANT, et l'invariant
;  §3.1 de PORTAGE-FX l'interdit dans le chemin par frame (~21 ms mesures pour un seul
;  DrawImage a l'echelle, cf. le pave LAYER). BRIQUES-BLOQUANTES §9 proposait deux pistes ;
;  c'est la premiere qui est retenue : pre-cuire quelques variantes et prendre la plus
;  proche. La frame de rendu ne fait donc que des blits 1:1, comme pour notes.
;
;  LA TABLE EST DEUX FOIS QUANTIFIEE, et le pas d'echelle est dicte par multiHits, sa
;  PORTEE par smallExplosion :
;   - l'echelle va de 0.15 a 2.10 par pas de 0.15. multiHits tire rnd(0.5,1.1) puis retire
;     0.04 par frame sur 10 frames de fondu, soit l'intervalle [0.1, 1.1] - c'est lui qui
;     fixe le PAS. smallExplosion, lui, tire rnd(1.6,2) avec ds = -0.15 : son flash central
;     va de 2.0 a 0.1, et c'est lui qui fixe le NOMBRE de paliers ;
;   - l'orientation est decoupee en 16 secteurs de 22.5 degres. C'est l'orientation de
;     NAISSANCE qui se voit (rnd(0,360), chaque impact la sienne) ; le dr de 0 a 2 degres
;     par frame ne fait franchir au plus qu'un secteur sur toute la vie d'une particule.
;
;  UNE FRAME NE CUIT QUE LES PALIERS QU'ELLE UTILISE. Le cout d'une variante suit sa
;  SURFACE, donc le carre de l'echelle : les six paliers ajoutes pour smallExplosion
;  coutent a eux seuls quatre fois les huit premiers. Sprite_BuildVariants prend donc une
;  plage de paliers, et les eclats "dots" - dont l'echelle est figee entre 0.5 et 1.0 - ne
;  cuisent que les sept premiers au lieu des quatorze. Les paliers non cuits laissent leur
;  bitmap a zero, et Renderer_DrawSprites saute deja une variante nulle.
;
;  Cuites AU DEMARRAGE, et pour les seuls groupes "hit" et "dots". La mesure de reference
;  est ~617 ms sur la machine de dev pour 560 variantes et 35 halos - l'etat d'avant slices,
;  ou seule la frame "hit" 1 cuisait la table entiere (contre ~90 ms extrapoles pour les 128
;  variantes d'avant smallExplosion). slices a ajoute la table complete de la frame "hit" 0,
;  ce qui porte le total a 784 variantes et 49 halos ; l'ordre de grandeur du surcout est
;  celui de la premiere table, la plus chere des trois. Le groupe "note" n'en a toujours
;  pas - notes blitte sa frame nue. C'est un cout de DEMARRAGE : l'invariant §3.1 de
;  PORTAGE-FX porte sur le chemin par frame, ou rien ne change.
Global Const $CFG_SPRITE_SCALE_STEPS = 14          ; variante i : echelle (i+1) * le pas
Global Const $CFG_SPRITE_SCALE_STEP  = 0.15
Global Const $CFG_SPRITE_ANGLE_STEPS = 16          ; secteurs de 2*pi/16
; Dernier palier utile aux eclats de smallExplosion : leur echelle est tiree entre 0.5 et
; 1.0 et n'est jamais animee, les paliers au-dela ne seraient jamais demandes.
Global Const $CFG_SPRITE_DOTS_MAX_STEP = 6         ; (6+1)*0.15 = 1.05
; Nombre de frames du groupe "dots" (sliceUnit("dots", 0,9, 3)). Il est ici et non dans
; Sprite.au3 pour que les emetteurs puissent boucler dessus sans lire l'etat du module.
Global Const $CFG_SPRITE_DOTS_COUNT    = 3
; Halo cuit des sprites : le GlowFilter que multiHits pose sur SA PARTICULE (et non sur un
; enfant immobile, comme les textes). Il est cuit PAR ECHELLE et non par orientation - un
; flou de 4 px sur une etoile de 16 px efface l'essentiel de ce que la rotation change, et
; cuire 16 halos de plus par echelle multiplierait la table par deux pour un flou.
Global Const $CFG_SPRITE_GLOW_BLUR   = 4           ; le blurX/blurY du seul effet concerne

; -------------------------------------------------------------------------------------
;  GLOW (chaine de flou par sous-echantillonnage / re-echantillonnage bilineaire)
;  Le rayon exprime le "spread" en pixels ecran. La chaine dispose des niveaux
;  1/2, 1/4, 1/8, 1/16, 1/32 -> rayons approximatifs 2, 4, 8, 16, 32.
; -------------------------------------------------------------------------------------
;  Fx.explosion empile DEUX GlowFilter sur chaque particule :
;      GlowFilter(col, 1, blurX=2, blurY=2, strength=3)   -> halo serre, fort
;      GlowFilter(col, 1, blurX=8, blurY=8, strength=2)   -> halo large, moyen
;  Le "strength" de Flash multiplie l'alpha du halo avant clamp. Ici les deux
;  halos sont composes en blend additif GDI (SRCPAINT), qui est IDEMPOTENT :
;  recomposer une passe ne l'intensifie pas. La force se regle donc en amont, sur
;  l'alpha des brosses d'emission (cf. $CFG_GLOW_PASSES plus bas).
;
;  ATTENTION AU NIVEAU 0. Il est la CIBLE D'EMISSION des particules : rien ne l'a
;  filtre, il ne contient que les quadrilateres rasterises a l'echelle 1/2. Le
;  composer tel quel ne donne pas un halo mais la silhouette elargie, a arete
;  dure. Le premier niveau reellement flou est le niveau 1 (une passe de filtre
;  boite) - c'est pourquoi Blur_LevelForRadius() ne descend jamais en dessous.
; -------------------------------------------------------------------------------------
Global Const $CFG_GLOW_RADIUS_1   = 2              ; passe serree  (GlowFilter blur 2)
Global Const $CFG_GLOW_RADIUS_2   = 8              ; passe large   (GlowFilter blur 8)
; Plus d'interrupteur global : le halo suit chaque effet, comme p.filters dans Fx.hx
; (cf. le pave "HALO PAR PARTICULE" de Particle.au3). La chaine ne tourne que quand une
; particule ou un projectile a halo vit (Particle_AnyGlow / Projectile_AnyGlow).

; REMONTEE LISSEE DES HALOS.
;
;   True  : remontee PYRAMIDALE. Le niveau large est re-agrandi d'un facteur 2 a la
;           fois en bilineaire GDI+, en cumulant a chaque etage le niveau plus fin
;           (cf. le pave "REMONTEE PYRAMIDALE" dans Blur.au3). Halos continus.
;   False : remontee par StretchBlt GDI, qui DUPLIQUE les pixels. Le halo large
;           apparait alors en blocs de 8x8 px.
;
; Ce reglage est le seul point du moteur ou la fidelite coute vraiment cher :
; l'agrandissement logiciel de GDI+ est mesure a ~7.5 ms par passe plein ecran,
; contre ~0.56 ms pour un StretchBlt GDI (bancs dans scratchpad/bcomp*.au3).
; Les etages intermediaires de la pyramide sont en revanche presque gratuits : le
; cout suit la surface DESTINATION, et un etage a 1/4 de resolution ne coute que
; 1/16 d'une passe plein ecran.
; Mettre False pour retrouver ~160 fps au prix de halos en escalier.
Global Const $CFG_GLOW_SMOOTH     = True
; Mode d'interpolation GDI+ de la remontee : 6 = HighQualityBilinear (~7.5 ms),
; 2 = HighQuality (~9.9 ms), 7 = HighQualityBicubic. 3 (Bilinear simple) est
; paradoxalement le plus lent mesure (~22 ms) : ne pas l'utiliser.
Global Const $CFG_GLOW_INTERP     = 6

; ELARGISSEMENT DES PARTICULES DANS LE TAMPON DE GLOW (pixels logiques, par cote).
;
; Point non evident : une reduction par filtre boite conserve la MOYENNE, pas la
; SOMME. Un semis de petits points brillants sur du noir perd donc son energie a
; chaque etage : au 1/8, une boite de 1 px ne pese plus que 1/64 de sa luminosite.
; Emis tels quels, les halos sont mathematiquement corrects mais visuellement
; inexistants - un lisere gris la ou Flash affiche une aura franche.
;
; L'elargissement compense cette perte, mais c'est le mauvais levier s'il est
; pousse : il agit sur la GEOMETRIE alors que le "strength" de Flash agit sur
; l'ALPHA. A 3 px par cote, un trait de 4x1 devient un pave de 10x7 avant meme le
; flou, d'ou des halos gras et cubiques. L'energie, elle, est rendue par
; $CFG_GLOW_PASSES, sur l'alpha.
;
; Il est donc ramene a une valeur symbolique (US #796) : les halos suivent la
; geometrie exacte des particules, au risque qu'un trait de 1 px de haut se dilue
; au sous-echantillonnage - c'est ce que garantissait la valeur precedente (1 px
; par cote). A remonter si un effet a trait fin perd son aura.
;
; La couche nette n'est pas touchee : le coeur des particules garde la taille
; exacte issue de drawBox().
Global Const $CFG_GLOW_BLEED      = 0.01

; -------------------------------------------------------------------------------------
;  GAIN D'ALPHA DU GLOW - saturation douce
;
;  L'equivalent du "strength" de Flash. La version precedente multipliait l'alpha
;  par un gain constant puis clampait a 255 : au-dela de 255/gain, TOUTES les
;  particules ressortaient au meme blanc pur. Le degrade d'alpha - ce qui donne au
;  halo sa forme - etait ecrase, et il ne restait qu'un pate uniforme.
;
;  On remplace le clamp par la courbe de recouvrement de N calques SourceOver
;  empiles :
;
;      alpha_out = 1 - (1 - alpha_in) ^ N
;
;  C'est litteralement ce qu'on obtiendrait en redessinant N fois la particule
;  dans le tampon de glow (SourceOver n'etant PAS idempotent, contrairement au OU
;  bit a bit du SRCPAINT), mais calcule d'avance : un seul dessin par particule.
;
;  La courbe est monotone et strictement croissante sur [0,1] : elle amplifie
;  fortement les alphas faibles - ceux que la chaine de reduction dilue - tout en
;  approchant 255 sans jamais y plaquer une plage entiere. Le degrade survit.
;
;  N n'a pas a etre entier : 3.0 rend a peu pres le rapport de luminosite des
;  strength 3 / 2 de Fx.explosion.
; -------------------------------------------------------------------------------------
Global Const $CFG_GLOW_PASSES     = 3.0

; Table 256 entrees de la courbe ci-dessus, calculee une fois au demarrage :
; l'emission des particules est le chemin le plus chaud du moteur, on n'y evalue
; pas une puissance flottante par particule.
Global $g_aiGlowAlphaLut[256]

; -------------------------------------------------------------------------------------
;  RENDU
;  Les particules ne sont plus regroupees par (couleur, niveau d'alpha) pour etre
;  tracees en lot : chacune est un quadrilatere tourne, dessine individuellement
;  avec sa couleur et son alpha EXACTS. La quantification de l'alpha sur 16 paliers
;  et le batching par GdipFillRectanglesI ont disparu avec la boite englobante
;  qu'ils imposaient (cf. le pave "LISTE DE QUADRILATERES" dans Renderer.au3).
; -------------------------------------------------------------------------------------

; Palette : chaque entree porte DEUX couleurs 0xRRGGBB.
;   - CORE : couleur du rectangle net. Dans Fx.explosion c'est toujours 0xffffff.
;   - GLOW : couleur du halo, c'est le parametre "col" de Fx.explosion(iso, col).
; Cette separation est indispensable pour rester fidele : dans TeacherStory le
; coeur des particules est blanc et seule l'aura est teintee.
;
;  VARIANTES
;  ---------
;  Cette separation ne suffit plus des sparks : la` c'est la BOITE qui porte "col"
;  (drawBox(1,1,color)) et le halo qui porte une DERIVEE de col
;  (brightnessInt(color,-0.5)). godLight et illuminate vont plus loin encore, avec
;  des boites teintees par lighten(saturationInt(col,0.5), 0.7 / 0.9) et des halos
;  qui n'ont pas le meme derive que la boite.
;
;  Plutot que d'ajouter un couple (RGB coeur, RGB halo) a chaque particule - deux
;  tableaux de plus dans la boucle chaude - la palette est simplement DEPLIEE : elle
;  contient $CFG_PALETTE_VARIANTS blocs de $CFG_PALETTE_BASES couleurs. Une particule
;  garde donc un seul index entier, et la boucle d'emission ne change pas d'un iota.
;
;      slot = variante * $CFG_PALETTE_BASES + couleur       (Palette_Slot)
;
;  Toutes les derivees sont calculees UNE fois au demarrage (Utils_BuildPalette) :
;  les conversions RGB <-> HSL de mt.deepnight.Color n'ont pas leur place dans un
;  chemin par frame, et encore moins par particule.
;
;  Une consequence a garder en tete : un changement de couleur courante doit
;  conserver la variante de chaque particule vivante (cf. Particle_SetAllColor).
Global Const $CFG_PALETTE_COUNT  = 4               ; couleurs selectionnables (touche num +)

; Index de palette lisibles depuis le code d'effets. Les couleurs SOURCE des effets
; viennent juste apres, en $FX_COL_* (cf. le pave plus bas) : ce sont des index de la
; meme liste, la touche num + ne fait defiler que les quatre premiers.
Global Const $PAL_WHITE  = 0
Global Const $PAL_BLUE   = 1
Global Const $PAL_ORANGE = 2
Global Const $PAL_GREEN  = 3
; "Chaque effet garde SA couleur", l'etat par defaut du moteur et le seul fidele au SWF.
; Ce n'est pas un index : c'est la valeur que $g_iCurrentColor porte quand aucune teinte
; n'est imposee, et les emetteurs resolvent alors leur propre $FX_COL_*.
Global Const $PAL_SOURCE = -1

; Variantes. L'ordre n'a aucune importance, seul le nombre compte.
;   STANDARD  coeur 0xFFFFFF, halo "col".        explosion, airWave, earthAirWave, cry
;   SPARKS    coeur "col",    halo brightness(col, -0.5).                     sparks
;   GODLIGHT  coeur ET halo lighten(saturation(col, 0.5), 0.7).
;             Le seul filtre de ces effets est un BlurFilter, qui n'a pas de teinte
;             propre : il floute la boite, donc le halo prend SA couleur.
;                                                     godLight, illuminate (rayons)
;   ILLUM_DOT coeur lighten(saturation(col,0.5), 0.9), halo lighten(..., 0.3).
;             Les points d'objectShine et de shine suivent la MEME formule (au seul
;             alpha du GlowFilter pres, que le glow global ne regle pas par effet) :
;             ils partagent donc cette variante au lieu d'en dupliquer deux.
;                            illuminate (poussieres), objectShine, shine
;   SHINE_MC  coeur lighten(saturation(col,0.5), 0.3), halo saturation(col,0.5) NU.
;             La seule variante dont le coeur est plus SOMBRE que son halo : le Haxe
;             eclaircit la boite de 0.3 seulement et passe la couleur brute au
;             GlowFilter.                                                   shineMC
;   COL_SMOKE coeur ET halo 0x171C20, une couleur FIXE du source. La fumee de column
;             ne derive pas de col : les quatre entrees de cette variante sont donc
;             IDENTIQUES, et la touche num + ne repeint pas ces particules. Son seul
;             filtre est un BlurFilter, sans teinte propre, d'ou le halo egal a la
;             boite comme pour GODLIGHT.                             column (fumee)
;   COL_FIRE  coeur col NU, halo lighten(col, 0.3). Pas de saturationInt ici,
;             contrairement a toute la famille godLight / shine.       column (feu)
;   BUFF      coeur 0xFFFF80, halo 0xFFCC00 - deux couleurs FIXES, comme COL_SMOKE
;             (buff n'a meme pas de parametre col).                            buff
;   SURPRISE  coeur col NU, halo col NU. La variante la plus simple : le GlowFilter
;             reprend exactement la couleur de la boite, sans derivee. Les trois
;             derniers l'obtiennent autrement mais au meme resultat : leur seul filtre
;             est un BlurFilter, qui n'a pas de teinte propre, donc le halo est la boite
;             floutee.
;                     surprise, risingDots, rainLines, charge, chargeGround (colonne),
;                     scooterSmoke, cloud
;   DUST      coeur ET halo 0xAD9D92, couleur FIXE du source (dustGround n'a pas de
;             parametre col) : les quatre entrees sont identiques, comme COL_SMOKE et
;             BUFF.                                                      dustGround
;   CHARGE_GND coeur ET halo brightnessInt(col, -0.4). Le Haxe derive la couleur UNE
;             fois pour tout l'anneau au sol et la passe telle quelle a la boite et au
;             GlowFilter.                                        chargeGround (sol)
;   SNOW      coeur ET halo 0xFFFFFF, couleur FIXE. backSnow ne prend aucun parametre de
;             couleur et ne pose AUCUN filtre : le halo n'existe pas dans le source, le
;             glow global du moteur lui en donne un blanc (ecart assume).    backSnow
;   BOMB      coeur ET halo 0xFFFF80, couleur FIXE, et pas de filtre non plus.
;                                                                          bombParts
;   FURN      coeur 0x00FFFF, halo 0x119BEE - deux couleurs FIXES et differentes, comme
;             BUFF.                                                   changeFurnColor
;   SEAT      coeur ET halo 0x00FFFF. Le meme cyan que FURN sur la boite, mais un halo
;             different : les deux effets ne peuvent donc PAS partager une variante.
;                                                                       highlightSeat
;   STREET_SNOW coeur ET halo 0xE4ECEF, couleur FIXE, sans filtre.         streetSnow
;   GRADE     coeur 0xFFFFFF (tf.textColor), halo 0xFFB300 - deux couleurs FIXES, comme
;             BUFF et FURN. grade n'a pas de parametre col : ses deux GlowFilter portent
;             des teintes cablees, et seule la serree (celle qui domine) est reproduite,
;             le glow global n'ayant qu'une teinte par particule.               grade
;   XP        coeur 0xFFFF00, halo 0xFF9900 - deux couleurs FIXES comme GRADE, et pour la
;             meme raison : xp n'a pas de parametre col. Sur ses TROIS GlowFilter, seul le
;             premier est cuit.                                                     xp
;   WORD_EVENT coeur col NU, halo brightnessInt(col, -0.8). La PREMIERE variante d'un effet
;             de texte dont la couleur soit un parametre : la touche num + repeint donc ce
;             texte, contrairement a grade et a xp.                          wordEvent
;   ATTN_UP   coeur 0x80FF00, halo 0x000000. La fleche montante d'attention. Son halo est
;             NOIR dans le source, ce qui n'ecrit rien en composition additive (cf. le pave
;             ATTENTION) : ce n'est donc pas un halo manquant, c'est le halo du SWF.
;                                                                    attention (raise)
;   ATTN_DOWN coeur 0xD83027, halo 0x000000. La descendante, meme regime.
;                                                                   attention (!raise)
;   WATER_SHINE coeur lighten(saturation(col,0.5), 0.7), halo saturation(col,0.5) NU. Un
;             assemblage des deux precedentes : le coeur de GODLIGHT sous le halo de
;             SHINE_MC. divineDoor a EXACTEMENT la meme formule et partage donc cette
;             variante, comme objectShine et shine partagent ILLUM_DOT.
;                                                        waterShine, divineDoor
;   DONE_RAY  coeur lighten(col, 0.4), halo col NU. Les barres verticales de la lumiere
;             divine de done. Pas de saturationInt ici, comme COL_FIRE : le Haxe eclaircit
;             la boite et passe la couleur brute au GlowFilter.              done (rayons)
;   ORB_SURFACE coeur ET halo 0xE32857, la couleur de soin FIXE de Const.hx. C'est
;             capBrightnessInt(HEAL_TXT_COLOR, 0.9), mais le cap NE MORD PAS (luminosite
;             0.890 < 0.9, cf. le pave ORB) : la couleur ressort telle quelle. Le seul
;             filtre est un BlurFilter, sans teinte propre, d'ou le halo egal a la goutte -
;             comme GODLIGHT et COL_SMOKE. Les quatre entrees sont identiques : la touche
;             num + ne repeint pas la surface de l'orbe.                    orb (surface)
;
;   BIGTEXT   coeur col NU (tf.textColor), halo brightnessInt(col, -0.6). La banniere de
;             bigText, qui n'est PAS une particule : c'est un objet d'affichage
;             (cf. Tween.au3) et la touche num + ne le repeint donc pas en cours de
;             route - la teinte est resolue a l'emission, comme pour tous les autres.
;                                                                     bigText (halo, coeur)
;   BIGTEXT_SHADOW coeur brightnessInt(col, -0.3), halo identique et jamais lu. L'ombre
;             portee de la meme banniere, sa seconde teinte derivee. Deux derivees d'un
;             meme col dans un meme effet demandent deux variantes, comme illuminate.
;                                                                          bigText (ombre)
;   HIT       coeur brightnessInt(col, 0.6) - le lineStyle de l'anneau -, halo col NU - son
;             GlowFilter. Le meme partage que DONE_RAY, mais dans l'autre sens : ici c'est
;             le TRAIT qui est derive et le halo qui est brut.                        hit
;   DUSTCEIL  coeur ET halo 0xC0C0C0, couleur FIXE (dustCeil n'a pas de parametre col) :
;             les quatre entrees sont identiques, comme DUST et STREET_SNOW. Son seul
;             filtre est un BlurFilter, sans teinte propre, d'ou le halo egal a la boite.
;                                                                                dustCeil
;   PROJ      coeur lighten(col, 0.5), halo col NU. La variante de la FAMILLE PROJECTILE :
;             les quatre effets a boite (projHoming, projLines, projDots, projHit) posent
;             tous exactement drawBox(..., Color.lighten(col,0.5), ...) sous un
;             GlowFilter(col). C'est la formule de DONE_RAY a 0.5 au lieu de 0.4 - deux
;             ratios differents ne peuvent pas partager une entree de palette.
;                                                                              projHoming
;
;   paper n'apparait pas dans cette liste : son rectangle porte 0xDFDAD0 CABLE, exactement
;   la premiere nuance de PAPERS (celle a 0 % d'assombrissement), et il n'a pas de teinte
;   par feuille a tirer - il resout donc directement Palette_Slot($PAL_VAR_PAPERS, 0).
;
;   multiHits n'apparait pas dans cette liste, pour la raison de notes : sa particule est un
;   SPRITE d'atlas qui porte ses pixels, donc son coeur n'est jamais lu. Son halo, lui,
;   l'est - le source pose un GlowFilter(color) - et col nu est exactement STANDARD.
;
;   teint et blinkMC n'y sont pas non plus : leur objet d'affichage n'est pas une particule
;   et leurs deux couleurs sont col NU, prise directement dans $g_aPaletteBase.
;
;   Les trois autres groupes de ces deux effets n'apparaissent pas dans cette liste : les
;   paillettes de done sont blanches sous un halo col, donc STANDARD ; le disque au sol de
;   done, les bulles de orb et celles de bubbles sont blancs sous un halo blanc (leur seul
;   filtre est un BlurFilter, ou aucun filtre du tout), donc SNOW ; la fumee de orb aussi.
;   sand et row portent col nu des deux cotes, donc SURPRISE.
;
;   notes n'y apparait pas non plus, et pour une raison qui lui est propre : sa particule
;   est un SPRITE D'ATLAS, qui porte ses propres pixels. Son index de palette n'est jamais
;   lu - l'emetteur passe STANDARD par convention, rien de plus.
;
;   sacredHalo n'apparait pas dans cette liste : son lineStyle est blanc et son unique
;   GlowFilter porte col, ce qui est exactement STANDARD.
;
;   leaves n'apparait pas dans cette liste : sa boite est 0xFFFFFF et seul son GlowFilter
;   porte col, ce qui est exactement STANDARD.
;
;   word et symbols n'y apparaissent pas non plus, et pour une autre raison : leur champ
;   porte col NU et leur halo n'est jamais LU (word l'a noir, symbols n'a pas de filtre,
;   donc aucun des deux ne fait cuire un bitmap de halo dans le cache de Text.au3). Ils
;   reutilisent SURPRISE, dont le coeur est exactement col. words reutilise STANDARD pour
;   la meme raison : son champ garde le blanc de createField et son halo n'est pas lu.
Global Const $PAL_VAR_STANDARD   = 0
Global Const $PAL_VAR_SPARKS     = 1
Global Const $PAL_VAR_GODLIGHT   = 2
Global Const $PAL_VAR_ILLUM_DOT  = 3
Global Const $PAL_VAR_SHINE_MC   = 4
Global Const $PAL_VAR_COL_SMOKE  = 5
Global Const $PAL_VAR_COL_FIRE   = 6
Global Const $PAL_VAR_BUFF       = 7
Global Const $PAL_VAR_SURPRISE   = 8
Global Const $PAL_VAR_DUST       = 9
Global Const $PAL_VAR_CHARGE_GND = 10
Global Const $PAL_VAR_SNOW       = 11
Global Const $PAL_VAR_BOMB       = 12
Global Const $PAL_VAR_FURN       = 13
Global Const $PAL_VAR_SEAT       = 14
Global Const $PAL_VAR_STREET_SNOW = 15
Global Const $PAL_VAR_GRADE      = 16
Global Const $PAL_VAR_XP         = 17
Global Const $PAL_VAR_WORD_EVENT = 18
Global Const $PAL_VAR_ATTN_UP    = 19
Global Const $PAL_VAR_ATTN_DOWN  = 20
Global Const $PAL_VAR_WATER_SHINE = 21
Global Const $PAL_VAR_DONE_RAY   = 22
Global Const $PAL_VAR_ORB_SURFACE = 23
Global Const $PAL_VAR_BIGTEXT    = 24
Global Const $PAL_VAR_BIGTEXT_SHADOW = 25
Global Const $PAL_VAR_MOVEFB     = 26
; La seule variante dont les QUATRE entrees de couleur soient quatre NUANCES de la meme
; teinte et non quatre teintes : papers assombrit son blanc casse de 0 a 30 % PAR FEUILLE,
; ce qu'un couple (coeur, halo) ne sait pas porter. L'emetteur tire donc l'entree au lieu
; de resoudre la couleur courante (cf. le pave PAPERS).
Global Const $PAL_VAR_PAPERS     = 27
Global Const $PAL_VAR_BOMB_DISC  = 28
Global Const $PAL_VAR_HIT        = 29
Global Const $PAL_VAR_DUSTCEIL   = 30
Global Const $PAL_VAR_PROJ       = 31
; La SECONDE variante de la famille projectile, celle des deux lancers en cloche : leur
; boite porte col NU et leur seul filtre teinte est un GlowFilter NOIR. Le halo est donc
; noir, ce qui n'ecrit rien en composition additive - le seul moyen, le glow etant global,
; de rendre un effet qui n'en a pas. Meme mecanisme que ATTN_UP et ATTN_DOWN.
Global Const $PAL_VAR_PROJ_OBJ   = 32
Global Const $CFG_PALETTE_VARIANTS = 33

; =====================================================================================
;  COULEUR SOURCE DE CHAQUE EFFET
;
;  LA VARIANTE DIT COMMENT DERIVER (coeur, halo) D'UNE COULEUR ; ELLE NE DIT PAS
;  LAQUELLE. Jusqu'ici cette couleur etait une seule valeur globale, la meme pour tous
;  les effets, que la touche num + faisait tourner sur quatre teintes. Le SWF ne
;  fonctionne pas comme ca : chaque effet a la sienne. Cette table la porte, une entree
;  par effet, et c'est elle que resolvent les emetteurs par defaut.
;
;  D'OU VIENT LA COULEUR D'UN EFFET, DANS L'ORDRE DE PREFERENCE :
;
;   1. LE DEFAUT DE SA SIGNATURE dans Fx.hx, quand il en a un. C'est la couleur que
;      l'IMPLEMENTATION porte, la plus forte des trois - douze effets sont dans ce cas
;      (hit, palmLight, multiHits, chargeBall, slices, lightning, smokeNova,
;      scooterSmoke, surprise, word, wordEvent, symbols).
;   2. UNE COULEUR CABLEE DANS LE CORPS, quand l'effet n'a pas de parametre col. Ces
;      couleurs-la ne sont PAS ici : elles sont deja dans la variante, dont les quatre
;      entrees sont alors identiques (BUFF, SNOW, DUST, FURN, SEAT, GRADE...).
;   3. LE SITE D'APPEL DU JEU, pour les effets dont col est OBLIGATOIRE - le cas de la
;      moitie du fichier. L'implementation n'a alors aucune couleur ; c'est l'appelant
;      qui la choisit, et il en choisit souvent plusieurs selon l'action. L'entree
;      retenue est nommee avec sa ligne de Manager.hx, et c'est le seul endroit du
;      portage ou il a fallu TRANCHER entre plusieurs valeurs egalement legitimes :
;      changer l'une d'elles ici ne demande rien d'autre.
;
;  QUATRE EFFETS N'ONT AUCUNE DES TROIS. godLight, waterShine, divineDoor et projHoming
;  sont definis dans Fx.hx et ne sont appeles NULLE PART dans le jeu : leur col est
;  obligatoire et personne ne le fournit. Ils gardent le blanc, faute de mieux, et c'est
;  signale entree par entree.
;
;  MISE EN OEUVRE : CE SONT DES COULEURS DE BASE DE PLUS, PAS UN MECANISME DE PLUS. La
;  palette est deja depliee en (variante x couleur de base) ; il suffit d'allonger la
;  liste des couleurs de base. Les quatre premieres restent les teintes selectionnables
;  de la touche num +, les suivantes sont les couleurs source ci-dessous. Un emetteur
;  nomme la sienne au lieu de passer -1, et rien d'autre ne bouge : ni Palette_Slot, ni
;  Palette_Variant, ni la reteinte du pool, ni la boucle chaude.
; =====================================================================================
Global Const $FX_COL_EXPLOSION    = 4              ; Manager.hx:4639 fx.explosion(s, 0xFFAD33)
Global Const $FX_COL_AIRWAVE      = 5              ; pas de col : drawBox cable sur 0xFFFFFF
Global Const $FX_COL_EARTHAIRWAVE = 6              ; idem airWave
Global Const $FX_COL_CRY          = 7              ; pas de col : drawBox cable sur 0xFFFFFF
Global Const $FX_COL_SPARKS       = 8              ; Student.hx:957 sparks(this, -3,11, n, 0xE9E7DC)
Global Const $FX_COL_GODLIGHT     = 9              ; JAMAIS APPELE dans le jeu : blanc faute de mieux
Global Const $FX_COL_ILLUM_RAY    = 10             ; Manager.hx:1492 illuminate(t, 0x00FFFF)
Global Const $FX_COL_ILLUM_DOT    = 11             ; la meme couleur, sur l'autre variante
Global Const $FX_COL_OBJSHINE     = 12             ; DroppedObject.hx:62 objectShine(this, 0xFFDF00)
Global Const $FX_COL_SHINE        = 13             ; Manager.hx:5032 shine(teacher, HEAL_TXT_COLOR)
Global Const $FX_COL_SHINEMC      = 14             ; Manager.hx:4930 shineMC(hud, ..., 0xFFC600, 10)
Global Const $FX_COL_COLUMN       = 15             ; Manager.hx:6643, le cas HardTeach (l'autre 0xFF8000)
Global Const $FX_COL_SURPRISE     = 16             ; Fx.hx:845 ?col=0xFFFFFF - defaut de signature
Global Const $FX_COL_RISINGDOTS   = 17             ; Manager.hx:6226 risingDots(x, y, 0x8080FF)
Global Const $FX_COL_RAINLINES    = 18             ; Manager.hx:6729 rainLines(s, 0xFF6600)
Global Const $FX_COL_SCOOTERSMOKE = 19             ; Fx.hx:1094 ?col=0xE3DEDB - defaut de signature
Global Const $FX_COL_CHARGE       = 20             ; Manager.hx:5739 charge(s, 0xB0D12C)
Global Const $FX_COL_CHARGEGND    = 21             ; Manager.hx:5231 chargeGround(helper, 0x62B0FF)
Global Const $FX_COL_CLOUD        = 22             ; Manager.hx:5527 cloud(s, 0x111317)
Global Const $FX_COL_LEAVES       = 23             ; Manager.hx:8827 leaves(0xA2DEF0, s)
Global Const $FX_COL_LIGHTNING    = 24             ; Fx.hx:2097 ?col=0x00BFFF - defaut de signature
Global Const $FX_COL_WORDEVENT    = 25             ; Fx.hx:204 ?col=0xffffff - defaut de signature
Global Const $FX_COL_WORD         = 26             ; Fx.hx:224 ?col=0xffffff - defaut de signature
Global Const $FX_COL_SYMBOLS      = 27             ; Fx.hx:245 ?col=0xffffff - defaut de signature
Global Const $FX_COL_WORDS        = 28             ; pas de col : createField laisse le blanc
Global Const $FX_COL_WATERSHINE   = 29             ; JAMAIS APPELE dans le jeu : blanc faute de mieux
Global Const $FX_COL_DIVINEDOOR   = 30             ; JAMAIS APPELE dans le jeu : blanc faute de mieux
Global Const $FX_COL_SACREDHALO   = 31             ; Manager.hx:6279+6297 var c = 0xE70C9A
Global Const $FX_COL_NOTES        = 32             ; jamais lu : la frame d'atlas porte ses pixels
Global Const $FX_COL_DONE         = 33             ; Manager.hx:4632 done(s, LEARN_TXT_COLOR)
Global Const $FX_COL_SAND         = 34             ; Manager.hx:4887 sand(hud, ..., AP_TXT_COLOR)
Global Const $FX_COL_ROW          = 35             ; Manager.hx:3780 row(5, 0xFFBF00)
Global Const $FX_COL_BIGTEXT      = 36             ; Manager.hx:4692 bigText(Tx.Win, 0xFFDF00, 2000)
Global Const $FX_COL_MULTIHITS    = 37             ; Fx.hx:1979 ?color=0xFFAC00 - defaut de signature
Global Const $FX_COL_RAINDOTS     = 38             ; Manager.hx:5214 rainDots(getStudent(sid), 0xFFFF00)
Global Const $FX_COL_SMOKENOVA    = 39             ; Fx.hx:1150 ?col=0xAD9D92 - defaut de signature
Global Const $FX_COL_DOTSEXPL     = 40             ; Manager.hx:5053 dotsExplosion(assistant, 0xFF0000, 1)
Global Const $FX_COL_SMALLEXPL    = 41             ; Manager.hx:5209 smallExplosion(helper, 0xFFFF00)
Global Const $FX_COL_PSYATTACK    = 42             ; Manager.hx:7972 psyAttack(s, 0xFFFF00, 6)
Global Const $FX_COL_PSYATTACK_T  = 43             ; Manager.hx:7325 psyAttackTeacher(t, 0x00C6FF)
Global Const $FX_COL_ITEMRAIN     = 44             ; Manager.hx:7877 itemRain(to, 0xD9CEB9, 10)
Global Const $FX_COL_PALMLIGHT    = 45             ; Fx.hx:1926 ?c=0xFFAE40 - defaut de signature
Global Const $FX_COL_CHARGEBALL   = 46             ; Fx.hx:2004 ?color=0xFFAC00 - defaut de signature
Global Const $FX_COL_SLICES       = 47             ; Fx.hx:2026 ?color=0xFFAC00 - defaut de signature
Global Const $FX_COL_AIRWAVEV     = 48             ; pas de col : drawBox cable sur 0xFFFFFF
Global Const $FX_COL_SMOKEBOMB    = 49             ; Manager.hx:6716 smokeBomb(s, 0xB3C0CE)
Global Const $FX_COL_SMOKE        = 50             ; Manager.hx:4849 smoke(t, 0xCED6E3, 1.5)
Global Const $FX_COL_GROUNDSMOKE  = 51             ; Manager.hx:8026 groundSmoke(s, 0x5F7B28)
Global Const $FX_COL_NOVA         = 52             ; Manager.hx:7113 nova(t.getFeet(), 0xFFD900, 1.5)
Global Const $FX_COL_HIT          = 53             ; Fx.hx:1494 ?col=0xFF9F35 - defaut de signature
Global Const $FX_COL_HELLO        = 54             ; pas de col : le clip lib.Bonjour porte ses pixels
Global Const $FX_COL_PROJHOMING   = 55             ; JAMAIS APPELE dans le jeu : blanc faute de mieux
Global Const $FX_COL_PROJLINES    = 56             ; Manager.hx:6778 projLines(s, t, 0xDB2456)
Global Const $FX_COL_PROJDOTS     = 57             ; Manager.hx:6745 projDots(t, s, LEARN_TXT_COLOR, 40)
Global Const $FX_COL_PROJLAUNCH   = 58             ; Manager.hx:6656 projLaunch(t, s, 0xFFFFFF, 5,2, 0.5)
Global Const $FX_COL_PROJOBJECT   = 59             ; Manager.hx:7812 projObject(s, t, 2, 0.3, 0xB3B9CE, 2,2)
Global Const $FX_COL_TEINT        = 60             ; Manager.hx:4997 teint(teacher, 0x93B54A, 0.7, 1500)
Global Const $FX_COL_BLINK        = 61             ; Manager.hx:5773 blink(t, 0xFFD900, 4, 1000)
Global Const $FX_COL_BLINKMC      = 62             ; blinkMC n'a aucun site d'appel : celle de blink

; Les deux teintes de « Transfert vital » (US #864), qui ne viennent PAS du source : ce
; sont deux couleurs du JEU, choisies pour ses deux volees de projLines croisees - le
; don (cyan) et la reprise (rouge). Elles sont ici pour la raison qui vaut pour toutes
; les autres : la palette est le seul chemin par lequel un emetteur prend une couleur,
; il n'y a pas d'ARGB libre a passer. Plus lues depuis l'issue #1134 (la partition
; joue les teintes de l'original, $FX_COL_ORIG_VITAL_GREEN) ; gardees pour ne pas
; decaler les index qui les suivent.
Global Const $FX_COL_VITAL_GIVE   = 63             ; ancien « Transfert vital », prof -> eleve
Global Const $FX_COL_VITAL_TAKE   = 64             ; ancien « Transfert vital », eleve -> prof

; Le NOIR des effets de « Demotivation » (US #1010, #1051). C'est la seule couleur de
; la palette qui ne passe PAS par la couche additive : la composition du moteur est une
; addition, une particule noire n'y ecrirait rien du tout. Une particule de cette couleur
; est donc detournee vers la COUCHE SOMBRE (cf. le pave du meme nom dans Renderer.au3),
; que l'hote SOUSTRAIT de la scene - elle assombrit vraiment ce qu'elle recouvre.
;
; C'est l'index, et non la valeur 0x000000, qui fait le detournement
; ($g_abPaletteDark, cf. Utils_BuildPalette) : les halos NOIRS d'attention et des lancers
; en cloche, qui ne doivent rien ecrire, gardent leur rendu.
Global Const $FX_COL_ATTACK_BLACK = 65             ; StudentAttackAnim.au3, « Demotivation »

; Le rose framboise de l'ancienne reaction de James aux degats d'un eleve (US
; #1023). Plus lue depuis l'issue #1137 (L_TeacherHit de l'original) ; gardee pour
; ne pas decaler les index qui la suivent.
Global Const $FX_COL_TEACHER_HIT  = 66             ; ancienne reaction de James touche

; Les couleurs que les PARTITIONS de l'original (Manager.hx, doTeacherAction) passent a
; leurs effets et qui n'etaient pas encore dans la palette (issue #1133). Le moteur ne
; prend pas d'ARGB libre : une partition qui veut la teinte de l'original doit en
; trouver l'index ici. Une couleur de l'original deja presente plus haut n'est PAS
; dupliquee : elle recoit un alias $FX_COL_ORIG_* plus bas, pour que la partition se
; lise avec le nom de sa teinte et non celui de l'effet qui l'a apportee.
Global Const $FX_COL_ORIG_TEACH        = 67        ; Manager.hx:6886 Teach, palmLight + slices
Global Const $FX_COL_ORIG_MATH_SLICES  = 68        ; Manager.hx:6718 MathBump, slices(s, 3, ...)
Global Const $FX_COL_ORIG_RECALL_GREEN = 69        ; Manager.hx Rappel a l'ordre, charge verte
Global Const $FX_COL_ORIG_ORANGE       = 70        ; Manager.hx HardTeach, colonne orange
Global Const $FX_COL_ORIG_ORANGE_DARK  = 71        ; Manager.hx Hurler le cours, charge au sol
Global Const $FX_COL_ORIG_RED          = 72        ; Manager.hx Hurler le cours, boule rouge
Global Const $FX_COL_ORIG_BLUE         = 73        ; Manager.hx Hurler le cours, boule bleue
Global Const $FX_COL_ORIG_LAVENDER     = 74        ; Manager.hx, lavande
Global Const $FX_COL_ORIG_ATK_TXT      = 75        ; Const.ATK_TXT_COLOR
Global Const $FX_COL_ORIG_DMG_TXT      = 76        ; Const.DMG_TXT_COLOR
Global Const $FX_COL_ORIG_BASE_TXT     = 77        ; Const.BASE_TXT_COLOR
; Les teintes des partitions de l'issue #1134 qui manquaient encore.
Global Const $FX_COL_ORIG_SMOKE_GREY   = 78        ; Manager.hx:6669 Rappel a l'ordre, smokeNova(t.getFeet(), 0x9EADC7)
Global Const $FX_COL_ORIG_VITAL_GREEN  = 79        ; Manager.hx:6777 Transfert vital, projDots(t, s, 0x54B87E)
Global Const $FX_COL_ORIG_SOOTHE       = 80        ; Manager.hx:7341 Explication apaisante, psyAttackTeacher(t, 0xFE5301)
Global Const $FX_COL_ORIG_SACRIFICE    = 81        ; Manager.hx:7372 Sacrifice, var c = 0xE36A6A
Global Const $FX_COL_ORIG_DARK_RED     = 82        ; Manager.hx:7452 Question vicieuse, smokeBomb(s, 0x3C0000, -10)
Global Const $FX_COL_ORIG_AMBER        = 83        ; Manager.hx:7240 Sonnerie, palmLight(t, 0xFFB300)
; Les teintes des partitions de l'issue #1135.
Global Const $FX_COL_ORIG_SMITE_GREEN  = 84        ; Manager.hx:6858 Smite, palmLight(t, 0x60FF00, 4, 20)
; Les teintes des attaques d'eleves (doStudentAction, issue #1136).
Global Const $FX_COL_ORIG_FIRECRACKER  = 85        ; Manager.hx:7697 Petard, drawBox(5, 2, 0xD70000)
Global Const $FX_COL_ORIG_PELLET       = 86        ; Manager.hx:7780 Boulette, projObject(..., 0xEAE8DF, 3, 3)
Global Const $FX_COL_ORIG_COBBLE       = 87        ; Manager.hx:7854 Pave, projObject(..., 0xC0C0C0, 7, 4)
Global Const $FX_COL_ORIG_COBBLE_SMOKE = 88        ; Manager.hx:7856 Pave, smokeBomb(teacher, 0x535353)
Global Const $FX_COL_ORIG_TAUNT_ORANGE = 89        ; Manager.hx:7995 Insulte, surprise(s, 0xFF9300)
Global Const $FX_COL_ORIG_SMELL_GREEN  = 90        ; Manager.hx:8025 Odeur, smoke(s, 0x8AB53C, 0.6, 8)
Global Const $FX_COL_ORIG_INVISIBLE_SMOKE = 91     ; Manager.hx:8116 Cape, smoke(s, 0xE5E5E5, 0.8)
; Les teintes des retours de jeu (playLog, issue #1137).
Global Const $FX_COL_ORIG_XP_GREEN     = 92        ; Manager.hx:5967 L_XP, projDots(s, teacher, 0xACFF00)
Global Const $FX_COL_ORIG_CRITIC_CYAN  = 93        ; Manager.hx:6002 L_StudentHit, wordEvent(s, Tx.Critic, 0x0AD2F5)
; Les teintes des scenes hors skills (fin de cours, objets, assistants, issue #1138).
Global Const $FX_COL_ORIG_TIMEOUT_RED  = 94        ; Manager.hx:4698 ring(false), bigText(Tx.TimeOut, 0xDE0748)
Global Const $FX_COL_ORIG_SPONGE_WATER = 95        ; Manager.hx:7094 Eponge, dotsExplosion(s, 0x53A6AC)
Global Const $FX_COL_ORIG_TIZOC_GREEN  = 96        ; Manager.hx:5252 Tizoc, var c = 0x80FF00
; Le gobelet de la machine a cafe de la salle des profs (issue #1177).
Global Const $FX_COL_ORIG_COFFEE_CUP  = 97        ; Manager.hx:2492 cafe, projLaunch(t, trash, 0xE2E2E2, 3, 2, 0.7, 5, 0)

; Alias : couleurs de l'original deja portees par une entree source plus haut. Meme
; valeur, meme index -- l'alias ne fait que nommer la teinte.
Global Const $FX_COL_ORIG_PINK      = $FX_COL_SACREDHALO   ; 0xE70C9A, Concentration
Global Const $FX_COL_ORIG_CYAN      = $FX_COL_ILLUM_RAY    ; 0x00FFFF
Global Const $FX_COL_ORIG_LEARN_TXT = $FX_COL_DONE         ; Const.LEARN_TXT_COLOR
Global Const $FX_COL_ORIG_HEAL_TXT  = $FX_COL_SHINE        ; Const.HEAL_TXT_COLOR
Global Const $FX_COL_ORIG_GOLD      = $FX_COL_NOVA         ; 0xFFD900
Global Const $FX_COL_ORIG_YELLOW    = $FX_COL_RAINDOTS     ; 0xFFFF00
Global Const $FX_COL_ORIG_PURE_RED  = $FX_COL_DOTSEXPL     ; 0xFF0000, Apprentissage avance
Global Const $FX_COL_ORIG_ELASTIC   = $FX_COL_ROW          ; 0xFFBF00, Elastique meurtrier
Global Const $FX_COL_ORIG_STONE     = $FX_COL_PROJOBJECT   ; 0xB3B9CE, Lance-pierre et avion
Global Const $FX_COL_ORIG_THUMBTACK = $FX_COL_ITEMRAIN     ; 0xD9CEB9, Punaises
Global Const $FX_COL_ORIG_DONE_BLAST = $FX_COL_EXPLOSION   ; 0xFFAD33, doneAnim (l. 4639)
Global Const $FX_COL_ORIG_RESIST_ORANGE = $FX_COL_ORIG_TAUNT_ORANGE ; 0xFF9300, wordEvent(s, Tx.Resist)
Global Const $FX_COL_ORIG_ANGRY_CLOUD = $FX_COL_CLOUD      ; 0x111317, L_AddState Enerve (l. 5527)
Global Const $FX_COL_ORIG_SHINE_MC  = $FX_COL_SHINEMC      ; 0xFFC600, setLife (l. 4930)

; Nombre TOTAL de couleurs de base : les quatre selectionnables plus les couleurs source.
; C'est le pas de la palette depliee (cf. Palette_Slot), pas $CFG_PALETTE_COUNT - qui ne
; compte que ce que la touche num + fait defiler.
Global Const $CFG_PALETTE_BASES = 98

; Les couleurs de Const.hx que le jeu passe a plusieurs effets, nommees ici comme
; la-bas : une couleur partagee doit se lire partagee.
Global Const $CFG_TS_HEAL_COLOR  = 0xE32857        ; Const.HEAL_TXT_COLOR
Global Const $CFG_TS_LEARN_COLOR = 0x5999D9        ; Const.LEARN_TXT_COLOR
Global Const $CFG_TS_AP_COLOR    = 0xEF9F85        ; Const.AP_TXT_COLOR
Global Const $CFG_TS_ATK_COLOR   = 0xFF6000        ; Const.ATK_TXT_COLOR
Global Const $CFG_TS_DMG_COLOR   = 0xEE1111        ; Const.DMG_TXT_COLOR
Global Const $CFG_TS_BASE_COLOR  = 0xD9DDEA        ; Const.BASE_TXT_COLOR

; Le "col" de Fx.hx, tel que l'appelant le passerait. Tout le reste en derive.
; Les QUATRE PREMIERES sont les teintes selectionnables ; les suivantes sont les couleurs
; source, dans l'ordre exact des $FX_COL_* ci-dessus.
Global $g_aPaletteBase[$CFG_PALETTE_BASES] = [ _
		0xFFFFFF, 0x4C9BFF, 0xFF7A1E, 0x7CFF3D, _
		0xFFAD33, 0xFFFFFF, 0xFFFFFF, 0xFFFFFF, 0xE9E7DC, 0xFFFFFF, 0x00FFFF, 0x00FFFF, _
		0xFFDF00, $CFG_TS_HEAL_COLOR, 0xFFC600, 0x00FFFF, 0xFFFFFF, 0x8080FF, 0xFF6600, _
		0xE3DEDB, 0xB0D12C, 0x62B0FF, 0x111317, 0xA2DEF0, 0x00BFFF, 0xFFFFFF, 0xFFFFFF, _
		0xFFFFFF, 0xFFFFFF, 0xFFFFFF, 0xFFFFFF, 0xE70C9A, 0xFFFFFF, $CFG_TS_LEARN_COLOR, _
		$CFG_TS_AP_COLOR, 0xFFBF00, 0xFFDF00, 0xFFAC00, 0xFFFF00, 0xAD9D92, 0xFF0000, _
		0xFFFF00, 0xFFFF00, 0x00C6FF, 0xD9CEB9, 0xFFAE40, 0xFFAC00, 0xFFAC00, 0xFFFFFF, _
		0xB3C0CE, 0xCED6E3, 0x5F7B28, 0xFFD900, 0xFF9F35, 0xFFFFFF, 0xFFFFFF, 0xDB2456, _
		$CFG_TS_LEARN_COLOR, 0xFFFFFF, 0xB3B9CE, 0x93B54A, 0xFFD900, 0xFFD900, _
		0x00FCFC, 0xF9283A, 0x000000, $CFG_TS_HEAL_COLOR, _
		0x10EFEA, 0x8080C0, 0x70DF00, 0xFF8000, 0xFF6C00, 0xFA2B05, 0x0393FC, 0xA99EDA, _
		$CFG_TS_ATK_COLOR, $CFG_TS_DMG_COLOR, $CFG_TS_BASE_COLOR, _
		0x9EADC7, 0x54B87E, 0xFE5301, 0xE36A6A, 0x3C0000, 0xFFB300, _
		0x60FF00, _
		0xD70000, 0xEAE8DF, 0xC0C0C0, 0x535353, 0xFF9300, 0x8AB53C, 0xE5E5E5, _
		0xACFF00, 0x0AD2F5, _
		0xDE0748, 0x53A6AC, 0x80FF00, _
		0xE2E2E2]

Global Const $CFG_PALETTE_SLOTS = $CFG_PALETTE_BASES * $CFG_PALETTE_VARIANTS

; Remplis par Utils_BuildPalette() au demarrage. Indexes par slot, pas par couleur.
Global $g_aPaletteCore[$CFG_PALETTE_SLOTS]
Global $g_aPaletteGlow[$CFG_PALETTE_SLOTS]
; True pour les slots dont la couleur de base est $FX_COL_ATTACK_BLACK, quelle que soit la
; variante : l'emission les detourne vers la couche sombre. Une table plutot qu'un Mod par
; cercle, parce qu'elle est lue dans la boucle chaude.
Global $g_abPaletteDark[$CFG_PALETTE_SLOTS]

; -------------------------------------------------------------------------------------
;  CONSTANTES TECHNIQUES
; -------------------------------------------------------------------------------------
Global Const $UTIL_PI      = 3.1415926535897932
Global Const $UTIL_TWO_PI  = 6.2831853071795865

; Deux facteurs degres -> radians, et ils ne sont pas interchangeables.
;
;   $UTIL_DEG_TO_RAD : la conversion EXACTE. A utiliser partout ou le Haxe manipule
;   une valeur que Flash interprete lui-meme en degres - p.rotation et p.dr, les deux
;   proprietes du Sprite. La conversion est faite A L'APPEL (le moteur ne travaille
;   qu'en radians, cf. Particle_Spawn), jamais par frame.
;
;   $UTIL_LIB_RAD : le facteur de Lib.rad() cote Haxe, qui vaut 3.1416/180 et non
;   PI/180 (datas/libs-haxe2/mt/deepnight/Lib.hx:268). A utiliser SEULEMENT la ou le
;   source appelle rad() lui-meme - donc sur les angles de direction, pas sur les
;   rotations. L'ecart est de 0.005 % : il est conserve par principe de fidelite, pas
;   parce qu'il se verrait. Fx.surprise utilise LES DEUX, sur le meme angle.
Global Const $UTIL_DEG_TO_RAD = $UTIL_PI / 180
Global Const $UTIL_LIB_RAD    = 3.1416 / 180

; Formats de pixel GDI+ (redefinis localement : aucune dependance de version d'UDF)
Global Const $PXF_32PARGB  = 0x000E200B            ; 32bpp premultiplie (chemin rapide)
Global Const $PXF_32ARGB   = 0x0026200A            ; 32bpp non premultiplie
Global Const $PXF_32RGB    = 0x00022009            ; 32bpp sans canal alpha

; Raster operations GDI
Global Const $ROP_SRCCOPY   = 0x00CC0020           ; dst = src
Global Const $ROP_SRCPAINT  = 0x00EE0086           ; dst = dst OR src  (blend additif)
Global Const $ROP_BLACKNESS = 0x00000042           ; dst = 0 (effacement pur, sans source)
Global Const $STRETCH_COLORONCOLOR = 3             ; agrandissement : duplication de pixels
; $STRETCH_HALFTONE (= 4, reduction avec moyenne des pixels sources) est deja
; fourni par APIGdiConstants.au3, inclus via GDIPlus.au3 : on ne le redeclare pas.

; -------------------------------------------------------------------------------------
;  LAYER : DIB section 32bpp + memory DC + Graphics GDI+
;
;  POURQUOI CETTE STRUCTURE, ET POURQUOI TOUTE MISE A L'ECHELLE PASSE PAR GDI
;  --------------------------------------------------------------------------
;  Mesures faites sur la machine de dev avec le banc scratchpad/bcomp*.au3 :
;
;      GDI+  DrawImageRect avec changement d'echelle .......... ~21 ms  (!)
;            (identique quelle que soit la taille source ou destination :
;             bilineaire, HighQuality, LowQuality, PixelOffset, SourceCopy...
;             tous les reglages testes restent entre 7 et 22 ms)
;      GDI+  DrawImageRect SANS changement d'echelle .......... ~0.34 ms
;      GDI   StretchBlt (reduction ou agrandissement) ......... ~0.56 ms
;      GDI   BitBlt plein ecran 1:1 .......................... ~0.19 ms
;
;  Autrement dit le redimensionnement logiciel de GDI+ est inutilisable dans une
;  boucle a 200 fps : une seule passe consomme quatre fois le budget d'une frame.
;  Toute la chaine de glow est donc batie sur des DIB sections blittees par GDI.
;
;  Un layer expose les DEUX faces de la meme memoire :
;    - un memory DC, pour les blits GDI (StretchBlt / BitBlt, chemin rapide) ;
;    - un Graphics GDI+ cree sur ce meme DC, pour le dessin vectoriel (les
;      rectangles des particules, le texte du HUD).
;  Zero copie intermediaire entre les deux.
;
;  biHeight negatif = DIB top-down : premiere ligne en tete de buffer, stride
;  positif, compatible avec un acces pixel direct ulterieur.
; -------------------------------------------------------------------------------------
Global Const $LYR_DC     = 0                       ; memory DC
Global Const $LYR_BITMAP = 1                       ; HBITMAP de la DIB section
Global Const $LYR_OLDBMP = 2                       ; bitmap d'origine du DC
Global Const $LYR_BITS   = 3                       ; pointeur sur les pixels
Global Const $LYR_GFX    = 4                       ; Graphics GDI+ sur le DC
Global Const $LYR_W      = 5
Global Const $LYR_H      = 6
; Bitmap GDI+ cartographie sur LES MEMES pixels que la DIB. Permet d'utiliser le
; layer comme SOURCE d'un DrawImage GDI+ (donc avec un filtrage de qualite) sans
; aucune copie. Declare en 32bppRGB et non PARGB : un Graphics cree sur un HDC
; n'entretient pas le canal alpha, le lire comme premultiplie donnerait du vide.
Global Const $LYR_GPBMP  = 7
Global Const $LYR_SIZE   = 8

; Les virtual keys du programme de demonstration ont ete retirees a la
; vendorisation (US #787) : elles n'etaient lues que par sa boucle d'entrees, et
; le jeu declare deja les siennes ($VK_*, Input_IsKeyDown).

; PeekMessage : PM_REMOVE
Global Const $PM_REMOVE_ = 1

; -------------------------------------------------------------------------------------
;  ETAT INTERNE UTILS
; -------------------------------------------------------------------------------------
Global $g_hNtDll  = -1
Global $g_hGdi32  = -1
Global $g_hUser32 = -1
Global $g_hGdiPlus = -1
Global $g_hWinmm  = -1
Global $g_bTimerPeriodSet = False

Global $g_aGfxDisposers[32]
Global $g_iDisposerCount = 0

Global $g_tKeyState = DllStructCreate("byte[256]")

; Tampon MSG pour PeekMessage/DispatchMessage. On ne lit jamais ses champs :
; un bloc d'octets surdimensionne evite toute question d'alignement 32/64 bits.
Global $g_tMsg = DllStructCreate("byte[64]")
Global $g_tPoint = DllStructCreate("long X;long Y")

; =====================================================================================
;  CYCLE DE VIE
; =====================================================================================

; Ouvre les DLL utilisees dans le chemin chaud (evite une resolution par appel).
Func Utils_Startup()
	$g_hNtDll   = DllOpen("ntdll.dll")
	$g_hGdi32   = DllOpen("gdi32.dll")
	$g_hUser32  = DllOpen("user32.dll")
	$g_hGdiPlus = DllOpen("gdiplus.dll")
	$g_hWinmm   = DllOpen("winmm.dll")

	; RESOLUTION DE L'HORLOGE SYSTEME - indispensable pour cadencer a 200 fps.
	;
	; Par defaut le timer systeme tique toutes les ~15.6 ms. TOUTE attente, y
	; compris NtDelayExecution, est arrondie au tic suivant : demander 1.5 ms de
	; sommeil endort en realite ~15.6 ms. Symptome mesure avant ce correctif :
	; 71 fps a vide alors que la frame ne coutait que 3.5 ms de travail reel.
	;
	; timeBeginPeriod(1) ramene le tic a 1 ms pour tout le processus. A rendre
	; imperativement par timeEndPeriod(1) a l'arret : c'est un reglage global.
	DllCall($g_hWinmm, "uint", "timeBeginPeriod", "uint", 1)
	$g_bTimerPeriodSet = True

	Utils_BuildGlowAlphaLut()
	Utils_BuildPalette()

	SRandom(@SEC * 1000 + @MSEC)
EndFunc   ;==>Utils_Startup

; Remplit $g_aiGlowAlphaLut avec 1 - (1 - a/255) ^ $CFG_GLOW_PASSES.
; Voir le pave "GAIN D'ALPHA DU GLOW" pour le pourquoi de cette courbe.
; L'exposant etant flottant, la puissance passe par Exp/Log ; a = 255 donne
; Log(0) et est donc traite a part.
Func Utils_BuildGlowAlphaLut()
	Local $fN = $CFG_GLOW_PASSES
	If $fN < 1 Then $fN = 1
	$g_aiGlowAlphaLut[0] = 0
	$g_aiGlowAlphaLut[255] = 255
	For $a = 1 To 254
		Local $fRest = 1 - $a / 255                ; strictement dans ]0,1[
		Local $fOut = 1 - Exp($fN * Log($fRest))
		Local $i = Int($fOut * 255 + 0.5)
		If $i > 255 Then $i = 255
		$g_aiGlowAlphaLut[$a] = $i
	Next
EndFunc   ;==>Utils_BuildGlowAlphaLut

; =====================================================================================
;  COULEUR - portage de mt.deepnight.Color
;
;  Trois fonctions de Color.hx sont demandees par les effets portes :
;      Color.lighten(c, ratio)        interpolation lineaire vers le blanc
;      Color.saturationInt(c, delta)  saturation +delta (ADDITIF, pas un reglage)
;      Color.brightnessInt(c, delta)  luminosite +delta, avec desaturation au plafond
;
;  ATTENTION AU MODELE DE COULEUR. Color.rgbToHsl / hslToRgb s'appellent "HSL" mais
;  implementent du HSV : la clarte vaut max(r,g,b) et la saturation delta/max, ce qui
;  est la definition de HSV, pas celle de HSL (ou l = (max+min)/2 et s = delta/(1-|2l-1|)).
;  Les deux modeles ne donnent PAS le meme resultat : sur 0xFF7A1E, HSV donne
;  l = 1.0 / s = 0.882 la ou HSL donnerait l = 0.55 / s = 1.0. Reimplementer le
;  "vrai" HSL decalerait toutes les couleurs derivees. On reste donc sur la
;  transcription litterale, en gardant le vocabulaire du source.
;
;  Aucune de ces fonctions n'a sa place dans un chemin chaud : elles ne servent qu'a
;  Utils_BuildPalette(), une fois au demarrage.
; =====================================================================================

; Color.rgbToHsl(intToRgb(c)). Les trois sorties sont dans [0,1].
Func Utils_ColorToHsl($iRgb, ByRef $fH, ByRef $fS, ByRef $fL)
	$fH = 0
	$fS = 0
	$fL = 0

	Local $fR = BitAND(BitShift($iRgb, 16), 0xFF) / 255
	Local $fG = BitAND(BitShift($iRgb, 8), 0xFF) / 255
	Local $fB = BitAND($iRgb, 0xFF) / 255

	Local $fMin = $fR
	If $fG < $fMin Then $fMin = $fG
	If $fB < $fMin Then $fMin = $fB
	Local $fMax = $fR
	If $fG > $fMax Then $fMax = $fG
	If $fB > $fMax Then $fMax = $fB

	Local $fDelta = $fMax - $fMin
	$fL = $fMax
	If $fDelta = 0 Then Return                     ; gris : teinte INDEFINIE, donc 0

	$fS = $fDelta / $fMax
	Local $fDr = (($fMax - $fR) / 6 + $fDelta / 2) / $fDelta
	Local $fDg = (($fMax - $fG) / 6 + $fDelta / 2) / $fDelta
	Local $fDb = (($fMax - $fB) / 6 + $fDelta / 2) / $fDelta

	If $fR = $fMax Then
		$fH = $fDb - $fDg
	ElseIf $fG = $fMax Then
		$fH = 1 / 3 + $fDr - $fDb
	ElseIf $fB = $fMax Then
		$fH = 2 / 3 + $fDg - $fDr
	EndIf
	If $fH < 0 Then $fH += 1
	If $fH > 1 Then $fH -= 1
EndFunc   ;==>Utils_ColorToHsl

; Color.rgbToInt(hslToRgb(hsl)). Math.floor(h) devient Int() : h est toujours >= 0.
Func Utils_HslToColor($fH, $fS, $fL)
	Local $fR = 0, $fG = 0, $fB = 0

	If $fS = 0 Then
		Local $iGray = Utils_Round($fL * 255)
		Return $iGray * 0x10000 + $iGray * 0x100 + $iGray
	EndIf

	Local $fHx = $fH * 6
	Local $iI = Int($fHx)
	Local $fFrac = $fHx - $iI
	Local $fC1 = $fL * (1 - $fS)
	Local $fC2 = $fL * (1 - $fS * $fFrac)
	Local $fC3 = $fL * (1 - $fS * (1 - $fFrac))

	Switch $iI
		Case 0
			$fR = $fL
			$fG = $fC3
			$fB = $fC1
		Case 1
			$fR = $fC2
			$fG = $fL
			$fB = $fC1
		Case 2
			$fR = $fC1
			$fG = $fL
			$fB = $fC3
		Case 3
			$fR = $fC1
			$fG = $fC2
			$fB = $fL
		Case 4
			$fR = $fC3
			$fG = $fC1
			$fB = $fL
		Case Else
			$fR = $fL
			$fG = $fC1
			$fB = $fC2
	EndSwitch

	Return Utils_Round($fR * 255) * 0x10000 + Utils_Round($fG * 255) * 0x100 + Utils_Round($fB * 255)
EndFunc   ;==>Utils_HslToColor

; Color.saturationInt(c, delta) : la saturation est AUGMENTEE de delta, borne a [0,1].
;
; ECART VOULU AVEC LE HAXE - saturer un GRIS ne fait rien ici.
; Color.rgbToHsl laisse h = 0 quand max = min, non pas parce que la couleur est rouge
; mais parce que sa teinte est INDEFINIE. Le Haxe sature quand meme, et sort donc du
; rose a partir du blanc (0xFFFFFF -> 0xFF8080). Le jeu ne passe jamais de gris a
; godLight ni a illuminate, alors que la palette du moteur en contient un
; ($PAL_WHITE) : reproduire le rose ferait sortir un halo rose du reglage "halo
; blanc", et surtout un halo dont les canaux ne sont plus egaux - ce que la
; composition en OU bit a bit du glow ne sait pas porter sans franges de couleur
; (cf. Blur_ComposeSmooth). Un gris n'a pas de teinte a saturer : on le rend tel quel.
Func Utils_ColorSaturation($iRgb, $fDelta)
	Local $iR = BitAND(BitShift($iRgb, 16), 0xFF)
	Local $iG = BitAND(BitShift($iRgb, 8), 0xFF)
	Local $iB = BitAND($iRgb, 0xFF)
	If $iR = $iG And $iG = $iB Then Return $iRgb

	Local $fH = 0, $fS = 0, $fL = 0
	Utils_ColorToHsl($iRgb, $fH, $fS, $fL)
	$fS += $fDelta
	If $fS > 1 Then $fS = 1
	If $fS < 0 Then $fS = 0
	Return Utils_HslToColor($fH, $fS, $fL)
EndFunc   ;==>Utils_ColorSaturation

; Color.brightnessInt(c, delta). Asymetrique : en assombrissant on ne touche que la
; clarte, mais en eclaircissant, ce qui depasse 1 est reporte en DESATURATION - c'est
; ce qui fait tendre vers le blanc plutot que de plafonner sur une couleur saturee.
Func Utils_ColorBrightness($iRgb, $fDelta)
	Local $fH = 0, $fS = 0, $fL = 0
	Utils_ColorToHsl($iRgb, $fH, $fS, $fL)
	If $fDelta < 0 Then
		$fL += $fDelta
		If $fL < 0 Then $fL = 0
	Else
		Local $fRoom = 1 - $fL
		If $fRoom > $fDelta Then
			$fL += $fDelta
		Else
			$fL = 1
			$fS -= $fDelta - $fRoom
			If $fS < 0 Then $fS = 0
		EndIf
	EndIf
	Return Utils_HslToColor($fH, $fS, $fL)
EndFunc   ;==>Utils_ColorBrightness

; Color.lighten(c, ratio) : interpolation lineaire vers le blanc, canal par canal.
; Aucun passage par HSL, et Std.int TRONQUE (pas d'arrondi) - conserve tel quel.
Func Utils_ColorLighten($iRgb, $fRatio)
	If $fRatio < 0 Then $fRatio = 0
	If $fRatio > 1 Then $fRatio = 1
	Local $iR = BitAND(BitShift($iRgb, 16), 0xFF)
	Local $iG = BitAND(BitShift($iRgb, 8), 0xFF)
	Local $iB = BitAND($iRgb, 0xFF)
	$iR = Int($iR + (255 - $iR) * $fRatio)
	$iG = Int($iG + (255 - $iG) * $fRatio)
	$iB = Int($iB + (255 - $iB) * $fRatio)
	Return $iR * 0x10000 + $iG * 0x100 + $iB
EndFunc   ;==>Utils_ColorLighten

; =====================================================================================
;  PALETTE DEPLIEE
;  Cf. le pave "VARIANTES" au-dessus de $CFG_PALETTE_COUNT.
; =====================================================================================

; Index de palette d'une (variante, couleur de base). Le pas est $CFG_PALETTE_BASES et non
; $CFG_PALETTE_COUNT : la liste des couleurs de base porte les quatre teintes
; selectionnables ET la couleur source de chaque effet (cf. le pave "COULEUR SOURCE").
Func Palette_Slot($iVariant, $iColor)
	Return $iVariant * $CFG_PALETTE_BASES + $iColor
EndFunc   ;==>Palette_Slot

; Variante portee par un slot (pour reteinter sans la perdre).
Func Palette_Variant($iSlot)
	Return Int($iSlot / $CFG_PALETTE_BASES)
EndFunc   ;==>Palette_Variant

; Calcule les $CFG_PALETTE_SLOTS couples (coeur, halo) a partir des couleurs de base.
; Appele une fois par Utils_Startup : c'est le seul endroit ou tourne le code HSL.
;
; LA BOUCLE COUVRE TOUTES LES COULEURS DE BASE, y compris les couleurs source des effets :
; une teinte selectionnable et une couleur source se derivent par les memes formules, il
; n'y a donc qu'un seul chemin de cuisson. Le surcout est celui d'un demarrage - quelques
; centaines de conversions HSL de plus, une fois - contre un second jeu de formules a
; maintenir en parallele.
Func Utils_BuildPalette()
	For $i = 0 To $CFG_PALETTE_BASES - 1
		Local $iCol = $g_aPaletteBase[$i]

		; STANDARD : le modele de Fx.explosion - coeur blanc, halo teinte.
		Local $iSlot = Palette_Slot($PAL_VAR_STANDARD, $i)
		$g_aPaletteCore[$iSlot] = 0xFFFFFF
		$g_aPaletteGlow[$iSlot] = $iCol

		; SPARKS : drawBox(1,1,color) porte "col", GlowFilter porte col assombri.
		$iSlot = Palette_Slot($PAL_VAR_SPARKS, $i)
		$g_aPaletteCore[$iSlot] = $iCol
		$g_aPaletteGlow[$iSlot] = Utils_ColorBrightness($iCol, $CFG_SPARKS_DARKEN)

		; godLight et illuminate commencent tous deux par saturationInt(col, 0.5).
		Local $iSoft = Utils_ColorSaturation($iCol, $CFG_GODLIGHT_SATURATION)

		; GODLIGHT : les traits 20x1. Leur seul filtre est un BlurFilter, sans teinte
		; propre : le halo est le trait floute, donc la MEME couleur.
		$iSlot = Palette_Slot($PAL_VAR_GODLIGHT, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorLighten($iSoft, $CFG_GODLIGHT_LIGHTEN)
		$g_aPaletteGlow[$iSlot] = $g_aPaletteCore[$iSlot]

		; ILLUM_DOT : les poussieres 1x1 d'illuminate, et les points d'objectShine et
		; de shine, qui suivent la meme formule. Point plus clair (0.9) que son propre
		; halo (0.3), a l'inverse de toutes les autres variantes sauf SHINE_MC.
		$iSlot = Palette_Slot($PAL_VAR_ILLUM_DOT, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorLighten($iSoft, $CFG_ILLUM_DOT_LIGHTEN)
		$g_aPaletteGlow[$iSlot] = Utils_ColorLighten($iSoft, $CFG_ILLUM_DOT_GLOW_LIGHTEN)

		; SHINE_MC : les points de shineMC. Boite a peine eclaircie (0.3) sous un halo
		; qui porte la couleur saturee NUE - le seul cas ou le coeur est le plus sombre
		; des deux.
		$iSlot = Palette_Slot($PAL_VAR_SHINE_MC, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorLighten($iSoft, $CFG_SHINEMC_LIGHTEN)
		$g_aPaletteGlow[$iSlot] = $iSoft

		; COL_SMOKE et BUFF : couleurs FIXES du source, aucune derivee de $iCol. Les
		; quatre entrees de ces deux variantes sont donc identiques - c'est voulu, et
		; c'est ce qui fait que la touche num + ne repeint ni la fumee de column ni les
		; etincelles de buff (leur couleur est cablee dans Fx.hx).
		$iSlot = Palette_Slot($PAL_VAR_COL_SMOKE, $i)
		$g_aPaletteCore[$iSlot] = $CFG_COLUMN_SMOKE_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_COLUMN_SMOKE_COLOR

		$iSlot = Palette_Slot($PAL_VAR_BUFF, $i)
		$g_aPaletteCore[$iSlot] = $CFG_BUFF_CORE_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_BUFF_GLOW_COLOR

		; COL_FIRE : les traits de feu de column. col NU dans la boite (aucun
		; saturationInt, contrairement a la famille godLight / shine) et son halo
		; simplement eclairci.
		$iSlot = Palette_Slot($PAL_VAR_COL_FIRE, $i)
		$g_aPaletteCore[$iSlot] = $iCol
		$g_aPaletteGlow[$iSlot] = Utils_ColorLighten($iCol, $CFG_COLUMN_FIRE_LIGHTEN)

		; SURPRISE : la variante la plus simple - la boite et le GlowFilter portent
		; exactement col. Partagee par surprise, risingDots, rainLines, charge, la
		; colonne de chargeGround, scooterSmoke et cloud.
		$iSlot = Palette_Slot($PAL_VAR_SURPRISE, $i)
		$g_aPaletteCore[$iSlot] = $iCol
		$g_aPaletteGlow[$iSlot] = $iCol

		; DUST : couleur FIXE du source, comme COL_SMOKE et BUFF - les quatre entrees
		; sont identiques et la touche num + ne repeint pas la poussiere.
		$iSlot = Palette_Slot($PAL_VAR_DUST, $i)
		$g_aPaletteCore[$iSlot] = $CFG_DUSTGROUND_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_DUSTGROUND_COLOR

		; CHARGE_GND : l'anneau au sol de chargeGround. Le Haxe assombrit col de 0.4 en
		; HSL et passe le resultat a la fois a la boite et au GlowFilter.
		$iSlot = Palette_Slot($PAL_VAR_CHARGE_GND, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorBrightness($iCol, $CFG_CHARGEGROUND_DARKEN)
		$g_aPaletteGlow[$iSlot] = $g_aPaletteCore[$iSlot]

		; SNOW, BOMB et STREET_SNOW : trois couleurs FIXES du source, sur des effets qui
		; ne posent AUCUN filtre. Le halo n'existe pas dans Fx.hx ; il est ici egal a la
		; boite faute de pouvoir couper le glow par effet (il est global). Les quatre
		; entrees de chaque variante sont identiques, comme COL_SMOKE, BUFF et DUST : la
		; touche num + ne repeint ni la neige ni les etincelles de bombe.
		$iSlot = Palette_Slot($PAL_VAR_SNOW, $i)
		$g_aPaletteCore[$iSlot] = $CFG_BACKSNOW_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_BACKSNOW_COLOR

		$iSlot = Palette_Slot($PAL_VAR_BOMB, $i)
		$g_aPaletteCore[$iSlot] = $CFG_BOMBPARTS_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_BOMBPARTS_COLOR

		$iSlot = Palette_Slot($PAL_VAR_STREET_SNOW, $i)
		$g_aPaletteCore[$iSlot] = $CFG_STREETSNOW_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_STREETSNOW_COLOR

		; FURN : deux couleurs FIXES et DIFFERENTES, comme BUFF - la boite est le cyan pur
		; du source, le GlowFilter un bleu plus soutenu.
		$iSlot = Palette_Slot($PAL_VAR_FURN, $i)
		$g_aPaletteCore[$iSlot] = $CFG_FURNCOLOR_CORE_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_FURNCOLOR_GLOW_COLOR

		; SEAT : le meme cyan que le coeur de FURN, mais son halo le reprend tel quel -
		; d'ou une variante distincte et non un partage.
		$iSlot = Palette_Slot($PAL_VAR_SEAT, $i)
		$g_aPaletteCore[$iSlot] = $CFG_SEAT_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_SEAT_COLOR

		; GRADE : le champ de texte est blanc (tf.textColor) sous un halo orange cable.
		; Deux couleurs FIXES et differentes, comme BUFF et FURN - grade n'a pas de
		; parametre col, la touche num + ne repeint donc pas son texte.
		$iSlot = Palette_Slot($PAL_VAR_GRADE, $i)
		$g_aPaletteCore[$iSlot] = $CFG_GRADE_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_GRADE_GLOW_COLOR

		; XP : meme regime que GRADE - deux couleurs FIXES, xp n'a pas de parametre col.
		; Sur ses TROIS GlowFilter, le premier de la liste est le seul cuit dans le cache.
		$iSlot = Palette_Slot($PAL_VAR_XP, $i)
		$g_aPaletteCore[$iSlot] = $CFG_XP_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_XP_GLOW_COLOR

		; WORD_EVENT : le premier effet de TEXTE dont la couleur soit un parametre. Le champ
		; porte col nu, son unique GlowFilter le meme col ramene a 20 % de sa luminosite.
		; Les quatre entrees sont donc distinctes, et la touche num + repeint ce texte.
		$iSlot = Palette_Slot($PAL_VAR_WORD_EVENT, $i)
		$g_aPaletteCore[$iSlot] = $iCol
		$g_aPaletteGlow[$iSlot] = Utils_ColorBrightness($iCol, $CFG_WORDEVENT_DARKEN)

		; ATTN_UP et ATTN_DOWN : les deux sens de la fleche d'attention. Couleurs FIXES du
		; source (raise ? 0x80FF00 : 0xD83027), et un halo NOIR - qui n'ecrit rien en
		; composition additive, ce qui est exactement le rendu du SWF sur fond sombre.
		$iSlot = Palette_Slot($PAL_VAR_ATTN_UP, $i)
		$g_aPaletteCore[$iSlot] = $CFG_ATTENTION_UP_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_ATTENTION_GLOW_COLOR

		$iSlot = Palette_Slot($PAL_VAR_ATTN_DOWN, $i)
		$g_aPaletteCore[$iSlot] = $CFG_ATTENTION_DOWN_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_ATTENTION_GLOW_COLOR

		; WATER_SHINE : les traits de waterShine et de divineDoor, dont la formule de
		; couleur est identique - boite eclaircie de 0.7 sur la couleur saturee, halo qui
		; reprend cette couleur saturee NUE. Le saturationInt est le meme 0.5 que celui de
		; la famille godLight, mais il est reecrit ici depuis les constantes de l'effet :
		; deux effets qui tombent d'accord ne sont pas un effet qui depend de l'autre.
		$iSlot = Palette_Slot($PAL_VAR_WATER_SHINE, $i)
		Local $iWater = Utils_ColorSaturation($iCol, $CFG_WATERSHINE_SATURATION)
		$g_aPaletteCore[$iSlot] = Utils_ColorLighten($iWater, $CFG_WATERSHINE_LIGHTEN)
		$g_aPaletteGlow[$iSlot] = $iWater

		; DONE_RAY : les barres verticales de la lumiere divine de done. Boite eclaircie
		; de 0.4, halo col NU - aucun saturationInt, comme COL_FIRE.
		$iSlot = Palette_Slot($PAL_VAR_DONE_RAY, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorLighten($iCol, $CFG_DONE_RAY_LIGHTEN)
		$g_aPaletteGlow[$iSlot] = $iCol

		; ORB_SURFACE : la couleur de soin FIXE de Const.hx, que le capBrightnessInt du
		; source laisse intacte (cf. le pave ORB). Les quatre entrees sont identiques,
		; comme COL_SMOKE, BUFF et DUST : la touche num + ne repeint pas cette goutte.
		$iSlot = Palette_Slot($PAL_VAR_ORB_SURFACE, $i)
		$g_aPaletteCore[$iSlot] = $CFG_ORB_SURF_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_ORB_SURF_COLOR

		; BIGTEXT et BIGTEXT_SHADOW : les trois couches de la banniere. Le champ porte col
		; NU, son GlowFilter le meme col a 40 % de sa luminosite, et son DropShadowFilter a
		; 70 % - deux derivees differentes dans le meme effet, donc deux variantes, comme
		; illuminate. Le halo de la seconde n'est jamais lu : l'ombre est un blit unique.
		$iSlot = Palette_Slot($PAL_VAR_BIGTEXT, $i)
		$g_aPaletteCore[$iSlot] = $iCol
		$g_aPaletteGlow[$iSlot] = Utils_ColorBrightness($iCol, $CFG_BIGTEXT_GLOW_DARKEN)

		$iSlot = Palette_Slot($PAL_VAR_BIGTEXT_SHADOW, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorBrightness($iCol, $CFG_BIGTEXT_SHADOW_DARKEN)
		$g_aPaletteGlow[$iSlot] = $g_aPaletteCore[$iSlot]

		; MOVEFB : le violet CABLE de moveFeedBack, sur son lineStyle et rien d'autre.
		; L'effet n'a pas de parametre col et ne pose aucun filtre : les quatre entrees
		; sont identiques et le halo reprend la couleur du trait, comme SNOW, BOMB et
		; STREET_SNOW. La touche num + ne repeint pas cet anneau.
		$iSlot = Palette_Slot($PAL_VAR_MOVEFB, $i)
		$g_aPaletteCore[$iSlot] = $CFG_MOVEFB_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_MOVEFB_COLOR

		; PAPERS : la SEULE variante dont $i ne soit pas une couleur mais une NUANCE. Le
		; source assombrit son blanc casse de rnd(0,0.3) PAR FEUILLE ; les quatre entrees
		; portent donc 0 %, 10 %, 20 % et 30 % du meme brightnessInt, et l'emetteur en tire
		; une au lieu de resoudre la couleur courante. Halo = coeur : papers ne pose aucun
		; filtre, et la touche num + ne le repeint pas.
		; L'index est ici une NUANCE et non une couleur : seules les quatre premieres
		; entrees en portent une, l'emetteur ne tire que dans celles-la (cf. le pave
		; PAPERS). Les couleurs source, qui occupent la suite de la liste, retombent
		; toutes sur la nuance 0 - papers n'a pas de parametre col, il n'en a pas.
		Local $iNuance = $i
		If $iNuance >= $CFG_PALETTE_COUNT Then $iNuance = 0
		$iSlot = Palette_Slot($PAL_VAR_PAPERS, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorBrightness($CFG_PAPERS_COLOR, _
				$CFG_PAPERS_DARKEN_STEP * $iNuance)
		$g_aPaletteGlow[$iSlot] = $g_aPaletteCore[$iSlot]

		; BOMB_DISC : les disques de bomb. Coeur BLANC PUR et halo orange, tous deux CABLES
		; dans le source - deux couleurs fixes et differentes, comme BUFF, FURN et GRADE.
		; Distincte de BOMB (les etincelles de bombParts), qui est un jaune pale des deux
		; cotes. La touche num + ne repeint ni l'une ni l'autre.
		$iSlot = Palette_Slot($PAL_VAR_BOMB_DISC, $i)
		$g_aPaletteCore[$iSlot] = $CFG_BOMB_CORE_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_BOMB_GLOW_COLOR

		; HIT : l'anneau d'impact. Le lineStyle porte brightnessInt(col, 0.6) et le
		; GlowFilter porte col NU - la derivee est sur le TRAIT, pas sur le halo. C'est
		; l'inverse de DONE_RAY, qui eclaircit sa boite en laissant le halo brut.
		$iSlot = Palette_Slot($PAL_VAR_HIT, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorBrightness($iCol, $CFG_HIT_CORE_BRIGHT)
		$g_aPaletteGlow[$iSlot] = $iCol

		; DUSTCEIL : la poussiere du plafond. 0xC0C0C0 cable des deux cotes (la boite le
		; porte, le BlurFilter n'a pas de teinte). Les quatre entrees sont identiques, la
		; touche num + ne la repeint donc pas - comme DUST et STREET_SNOW.
		$iSlot = Palette_Slot($PAL_VAR_DUSTCEIL, $i)
		$g_aPaletteCore[$iSlot] = $CFG_DUSTCEIL_COLOR
		$g_aPaletteGlow[$iSlot] = $CFG_DUSTCEIL_COLOR

		; PROJ : la famille projectile. Le lineStyle... non, la BOITE porte
		; lighten(col, 0.5) et le GlowFilter porte col NU. Exactement le partage de
		; DONE_RAY (derivee sur la boite, halo brut), a un ratio pres - et un ratio
		; different est une variante different, une entree de palette ne portant qu'une
		; couleur cuite.
		$iSlot = Palette_Slot($PAL_VAR_PROJ, $i)
		$g_aPaletteCore[$iSlot] = Utils_ColorLighten($iCol, $CFG_PROJ_LIGHTEN)
		$g_aPaletteGlow[$iSlot] = $iCol

		; PROJ_OBJ : les deux lancers en cloche. Boite col NU - aucune derivee, contrairement
		; a PROJ - et halo NOIR, qui n'ecrit rien en composition additive. La touche num +
		; repeint la boite ; le halo, lui, reste noir quelle que soit la couleur.
		$iSlot = Palette_Slot($PAL_VAR_PROJ_OBJ, $i)
		$g_aPaletteCore[$iSlot] = $iCol
		$g_aPaletteGlow[$iSlot] = $CFG_PROJ_OBJ_GLOW_COLOR
	Next

	; LA COUCHE SOMBRE : toutes les variantes du noir de « Demotivation », et elles seules.
	For $iSlot = 0 To $CFG_PALETTE_SLOTS - 1
		$g_abPaletteDark[$iSlot] = (Mod($iSlot, $CFG_PALETTE_BASES) = $FX_COL_ATTACK_BLACK)
	Next
EndFunc   ;==>Utils_BuildPalette

Func Utils_Shutdown()
	If $g_bTimerPeriodSet Then
		DllCall($g_hWinmm, "uint", "timeEndPeriod", "uint", 1)
		$g_bTimerPeriodSet = False
	EndIf
	If $g_hNtDll <> -1 Then DllClose($g_hNtDll)
	If $g_hGdi32 <> -1 Then DllClose($g_hGdi32)
	If $g_hUser32 <> -1 Then DllClose($g_hUser32)
	If $g_hGdiPlus <> -1 Then DllClose($g_hGdiPlus)
	If $g_hWinmm <> -1 Then DllClose($g_hWinmm)
	$g_hNtDll = -1
	$g_hGdi32 = -1
	$g_hUser32 = -1
	$g_hGdiPlus = -1
	$g_hWinmm = -1
EndFunc   ;==>Utils_Shutdown

; =====================================================================================
;  REGISTRE DE DISPOSERS
;  Regle "register-on-create" : chaque module enregistre sa fonction de liberation
;  au moment ou il cree ses ressources. Aucune liste manuelle dans le shutdown.
;  Contrat : chaque disposer doit etre idempotent et independant de l'ordre.
; =====================================================================================
Func Utils_RegisterDisposer($sFuncName)
	For $i = 0 To $g_iDisposerCount - 1
		If $g_aGfxDisposers[$i] == $sFuncName Then Return ; dedup
	Next
	If $g_iDisposerCount >= UBound($g_aGfxDisposers) Then ReDim $g_aGfxDisposers[$g_iDisposerCount + 32]
	$g_aGfxDisposers[$g_iDisposerCount] = $sFuncName
	$g_iDisposerCount += 1
EndFunc   ;==>Utils_RegisterDisposer

Func Utils_RunDisposers()
	; Ordre inverse de creation : les dependants se liberent avant leurs supports.
	For $i = $g_iDisposerCount - 1 To 0 Step -1
		Call($g_aGfxDisposers[$i])
	Next
	$g_iDisposerCount = 0
EndFunc   ;==>Utils_RunDisposers

; =====================================================================================
;  TIMING
; =====================================================================================

; Sleep sub-milliseconde. Sleep() AutoIt a une granularite ~15 ms : inutilisable
; pour cadencer une boucle a 200 fps (5 ms de budget).
Func Utils_PreciseSleep($fMs)
	If $fMs <= 0 Then Return
	Local Static $tDelay = DllStructCreate("int64")
	; Unites de 100 ns, valeur negative = delai relatif.
	DllStructSetData($tDelay, 1, -Int($fMs * 10000))
	DllCall($g_hNtDll, "dword", "NtDelayExecution", "int", 0, "struct*", $tDelay)
EndFunc   ;==>Utils_PreciseSleep

; =====================================================================================
;  INPUT BATCHE
;  1 seul GetKeyboardState par frame, ensuite lecture en memoire.
;  (_IsPressed coute ~11 us par appel : prohibitif si appele 5 fois par frame.)
; =====================================================================================
Func Utils_PollKeyboard()
	DllCall($g_hUser32, "bool", "GetKeyboardState", "struct*", $g_tKeyState)
EndFunc   ;==>Utils_PollKeyboard

Func Utils_KeyDown($iVK)
	Return BitAND(DllStructGetData($g_tKeyState, 1, $iVK + 1), 0x80) <> 0
EndFunc   ;==>Utils_KeyDown

; Position du curseur en coordonnees CLIENT de la fenetre (2 DllCall).
Func Utils_GetMouse($hWnd, ByRef $iX, ByRef $iY)
	DllCall($g_hUser32, "bool", "GetCursorPos", "struct*", $g_tPoint)
	DllCall($g_hUser32, "bool", "ScreenToClient", "hwnd", $hWnd, "struct*", $g_tPoint)
	$iX = DllStructGetData($g_tPoint, "X")
	$iY = DllStructGetData($g_tPoint, "Y")
EndFunc   ;==>Utils_GetMouse

; =====================================================================================
;  POMPE DE MESSAGES
;  GUIGetMsg() s'endort quand la file est vide : inutilisable pour cadencer a
;  200 fps. PeekMessage/DispatchMessage ne dort jamais, et comme le dispatch passe
;  par la fenetre AutoIt, GUIRegisterMsg() continue de fonctionner normalement
;  (c'est ce qui capte WM_CLOSE et WM_ERASEBKGND).
; =====================================================================================
Func Utils_PumpMessages()
	Local $aRet
	While 1
		$aRet = DllCall($g_hUser32, "bool", "PeekMessageW", "struct*", $g_tMsg, _
				"hwnd", 0, "uint", 0, "uint", 0, "uint", $PM_REMOVE_)
		If @error Or Not $aRet[0] Then ExitLoop
		DllCall($g_hUser32, "bool", "TranslateMessage", "struct*", $g_tMsg)
		DllCall($g_hUser32, "ptr", "DispatchMessageW", "struct*", $g_tMsg)
	WEnd
EndFunc   ;==>Utils_PumpMessages

; =====================================================================================
;  MATH
; =====================================================================================
Func Utils_Clamp($fValue, $fMin, $fMax)
	If $fValue < $fMin Then Return $fMin
	If $fValue > $fMax Then Return $fMax
	Return $fValue
EndFunc   ;==>Utils_Clamp

; Arrondi signe : Int() tronque vers zero, donc Int(x + 0.5) n'arrondit pas
; correctement les valeurs negatives (piege documente du projet d'origine).
Func Utils_Round($fValue)
	If $fValue >= 0 Then Return Int($fValue + 0.5)
	Return Int($fValue - 0.5)
EndFunc   ;==>Utils_Round

; Equivalent de Math.atan2(y, x) : AutoIt ne fournit que ATan(), qui ne couvre que
; -PI/2..PI/2 et perd donc le quadrant. Retour en RADIANS, dans -PI..PI.
;
; Les effets de Fx.hx ecrivent p.rotation = Math.atan2(dy,dx)*180/3.14, c'est-a-dire
; des degres Flash, que Flash reconvertit en radians a l'affichage. Le facteur 3.14
; au lieu de PI introduit un ecart de 0.05 % sur l'angle : negligeable, et le
; round-trip degres<->radians est donc court-circuite ici (on reste en radians, qui
; sont l'unite attendue par Particle_Spawn).
Func Utils_ATan2($fY, $fX)
	If $fX > 0 Then Return ATan($fY / $fX)
	If $fX < 0 Then
		If $fY >= 0 Then Return ATan($fY / $fX) + $UTIL_PI
		Return ATan($fY / $fX) - $UTIL_PI
	EndIf
	If $fY > 0 Then Return $UTIL_PI * 0.5
	If $fY < 0 Then Return -$UTIL_PI * 0.5
	Return 0
EndFunc   ;==>Utils_ATan2

; Equivalent de Lib.rnd(min,max,sign) cote Haxe.
Func Utils_Rnd($fMin, $fMax, $bSign = False)
	Local $f = Random($fMin, $fMax)
	If $bSign And Random() < 0.5 Then Return -$f
	Return $f
EndFunc   ;==>Utils_Rnd

; Equivalent de Lib.distance(ax,ay,bx,by) cote Haxe : la distance euclidienne.
; Appelee depuis les EMETTEURS uniquement (les deux boucles de placement de orb), jamais
; par frame - Sqrt() n'a pas sa place dans la boucle chaude.
Func Utils_Distance($fAx, $fAy, $fBx, $fBy)
	Local $fDx = $fBx - $fAx
	Local $fDy = $fBy - $fAy
	Return Sqrt($fDx * $fDx + $fDy * $fDy)
EndFunc   ;==>Utils_Distance

; =====================================================================================
;  PROFILER PAR SECTIONS
;  Sections chronometrees autour de chaque grande etape, affichees dans le HUD via
;  la touche F1. Cout nul quand desactive (un test booleen).
; =====================================================================================
Global Const $PERF_INPUT   = 0     ; pompe de messages + entrees
Global Const $PERF_CLEAR   = 1     ; effacement des couches
Global Const $PERF_UPDATE  = 2     ; simulation + remplissage du batch
Global Const $PERF_FLUSH   = 3     ; trace des quadrilateres dans la base du glow
Global Const $PERF_GLOW    = 4     ; chaine de flou + accumulation + remontee
Global Const $PERF_ADD     = 5     ; trace des coeurs nets dans le backbuffer
Global Const $PERF_HUD     = 6     ; cache de texte
Global Const $PERF_PRESENT = 7     ; StretchBlt vers la fenetre
Global Const $PERF_COUNT   = 8

Global $g_aPerfLabels[8] = ["in", "clr", "upd", "fill", "glow", "add", "hud", "pres"]
Global $g_aPerfStart[8]
Global $g_aPerfAvg[8]
Global $g_bGfxPerfEnabled = False

Func GfxPerf_Begin($iSection)
	If Not $g_bGfxPerfEnabled Then Return
	$g_aPerfStart[$iSection] = TimerInit()
EndFunc   ;==>GfxPerf_Begin

Func GfxPerf_End($iSection)
	If Not $g_bGfxPerfEnabled Then Return
	; Garde indispensable : si le profiler a ete active APRES le GfxPerf_Begin de la
	; section en cours, le timer de depart vaut 0 et TimerDiff(0) renvoie le temps
	; ecoule depuis le demarrage de la machine. Une seule valeur de ce genre pollue
	; la moyenne glissante pendant des centaines de frames.
	If $g_aPerfStart[$iSection] = 0 Then Return
	; Moyenne glissante : une valeur instantanee est illisible a 200 fps.
	$g_aPerfAvg[$iSection] = $g_aPerfAvg[$iSection] * 0.92 + TimerDiff($g_aPerfStart[$iSection]) * 0.08
	$g_aPerfStart[$iSection] = 0
EndFunc   ;==>GfxPerf_End

Func GfxPerf_Report()
	Local $s = ""
	For $i = 0 To $PERF_COUNT - 1
		$s &= $g_aPerfLabels[$i] & "=" & StringFormat("%.2f", $g_aPerfAvg[$i]) & " "
	Next
	Return $s
EndFunc   ;==>GfxPerf_Report

; =====================================================================================
;  LAYERS (cf. le bloc de constantes $LYR_* plus haut pour le pourquoi)
; =====================================================================================

; Cree un layer complet. $iStretchMode fixe UNE FOIS le mode d'etirement du DC :
; il s'applique quand ce layer est la DESTINATION d'un StretchBlt.
;   $STRETCH_HALFTONE     pour une cible de REDUCTION   (moyenne = filtre boite)
;   $STRETCH_COLORONCOLOR pour une cible d'AGRANDISSEMENT (duplication, rapide)
Func Layer_Create($iW, $iH, $iStretchMode = $STRETCH_COLORONCOLOR)
	Local $aLayer[$LYR_SIZE]
	$aLayer[$LYR_W] = $iW
	$aLayer[$LYR_H] = $iH

	; DC compatible ecran : le layer ne depend d'aucune fenetre.
	Local $aRet = DllCall($g_hGdi32, "handle", "CreateCompatibleDC", "handle", 0)
	Local $hDC = $aRet[0]

	Local $tBMI = DllStructCreate( _
			"dword biSize;long biWidth;long biHeight;ushort biPlanes;ushort biBitCount;" & _
			"dword biCompression;dword biSizeImage;long biXPelsPerMeter;long biYPelsPerMeter;" & _
			"dword biClrUsed;dword biClrImportant")
	DllStructSetData($tBMI, "biSize", DllStructGetSize($tBMI))
	DllStructSetData($tBMI, "biWidth", $iW)
	DllStructSetData($tBMI, "biHeight", -$iH)       ; top-down
	DllStructSetData($tBMI, "biPlanes", 1)
	DllStructSetData($tBMI, "biBitCount", 32)
	DllStructSetData($tBMI, "biCompression", 0)     ; BI_RGB

	$aRet = DllCall($g_hGdi32, "handle", "CreateDIBSection", "handle", $hDC, "struct*", $tBMI, _
			"uint", 0, "ptr*", 0, "handle", 0, "dword", 0)   ; DIB_RGB_COLORS
	Local $hBitmap = $aRet[0]
	Local $pBits = $aRet[4]

	$aRet = DllCall($g_hGdi32, "handle", "SelectObject", "handle", $hDC, "handle", $hBitmap)
	Local $hOld = $aRet[0]

	; Mode d'etirement pose une seule fois : le refaire a chaque blit coute cher
	; pour rien. SetBrushOrgEx est requis apres un passage en HALFTONE (MSDN),
	; sinon le filtre peut produire un decalage de motif.
	DllCall($g_hGdi32, "int", "SetStretchBltMode", "handle", $hDC, "int", $iStretchMode)
	If $iStretchMode = $STRETCH_HALFTONE Then _
			DllCall($g_hGdi32, "bool", "SetBrushOrgEx", "handle", $hDC, "int", 0, "int", 0, "ptr", 0)

	Local $hGfx = _GDIPlus_GraphicsCreateFromHDC($hDC)

	; Vue GDI+ sur les memes pixels : sert de SOURCE aux DrawImage de qualite.
	$aLayer[$LYR_GPBMP] = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $PXF_32RGB, $iW * 4, $pBits)

	$aLayer[$LYR_DC] = $hDC
	$aLayer[$LYR_BITMAP] = $hBitmap
	$aLayer[$LYR_OLDBMP] = $hOld
	$aLayer[$LYR_BITS] = $pBits
	$aLayer[$LYR_GFX] = $hGfx
	Return $aLayer
EndFunc   ;==>Layer_Create

; Idempotent et independant de l'ordre. Le Graphics est libere AVANT son bitmap.
Func Layer_Dispose(ByRef $aLayer)
	If Not IsArray($aLayer) Then Return
	; Liberer la vue GDI+ AVANT la DIB dont elle emprunte les pixels.
	If $aLayer[$LYR_GPBMP] <> 0 Then
		_GDIPlus_ImageDispose($aLayer[$LYR_GPBMP])
		$aLayer[$LYR_GPBMP] = 0
	EndIf
	If $aLayer[$LYR_GFX] <> 0 Then
		_GDIPlus_GraphicsDispose($aLayer[$LYR_GFX])
		$aLayer[$LYR_GFX] = 0
	EndIf
	If $aLayer[$LYR_DC] <> 0 Then
		If $aLayer[$LYR_OLDBMP] <> 0 Then _
				DllCall($g_hGdi32, "handle", "SelectObject", "handle", $aLayer[$LYR_DC], "handle", $aLayer[$LYR_OLDBMP])
		If $aLayer[$LYR_BITMAP] <> 0 Then _
				DllCall($g_hGdi32, "bool", "DeleteObject", "handle", $aLayer[$LYR_BITMAP])
		DllCall($g_hGdi32, "bool", "DeleteDC", "handle", $aLayer[$LYR_DC])
		$aLayer[$LYR_DC] = 0
		$aLayer[$LYR_BITMAP] = 0
		$aLayer[$LYR_OLDBMP] = 0
		$aLayer[$LYR_BITS] = 0
	EndIf
EndFunc   ;==>Layer_Dispose

; Modes GDI+ a poser sur CHAQUE Graphics cree : un Graphics neuf est en mode
; "qualite", lent. Aucune interpolation n'est demandee ici puisque tout
; redimensionnement passe desormais par GDI.
Func Layer_ApplyGraphicsModes($hGfx)
	_GDIPlus_GraphicsSetInterpolationMode($hGfx, 5)   ; NearestNeighbor
	_GDIPlus_GraphicsSetPixelOffsetMode($hGfx, 2)     ; Half
	_GDIPlus_GraphicsSetSmoothingMode($hGfx, 0)       ; pas d'antialiasing des formes
	_GDIPlus_GraphicsSetTextRenderingHint($hGfx, 3)   ; AntiAliasGridFit
	_GDIPlus_GraphicsSetCompositingQuality($hGfx, 1)  ; HighSpeed : pas de gamma
EndFunc   ;==>Layer_ApplyGraphicsModes

; Vide la file de commandes GDI+ d'un Graphics. INDISPENSABLE avant toute
; operation GDI (BitBlt / StretchBlt) sur la meme surface : GDI+ bufferise ses
; commandes et on blitterait sinon un etat incomplet.
;   $iIntention : 0 = Flush, 1 = Sync (attend la fin du rendu)
Func Layer_FlushGraphics($hGfx, $iIntention = 1)
	DllCall($g_hGdiPlus, "int", "GdipFlush", "handle", $hGfx, "int", $iIntention)
EndFunc   ;==>Layer_FlushGraphics

; StretchBlt d'un layer source vers un layer destination (plein cadre a plein cadre).
Func Layer_StretchTo(ByRef $aSrc, ByRef $aDst, $iRop)
	DllCall($g_hGdi32, "bool", "StretchBlt", _
			"handle", $aDst[$LYR_DC], "int", 0, "int", 0, "int", $aDst[$LYR_W], "int", $aDst[$LYR_H], _
			"handle", $aSrc[$LYR_DC], "int", 0, "int", 0, "int", $aSrc[$LYR_W], "int", $aSrc[$LYR_H], _
			"dword", $iRop)
EndFunc   ;==>Layer_StretchTo

#include-once
#include "Utils.au3"
#include "OrbGeom.au3"
#include "Renderer.au3"
#include "Blur.au3"
#include "Particle.au3"
#include "Projectile.au3"
#include "Tween.au3"

; =====================================================================================
;  ParticleEngine.au3
;  Facade du moteur : emetteurs (portage de Fx.hx) et orchestration d'une frame.
;
;  Le moteur est reutilisable tel quel :
;      Engine_Startup()        une fois, apres _GDIPlus_Startup
;      Engine_Explode(x, y)    a chaque effet voulu
;      Engine_Frame($dtMs)     une fois par frame, quand un pool est non vide
;      Engine_Shutdown()       a la sortie
;
;  Engine_Frame s'arrete au backbuffer : la composition dans la scene du jeu est
;  le travail de l'hote (cf. Gfx.au3).
; =====================================================================================

; L'etat par defaut : chaque effet joue SA couleur, celle de son site d'appel dans le jeu
; ou du defaut de sa signature (cf. le pave "COULEUR SOURCE DE CHAQUE EFFET" d'Utils.au3).
; La touche num + impose une teinte unique a tous, puis revient ici.
Global $g_iCurrentColor = $PAL_SOURCE

; Horloge de simulation : temps accumule depuis le dernier pas, et drapeau force.
; Le drapeau sert a garantir une reaction IMMEDIATE aux entrees : sans lui, une
; explosion creee entre deux pas resterait invisible jusqu'a 33 ms.
Global $g_fSimAccumMs = 0
Global $g_bSimDirty = True

; Cadence lissee, mesuree frame par frame. Elle n'alimente que le garde-fou de flashBang
; (le HUD, lui, a son propre compteur cote demo).
Global $g_fEngineFps = $CFG_FPS

; Qualite reduite de l'original (Const.LOWQ, issue #1297), posee par l'hote via
; Engine_SetLowQuality. Le moteur en lit trois effets : le plafond de particules
; (Fx.update), les effectifs reduits de smokeNova, explosion, dotsExplosion et
; smallExplosion, et l'impact a l'arrivee des projectiles de projDots.
Global $g_bEngineLowQuality = False

; Rectangle englobant des particules ancrees a l'ecran, tel qu'il est CUIT dans la couche
; (unites de couche, marge de trace comprise). Releve a chaque pas de simulation, il decrit
; donc l'image que l'hote compose jusqu'au pas suivant. Cf. Engine_GetScreenAnchoredBounds.
Global $g_bEngineScreenRect = False
Global $g_fEngineScreenLeft = 0
Global $g_fEngineScreenTop = 0
Global $g_fEngineScreenRight = 0
Global $g_fEngineScreenBottom = 0

; =====================================================================================
;  CYCLE DE VIE
; =====================================================================================
Func Engine_Startup()
	Renderer_Startup()
	Text_Startup()                                 ; polices privees + cache de chaines
	Sprite_Startup()                               ; planche d'effets + decoupe des frames
	Tween_Startup()                                ; interpolateur + objets d'affichage
	Particle_Clear()
	Projectile_Clear()                             ; le second pool (brique "projectile")
EndFunc   ;==>Engine_Startup

; Fx.update : Particle.LIMIT = Const.LOWQ ? 40 : 130 (seul le plafond de la qualite
; reduite est porte, cf. $CFG_PARTICLE_LIMIT_LOWQ).
Func Engine_SetLowQuality($bLow)
	$g_bEngineLowQuality = ($bLow = True)
	Particle_SetLimit($g_bEngineLowQuality ? $CFG_PARTICLE_LIMIT_LOWQ : 0)
EndFunc   ;==>Engine_SetLowQuality

Func Engine_IsLowQuality()
	Return $g_bEngineLowQuality
EndFunc   ;==>Engine_IsLowQuality

; Effectif d'un effet : `Const.LOWQ ? low : normal` du source. Un compte passe
; explicitement par l'appelant (different du defaut) est garde tel quel.
Func Engine_QualityCount($iCount, $iNormal, $iLow)
	If $g_bEngineLowQuality And $iCount = $iNormal Then Return $iLow
	Return $iCount
EndFunc   ;==>Engine_QualityCount

Func Engine_Shutdown()
	Utils_RunDisposers()
EndFunc   ;==>Engine_Shutdown

; =====================================================================================
;  COULEUR DU HALO
;
;  Une seule couleur courante pilote TOUS les halos : ceux des particules deja en vol
;  (le pool est repeint immediatement) comme ceux de tous les effets emis ensuite.
;  Le coeur des particules reste blanc quoi qu'il arrive - c'est le modele de Fx.hx,
;  ou drawBox() est cable sur 0xFFFFFF et seul le GlowFilter porte "col".
;
;  Ce modele ne vaut que pour les effets dont drawBox() est cable sur 0xFFFFFF, ce
;  qui n'est pas le cas de tous : sparks, godLight et illuminate teintent leur boite
;  ET leur halo, chacun avec une derivee differente de "col". La palette est donc
;  DEPLIEE en variantes (cf. le pave "VARIANTES" dans Utils.au3) : une particule
;  porte toujours un seul index entier, mais cet index designe un couple
;  (coeur, halo) precalcule, pas seulement une couleur.
;
;  LA VARIANTE DIT COMMENT DERIVER LA COULEUR ; ELLE NE DIT PAS LAQUELLE. Cette
;  seconde question a sa propre table, $FX_COL_* dans Utils.au3 : une couleur par
;  effet, celle de son site d'appel dans le jeu ou du defaut de sa signature Haxe.
;  C'est elle qui est jouee par defaut - le SWF n'a pas de teinte globale.
;
;  CONVENTION POUR TOUT NOUVEL EMETTEUR : prendre un parametre $iColor par defaut a
;  -1 et le passer par Engine_ResolveSlot() avec SA VARIANTE ET SA COULEUR SOURCE
;  avant Particle_Spawn(). L'effet joue alors la couleur du source sans code
;  supplementaire, suit la touche num + quand elle impose une teinte, et un appelant
;  qui en veut une autre peut toujours forcer un index de palette explicite.
; =====================================================================================

; Index de COULEUR DE BASE a employer, en trois temps :
;
;   $iColor >= 0    l'appelant impose une teinte : elle est bornee a la palette pour
;                   qu'un index errone ne lise pas hors du tableau.
;   $iColor < 0     le defaut de tous les emetteurs, "pas d'avis" : c'est l'etat du
;                   moteur qui tranche.
;       - $g_iCurrentColor >= 0 : une teinte a ete imposee par la touche num +.
;       - $g_iCurrentColor = $PAL_SOURCE : l'etat par defaut, et le seul fidele au SWF.
;         L'effet prend SA couleur, celle que $iFxColor nomme (cf. le pave "COULEUR
;         SOURCE DE CHAQUE EFFET" dans Utils.au3).
;
; $iFxColor n'a de defaut que pour les emetteurs dont la variante porte une couleur
; CABLEE (buff, backSnow, changeFurnColor...) : celle-la ne derive d'aucune base, l'index
; rendu ne sert alors qu'a pointer une entree - toutes donnent le meme couple.
Func Engine_ResolveColor($iColor, $iFxColor = $PAL_WHITE)
	If $iColor >= 0 Then Return Mod($iColor, $CFG_PALETTE_BASES)
	If $g_iCurrentColor >= 0 Then Return $g_iCurrentColor
	Return $iFxColor
EndFunc   ;==>Engine_ResolveColor

; Index de palette a passer a Particle_Spawn : la couleur resolue ci-dessus, dans la
; variante de l'effet appelant.
Func Engine_ResolveSlot($iColor, $iVariant = $PAL_VAR_STANDARD, $iFxColor = $PAL_WHITE)
	Return Palette_Slot($iVariant, Engine_ResolveColor($iColor, $iFxColor))
EndFunc   ;==>Engine_ResolveSlot

; Le RGB NU de la couleur resolue. Sert les trois effets de la brique "tween" (teint et
; les deux blink), dont la couleur ne passe par aucun slot : elle part telle quelle dans
; une matrice de colorisation ou dans l'alpha d'un halo cuit.
Func Engine_ResolveRgb($iColor, $iFxColor)
	Return $g_aPaletteBase[Engine_ResolveColor($iColor, $iFxColor)]
EndFunc   ;==>Engine_ResolveRgb

; Impose une teinte a TOUS les effets, ou rend la main aux couleurs source ($PAL_SOURCE).
;
; LE RETOUR A $PAL_SOURCE NE REPEINT PAS LE POOL, et c'est une limite assumee : une
; particule ne porte qu'un index de palette, ou la couleur a deja remplace l'identite de
; l'effet. Reteinter en arriere demanderait de retenir par particule de quel emetteur elle
; vient - un tableau de plus dans la boucle chaude pour une touche de demo. Les particules
; deja en vol gardent donc la teinte imposee jusqu'a leur mort ; les effets joues ensuite
; retrouvent leur couleur source.
Func Engine_SetColor($iColor)
	If $iColor < $PAL_SOURCE Then $iColor = $PAL_SOURCE
	If $iColor >= 0 Then $iColor = Mod($iColor, $CFG_PALETTE_COUNT)
	$g_iCurrentColor = $iColor

	; Les particules vivantes portent leur propre index de palette : on les repeint,
	; puis on force un pas de simulation car le batch de rendu contient des ARGB deja
	; resolus (il ne serait sinon reconstruit qu'au prochain pas, jusqu'a 33 ms plus tard).
	If $g_iCurrentColor >= 0 Then
		Particle_SetAllColor($g_iCurrentColor)
		; Les projectiles en vol portent le meme genre d'index et se repeignent de la
		; meme facon : ils sont dans la meme liste de trace, donc soumis au meme decalage.
		Projectile_SetAllColor($g_iCurrentColor)
	EndIf
	$g_bSimDirty = True

	Return $g_iCurrentColor
EndFunc   ;==>Engine_SetColor

; Le cycle passe par les quatre teintes PUIS revient a $PAL_SOURCE : l'etat fidele au SWF
; est le premier de la boucle, pas un mode qu'on quitte sans retour.
Func Engine_CycleColor()
	If $g_iCurrentColor >= $CFG_PALETTE_COUNT - 1 Then Return Engine_SetColor($PAL_SOURCE)
	Return Engine_SetColor($g_iCurrentColor + 1)
EndFunc   ;==>Engine_CycleColor

Func Engine_GetColor()
	Return $g_iCurrentColor
EndFunc   ;==>Engine_GetColor

Func Engine_GetColorName()
	Switch $g_iCurrentColor
		Case $PAL_WHITE
			Return "blanc"
		Case $PAL_BLUE
			Return "bleu"
		Case $PAL_ORANGE
			Return "orange"
		Case $PAL_GREEN
			Return "vert"
		Case Else
			Return "source"                        ; chaque effet garde la sienne
	EndSwitch
EndFunc   ;==>Engine_GetColorName

Func Engine_Reset()
	Particle_Clear()
	Projectile_Clear()                             ; ... et le second pool
	Tween_Clear()                                  ; le pave num. - vide aussi les voiles
	$g_bSimDirty = True                            ; le batch affiche doit disparaitre
	$g_bEngineScreenRect = False
	Particle_SetSpawnScreenAnchored(False)         ; un encadrement interrompu ne survit pas
EndFunc   ;==>Engine_Reset

; ANCRAGE A L'ECRAN. Les particules creees entre ces deux appels appartiennent au HUD et
; non a la scene : le `registerInto(hud, p)` de Fx.hx, ou l'appelant choisit le conteneur.
; L'hote ne les decale pas quand la camera bouge (cf. Particle_ShiftAll).
Func Engine_BeginScreenAnchored()
	Particle_SetSpawnScreenAnchored(True)
EndFunc   ;==>Engine_BeginScreenAnchored

Func Engine_EndScreenAnchored()
	Particle_SetSpawnScreenAnchored(False)
EndFunc   ;==>Engine_EndScreenAnchored

; Rectangle des particules ancrees dans la couche du DERNIER pas de simulation, en unites
; de couche. Retourne False quand elle n'en porte aucune. L'hote s'en sert pour composer
; cette zone sans le decalage de camera qu'il applique au reste (cf. Gfx_Composite).
Func Engine_GetScreenAnchoredBounds(ByRef $fLeft, ByRef $fTop, ByRef $fRight, ByRef $fBottom)
	If Not $g_bEngineScreenRect Then Return False
	$fLeft = $g_fEngineScreenLeft
	$fTop = $g_fEngineScreenTop
	$fRight = $g_fEngineScreenRight
	$fBottom = $g_fEngineScreenBottom
	Return True
EndFunc   ;==>Engine_GetScreenAnchoredBounds

; Position du curseur, en coordonnees LOGIQUES. A appeler une fois par frame : c'est
; l'etat que lit la recette $PRJ_UPD_MOUSE de la brique projectile, celle qui fait
; poursuivre le curseur aux projectiles guides de projHoming.
Func Engine_SetMouse($fX, $fY)
	Projectile_SetMouse($fX, $fY)
EndFunc   ;==>Engine_SetMouse

; =====================================================================================
;  EMETTEUR : Fx.explosion(iso, col, power)
;
;  Transcription litterale du source TeacherStory :
;
;      for(i in 0...40) {
;          var a = rnd(0, 6.28);
;          var d = rnd(30,80) * power;
;          var p = new Particle(pt.x - cos(a)*d, pt.y - sin(a)*d);
;          p.reset();
;          p.drawBox( rnd(1,4), 1, 0xffffff, rnd(0.7, 1) );
;          p.rotation = deg(a);
;          p.alpha = 0;
;          p.da = rnd(0.005, 0.100);
;          var s = rnd(0.8, 1) * d*0.2 * power;
;          p.dx = cos(a) * s;
;          p.dy = sin(a) * s;
;          p.life = rnd(16,32) * power;
;          p.frictX = p.frictY = 0.92;
;          p.filters = [ GlowFilter(col,1,2,2,3), GlowFilter(col,1,8,8,2) ];
;          register(p);   // BlendMode.ADD
;      }
;
;  Les quatre traits qui font le "look" TeacherStory, a ne surtout pas lisser :
;
;  1. La particule NE NAIT PAS au centre : elle apparait deja sur un anneau de
;     rayon 30 a 80 px. L'explosion est une couronne instantanee, pas un point
;     qui s'ouvre.
;
;  2. Elle nait a l'OPPOSE de sa direction de tir (centre - dir*d) mais part vers
;     +dir : elle converge vers le centre, le traverse, puis ressort. Avec une
;     friction de 0.92 sa course totale vaut s/(1-0.92) = 12.5*s ~ 2.25*d, donc
;     elle finit nettement plus loin qu'elle n'a commence. C'est cette implosion
;     suivie d'expansion qui donne le coup de flash caracteristique.
;
;  3. La vitesse est PROPORTIONNELLE a la distance de naissance : les particules
;     nees loin vont vite, celles nees pres restent groupees. L'anneau s'etale en
;     gardant son epaisseur relative au lieu de se diluer.
;
;  4. L'alpha part de ZERO et monte de da (0.005 a 0.100) par frame. Avec une vie
;     de 16 a 32 frames, une particule a da=0.005 ne depassera jamais 0.16
;     d'opacite alors qu'une particule a da=0.1 sature en 10 frames. Ce melange
;     de traits vifs et de traits fantomes est ce qui donne sa texture a l'effet ;
;     un fondu sortant classique (alpha = life/maxLife) donnerait un rendu bien
;     plus plat et uniforme.
; =====================================================================================
Func Engine_Explode($fCenterX, $fCenterY, $iColor = -1, $fPower = 1.0, $iCount = $CFG_EXPLOSION_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_EXPLOSION)
	$iCount = Engine_QualityCount($iCount, $CFG_EXPLOSION_COUNT, $CFG_EXPLOSION_COUNT_LOWQ)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		Local $fAngle = Random(0, $UTIL_TWO_PI)
		Local $fCos = Cos($fAngle)
		Local $fSin = Sin($fAngle)

		; d = rnd(30,80) * power
		Local $fDist = Random($CFG_EXPLOSION_RADIUS_MIN, $CFG_EXPLOSION_RADIUS_MAX) * $fPower

		; s = rnd(0.8,1) * d * 0.2 * power
		Local $fSpeed = Random($CFG_EXPLOSION_SPEED_MIN, $CFG_EXPLOSION_SPEED_MAX) _
				 * $fDist * $CFG_EXPLOSION_SPEED_SCALE * $fPower

		Local $iP = Particle_Spawn( _
				$fCenterX - $fCos * $fDist, _                                    ; pt.x - cos(a)*d
				$fCenterY - $fSin * $fDist, _                                    ; pt.y - sin(a)*d
				$fCos * $fSpeed, _                                               ; dx = cos(a)*s
				$fSin * $fSpeed, _                                               ; dy = sin(a)*s
				Random($CFG_EXPLOSION_SIZE_MIN, $CFG_EXPLOSION_SIZE_MAX), _      ; drawBox largeur rnd(1,4)
				$CFG_EXPLOSION_BOX_HEIGHT, _                                     ; drawBox hauteur 1
				Random($CFG_EXPLOSION_LIFE_MIN, $CFG_EXPLOSION_LIFE_MAX) * $fPower, _ ; life
				$iSlot, _
				0, _                                                             ; p.alpha = 0
				Random($CFG_EXPLOSION_DA_MIN, $CFG_EXPLOSION_DA_MAX), _          ; p.da
				Random($CFG_EXPLOSION_ALPHA_MIN, $CFG_EXPLOSION_ALPHA_MAX), _    ; alpha du drawBox
				$CFG_FRICTION, _                                                 ; frictX
				$CFG_FRICTION, _                                                 ; frictY
				$fAngle)                                                         ; rotation = deg(a)
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 2,2, 3) + (col,1, 8,8, 2)
	Next
EndFunc   ;==>Engine_Explode

; =====================================================================================
;  EMETTEUR : Fx.airWave(iso, dir, sound, offY)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:110]) :
;
;      var x = iso.sprite.x;
;      var y = iso.sprite.y+12;
;      var d = getDirs(dir);
;      if( sound ) Manager.SBANK.windShort().play(0.4);
;      for(i in 0...10) {
;          var p = new Particle(x + rnd(0,10,true), y + offY + rnd(0,5,true));
;          p.reset();
;          p.drawBox(8 + irnd(0,10), 1, 0xFFFFFF, rnd(0.3, 0.8));
;          p.rotation = Math.atan2(d.dy, d.dx)*180 / 3.14;
;          var s = rnd(3,10);
;          p.dx = d.dx * s;
;          p.dy = d.dy * s;
;          p.life = irnd(0,5);
;          p.frictX = p.frictY = 0.80;
;          p.filters = [ new flash.filters.BlurFilter(8,2) ];
;          register(p);            // BlendMode.ADD
;      }
;
;  Une bouffee de vent : dix traits plats couches dans une des quatre diagonales
;  isometriques, qui partent vite et s'arretent net. Le pave de commentaire au-dessus
;  de $CFG_AIRWAVE_* dans Utils.au3 detaille les quatre traits a ne pas lisser, plus
;  l'ecart assume sur le BlurFilter par particule.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le moteur n'a pas de scene isometrique. L'appelant
;     fournit la position ecran ; le +12 de `iso.sprite.y+12` est conserve ici pour
;     que le meme point d'ancrage donne le meme resultat.
;   - `sound` disparait : pas de banque de sons dans le moteur.
;   - `col` n'existe pas dans le Haxe (drawBox est cable sur 0xFFFFFF et le
;     BlurFilter n'a pas de teinte) : le defaut -1 suit la couleur courante du moteur,
;     comme tous les emetteurs. Teinter le halo est une extension, pas une fidelite.
; =====================================================================================
Func Fx_AirWave($fX, $fY, $iDir = $FX_DIR_UP_RIGHT, $iColor = -1, $fOffY = 0)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_AIRWAVE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; var d = getDirs(dir)
	If $iDir < 0 Or $iDir >= $FX_DIR_COUNT Then $iDir = $FX_DIR_UP_RIGHT
	Local $fDirX = $g_aFxDirX[$iDir]
	Local $fDirY = $g_aFxDirY[$iDir]

	; y = iso.sprite.y + 12, puis + offY au moment du spawn.
	Local $fBaseY = $fY + $CFG_AIRWAVE_OFFSET_Y + $fOffY

	; p.rotation = atan2(d.dy, d.dx) : ne depend que de dir, donc constant pour tout
	; le lot. Sorti de la boucle (dix atan2 identiques n'apportent rien).
	Local $fRotation = Utils_ATan2($fDirY, $fDirX)

	For $i = 0 To $CFG_AIRWAVE_COUNT - 1
		; Ordre des tirages recopie ligne a ligne sur le Haxe : position, puis boite,
		; puis alpha du remplissage, puis vitesse, puis duree de vie. Statistiquement
		; indifferent, mais c'est ce qui rend la comparaison au source verifiable.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_AIRWAVE_SPREAD_X, True)       ; rnd(0,10,true)
		Local $fPy = $fBaseY + Utils_Rnd(0, $CFG_AIRWAVE_SPREAD_Y, True)   ; rnd(0,5,true)
		Local $fBoxW = $CFG_AIRWAVE_SIZE_BASE + Random(0, $CFG_AIRWAVE_SIZE_RND, 1) ; 8 + irnd(0,10)
		Local $fFillAlpha = Random($CFG_AIRWAVE_ALPHA_MIN, $CFG_AIRWAVE_ALPHA_MAX)  ; rnd(0.3,0.8)
		Local $fSpeed = Random($CFG_AIRWAVE_SPEED_MIN, $CFG_AIRWAVE_SPEED_MAX)      ; rnd(3,10)
		Local $fLife = Random($CFG_AIRWAVE_LIFE_MIN, $CFG_AIRWAVE_LIFE_MAX, 1)      ; irnd(0,5)

		Particle_Spawn( _
				$fPx, _                                ; x + rnd(0,10,true)
				$fPy, _                                ; y + offY + rnd(0,5,true)
				$fDirX * $fSpeed, _                    ; dx = d.dx * s
				$fDirY * $fSpeed, _                    ; dy = d.dy * s
				$fBoxW, _                              ; drawBox largeur 8 + irnd(0,10)
				$CFG_AIRWAVE_BOX_HEIGHT, _             ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(0,5)
				$iSlot, _
				1, _                                   ; alpha : p.reset() le laisse a 1
				0, _                                   ; da : aucun fondu entrant ici
				$fFillAlpha, _                         ; alpha du drawBox
				$CFG_AIRWAVE_FRICTION, _               ; frictX = 0.80
				$CFG_AIRWAVE_FRICTION, _               ; frictY = 0.80
				$fRotation)                            ; rotation = atan2(d.dy, d.dx)
	Next
EndFunc   ;==>Fx_AirWave

; =====================================================================================
;  EMETTEUR : Fx.earthAirWave(iso)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:132](Fx.hx#L132)) :
;
;      var x = iso.sprite.x;
;      var y = iso.sprite.y;
;      var d = getDirs(1);
;      for(i in 0...5) {
;          var p = new Particle(x + rnd(0,5,true), y + rnd(0,5,true));
;          p.reset();
;          p.drawBox(4 + irnd(0,10), 1, 0xFFFFFF, rnd(0.3, 0.8));
;          p.rotation = Math.atan2(d.dy, d.dx)*180 / 3.14;
;          var s = rnd(3,6);
;          p.dx = d.dx * s;
;          p.dy = d.dy * s;
;          p.life = irnd(0,5);
;          p.frictX = p.frictY = 0.73;
;          p.filters = [ new flash.filters.BlurFilter(8,2) ];
;          register(p);            // BlendMode.ADD
;      }
;
;  Le souffle au ras du sol qui accompagne un impact : cinq traits courts couches
;  en bas-droite, freines deux fois plus vite que ceux de Fx_AirWave. Le pave
;  $CFG_EARTHWAVE_* dans Utils.au3 detaille les quatre ecarts voulus avec airWave
;  (direction figee, pas de +12, dispersion isotrope, friction 0.73) et pourquoi
;  aucun n'est a aligner.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le moteur n'a pas de scene isometrique. Ici l'ancrage
;     est le sprite NU, sans le +12 de airWave.
;   - pas de parametre `dir` : le Haxe cable getDirs(1). L'ouvrir serait une
;     extension. Un appelant qui veut une autre diagonale a Fx_AirWave.
;   - `col` n'existe pas dans le Haxe (drawBox est cable sur 0xFFFFFF) : le defaut
;     -1 suit la couleur courante du moteur, comme pour Fx_AirWave.
; =====================================================================================
Func Fx_EarthAirWave($fX, $fY, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_EARTHAIRWAVE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; var d = getDirs(1)
	Local $fDirX = $g_aFxDirX[$CFG_EARTHWAVE_DIR]
	Local $fDirY = $g_aFxDirY[$CFG_EARTHWAVE_DIR]

	; p.rotation = atan2(d.dy, d.dx) : la direction etant figee, c'est une constante
	; pour tout le lot. Calculee une fois avant la boucle.
	Local $fRotation = Utils_ATan2($fDirY, $fDirX)

	For $i = 0 To $CFG_EARTHWAVE_COUNT - 1
		; Ordre des tirages recopie ligne a ligne sur le Haxe : position, puis boite,
		; puis alpha du remplissage, puis vitesse, puis duree de vie.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_EARTHWAVE_SPREAD_X, True)         ; rnd(0,5,true)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_EARTHWAVE_SPREAD_Y, True)         ; rnd(0,5,true)
		Local $fBoxW = $CFG_EARTHWAVE_SIZE_BASE + Random(0, $CFG_EARTHWAVE_SIZE_RND, 1) ; 4 + irnd(0,10)
		Local $fFillAlpha = Random($CFG_EARTHWAVE_ALPHA_MIN, $CFG_EARTHWAVE_ALPHA_MAX)  ; rnd(0.3,0.8)
		Local $fSpeed = Random($CFG_EARTHWAVE_SPEED_MIN, $CFG_EARTHWAVE_SPEED_MAX)      ; rnd(3,6)
		Local $fLife = Random($CFG_EARTHWAVE_LIFE_MIN, $CFG_EARTHWAVE_LIFE_MAX, 1)      ; irnd(0,5)

		Particle_Spawn( _
				$fPx, _                                ; x + rnd(0,5,true)
				$fPy, _                                ; y + rnd(0,5,true)
				$fDirX * $fSpeed, _                    ; dx = d.dx * s
				$fDirY * $fSpeed, _                    ; dy = d.dy * s
				$fBoxW, _                              ; drawBox largeur 4 + irnd(0,10)
				$CFG_EARTHWAVE_BOX_HEIGHT, _           ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(0,5)
				$iSlot, _
				1, _                                   ; alpha : p.reset() le laisse a 1
				0, _                                   ; da : aucun fondu entrant ici
				$fFillAlpha, _                         ; alpha du drawBox
				$CFG_EARTHWAVE_FRICTION, _             ; frictX = 0.73
				$CFG_EARTHWAVE_FRICTION, _             ; frictY = 0.73
				$fRotation)                            ; rotation = atan2(d.dy, d.dx)
	Next
EndFunc   ;==>Fx_EarthAirWave

; =====================================================================================
;  EMETTEUR : Fx.cry(iso, count)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:321](Fx.hx#L321)) :
;
;      var pt = iso.getHead();
;      for(i in 0...count) {
;          var dir = (i%2==0 ? -1 : 1);
;          var p = new Particle(pt.x+dir*3, pt.y);
;          p.drawBox(1,1, 0xFFFFFF);
;          p.dx = dir * rnd(0.1,2);
;          p.dy = -rnd(1,3);
;          p.gy = 0.2;
;          p.delay = i;
;          p.frictX = p.frictY = 0.96;
;          p.life = rnd(5,10);
;          register(p);            // BlendMode.ADD
;      }
;
;  Deux filets de larmes qui jaillissent des deux yeux, montent, puis retombent. Le
;  pave $CFG_CRY_* dans Utils.au3 detaille ce qui fait le caractere de l'effet : le
;  delai de i frames qui en fait un filet continu de ~1.3 s et non une gerbe, le
;  double usage du signe dir, le dy negatif rattrape par gy, et l'ecart assume sur
;  l'accrochage au pixel (p.pixel) d'une boite 1x1.
;
;  Premier effet porte qui utilise `delay` et `gy` : le moteur les supportait deja
;  (Particle.au3), rien de nouveau n'a ete ajoute au pool pour celui-ci.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le moteur n'a pas de scene isometrique. Le Haxe ancre
;     sur iso.getHead(), la TETE du sprite. L'appelant fournit donc directement le
;     point entre les deux yeux ; il n'y a aucun decalage a appliquer ici.
;   - `col` n'existe pas dans le Haxe (drawBox est cable sur 0xFFFFFF) : le defaut
;     -1 suit la couleur courante du moteur, comme pour Fx_AirWave et
;     Fx_EarthAirWave. Teinter le halo est une extension, pas une fidelite.
; =====================================================================================
Func Fx_Cry($fX, $fY, $iColor = -1, $iCount = $CFG_CRY_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_CRY)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; dir = (i%2==0 ? -1 : 1) : gauche pour les tours pairs, droite pour les impairs.
		Local $iDir = 1
		If Mod($i, 2) = 0 Then $iDir = -1

		; Ordre des tirages recopie ligne a ligne sur le Haxe : vitesse en X, puis
		; vitesse en Y, puis duree de vie. La position ne tire rien.
		Local $fSpeedX = $iDir * Random($CFG_CRY_SPEED_X_MIN, $CFG_CRY_SPEED_X_MAX) ; dir * rnd(0.1,2)
		Local $fSpeedY = -Random($CFG_CRY_SPEED_Y_MIN, $CFG_CRY_SPEED_Y_MAX)        ; -rnd(1,3)
		Local $fLife = Random($CFG_CRY_LIFE_MIN, $CFG_CRY_LIFE_MAX)                 ; rnd(5,10)

		Particle_Spawn( _
				$fX + $iDir * $CFG_CRY_OFFSET_X, _     ; pt.x + dir*3
				$fY, _                                 ; pt.y
				$fSpeedX, _                            ; dx = dir * rnd(0.1,2)
				$fSpeedY, _                            ; dy = -rnd(1,3)
				$CFG_CRY_BOX_WIDTH, _                  ; drawBox largeur 1
				$CFG_CRY_BOX_HEIGHT, _                 ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(5,10)
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				1, _                                   ; alpha du drawBox : defaut 1.0
				$CFG_CRY_FRICTION, _                   ; frictX = 0.96
				$CFG_CRY_FRICTION, _                   ; frictY = 0.96
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$i, _                                  ; delay = i
				0, _                                   ; gx = 0
				$CFG_CRY_GRAVITY_Y)                    ; gy = 0.2
	Next
EndFunc   ;==>Fx_Cry

; =====================================================================================
;  EMETTEUR : Fx.sparks(iso, offX, offY, count, color)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:338](Fx.hx#L338)) :
;
;      var pt = iso.getHead();
;      for(i in 0...count) {
;          var dir = (i%2==0 ? -1 : 1);
;          var p = new Particle(pt.x+offX, pt.y+offY);
;          p.drawBox(1,1, color);
;          p.dx = dir * rnd(0.2, 1);
;          p.dy = -rnd(1, 2);
;          p.gy = 0.2;
;          p.delay = i;
;          p.frictX = p.frictY = 0.96;
;          p.life = rnd(5,10);
;          p.filters = [ new flash.filters.GlowFilter(Color.brightnessInt(color, -0.5), 1, 2,2, 8) ];
;          register(p, BlendMode.NORMAL);
;      }
;
;  Une petite gerbe d'etincelles coloree, qui s'ouvre en V depuis un point unique.
;  Le pave $CFG_SPARKS_* dans Utils.au3 detaille les quatre ecarts avec cry - dont
;  le seul qui compte vraiment : ici la COULEUR PORTE LA BOITE, pas seulement le
;  halo. C'est le premier effet porte dont le coeur n'est pas blanc, d'ou la
;  variante $PAL_VAR_SPARKS de la palette.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur iso.getHead() puis ajoute (offX, offY).
;     L'appelant fournit le point de tete ; les offsets restent des parametres, avec
;     un defaut a 0 (le seul site d'appel du jeu passe -3 et 11).
;   - `color` devient un index de palette comme partout ailleurs dans le moteur :
;     le defaut -1 suit la couleur courante. Le jeu passe un blanc casse fixe.
; =====================================================================================
Func Fx_Sparks($fX, $fY, $iColor = -1, $iCount = $CFG_SPARKS_COUNT, _
		$fOffX = $CFG_SPARKS_OFFSET_X, $fOffY = $CFG_SPARKS_OFFSET_Y)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SPARKS, $FX_COL_SPARKS)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; La position ne tire rien et ne depend PAS de i : contrairement a cry, les deux
	; jets partent du meme point. Sortie de la boucle.
	Local $fPx = $fX + $fOffX
	Local $fPy = $fY + $fOffY

	For $i = 0 To $iCount - 1
		; dir = (i%2==0 ? -1 : 1) : ne sert plus qu'au signe de dx.
		Local $iDir = 1
		If Mod($i, 2) = 0 Then $iDir = -1

		; Ordre des tirages recopie ligne a ligne sur le Haxe : vitesse en X, puis
		; vitesse en Y, puis duree de vie.
		Local $fSpeedX = $iDir * Random($CFG_SPARKS_SPEED_X_MIN, $CFG_SPARKS_SPEED_X_MAX) ; dir * rnd(0.2,1)
		Local $fSpeedY = -Random($CFG_SPARKS_SPEED_Y_MIN, $CFG_SPARKS_SPEED_Y_MAX)        ; -rnd(1,2)
		Local $fLife = Random($CFG_SPARKS_LIFE_MIN, $CFG_SPARKS_LIFE_MAX)                 ; rnd(5,10)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; pt.x + offX
				$fPy, _                                ; pt.y + offY
				$fSpeedX, _                            ; dx = dir * rnd(0.2,1)
				$fSpeedY, _                            ; dy = -rnd(1,2)
				$CFG_SPARKS_BOX_WIDTH, _               ; drawBox largeur 1
				$CFG_SPARKS_BOX_HEIGHT, _              ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(5,10)
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				1, _                                   ; alpha du drawBox : defaut 1.0
				$CFG_SPARKS_FRICTION, _                ; frictX = 0.96
				$CFG_SPARKS_FRICTION, _                ; frictY = 0.96
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$i, _                                  ; delay = i
				0, _                                   ; gx = 0
				$CFG_SPARKS_GRAVITY_Y)                 ; gy = 0.2
		Particle_SetGlow($iP)                          ; GlowFilter(brightness(col,-0.5),1, 2,2, 8)
	Next
EndFunc   ;==>Fx_Sparks

; =====================================================================================
;  EMETTEUR : Fx.godLight(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:370](Fx.hx#L370)) :
;
;      var col = Color.saturationInt(col, 0.5);
;      var a = 70;
;      var ar = a * 3.14/180;
;      for(i in 0...40) {
;          var p = new Particle(iso.sprite.x -8 + rnd(0,6,true), iso.sprite.y - 17 + rnd(0,20));
;          p.drawBox(20,1, Color.lighten(col, 0.7), rnd(0.3, 0.6));
;          p.reset();
;          p.delay = i*2 + rnd(0,5);
;          p.rotation = a;
;          var s = rnd(0.2, 0.3);
;          p.dx = Math.cos(ar)*s;
;          p.dy = Math.sin(ar)*s;
;          p.alpha = 0;
;          p.da = 0.05;
;          //p.frictY = 0.9;
;          p.life = irnd(20,40);
;          p.filters = [ new flash.filters.BlurFilter(8,8) ];
;          register(p);            // BlendMode.ADD
;      }
;
;  Un rideau de quarante rayons obliques qui descend sur le sprite pendant ~2.7 s.
;  Le pave $CFG_GODLIGHT_* dans Utils.au3 detaille les six traits a ne pas lisser
;  (l'etalement en i*2, la vitesse minuscule SANS friction, le fondu entrant plus
;  long que la vie minimale, l'orientation calee sur la direction, la dispersion
;  asymetrique, et la teinte portee par la boite) plus les ecarts assumes sur
;  saturationInt et sur le BlurFilter par particule.
;
;  Premier effet porte dont la boite est teintee sans etre celle d'un point : les
;  rayons sont des traits pales, et comme leur seul filtre est un BlurFilter - qui
;  n'a pas de teinte propre - le halo prend exactement leur couleur. D'ou la
;  variante $PAL_VAR_GODLIGHT.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le moteur n'a pas de scene isometrique. L'ancrage est
;     le sprite NU (les -8 / -17 du source sont conserves ici).
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante.
;   - `count` s'ouvre en parametre, comme pour cry : la valeur du Haxe reste le
;     defaut, mais l'etalement de 80 frames se juge mieux en pouvant le reduire.
; =====================================================================================
Func Fx_GodLight($fX, $fY, $iColor = -1, $iCount = $CFG_GODLIGHT_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_GODLIGHT, $FX_COL_GODLIGHT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; ar est constant : direction de tir ET orientation de la boite sont les memes
	; pour tout le lot. Deux appels trigo pour quarante particules.
	Local $fDirX = Cos($CFG_GODLIGHT_ANGLE_RAD)    ; cos(ar)
	Local $fDirY = Sin($CFG_GODLIGHT_ANGLE_RAD)    ; sin(ar)

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne sur le Haxe : position (X signe,
		; puis Y non signe), alpha du remplissage, delai, vitesse, duree de vie.
		Local $fPx = $fX + $CFG_GODLIGHT_OFFSET_X + Utils_Rnd(0, $CFG_GODLIGHT_SPREAD_X, True) ; rnd(0,6,true)
		Local $fPy = $fY + $CFG_GODLIGHT_OFFSET_Y + Random(0, $CFG_GODLIGHT_SPREAD_Y)          ; rnd(0,20)
		Local $fFillAlpha = Random($CFG_GODLIGHT_ALPHA_MIN, $CFG_GODLIGHT_ALPHA_MAX)           ; rnd(0.3,0.6)
		Local $fDelay = $i * $CFG_GODLIGHT_DELAY_STEP + Random(0, $CFG_GODLIGHT_DELAY_RND)     ; i*2 + rnd(0,5)
		Local $fSpeed = Random($CFG_GODLIGHT_SPEED_MIN, $CFG_GODLIGHT_SPEED_MAX)               ; rnd(0.2,0.3)
		Local $fLife = Random($CFG_GODLIGHT_LIFE_MIN, $CFG_GODLIGHT_LIFE_MAX, 1)               ; irnd(20,40)

		Particle_Spawn( _
				$fPx, _                                ; x - 8 + rnd(0,6,true)
				$fPy, _                                ; y - 17 + rnd(0,20)
				$fDirX * $fSpeed, _                    ; dx = cos(ar)*s
				$fDirY * $fSpeed, _                    ; dy = sin(ar)*s
				$CFG_GODLIGHT_BOX_WIDTH, _             ; drawBox largeur 20
				$CFG_GODLIGHT_BOX_HEIGHT, _            ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(20,40)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_GODLIGHT_DA, _                    ; p.da = 0.05
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : la ligne 0.9 est en commentaire
				$CFG_GODLIGHT_ANGLE_RAD, _             ; rotation = a (70 degres)
				0, _                                   ; dr = 0
				$fDelay)                               ; delay = i*2 + rnd(0,5)
	Next
EndFunc   ;==>Fx_GodLight

; =====================================================================================
;  EMETTEUR : Fx.illuminate(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:395](Fx.hx#L395)) :
;
;      var col = Color.saturationInt(col, 0.5);
;      var a = 70;
;      var ar = a * 3.14/180;
;      for(i in 0...20) {
;          var p = new Particle(iso.sprite.x -10 + rnd(0,6,true), iso.sprite.y - 30 + rnd(0,20));
;          p.drawBox(20,1, Color.lighten(col, 0.7), rnd(0.3, 0.6));
;          p.reset();
;          p.delay = rnd(0,5);
;          p.rotation = a;
;          var s = rnd(0.2, 0.3);
;          p.dx = Math.cos(ar)*s;
;          p.dy = Math.sin(ar)*s;
;          p.alpha = 0;
;          p.da = 0.05;
;          //p.frictY = 0.9;
;          p.life = irnd(20,40);
;          p.filters = [ new flash.filters.BlurFilter(8,8) ];
;          register(p);
;      }
;
;      for(i in 0...20) {
;          var p = new Particle(iso.sprite.x + rnd(0,8,true), iso.sprite.y + 3 + rnd(0,8));
;          p.drawBox(1,1, Color.lighten(col, 0.9), rnd(0.5, 1));
;          p.reset();
;          p.delay = rnd(0,5);
;          p.dy = -rnd(0.2, 0.7);
;          p.gx = 0.02;
;          p.life = irnd(10,30);
;          p.filters = [ new flash.filters.GlowFilter(Color.lighten(col,0.3), 1, 4,4, 6) ];
;          register(p);
;      }
;
;  Le rideau de godLight en flash court, DOUBLE d'un nuage de poussieres qui montent
;  en derivant. Premier effet porte a deux boucles, et premier a utiliser gx.
;
;  Le pave $CFG_ILLUM_* dans Utils.au3 detaille les trois ecarts de la boucle 1 avec
;  godLight (delai sans i*2, moitie des rayons, ancrage plus haut) et les cinq
;  traits de la boucle 2 - dont les deux qui font l'effet : gx = 0.02 JAMAIS amorti
;  (donc une derive qui s'accumule en courbe) et un dy negatif SANS gy, donc des
;  poussieres qui ne retombent jamais.
;
;  Differences de SIGNATURE avec le Haxe : les memes que Fx_GodLight (iso devient
;  (x, y), col devient un index de palette). Les deux comptes ne sont PAS ouverts en
;  parametre : ils sont couples (20 rayons + 20 poussieres forment l'effet), les
;  regler separement ne repondrait a aucun usage.
; =====================================================================================
Func Fx_Illuminate($fX, $fY, $iColor = -1)
	; Deux variantes de palette pour un seul effet : les rayons partagent celle de
	; godLight (meme formule de couleur), les poussieres ont la leur.
	Local $iSlotRay = Engine_ResolveSlot($iColor, $PAL_VAR_GODLIGHT, $FX_COL_ILLUM_RAY)
	Local $iSlotDot = Engine_ResolveSlot($iColor, $PAL_VAR_ILLUM_DOT, $FX_COL_ILLUM_DOT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; ---- Boucle 1 : les rayons ------------------------------------------------------
	; Meme angle et memes reglages de trait que godLight : les constantes
	; $CFG_GODLIGHT_* sont reutilisees telles quelles, seuls l'ancrage, le compte et
	; le delai changent.
	Local $fDirX = Cos($CFG_GODLIGHT_ANGLE_RAD)    ; cos(ar)
	Local $fDirY = Sin($CFG_GODLIGHT_ANGLE_RAD)    ; sin(ar)

	For $i = 0 To $CFG_ILLUM_RAY_COUNT - 1
		; Ordre des tirages recopie ligne a ligne sur le Haxe.
		Local $fPx = $fX + $CFG_ILLUM_RAY_OFFSET_X + Utils_Rnd(0, $CFG_GODLIGHT_SPREAD_X, True) ; rnd(0,6,true)
		Local $fPy = $fY + $CFG_ILLUM_RAY_OFFSET_Y + Random(0, $CFG_GODLIGHT_SPREAD_Y)          ; rnd(0,20)
		Local $fFillAlpha = Random($CFG_GODLIGHT_ALPHA_MIN, $CFG_GODLIGHT_ALPHA_MAX)            ; rnd(0.3,0.6)
		Local $fDelay = Random(0, $CFG_ILLUM_RAY_DELAY_RND)                                     ; rnd(0,5)
		Local $fSpeed = Random($CFG_GODLIGHT_SPEED_MIN, $CFG_GODLIGHT_SPEED_MAX)                ; rnd(0.2,0.3)
		Local $fLife = Random($CFG_GODLIGHT_LIFE_MIN, $CFG_GODLIGHT_LIFE_MAX, 1)                ; irnd(20,40)

		Particle_Spawn( _
				$fPx, _                                ; x - 10 + rnd(0,6,true)
				$fPy, _                                ; y - 30 + rnd(0,20)
				$fDirX * $fSpeed, _                    ; dx = cos(ar)*s
				$fDirY * $fSpeed, _                    ; dy = sin(ar)*s
				$CFG_GODLIGHT_BOX_WIDTH, _             ; drawBox largeur 20
				$CFG_GODLIGHT_BOX_HEIGHT, _            ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(20,40)
				$iSlotRay, _
				0, _                                   ; p.alpha = 0
				$CFG_GODLIGHT_DA, _                    ; p.da = 0.05
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : idem
				$CFG_GODLIGHT_ANGLE_RAD, _             ; rotation = a (70 degres)
				0, _                                   ; dr = 0
				$fDelay)                               ; delay = rnd(0,5)
	Next

	; ---- Boucle 2 : les poussieres ---------------------------------------------------
	For $i = 0 To $CFG_ILLUM_DOT_COUNT - 1
		Local $fDx = $fX + Utils_Rnd(0, $CFG_ILLUM_DOT_SPREAD_X, True)                  ; rnd(0,8,true)
		Local $fDy = $fY + $CFG_ILLUM_DOT_OFFSET_Y + Random(0, $CFG_ILLUM_DOT_SPREAD_Y) ; y + 3 + rnd(0,8)
		Local $fDotAlpha = Random($CFG_ILLUM_DOT_ALPHA_MIN, $CFG_ILLUM_DOT_ALPHA_MAX)   ; rnd(0.5,1)
		Local $fDotDelay = Random(0, $CFG_ILLUM_RAY_DELAY_RND)                          ; rnd(0,5)
		Local $fRise = -Random($CFG_ILLUM_DOT_SPEED_MIN, $CFG_ILLUM_DOT_SPEED_MAX)      ; -rnd(0.2,0.7)
		Local $fDotLife = Random($CFG_ILLUM_DOT_LIFE_MIN, $CFG_ILLUM_DOT_LIFE_MAX, 1)   ; irnd(10,30)

		Local $iP = Particle_Spawn( _
				$fDx, _                                ; x + rnd(0,8,true)
				$fDy, _                                ; y + 3 + rnd(0,8)
				0, _                                   ; dx : reset() l'a mis a 0, gx fera tout
				$fRise, _                              ; dy = -rnd(0.2,0.7)
				$CFG_ILLUM_DOT_BOX_WIDTH, _            ; drawBox largeur 1
				$CFG_ILLUM_DOT_BOX_HEIGHT, _           ; drawBox hauteur 1
				$fDotLife, _                           ; life = irnd(10,30)
				$iSlotDot, _
				1, _                                   ; alpha : ni alpha = 0 ni da ici
				0, _                                   ; da = 0
				$fDotAlpha, _                          ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDotDelay, _                          ; delay = rnd(0,5)
				$CFG_ILLUM_DOT_GRAVITY_X, _            ; gx = 0.02 - la derive laterale
				0)                                     ; gy = 0 : elles ne retombent pas
		; Seules les POUSSIERES ont un halo : les rayons de la boucle 1 ne portent
		; qu'un BlurFilter, exactement comme ceux de godLight.
		Particle_SetGlow($iP)                          ; GlowFilter(lighten(col,0.3),1, 4,4, 6)
	Next
EndFunc   ;==>Fx_Illuminate

; =====================================================================================
;  EMETTEUR : Fx.objectShine(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:569](Fx.hx#L569)) :
;
;      var col = Color.saturationInt(col,0.5);
;
;      for(i in 0...2) {
;          var p = new Particle(iso.getFeet().x + rnd(0,4,true), iso.getFeet().y - rnd(0,10));
;          p.drawBox(1,1, Color.lighten( col ,0.9 ), rnd(0.5, 1));
;          p.reset();
;          p.delay = rnd(0,10);
;          p.dy = -rnd(0.2, 0.4);
;          p.life = irnd(10,30);
;          p.filters = [ new flash.filters.GlowFilter(Color.lighten(col,0.3),0.5, 4,4, 6) ];
;          register(p);
;      }
;
;  Le plus petit effet de Fx.hx : deux points 1x1 qui montent lentement au-dessus des
;  pieds. Le pave $CFG_OBJSHINE_* dans Utils.au3 explique pourquoi ces deux points
;  suffisent dans le jeu (l'effet est rejoue UNE FRAME SUR DEUX tant que l'objet
;  ramasse est visible, soit ~30 points/s) et detaille la dispersion asymetrique, la
;  montee la plus lente de la famille shine, et l'ecart assume sur l'alpha 0.5 du
;  GlowFilter.
;
;  Meme couleur que les poussieres d'illuminate : la variante $PAL_VAR_ILLUM_DOT est
;  reutilisee telle quelle, cf. le pave "VARIANTES" dans Utils.au3.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le moteur n'a pas de scene isometrique. L'appelant
;     fournit le point des PIEDS, que le Haxe lit par iso.getFeet().
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante (le
;     jeu passe un jaune fixe, 0xFFDF00).
;   - `count` s'ouvre en parametre, comme pour cry et godLight : le 2 du source reste
;     le defaut, mais la forme se juge mieux sans avoir a maintenir le clic.
; =====================================================================================
Func Fx_ObjectShine($fX, $fY, $iColor = -1, $iCount = $CFG_OBJSHINE_COUNT)
	; Meme formule de couleur que les poussieres d'illuminate : boite eclaircie de
	; 0.9, halo de 0.3. La couleur source, elle, est propre a l'effet.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_ILLUM_DOT, $FX_COL_OBJSHINE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne sur le Haxe : position (X signe,
		; puis Y non signe et SOUSTRAIT), alpha du remplissage, delai, montee, vie.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_OBJSHINE_SPREAD_X, True)                ; rnd(0,4,true)
		Local $fPy = $fY - Random(0, $CFG_OBJSHINE_SPREAD_Y)                         ; - rnd(0,10)
		Local $fFillAlpha = Random($CFG_OBJSHINE_ALPHA_MIN, $CFG_OBJSHINE_ALPHA_MAX)  ; rnd(0.5,1)
		Local $fDelay = Random(0, $CFG_OBJSHINE_DELAY_RND)                           ; rnd(0,10)
		Local $fRise = -Random($CFG_OBJSHINE_SPEED_MIN, $CFG_OBJSHINE_SPEED_MAX)      ; -rnd(0.2,0.4)
		Local $fLife = Random($CFG_OBJSHINE_LIFE_MIN, $CFG_OBJSHINE_LIFE_MAX, 1)      ; irnd(10,30)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; feet.x + rnd(0,4,true)
				$fPy, _                                ; feet.y - rnd(0,10)
				0, _                                   ; dx : reset() met 0, rien ne le pose
				$fRise, _                              ; dy = -rnd(0.2,0.4)
				$CFG_OBJSHINE_BOX_WIDTH, _             ; drawBox largeur 1
				$CFG_OBJSHINE_BOX_HEIGHT, _            ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(10,30)
				$iSlot, _
				1, _                                   ; alpha : ni alpha = 0 ni da ici
				0, _                                   ; da = 0
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = rnd(0,10)
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : les points ne retombent pas
		Particle_SetGlow($iP)                          ; GlowFilter(lighten(col,0.3),0.5, 4,4, 6)
	Next
EndFunc   ;==>Fx_ObjectShine

; =====================================================================================
;  EMETTEUR : Fx.shine(iso, col, ?dx=0)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:585](Fx.hx#L585)) :
;
;      var col = Color.saturationInt(col,0.5);
;
;      for(i in 0...20) {
;          var p = new Particle(iso.sprite.x + rnd(0,8,true) + dx, iso.sprite.y + 24 - rnd(0,10));
;          p.drawBox(1,1, Color.lighten( col ,0.9 ), rnd(0.5, 1));
;          p.reset();
;          p.delay = rnd(0,10);
;          p.dy = -rnd(0.2, 0.7);
;          p.life = irnd(10,30);
;          p.filters = [ new flash.filters.GlowFilter(Color.lighten(col,0.3),1, 4,4, 6) ];
;          register(p);
;      }
;
;  objectShine en dix fois plus dense, et joue en un seul coup : une colonne de vingt
;  points qui s'allume sous le personnage et remonte le long de lui. Le pave
;  $CFG_SHINE_* dans Utils.au3 detaille l'ancrage sous le sprite (+24), la montee plus
;  rapide qui exploite ce decalage, et le tableau des ecarts avec les deux autres
;  membres de la famille.
;
;  Meme couleur qu'objectShine : la variante $PAL_VAR_ILLUM_DOT.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : l'ancrage est le sprite NU (le +24 du source est
;     conserve ici, c'est lui qui descend aux pieds).
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante.
;   - `dx` devient $fOffX, place apres $iCount pour suivre l'ordre de Fx_Sparks
;     (couleur, compte, puis decalages). Defaut 0 comme dans le source.
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_Shine($fX, $fY, $iColor = -1, $iCount = $CFG_SHINE_COUNT, $fOffX = 0)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_ILLUM_DOT, $FX_COL_SHINE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Le dx du Haxe ne depend pas de i : il s'ajoute une fois pour tout le lot.
	Local $fBaseX = $fX + $fOffX
	Local $fBaseY = $fY + $CFG_SHINE_OFFSET_Y      ; sprite.y + 24 : sous le sprite

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne sur le Haxe.
		Local $fPx = $fBaseX + Utils_Rnd(0, $CFG_SHINE_SPREAD_X, True)            ; rnd(0,8,true)
		Local $fPy = $fBaseY - Random(0, $CFG_SHINE_SPREAD_Y)                     ; - rnd(0,10)
		Local $fFillAlpha = Random($CFG_SHINE_ALPHA_MIN, $CFG_SHINE_ALPHA_MAX)     ; rnd(0.5,1)
		Local $fDelay = Random(0, $CFG_SHINE_DELAY_RND)                           ; rnd(0,10)
		Local $fRise = -Random($CFG_SHINE_SPEED_MIN, $CFG_SHINE_SPEED_MAX)         ; -rnd(0.2,0.7)
		Local $fLife = Random($CFG_SHINE_LIFE_MIN, $CFG_SHINE_LIFE_MAX, 1)         ; irnd(10,30)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; sprite.x + rnd(0,8,true) + dx
				$fPy, _                                ; sprite.y + 24 - rnd(0,10)
				0, _                                   ; dx : reset() met 0
				$fRise, _                              ; dy = -rnd(0.2,0.7)
				$CFG_SHINE_BOX_WIDTH, _                ; drawBox largeur 1
				$CFG_SHINE_BOX_HEIGHT, _               ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(10,30)
				$iSlot, _
				1, _                                   ; alpha : ni alpha = 0 ni da ici
				0, _                                   ; da = 0
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = rnd(0,10)
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : les points ne retombent pas
		Particle_SetGlow($iP)                          ; GlowFilter(lighten(col,0.3),1, 4,4, 6)
	Next
EndFunc   ;==>Fx_Shine

; =====================================================================================
;  EMETTEUR : Fx.shineMC(mc, x, y, col, n)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:601](Fx.hx#L601)) :
;
;      var col = Color.saturationInt(col,0.5);
;
;      for(i in 0...n) {
;          var p = new Particle(x + rnd(0,6,true), y + rnd(0,5));
;          p.drawBox(1,1, Color.lighten( col ,0.3 ), rnd(0.5, 1));
;          p.reset();
;          p.delay = i*2;
;          p.alpha = 0;
;          p.da = 0.1;
;          p.dy = -rnd(0.2, 0.7);
;          p.gx = rnd(0, 0.05);
;          p.life = irnd(10,30);
;          p.filters = [ new flash.filters.GlowFilter(col,1, 8,8, 5) ];
;          registerInto(mc, p);
;      }
;
;  La variante "interface" de la famille shine : le jeu la pose sur la jauge du HUD,
;  pas sur un personnage. Le pave $CFG_SHINEMC_* dans Utils.au3 detaille les quatre
;  traits qui la separent des deux autres - le balayage regulier en i*2, le fondu
;  entrant, le gx tire PAR POINT (donc une derive qui s'evase au lieu de rester
;  parallele comme dans illuminate), et la dispersion en Y vers le BAS - plus les
;  deux ecarts assumes (le conteneur d'accueil et la force du glow).
;
;  Premier effet porte dont la boite est plus SOMBRE que son halo : d'ou la variante
;  $PAL_VAR_SHINE_MC.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `mc` disparait : registerInto(mc, p) route la particule vers un conteneur
;     d'affichage donne, le moteur n'a qu'un calque et un blend global (cf. le pave
;     $CFG_SHINEMC_* dans Utils.au3).
;   - (x, y) etaient DEJA des coordonnees libres dans le Haxe : rien a adapter, c'est
;     le seul effet de la famille dans ce cas.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante (le
;     jeu passe 0xFFC600 ou 0xFFFFFF).
;   - `n` garde sa place mais prend un defaut : 10, la valeur des deux sites d'appel.
; =====================================================================================
Func Fx_ShineMC($fX, $fY, $iColor = -1, $iCount = $CFG_SHINEMC_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SHINE_MC, $FX_COL_SHINEMC)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne sur le Haxe : position (X signe,
		; puis Y non signe et ADDITIF), alpha du remplissage, montee, derive, vie.
		; delay = i*2 ne tire rien.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_SHINEMC_SPREAD_X, True)                ; rnd(0,6,true)
		Local $fPy = $fY + Random(0, $CFG_SHINEMC_SPREAD_Y)                         ; + rnd(0,5)
		Local $fFillAlpha = Random($CFG_SHINEMC_ALPHA_MIN, $CFG_SHINEMC_ALPHA_MAX)   ; rnd(0.5,1)
		Local $fRise = -Random($CFG_SHINEMC_SPEED_MIN, $CFG_SHINEMC_SPEED_MAX)       ; -rnd(0.2,0.7)
		Local $fDrift = Random(0, $CFG_SHINEMC_GRAVITY_X)                            ; rnd(0,0.05)
		Local $fLife = Random($CFG_SHINEMC_LIFE_MIN, $CFG_SHINEMC_LIFE_MAX, 1)       ; irnd(10,30)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; x + rnd(0,6,true)
				$fPy, _                                ; y + rnd(0,5)
				0, _                                   ; dx : reset() met 0, gx fera tout
				$fRise, _                              ; dy = -rnd(0.2,0.7)
				$CFG_SHINEMC_BOX_WIDTH, _              ; drawBox largeur 1
				$CFG_SHINEMC_BOX_HEIGHT, _             ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(10,30)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_SHINEMC_DA, _                     ; p.da = 0.1
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$i * $CFG_SHINEMC_DELAY_STEP, _        ; delay = i*2
				$fDrift, _                             ; gx = rnd(0,0.05) - propre a CE point
				0)                                     ; gy = 0 : les points ne retombent pas
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 8,8, 5)
	Next
EndFunc   ;==>Fx_ShineMC

; =====================================================================================
;  EMETTEUR : Fx.column(x, y1, y2, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:777](Fx.hx#L777)) :
;
;      var n = 0;
;      var y = y2;
;      while( y>=y1 ) {
;          // smoke
;          back();
;          for(i in 0...20) {
;              var pt = Iso.isoToScreenStatic(x,y);
;              var p = new Particle(pt.x + rnd(0,8,true), pt.y + 24 - rnd(0,4));
;              p.reset();
;              p.drawBox(irnd(2,5),irnd(2,5), 0x171C20, rnd(0.4, 0.9));
;              p.gx = 0.03;
;              p.dr = rnd(5,20,true);
;              p.dy = -rnd(0.3, 0.4);
;              p.delay = n*1 + rnd(0,15);
;              p.life = irnd(0,16);
;              p.filters = [ new flash.filters.BlurFilter(4,4) ];
;              register(p, BlendMode.NORMAL);
;          }
;
;          front();
;          // fire
;          for(i in 0...10) {
;              var pt = Iso.isoToScreenStatic(x,y);
;              var p = new Particle(pt.x + rnd(0,8,true), pt.y + 24 - rnd(0,8));
;              p.reset();
;              p.drawBox(1,irnd(1,8), col);
;              p.dy = -rnd(0.5, 5);
;              p.frictY = 0.9;
;              p.delay = n*1 + rnd(0,5);
;              p.life = irnd(0,16);
;              p.filters = [ new flash.filters.GlowFilter(Color.lighten(col,0.3),1, 4,4, 2) ];
;              register(p);
;          }
;          n++;
;          y--;
;      }
;
;  Une vague de feu qui court le long d'une rangee de la grille isometrique : 20 boites
;  de fumee sombres en rotation derriere, 10 traits de feu colores devant, et une case
;  de plus par frame Flash. Le pave $CFG_COLUMN_* dans Utils.au3 detaille les six
;  points a ne pas lisser - dont les trois qui font l'effet : le delai en n (une VAGUE,
;  pas une gerbe), le pas de case en (+14, -7) pixels ecran qui fait monter la colonne
;  vers la droite, et le rapport de dix entre la vitesse du feu et celle de la fumee -
;  plus les trois ecarts assumes (couleur de fumee fixe et tres sombre sur fond noir,
;  back() / front() sans calques, BlurFilter par particule absent).
;
;  Premier effet porte a utiliser dr : le moteur le supportait deja (Particle.au3
;  recalcule cos / sin par frame quand dr <> 0), aucune brique n'a ete ajoutee. Le dr
;  du Haxe est en DEGRES par frame : la conversion est faite ici, a l'appel.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (x, y1, y2) etaient des coordonnees de GRILLE. Le moteur n'a pas de scene
;     isometrique : (fX, fY) est le point ECRAN de la premiere case - celle de y2, donc
;     l'extremite d'ou part la vague - et les cases suivantes sont deduites du pas
;     isometrique ($CFG_COLUMN_STEP_X / _Y). L'offset +24 du source reste applique ici.
;   - le nombre de cases remplace le couple (y1, y2) : c'est la seule chose que la
;     boucle en tire, et le y2 du jeu depend de la position du professeur.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante (le jeu
;     passe 0xFF8000 ou 0x00FFFF selon l'attaque).
; =====================================================================================
Func Fx_Column($fX, $fY, $iColor = -1, $iCells = $CFG_COLUMN_CELLS)
	; Deux populations, deux variantes : la fumee porte une couleur FIXE, le feu suit
	; la couleur courante.
	Local $iSlotSmoke = Engine_ResolveSlot($iColor, $PAL_VAR_COL_SMOKE)
	Local $iSlotFire = Engine_ResolveSlot($iColor, $PAL_VAR_COL_FIRE, $FX_COL_COLUMN)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $n = 0 To $iCells - 1
		; La case n de la rangee, en pixels ecran. Le Haxe refait un
		; isoToScreenStatic(x, y) par particule pour un resultat constant sur toute la
		; case : ici il est calcule une fois par case.
		Local $fCellX = $fX + $n * $CFG_COLUMN_STEP_X
		Local $fCellY = $fY + $n * $CFG_COLUMN_STEP_Y + $CFG_COLUMN_OFFSET_Y
		Local $fCellDelay = $n * $CFG_COLUMN_DELAY_STEP        ; delay = n*1

		; ---- La fumee (calque du fond dans le Haxe, emise en premier ici) ------------
		For $i = 0 To $CFG_COLUMN_SMOKE_COUNT - 1
			; Ordre des tirages recopie ligne a ligne sur le Haxe : position (X signe,
			; puis Y non signe et SOUSTRAIT), les deux cotes de la boite, l'alpha du
			; remplissage, la rotation, la montee, le delai, la vie.
			Local $fPx = $fCellX + Utils_Rnd(0, $CFG_COLUMN_SMOKE_SPREAD_X, True)  ; rnd(0,8,true)
			Local $fPy = $fCellY - Random(0, $CFG_COLUMN_SMOKE_SPREAD_Y)           ; - rnd(0,4)
			Local $fBoxW = Random($CFG_COLUMN_SMOKE_SIZE_MIN, $CFG_COLUMN_SMOKE_SIZE_MAX, 1) ; irnd(2,5)
			Local $fBoxH = Random($CFG_COLUMN_SMOKE_SIZE_MIN, $CFG_COLUMN_SMOKE_SIZE_MAX, 1) ; irnd(2,5)
			Local $fFillAlpha = Random($CFG_COLUMN_SMOKE_ALPHA_MIN, $CFG_COLUMN_SMOKE_ALPHA_MAX) ; rnd(0.4,0.9)
			; dr = rnd(5,20,true) en degres par frame -> radians, une fois pour toutes.
			Local $fSpin = Utils_Rnd($CFG_COLUMN_SMOKE_SPIN_MIN, $CFG_COLUMN_SMOKE_SPIN_MAX, True) _
					* $UTIL_DEG_TO_RAD
			Local $fRise = -Random($CFG_COLUMN_SMOKE_SPEED_MIN, $CFG_COLUMN_SMOKE_SPEED_MAX) ; -rnd(0.3,0.4)
			Local $fDelay = $fCellDelay + Random(0, $CFG_COLUMN_SMOKE_DELAY_RND)   ; n + rnd(0,15)
			Local $fLife = Random(0, $CFG_COLUMN_LIFE_MAX, 1)                      ; irnd(0,16)

			Particle_Spawn( _
					$fPx, _                                ; pt.x + rnd(0,8,true)
					$fPy, _                                ; pt.y + 24 - rnd(0,4)
					0, _                                   ; dx : reset() met 0, gx fera tout
					$fRise, _                              ; dy = -rnd(0.3,0.4)
					$fBoxW, _                              ; drawBox largeur irnd(2,5)
					$fBoxH, _                              ; drawBox hauteur irnd(2,5)
					$fLife, _                              ; life = irnd(0,16) - peut valoir 0
					$iSlotSmoke, _
					1, _                                   ; alpha : plein des la naissance
					0, _                                   ; da : aucun fondu entrant ici
					$fFillAlpha, _                         ; alpha du drawBox
					1, _                                   ; frictX : reset() met 1
					1, _                                   ; frictY : reset() met 1
					0, _                                   ; rotation de depart : non posee
					$fSpin, _                              ; dr = rnd(5,20,true), en radians
					$fDelay, _                             ; delay = n + rnd(0,15)
					$CFG_COLUMN_SMOKE_GRAVITY_X, _         ; gx = 0.03 - derive laterale
					0)                                     ; gy = 0 : reset() l'a annulee
		Next

		; ---- Le feu (calque de devant, emis apres pour passer par-dessus) ------------
		For $i = 0 To $CFG_COLUMN_FIRE_COUNT - 1
			; Ordre des tirages : position (X signe, Y non signe et soustrait), hauteur
			; de la boite, montee, delai, vie. drawBox n'a pas d'alpha ici : le defaut
			; de mt.deepnight.Particle.drawBox est 1.0.
			Local $fFx = $fCellX + Utils_Rnd(0, $CFG_COLUMN_FIRE_SPREAD_X, True)   ; rnd(0,8,true)
			Local $fFy = $fCellY - Random(0, $CFG_COLUMN_FIRE_SPREAD_Y)            ; - rnd(0,8)
			Local $fFireH = Random($CFG_COLUMN_FIRE_HEIGHT_MIN, $CFG_COLUMN_FIRE_HEIGHT_MAX, 1) ; irnd(1,8)
			Local $fJet = -Random($CFG_COLUMN_FIRE_SPEED_MIN, $CFG_COLUMN_FIRE_SPEED_MAX) ; -rnd(0.5,5)
			Local $fFireDelay = $fCellDelay + Random(0, $CFG_COLUMN_FIRE_DELAY_RND) ; n + rnd(0,5)
			Local $fFireLife = Random(0, $CFG_COLUMN_LIFE_MAX, 1)                  ; irnd(0,16)

			Local $iP = Particle_Spawn( _
					$fFx, _                                ; pt.x + rnd(0,8,true)
					$fFy, _                                ; pt.y + 24 - rnd(0,8)
					0, _                                   ; dx : reset() met 0
					$fJet, _                               ; dy = -rnd(0.5,5)
					$CFG_COLUMN_FIRE_BOX_WIDTH, _          ; drawBox largeur 1
					$fFireH, _                             ; drawBox hauteur irnd(1,8)
					$fFireLife, _                          ; life = irnd(0,16)
					$iSlotFire, _
					1, _                                   ; alpha : plein des la naissance
					0, _                                   ; da : aucun fondu entrant ici
					1, _                                   ; alpha du drawBox : defaut 1.0
					1, _                                   ; frictX : reset() met 1
					$CFG_COLUMN_FIRE_FRICTION_Y, _         ; frictY = 0.9 - le jet retombe
					0, _                                   ; rotation : le Haxe n'en pose pas
					0, _                                   ; dr = 0 : seule la fumee tourne
					$fFireDelay, _                         ; delay = n + rnd(0,5)
					0, _                                   ; gx = 0
					0)                                     ; gy = 0 : reset() l'a annulee
			; Seul le FEU a un halo : la fumee ne porte qu'un BlurFilter.
			Particle_SetGlow($iP)                      ; GlowFilter(lighten(col,0.3),1, 4,4, 2)
		Next
	Next
EndFunc   ;==>Fx_Column

; =====================================================================================
;  EMETTEUR : Fx.buff(iso)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:818](Fx.hx#L818)) :
;
;      var pt = iso.getHead();
;      for(i in 0...2) {
;          var dist = rnd(5,10);
;          var p = new Particle(pt.x+rnd(6,8,true), pt.y+rnd(0,12,true));
;          p.drawBox(1,1, 0xFFFF80, rnd(0.6,1));
;          p.dx = rnd(0.1, 0.3, true);
;          p.dy = rnd(0.1, 0.3, true);
;          p.frictX = 1;
;          p.frictY = 1;
;          p.life = rnd(5, 15);
;          p.alpha = 0;
;          p.da = 0.1;
;          p.filters = [
;              new flash.filters.GlowFilter(0xFFCC00,0.7, 4,4, 8),
;          ];
;          register(p);
;      }
;      iso.sprite.filters = [
;          new flash.filters.GlowFilter(0xFFFF80,0.5, 2,2, 4),
;          new flash.filters.GlowFilter(0xFFBE37,0.5, 8,8, 2),
;      ];
;
;  Deux etincelles jaune pale de part et d'autre de la tete d'un personnage buffe. Le
;  pave $CFG_BUFF_* dans Utils.au3 detaille les traits a ne pas lisser. Le mouvement
;  est le plus simple du lot : une DERIVE de +/-0,3 px/frame dans un des quatre
;  quadrants, sans aucun amortissement (`frictX = frictY = 1` sont poses explicitement
;  dans le source), et SANS GRAVITE - les deux etincelles restent a hauteur de tete,
;  elles ne retombent pas. Le pave detaille aussi le tirage mort de `dist`, la
;  dispersion en X qui exclut le zero, et les deux ecarts assumes (le halo pose sur le
;  SPRITE du personnage, absent, et les deux couleurs fixes que la touche num +
;  n'affecte pas).
;
;  Deuxieme effet porte, apres objectShine, qui ne s'evalue pas sur un appel isole : le
;  jeu le rejoue une frame sur QUATRE tant que l'etat dure (~15 points/s), regime que
;  le clic maintenu de la demo reproduit.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur iso.getHead(), la TETE du sprite.
;     L'appelant fournit ce point deja resolu.
;   - `col` n'existe pas dans le source : les deux couleurs sont cablees. L'index de
;     palette est quand meme accepte pour garder la convention des emetteurs, mais la
;     variante $PAL_VAR_BUFF l'ignore - c'est voulu, et documente cote palette.
;   - `count` s'ouvre en parametre comme partout ailleurs : deux points ne suffisent
;     pas a juger la forme sans maintenir le clic.
; =====================================================================================
Func Fx_Buff($fX, $fY, $iColor = -1, $iCount = $CFG_BUFF_COUNT)
	; La variante porte deux couleurs fixes : l'index de couleur ne change rien, seule
	; la convention d'appel est respectee.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_BUFF)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; `var dist = rnd(5,10)` : tire, puis jamais utilise dans le source. Le tirage
		; est conserve pour que l'ordre reste comparable ligne a ligne, et son resultat
		; jete comme dans le Haxe.
		Random($CFG_BUFF_DIST_MIN, $CFG_BUFF_DIST_MAX)

		; Ordre des tirages recopie ligne a ligne : position (X signe hors du zero, Y
		; signe), alpha du remplissage, vitesse X, vitesse Y, vie.
		Local $fPx = $fX + Utils_Rnd($CFG_BUFF_SPREAD_X_MIN, $CFG_BUFF_SPREAD_X_MAX, True) ; rnd(6,8,true)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_BUFF_SPREAD_Y, True)                    ; rnd(0,12,true)
		Local $fFillAlpha = Random($CFG_BUFF_ALPHA_MIN, $CFG_BUFF_ALPHA_MAX)          ; rnd(0.6,1)
		Local $fDx = Utils_Rnd($CFG_BUFF_SPEED_MIN, $CFG_BUFF_SPEED_MAX, True)        ; rnd(0.1,0.3,true)
		Local $fDy = Utils_Rnd($CFG_BUFF_SPEED_MIN, $CFG_BUFF_SPEED_MAX, True)        ; rnd(0.1,0.3,true)
		Local $fLife = Random($CFG_BUFF_LIFE_MIN, $CFG_BUFF_LIFE_MAX)                 ; rnd(5,15)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; pt.x + rnd(6,8,true)
				$fPy, _                                ; pt.y + rnd(0,12,true)
				$fDx, _                                ; dx = rnd(0.1,0.3,true)
				$fDy, _                                ; dy = rnd(0.1,0.3,true)
				$CFG_BUFF_BOX_WIDTH, _                 ; drawBox largeur 1
				$CFG_BUFF_BOX_HEIGHT, _                ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(5,15)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_BUFF_DA, _                        ; p.da = 0.1
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX = 1 - pose explicitement
				1, _                                   ; frictY = 1 - pose explicitement
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				0, _                                   ; delay : aucun ici
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : reset() automatique
		Particle_SetGlow($iP)                          ; GlowFilter(0xFFCC00,0.7, 4,4, 8)
	Next
EndFunc   ;==>Fx_Buff

; =====================================================================================
;  EMETTEUR : Fx.surprise(iso, ?col=0xFFFFFF)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:845](Fx.hx#L845)) :
;
;      for( i in 0...5 ) {
;          var a = -50 - i*30;
;          var ar = rad(a);
;          var p = new Particle(iso.sprite.x + Math.cos(ar)*5,
;                               iso.sprite.y + Math.sin(ar)*5 + iso.headY );
;          p.drawBox(irnd(3,5),1, col);
;          p.reset();
;          p.life = 5;
;          p.moveAng(ar, rnd(2,3));
;          p.frictX = p.frictY = 0.7;
;          p.rotation = a;
;          p.filters = [ new flash.filters.GlowFilter(col,0.7, 4,4, 1) ];
;          register(p);
;      }
;
;  Le "!" de bande dessinee : cinq traits en eventail au-dessus de la tete, l'effet le
;  plus appele du jeu (une trentaine de sites). Le pave $CFG_SURPRISE_* dans Utils.au3
;  detaille les cinq traits a ne pas lisser - dont les deux qui le distinguent de tous
;  les autres portes : ses directions sont FIXES (aucun aleatoire angulaire) et il nait
;  DECOLLE du centre, a 5 px vers l'exterieur, la ou l'explosion nait a l'oppose de sa
;  direction. C'est aussi le plus bref des portes : life = 5 sous une friction de 0.7.
;
;  Premier effet porte a utiliser les DEUX facteurs degres -> radians : sa direction
;  passe par le rad() du Haxe ($UTIL_LIB_RAD, avec son 3.1416), son orientation de
;  boite par la conversion exacte de Flash ($UTIL_DEG_TO_RAD). Cf. le pave de ces deux
;  constantes dans Utils.au3.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur le sprite NU puis ajoute iso.headY, qui
;     depend du type de personnage. L'appelant fournit le point deja resolu.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante (le jeu
;     passe le blanc par defaut, ou 0xFF6000 pour l'attaque du professeur).
; =====================================================================================
Func Fx_Surprise($fX, $fY, $iColor = -1, $iCount = $CFG_SURPRISE_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_SURPRISE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; a = -50 - i*30, en degres. Deux conversions, cf. l'en-tete : ar pour la
		; direction (le rad() du Haxe), l'exacte pour l'orientation de la boite.
		Local $fAngleDeg = $CFG_SURPRISE_ANGLE_BASE + $i * $CFG_SURPRISE_ANGLE_STEP
		Local $fAr = $fAngleDeg * $UTIL_LIB_RAD
		Local $fCos = Cos($fAr)
		Local $fSin = Sin($fAr)

		; Ordre des tirages recopie ligne a ligne : la largeur de la boite, puis la
		; vitesse de moveAng. La position ne tire rien.
		Local $fBoxW = Random($CFG_SURPRISE_SIZE_MIN, $CFG_SURPRISE_SIZE_MAX, 1) ; irnd(3,5)
		Local $fSpeed = Random($CFG_SURPRISE_SPEED_MIN, $CFG_SURPRISE_SPEED_MAX) ; rnd(2,3)

		Local $iP = Particle_Spawn( _
				$fX + $fCos * $CFG_SURPRISE_BIRTH_DIST, _  ; x + cos(ar)*5
				$fY + $fSin * $CFG_SURPRISE_BIRTH_DIST, _  ; y + sin(ar)*5 + headY
				$fCos * $fSpeed, _                     ; moveAng : dx = cos(ar)*s
				$fSin * $fSpeed, _                     ; moveAng : dy = sin(ar)*s
				$fBoxW, _                              ; drawBox largeur irnd(3,5)
				$CFG_SURPRISE_BOX_HEIGHT, _            ; drawBox hauteur 1
				$CFG_SURPRISE_LIFE, _                  ; life = 5
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				1, _                                   ; alpha du drawBox : defaut 1.0
				$CFG_SURPRISE_FRICTION, _              ; frictX = 0.7
				$CFG_SURPRISE_FRICTION, _              ; frictY = 0.7
				$fAngleDeg * $UTIL_DEG_TO_RAD, _       ; rotation = a (degres exacts)
				0, _                                   ; dr = 0
				0, _                                   ; delay : aucun ici
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : reset() l'a annulee
		Particle_SetGlow($iP)                          ; GlowFilter(col,0.7, 4,4, 1)
	Next
EndFunc   ;==>Fx_Surprise

; =====================================================================================
;  EMETTEUR : Fx.risingDots(x, y, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1044](Fx.hx#L1044)) :
;
;      var n = 20;
;      for(i in 0...n) {
;          var p = new Particle(x + rnd(0,3,true), y - rnd(0,4));
;          p.drawBox(1,1, col, rnd(0.5,1));
;          p.reset();
;          p.gy = -rnd(0.03, 0.035);
;          p.dy = -rnd(1,3);
;          p.alpha = 0;
;          p.da = 0.1;
;          p.frictY = 0.85;
;          p.delay = i*1.2 + rnd(0,3);
;          p.life = rnd(15,30);
;          p.filters = [ new flash.filters.GlowFilter(col,1, 4,4, 4) ];
;          register(p);
;      }
;
;  Une colonne etroite de points qui montent. Le pave $CFG_RISINGDOTS_* dans Utils.au3
;  detaille son mouvement, seul de son espece parmi les effets portes : gy NEGATIF
;  (donc une gravite vers le haut) combine a frictY = 0.85, ce qui ne diverge pas mais
;  CONVERGE vers une vitesse de montee constante de ~0.18 px/frame. Le dy initial de
;  -1 a -3 n'est qu'une impulsion, amortie en une quinzaine de frames ; ensuite le point
;  monte indefiniment au meme rythme. Retirer l'un des deux casse la moitie de l'effet.
;
;  Deuxieme effet porte, apres shineMC, dont les coordonnees sont deja des pixels ecran
;  cote Haxe : il n'y a aucun point d'ancrage a resoudre.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (x, y) sont inchanges : c'etaient deja des coordonnees libres.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante (le jeu
;     passe 0x8080FF).
;   - `count` s'ouvre en parametre, comme partout ailleurs (le n=20 du source reste le
;     defaut).
; =====================================================================================
Func Fx_RisingDots($fX, $fY, $iColor = -1, $iCount = $CFG_RISINGDOTS_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_RISINGDOTS)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position (X signe, Y non signe et
		; SOUSTRAIT), alpha du remplissage, gravite, montee, delai, vie.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_RISINGDOTS_SPREAD_X, True)           ; rnd(0,3,true)
		Local $fPy = $fY - Random(0, $CFG_RISINGDOTS_SPREAD_Y)                    ; - rnd(0,4)
		Local $fFillAlpha = Random($CFG_RISINGDOTS_ALPHA_MIN, $CFG_RISINGDOTS_ALPHA_MAX) ; rnd(0.5,1)
		Local $fGravity = -Random($CFG_RISINGDOTS_GRAVITY_MIN, $CFG_RISINGDOTS_GRAVITY_MAX) ; -rnd(0.03,0.035)
		Local $fRise = -Random($CFG_RISINGDOTS_SPEED_MIN, $CFG_RISINGDOTS_SPEED_MAX) ; -rnd(1,3)
		Local $fDelay = $i * $CFG_RISINGDOTS_DELAY_STEP + Random(0, $CFG_RISINGDOTS_DELAY_RND) ; i*1.2 + rnd(0,3)
		Local $fLife = Random($CFG_RISINGDOTS_LIFE_MIN, $CFG_RISINGDOTS_LIFE_MAX)  ; rnd(15,30)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; x + rnd(0,3,true)
				$fPy, _                                ; y - rnd(0,4)
				0, _                                   ; dx : reset() met 0
				$fRise, _                              ; dy = -rnd(1,3) - l'impulsion
				$CFG_RISINGDOTS_BOX_WIDTH, _           ; drawBox largeur 1
				$CFG_RISINGDOTS_BOX_HEIGHT, _          ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(15,30)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_RISINGDOTS_DA, _                  ; p.da = 0.1
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				$CFG_RISINGDOTS_FRICTION_Y, _          ; frictY = 0.85 - amortit l'impulsion
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = i*1.2 + rnd(0,3)
				0, _                                   ; gx = 0
				$fGravity)                             ; gy NEGATIF : la montee entretenue
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 4,4, 4)
	Next
EndFunc   ;==>Fx_RisingDots

; =====================================================================================
;  EMETTEUR : Fx.rainLines(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1075](Fx.hx#L1075)) :
;
;      var n = 40;
;      var pt = iso.getHead();
;      for(i in 0...n) {
;          var p = new Particle(pt.x + rnd(0,8,true), pt.y - 18 - rnd(0,6));
;          p.drawBox(1,rnd(3,8), col, rnd(0.5,1));
;          p.reset();
;          p.dy = rnd(1,2);
;          //p.gy = rnd(0.02, 0.025);
;          p.alpha = 0;
;          p.da = 0.1;
;          p.delay = i*1.2 + rnd(0,4);
;          p.life = 10;
;          p.filters = [ new flash.filters.GlowFilter(col,1, 4,4, 2) ];
;          register(p);
;      }
;
;  Une averse de quarante traits verticaux au-dessus d'un personnage. Le pave
;  $CFG_RAINLINES_* dans Utils.au3 detaille ses cinq traits - dont celui qui explique
;  qu'elle soit portable alors que sa jumelle rainDots ne l'est pas : SA LIGNE gy EST
;  COMMENTEE dans le source. Sans gravite, il n'y a pas de rebond, donc pas besoin de
;  la brique groundY / bounce. Les traits tombent a vitesse constante et sans friction.
;
;  Le deuxieme point a retenir est l'etalement : delay = i*1.2 + rnd(0,4) repartit les
;  quarante traits sur 48 frames Flash (~1.6 s) pour une vie de 10 - il n'y a donc
;  jamais plus d'une trentaine de traits vivants, et c'est le FLUX qui se lit.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur iso.getHead() puis remonte de 18 px.
;     L'appelant fournit le point de tete, le -18 reste applique ici.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante (le jeu
;     passe 0xFF6600).
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_RainLines($fX, $fY, $iColor = -1, $iCount = $CFG_RAINLINES_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_RAINLINES)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Le -18 ne depend pas de i : il s'applique une fois pour tout le lot.
	Local $fBaseY = $fY + $CFG_RAINLINES_OFFSET_Y

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position (X signe, Y non signe et
		; SOUSTRAIT), hauteur de la boite, alpha du remplissage, chute, delai.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_RAINLINES_SPREAD_X, True)            ; rnd(0,8,true)
		Local $fPy = $fBaseY - Random(0, $CFG_RAINLINES_SPREAD_Y)                 ; - rnd(0,6)
		Local $fBoxH = Random($CFG_RAINLINES_HEIGHT_MIN, $CFG_RAINLINES_HEIGHT_MAX) ; rnd(3,8) - FLOTTANT
		Local $fFillAlpha = Random($CFG_RAINLINES_ALPHA_MIN, $CFG_RAINLINES_ALPHA_MAX) ; rnd(0.5,1)
		Local $fFall = Random($CFG_RAINLINES_SPEED_MIN, $CFG_RAINLINES_SPEED_MAX)  ; rnd(1,2) - POSITIF
		Local $fDelay = $i * $CFG_RAINLINES_DELAY_STEP + Random(0, $CFG_RAINLINES_DELAY_RND) ; i*1.2 + rnd(0,4)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; pt.x + rnd(0,8,true)
				$fPy, _                                ; pt.y - 18 - rnd(0,6)
				0, _                                   ; dx : reset() met 0
				$fFall, _                              ; dy = rnd(1,2) - vers le bas
				$CFG_RAINLINES_BOX_WIDTH, _            ; drawBox largeur 1
				$fBoxH, _                              ; drawBox hauteur rnd(3,8)
				$CFG_RAINLINES_LIFE, _                 ; life = 10
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_RAINLINES_DA, _                   ; p.da = 0.1
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = i*1.2 + rnd(0,4)
				0, _                                   ; gx = 0
				0)                                     ; gy : la ligne est COMMENTEE
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 4,4, 2)
	Next
EndFunc   ;==>Fx_RainLines

; =====================================================================================
;  EMETTEUR : Fx.scooterSmoke(x, y, ?col=0xE3DEDB, ?scale=1.0)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1094](Fx.hx#L1094)) :
;
;      init();
;      front();
;      var n = 2;
;      for(i in 0...n) {
;          var p = new Particle(x+rnd(0,5,true), y+rnd(0,1,true));
;          p.reset();
;          var w = rnd(1,5);
;          p.drawBox(w,w, col, rnd(0.3, 0.7));
;          p.filters = [ new flash.filters.BlurFilter(2,2) ];
;          p.delay = rnd(0, n*0.8);
;          p.life = rnd(20,30);
;          p.dx = rnd(0, 0.3);
;          p.scaleX = p.scaleY = scale;
;          p.gx = 0.1*rnd(0.005, 0.010);
;          p.gy = -rnd(0.008, 0.020);
;          register(p, BlendMode.NORMAL);
;      }
;
;  Deux bouffees de fumee carrees par appel, pour le scooter du jeu. Le pave
;  $CFG_SCOOTERSMOKE_* dans Utils.au3 detaille ses traits - dont celui qui trompe a la
;  lecture : gy est negatif, donc la fumee monte, mais sans aucune friction et vingt
;  fois plus fort que gx, alors que c'est le dx NON SIGNE (rnd(0, 0.3), jamais amorti
;  non plus) qui deplace le plus la bouffee. Le panache derive vers la DROITE plus qu'il
;  ne monte.
;
;  Troisieme effet porte, apres objectShine et buff, qui ne se juge pas sur un appel
;  isole : deux bouffees ne font pas un panache, c'est le clic MAINTENU qui donne le
;  regime du scooter en marche.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (x, y) sont inchanges : le source les recoit deja en pixels ecran.
;   - `col` devient un index de palette : le defaut du source (0xE3DEDB, un blanc casse)
;     n'est donc pas reproduit tel quel, la fumee suit la couleur courante.
;   - `scale` reste un parametre : il ne fixe scaleX / scaleY qu'UNE fois, sans jamais
;     les animer, donc un simple facteur sur la boite a l'emission suffit - ce n'est pas
;     la brique "animation d'echelle" qui manque au moteur.
;   - `count` s'ouvre en parametre, comme partout ailleurs. Attention : le delai du
;     source depend du COMPTE (rnd(0, n*0.8)), l'etalement suit donc ce parametre.
; =====================================================================================
Func Fx_ScooterSmoke($fX, $fY, $iColor = -1, $iCount = $CFG_SCOOTERSMOKE_COUNT, _
		$fScale = $CFG_SCOOTERSMOKE_SCALE)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_SCOOTERSMOKE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; delay = rnd(0, n*0.8) : la borne depend du compte, pas de l'indice.
	Local $fDelayMax = $iCount * $CFG_SCOOTERSMOKE_DELAY_FACTOR

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position (X signe, Y signe), le cote
		; du carre, l'alpha du remplissage, le delai, la vie, la derive, puis les deux
		; gravites.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_SCOOTERSMOKE_SPREAD_X, True)  ; rnd(0,5,true)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_SCOOTERSMOKE_SPREAD_Y, True)  ; rnd(0,1,true)
		Local $fW = Random($CFG_SCOOTERSMOKE_SIZE_MIN, $CFG_SCOOTERSMOKE_SIZE_MAX) ; w = rnd(1,5)
		Local $fFillAlpha = Random($CFG_SCOOTERSMOKE_ALPHA_MIN, $CFG_SCOOTERSMOKE_ALPHA_MAX) ; rnd(0.3,0.7)
		Local $fDelay = Random(0, $fDelayMax)                              ; rnd(0, n*0.8)
		Local $fLife = Random($CFG_SCOOTERSMOKE_LIFE_MIN, $CFG_SCOOTERSMOKE_LIFE_MAX) ; rnd(20,30)
		Local $fDx = Random(0, $CFG_SCOOTERSMOKE_SPEED_X_MAX)              ; rnd(0,0.3) NON signe
		Local $fGx = $CFG_SCOOTERSMOKE_GX_FACTOR * _
				Random($CFG_SCOOTERSMOKE_GX_MIN, $CFG_SCOOTERSMOKE_GX_MAX) ; 0.1*rnd(0.005,0.010)
		Local $fGy = -Random($CFG_SCOOTERSMOKE_GY_MIN, $CFG_SCOOTERSMOKE_GY_MAX) ; -rnd(0.008,0.020)

		Particle_Spawn( _
				$fPx, _                                ; x + rnd(0,5,true)
				$fPy, _                                ; y + rnd(0,1,true)
				$fDx, _                                ; dx = rnd(0,0.3) - vers la droite
				0, _                                   ; dy : reset() met 0, gy fera tout
				$fW * $fScale, _                       ; drawBox largeur w, mise a l'echelle
				$fW * $fScale, _                       ; drawBox hauteur w : boite CARREE
				$fLife, _                              ; life = rnd(20,30)
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = rnd(0, n*0.8)
				$fGx, _                                ; gx = 0.1*rnd(0.005,0.010)
				$fGy)                                  ; gy NEGATIF : la fumee monte
	Next
EndFunc   ;==>Fx_ScooterSmoke

; =====================================================================================
;  EMETTEUR : Fx.dustGround(x, y, ?n=4)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1131](Fx.hx#L1131)) :
;
;      init();
;      back();
;      for(i in 0...n) {
;          var p = new Particle(x+rnd(0,5,true), y+rnd(0,1,true));
;          p.reset();
;          var w = rnd(1,3);
;          p.drawBox(w,w, 0xAD9D92, rnd(0.3, 0.7));
;          p.filters = [ new flash.filters.BlurFilter(2,2) ];
;          p.delay = rnd(0, n*0.8);
;          p.life = rnd(20,30);
;          p.dx = rnd(0, 0.3);
;          p.gx = 0.1*rnd(0.005, 0.010);
;          p.gy = -rnd(0.008, 0.020);
;          register(p, BlendMode.MULTIPLY);
;      }
;
;  La jumelle de scooterSmoke : meme loi de mouvement au tirage pres, quatre particules
;  au lieu de deux, une boite plus petite, et une couleur cablee. Tout ce que dit le
;  pave $CFG_SCOOTERSMOKE_* du mouvement vaut ici.
;
;  ECART ASSUME, ET IL EST STRUCTUREL : le blend est MULTIPLY, l'unique occurrence de
;  tout Fx.hx. 0xAD9D92 est une poussiere SOMBRE dont le role est d'ASSOMBRIR le decor
;  qu'elle recouvre ; le moteur ne fait que l'equivalent additif sur fond noir
;  (PORTAGE-FX.md §9) et la demo n'a aucun decor a assombrir. La geometrie est donc
;  fidele, mais la poussiere APPARAIT en beige clair la ou Flash la ferait disparaitre
;  dans une ombre - c'est le portage le plus eloigne de son original a ce jour. Le pave
;  $CFG_DUSTGROUND_* d'Utils.au3 le documente en detail.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (x, y) sont inchanges : le source les recoit deja en pixels ecran.
;   - `col` n'existe pas dans le source : la couleur est cablee. L'index de palette est
;     quand meme accepte pour garder la convention des emetteurs, mais la variante
;     $PAL_VAR_DUST l'ignore - comme pour buff.
;   - `n` devient `$iCount`, et il commande aussi l'etalement (delay = rnd(0, n*0.8)).
; =====================================================================================
Func Fx_DustGround($fX, $fY, $iColor = -1, $iCount = $CFG_DUSTGROUND_COUNT)
	; La variante porte une couleur fixe : l'index de couleur ne change rien, seule la
	; convention d'appel est respectee.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_DUST)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; delay = rnd(0, n*0.8) : la borne depend du compte, pas de l'indice.
	Local $fDelayMax = $iCount * $CFG_DUSTGROUND_DELAY_FACTOR

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne, identique a scooterSmoke : position
		; (X signe, Y signe), cote du carre, alpha du remplissage, delai, vie, derive,
		; puis les deux gravites.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_DUSTGROUND_SPREAD_X, True)    ; rnd(0,5,true)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_DUSTGROUND_SPREAD_Y, True)    ; rnd(0,1,true)
		Local $fW = Random($CFG_DUSTGROUND_SIZE_MIN, $CFG_DUSTGROUND_SIZE_MAX) ; w = rnd(1,3)
		Local $fFillAlpha = Random($CFG_DUSTGROUND_ALPHA_MIN, $CFG_DUSTGROUND_ALPHA_MAX) ; rnd(0.3,0.7)
		Local $fDelay = Random(0, $fDelayMax)                              ; rnd(0, n*0.8)
		Local $fLife = Random($CFG_DUSTGROUND_LIFE_MIN, $CFG_DUSTGROUND_LIFE_MAX) ; rnd(20,30)
		Local $fDx = Random(0, $CFG_DUSTGROUND_SPEED_X_MAX)                ; rnd(0,0.3) NON signe
		Local $fGx = $CFG_DUSTGROUND_GX_FACTOR * _
				Random($CFG_DUSTGROUND_GX_MIN, $CFG_DUSTGROUND_GX_MAX)     ; 0.1*rnd(0.005,0.010)
		Local $fGy = -Random($CFG_DUSTGROUND_GY_MIN, $CFG_DUSTGROUND_GY_MAX) ; -rnd(0.008,0.020)

		Particle_Spawn( _
				$fPx, _                                ; x + rnd(0,5,true)
				$fPy, _                                ; y + rnd(0,1,true)
				$fDx, _                                ; dx = rnd(0,0.3) - vers la droite
				0, _                                   ; dy : reset() met 0, gy fera tout
				$fW, _                                 ; drawBox largeur w
				$fW, _                                 ; drawBox hauteur w : boite CARREE
				$fLife, _                              ; life = rnd(20,30)
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = rnd(0, n*0.8)
				$fGx, _                                ; gx = 0.1*rnd(0.005,0.010)
				$fGy)                                  ; gy NEGATIF : la poussiere monte
	Next
EndFunc   ;==>Fx_DustGround

; =====================================================================================
;  EMETTEUR : Fx.charge(iso, col, ?n=30)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1297](Fx.hx#L1297)) :
;
;      var pt = iso.getBodyCenter();
;      for(i in 0...n) {
;          var a = rnd(0, 6.28);
;          var d = 30;
;          var p = new Particle(pt.x + Math.cos(a)*d, pt.y + Math.sin(a)*d );
;          p.reset();
;          p.drawBox(rnd(3,8), 1, col );
;          p.moveAng(a, -rnd(2.8,3.3));
;          p.rotation = deg(Math.atan2(p.dy,p.dx));
;          p.delay = i+rnd(0,7);
;          p.alpha = 0;
;          p.da = 0.15;
;          p.life = irnd(10,15);
;          p.frictX = p.frictY = 0.92;
;          p.filters = [ new flash.filters.GlowFilter(col,1, 8,8, 4) ];
;          register(p, col==0x0 ? BlendMode.NORMAL : BlendMode.ADD);
;      }
;
;  L'IMPLOSION : trente traits nes sur un cercle de 30 px, qui rentrent vers le centre.
;  C'est le premier effet porte a mouvement CONVERGENT - l'explosion, elle, nait a
;  l'oppose de sa direction, traverse le centre et ressort. Le pave $CFG_CHARGE_* dans
;  Utils.au3 detaille le reste, dont le fait que la friction et la vie s'accordent pour
;  que le trait arrive au centre juste comme il s'eteint, et que le delai en i+rnd(0,7)
;  etale les trente traits sur ~1.2 s : c'est une aspiration continue, pas une gerbe.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur iso.getBodyCenter(), le milieu de la tete
;     et des pieds, qui depend du type de personnage. L'appelant fournit le point deja
;     resolu.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante. Le test
;     `col==0x0` du source ne sert qu'a choisir le blend, qui est global ici.
;   - `n` devient `$iCount`, valeur par defaut inchangee.
; =====================================================================================
Func Fx_Charge($fX, $fY, $iColor = -1, $iCount = $CFG_CHARGE_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_CHARGE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : l'angle, la largeur de la boite, la
		; vitesse de moveAng, le delai, la vie. La position ne tire rien de plus.
		Local $fAngle = Random(0, $UTIL_TWO_PI)                            ; rnd(0, 6.28)
		Local $fBoxW = Random($CFG_CHARGE_SIZE_MIN, $CFG_CHARGE_SIZE_MAX)  ; rnd(3,8) - FLOTTANT
		Local $fSpeed = -Random($CFG_CHARGE_SPEED_MIN, $CFG_CHARGE_SPEED_MAX) ; -rnd(2.8,3.3)
		Local $fDelay = $i * $CFG_CHARGE_DELAY_STEP + Random(0, $CFG_CHARGE_DELAY_RND) ; i + rnd(0,7)
		Local $fLife = Random($CFG_CHARGE_LIFE_MIN, $CFG_CHARGE_LIFE_MAX, 1) ; irnd(10,15)

		Local $fCos = Cos($fAngle)
		Local $fSin = Sin($fAngle)
		; moveAng(a, s) avec s NEGATIF : le vecteur du rayon, retourne vers le centre.
		Local $fDx = $fCos * $fSpeed
		Local $fDy = $fSin * $fSpeed

		Local $iP = Particle_Spawn( _
				$fX + $fCos * $CFG_CHARGE_RADIUS, _    ; pt.x + cos(a)*30
				$fY + $fSin * $CFG_CHARGE_RADIUS, _    ; pt.y + sin(a)*30
				$fDx, _                                ; moveAng : dx = cos(a)*(-s)
				$fDy, _                                ; moveAng : dy = sin(a)*(-s)
				$fBoxW, _                              ; drawBox largeur rnd(3,8)
				$CFG_CHARGE_BOX_HEIGHT, _              ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(10,15)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_CHARGE_DA, _                      ; p.da = 0.15
				1, _                                   ; alpha du drawBox : defaut 1.0
				$CFG_CHARGE_FRICTION, _                ; frictX = 0.92
				$CFG_CHARGE_FRICTION, _                ; frictY = 0.92
				Utils_ATan2($fDy, $fDx), _             ; rotation : la boite pointe vers le centre
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = i + rnd(0,7)
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : reset() l'a annulee
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 8,8, 4)
	Next
EndFunc   ;==>Fx_Charge

; =====================================================================================
;  EMETTEUR : Fx.chargeGround(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1319](Fx.hx#L1319)) :
;
;      init();
;      // Au sol
;      back();
;      var c = Color.brightnessInt(col, -0.4);
;      for(i in 0...50) {
;          var a = rnd(0, 6.28);
;          var d = 35;
;          var p = new Particle(iso.sprite.x + Math.cos(a)*d,
;                               iso.sprite.y + 24 + Math.sin(a)*d*0.4 );
;          p.reset();
;          p.drawBox(rnd(4,8), 1, c, rnd(0.6,1) );
;          p.moveAng(a, -rnd(2.8,3.3));
;          p.dy*=0.4;
;          p.rotation = deg(Math.atan2(p.dy,p.dx));
;          p.delay = rnd(0,25);
;          p.alpha = 0;
;          p.da = 0.15;
;          p.life = irnd(10,15);
;          p.frictX = p.frictY = 0.95;
;          p.filters = [ new flash.filters.GlowFilter(c,1, 4,4, 2) ];
;          register(p);
;      }
;      // Colonne
;      front();
;      var n = 80;
;      for(i in 0...n) {
;          var atFront = i<n/2;
;          if( !atFront )
;              back();
;          var a = rnd(0.5, 2.6) + (atFront ? 0 : 3.14);
;          var d = 7;
;          var p = new Particle(iso.sprite.x + Math.cos(a)*d*1.6,
;                               iso.sprite.y + 16 + Math.sin(a)*d + (atFront?0:10) );
;          p.reset();
;          p.drawBox(1, rnd(3,5), col, atFront ? rnd(0.85,1) : rnd(0.3,0.5) );
;          p.delay = (atFront ? 10 : 0) + 5 + rnd(0,25);
;          p.gy = -0.07;
;          p.life = irnd(10,15);
;          p.filters = [ new flash.filters.GlowFilter(col,1, 4,4, 2) ];
;          register(p);
;      }
;
;  Le grand frere de charge, et LE PLUS DENSE des effets portes : 130 particules par
;  appel, en deux groupes qui n'ont ni la meme couleur, ni la meme loi de mouvement, ni
;  le meme calque. Le pave $CFG_CHARGEGROUND_* dans Utils.au3 detaille les deux - dont
;  l'anneau au sol, qui est charge APLATI de 0.4 en y (le cercle de naissance ET la
;  trajectoire), et la colonne, dont la moitie arriere est simplement moins opaque.
;
;  Deux points a ne pas inverser en relisant :
;   - `dy *= 0.4` vient AVANT l'atan2 : l'orientation de la boite suit la trajectoire
;     ecrasee, pas le rayon d'origine.
;   - le delai de la colonne est decale de 10 frames pour la moitie AVANT : la colonne
;     s'allume par l'arriere, et son dernier trait part a la 40e frame Flash.
;
;  ECART ASSUME : les calques. Le Haxe alterne back() et front() trois fois pour
;  intercaler le personnage entre les deux moities de la colonne. Le moteur dessine dans
;  l'ordre d'emission et n'a pas de personnage : l'ordre est conserve (sol puis
;  colonne), mais rien ne passe DERRIERE quoi que ce soit. Meme ecart que sur column.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur iso.sprite NU, puis descend de 24 px pour
;     le sol et de 16 px pour la colonne. Ces deux decalages sont des constantes, ils
;     restent donc appliques ici.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante.
;   - les deux comptes s'ouvrent en parametres. Celui de la colonne commande aussi le
;     partage devant / derriere (atFront = i < n/2).
; =====================================================================================
Func Fx_ChargeGround($fX, $fY, $iColor = -1, $iCount = $CFG_CHARGEGROUND_COUNT, _
		$iColumnCount = $CFG_CHARGEGROUND_COL_COUNT)
	; Deux populations, deux variantes : le sol porte col assombri de 0.4, la colonne
	; porte col nu.
	Local $iSlotGround = Engine_ResolveSlot($iColor, $PAL_VAR_CHARGE_GND, $FX_COL_CHARGEGND)
	Local $iSlotColumn = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_CHARGEGND)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; ---- L'anneau au sol (calque du fond dans le Haxe, emis en premier ici) -----------
	Local $fGroundY = $fY + $CFG_CHARGEGROUND_OFFSET_Y      ; iso.sprite.y + 24 : les pieds

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : l'angle, la largeur de la boite,
		; l'alpha du remplissage, la vitesse de moveAng, le delai, la vie.
		Local $fAngle = Random(0, $UTIL_TWO_PI)                            ; rnd(0, 6.28)
		Local $fBoxW = Random($CFG_CHARGEGROUND_SIZE_MIN, $CFG_CHARGEGROUND_SIZE_MAX) ; rnd(4,8)
		Local $fFillAlpha = Random($CFG_CHARGEGROUND_ALPHA_MIN, $CFG_CHARGEGROUND_ALPHA_MAX) ; rnd(0.6,1)
		Local $fSpeed = -Random($CFG_CHARGEGROUND_SPEED_MIN, $CFG_CHARGEGROUND_SPEED_MAX) ; -rnd(2.8,3.3)
		Local $fDelay = Random(0, $CFG_CHARGEGROUND_DELAY_RND)             ; rnd(0,25)
		Local $fLife = Random($CFG_CHARGEGROUND_LIFE_MIN, $CFG_CHARGEGROUND_LIFE_MAX, 1) ; irnd(10,15)

		Local $fCos = Cos($fAngle)
		Local $fSin = Sin($fAngle)
		; moveAng puis dy *= 0.4 : la trajectoire est aplatie du meme facteur que le
		; cercle de naissance. L'atan2 vient APRES, sur le vecteur deja ecrase.
		Local $fDx = $fCos * $fSpeed
		Local $fDy = $fSin * $fSpeed * $CFG_CHARGEGROUND_FLATTEN

		Local $iP = Particle_Spawn( _
				$fX + $fCos * $CFG_CHARGEGROUND_RADIUS, _  ; sprite.x + cos(a)*35
				$fGroundY + $fSin * $CFG_CHARGEGROUND_RADIUS * $CFG_CHARGEGROUND_FLATTEN, _ ; + sin(a)*35*0.4
				$fDx, _                                ; moveAng : dx = cos(a)*(-s)
				$fDy, _                                ; moveAng puis dy *= 0.4
				$fBoxW, _                              ; drawBox largeur rnd(4,8)
				$CFG_CHARGEGROUND_BOX_HEIGHT, _        ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(10,15)
				$iSlotGround, _
				0, _                                   ; p.alpha = 0
				$CFG_CHARGEGROUND_DA, _                ; p.da = 0.15
				$fFillAlpha, _                         ; alpha du drawBox
				$CFG_CHARGEGROUND_FRICTION, _          ; frictX = 0.95
				$CFG_CHARGEGROUND_FRICTION, _          ; frictY = 0.95
				Utils_ATan2($fDy, $fDx), _             ; rotation : suit la trajectoire ECRASEE
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = rnd(0,25)
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : reset() l'a annulee
		Particle_SetGlow($iP)                          ; GlowFilter(c,1, 4,4, 2)
	Next

	; ---- La colonne (moitie devant, moitie derriere le personnage) -------------------
	Local $fColumnY = $fY + $CFG_CHARGEGROUND_COL_OFFSET_Y  ; iso.sprite.y + 16 : le tronc
	Local $fHalf = $iColumnCount / 2                        ; atFront = i < n/2

	For $i = 0 To $iColumnCount - 1
		Local $bAtFront = ($i < $fHalf)

		; Ordre des tirages recopie ligne a ligne : l'angle, la hauteur de la boite,
		; l'alpha du remplissage (deux intervalles selon la moitie), le delai, la vie.
		; Les noms different de ceux du groupe au sol : en AutoIt, Local a la portee de la
		; FONCTION, pas du bloc - redeclarer les memes noms est un warning.
		Local $fColAngle = Random($CFG_CHARGEGROUND_COL_ANGLE_MIN, $CFG_CHARGEGROUND_COL_ANGLE_MAX) ; rnd(0.5,2.6)
		If Not $bAtFront Then $fColAngle += $CFG_CHARGEGROUND_COL_ANGLE_BACK ; + 3.14 : l'arc oppose
		Local $fColBoxH = Random($CFG_CHARGEGROUND_COL_HEIGHT_MIN, $CFG_CHARGEGROUND_COL_HEIGHT_MAX) ; rnd(3,5)
		Local $fColAlpha = 0
		Local $fColExtraY = 0
		Local $fColDelayBase = $CFG_CHARGEGROUND_COL_DELAY_BASE
		If $bAtFront Then
			$fColAlpha = Random($CFG_CHARGEGROUND_COL_FRONT_ALPHA_MIN, _
					$CFG_CHARGEGROUND_COL_FRONT_ALPHA_MAX)                 ; rnd(0.85,1)
			$fColDelayBase += $CFG_CHARGEGROUND_COL_FRONT_DELAY            ; + 10 : part en dernier
		Else
			$fColAlpha = Random($CFG_CHARGEGROUND_COL_BACK_ALPHA_MIN, _
					$CFG_CHARGEGROUND_COL_BACK_ALPHA_MAX)                  ; rnd(0.3,0.5)
			$fColExtraY = $CFG_CHARGEGROUND_COL_BACK_OFFSET_Y              ; + 10 px plus bas
		EndIf
		Local $fColDelay = $fColDelayBase + Random(0, $CFG_CHARGEGROUND_COL_DELAY_RND) ; + rnd(0,25)
		Local $fColLife = Random($CFG_CHARGEGROUND_COL_LIFE_MIN, $CFG_CHARGEGROUND_COL_LIFE_MAX, 1) ; irnd(10,15)

		Local $iColP = Particle_Spawn( _
				$fX + Cos($fColAngle) * $CFG_CHARGEGROUND_COL_RADIUS * $CFG_CHARGEGROUND_COL_STRETCH_X, _ ; cos(a)*7*1.6
				$fColumnY + Sin($fColAngle) * $CFG_CHARGEGROUND_COL_RADIUS + $fColExtraY, _ ; + sin(a)*7 (+10)
				0, _                                   ; dx : reset() met 0
				0, _                                   ; dy : reset() met 0, gy fera tout
				$CFG_CHARGEGROUND_COL_BOX_WIDTH, _     ; drawBox largeur 1
				$fColBoxH, _                           ; drawBox hauteur rnd(3,5)
				$fColLife, _                           ; life = irnd(10,15)
				$iSlotColumn, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				$fColAlpha, _                          ; alpha du drawBox, selon la moitie
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fColDelay, _                          ; delay = (atFront?10:0) + 5 + rnd(0,25)
				0, _                                   ; gx = 0
				$CFG_CHARGEGROUND_COL_GRAVITY_Y)       ; gy = -0.07 : la montee, sans friction
		Particle_SetGlow($iColP)                       ; GlowFilter(col,1, 4,4, 2)
	Next
EndFunc   ;==>Fx_ChargeGround

; =====================================================================================
;  EMETTEUR : Fx.cloud(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1361](Fx.hx#L1361)) :
;
;      var pt = iso.getHead();
;      for(i in 0...20) {
;          var p = new Particle(pt.x + rnd(0,7,true), pt.y-8-rnd(0,7));
;          p.reset();
;          var w = rnd(3,5);
;          p.gy = -0.006;
;          p.drawBox(w,w, col, rnd(0.5,1));
;          p.delay = rnd(0,10);
;          p.dr = rnd(5,15, true);
;          p.filters = [new flash.filters.BlurFilter(2,2)];
;          register(p, BlendMode.NORMAL);
;      }
;
;  Le petit nuage au-dessus de la tete : vingt boites carrees qui tournent sur place. Le
;  pave $CFG_CLOUD_* dans Utils.au3 detaille ses traits - dont celui qu'on ne peut PAS
;  lire dans le source de l'effet : cloud ne pose aucune `life`, et reset() n'y touche
;  pas, donc chaque boite herite du `life = 32 + Std.random(32)` du CONSTRUCTEUR de
;  mt.deepnight.Particle. Elle vit 32 a 63 frames Flash, ce qui en fait de loin l'effet
;  le plus LONG des portes - et non un effet sans vie qui partirait droit en fondu.
;
;  Deuxieme effet porte dont les particules tournent, apres la fumee de column, et seul
;  a le faire pour toutes les siennes. Comme la, `dr` est en degres par frame cote
;  Flash : la conversion en radians est faite A L'APPEL, jamais par frame.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur iso.getHead() puis remonte de 8 px.
;     L'appelant fournit le point de tete, le -8 reste applique ici.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante.
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_Cloud($fX, $fY, $iColor = -1, $iCount = $CFG_CLOUD_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_CLOUD)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Le -8 ne depend pas de i : il s'applique une fois pour tout le lot.
	Local $fBaseY = $fY + $CFG_CLOUD_OFFSET_Y

	For $i = 0 To $iCount - 1
		; Ordre des tirages : position (X signe, Y non signe et SOUSTRAIT), puis la vie
		; du constructeur, puis le cote du carre, l'alpha du remplissage, le delai et la
		; rotation. La vie est tiree AVANT le reste parce que le constructeur s'execute
		; avant le corps de la boucle Haxe (ses deux autres tirages, gy et frictX, sont
		; annules par reset() et n'ont donc rien a reproduire ici).
		Local $fPx = $fX + Utils_Rnd(0, $CFG_CLOUD_SPREAD_X, True)         ; rnd(0,7,true)
		Local $fPy = $fBaseY - Random(0, $CFG_CLOUD_SPREAD_Y)              ; - rnd(0,7)
		Local $fLife = $CFG_CLOUD_LIFE_MIN + Random(0, $CFG_CLOUD_LIFE_STEPS, 1) ; 32 + Std.random(32)
		Local $fW = Random($CFG_CLOUD_SIZE_MIN, $CFG_CLOUD_SIZE_MAX)       ; w = rnd(3,5)
		Local $fFillAlpha = Random($CFG_CLOUD_ALPHA_MIN, $CFG_CLOUD_ALPHA_MAX) ; rnd(0.5,1)
		Local $fDelay = Random(0, $CFG_CLOUD_DELAY_RND)                    ; rnd(0,10)
		; dr = rnd(5,15,true) en degres par frame -> radians, une fois pour toutes.
		Local $fSpin = Utils_Rnd($CFG_CLOUD_SPIN_MIN, $CFG_CLOUD_SPIN_MAX, True) * $UTIL_DEG_TO_RAD

		Particle_Spawn( _
				$fPx, _                                ; pt.x + rnd(0,7,true)
				$fPy, _                                ; pt.y - 8 - rnd(0,7)
				0, _                                   ; dx : reset() met 0
				0, _                                   ; dy : reset() met 0, gy fera tout
				$fW, _                                 ; drawBox largeur w
				$fW, _                                 ; drawBox hauteur w : boite CARREE
				$fLife, _                              ; life du CONSTRUCTEUR : 32 a 63
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation de depart : non posee
				$fSpin, _                              ; dr = rnd(5,15,true), en radians
				$fDelay, _                             ; delay = rnd(0,10)
				0, _                                   ; gx = 0
				$CFG_CLOUD_GRAVITY_Y)                  ; gy = -0.006 : une derive lente
	Next
EndFunc   ;==>Fx_Cloud

; =====================================================================================
;  EMETTEUR : Fx.leaves(col, spd)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1751](Fx.hx#L1751)) :
;
;      init();
;      bg();
;      var start = Particle.ALL.length<10;
;      var n = start ? 20 : irnd(1,3);
;      for(i in 0...n) {
;          var p = new Particle( rnd(-20,man.buffer.width), rnd(-20,man.buffer.height) );
;          //p.drawBox(rnd(3,6),rnd(3,5), col, rnd(0.4,1));
;          p.drawBox(1,1, 0xffffff, rnd(0.4,1));
;          //p.r = rnd(5,9);
;          p.gx = rnd(0.03, 0.12)*spd;
;          p.gy = rnd(0.01, 0.06)*spd;
;          p.frictX = p.frictY = 0.94;
;          if( !start ) {
;              p.alpha = 0;
;              p.delay = rnd(0,16);
;              p.da = 0.01;
;          }
;          p.life = rnd(96,200);
;          p.filters = [
;              //new flash.filters.BlurFilter(2,2),
;              //new flash.filters.GlowFilter(Color.brightnessInt(col,0.3),1, 8,8,1),
;              new flash.filters.GlowFilter(col, 0.9, 8,8, 1),
;          ];
;          register(p, BlendMode.ADD);
;      }
;
;  LE PREMIER EFFET PORTE QUI N'EST PAS ANCRE : il seme sur tout l'ecran, pas autour d'un
;  personnage. Le pave $CFG_LEAVES_* dans Utils.au3 detaille le reste - dont sa premiere
;  passe, qui ne ressemble pas aux suivantes : 20 points opaques d'un coup tant que le
;  pool GLOBAL est quasi vide, puis 1 a 3 points par appel qui montent en alpha sur 100
;  frames. Le mouvement est entierement dans gx / gy, sous friction 0.94.
;
;  Effet d'AMBIANCE : son site d'appel (Manager.hx:8827) le rejoue une frame Flash sur
;  deux, indefiniment. Le clic maintenu de la demo est ce qui s'en approche le plus.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - il n'y a PAS de (x, y) : le source n'en prend pas, et il n'y a rien a ancrer. La
;     zone de semis est la resolution logique du moteur ($CFG_LOGICAL_*), l'equivalent
;     du man.buffer du jeu.
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante, la ou le
;     jeu passe 0xA2DEF0.
;   - `spd` reste un parametre, avec la valeur du site d'appel (0.9) par defaut. Il ne
;     multiplie QUE les deux gravites.
; =====================================================================================
Func Fx_Leaves($iColor = -1, $fSpeed = $CFG_LEAVES_SPEED)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_LEAVES)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Particle.ALL.length<10 : le pool GLOBAL, toutes particules confondues. Dans la demo
	; n'importe quel autre effet en vol rend donc ce test faux - c'est le comportement du
	; source, conserve tel quel.
	Local $bStart = (Particle_GetCount() < $CFG_LEAVES_START_LIMIT)
	Local $iCount = $CFG_LEAVES_START_COUNT
	If Not $bStart Then $iCount = Random($CFG_LEAVES_COUNT_MIN, $CFG_LEAVES_COUNT_MAX, 1)

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position (X puis Y, tous deux depuis
		; -20), l'alpha du remplissage, les deux gravites, le delai (hors passe de
		; demarrage), puis la vie.
		Local $fPx = Random(-$CFG_LEAVES_MARGIN, $CFG_LOGICAL_WIDTH)   ; rnd(-20, buffer.width)
		Local $fPy = Random(-$CFG_LEAVES_MARGIN, $CFG_LOGICAL_HEIGHT)  ; rnd(-20, buffer.height)
		Local $fFillAlpha = Random($CFG_LEAVES_ALPHA_MIN, $CFG_LEAVES_ALPHA_MAX) ; rnd(0.4,1)
		Local $fGx = Random($CFG_LEAVES_GX_MIN, $CFG_LEAVES_GX_MAX) * $fSpeed ; rnd(0.03,0.12)*spd
		Local $fGy = Random($CFG_LEAVES_GY_MIN, $CFG_LEAVES_GY_MAX) * $fSpeed ; rnd(0.01,0.06)*spd

		; La passe de demarrage nait opaque et sans delai ; les suivantes en fondu.
		Local $fAlpha = 1, $fDa = 0, $fDelay = 0
		If Not $bStart Then
			$fAlpha = 0
			$fDelay = Random(0, $CFG_LEAVES_DELAY_RND)                 ; rnd(0,16)
			$fDa = $CFG_LEAVES_DA                                      ; da = 0.01
		EndIf

		Local $fLife = Random($CFG_LEAVES_LIFE_MIN, $CFG_LEAVES_LIFE_MAX) ; rnd(96,200)

		Local $iP = Particle_Spawn( _
				$fPx, _                                ; rnd(-20, buffer.width)
				$fPy, _                                ; rnd(-20, buffer.height)
				0, _                                   ; dx : reset() met 0, gx fera tout
				0, _                                   ; dy : reset() met 0, gy fera tout
				$CFG_LEAVES_BOX, _                     ; drawBox largeur 1
				$CFG_LEAVES_BOX, _                     ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(96,200)
				$iSlot, _
				$fAlpha, _                             ; 1 au demarrage, 0 ensuite
				$fDa, _                                ; da = 0.01 hors passe de demarrage
				$fFillAlpha, _                         ; alpha du drawBox
				$CFG_LEAVES_FRICTION, _                ; frictX = 0.94
				$CFG_LEAVES_FRICTION, _                ; frictY = 0.94
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = rnd(0,16) hors demarrage
				$fGx, _                                ; gx = rnd(0.03,0.12)*spd - vers la DROITE
				$fGy)                                  ; gy = rnd(0.01,0.06)*spd
		Particle_SetGlow($iP)                          ; GlowFilter(col, 0.9, 8,8, 1)
	Next
EndFunc   ;==>Fx_Leaves

; =====================================================================================
;  EMETTEUR : Fx.backSnow()
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1779](Fx.hx#L1779)) :
;
;      init();
;      bg();
;      var start = Particle.ALL.length<10;
;      var n = start ? 20 : irnd(1,3);
;      for(i in 0...n) {
;          var w = irnd(1,2);
;          var p = new Particle( rnd(0,man.buffer.width), rnd(-20,man.buffer.height) );
;          p.drawBox(w,w, 0xffffff, rnd(0.4,1));
;          p.gx = -rnd(0, 0.05);
;          p.gy = rnd(0.03, 0.06);
;          p.frictX = p.frictY = 0.94;
;          if( !start ) {
;              p.alpha = 0;
;              p.delay = rnd(0,16);
;              p.da = 0.01;
;          }
;          p.life = rnd(96,200);
;          register(p, NORMAL);
;      }
;
;  La jumelle hivernale de leaves : meme squelette exact, quatre differences seulement -
;  gx negatif (la neige va a GAUCHE), pas de facteur spd, une boite carree de cote
;  irnd(1,2) au lieu de 1x1, et une naissance en x qui part de 0 et non de -20. Le pave
;  $CFG_BACKSNOW_* dans Utils.au3 detaille le reste.
;
;  Effet d'AMBIANCE, comme leaves : rejoue une frame Flash sur deux (Manager.hx:8825).
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - il n'y a PAS de (x, y), pour la meme raison que leaves.
;   - `col` n'existe pas dans le source : la couleur est cablee a 0xFFFFFF. L'index de
;     palette est quand meme accepte pour garder la convention des emetteurs, mais la
;     variante $PAL_VAR_SNOW l'ignore - comme buff et dustGround.
; =====================================================================================
Func Fx_BackSnow($iColor = -1)
	; La variante porte une couleur fixe : l'index de couleur ne change rien, seule la
	; convention d'appel est respectee.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SNOW)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $bStart = (Particle_GetCount() < $CFG_BACKSNOW_START_LIMIT)
	Local $iCount = $CFG_BACKSNOW_START_COUNT
	If Not $bStart Then $iCount = Random($CFG_BACKSNOW_COUNT_MIN, $CFG_BACKSNOW_COUNT_MAX, 1)

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : le cote du carre AVANT la position
		; (c'est l'inverse de leaves), puis X, Y, l'alpha du remplissage, les deux
		; gravites, le delai (hors passe de demarrage) et la vie.
		Local $fW = Random($CFG_BACKSNOW_SIZE_MIN, $CFG_BACKSNOW_SIZE_MAX, 1) ; w = irnd(1,2)
		Local $fPx = Random(0, $CFG_LOGICAL_WIDTH)                     ; rnd(0, buffer.width)
		Local $fPy = Random(-$CFG_BACKSNOW_MARGIN_Y, $CFG_LOGICAL_HEIGHT) ; rnd(-20, buffer.height)
		Local $fFillAlpha = Random($CFG_BACKSNOW_ALPHA_MIN, $CFG_BACKSNOW_ALPHA_MAX) ; rnd(0.4,1)
		Local $fGx = -Random(0, $CFG_BACKSNOW_GX_MAX)                  ; gx = -rnd(0,0.05)
		Local $fGy = Random($CFG_BACKSNOW_GY_MIN, $CFG_BACKSNOW_GY_MAX) ; gy = rnd(0.03,0.06)

		Local $fAlpha = 1, $fDa = 0, $fDelay = 0
		If Not $bStart Then
			$fAlpha = 0
			$fDelay = Random(0, $CFG_BACKSNOW_DELAY_RND)               ; rnd(0,16)
			$fDa = $CFG_BACKSNOW_DA                                    ; da = 0.01
		EndIf

		Local $fLife = Random($CFG_BACKSNOW_LIFE_MIN, $CFG_BACKSNOW_LIFE_MAX) ; rnd(96,200)

		Particle_Spawn( _
				$fPx, _                                ; rnd(0, buffer.width)
				$fPy, _                                ; rnd(-20, buffer.height)
				0, _                                   ; dx : reset() met 0, gx fera tout
				0, _                                   ; dy : reset() met 0, gy fera tout
				$fW, _                                 ; drawBox largeur w
				$fW, _                                 ; drawBox hauteur w : boite CARREE
				$fLife, _                              ; life = rnd(96,200)
				$iSlot, _
				$fAlpha, _                             ; 1 au demarrage, 0 ensuite
				$fDa, _                                ; da = 0.01 hors passe de demarrage
				$fFillAlpha, _                         ; alpha du drawBox
				$CFG_BACKSNOW_FRICTION, _              ; frictX = 0.94
				$CFG_BACKSNOW_FRICTION, _              ; frictY = 0.94
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = rnd(0,16) hors demarrage
				$fGx, _                                ; gx NEGATIF : la neige va a GAUCHE
				$fGy)                                  ; gy = rnd(0.03,0.06)
	Next
EndFunc   ;==>Fx_BackSnow

; =====================================================================================
;  EMETTEUR : Fx.bombParts(x, y)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2059](Fx.hx#L2059)) :
;
;      init();
;      var p = new Particle(x+rnd(0,1,true), y+rnd(0,1,true));
;      p.drawBox(1,1, 0xFFFF80, rnd(0.4,0.8));
;      p.dx = rnd(0,0.5,true);
;      p.dy = rnd(0,0.5,true);
;      p.frictX = p.frictY = 0.95;
;      p.life = rnd(5,15);
;      register(p);
;
;  Le plus court effet de tout Fx.hx : UNE particule, pas de boucle. C'est l'APPELANT qui
;  boucle - le onUpdate d'un Projectile (Manager.hx:7708), donc une etincelle par frame
;  Flash tant que la bombe vole. Le pave $CFG_BOMBPARTS_* dans Utils.au3 detaille le
;  reste, dont le fait que l'etincelle ne s'ecarte jamais de plus d'une dizaine de pixels
;  de son point de naissance.
;
;  Quatrieme effet porte qui ne se juge pas sur un appel isole, apres objectShine, buff
;  et les deux fumees : c'est le clic MAINTENU qui donne la trainee de la bombe.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (x, y) sont inchanges : le source les recoit deja en pixels ecran.
;   - `col` n'existe pas dans le source : la couleur est cablee a 0xFFFF80. L'index est
;     accepte par convention mais la variante $PAL_VAR_BOMB l'ignore.
;   - `count` s'ouvre en parametre, comme partout ailleurs, mais son defaut est 1 : c'est
;     le comportement du source, et la boucle reste celle de l'appelant.
; =====================================================================================
Func Fx_BombParts($fX, $fY, $iColor = -1, $iCount = $CFG_BOMBPARTS_COUNT)
	; La variante porte une couleur fixe : l'index de couleur ne change rien, seule la
	; convention d'appel est respectee.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_BOMB)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position (X signe, Y signe), l'alpha
		; du remplissage, les deux vitesses (signees elles aussi), puis la vie.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_BOMBPARTS_SPREAD, True)   ; x + rnd(0,1,true)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_BOMBPARTS_SPREAD, True)   ; y + rnd(0,1,true)
		Local $fFillAlpha = Random($CFG_BOMBPARTS_ALPHA_MIN, $CFG_BOMBPARTS_ALPHA_MAX) ; rnd(0.4,0.8)
		Local $fDx = Utils_Rnd(0, $CFG_BOMBPARTS_SPEED, True)          ; dx = rnd(0,0.5,true)
		Local $fDy = Utils_Rnd(0, $CFG_BOMBPARTS_SPEED, True)          ; dy = rnd(0,0.5,true)
		Local $fLife = Random($CFG_BOMBPARTS_LIFE_MIN, $CFG_BOMBPARTS_LIFE_MAX) ; rnd(5,15)

		Particle_Spawn( _
				$fPx, _                                ; x + rnd(0,1,true)
				$fPy, _                                ; y + rnd(0,1,true)
				$fDx, _                                ; dx = rnd(0,0.5,true) - SIGNE
				$fDy, _                                ; dy = rnd(0,0.5,true) - SIGNE
				$CFG_BOMBPARTS_BOX, _                  ; drawBox largeur 1
				$CFG_BOMBPARTS_BOX, _                  ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(5,15)
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				$fFillAlpha, _                         ; alpha du drawBox
				$CFG_BOMBPARTS_FRICTION, _             ; frictX = 0.95
				$CFG_BOMBPARTS_FRICTION, _             ; frictY = 0.95
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				0, _                                   ; delay : aucun
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : reset() l'a annulee
	Next
EndFunc   ;==>Fx_BombParts

; =====================================================================================
;  EMETTEUR : Fx.changeFurnColor(iso)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2121](Fx.hx#L2121)) :
;
;      for(i in 0...10) {
;          var d = rnd(0,30);
;          var p = new Particle(iso.sprite.x+iso.furnMc.x + d,
;                               iso.sprite.y+iso.furnMc.y + d*0.5 + rnd(0,5,true));
;          p.drawBox(1,1, 0x00FFFF, 1);
;          p.dy = -rnd(0.5, 2);
;          p.frictY = 0.94;
;          p.life = rnd(5,15);
;          p.filters = [ new flash.filters.GlowFilter(0x119BEE,0.8, 8,8,8) ];
;          register(p);
;      }
;
;  Dix points cyan qui montent le long d'une ARETE du meuble repeint. Le pave
;  $CFG_FURNCOLOR_* dans Utils.au3 detaille le reste - dont le point qui se lit mal : ce
;  n'est PAS un nuage, un seul tirage d place chaque point en (d, d*0.5), donc sur la
;  diagonale isometrique. Seul le rnd(0,5,true) en y epaissit la ligne.
;
;  Les dix points partent ENSEMBLE (aucun delai, alpha plein) : un des rares effets
;  portes qui se juge sur une image isolee.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur sprite + furnMc, un decalage propre au
;     meuble affiche. L'appelant fournit le point deja resolu, coin bas-gauche de l'arete.
;   - `col` n'existe pas dans le source : les DEUX couleurs sont cablees. L'index est
;     accepte par convention mais la variante $PAL_VAR_FURN l'ignore, comme buff.
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_ChangeFurnColor($fX, $fY, $iColor = -1, $iCount = $CFG_FURNCOLOR_COUNT)
	; La variante porte deux couleurs fixes : l'index de couleur ne change rien.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_FURN)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : la distance le long de l'arete, le
		; jitter vertical, la vitesse de montee, puis la vie.
		Local $fD = Random(0, $CFG_FURNCOLOR_SPREAD)                   ; d = rnd(0,30)
		Local $fJitterY = Utils_Rnd(0, $CFG_FURNCOLOR_JITTER_Y, True)  ; rnd(0,5,true)
		Local $fDy = -Random($CFG_FURNCOLOR_SPEED_MIN, $CFG_FURNCOLOR_SPEED_MAX) ; -rnd(0.5,2)
		Local $fLife = Random($CFG_FURNCOLOR_LIFE_MIN, $CFG_FURNCOLOR_LIFE_MAX) ; rnd(5,15)

		Local $iP = Particle_Spawn( _
				$fX + $fD, _                           ; ... + d
				$fY + $fD * $CFG_FURNCOLOR_SLOPE_Y + $fJitterY, _ ; ... + d*0.5 + rnd(0,5,true)
				0, _                                   ; dx : reset() met 0, aucun n'est pose
				$fDy, _                                ; dy = -rnd(0.5,2) - vers le HAUT
				$CFG_FURNCOLOR_BOX, _                  ; drawBox largeur 1
				$CFG_FURNCOLOR_BOX, _                  ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(5,15)
				$iSlot, _
				1, _                                   ; alpha : plein des la naissance
				0, _                                   ; da : aucun fondu entrant ici
				1, _                                   ; alpha du drawBox : 1 dans le source
				1, _                                   ; frictX : le Haxe ne pose QUE frictY
				$CFG_FURNCOLOR_FRICTION_Y, _           ; frictY = 0.94
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				0, _                                   ; delay : aucun, les dix partent ensemble
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 : reset() l'a annulee
		Particle_SetGlow($iP)                          ; GlowFilter(0x119BEE,0.8, 8,8, 8)
	Next
EndFunc   ;==>Fx_ChangeFurnColor

; =====================================================================================
;  EMETTEUR : Fx.highlightSeat(cx, cy)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2135](Fx.hx#L2135)) :
;
;      var n = 17;
;      var pt = Iso.isoToScreenStatic(cx,cy+1);
;      for(i in 0...n) {
;          var a = rnd(0, 6.28);
;          var d = rnd(3,10);
;          var p = new Particle(pt.x+Math.cos(a)*d+5, pt.y+Math.sin(a)*d*0.5 + 15);
;          p.drawBox(1, 1, 0x00FFFF, rnd(0.5, 0.7));
;          p.gy = -rnd(0.01, 0.02);
;          p.frictX = p.frictY = 0.92;
;          p.alpha = 0;
;          p.da = 0.1;
;          p.delay = 30 * i/(n-1);
;          p.life = rnd(15,20);
;          p.filters = [ new flash.filters.GlowFilter(0x00FFFF,0.8, 4,4,2) ];
;          register(p);
;      }
;
;  Dix-sept points cyan en anneau APLATI de moitie, qui balisent une chaise libre. Le
;  pave $CFG_SEAT_* dans Utils.au3 detaille le reste - dont son delai, le premier
;  rencontre qui ne tire RIEN : 30*i/(n-1) repartit les points a intervalle exactement
;  egal sur 30 frames, la periode meme a laquelle le jeu rappelle l'effet.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (cx, cy) deviennent (x, y) en PIXELS ECRAN : le Haxe projette lui-meme la case avec
;     isoToScreenStatic(cx, cy+1) (PORTAGE-FX §10.2), et le moteur n'a pas de grille.
;     L'appelant fournit ce point projete ; les decalages +5 / +15 restent appliques ici.
;   - `col` n'existe pas dans le source : la couleur est cablee a 0x00FFFF des deux cotes.
;     L'index est accepte par convention mais la variante $PAL_VAR_SEAT l'ignore.
;   - `count` s'ouvre en parametre - il commande AUSSI le pas du delai (30/(n-1)), donc
;     le changer etale l'anneau autrement mais toujours sur 30 frames.
; =====================================================================================
Func Fx_HighlightSeat($fX, $fY, $iColor = -1, $iCount = $CFG_SEAT_COUNT)
	; La variante porte une couleur fixe : l'index de couleur ne change rien.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SEAT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; delay = 30 * i/(n-1) : le dernier point part a la 30e frame, quel que soit n. Un
	; compte de 1 rendrait le denominateur nul - dans ce cas tout part sans delai.
	Local $fDelayStep = 0
	If $iCount > 1 Then $fDelayStep = $CFG_SEAT_DELAY_SPAN / ($iCount - 1)

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : l'angle, le rayon, l'alpha du
		; remplissage, la gravite, puis la vie. Le delai ne tire rien.
		Local $fAngle = Random(0, $UTIL_TWO_PI)                        ; a = rnd(0, 6.28)
		Local $fD = Random($CFG_SEAT_RADIUS_MIN, $CFG_SEAT_RADIUS_MAX) ; d = rnd(3,10)
		Local $fFillAlpha = Random($CFG_SEAT_ALPHA_MIN, $CFG_SEAT_ALPHA_MAX) ; rnd(0.5,0.7)
		Local $fGy = -Random($CFG_SEAT_GY_MIN, $CFG_SEAT_GY_MAX)       ; gy = -rnd(0.01,0.02)
		Local $fLife = Random($CFG_SEAT_LIFE_MIN, $CFG_SEAT_LIFE_MAX)  ; life = rnd(15,20)

		Local $iP = Particle_Spawn( _
				$fX + Cos($fAngle) * $fD + $CFG_SEAT_OFFSET_X, _ ; pt.x + cos(a)*d + 5
				$fY + Sin($fAngle) * $fD * $CFG_SEAT_FLATTEN_Y + $CFG_SEAT_OFFSET_Y, _ ; + sin(a)*d*0.5 + 15
				0, _                                   ; dx : reset() met 0, aucun n'est pose
				0, _                                   ; dy : reset() met 0, gy fera tout
				$CFG_SEAT_BOX, _                       ; drawBox largeur 1
				$CFG_SEAT_BOX, _                       ; drawBox hauteur 1
				$fLife, _                              ; life = rnd(15,20)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_SEAT_DA, _                        ; p.da = 0.1
				$fFillAlpha, _                         ; alpha du drawBox
				$CFG_SEAT_FRICTION, _                  ; frictX = 0.92
				$CFG_SEAT_FRICTION, _                  ; frictY = 0.92
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$i * $fDelayStep, _                    ; delay = 30*i/(n-1) - REGULIER
				0, _                                   ; gx = 0
				$fGy)                                  ; gy NEGATIF : le point flotte vers le haut
		Particle_SetGlow($iP)                          ; GlowFilter(0x00FFFF,0.8, 4,4, 2)
	Next
EndFunc   ;==>Fx_HighlightSeat

; =====================================================================================
;  EMETTEUR : Fx.streetSnow()
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2154](Fx.hx#L2154)) :
;
;      for( i in 0...3) {
;          var w = irnd(1,2);
;          var pt = Iso.isoToScreenStatic(Const.RWID+irnd(0,6), rnd(0,Const.RHEI));
;          var p = new Particle(pt.x+rnd(0,5,true), pt.y+rnd(0,5,true));
;          p.drawBox(w,w, 0xE4ECEF, 1);
;          p.dx = -rnd(0, 0.1);
;          p.dy = rnd(0.2, 0.3);
;          p.frictX = rnd(0.85, 0.95);
;          p.frictY = rnd(0.85, 0.95);
;          p.gx = -rnd(0,0.15);
;          p.gy = rnd(0.1,0.15);
;          p.alpha = 0;
;          p.da = 0.1;
;          p.life = rnd(5, 45);
;          register(p, NORMAL);
;      }
;
;  Trois flocons par appel, qui ENTRENT PAR LA DROITE DE LA GRILLE et non par le haut de
;  l'ecran - c'est ce qui le distingue de backSnow. Le pave $CFG_STREETSNOW_* dans
;  Utils.au3 detaille le reste, dont le premier effet porte a tirer sa FRICTION par
;  particule, et separement sur chaque axe.
;
;  Effet d'AMBIANCE, comme leaves et backSnow : son site d'appel (Manager.hx:8817) le
;  rejoue une frame Flash sur trois tant que le mod "xmas" est actif.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - le source n'a pas de (x, y) mais projette la case (RWID + irnd(0,6), rnd(0,RHEI)).
;     Comme column, l'emetteur travaille donc en ECARTS de cases : l'appelant fournit le
;     point ecran de la case d'entree (RWID, 0) et les decalages sont appliques ici avec
;     le pas isometrique de PORTAGE-FX §10.2. RWID n'apparait donc nulle part, et la
;     profondeur de piece reste le seul parametre a estimer ($CFG_STREETSNOW_ROOM_DEPTH).
;   - `col` n'existe pas dans le source : la couleur est cablee a 0xE4ECEF. L'index est
;     accepte par convention mais la variante $PAL_VAR_STREET_SNOW l'ignore.
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_StreetSnow($fX, $fY, $iColor = -1, $iCount = $CFG_STREETSNOW_COUNT)
	; La variante porte une couleur fixe : l'index de couleur ne change rien.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STREET_SNOW)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : le cote du carre, les deux
		; coordonnees de grille, les deux jitters, les deux vitesses, les deux frictions
		; (deux tirages DISTINCTS), les deux gravites, puis la vie.
		Local $fW = Random($CFG_STREETSNOW_SIZE_MIN, $CFG_STREETSNOW_SIZE_MAX, 1) ; w = irnd(1,2)
		Local $iCellX = Random(0, $CFG_STREETSNOW_ENTRY_CELLS, 1)      ; irnd(0,6) - au-dela du bord
		Local $fCellY = Random(0, $CFG_STREETSNOW_ROOM_DEPTH)          ; rnd(0, Const.RHEI)
		Local $fJitterX = Utils_Rnd(0, $CFG_STREETSNOW_JITTER, True)   ; rnd(0,5,true)
		Local $fJitterY = Utils_Rnd(0, $CFG_STREETSNOW_JITTER, True)   ; rnd(0,5,true)
		Local $fDx = -Random(0, $CFG_STREETSNOW_SPEED_X_MAX)           ; dx = -rnd(0,0.1)
		Local $fDy = Random($CFG_STREETSNOW_SPEED_Y_MIN, $CFG_STREETSNOW_SPEED_Y_MAX) ; dy = rnd(0.2,0.3)
		Local $fFrictX = Random($CFG_STREETSNOW_FRICT_MIN, $CFG_STREETSNOW_FRICT_MAX) ; rnd(0.85,0.95)
		Local $fFrictY = Random($CFG_STREETSNOW_FRICT_MIN, $CFG_STREETSNOW_FRICT_MAX) ; l'AUTRE tirage
		Local $fGx = -Random(0, $CFG_STREETSNOW_GX_MAX)                ; gx = -rnd(0,0.15)
		Local $fGy = Random($CFG_STREETSNOW_GY_MIN, $CFG_STREETSNOW_GY_MAX) ; gy = rnd(0.1,0.15)
		Local $fLife = Random($CFG_STREETSNOW_LIFE_MIN, $CFG_STREETSNOW_LIFE_MAX) ; rnd(5,45)

		; isoToScreenStatic(RWID + iCellX, fCellY) - isoToScreenStatic(RWID, 0) :
		;   x : +iCellX*14 - fCellY*14      y : +iCellX*7 + fCellY*7
		Local $fPx = $fX + ($iCellX - $fCellY) * $CFG_STREETSNOW_STEP_X + $fJitterX
		Local $fPy = $fY + ($iCellX + $fCellY) * $CFG_STREETSNOW_STEP_Y + $fJitterY

		Particle_Spawn( _
				$fPx, _                                ; pt.x + rnd(0,5,true)
				$fPy, _                                ; pt.y + rnd(0,5,true)
				$fDx, _                                ; dx NEGATIF : vers la GAUCHE
				$fDy, _                                ; dy = rnd(0.2,0.3) - il descend
				$fW, _                                 ; drawBox largeur w
				$fW, _                                 ; drawBox hauteur w : boite CARREE
				$fLife, _                              ; life = rnd(5,45)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_STREETSNOW_DA, _                  ; p.da = 0.1
				1, _                                   ; alpha du drawBox : 1 dans le source
				$fFrictX, _                            ; frictX = rnd(0.85,0.95) - PAR particule
				$fFrictY, _                            ; frictY : son PROPRE tirage
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				0, _                                   ; delay : aucun
				$fGx, _                                ; gx NEGATIF : vers la GAUCHE
				$fGy)                                  ; gy = rnd(0.1,0.15)
	Next
EndFunc   ;==>Fx_StreetSnow

; =====================================================================================
;  EMETTEUR : Fx.lightning(ifrom, ito, ?col=0x00BFFF)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2097](Fx.hx#L2097)) :
;
;      init();
;      var from = ifrom.getHead();
;      var to = {x:ito.sprite.x, y:ito.sprite.y}
;      var d = Lib.distance(from.x, from.y, to.x, to.y);
;      var a = Math.atan2(to.y-from.y, to.x-from.x);
;      var n = 7;
;      for(sub in 0...5) {
;          var p = new Particle(from.x, from.y);
;          p.graphics.moveTo(0,0);
;          p.graphics.lineStyle(1, 0xFFFFFF, 1);
;          for(i in 0...n) {
;              var x = Math.cos(a) * (d * (i+1)/n);
;              var y = Math.sin(a) * (d * (i+1)/n);
;              p.graphics.lineTo(x+rnd(1,5,true), y+rnd(1,5,true));
;          }
;          p.filters = [ new flash.filters.GlowFilter(col, 1, 8,16, 4) ];
;          p.life = rnd(2,4);
;          p.delay = sub*2;
;          register(p);
;      }
;
;  PREMIER EFFET PORTE QUI N'EST PAS FAIT DE BOITES. Il a demande la moitie polyligne
;  de la brique "lines" (BRIQUES-BLOQUANTES.md §5) : stockage des sommets dans
;  Particle.au3, stylo partage et liste de trace dans Renderer.au3. Le pave
;  $CFG_LIGHTNING_* d'Utils.au3 detaille l'effet - dont le point qui bloquait sa
;  lecture, l'ordre moveTo / lineStyle : il ne change rien, les sept segments sont bien
;  traces.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - les deux Iso deviennent deux POINTS ECRAN deja resolus (PORTAGE-FX §10.3). Le
;     source prend la TETE du lanceur et le sprite NU de la cible : cette asymetrie est
;     dans le source, pas dans le portage, et c'est a l'appelant de l'appliquer.
;   - `col` devient un index de palette. Le defaut 0x00BFFF n'est donc pas reproduit :
;     l'eclair suit la couleur courante, comme tous les autres emetteurs.
;   - `subs` (les eclairs superposes) et `segments` s'ouvrent en parametres, comme les
;     comptes partout ailleurs. Attention : le delai depend de l'indice d'eclair
;     (sub*2), l'etalement suit donc `subs`.
; =====================================================================================
Func Fx_Lightning($fFromX, $fFromY, $fToX, $fToY, $iColor = -1, _
		$iSubs = $CFG_LIGHTNING_SUBS, $iSegments = $CFG_LIGHTNING_SEGMENTS)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_LIGHTNING)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Distance et angle sont calcules UNE fois pour les cinq eclairs : ils partagent le
	; meme trajet, seules leurs deviations changent.
	Local $fDeltaX = $fToX - $fFromX
	Local $fDeltaY = $fToY - $fFromY
	Local $fDist = Sqrt($fDeltaX * $fDeltaX + $fDeltaY * $fDeltaY)   ; Lib.distance
	Local $fAngle = Utils_ATan2($fDeltaY, $fDeltaX)                  ; Math.atan2(dy, dx)
	Local $fCos = Cos($fAngle)
	Local $fSin = Sin($fAngle)

	For $iSub = 0 To $iSubs - 1
		; La particule nait au point de DEPART : les sommets de la polyligne sont donc
		; des ecarts a ce point, exactement comme les coordonnees de p.graphics le sont
		; au repere local du Sprite cote Flash.
		Local $iP = Particle_Spawn( _
				$fFromX, _                             ; new Particle(from.x, from.y)
				$fFromY, _
				0, _                                   ; dx : reset() met 0
				0, _                                   ; dy : reset() met 0
				0, _                                   ; boxW ignore : c'est une polyligne
				0, _                                   ; boxH ignore
				Random($CFG_LIGHTNING_LIFE_MIN, $CFG_LIGHTNING_LIFE_MAX), _ ; life = rnd(2,4)
				$iSlot, _
				1, _                                   ; alpha : le Haxe n'en pose pas -> 1
				0, _                                   ; da = 0 : rien n'anime l'alpha
				1, _                                   ; alpha du lineStyle : 1
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$iSub * $CFG_LIGHTNING_DELAY_STEP, _   ; delay = sub*2
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		; 1 moveTo + n lineTo = n+1 sommets. Le premier n'est PAS devie.
		Particle_SetPolyline($iP, $iSegments + 1, $CFG_LIGHTNING_PEN_WIDTH)
		Particle_SetGlow($iP)                          ; GlowFilter(col, 1, 8,16, 4)
		Particle_SetPolyVertex($iP, 0, 0, 0)           ; p.graphics.moveTo(0,0)

		For $i = 0 To $iSegments - 1
			; Le sommet non devie est sur la droite from-to, a d*(i+1)/n. Ordre des
			; tirages recopie ligne a ligne : la deviation en x, puis celle en y - deux
			; tirages independants, signes, et de norme au moins 1.
			Local $fAlong = $fDist * ($i + 1) / $iSegments
			Local $fVx = $fCos * $fAlong + Utils_Rnd($CFG_LIGHTNING_JITTER_MIN, $CFG_LIGHTNING_JITTER_MAX, True)
			Local $fVy = $fSin * $fAlong + Utils_Rnd($CFG_LIGHTNING_JITTER_MIN, $CFG_LIGHTNING_JITTER_MAX, True)
			Particle_SetPolyVertex($iP, $i + 1, $fVx, $fVy)
		Next
	Next
EndFunc   ;==>Fx_Lightning

; =====================================================================================
;  EMETTEUR : Fx.grade(iso, n)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:152](Fx.hx#L152)) :
;
;      init();
;
;      var pt = iso.getHead();
;      var tf = man.createField(Tx.LevelUp({_gain:n}), FBig, true);
;      tf.textColor = 0xFFFFFF;
;      tf.filters = [
;          new flash.filters.GlowFilter(0xFFB300,1, 4,4, 4),
;          new flash.filters.GlowFilter(0xE66200,1, 16,16, 2),
;      ];
;      tf.x = Std.int( -tf.textWidth*0.5 );
;
;      var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;      var p = new Particle(pt.x, pt.y);
;      p.reset();
;      p.dy = -12;
;      p.life = 60;
;      p.alpha = 0;
;      p.da = 0.3;
;      p.frictY = 0.8;
;      p.addChild(tf);
;      registerGlobal(p, BlendMode.NORMAL);
;
;  PREMIER EFFET PORTE FAIT D'UN CHAMP DE TEXTE, et le premier a demander une brique
;  moteur depuis lightning. Il a apporte la brique "text" (BRIQUES-BLOQUANTES.md §8) :
;  les deux polices privees et le cache de bitmaps par chaine dans Text.au3, la quatrieme
;  liste de trace dans Renderer.au3, un index de slot par particule dans Particle.au3.
;  Le pave $CFG_GRADE_* d'Utils.au3 detaille l'effet et ses ecarts assumes. La chaine
;  Tx.LevelUp, absente des sources Haxe, vient des textes du jeu (parametre $sText).
;
;  UNE SEULE PARTICULE : elle monte de 48 px en une quinzaine de frames sous
;  frictY = 0.8, puis reste IMMOBILE le reste de ses 60 frames de vie. Ce n'est pas un
;  texte qui derive.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le moteur n'a pas de scene isometrique. L'appelant fournit le
;     point ECRAN de la tete, le -6 de localToGlobal(pt.x, pt.y-6) reste ici pour que le
;     meme point d'ancrage donne le meme resultat (PORTAGE-FX §10.3).
;   - `n` reste le gain de note du source (un flottant, cf. Manager.hx:4634 :
;     fx.grade(s, noteDiv(gain))). Le jeu passe la chaine Tx.LevelUp resolue ; sans
;     elle, c'est ici que le gain devient une chaine.
;   - `col` n'existe pas dans le Haxe (le champ est blanc, les deux GlowFilter portent des
;     teintes cablees) : le defaut -1 est accepte pour l'uniformite des emetteurs, mais
;     $PAL_VAR_GRADE porte la meme paire de couleurs pour les quatre entrees de la
;     palette. La touche num + ne repeint donc PAS ce texte, comme pour buff, la
;     poussiere ou la neige.
; =====================================================================================
;
;  $sText (issue #1344) : la chaine Tx.LevelUp deja resolue par le jeu, qui a les textes
;  de l'original (« Note: +::gain:: »). Vide, le moteur compose le meme libelle seul.
Func Fx_Grade($fX, $fY, $fGain = $CFG_GRADE_DEMO_GAIN, $iColor = -1, $sText = "")
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_GRADE)   ; texte blanc, halo orange
	$g_bSimDirty = True                            ; visible des la frame suivante
	If $sText = "" Then $sText = $CFG_GRADE_TEXT_PREFIX & Fx_FormatGain($fGain)

	; Le champ est construit AVANT la particule, comme dans le source : c'est sa largeur
	; mesuree qui donne le recentrage. Le cache de Text.au3 ne rasterise la chaine qu'au
	; premier appel ; les suivants ne font qu'une recherche dans une table.
	; Le halo est CUIT avec le champ, dans l'espace du champ, exactement la ou Flash pose
	; ses GlowFilter : blur 4 et strength 4 pour le halo serre, celui qui domine.
	Local $iText = Text_GetSlot($TXT_FONT_BIG, $sText, $CFG_GRADE_GLOW_BLUR, $CFG_GRADE_GLOW_GAIN)

	; Hauteur de la montee : dy amorti par frictY a chaque frame, soit
	; |dy| x f / (1 - f). Le texte ne doit pas finir au-dessus du haut de la vue (un
	; eleve du premier rang) : son depart est alors abaisse d'autant.
	Local $fStartY = $fY - $CFG_GRADE_OFFSET_Y
	Local $fRise = Abs($CFG_GRADE_DY) * $CFG_GRADE_FRICT_Y / (1 - $CFG_GRADE_FRICT_Y)
	If $fStartY - $fRise < $CFG_GRADE_TOP_MARGIN Then $fStartY = $CFG_GRADE_TOP_MARGIN + $fRise

	Local $iP = Particle_Spawn( _
			$fX, _                                 ; pt.x
			$fStartY, _                            ; pt.y - 6, garde sous le haut de la vue
			0, _                                   ; dx : reset() met 0
			$CFG_GRADE_DY, _                       ; p.dy = -12
			0, _                                   ; boxW ignore : c'est un texte
			0, _                                   ; boxH ignore
			$CFG_GRADE_LIFE, _                     ; p.life = 60
			$iSlot, _
			0, _                                   ; p.alpha = 0
			$CFG_GRADE_DA, _                       ; p.da = 0.3
			1, _                                   ; alpha du champ : 1
			1, _                                   ; frictX : reset() met 1, grade n'y touche pas
			$CFG_GRADE_FRICT_Y, _                  ; p.frictY = 0.8
			0, _                                   ; rotation : le Haxe n'en pose pas
			0, _                                   ; dr = 0
			0, _                                   ; delay : aucun
			0, _                                   ; gx = 0
			0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
	If $iP < 0 Then Return                         ; pool plein : rien a decorer

	Particle_SetText($iP, $iText)                  ; p.addChild(tf)
EndFunc   ;==>Fx_Grade

; Rend le gain tel qu'un Float Haxe s'affiche dans une chaine : sans decimale quand il
; est entier, avec une seule sinon. Le source obtient ce formatage gratuitement par
; l'interpolation de Tx.LevelUp({_gain:n}) ; StringFormat("%g") d'AutoIt donnerait la
; notation exponentielle sur les grandes valeurs, d'ou ce test explicite.
Func Fx_FormatGain($fGain)
	If $fGain = Int($fGain) Then Return String(Int($fGain))
	Return StringFormat("%.1f", $fGain)
EndFunc   ;==>Fx_FormatGain

; =====================================================================================
;  EMETTEUR : Fx.xp(iso, n)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:177](Fx.hx#L177)) :
;
;      init();
;
;      var pt = iso.getHead();
;      var tf = man.createField("+"+n+" XP", FBig, true);
;      tf.textColor = 0xFFFF00;
;      tf.filters = [
;          new flash.filters.GlowFilter(0xFF9900,1, 2,2, 4),
;          new flash.filters.GlowFilter(0xB75700,1, 2,2, 4),
;          //new flash.filters.DropShadowFilter(2,90, 0xFFFF80,0.8, 0,0,1, 1,true),
;          new flash.filters.GlowFilter(0xFFD24A,0.9, 16,16, 2,2),
;          //new flash.filters.GlowFilter(0xFFBF00,1, 16,16, 1),
;      ];
;      tf.x = Std.int( -tf.textWidth*0.5 );
;
;      var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;      var p = new Particle(pt.x, pt.y);
;      p.reset();
;      p.dy = -7;
;      p.life = 40;
;      p.alpha = 0;
;      p.da = 0.3;
;      p.frictY = 0.8;
;      p.addChild(tf);
;      registerGlobal(p, BlendMode.NORMAL);
;
;  LE JUMEAU DE Fx_Grade, et le pave $CFG_XP_* d'Utils.au3 detaille en quoi : meme
;  structure ligne pour ligne, quatre nombres qui changent, et un texte qui monte de 28 px
;  en une quinzaine de frames avant de rester immobile la moitie de ses 40 frames de vie.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y), comme pour tous les emetteurs : l'appelant fournit le point
;     ECRAN de la tete, le -6 de localToGlobal(pt.x, pt.y-6) reste ici (PORTAGE-FX §10.3).
;   - `n` reste l'entier du source. Rien a reconstituer : la chaine "+"+n+" XP" est
;     litterale dans Fx.hx, contrairement au Tx.LevelUp de grade.
;   - `col` n'existe pas dans le Haxe : le defaut -1 est accepte pour l'uniformite des
;     emetteurs, mais $PAL_VAR_XP porte la meme paire de couleurs pour les quatre entrees
;     de la palette. La touche num + ne repeint donc PAS ce texte, comme grade.
; =====================================================================================
Func Fx_Xp($fX, $fY, $iGain = $CFG_XP_DEMO_GAIN, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_XP)      ; texte jaune, halo orange
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Le champ est construit AVANT la particule, comme dans le source : c'est sa largeur
	; mesuree qui donne le recentrage. Le halo est cuit dans l'espace du champ, la ou Flash
	; pose ses GlowFilter - blur 2 et strength 4, ceux du PREMIER des trois.
	Local $iText = Text_GetSlot($TXT_FONT_BIG, _
			$CFG_XP_TEXT_PREFIX & Int($iGain) & $CFG_XP_TEXT_SUFFIX, _
			$CFG_XP_GLOW_BLUR, $CFG_XP_GLOW_GAIN)

	Local $iP = Particle_Spawn( _
			$fX, _                                 ; pt.x
			$fY - $CFG_XP_OFFSET_Y, _              ; pt.y - 6
			0, _                                   ; dx : reset() met 0
			$CFG_XP_DY, _                          ; p.dy = -7
			0, _                                   ; boxW ignore : c'est un texte
			0, _                                   ; boxH ignore
			$CFG_XP_LIFE, _                        ; p.life = 40
			$iSlot, _
			0, _                                   ; p.alpha = 0
			$CFG_XP_DA, _                          ; p.da = 0.3
			1, _                                   ; alpha du champ : 1
			1, _                                   ; frictX : reset() met 1, xp n'y touche pas
			$CFG_XP_FRICT_Y, _                     ; p.frictY = 0.8
			0, _                                   ; rotation : le Haxe n'en pose pas
			0, _                                   ; dr = 0
			0, _                                   ; delay : aucun
			0, _                                   ; gx = 0
			0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
	If $iP < 0 Then Return                         ; pool plein : rien a decorer

	Particle_SetText($iP, $iText)                  ; p.addChild(tf)
EndFunc   ;==>Fx_Xp

; =====================================================================================
;  EMETTEUR : Fx.wordEvent(iso, str, ?col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:204](Fx.hx#L204)) :
;
;      init();
;      var pt = iso.getHead();
;      var tf = man.createField(str, FBig, true);
;      tf.textColor = col;
;      tf.filters = [ new flash.filters.GlowFilter(Color.brightnessInt(col, -0.8),1, 2,2, 4) ];
;      tf.x = Std.int( -tf.textWidth*0.5 );
;
;      var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;      var p = new Particle(pt.x, pt.y);
;      p.reset();
;      p.dy = -14;
;      p.life = 20;
;      p.alpha = 0;
;      p.da = 0.3;
;      p.frictY = 0.7;
;      p.addChild(tf);
;      registerGlobal(p, BlendMode.NORMAL);
;
;  LE PREMIER EFFET DE TEXTE DONT LA COULEUR SOIT UN PARAMETRE, donc le premier dont la
;  touche num + repeigne le rendu : $PAL_VAR_WORD_EVENT derive son halo de col
;  (brightnessInt -0.8) au lieu de porter une paire cablee. C'est aussi le SEUL des six
;  dont le halo soit reproduit sans perte - il n'a qu'un GlowFilter.
;
;  Le mouvement est bref : 33 px de montee sous frictY = 0.7, sur une vie de 20 frames.
;  Le pave $CFG_WORDEVENT_* d'Utils.au3 detaille les deux ecarts assumes, dont la chaine
;  reconstituee.
; =====================================================================================
Func Fx_WordEvent($fX, $fY, $sText = $CFG_WORDEVENT_DEMO_TEXT, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_WORD_EVENT, $FX_COL_WORDEVENT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $iText = Text_GetSlot($TXT_FONT_FLOAT, $sText, _
			$CFG_WORDEVENT_GLOW_BLUR, $CFG_WORDEVENT_GLOW_GAIN)

	Local $iP = Particle_Spawn( _
			$fX, _                                 ; pt.x
			$fY - $CFG_WORDEVENT_OFFSET_Y, _       ; pt.y - 6
			0, _                                   ; dx : reset() met 0
			$CFG_WORDEVENT_DY, _                   ; p.dy = -14
			0, _                                   ; boxW ignore : c'est un texte
			0, _                                   ; boxH ignore
			$CFG_WORDEVENT_LIFE, _                 ; p.life = 20
			$iSlot, _
			0, _                                   ; p.alpha = 0
			$CFG_WORDEVENT_DA, _                   ; p.da = 0.3
			1, _                                   ; alpha du champ : 1
			1, _                                   ; frictX : reset() met 1
			$CFG_WORDEVENT_FRICT_Y, _              ; p.frictY = 0.7
			0, _                                   ; rotation : le Haxe n'en pose pas
			0, _                                   ; dr = 0
			0, _                                   ; delay : aucun
			0, _                                   ; gx = 0
			0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
	If $iP < 0 Then Return                         ; pool plein : rien a decorer

	Particle_SetText($iP, $iText)                  ; p.addChild(tf)
EndFunc   ;==>Fx_WordEvent

; =====================================================================================
;  EMETTEUR : Fx.word(iso, str, ?col, ?xOffset)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:224](Fx.hx#L224)) :
;
;      init();
;      var pt = iso.getHead();
;      var tf = man.createField(str, FBig, true);
;      tf.textColor = col;
;      //tf.filters = [ new flash.filters.GlowFilter(col,0.8, 4,4, 1) ];
;      tf.filters = [ new flash.filters.GlowFilter(0x0,0.7, 2,2, 4) ];
;      tf.x = Std.int( -tf.textWidth*0.5 + xOffset );
;
;      var pt = man.buffer.localToGlobal(pt.x, pt.y-6);
;      var p = new Particle(pt.x, pt.y);
;      p.reset();
;      p.dy = -14;
;      p.life = 20;
;      p.alpha = 0;
;      p.da = 0.3;
;      p.frictY = 0.7;
;      p.addChild(tf);
;      register(p);
;
;  MEME LOI DE MOUVEMENT QUE Fx_WordEvent, aux trois nombres pres qui sont identiques.
;  Les deux seules differences sont le HALO (noir ici, donc un no-op en composition
;  additive : rien n'est cuit, cf. le pave $CFG_WORD_* d'Utils.au3) et le decalage
;  horizontal xOffset, applique a la PARTICULE et non au champ - avec l'ecart d'arrondi
;  d'au plus 1 px que ce pave detaille.
;
;  C'est donc le premier effet de texte porte SANS AUCUN HALO, et c'est fidele : le halo
;  du SWF sert a detacher le mot d'un decor clair, pas a l'illuminer.
; =====================================================================================
Func Fx_Word($fX, $fY, $sText = $CFG_WORD_DEMO_TEXT, $fXOffset = 0, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_WORD)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; $iBlur = 0 (le defaut) : aucun halo cuit. Le GlowFilter du source est NOIR et la
	; composition du moteur est additive - le cuire couterait un bitmap et un blit par
	; frame pour un resultat identique au pixel pres.
	Local $iText = Text_GetSlot($TXT_FONT_FLOAT, $sText)

	Local $iP = Particle_Spawn( _
			$fX + $fXOffset, _                     ; pt.x, plus le xOffset du champ
			$fY - $CFG_WORD_OFFSET_Y, _            ; pt.y - 6
			0, _                                   ; dx : reset() met 0
			$CFG_WORD_DY, _                        ; p.dy = -14
			0, _                                   ; boxW ignore : c'est un texte
			0, _                                   ; boxH ignore
			$CFG_WORD_LIFE, _                      ; p.life = 20
			$iSlot, _
			0, _                                   ; p.alpha = 0
			$CFG_WORD_DA, _                        ; p.da = 0.3
			1, _                                   ; alpha du champ : 1
			1, _                                   ; frictX : reset() met 1
			$CFG_WORD_FRICT_Y, _                   ; p.frictY = 0.7
			0, _                                   ; rotation : le Haxe n'en pose pas
			0, _                                   ; dr = 0
			0, _                                   ; delay : aucun
			0, _                                   ; gx = 0
			0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
	If $iP < 0 Then Return                         ; pool plein : rien a decorer

	Particle_SetText($iP, $iText)                  ; p.addChild(tf)
EndFunc   ;==>Fx_Word

; =====================================================================================
;  EMETTEUR : Fx.symbols(iso, c, count, ?col, ?slow, ?dx, ?dy)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:245](Fx.hx#L245)) :
;
;      init();
;      var pt = iso.getHead();
;      for(i in 0...count) {
;          var xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)];
;          var tf = man.createField(c, FSmall, true);
;          tf.textColor = col;
;          tf.x = Std.int( -tf.textWidth*0.5 );
;
;          var pt = man.buffer.localToGlobal(pt.x+xs[i%xs.length], pt.y);
;          var p = new Particle(pt.x+dx, pt.y+dy);
;          p.reset();
;          p.alpha = rnd(0.5, 1);
;          if( slow ) {
;              p.delay = rnd(0,3) + i*7;
;              p.dy = -rnd(0.8,1.5);
;              p.frictY = 0.96;
;              p.life = irnd(30,40);
;          }
;          else {
;              p.delay = rnd(0,1) + i*3;
;              p.dy = -rnd(6,12);
;              p.frictY = 0.7;
;              p.life = irnd(15,20);
;          }
;          p.addChild(tf);
;          registerGlobal(p);
;      }
;
;  LE PREMIER EFFET DE TEXTE A PLUSIEURS PARTICULES, le premier a etaler ses naissances
;  dans le temps (delay = i*7 en regime lent, soit ~2,5 s pour six symboles), et le premier
;  dont le champ n'ait AUCUN filtre. Le pave $CFG_SYMBOLS_* d'Utils.au3 detaille les deux
;  regimes et l'absence de halo.
;
;  TROIS TIRAGES PAR PARTICULE POUR UN SEUL UTILISE. Le tableau xs est reconstruit a chaque
;  tour de la boucle Haxe, ses trois entrees sont donc tirees a chaque fois alors que seule
;  i%3 est lue. Les trois sont refaits ici, dans le meme ordre : c'est la regle de la §6
;  etape 3, et sans elle la comparaison ligne a ligne du hasard ne tient plus.
;
;  Differences de SIGNATURE avec le Haxe : `iso` devient (x, y) - sans le -6 de grade,
;  symbols nait EXACTEMENT a la tete - et `col` passe en dernier comme dans tous les
;  emetteurs portes, alors que le Haxe le place avant `slow`.
; =====================================================================================
Func Fx_Symbols($fX, $fY, $sChar = $CFG_SYMBOLS_DEMO_TEXT, $iCount = $CFG_SYMBOLS_DEMO_COUNT, _
		$bSlow = False, $fDx = 0, $fDy = 0, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_SYMBOLS)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Le champ est le MEME pour les $iCount particules : une seule chaine, donc un seul
	; slot de cache. $iBlur = 0 : le source ne pose aucun filtre.
	Local $iText = Text_GetSlot($TXT_FONT_FLOAT, $sChar)

	For $i = 0 To $iCount - 1
		; xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)] : trois tirages, un seul lu.
		Local $fXsLeft = -Random($CFG_SYMBOLS_XS_SIDE_MIN, $CFG_SYMBOLS_XS_SIDE_MAX)
		Local $fXsMid = Utils_Rnd(0, $CFG_SYMBOLS_XS_MID, True)
		Local $fXsRight = Random($CFG_SYMBOLS_XS_SIDE_MIN, $CFG_SYMBOLS_XS_SIDE_MAX)

		; xs[i%xs.length] : un CYCLE de trois colonnes, pas un tirage.
		Local $fXs = $fXsRight
		Switch Mod($i, 3)
			Case 0
				$fXs = $fXsLeft
			Case 1
				$fXs = $fXsMid
		EndSwitch

		; Ordre des tirages du Haxe : alpha, PUIS delay, PUIS dy, PUIS life. Ils sont
		; calcules ici avant l'appel, et non dans sa liste d'arguments, parce que celle de
		; Particle_Spawn place la vie avant l'alpha.
		Local $fAlpha = Random($CFG_SYMBOLS_ALPHA_MIN, $CFG_SYMBOLS_ALPHA_MAX)
		; $fSpeedY et non $fDy : ce dernier est le DECALAGE du point de naissance, le
		; parametre dy du source, et AutoIt ne distingue pas la casse des variables.
		Local $fDelay, $fSpeedY, $fFrictY, $fLife
		If $bSlow Then
			$fDelay = Random(0, $CFG_SYMBOLS_SLOW_DELAY_MAX) + $i * $CFG_SYMBOLS_SLOW_DELAY_STEP
			$fSpeedY = -Random($CFG_SYMBOLS_SLOW_DY_MIN, $CFG_SYMBOLS_SLOW_DY_MAX)
			$fFrictY = $CFG_SYMBOLS_SLOW_FRICT_Y
			$fLife = Random($CFG_SYMBOLS_SLOW_LIFE_MIN, $CFG_SYMBOLS_SLOW_LIFE_MAX, 1)
		Else
			$fDelay = Random(0, $CFG_SYMBOLS_FAST_DELAY_MAX) + $i * $CFG_SYMBOLS_FAST_DELAY_STEP
			$fSpeedY = -Random($CFG_SYMBOLS_FAST_DY_MIN, $CFG_SYMBOLS_FAST_DY_MAX)
			$fFrictY = $CFG_SYMBOLS_FAST_FRICT_Y
			$fLife = Random($CFG_SYMBOLS_FAST_LIFE_MIN, $CFG_SYMBOLS_FAST_LIFE_MAX, 1)
		EndIf

		Local $iP = Particle_Spawn( _
				$fX + $fXs + $fDx, _               ; pt.x + xs[i%3], puis + dx
				$fY + $fDy, _                      ; pt.y + dy (aucun -6 ici)
				0, _                               ; dx : reset() met 0
				$fSpeedY, _                        ; p.dy
				0, _                               ; boxW ignore : c'est un texte
				0, _                               ; boxH ignore
				$fLife, _                          ; p.life = irnd(...)
				$iSlot, _
				$fAlpha, _                         ; p.alpha = rnd(0.5,1)
				0, _                               ; da = 0 : le Haxe n'anime pas l'alpha
				1, _                               ; alpha du champ : 1
				1, _                               ; frictX : reset() met 1
				$fFrictY, _                        ; p.frictY
				0, _                               ; rotation : le Haxe n'en pose pas
				0, _                               ; dr = 0
				$fDelay, _                         ; p.delay
				0, _                               ; gx = 0
				0)                                 ; gy = 0 (cf. PORTAGE-FX §4)
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetText($iP, $iText)              ; p.addChild(tf)
	Next
EndFunc   ;==>Fx_Symbols

; =====================================================================================
;  EMETTEUR : Fx.words(iso, wlist, count, spd)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:275](Fx.hx#L275)) :
;
;      init();
;      var pt = iso.getHead();
;      for(i in 0...count) {
;          var xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)];
;          var tf = man.createField(wlist[Std.random(wlist.length)], FSmall, true);
;          tf.x = Std.int( -tf.textWidth*0.5 );
;
;          var pt = man.buffer.localToGlobal(pt.x+xs[i%xs.length], pt.y);
;          var p = new Particle(pt.x, pt.y-20);
;          p.reset();
;          p.alpha = rnd(0.5, 1);
;          p.delay = (1/spd) * (rnd(0,3) + i*7);
;          p.dy = -rnd(0.8,1.5);
;          p.frictY = 0.96;
;          p.life = irnd(30,40);
;          p.addChild(tf);
;          registerGlobal(p);
;      }
;
;  C'EST Fx_Symbols EN REGIME LENT, aux trois differences que detaille le pave
;  $CFG_WORDS_* d'Utils.au3 : le mot est TIRE dans une liste (une fois par particule, et
;  APRES les trois tirages de xs), le delai est DIVISE par spd, et la naissance est 20 px
;  au-dessus de la tete. Les quatre lois de mouvement sont partagees avec symbols, d'ou
;  les constantes $CFG_SYMBOLS_SLOW_* reutilisees telles quelles.
;
;  Difference de SIGNATURE : `wlist:Array<String>` devient une CHAINE a separateurs.
;  AutoIt n'a pas de constante de type tableau, et un emetteur ne doit pas dependre d'un
;  global mutable pour son parametre par defaut ; la liste est donc decoupee une fois,
;  avant la boucle, et le tirage porte sur le tableau obtenu.
; =====================================================================================
Func Fx_Words($fX, $fY, $sWordList = $CFG_WORDS_DEMO_LIST, $iCount = $CFG_WORDS_DEMO_COUNT, _
		$fSpd = $CFG_WORDS_DEMO_SPD, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_WORDS)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Le drapeau 2 rend un tableau SANS son compte en [0] : $aWords[0] est donc bien le
	; premier mot, et Std.random(wlist.length) se traduit sans decalage d'indice.
	Local $aWords = StringSplit($sWordList, $CFG_WORDS_LIST_SEP, 2)
	Local $iLast = UBound($aWords) - 1
	If $iLast < 0 Then Return                      ; liste vide : rien a emettre

	; Le delai du source est divise par spd. Un spd nul ou negatif n'existe pas dans les
	; sites d'appel (ils vont de 1 a 2) et n'aurait pas de sens : la division est protegee
	; plutot que testee dans la boucle.
	Local $fDelayScale = 1
	If $fSpd > 0 Then $fDelayScale = 1 / $fSpd

	For $i = 0 To $iCount - 1
		; xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)] : trois tirages, un seul lu - meme
		; motif que symbols, et meme raison de les refaire tous les trois.
		Local $fXsLeft = -Random($CFG_SYMBOLS_XS_SIDE_MIN, $CFG_SYMBOLS_XS_SIDE_MAX)
		Local $fXsMid = Utils_Rnd(0, $CFG_SYMBOLS_XS_MID, True)
		Local $fXsRight = Random($CFG_SYMBOLS_XS_SIDE_MIN, $CFG_SYMBOLS_XS_SIDE_MAX)

		Local $fXs = $fXsRight
		Switch Mod($i, 3)
			Case 0
				$fXs = $fXsLeft
			Case 1
				$fXs = $fXsMid
		EndSwitch

		; wlist[Std.random(wlist.length)] : le QUATRIEME tirage du tour. Chaque mot
		; distinct occupe son propre slot de cache ; les tours suivants n'y font qu'une
		; recherche dans une table.
		Local $iText = Text_GetSlot($TXT_FONT_FLOAT, $aWords[Random(0, $iLast, 1)])

		; Puis l'ordre du Haxe : alpha, delay, dy, life.
		Local $fAlpha = Random($CFG_SYMBOLS_ALPHA_MIN, $CFG_SYMBOLS_ALPHA_MAX)
		Local $fDelay = $fDelayScale * (Random(0, $CFG_SYMBOLS_SLOW_DELAY_MAX) _
				+ $i * $CFG_SYMBOLS_SLOW_DELAY_STEP)
		Local $fSpeedY = -Random($CFG_SYMBOLS_SLOW_DY_MIN, $CFG_SYMBOLS_SLOW_DY_MAX)
		Local $fLife = Random($CFG_SYMBOLS_SLOW_LIFE_MIN, $CFG_SYMBOLS_SLOW_LIFE_MAX, 1)

		Local $iP = Particle_Spawn( _
				$fX + $fXs, _                      ; pt.x + xs[i%3]
				$fY - $CFG_WORDS_BIRTH_OFFSET_Y, _ ; pt.y - 20
				0, _                               ; dx : reset() met 0
				$fSpeedY, _                        ; p.dy = -rnd(0.8,1.5)
				0, _                               ; boxW ignore : c'est un texte
				0, _                               ; boxH ignore
				$fLife, _                          ; p.life = irnd(30,40)
				$iSlot, _
				$fAlpha, _                         ; p.alpha = rnd(0.5,1)
				0, _                               ; da = 0 : le Haxe n'anime pas l'alpha
				1, _                               ; alpha du champ : 1
				1, _                               ; frictX : reset() met 1
				$CFG_SYMBOLS_SLOW_FRICT_Y, _       ; p.frictY = 0.96
				0, _                               ; rotation : le Haxe n'en pose pas
				0, _                               ; dr = 0
				$fDelay, _                         ; p.delay = (1/spd) * (...)
				0, _                               ; gx = 0
				0)                                 ; gy = 0 (cf. PORTAGE-FX §4)
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetText($iP, $iText)              ; p.addChild(tf)
	Next
EndFunc   ;==>Fx_Words

; =====================================================================================
;  EMETTEUR : Fx.attention(iso, raise)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:900](Fx.hx#L900)) :
;
;      init();
;      var col = raise ? 0x80FF00 : 0xD83027;
;      var a = new Sprite();
;      a.graphics.lineStyle(2, col, 1);
;      var w = 2;
;      a.graphics.moveTo(-w,0);
;      a.graphics.lineTo(0,-w);
;      a.graphics.lineTo(w,0);
;
;      a.graphics.moveTo(0,-w);
;      a.graphics.lineTo(0,w);
;
;      a.scaleY = raise ? 1 : -1;
;
;      var p = new Particle(iso.sprite.x-6, iso.sprite.y + iso.headY + (raise?5:-1));
;      p.addChild(a);
;      p.reset();
;      p.alpha = 0;
;      p.da = 0.15;
;      p.gy = 0.02 * (raise?-1:1);
;      p.life = 20;
;      p.filters = [new flash.filters.GlowFilter(0x0,1, 2,2, 3)];
;      register(p, BlendMode.NORMAL);
;
;  DEUX PARTICULES POUR UNE FLECHE, et c'est la regle de la brique polyligne : une
;  polyligne portee = un SOUS-CHEMIN (PORTAGE-FX §5). Ce graphics en enchaine deux - le
;  chevron a trois sommets, puis la tige a deux -, ils deviennent donc deux particules
;  qui partagent la meme position, la meme loi de mouvement et la meme vie. Rien ne peut
;  les desynchroniser : aucun de leurs champs n'est tire au hasard.
;
;  LE PREMIER EFFET PORTE QUI TRACE AU STYLO DE 2 PX. lightning trace a 1 : la largeur est
;  bien un parametre par polyligne (cf. $g_afPolyPenW dans Renderer.au3), pas une constante
;  du moteur.
;
;  scaleY = -1 NIE LES ORDONNEES LOCALES, il ne deplace pas la particule. Le sens de la
;  fleche joue donc sur trois choses independantes, et le pave $CFG_ATTENTION_* d'Utils.au3
;  les detaille : la couleur, le signe des ordonnees du trace, le signe de la gravite - et
;  un quatrieme, le decalage vertical du point de naissance (+5 ou -1).
;
;  Differences de SIGNATURE avec le Haxe :
;   - `iso` devient (x, y) : le source lit iso.sprite.y + iso.headY, c'est-a-dire la TETE.
;     L'appelant fournit donc ce point ecran, et le -6 en x comme le +5 / -1 en y restent
;     ici (PORTAGE-FX §10.3).
;   - `col` n'existe pas dans le Haxe (les deux teintes sont cablees et choisies par
;     raise) : le defaut -1 est accepte pour l'uniformite, mais les deux variantes portent
;     la meme couleur pour les quatre entrees de la palette. La touche num + ne repeint
;     donc PAS cette fleche.
; =====================================================================================
Func Fx_Attention($fX, $fY, $bRaise = True, $iColor = -1)
	; Les quatre consequences de raise, posees une fois : couleur, decalage vertical du
	; point de naissance, signe des ordonnees locales (a.scaleY), signe de la gravite.
	Local $iVariant = $PAL_VAR_ATTN_DOWN
	Local $fOffsetY = $CFG_ATTENTION_OFFSET_DOWN
	Local $fFlipY = -1                             ; a.scaleY = -1
	Local $fGY = $CFG_ATTENTION_GY                 ; 0.02 * (raise ? -1 : 1)
	If $bRaise Then
		$iVariant = $PAL_VAR_ATTN_UP
		$fOffsetY = $CFG_ATTENTION_OFFSET_UP
		$fFlipY = 1
		$fGY = -$CFG_ATTENTION_GY
	EndIf

	Local $iSlot = Engine_ResolveSlot($iColor, $iVariant)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $fW = $CFG_ATTENTION_HALF_W              ; var w = 2
	Local $fPx = $fX + $CFG_ATTENTION_OFFSET_X     ; iso.sprite.x - 6
	Local $fPy = $fY + $fOffsetY                   ; ... + (raise ? 5 : -1)

	; --- Sous-chemin 1 : le chevron -------------------------------------------------
	; moveTo(-w,0) / lineTo(0,-w) / lineTo(w,0), soit 1 moveTo + 2 lineTo = 3 sommets.
	Local $iP = Particle_Spawn( _
			$fPx, _
			$fPy, _
			0, _                                   ; dx : reset() met 0
			0, _                                   ; dy : reset() met 0 - aucune vitesse
			0, _                                   ; boxW ignore : c'est une polyligne
			0, _                                   ; boxH ignore
			$CFG_ATTENTION_LIFE, _                 ; p.life = 20
			$iSlot, _
			0, _                                   ; p.alpha = 0
			$CFG_ATTENTION_DA, _                   ; p.da = 0.15
			1, _                                   ; alpha du lineStyle : 1
			1, _                                   ; frictX : reset() met 1
			1, _                                   ; frictY : reset() met 1 - aucune friction
			0, _                                   ; rotation : le Haxe n'en pose pas
			0, _                                   ; dr = 0
			0, _                                   ; delay : aucun
			0, _                                   ; gx = 0
			$fGY)                                  ; p.gy = 0.02 * (raise ? -1 : 1)
	If $iP < 0 Then Return                         ; pool plein : rien a decorer
	Particle_SetPolyline($iP, 3, $CFG_ATTENTION_PEN_WIDTH)
	Particle_SetPolyVertex($iP, 0, -$fW, 0)                    ; moveTo(-w, 0)
	Particle_SetPolyVertex($iP, 1, 0, -$fW * $fFlipY)          ; lineTo(0, -w)
	Particle_SetPolyVertex($iP, 2, $fW, 0)                     ; lineTo(w, 0)

	; --- Sous-chemin 2 : la tige ----------------------------------------------------
	; moveTo(0,-w) / lineTo(0,w) : 2 sommets, et exactement les memes champs que le
	; chevron - le source n'a qu'un Sprite, donc qu'une particule cote Flash.
	$iP = Particle_Spawn( _
			$fPx, _
			$fPy, _
			0, 0, 0, 0, _
			$CFG_ATTENTION_LIFE, _
			$iSlot, _
			0, _
			$CFG_ATTENTION_DA, _
			1, 1, 1, 0, 0, 0, 0, _
			$fGY)
	If $iP < 0 Then Return
	Particle_SetPolyline($iP, 2, $CFG_ATTENTION_PEN_WIDTH)
	Particle_SetPolyVertex($iP, 0, 0, -$fW * $fFlipY)          ; moveTo(0, -w)
	Particle_SetPolyVertex($iP, 1, 0, $fW * $fFlipY)           ; lineTo(0, w)
EndFunc   ;==>Fx_Attention

; =====================================================================================
;  EMETTEUR : Fx.waterShine(x, y, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:432](Fx.hx#L432)) :
;
;      var col = Color.saturationInt(col,0.5);
;      init();
;      var n = 50;
;      for(i in 0...n) {
;          var p = new Particle(x + 5 + rnd(0,6,true), y + rnd(0,20));
;          p.drawBox( rnd(10,15), 1, Color.lighten( col ,0.7 ), rnd(0.3, 0.6) );
;          p.reset();
;          p.delay = i*2 + rnd(0,5);
;          p.dsx = rnd(0, 0.05, true);
;          p.dx = rnd(0,0.5,true);
;          p.frictX = 0.9;
;          p.alpha = 0;
;          p.da = 0.05;
;          p.life = irnd(20,40);
;          p.filters = [
;              new flash.filters.GlowFilter(col,1, 2,2, 2),
;              new flash.filters.GlowFilter(col,1, 8,8, 2),
;          ];
;          register(p);
;      }
;
;  PREMIER EFFET PORTE DONT L'ECHELLE S'ANIME. Il a demande la brique "scale"
;  (BRIQUES-BLOQUANTES.md §2) : deux increments et un discriminant par particule dans
;  Particle.au3, deux multiplications a l'emission. Le pave $CFG_WATERSHINE_* d'Utils.au3
;  detaille l'effet - dont son dsx SIGNE, qui fait s'etirer la moitie des traits et se
;  resorber l'autre.
;
;  C'EST UN RIDEAU DE 3,3 s : delay = i*2 etale les 50 traits sur 100 frames Flash, le plus
;  long etalement des effets portes. Une image isolee n'en montre qu'une poignee.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante, et la
;     derivee de teinte est la variante $PAL_VAR_WATER_SHINE (partagee avec divineDoor).
;   - le compte s'ouvre en parametre, comme partout ailleurs. Attention : le delai depend
;     de l'indice (i*2), l'etalement suit donc le compte.
; =====================================================================================
Func Fx_WaterShine($fX, $fY, $iColor = -1, $iCount = $CFG_WATERSHINE_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_WATER_SHINE, $FX_COL_WATERSHINE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : la position, puis la boite et son
		; alpha, puis le delai, l'echelle, la vitesse et la vie.
		Local $fJitterX = Utils_Rnd(0, $CFG_WATERSHINE_JITTER_X, True)     ; rnd(0,6,true)
		Local $fSpreadY = Random(0, $CFG_WATERSHINE_SPREAD_Y)              ; rnd(0,20)
		Local $fBoxW = Random($CFG_WATERSHINE_SIZE_MIN, $CFG_WATERSHINE_SIZE_MAX) ; rnd(10,15)
		Local $fFillAlpha = Random($CFG_WATERSHINE_ALPHA_MIN, $CFG_WATERSHINE_ALPHA_MAX) ; rnd(0.3,0.6)
		Local $fDelay = $i * $CFG_WATERSHINE_DELAY_STEP + Random(0, $CFG_WATERSHINE_DELAY_RND)
		Local $fDsx = Utils_Rnd(0, $CFG_WATERSHINE_DSX_MAX, True)          ; dsx = rnd(0,0.05,true)
		Local $fDx = Utils_Rnd(0, $CFG_WATERSHINE_DX_MAX, True)            ; dx = rnd(0,0.5,true)
		Local $fLife = Random($CFG_WATERSHINE_LIFE_MIN, $CFG_WATERSHINE_LIFE_MAX, 1) ; irnd(20,40)

		Local $iP = Particle_Spawn( _
				$fX + $CFG_WATERSHINE_OFFSET_X + $fJitterX, _ ; x + 5 + rnd(0,6,true)
				$fY + $fSpreadY, _                     ; y + rnd(0,20)
				$fDx, _                                ; dx = rnd(0,0.5,true) - SIGNE
				0, _                                   ; dy : reset() met 0
				$fBoxW, _                              ; drawBox largeur rnd(10,15)
				$CFG_WATERSHINE_BOX_HEIGHT, _          ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(20,40)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_WATERSHINE_DA, _                  ; p.da = 0.05
				$fFillAlpha, _                         ; alpha du drawBox : rnd(0.3,0.6)
				$CFG_WATERSHINE_FRICT_X, _             ; frictX = 0.9
				1, _                                   ; frictY : reset() met 1
				0, _                                   ; rotation : le Haxe n'en pose pas
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = i*2 + rnd(0,5)
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 (cf. PORTAGE-FX §4)

		; ds et dsy sont nuls : seule la largeur s'anime. L'increment passe est donc
		; (ds + dsx) = dsx, deja additionne comme le veut la brique.
		Particle_SetScale($iP, $fDsx, 0)
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 2,2, 2) + (col,1, 8,8, 2)
	Next
EndFunc   ;==>Fx_WaterShine

; =====================================================================================
;  EMETTEUR : Fx.divineDoor(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:457](Fx.hx#L457)) :
;
;      var col = Color.saturationInt(col,0.5);
;      init();
;      var ad = 150;
;      var ar = rad(ad);
;      var n = 50;
;      for(i in 0...n) {
;          var p = new Particle(iso.sprite.x + 5 + rnd(0,6,true), iso.sprite.y + rnd(0,20));
;          p.drawBox( rnd(10,30), 1, Color.lighten( col ,0.7 ), rnd(0.3, 0.6) );
;          p.reset();
;          p.delay = i*2 + rnd(0,5);
;          p.rotation = ad;
;          var s = rnd(0.1, 0.3);
;          p.dx = Math.cos(ar)*s;
;          p.dy = Math.sin(ar)*s;
;          p.alpha = 0;
;          p.da = 0.05;
;          p.life = irnd(20,40);
;          p.filters = [
;              new flash.filters.GlowFilter(col,1, 2,2, 2),
;              new flash.filters.GlowFilter(col,1, 8,8, 2),
;          ];
;          p.onUpdate = function() {
;              p.scaleX = 1-p.time();
;          }
;          register(p);
;      }
;
;  LE JUMEAU DE waterShine : meme naissance, meme delai, meme couleur, meme vie. Trois
;  differences seulement - des traits deux fois plus longs, une orientation ET une
;  direction a 150 degres, et une echelle qui suit la VIE RESTANTE au lieu d'un increment.
;
;  LE onUpdate NE DEVIENT PAS UN HOOK. scaleX = 1 - time() avec
;  time() = 1 - (rlife + alpha)/(maxLife + 1) : les deux termes sont de l'etat deja
;  present, c'est donc un champ DERIVE ($PSCALE_TIME de la brique "scale"), pas un appel
;  par particule et par frame. L'alpha en fait partie - ce n'est PAS 1 - life/maxLife.
;
;  Comme surprise, il utilise LES DEUX facteurs degres -> radians sur le meme angle : le
;  rad() du Haxe pour la direction, la conversion exacte de Flash pour l'orientation de la
;  boite (cf. le pave de ces constantes dans Utils.au3).
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le Haxe ancre sur le sprite NU, et le +5 en x comme le
;     rnd(0,20) en y restent ici (PORTAGE-FX §10.3).
;   - `col` devient un index de palette, dans la variante $PAL_VAR_WATER_SHINE partagee
;     avec waterShine.
;   - le compte s'ouvre en parametre ; le delai depend de l'indice (i*2).
; =====================================================================================
Func Fx_DivineDoor($fX, $fY, $iColor = -1, $iCount = $CFG_DIVINEDOOR_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_WATER_SHINE, $FX_COL_DIVINEDOOR)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; ad = 150 degres, une fois pour les 50 traits : ar pour la direction (le rad() du
	; Haxe, avec son 3.1416), la conversion exacte pour l'orientation de la boite.
	Local $fAr = $CFG_DIVINEDOOR_ANGLE_DEG * $UTIL_LIB_RAD
	Local $fCos = Cos($fAr)
	Local $fSin = Sin($fAr)
	Local $fRotation = $CFG_DIVINEDOOR_ANGLE_DEG * $UTIL_DEG_TO_RAD

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position, boite et son alpha, delai,
		; vitesse, vie.
		Local $fJitterX = Utils_Rnd(0, $CFG_DIVINEDOOR_JITTER_X, True)     ; rnd(0,6,true)
		Local $fSpreadY = Random(0, $CFG_DIVINEDOOR_SPREAD_Y)              ; rnd(0,20)
		Local $fBoxW = Random($CFG_DIVINEDOOR_SIZE_MIN, $CFG_DIVINEDOOR_SIZE_MAX) ; rnd(10,30)
		Local $fFillAlpha = Random($CFG_DIVINEDOOR_ALPHA_MIN, $CFG_DIVINEDOOR_ALPHA_MAX) ; rnd(0.3,0.6)
		Local $fDelay = $i * $CFG_DIVINEDOOR_DELAY_STEP + Random(0, $CFG_DIVINEDOOR_DELAY_RND)
		Local $fSpeed = Random($CFG_DIVINEDOOR_SPEED_MIN, $CFG_DIVINEDOOR_SPEED_MAX) ; s = rnd(0.1,0.3)
		Local $fLife = Random($CFG_DIVINEDOOR_LIFE_MIN, $CFG_DIVINEDOOR_LIFE_MAX, 1) ; irnd(20,40)

		Local $iP = Particle_Spawn( _
				$fX + $CFG_DIVINEDOOR_OFFSET_X + $fJitterX, _ ; sprite.x + 5 + rnd(0,6,true)
				$fY + $fSpreadY, _                     ; sprite.y + rnd(0,20)
				$fCos * $fSpeed, _                     ; dx = cos(ar)*s
				$fSin * $fSpeed, _                     ; dy = sin(ar)*s
				$fBoxW, _                              ; drawBox largeur rnd(10,30)
				$CFG_DIVINEDOOR_BOX_HEIGHT, _          ; drawBox hauteur 1
				$fLife, _                              ; life = irnd(20,40)
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_DIVINEDOOR_DA, _                  ; p.da = 0.05
				$fFillAlpha, _                         ; alpha du drawBox : rnd(0.3,0.6)
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				$fRotation, _                          ; rotation = ad (degres exacts)
				0, _                                   ; dr = 0
				$fDelay, _                             ; delay = i*2 + rnd(0,5)
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 (cf. PORTAGE-FX §4)

		; scaleX = 1 - time() : le mode TIME ignore l'increment en x. scaleY n'est pas
		; anime (le Haxe ne touche ni ds ni dsy), son increment est donc nul.
		Particle_SetScale($iP, 0, 0, $PSCALE_TIME)
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 2,2, 2) + (col,1, 8,8, 2)
	Next
EndFunc   ;==>Fx_DivineDoor

; =====================================================================================
;  EMETTEUR : Fx.sacredHalo(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:487](Fx.hx#L487)) :
;
;      init();
;      var pt = iso.getHead();
;      for( i in 0...70 ) {
;          var p = new Particle( pt.x, pt.y-4 );
;          var a = -rnd(-1, 4.14);
;          p.reset();
;          p.graphics.lineStyle(1, 0xffffff, rnd(0.5, 1));
;          p.graphics.moveTo(14, 1);
;          p.graphics.lineTo(14, 0);
;          p.dr = rnd(0.1, 2) * (a<-1.57 ? 1 : -1);
;          p.dsx = -rnd(0.008, 0.010);
;          p.alpha = 0;
;          p.da = 0.07;
;          p.delay = i*0.3;
;          p.rotation = deg(a);
;          p.filters = [
;              new flash.filters.GlowFilter(col,1, 8,8,5),
;          ];
;          register(p);
;      }
;
;  LE PREMIER EFFET QUI COMBINE LES DEUX BRIQUES : une polyligne (deja en place depuis
;  lightning) et l'echelle animee (apportee par waterShine). Il n'a rien demande de neuf.
;
;  UN POINT EN ORBITE. moveTo(14,1) / lineTo(14,0) est un segment de 1 px de long decale de
;  14 px du centre : la particule ne se deplace pas (dx = dy = 0, aucune gravite), elle
;  TOURNE sur elle-meme, et c'est la rotation d'un sommet excentre qui fait tourner le
;  point autour de la tete. Les sommets etant stockes en coordonnees LOCALES, aucun champ
;  "rayon d'orbite" n'a ete necessaire - c'est ce que le §5 de BRIQUES-BLOQUANTES.md avait
;  tranche avant d'ecrire une ligne.
;
;  L'ECHELLE FAIT RENTRER L'ORBITE : dsx negatif reduit la coordonnee x des deux sommets,
;  donc le rayon. Sur 32 a 63 frames de vie, le facteur tombe a ~0,5 et la couronne se
;  resserre en tournant.
;
;  LE SENS DE ROTATION DEPEND DE L'ANGLE (+1 sous -1,57 rad, -1 au-dessus) : les deux
;  moities de la couronne tournent en sens inverse et CONVERGENT. Ce n'est pas un tirage de
;  plus, c'est le meme angle relu.
;
;  LA VIE VIENT DU CONSTRUCTEUR, comme celle de cloud : 32 + Std.random(32).
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit iso.getHead(), l'appelant fournit donc la TETE
;     et le -4 en y reste ici (PORTAGE-FX §10.3).
;   - `col` devient un index de palette : le defaut -1 suit la couleur courante, sur la
;     variante STANDARD (trait blanc, halo teinte) - le modele de Fx.explosion.
;   - le compte s'ouvre en parametre ; le delai depend de l'indice (i*0.3).
; =====================================================================================
Func Fx_SacredHalo($fX, $fY, $iColor = -1, $iCount = $CFG_SACREDHALO_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_SACREDHALO)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $fPy = $fY + $CFG_SACREDHALO_OFFSET_Y    ; new Particle(pt.x, pt.y-4)

	For $i = 0 To $iCount - 1
		; La vie est tiree la ou le CONSTRUCTEUR la tire, donc avant tout le reste :
		; l'effet ne pose pas life et reset() n'y touche pas.
		Local $fLife = $CFG_SACREDHALO_LIFE_MIN + Random(0, $CFG_SACREDHALO_LIFE_STEPS, 1)

		; a = -rnd(-1, 4.14) : l'angle couvre [-4.14, 1] radians. deg(a) puis la lecture
		; en degres de Flash se compensent, l'angle passe donc en radians tel quel (le
		; meme aller-retour que Fx.explosion, cf. Engine_Explode).
		Local $fA = -Random($CFG_SACREDHALO_ANGLE_MIN, $CFG_SACREDHALO_ANGLE_MAX)
		Local $fPenAlpha = Random($CFG_SACREDHALO_ALPHA_MIN, $CFG_SACREDHALO_ALPHA_MAX) ; lineStyle
		Local $fDr = Random($CFG_SACREDHALO_DR_MIN, $CFG_SACREDHALO_DR_MAX)  ; rnd(0.1,2), en DEGRES
		If $fA >= $CFG_SACREDHALO_FLIP_ANGLE Then $fDr = -$fDr               ; (a<-1.57 ? 1 : -1)
		Local $fDsx = -Random($CFG_SACREDHALO_DSX_MIN, $CFG_SACREDHALO_DSX_MAX) ; dsx NEGATIF

		Local $iP = Particle_Spawn( _
				$fX, _                                 ; pt.x
				$fPy, _                                ; pt.y - 4
				0, _                                   ; dx : reset() met 0
				0, _                                   ; dy : reset() met 0
				0, _                                   ; boxW ignore : c'est une polyligne
				0, _                                   ; boxH ignore
				$fLife, _                              ; life du constructeur : 32 + irnd
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_SACREDHALO_DA, _                  ; p.da = 0.07
				$fPenAlpha, _                          ; alpha du lineStyle : rnd(0.5,1)
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY : reset() met 1
				$fA, _                                 ; rotation = deg(a), en radians
				$fDr * $UTIL_DEG_TO_RAD, _             ; dr : degres/frame -> radians
				$i * $CFG_SACREDHALO_DELAY_STEP, _     ; delay = i*0.3
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		; moveTo(14,1) / lineTo(14,0) : 2 sommets, en coordonnees LOCALES - c'est la
		; rotation de la particule qui les met en orbite.
		Particle_SetPolyline($iP, 2, $CFG_SACREDHALO_PEN_WIDTH)
		Particle_SetPolyVertex($iP, 0, $CFG_SACREDHALO_ORBIT_X, $CFG_SACREDHALO_SEG_Y0)
		Particle_SetPolyVertex($iP, 1, $CFG_SACREDHALO_ORBIT_X, $CFG_SACREDHALO_SEG_Y1)

		; dsx seul, comme waterShine : ds et dsy sont nuls.
		Particle_SetScale($iP, $fDsx, 0)
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 8,8, 5)
	Next
EndFunc   ;==>Fx_SacredHalo

; =====================================================================================
;  EMETTEUR : Fx.notes(iso, count, spd)
;
;  Transcription litterale du source TeacherStory :
;
;      var pt = iso.getHead();
;      for(i in 0...count) {
;          var xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)];
;          var pt = man.buffer.localToGlobal(pt.x+xs[i%xs.length], pt.y);
;          var p = new Particle(pt.x, pt.y-20);
;
;          var s = man.tiles.getSpriteRandom("note", Std.random);
;          s.setCenter(0.5,0.5);
;          p.addChild(s);
;
;          p.reset();
;          p.alpha = rnd(0.5, 1);
;          p.delay = (1/spd) * (rnd(0,3) + i*7);
;          p.dy = -rnd(0.8,1.5);
;          p.frictY = 0.96;
;          p.life = irnd(30,40);
;          p.onKill = function() { s.destroy(); }
;          registerGlobal(p);
;      }
;
;  LE PREMIER EFFET PORTE DONT LA PARTICULE EST UN SPRITE D'ATLAS. Tout le detail du
;  portage - la planche, sa decoupe, l'ancre au centre, l'absence de halo et l'absence de
;  teinte - est dans le pave en tete de Sprite.au3 ; le pave NOTES d'Utils.au3 donne les
;  cinq points de fidelite de l'effet lui-meme.
;
;  Deux choses a ne pas perdre en relisant ce code :
;
;   - LES TROIS COLONNES SONT TIREES A CHAQUE TOUR et une seule sert (xs[i%3]). Les deux
;     tirages perdus sont reproduits : c'est ce qui garde la comparaison ligne a ligne
;     avec le Haxe (PORTAGE-FX §6 etape 3).
;   - LE SPRITE EST TIRE AVANT L'ALPHA. getSpriteRandom() consomme un Std.random entre le
;     placement et p.alpha : le slot est donc resolu ici, avant Particle_Spawn, et pose
;     juste apres.
;
;  onKill ne detruit qu'un objet d'affichage Flash. Le moteur partage un slot d'atlas
;  immuable : rien a liberer, aucun Call() a ecrire.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit iso.getHead(), l'appelant fournit donc la TETE
;     et le -20 en y reste ici (PORTAGE-FX §10.3).
;   - `count` et `spd` restent des parametres, aux valeurs du seul site d'appel du jeu
;     (Manager.hx:7751, fx.notes(s, 8, 1.2)).
;   - `col` n'existe pas dans le source, et l'index de palette n'est de toute facon jamais
;     lu pour un sprite : le parametre est la par convention d'emetteur, rien de plus.
; =====================================================================================
Func Fx_Notes($fX, $fY, $iCount = $CFG_NOTES_COUNT, $fSpeed = $CFG_NOTES_SPEED, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_NOTES)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; 1/spd : une vitesse nulle ou negative n'a pas de sens et ferait une division par zero.
	If $fSpeed <= 0 Then $fSpeed = $CFG_NOTES_SPEED
	Local $fInvSpeed = 1 / $fSpeed
	Local $fPy = $fY + $CFG_NOTES_OFFSET_Y         ; new Particle(pt.x, pt.y-20)

	For $i = 0 To $iCount - 1
		; xs = [-rnd(3,6), rnd(0,1,true), rnd(3,6)] : les TROIS colonnes, dans l'ordre.
		Local $fLeft = -Random($CFG_NOTES_SPREAD_MIN, $CFG_NOTES_SPREAD_MAX)
		Local $fMid = Utils_Rnd(0, $CFG_NOTES_CENTER_JITTER, True)
		Local $fRight = Random($CFG_NOTES_SPREAD_MIN, $CFG_NOTES_SPREAD_MAX)
		Local $fOffX = $fLeft                      ; xs[i % 3]
		Switch Mod($i, 3)
			Case 1
				$fOffX = $fMid
			Case 2
				$fOffX = $fRight
		EndSwitch

		; getSpriteRandom("note", Std.random) : tire AVANT p.alpha cote Haxe.
		Local $iFrame = Sprite_GetRandomFrame($SPR_GROUP_NOTE)

		Local $fAlpha = Random($CFG_NOTES_ALPHA_MIN, $CFG_NOTES_ALPHA_MAX)   ; pas de da
		Local $fDelay = $fInvSpeed * (Random(0, $CFG_NOTES_DELAY_RND) + $i * $CFG_NOTES_DELAY_STEP)
		Local $fDy = -Random($CFG_NOTES_SPEED_Y_MIN, $CFG_NOTES_SPEED_Y_MAX)
		Local $fLife = Random($CFG_NOTES_LIFE_MIN, $CFG_NOTES_LIFE_MAX, 1)   ; irnd(30,40)

		Local $iP = Particle_Spawn( _
				$fX + $fOffX, _                        ; pt.x + xs[i%3]
				$fPy, _                                ; pt.y - 20
				0, _                                   ; dx : reset() met 0
				$fDy, _                                ; dy = -rnd(0.8,1.5)
				0, _                                   ; boxW ignore : c'est un sprite
				0, _                                   ; boxH ignore
				$fLife, _
				$iSlot, _
				$fAlpha, _                             ; p.alpha = rnd(0.5,1)
				0, _                                   ; da : aucun
				1, _                                   ; alphaMax : pas de drawBox
				1, _                                   ; frictX : reset() met 1
				$CFG_NOTES_FRICT_Y, _                  ; frictY = 0.96
				0, _                                   ; rotation : aucune
				0, _                                   ; dr : aucun
				$fDelay, _
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		Particle_SetSprite($iP, $iFrame)
	Next
EndFunc   ;==>Fx_Notes

; =====================================================================================
;  EMETTEUR : Fx.done(iso, col)
;
;  Transcription litterale du source TeacherStory - le Haxe complet est recopie dans le
;  pave DONE d'Utils.au3, qui porte aussi les quatre points de fidelite et l'ecart assume
;  sur le blend OVERLAY du disque au sol.
;
;  TROIS GROUPES, TROIS ANCRAGES, dans l'ordre du source :
;
;   1. quinze paillettes 1x1 blanches qui TOMBENT depuis la tete, halo teinte ;
;   2. dix barres verticales de 15 a 20 px qui glissent vers le bas depuis le sprite nu ;
;   3. un disque de 15 px de rayon APLATI de moitie, aux pieds, qui vit 140 frames.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : l'appelant fournit le point du SPRITE, et les deux autres
;     ancrages en derivent ici (+12 pour la tete d'un Student, +24 pour les pieds,
;     PORTAGE-FX §10.3). C'est le seul emetteur porte a en resoudre trois.
;   - `col` devient un index de palette. Les paillettes sont en $PAL_VAR_STANDARD (coeur
;     blanc, halo teinte), les rayons en $PAL_VAR_DONE_RAY (coeur eclairci, halo col nu),
;     le disque en $PAL_VAR_SNOW (blanc des deux cotes, comme son BlurFilter le veut).
; =====================================================================================
;  $bGroundDisc = False : le disque au sol n'est PAS emis. L'original le pose sur le
;  calque DP_BG_FX (back()), derriere les personnages et le mobilier ; la couche du
;  moteur est composee par-dessus tout. Le jeu le dessine donc lui-meme, avant ses
;  tables (GroundGlow.au3, issue #1137), et appelle cet emetteur sans lui.
Func Fx_Done($fX, $fY, $iColor = -1, $bGroundDisc = True)
	Local $iSlotDust = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_DONE)
	Local $iSlotRay = Engine_ResolveSlot($iColor, $PAL_VAR_DONE_RAY, $FX_COL_DONE)
	Local $iSlotDisc = Engine_ResolveSlot($iColor, $PAL_VAR_SNOW)       ; blanc / blanc
	$g_bSimDirty = True                            ; visible des la frame suivante

	; Les deux groupes de boucles tirent les memes grandeurs : les variables de travail
	; sont declarees une fois ici, comme dans les emetteurs a plusieurs lots deja portes.
	Local $fJx, $fRise, $fBoxAlpha, $fDy, $fFrictY, $fDelay, $fLife, $fLen, $fSpeed

	; --- 1. Paillettes tombantes, depuis la TETE ------------------------------------
	Local $fHeadY = $fY + $CFG_DONE_HEAD_Y
	For $i = 0 To $CFG_DONE_DUST_COUNT - 1
		$fJx = Utils_Rnd(0, $CFG_DONE_DUST_JITTER_X, True)              ; rnd(0,10,true)
		$fRise = Random($CFG_DONE_DUST_RISE_MIN, $CFG_DONE_DUST_RISE_MAX)
		$fBoxAlpha = Random($CFG_DONE_DUST_ALPHA_MIN, $CFG_DONE_DUST_ALPHA_MAX)
		$fDy = Random($CFG_DONE_DUST_SPEED_Y_MIN, $CFG_DONE_DUST_SPEED_Y_MAX)
		$fFrictY = Random($CFG_DONE_DUST_FRICT_Y_MIN, $CFG_DONE_DUST_FRICT_Y_MAX)
		$fDelay = $i * $CFG_DONE_DUST_DELAY_STEP + Random(0, $CFG_DONE_DUST_DELAY_RND)
		$fLife = Random($CFG_DONE_DUST_LIFE_MIN, $CFG_DONE_DUST_LIFE_MAX)

		Local $iDust = Particle_Spawn($fX + $fJx, $fHeadY - $fRise, _
				0, $fDy, _                             ; dx : reset() met 0 ; dy vers le BAS
				$CFG_DONE_DUST_SIZE, $CFG_DONE_DUST_SIZE, _
				$fLife, $iSlotDust, _
				0, $CFG_DONE_DUST_DA, $fBoxAlpha, _    ; alpha = 0, da = 0.1
				1, $fFrictY, _                         ; frictX : reset() met 1
				0, 0, $fDelay, 0, 0)
		Particle_SetGlow($iDust)                       ; GlowFilter(col,1, 4,4, 4)
	Next

	; --- 2. Lumiere divine, depuis le SPRITE NU --------------------------------------
	; a = 1.57 : la barre est DEBOUT et sa vitesse est presque verticale. deg(a) puis la
	; lecture en degres de Flash se compensent, l'angle passe donc en radians tel quel
	; (le meme aller-retour que Fx.explosion, cf. Engine_Explode).
	Local $fCos = Cos($CFG_DONE_RAY_ANGLE)
	Local $fSin = Sin($CFG_DONE_RAY_ANGLE)
	For $i = 0 To $CFG_DONE_RAY_COUNT - 1
		$fJx = Utils_Rnd(0, $CFG_DONE_RAY_JITTER_X, True)               ; rnd(0,8,true)
		$fRise = Random($CFG_DONE_RAY_RISE_MIN, $CFG_DONE_RAY_RISE_MAX)
		$fLen = Random($CFG_DONE_RAY_SIZE_MIN, $CFG_DONE_RAY_SIZE_MAX)
		$fBoxAlpha = Random($CFG_DONE_RAY_ALPHA_MIN, $CFG_DONE_RAY_ALPHA_MAX)
		; p.delay = rnd(0,5) : tirage CONSOMME puis ECRASE cinq lignes plus bas. Reproduit
		; pour garder l'ordre des tirages du source.
		Random(0, $CFG_DONE_RAY_DELAY_FIRST)
		$fSpeed = Random($CFG_DONE_RAY_SPEED_MIN, $CFG_DONE_RAY_SPEED_MAX)
		$fDelay = $i * $CFG_DONE_RAY_DELAY_STEP + Random(0, $CFG_DONE_RAY_DELAY_RND)
		$fLife = Random($CFG_DONE_RAY_LIFE_MIN, $CFG_DONE_RAY_LIFE_MAX, 1)

		Local $iRay = Particle_Spawn($fX + $fJx, $fY - $fRise, _
				$fCos * $fSpeed, $fSin * $fSpeed, _
				$fLen, $CFG_DONE_RAY_BOX_HEIGHT, _
				$fLife, $iSlotRay, _
				0, $CFG_DONE_RAY_DA, $fBoxAlpha, _     ; alpha = 0, da = 0.05
				1, 1, _                                ; reset() met les deux frictions a 1
				$CFG_DONE_RAY_ANGLE, 0, $fDelay, 0, 0)
		; Le rayon porte BlurFilter(8,8) ET GlowFilter(col,1, 8,8, 1) : le halo est pose.
		; Le disque au sol (groupe 3), lui, n'a qu'un BlurFilter - pas de halo.
		Particle_SetGlow($iRay)
	Next

	If Not $bGroundDisc Then Return

	; --- 3. Disque au sol, aux PIEDS -------------------------------------------------
	; drawCircle(15, 0xffffff, 0.7) aplati par scaleY = 0.5 : une ellipse de 30x15. C'est
	; le seul usage porte d'une echelle STATIQUE - aucun increment, juste un depart
	; anisotrope, que Particle_SetScale accepte par ses deux derniers parametres.
	Local $iP = Particle_Spawn($fX, $fY + $CFG_DONE_FEET_Y, _
			0, 0, _                                    ; reset() met dx et dy a 0
			0, 0, _                                    ; boxW / boxH ignores : c'est un cercle
			$CFG_DONE_DISC_LIFE, $iSlotDisc, _
			0, $CFG_DONE_DISC_DA, $CFG_DONE_DISC_ALPHA, _
			1, 1, 0, 0, 0, 0, 0)
	If $iP >= 0 Then
		Particle_SetCircle($iP, $CFG_DONE_DISC_RADIUS, $PCIRCLE_FILL)
		Particle_SetScale($iP, 0, 0, $PSCALE_LINEAR, 1, $CFG_DONE_DISC_SCALE_Y)
	EndIf
EndFunc   ;==>Fx_Done

; =====================================================================================
;  EMETTEUR : Fx.orb(mc, cx, cy)
;
;  Transcription litterale du source TeacherStory - le Haxe complet, la reconstitution de
;  la geometrie du HUD et les quatre ecarts assumes sont dans le pave ORB d'Utils.au3.
;
;  LE TAUX DE REMPLISSAGE EST UN PARAMETRE, et c'est la seule liberte prise sur la
;  structure : le source le lit dans man.hud._maskFeu.scaleY, un objet du .fla absent des
;  sources. Tout le reste s'en deduit - le rayon 21 vient des tests de distance du source,
;  la hauteur du masque a plein vaut le diametre parce que la surface doit atteindre le
;  haut de l'orbe a r = 1.
;
;  TROIS COUCHES, dans l'ordre du source :
;
;   1. une ou deux BULLES en contour, nees sur un arc de la moitie basse, qui montent
;      jusqu'a la surface du liquide ;
;   2. les GOUTTES de surface, en disques pleins couleur de soin, posees exactement sur la
;      ligne du liquide et rejetees si elles sortent du disque de 21 px, bord de la forme
;      compris (cf. CONFINEMENT plus bas) ;
;   3. la FUMEE, en disques blancs, un pixel plus haut et seulement sous 70 % de
;      remplissage.
;
;  Les deux dernieres tirent au sort une position et RECOMMENCENT si elle sort de l'orbe,
;  dans un budget de 20 essais partage avec les succes : un remplissage bas, ou la ligne du
;  liquide est loin du centre, rend donc moins de particules que demande.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `mc` disparait : le blend et les calques sont globaux dans ce moteur.
;   - `r` devient le parametre $fFill, cf. ci-dessus.
;   - il n'y a pas de `col` : la couleur des gouttes est la constante de soin de Const.hx
;     ($PAL_VAR_ORB_SURFACE), celle des bulles et de la fumee est du blanc ($PAL_VAR_SNOW).
;     Le parametre est la par convention d'emetteur - la touche num + ne repeint donc rien
;     de cet effet.
;
;  DEUX ECARTS VOLONTAIRES AU PORTAGE, tous les deux parce que le SWF tournait a 1:1
;  alors que l'orbe du HUD est agrandie par $WORLD_RENDER_SCALE (cf. le pave ORB
;  d'Utils.au3) :
;   - $CFG_ORB_SPEED_SCALE dilate le temps de l'effet (vitesses, fondus et delais
;     multiplies, vies divisees d'autant), qui paraissait deux fois trop nerveux ;
;   - $CFG_ORB_ALPHA_SCALE multiplie l'alphaMax des trois couches, soit l'opacite
;     finale des particules.
;
;  CONFINEMENT AU DISQUE (issue #1004). Le source ne tenait dans l'orbe que par ses
;  tests de NAISSANCE : rien n'y empechait une particule d'en sortir en montant, et
;  le rayon du cercle dessine n'y entrait pas. Ce debordement etait invisible tant
;  qu'un patch de hudOver etait re-blitte par-dessus l'orbe apres le composite : le
;  pourtour opaque du verre le recouvrait. Ce patch ayant disparu (il posait le verre
;  deux fois et passait devant les overlays plein ecran), les bulles et la fumee
;  sortaient a l'ecran. Le disque est donc devenu une contrainte de VIE, dans le
;  meme esprit que le plafond des bulles : chaque particule connait a l'emission le
;  nombre de frames qui la separent du bord, et sa vie y est plafonnee. Le rayon du
;  cercle dessine est retire du rayon utile, sinon c'est le bord de la forme qui
;  depasse. La geometrie est dans OrbGeom.au3, seul morceau du confinement qui puisse
;  s'eprouver hors du jeu (Fx_OrbFramesToRise / Fx_OrbTopY).
; =====================================================================================

Func Fx_Orb($fCx, $fCy, $fFill = $CFG_ORB_DEMO_FILL, $iColor = -1)
	Local $iSlotWhite = Engine_ResolveSlot($iColor, $PAL_VAR_SNOW)        ; bulles, fumee
	Local $iSlotSurf = Engine_ResolveSlot($iColor, $PAL_VAR_ORB_SURFACE)  ; gouttes
	$g_bSimDirty = True                            ; visible des la frame suivante

	; man.hud._maskFeu.height : la hauteur du liquide. A plein le masque couvre le
	; DIAMETRE de l'orbe, sinon la surface n'atteindrait jamais son sommet.
	Local $fMaskH = $CFG_ORB_MASK_HEIGHT * $fFill

	; Les trois couches tirent les memes grandeurs : les variables de travail sont
	; declarees une fois ici, comme dans les emetteurs a plusieurs lots deja portes.
	Local $fR, $fDy, $fLife, $fFillAlpha, $fDa, $fGy, $fSx, $iN, $iTries, $iP, $fToBorder

	; --- 1. Bulles --------------------------------------------------------------------
	; Le plafond de l'onUpdate du source : la bulle est detruite des qu'elle l'atteint.
	Local $fCeilY = $fCy + $CFG_ORB_BUBBLE_CEIL_Y - $fMaskH
	; Rayon utile du confinement : le rayon de l'orbe moins la bulle la plus grosse,
	; contour compris. Constant et non tire au sort, pour ne pas deplacer le tirage de
	; $fR -- l'ordre des tirages du source est le meme depuis le portage.
	Local $fBubbleRc = $CFG_ORB_RADIUS - ($CFG_ORB_BUBBLE_R_MAX + $CFG_ORB_BUBBLE_PEN_WIDTH / 2)
	; d = rnd(15,22) du source montait AU-DELA du rayon de l'orbe : la bulle naissait
	; deja dehors. La borne haute est ramenee au rayon utile plutot qu'ecretee apres
	; tirage, sinon toutes les bulles au-dela s'empileraient sur un meme cercle.
	Local $fBubbleMaxD = $CFG_ORB_BUBBLE_DIST_MAX
	If $fBubbleMaxD > $fBubbleRc Then $fBubbleMaxD = $fBubbleRc
	Local $iBubbles = Random($CFG_ORB_BUBBLE_MIN, $CFG_ORB_BUBBLE_MAX, 1)
	Local $fA, $fD, $fDx, $fBx, $fBy, $fPenAlpha, $fToCeil, $fLimitY
	For $i = 0 To $iBubbles - 1
		$fA = Random($CFG_ORB_BUBBLE_ANGLE_MIN, $CFG_ORB_BUBBLE_ANGLE_MAX)
		$fD = Random($CFG_ORB_BUBBLE_DIST_MIN, $fBubbleMaxD)
		$fDx = Cos($fA) * $fD
		$fBx = $fCx + $fDx
		$fBy = $fCy + Sin($fA) * $fD               ; sin > 0 sur tout l'arc : moitie BASSE
		$fPenAlpha = Random($CFG_ORB_BUBBLE_PEN_ALPHA_MIN, $CFG_ORB_BUBBLE_PEN_ALPHA_MAX) * $CFG_ORB_ALPHA_SCALE
		$fR = Random($CFG_ORB_BUBBLE_R_MIN, $CFG_ORB_BUBBLE_R_MAX)
		If $fFill <= $CFG_ORB_BUBBLE_FAST_FILL Then
			$fDy = -Random($CFG_ORB_BUBBLE_FAST_MIN, $CFG_ORB_BUBBLE_FAST_MAX)
		Else
			$fDy = -Random($CFG_ORB_BUBBLE_SLOW_MIN, $CFG_ORB_BUBBLE_SLOW_MAX)
		EndIf
		$fDy *= $CFG_ORB_SPEED_SCALE                   ; dilatation, cf. le pave ORB
		$fLife = Random($CFG_ORB_BUBBLE_LIFE_MIN, $CFG_ORB_BUBBLE_LIFE_MAX, 1) / $CFG_ORB_SPEED_SCALE

		; LE p.destroy() DU PLAFOND, PORTE PAR LA VIE. Le mouvement est exactement
		; lineaire (reset() met gy a 0 et frictY a 1, rien ne les change ensuite) : le
		; nombre de frames jusqu'au plafond se calcule donc ici, une fois. La bulle
		; s'arrete au meme endroit que dans le SWF, en fondu au lieu de disparaitre net.
		; Les deux tirages de t et de os ne sont PAS consommes : l'oscillation
		; horizontale, sous le pixel et nulle au-dela de 70 % de remplissage, n'est pas
		; portee (cf. le pave ORB).
		;
		; Le plafond n'est plus la seule limite : le bord du disque descend a mesure
		; qu'on s'ecarte du centre, et une bulle nee pres du bord sortait par le cote
		; bien avant d'atteindre la surface. La limite retenue est la plus BASSE des
		; deux, c'est-a-dire la premiere rencontree en montant.
		$fLimitY = Fx_OrbTopY($fDx, $fCy, $fBubbleRc)
		If $fCeilY > $fLimitY Then $fLimitY = $fCeilY
		$fToCeil = Fx_OrbFramesToRise($fBy - $fLimitY, $fDy, 0)
		If $fToCeil >= 0 And $fToCeil < $fLife Then $fLife = $fToCeil

		$iP = Particle_Spawn($fBx, $fBy, _
				0, $fDy, _                             ; dx : reset() met 0
				0, 0, _                                ; boxW / boxH ignores : c'est un anneau
				$fLife, $iSlotWhite, _
				0, $CFG_ORB_BUBBLE_DA * $CFG_ORB_SPEED_SCALE, $fPenAlpha, _  ; alpha = 0, da = 0.1
				1, 1, 0, 0, _
				$i * $CFG_ORB_BUBBLE_DELAY_STEP / $CFG_ORB_SPEED_SCALE, 0, 0)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer
		Particle_SetCircle($iP, $fR, $PCIRCLE_STROKE, $CFG_ORB_BUBBLE_PEN_WIDTH)
	Next

	; --- 2. Gouttes de surface --------------------------------------------------------
	If $fFill <= $CFG_ORB_SURF_DENSE_FILL Then
		$iN = Random($CFG_ORB_SURF_DENSE_MIN, $CFG_ORB_SURF_DENSE_MAX, 1)
	Else
		$iN = Random($CFG_ORB_SURF_N_MIN, $CFG_ORB_SURF_N_MAX, 1)
	EndIf
	If $fFill > $CFG_ORB_SURF_FILL_HI Or $fFill < $CFG_ORB_SURF_FILL_LO Then $iN = 0
	$iTries = $CFG_ORB_TRIES
	; y est le MEME pour toutes les gouttes : elles sont posees sur la ligne du liquide, et
	; c'est le tirage en x seul que le test de distance filtre.
	Local $fSurfY = $fCy + $CFG_ORB_SURFACE_Y - $fMaskH + $CFG_ORB_SURF_OFFSET_Y
	; Rayon utile : le test du source ne portait que sur le CENTRE de la goutte, dont le
	; disque debordait donc du bord. La goutte la plus grosse du lot en cours suffit a le
	; borner -- son tirage vient plus bas, mais sa borne est connue des ici.
	Local $fSurfRc = $CFG_ORB_RADIUS - $CFG_ORB_SURF_R_MAX
	If $fFill <= $CFG_ORB_SURF_DENSE_FILL Then $fSurfRc = $CFG_ORB_RADIUS - $CFG_ORB_SURF_R_DENSE_MAX
	While $iN > 0 And $iTries > 0
		; tries-- > 0 : le budget est consomme a CHAQUE tour, succes compris.
		$iTries -= 1
		$fSx = $fCx + Utils_Rnd(0, $CFG_ORB_SURF_JITTER_X, True)
		If Utils_Distance($fSx, $fSurfY, $fCx, $fCy) >= $fSurfRc Then ContinueLoop

		If $fFill <= $CFG_ORB_SURF_DENSE_FILL Then
			$fR = Random($CFG_ORB_SURF_R_DENSE_MIN, $CFG_ORB_SURF_R_DENSE_MAX)
		Else
			$fR = Random($CFG_ORB_SURF_R_MIN, $CFG_ORB_SURF_R_MAX)
		EndIf
		$fFillAlpha = Random($CFG_ORB_SURF_ALPHA_MIN, $CFG_ORB_SURF_ALPHA_MAX) * $CFG_ORB_ALPHA_SCALE
		$fDa = Random($CFG_ORB_SURF_DA_MIN, $CFG_ORB_SURF_DA_MAX) * $CFG_ORB_SPEED_SCALE
		$fGy = -Random(0, $CFG_ORB_SURF_GY_MAX) * $CFG_ORB_SPEED_SCALE ; monte imperceptiblement
		$fLife = Random($CFG_ORB_SURF_LIFE_MIN, $CFG_ORB_SURF_LIFE_MAX, 1) / $CFG_ORB_SPEED_SCALE
		$fToBorder = Fx_OrbFramesToRise($fSurfY - Fx_OrbTopY($fSx - $fCx, $fCy, $fSurfRc), 0, $fGy)
		If $fToBorder >= 0 And $fToBorder < $fLife Then $fLife = $fToBorder

		$iP = Particle_Spawn($fSx, $fSurfY, _
				0, 0, 0, 0, _
				$fLife, $iSlotSurf, _
				0, $fDa, $fFillAlpha, _
				1, 1, 0, 0, 0, 0, $fGy)
		If $iP < 0 Then ExitLoop
		Particle_SetCircle($iP, $fR, $PCIRCLE_FILL)
		$iN -= 1
	WEnd

	; --- 3. Fumee ---------------------------------------------------------------------
	If $fFill >= $CFG_ORB_SMOKE_FILL_MAX Then Return    ; if( r < 0.7 )

	If $fFill <= $CFG_ORB_SMOKE_DENSE_FILL Then
		$iN = Random($CFG_ORB_SMOKE_DENSE_MIN, $CFG_ORB_SMOKE_DENSE_MAX, 1)
	Else
		$iN = Random(0, $CFG_ORB_SMOKE_N_MAX, 1)       ; Std.random(2) : 0 ou 1
	EndIf
	If $fFill > $CFG_ORB_SMOKE_FILL_HI Or $fFill < $CFG_ORB_SMOKE_FILL_LO Then $iN = 0
	$iTries = $CFG_ORB_TRIES
	Local $fSmokeY = $fCy + $CFG_ORB_SURFACE_Y - $fMaskH + $CFG_ORB_SMOKE_OFFSET_Y
	; Meme rayon utile que pour les gouttes, sur la plus grosse bouffee. C'est la couche
	; qui debordait le plus : elle monte vraiment (gy = -0.03 a -0.04) et ses disques
	; vont jusqu'a 3 px de rayon.
	Local $fSmokeRc = $CFG_ORB_RADIUS - $CFG_ORB_SMOKE_R_MAX
	; (r<=0.5 ? 0.2 : 0) : un fond d'opacite qui n'existe qu'a moitie vide.
	Local $fBoost = 0
	If $fFill <= $CFG_ORB_SMOKE_BOOST_FILL Then $fBoost = $CFG_ORB_SMOKE_BOOST
	While $iN > 0 And $iTries > 0
		$iTries -= 1
		$fSx = $fCx + Utils_Rnd(0, $CFG_ORB_SMOKE_JITTER_X, True)
		If Utils_Distance($fSx, $fSmokeY, $fCx, $fCy) >= $fSmokeRc Then ContinueLoop

		$fFillAlpha = ($fBoost + Random($CFG_ORB_SMOKE_ALPHA_MIN, $CFG_ORB_SMOKE_ALPHA_MAX)) * $CFG_ORB_ALPHA_SCALE
		$fR = Random($CFG_ORB_SMOKE_R_MIN, $CFG_ORB_SMOKE_R_MAX)
		$fDa = Random($CFG_ORB_SMOKE_DA_MIN, $CFG_ORB_SMOKE_DA_MAX) * $CFG_ORB_SPEED_SCALE
		$fGy = -Random($CFG_ORB_SMOKE_GY_MIN, $CFG_ORB_SMOKE_GY_MAX) * $CFG_ORB_SPEED_SCALE
		$fLife = Random($CFG_ORB_SMOKE_LIFE_MIN, $CFG_ORB_SMOKE_LIFE_MAX, 1) / $CFG_ORB_SPEED_SCALE
		$fToBorder = Fx_OrbFramesToRise($fSmokeY - Fx_OrbTopY($fSx - $fCx, $fCy, $fSmokeRc), 0, $fGy)
		If $fToBorder >= 0 And $fToBorder < $fLife Then $fLife = $fToBorder

		$iP = Particle_Spawn($fSx, $fSmokeY, _
				0, 0, 0, 0, _
				$fLife, $iSlotWhite, _
				0, $fDa, $fFillAlpha, _
				1, 1, 0, 0, 0, 0, $fGy)
		If $iP < 0 Then ExitLoop
		Particle_SetCircle($iP, $fR, $PCIRCLE_FILL)
		$iN -= 1
	WEnd
EndFunc   ;==>Fx_Orb

; =====================================================================================
;  EMETTEUR : Fx.sand(mc, x, y, col)
;
;  Transcription litterale du source TeacherStory - le Haxe complet, le detail de ce que
;  fait le rebond et le choix du sol sont dans le pave SAND d'Utils.au3.
;
;  LE PREMIER EFFET PORTE A COLLISION SOL. Quinze grains de 1x1 tres pales tombent d'une
;  gravite de 0,03 a 0,05, rebondissent sur un premier plan, puis GRENAILLENT sur place :
;  la recette de rebond leur retire un pas lateral au hasard a chaque frame, et comme elle
;  annule la gravite et remet dy vers le bas, le test de sol repasse indefiniment.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `mc` disparait : le blend et les calques sont globaux dans ce moteur.
;   - `col` devient un index de palette, sur la variante $PAL_VAR_SURPRISE (boite = halo =
;     col, l'effet ne posant aucun filtre).
;   - le SOL s'ouvre en parametre : le source le lit dans hud._bottom, un objet du .fla.
;     Son defaut est un ecart plausible sous l'ordonnee de l'appelant, pas un releve.
;     Le SECOND sol, celui que le rebond installe, est exact : c'est cette ordonnee meme.
; =====================================================================================
Func Fx_Sand($fX, $fY, $iColor = -1, $fGroundY = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_SAND)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; -1 : le defaut "pas de sol impose", qui prend l'ecart de configuration.
	If $fGroundY < 0 Then $fGroundY = $fY + $CFG_SAND_GROUND_DROP

	For $i = 0 To $CFG_SAND_COUNT - 1
		Local $fJx = Utils_Rnd(0, $CFG_SAND_JITTER, True)   ; rnd(0,1,true) sur x
		Local $fJy = Utils_Rnd(0, $CFG_SAND_JITTER, True)   ; et sur y
		Local $fBoxAlpha = Random($CFG_SAND_ALPHA_MIN, $CFG_SAND_ALPHA_MAX)
		Local $fGy = Random($CFG_SAND_GY_MIN, $CFG_SAND_GY_MAX)
		Local $fDelay = $i * $CFG_SAND_DELAY_STEP + Random(0, $CFG_SAND_DELAY_RND)

		Local $iP = Particle_Spawn( _
				$fX + $fJx, _
				$fY + $fJy + $CFG_SAND_OFFSET_Y, _     ; y + jitter - 19
				0, 0, _                                ; reset() met dx et dy a 0
				$CFG_SAND_SIZE, $CFG_SAND_SIZE, _
				$CFG_SAND_LIFE, $iSlot, _
				1, 0, $fBoxAlpha, _                    ; alpha = 1 (ni p.alpha ni p.da poses)
				1, 1, 0, 0, $fDelay, 0, $fGy)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		; p.groundY = hud._bottom... ; p.bounce = 0.1 ; p.onBounce = <recette sand>, qui
		; reaffecte groundY a l'ordonnee de l'appelant.
		Particle_SetGround($iP, $fGroundY, $CFG_SAND_BOUNCE, $PBOUNCE_SAND, $fY)
	Next
EndFunc   ;==>Fx_Sand

; =====================================================================================
;  EMETTEUR : Fx.bubbles(iso, ?xoff=0, ?alpha=1.0)
;
;  Transcription litterale du source TeacherStory - le Haxe complet et les quatre points
;  de fidelite sont dans le pave BUBBLES d'Utils.au3.
;
;  LE PREMIER EFFET PORTE TRACE EN CONTOUR DE CERCLE : cinq anneaux de 1 a 2 px de rayon,
;  au stylo de 1 px, dont les naissances sont dispersees sur 24 frames sans ordre.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit sprite.y + iso.headY, et ses deux sites d'appel
;     n'ont pas le meme headY (Student 12, Teacher 6). L'appelant fournit donc la TETE
;     deja resolue, et seul le rnd(0,5) reste ici.
;   - `xoff` et `alpha` restent des parametres, aux valeurs du source. `alpha` multiplie
;     l'alpha du STYLO, pas celui de la particule.
;   - il n'y a pas de `col` : le lineStyle est blanc cable ($PAL_VAR_SNOW).
; =====================================================================================
Func Fx_Bubbles($fX, $fY, $fXOffset = 0, $fAlpha = 1, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SNOW)   ; contour blanc FIXE
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $CFG_BUBBLES_COUNT - 1
		Local $fJx = Utils_Rnd(0, $CFG_BUBBLES_JITTER_X, True)  ; rnd(0,8,true)
		Local $fSy = Random(0, $CFG_BUBBLES_SPREAD_Y)           ; tete + rnd(0,5)
		Local $fPenAlpha = Random($CFG_BUBBLES_PEN_ALPHA_MIN, $CFG_BUBBLES_PEN_ALPHA_MAX) * $fAlpha
		Local $fR = Random($CFG_BUBBLES_R_MIN, $CFG_BUBBLES_R_MAX)
		Local $fDelay = Random(0, $CFG_BUBBLES_DELAY_MAX)       ; tirage PLEIN, pas un i*n
		Local $fDy = -Random($CFG_BUBBLES_SPEED_Y_MIN, $CFG_BUBBLES_SPEED_Y_MAX)
		Local $fLife = Random($CFG_BUBBLES_LIFE_MIN, $CFG_BUBBLES_LIFE_MAX, 1)

		Local $iP = Particle_Spawn( _
				$fX + $fJx + $fXOffset, _
				$fY + $fSy, _
				0, $fDy, _                             ; dx : reset() met 0
				0, 0, _                                ; boxW / boxH ignores : c'est un anneau
				$fLife, $iSlot, _
				0, $CFG_BUBBLES_DA, $fPenAlpha, _      ; alpha = 0, da = 0.1
				1, 1, 0, 0, $fDelay, 0, 0)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		Particle_SetCircle($iP, $fR, $PCIRCLE_STROKE, $CFG_BUBBLES_PEN_WIDTH)
	Next
EndFunc   ;==>Fx_Bubbles

; =====================================================================================
;  EMETTEUR : Fx.row(y, col)
;
;  Transcription litterale du source TeacherStory - le Haxe complet, la construction
;  symetrique et la question du cout sont dans le pave ROW d'Utils.au3.
;
;  UN BALAYAGE DEPUIS LE MILIEU DE LA RANGEE VERS SES DEUX BOUTS, en meme temps : les deux
;  colonnes center+dx et center-dx partagent le tour de boucle et le delai dx*3. Neuf
;  particules par case - un disque plein qui grossit au sol, huit eclats 1x1 juste
;  au-dessus.
;
;  LE PREMIER TOUR EMET LA CASE DU MILIEU DEUX FOIS. C'est litteralement ce que fait le
;  source (for(x in [center+0, center-0])) : dix-huit particules au lieu de neuf sur cette
;  seule case, donc un flash plus dense au depart du balayage. Conserve tel quel.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `y` (un numero de rangee de la grille) devient le POINT ECRAN de la case du milieu,
;     comme pour streetSnow : l'emetteur ne travaille qu'en ecarts de cases, il n'a donc
;     besoin ni de l'origine de la grille ni de Const.RWID.
;   - la demi-largeur de la salle s'ouvre en parametre : Const.RWID vaut -1 dans Const.hx,
;     il est pose a l'execution (PORTAGE-FX §10.4).
;   - `col` devient un index de palette, sur $PAL_VAR_SURPRISE pour les deux groupes.
; =====================================================================================
Func Fx_Row($fX, $fY, $iColor = -1, $iCells = $CFG_ROW_CELLS)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_ROW)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $iDx = 0 To $iCells - 1
		Local $fDelay = $iDx * $CFG_ROW_DELAY_STEP
		; for(x in [center+dx, center-dx]) : les deux sens, dans cet ordre.
		For $iSide = 0 To 1
			Local $fSign = 1
			If $iSide = 1 Then $fSign = -1
			Local $fPx = $fX + $fSign * $iDx * $CFG_ROW_STEP_X
			Local $fPy = $fY + $fSign * $iDx * $CFG_ROW_STEP_Y

			; --- le disque au sol, qui grossit de ds = 0.3 sur 2 a 3 frames -----------
			Local $fLife = Random($CFG_ROW_DISC_LIFE_MIN, $CFG_ROW_DISC_LIFE_MAX)
			Local $iP = Particle_Spawn($fPx, $fPy + $CFG_ROW_DISC_OFFSET_Y, _
					0, 0, _                            ; reset() met dx et dy a 0
					0, 0, _                            ; boxW / boxH ignores : c'est un cercle
					$fLife, $iSlot, _
					1, 0, $CFG_ROW_DISC_ALPHA, _       ; alpha = 1 : ni p.alpha ni p.da poses
					1, 1, 0, 0, $fDelay, 0, 0)
			If $iP < 0 Then ExitLoop
			Particle_SetCircle($iP, $CFG_ROW_DISC_RADIUS, $PCIRCLE_FILL)
			; ds = 0.3 : ISOTROPE, donc le meme increment sur les deux axes.
			Particle_SetScale($iP, $CFG_ROW_DISC_DS, $CFG_ROW_DISC_DS)

			; --- les huit eclats -------------------------------------------------------
			For $k = 0 To $CFG_ROW_SPARK_COUNT - 1
				; moveAng(rnd(0,6.28), rnd(4,5)) : l'angle puis la vitesse, dans cet ordre.
				Local $fA = Random(0, $UTIL_TWO_PI)    ; rnd(0, 6.28)
				Local $fSpeed = Random($CFG_ROW_SPARK_SPEED_MIN, $CFG_ROW_SPARK_SPEED_MAX)
				Local $fSparkLife = Random($CFG_ROW_SPARK_LIFE_MIN, $CFG_ROW_SPARK_LIFE_MAX, 1)

				; Seuls les ECLATS ont un halo : le disque au sol porte un BlurFilter(4,4).
				Local $iSpark = Particle_Spawn($fPx, $fPy + $CFG_ROW_SPARK_OFFSET_Y, _
						Cos($fA) * $fSpeed, Sin($fA) * $fSpeed, _
						$CFG_ROW_SPARK_SIZE, $CFG_ROW_SPARK_SIZE, _
						$fSparkLife, $iSlot, _
						1, 0, 1, _                     ; alpha = 1, drawBox sans alpha
						$CFG_ROW_SPARK_FRICT, $CFG_ROW_SPARK_FRICT, _
						0, 0, $fDelay, 0, 0)
				Particle_SetGlow($iSpark)              ; GlowFilter(col,1, 8,8, 5)
			Next
		Next
	Next
EndFunc   ;==>Fx_Row

; =====================================================================================
;  EMETTEUR : Fx.flashBang(alpha, duration)
;
;  Le voile plein ecran de la brique "tween". La transcription du source et ses deux
;  garde-fous sont dans le pave FLASHBANG d'Utils.au3 ; la mecanique est dans Tween.au3,
;  parce que le voile est un OBJET D'AFFICHAGE et non une particule.
;
;  Cet emetteur n'a donc rien a faire de plus qu'appeler la brique - il existe pour que
;  tous les effets de Fx.hx soient joignables par un Fx_*, et parce que c'est lui que
;  l'onStart de multiHits declenche.
; =====================================================================================
Func Fx_FlashBang($fAlpha = $CFG_FLASHBANG_DEMO_ALPHA, $fDurationMs = $CFG_FLASHBANG_DEMO_MS)
	$g_bSimDirty = True                            ; visible des la frame suivante
	Tween_FlashBang($fAlpha, $fDurationMs)
EndFunc   ;==>Fx_FlashBang

; =====================================================================================
;  EMETTEUR : Fx.bigText(str, col, duration)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1602](Fx.hx#L1602)) : le Haxe
;  complet est recopie dans le pave BIGTEXT d'Utils.au3, avec ses trois couches, ses deux
;  tweens paralleles et le seul ecart assume (le DropShadowFilter interieur).
;
;  LE SEUL EFFET PORTE QUI N'EMET AUCUNE PARTICULE. C'est une banniere d'interface : elle
;  entre par la gauche en 200 ms, derive de 20 px pendant 1500 ms, attend une seconde,
;  blanchit d'un coup et disparait en 400 ms. Rien de tout cela ne passe par le pool.
;
;  IL CONSOMME LA BRIQUE "text" TELLE QUELLE : la chaine est rasterisee par Text_GetSlot,
;  avec son halo cuit, exactement comme les six effets de champ de texte. Ce qui s'ajoute
;  ici est l'AGRANDISSEMENT x5, cuit une fois par chaine dans Tween.au3.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - la position n'existe pas : la banniere est ancree sur l'ecran (WID*0.5, HEI*0.3), le
;     curseur ne la pilote pas. C'est la troisieme entree de la demo dans ce cas, apres
;     leaves et backSnow.
;   - `str` et `col` n'ont aucun site d'appel dans les sources : le libelle par defaut est
;     reconstitue et la couleur suit la touche num +, par la convention des emetteurs.
; =====================================================================================
Func Fx_BigText($sText = $CFG_BIGTEXT_DEMO_TEXT, $iColor = -1, $fDurationMs = $CFG_BIGTEXT_HOLD_MS)
	Local $iSlotCore = Engine_ResolveSlot($iColor, $PAL_VAR_BIGTEXT, $FX_COL_BIGTEXT)
	Local $iSlotShadow = Engine_ResolveSlot($iColor, $PAL_VAR_BIGTEXT_SHADOW, $FX_COL_BIGTEXT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; createField(str, true) : la PETITE police, corps 8 - le `true` se lie a adjustSize
	; (cf. le pave POLICES d'Utils.au3). C'est l'echelle 5 qui en fait un titre.
	Local $iText = Text_GetSlot($TXT_FONT_SMALL, $sText, _
			$CFG_BIGTEXT_GLOW_BLUR, $CFG_BIGTEXT_GLOW_GAIN)
	If $iText <= 0 Then Return                     ; cache plein ou police absente

	Tween_BigText($iText, $g_aPaletteCore[$iSlotCore], $g_aPaletteCore[$iSlotShadow], _
			$g_aPaletteGlow[$iSlotCore], $fDurationMs)
EndFunc   ;==>Fx_BigText

; =====================================================================================
;  EMETTEUR : Fx.multiHits(iso, n, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1979](Fx.hx#L1979)) : le Haxe
;  complet est recopie dans le pave MULTIHITS d'Utils.au3.
;
;  LE PREMIER SPRITE D'ATLAS MIS A L'ECHELLE ET TOURNE, donc le premier a lever le conflit
;  central de la brique "sprites" (BRIQUES-BLOQUANTES §9). La reponse est dans Sprite.au3 :
;  des variantes pre-cuites, choisies par frame, jamais un blit transforme.
;
;  TROIS POINTS A NE PAS PERDRE EN RELISANT CE CODE :
;
;   - LIFE = 0. Chaque impact nait deja mourant : il ne vit que son fondu, 10 frames a
;     $CFG_FADE_OUT_SPEED, pendant lesquelles ds = -0.04 lui retire 0.4 d'echelle.
;   - L'ONSTART EST INSCRIT AU DELAYER, pas porte par la particule. Son declenchement
;     (delay = i*3 + rnd(0,2)) est connu ici, a l'emission : le faire porter par le pool
;     aurait coute un discriminant a toutes les particules de tous les effets pour un
;     evenement qui se produit n fois. C'est le cinquieme hook de Fx.hx porte sans un seul
;     Call(), apres divineDoor, orb, notes et sand.
;   - LES DEUX TIRAGES DU FLASH SONT DONC CONSOMMES ICI et non trois frames plus tard.
;     Statistiquement identique ; c'est le seul endroit du portage ou la sequence
;     aleatoire ne peut pas suivre celle du Haxe, puisque le source les tire depuis une
;     cloture appelee bien apres la boucle.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit i.getHead(), l'appelant fournit donc la TETE
;     (PORTAGE-FX §10.3).
;   - `n` n'a aucun site d'appel : la valeur de demo est dans $CFG_MULTIHITS_COUNT.
;   - `color` reste un parametre et suit la touche num +, comme celui de wordEvent. Seul
;     son HALO est lu : une frame d'atlas porte deja ses pixels.
; =====================================================================================
Func Fx_MultiHits($fX, $fY, $iCount = $CFG_MULTIHITS_COUNT, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_MULTIHITS)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; getSprite("hit",1) : la meme frame pour tous les impacts, et c'est elle dont
	; Sprite_Startup a cuit les variantes. L'alpha du GlowFilter (0.7) est pose sur le halo
	; cuit, comme le "strength" d'un texte l'est sur son slot de cache.
	Local $iFrame = Sprite_GetFrame($SPR_GROUP_HIT, 1)
	Sprite_SetGlowGain($iFrame, $CFG_MULTIHITS_GLOW_GAIN)

	For $i = 0 To $iCount - 1
		; Les tirages dans l'ordre du Haxe, un par un.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_MULTIHITS_SPREAD_X, True)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_MULTIHITS_SPREAD_Y, True)
		Local $fRot = Random(0, 360)               ; p.rotation = rnd(0,360), en DEGRES
		Local $fDr = Random(0, $CFG_MULTIHITS_DR_MAX)   ; dr, en degres par frame
		Local $fScale = Random($CFG_MULTIHITS_SCALE_MIN, $CFG_MULTIHITS_SCALE_MAX)
		Local $fDelay = $i * $CFG_MULTIHITS_DELAY_STEP + Random(0, $CFG_MULTIHITS_DELAY_RND)
		; Les deux tirages de l'onStart (cf. le pave ci-dessus).
		Local $fFlashAlpha = Random($CFG_MULTIHITS_FLASH_MIN, $CFG_MULTIHITS_FLASH_MAX)
		Local $fFlashMs = Random($CFG_MULTIHITS_FLASH_MS_MIN, $CFG_MULTIHITS_FLASH_MS_MAX)

		Local $iP = Particle_Spawn( _
				$fPx, _
				$fPy, _
				0, _                                   ; dx : reset() met 0
				0, _                                   ; dy : idem - l'impact ne bouge pas
				0, _                                   ; boxW ignore : c'est un sprite
				0, _                                   ; boxH ignore
				0, _                                   ; p.life = 0 : que le fondu
				$iSlot, _
				1, _                                   ; alpha : reset() met 1
				0, _                                   ; da : aucun
				1, _                                   ; alphaMax : pas de drawBox
				1, _                                   ; frictX : reset() met 1
				1, _                                   ; frictY
				$fRot * $UTIL_DEG_TO_RAD, _            ; p.rotation, convertie A L'APPEL
				$fDr * $UTIL_DEG_TO_RAD, _             ; dr, degres par frame -> radians
				$fDelay, _
				0, _                                   ; gx = 0
				0)                                     ; gy = 0 (cf. PORTAGE-FX §4)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		Particle_SetSprite($iP, $iFrame)
		; ds = -0.04, ISOTROPE, sur une echelle de depart tiree - les deux derniers
		; parametres. C'est le premier effet porte qui utilise les deux a la fois.
		Particle_SetScale($iP, $CFG_MULTIHITS_DS, $CFG_MULTIHITS_DS, $PSCALE_LINEAR, _
				$fScale, $fScale)

		; p.onStart = flashBang(...) : inscrit au delayer, en FRAMES, sur le meme delai.
		Delayer_AddFrames($DLY_FLASHBANG, -1, $fDelay, $fFlashAlpha, $fFlashMs)
	Next
EndFunc   ;==>Fx_MultiHits

; =====================================================================================
;  EMETTEUR : Fx.teint(iso, col, ratio, duration)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:886](Fx.hx#L886)) : le Haxe
;  complet est recopie dans le pave TEINT / BLINKMC d'Utils.au3, avec la matrice de
;  colorisation et le piege de sa transposition.
;
;  N'EMET AUCUNE PARTICULE, et n'a rien a teinter dans cette demo : le source colorise le
;  sprite d'un personnage. L'objet d'affichage est donc RECONSTITUE (une frame de l'atlas
;  agrandie, posee au curseur, qui vit le temps du tween) - c'est la reconstitution la plus
;  visible du portage, et elle est documentee la ou elle est faite, dans Tween.au3.
;
;  LE TWEEN N'ANIME AUCUNE PROPRIETE : il fait avancer le {t:0.} anonyme du source, et tout
;  se passe dans onUpdateT. Comme celui-ci recoit la progression BRUTE, le TEaseOut du
;  source ne se voit nulle part - il est quand meme pose ici, par fidelite.
;
;  Difference de SIGNATURE : `ratio` n'a pas de valeur par defaut cote Haxe et l'effet n'a
;  aucun site d'appel ; celle de la demo est dans $CFG_TEINT_DEMO_RATIO.
; =====================================================================================
Func Fx_Teint($fX, $fY, $fRatio = $CFG_TEINT_DEMO_RATIO, $iColor = -1, $fDurationMs = $CFG_TEINT_MS)
	; col NU : la colorisation prend la couleur elle-meme, pas un couple de palette.
	Local $iRgb = Engine_ResolveRgb($iColor, $FX_COL_TEINT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $iObj = Tween_ShowStandIn($fX, $fY, $iRgb)
	If $iObj < 0 Then Return                       ; atlas absent : rien a coloriser

	; var a = man.tw.create(o, "t", 1, TEaseOut, duration)
	Local $iTween = Tween_Create($iObj, $TW_FIELD_T, 1, $TW_EASE_OUT, $fDurationMs)
	If $iTween < 0 Then
		Overlay_Free($iObj)                        ; table pleine : pas d'objet orphelin
		Return
	EndIf
	; a.onUpdateT : f = ratio * sin(t*3.14), puis colorize(col, f, 1-f).
	Tween_SetUpdate($iTween, $TW_UPD_TEINT, $fRatio)
	; Le "else iso.sprite.filters = []" du source : ici l'objet temoin disparait avec lui.
	Tween_SetEnd($iTween, $TW_END_KILL)
EndFunc   ;==>Fx_Teint

; =====================================================================================
;  EMETTEUR : Fx.blinkMC(mc, col, count, duration)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:874](Fx.hx#L874)) : le Haxe
;  complet est recopie dans le pave TEINT / BLINKMC d'Utils.au3.
;
;  MEME STRUCTURE QUE Fx_Teint AU FILTRE PRES - un GlowFilter dont l'alpha suit
;  |sin(count*3.14*t)| au lieu d'une matrice de colorisation - et meme objet d'affichage
;  reconstitue. C'est le jumeau de blink (#31), qui ne differe que par son halo plus large
;  (8,8,2 contre 2,2,5) et par l'alpha 1 au lieu de 0.9.
;
;  LE HALO EST CUIT UNE FOIS, comme celui d'un champ de texte : le filtre est pose sur un
;  objet qui ne bouge ni ne tourne, seule son AMPLITUDE change par frame. C'est le meme
;  raisonnement qu'en §8 de BRIQUES-BLOQUANTES, applique ici a un bitmap d'atlas.
;
;  Difference de SIGNATURE : `mc` devient (x, y), le point ou poser l'objet temoin.
; =====================================================================================
Func Fx_BlinkMC($fX, $fY, $iCount = $CFG_BLINKMC_COUNT, $iColor = -1, $fDurationMs = $CFG_BLINKMC_MS)
	Local $iRgb = Engine_ResolveRgb($iColor, $FX_COL_BLINKMC)   ; GlowFilter(col, ...)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $iObj = Tween_ShowStandIn($fX, $fY, $iRgb)
	If $iObj < 0 Then Return                       ; atlas absent : rien a faire clignoter

	; var a = man.tw.create(o, "t", 1, TLinear, duration)
	Local $iTween = Tween_Create($iObj, $TW_FIELD_T, 1, $TW_LINEAR, $fDurationMs)
	If $iTween < 0 Then
		Overlay_Free($iObj)
		Return
	EndIf
	Tween_SetUpdate($iTween, $TW_UPD_BLINK, $iCount)
	Tween_SetEnd($iTween, $TW_END_KILL)            ; le "else mc.filters = []" du source
EndFunc   ;==>Fx_BlinkMC

; =====================================================================================
;  EMETTEUR : Fx.blink(iso, col, count, duration)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:862](Fx.hx#L862)) : le Haxe
;  complet et le tableau des trois nombres qui le separent de blinkMC sont dans le pave
;  BLINK d'Utils.au3.
;
;  LE JUMEAU DE Fx_BlinkMC, ET IL N'A DEMANDE AUCUNE LIGNE DE MOTEUR SAUF UN SECOND HALO
;  CUIT. Meme tween lineaire, meme courbe |sin(count*3.14*t)|, meme objet temoin
;  reconstitue ; seul le GlowFilter change (2,2,5 contre 8,8,2, et une amplitude de 0.9 au
;  lieu de 1). Un flou cuit ne se reregle pas au blit : le temoin porte donc les deux
;  bitmaps, cuits ensemble par Tween_BuildStandIn, et cet emetteur ne fait que designer le
;  sien.
;
;  Difference de SIGNATURE : `iso` devient (x, y), le point ou poser l'objet temoin. Le
;  source filtre iso.sprite - le personnage entier - la ou blinkMC filtre un DisplayObject
;  quelconque ; la demo n'a ni l'un ni l'autre et les deux tombent sur le meme temoin.
; =====================================================================================
Func Fx_Blink($fX, $fY, $iCount = $CFG_BLINK_COUNT, $iColor = -1, $fDurationMs = $CFG_BLINK_MS)
	Local $iRgb = Engine_ResolveRgb($iColor, $FX_COL_BLINK)     ; GlowFilter(col, ...)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $iObj = Tween_ShowStandIn($fX, $fY, $iRgb)
	If $iObj < 0 Then Return                       ; atlas absent : rien a faire clignoter

	; GlowFilter(col, 0.9 * |sin|, 2,2, 5) : halo serre, amplitude 0.9, strength 5.
	Tween_SetStandInGlow($iObj, $SI_GLOW_ISO, $CFG_BLINK_ALPHA, $CFG_BLINK_GLOW_GAIN)

	; var a = man.tw.create(o, "t", 1, TLinear, duration)
	Local $iTween = Tween_Create($iObj, $TW_FIELD_T, 1, $TW_LINEAR, $fDurationMs)
	If $iTween < 0 Then
		Overlay_Free($iObj)
		Return
	EndIf
	Tween_SetUpdate($iTween, $TW_UPD_BLINK, $iCount)
	Tween_SetEnd($iTween, $TW_END_KILL)            ; le "else iso.sprite.filters = []"
EndFunc   ;==>Fx_Blink

; =====================================================================================
;  EMETTEUR : Fx.rainDots(iso, col, blend)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1015](Fx.hx#L1015)) : le Haxe
;  complet et le detail de son onBounce sont dans le pave RAINDOTS d'Utils.au3.
;
;  LA JUMELLE REBONDISSANTE DE Fx_RainLines. Meme naissance, meme fondu entrant, meme
;  etalement - mais des points 1x1, une gravite (la ligne que rainLines a en commentaire)
;  et un sol ou la goutte s'ecrase et GLISSE. La recette de rebond est
;  $PBOUNCE_RAINDOTS, la deuxieme portee apres celle de sand.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit iso.getHead(), l'appelant fournit donc la TETE
;     comme pour rainLines, et le -18 reste applique ici.
;   - le SOL s'ouvre en parametre. Le source lit iso.getFeet(), un second ancrage du meme
;     personnage ; son defaut est l'ecart tete -> pieds d'un Student, deja releve pour
;     done ($CFG_DONE_FEET_Y - $CFG_DONE_HEAD_Y = 12 px), et non un nombre invente.
;   - `col` devient un index de palette, sur $PAL_VAR_SURPRISE (boite = halo = col).
;   - `blend` disparait : le moteur n'a qu'un blend global, et c'est justement l'additif
;     que le source demande par defaut.
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_RainDots($fX, $fY, $iColor = -1, $fFeetY = -1, $iCount = $CFG_RAINDOTS_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_RAINDOTS)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; -1 : le defaut "pas de pieds imposes", qui prend l'ecart tete -> pieds d'un Student.
	If $fFeetY < 0 Then $fFeetY = $fY + $CFG_RAINDOTS_FEET_DY

	; Le -18 ne depend pas de i : il s'applique une fois pour tout le lot.
	Local $fBaseY = $fY + $CFG_RAINDOTS_OFFSET_Y

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position, alpha du remplissage,
		; gravite, chute, sol, delai, vie.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_RAINDOTS_SPREAD_X, True)   ; rnd(0,8,true)
		Local $fPy = $fBaseY - Random(0, $CFG_RAINDOTS_SPREAD_Y)        ; - rnd(0,6)
		Local $fFillAlpha = Random($CFG_RAINDOTS_ALPHA_MIN, $CFG_RAINDOTS_ALPHA_MAX)
		Local $fGy = Random($CFG_RAINDOTS_GY_MIN, $CFG_RAINDOTS_GY_MAX)
		Local $fDy = Random(0, $CFG_RAINDOTS_DY_MAX)                    ; rnd(0,0.2)
		; groundY = getFeet().y - 1 + rnd(0,2) : tire PAR PARTICULE, une bande de 2 px.
		Local $fGroundY = $fFeetY + $CFG_RAINDOTS_GROUND_UP + Random(0, $CFG_RAINDOTS_GROUND_RND)
		Local $fDelay = $i * $CFG_RAINDOTS_DELAY_STEP + Random(0, $CFG_RAINDOTS_DELAY_RND)
		Local $fLife = Random($CFG_RAINDOTS_LIFE_MIN, $CFG_RAINDOTS_LIFE_MAX)

		Local $iP = Particle_Spawn( _
				$fPx, _
				$fPy, _
				0, _                                   ; dx : reset() met 0
				$fDy, _                                ; dy = rnd(0,0.2) - vers le BAS
				$CFG_RAINDOTS_SIZE, $CFG_RAINDOTS_SIZE, _
				$fLife, _
				$iSlot, _
				0, _                                   ; p.alpha = 0
				$CFG_RAINDOTS_DA, _                    ; p.da = 0.1
				$fFillAlpha, _                         ; alpha du drawBox
				1, 1, _                                ; frictions : reset() met 1
				0, 0, _                                ; ni rotation ni dr
				$fDelay, _
				0, _                                   ; gx = 0
				$fGy)                                  ; gy = rnd(0.02,0.025)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		; p.bounce = 0 (arret net) et l'onBounce en recette typee. Le sol de la recette
		; n'est pas utilise par $PBOUNCE_RAINDOTS : elle ne deplace pas le plan, elle
		; annule la chute.
		Particle_SetGround($iP, $fGroundY, $CFG_RAINDOTS_BOUNCE, $PBOUNCE_RAINDOTS)
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 4,4, 2)
	Next
EndFunc   ;==>Fx_RainDots

; =====================================================================================
;  EMETTEUR : Fx.moveFeedBack(x, y)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1063](Fx.hx#L1063)) : le Haxe
;  complet - sept lignes - et ses trois points de fidelite sont dans le pave MOVEFEEDBACK
;  d'Utils.au3.
;
;  L'EFFET LE PLUS COURT DU PORTAGE : UNE particule, et elle nait deja mourante. Un anneau
;  isometrique de 5x3 px qui s'ouvre jusqu'a 10x8 px pendant ses dix frames de fondu.
;
;  LES DEUX ECHELLES DE DEPART DIFFERENT, L'INCREMENT NON. scaleY = 0.6 est pose une fois,
;  puis ds = 0.1 s'ajoute aux DEUX axes : l'ecart de 0,4 reste constant et l'anneau
;  s'arrondit en grossissant. C'est exactement ce que servent les deux derniers parametres
;  de Particle_SetScale, et c'est le premier effet porte a les utiliser pour une echelle de
;  depart ANISOTROPE (multiHits les utilise, mais isotropes).
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (x, y) sont inchanges : le source les recoit deja en pixels ecran.
;   - il n'y a pas de `col` : le lineStyle porte le violet 0x926FFB cable du source, d'ou
;     la variante $PAL_VAR_MOVEFB, a couleur fixe. La touche num + ne le repeint pas.
; =====================================================================================
Func Fx_MoveFeedBack($fX, $fY, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_MOVEFB)   ; violet FIXE des deux cotes
	$g_bSimDirty = True                            ; visible des la frame suivante

	; AUCUN TIRAGE : l'effet est entierement deterministe, le seul du portage avec
	; highlightSeat.
	Local $iP = Particle_Spawn($fX, $fY, _
			0, 0, _                                ; le constructeur ne pose aucune vitesse
			0, 0, _                                ; boxW / boxH ignores : c'est un anneau
			$CFG_MOVEFB_LIFE, $iSlot, _
			1, 0, $CFG_MOVEFB_PEN_ALPHA, _         ; alpha = 1, alpha du lineStyle = 1
			1, 1, 0, 0, 0, 0, 0)
	If $iP < 0 Then Return                         ; pool plein : rien a decorer

	Particle_SetCircle($iP, $CFG_MOVEFB_RADIUS, $PCIRCLE_STROKE, $CFG_MOVEFB_PEN_WIDTH)
	; ds = 0.1 sur les deux axes, mais scaleY part de 0.6 et scaleX de 1.
	Particle_SetScale($iP, $CFG_MOVEFB_DS, $CFG_MOVEFB_DS, $PSCALE_LINEAR, _
			1, $CFG_MOVEFB_SCALE_Y)
EndFunc   ;==>Fx_MoveFeedBack

; =====================================================================================
;  EMETTEUR : Fx.smokeNova(pt, col, sizeRatio, shrink, spd)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1150](Fx.hx#L1150)) : le Haxe
;  complet et ses quatre points de fidelite sont dans le pave SMOKENOVA d'Utils.au3.
;
;  LE PREMIER EFFET PORTE DONT UN BOOLEEN INVERSE TOUT LE MOUVEMENT. shrink a false ouvre
;  une onde de cinquante disques depuis le point ; a true, les memes disques naissent sur
;  un cercle de 100 px et convergent - le meme code joue a l'envers.
;
;  L'ISOMETRIE EST APPLIQUEE AU MEME FACTEUR 0.5 SUR LE RAYON DE NAISSANCE ET SUR LA
;  VITESSE : l'onde reste une ellipse a tout instant. Ne pas n'en aplatir qu'une des deux.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `pt` devient (x, y) : le source recoit deja un Point en pixels ecran.
;   - `col` devient un index de palette, sur $PAL_VAR_SURPRISE - le disque porte col et son
;     seul filtre est un BlurFilter, sans teinte propre. Le defaut du source (0xAD9D92)
;     n'est donc pas reproduit tel quel, la fumee suit la couleur courante.
;   - `sizeRatio`, `shrink` et `spd` restent des parametres, aux valeurs du source.
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_SmokeNova($fX, $fY, $iColor = -1, $fSizeRatio = 1, _
		$bShrink = $CFG_SMOKENOVA_DEMO_SHRINK, $fSpd = 1, $iCount = $CFG_SMOKENOVA_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_SMOKENOVA)
	$iCount = Engine_QualityCount($iCount, $CFG_SMOKENOVA_COUNT, $CFG_SMOKENOVA_COUNT_LOWQ)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; s et d ne dependent pas de i : hors de la boucle, comme le -18 de rainLines.
	Local $fSpeed = $CFG_SMOKENOVA_SPEED * $fSizeRatio * $fSpd
	Local $fBirthR = 0
	Local $fDir = 1
	If $bShrink Then
		$fBirthR = $CFG_SMOKENOVA_SHRINK_R * $fSizeRatio
		$fDir = -1                                 ; (shrink?-1:1) sur dx ET dy
	EndIf

	For $i = 0 To $iCount - 1
		; Ordre des tirages : l'angle, puis le rayon du disque, son alpha, sa rotation,
		; son delai et sa vie. La position ne tire rien de plus.
		Local $fA = Random(0, $UTIL_TWO_PI)        ; rnd(0, 6.28)
		Local $fCos = Cos($fA)
		Local $fSin = Sin($fA)
		Local $fR = Random($CFG_SMOKENOVA_R_MIN, $CFG_SMOKENOVA_R_MAX)
		Local $fFillAlpha = Random($CFG_SMOKENOVA_ALPHA_MIN, $CFG_SMOKENOVA_ALPHA_MAX)
		Local $fDr = Utils_Rnd($CFG_SMOKENOVA_DR_MIN, $CFG_SMOKENOVA_DR_MAX, True)
		Local $fDelay = Random(0, $CFG_SMOKENOVA_DELAY_RND)
		Local $fLife = Random($CFG_SMOKENOVA_LIFE_MIN, $CFG_SMOKENOVA_LIFE_MAX) / $fSpd

		Local $iP = Particle_Spawn( _
				$fX + $fCos * $fBirthR, _
				$fY + $fSin * $fBirthR * $CFG_SMOKENOVA_ISO_Y, _   ; le cercle de naissance, APLATI
				$fCos * $fSpeed * $fDir, _
				$fSin * $fSpeed * $CFG_SMOKENOVA_ISO_Y * $fDir, _  ; la vitesse, APLATIE pareil
				0, 0, _                                ; boxW / boxH ignores : c'est un disque
				$fLife, $iSlot, _
				1, 0, $fFillAlpha, _                   ; alpha = 1 : ni p.alpha ni p.da poses
				$CFG_SMOKENOVA_FRICT, $CFG_SMOKENOVA_FRICT, _
				0, _                                   ; rotation : le Haxe n'en pose pas
				$fDr * $UTIL_DEG_TO_RAD, _             ; dr, degres par frame -> radians
				$fDelay, _
				0, _                                   ; gx = 0
				0)                                     ; gy : la ligne est COMMENTEE
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		Particle_SetCircle($iP, $fR, $PCIRCLE_FILL)
	Next
EndFunc   ;==>Fx_SmokeNova

; =====================================================================================
;  EMETTEUR : Fx.dotsExplosion(iso, col, power)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1224](Fx.hx#L1224)) : le Haxe
;  complet et le detail des deux tirages inutilises sont dans le pave DOTSEXPLOSION
;  d'Utils.au3.
;
;  LA VARIANTE EN POINTS D'EXPLOSION, AVEC UN PLAN DE COUPE. Memes deux GlowFilter, meme
;  friction, mais une gravite qui domine (le point fixe de la vitesse est 3 a 8 px/frame
;  vers le bas) et un sol 20 px sous la naissance ou le point DISPARAIT - $PBOUNCE_KILL,
;  la troisieme recette de rebond portee.
;
;  DEUX TIRAGES SONT CONSOMMES POUR RIEN, ET ILS SONT CONSERVES : `a` et `d` sont tires en
;  tete de boucle par le source, qui garde la la carcasse d'explosion dont il derive, puis
;  jamais relus. Les supprimer ne changerait rien statistiquement mais casserait la lecture
;  ligne a ligne.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit iso.getHead(), l'appelant fournit donc la TETE.
;   - `col` devient un index de palette, sur $PAL_VAR_SURPRISE (boite = halos = col).
;   - `power` reste un parametre : il multiplie la vie ET le tirage inutilise.
;   - `count` s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_DotsExplosion($fX, $fY, $iColor = -1, $fPower = 1, $iCount = $CFG_DOTSEXPL_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_DOTSEXPL)
	$iCount = Engine_QualityCount($iCount, $CFG_DOTSEXPL_COUNT, $CFG_DOTSEXPL_COUNT_LOWQ)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; LES DEUX PREMIERS TIRAGES NE SERVENT A RIEN, et c'est le source qui le veut :
		;     var a = rnd(0, 6.28);
		;     var d = rnd(30,80)*power;
		; Ni l'un ni l'autre n'est relu. Ils sont consommes ici pour que la sequence
		; aleatoire suive celle du Haxe, comme partout ailleurs dans ce portage.
		Random(0, $UTIL_TWO_PI)
		Random($CFG_DOTSEXPL_UNUSED_D_MIN, $CFG_DOTSEXPL_UNUSED_D_MAX)

		Local $fPx = $fX + Utils_Rnd(0, $CFG_DOTSEXPL_JITTER, True)   ; rnd(0,5,true)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_DOTSEXPL_JITTER, True)   ; sur y aussi
		Local $fFillAlpha = Random($CFG_DOTSEXPL_ALPHA_MIN, $CFG_DOTSEXPL_ALPHA_MAX)
		Local $fDx = Utils_Rnd($CFG_DOTSEXPL_DX_MIN, $CFG_DOTSEXPL_DX_MAX, True)
		Local $fDy = -Random($CFG_DOTSEXPL_DY_MIN, $CFG_DOTSEXPL_DY_MAX) ; vers le HAUT
		Local $fDelay = Random(0, $CFG_DOTSEXPL_DELAY_RND)
		Local $fLife = Random($CFG_DOTSEXPL_LIFE_MIN, $CFG_DOTSEXPL_LIFE_MAX) * $fPower
		Local $fGy = Random($CFG_DOTSEXPL_GY_MIN, $CFG_DOTSEXPL_GY_MAX)

		Local $iP = Particle_Spawn( _
				$fPx, $fPy, _
				$fDx, $fDy, _
				$CFG_DOTSEXPL_SIZE, $CFG_DOTSEXPL_SIZE, _
				$fLife, $iSlot, _
				1, 0, $fFillAlpha, _                   ; alpha = 1 : ni p.alpha ni p.da poses
				$CFG_DOTSEXPL_FRICT, $CFG_DOTSEXPL_FRICT, _
				0, 0, $fDelay, 0, $fGy)
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		; groundY = p.y + 20 : le sol est relu de la position DEJA dispersee, chaque point
		; a donc le sien. bounce n'est pas pose par le source : c'est le 0.85 du
		; constructeur, passe tel quel - la destruction le rend de toute facon invisible.
		Particle_SetGround($iP, $fPy + $CFG_DOTSEXPL_GROUND_DY, $CFG_DOTSEXPL_BOUNCE, _
				$PBOUNCE_KILL)
		Particle_SetGlow($iP)                          ; GlowFilter(col,1, 2,2, 3) + (col,1, 8,8, 2)
	Next
EndFunc   ;==>Fx_DotsExplosion

; =====================================================================================
;  EMETTEUR : Fx.smallExplosion(iso, col)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1251](Fx.hx#L1251)) : le Haxe
;  complet, le shadow du `var s` et les deux alphas qui se multiplient sont dans le pave
;  SMALLEXPLOSION d'Utils.au3.
;
;  LE PREMIER EFFET PORTE A TIRER DE DEUX GROUPES DE L'ATLAS : un flash central "hit" 1 -
;  la frame de multiHits - plus trente eclats pris au hasard parmi les trois frames
;  "dots". C'est lui qui a fait etendre la table de variantes d'echelle jusqu'a 2.1 : son
;  flash nait entre 1.6 et 2.0 quand multiHits plafonnait a 1.1.
;
;  LES ECLATS N'ONT PAS D'ECHELLE ANIMEE mais en ont quand meme une : scaleX = scaleY =
;  rnd(0.5,1) est pose une fois, sans ds. Particle_SetScale est donc appele avec des
;  increments NULS - c'est le seul moyen de porter une echelle figee, la variante d'atlas
;  n'etant cherchee que pour une particule qui a un mode d'echelle.
;
;  ECART ASSUME - UN SEUL RAYON DE HALO CUIT. Les halos d'atlas sont cuits a
;  $CFG_SPRITE_GLOW_BLUR (4), le blur de multiHits ; smallExplosion demande 8. Les
;  STRENGTHS, eux, sont respectes (2 pour le flash, 4 pour les eclats). Meme arbitrage que
;  "le halo est cuit par echelle, pas par orientation".
;
;  LE GAIN EST POSE PAR FRAME D'ATLAS, PAS PAR PARTICULE. La frame "hit" 1 est partagee
;  avec multiHits, qui y pose 0.7 : jouer les deux effets a la suite fait que le dernier
;  emetteur appele regle le halo des impacts DEJA en vol. C'est le meme contrat que le
;  "strength" d'un slot de texte, et il tenait tant qu'une frame n'etait tiree que par un
;  effet - ce n'est plus le cas, et l'ecart dure au plus le temps d'une rafale.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit iso.getHead(), l'appelant fournit donc la TETE.
;   - `col` devient un index de palette, sur $PAL_VAR_STANDARD comme multiHits : seul le
;     halo est lu, une frame d'atlas portant deja ses pixels.
;   - `count` (celui des eclats) s'ouvre en parametre, comme partout ailleurs.
; =====================================================================================
Func Fx_SmallExplosion($fX, $fY, $iColor = -1, $iCount = $CFG_SMALLEXPL_DOT_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_SMALLEXPL)
	$iCount = Engine_QualityCount($iCount, $CFG_SMALLEXPL_DOT_COUNT, $CFG_SMALLEXPL_DOT_COUNT_LOWQ)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; --- 1. Le flash central --------------------------------------------------------
	; getSprite("hit",1) : la meme frame que multiHits, et c'est elle dont Sprite_Startup
	; a cuit la table entiere.
	Local $iFlash = Sprite_GetFrame($SPR_GROUP_HIT, 1)
	Sprite_SetGlowGain($iFlash, $CFG_SMALLEXPL_FLASH_GLOW_GAIN)   ; GlowFilter(col,1,8,8,2)

	Local $fRot = Random(0, 360)                   ; p.rotation = rnd(0,360), en DEGRES
	Local $fScale = Random($CFG_SMALLEXPL_FLASH_SCALE_MIN, $CFG_SMALLEXPL_FLASH_SCALE_MAX)

	Local $iP = Particle_Spawn($fX, $fY, _
			0, 0, _                                ; reset() met dx et dy a 0
			0, 0, _                                ; boxW / boxH ignores : c'est un sprite
			$CFG_SMALLEXPL_FLASH_LIFE, $iSlot, _
			$CFG_SMALLEXPL_FLASH_ALPHA, _          ; p.alpha = 0.7, sans da
			0, 1, _
			1, 1, _                                ; frictions : reset() met 1
			$fRot * $UTIL_DEG_TO_RAD, _            ; p.rotation, convertie A L'APPEL
			0, 0, 0, 0)                            ; ni dr, ni delai, ni gravite
	If $iP >= 0 Then
		Particle_SetSprite($iP, $iFlash)
		; ds = -0.15, ISOTROPE, sur une echelle de depart tiree.
		Particle_SetScale($iP, $CFG_SMALLEXPL_FLASH_DS, $CFG_SMALLEXPL_FLASH_DS, _
				$PSCALE_LINEAR, $fScale, $fScale)
	EndIf

	; --- 2. Les trente eclats ---------------------------------------------------------
	; Le gain du halo est pose UNE fois par frame concernee, pas a chaque eclat : il
	; appartient a la frame d'atlas, et les trente eclats se partagent les trois du groupe.
	For $iDotFrame = 0 To $CFG_SPRITE_DOTS_COUNT - 1
		Sprite_SetGlowGain(Sprite_GetFrame($SPR_GROUP_DOTS, $iDotFrame), _
				$CFG_SMALLEXPL_DOT_GLOW_GAIN)      ; GlowFilter(col, 1, 8,8, 4)
	Next

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : l'angle, la distance de naissance, LA
		; FRAME (getRandomFrame est un tirage), l'alpha de l'enfant, la rotation, la montee
		; d'alpha, la vitesse, la vie, l'echelle.
		Local $fA = Random(0, $UTIL_TWO_PI)        ; rnd(0, 6.28)
		Local $fD = Random(0, $CFG_SMALLEXPL_DOT_DIST)   ; d = rnd(0,5) - PAS aplati
		Local $iFrame = Sprite_GetRandomFrame($SPR_GROUP_DOTS)
		Local $fChildAlpha = Random($CFG_SMALLEXPL_DOT_ALPHA_MIN, $CFG_SMALLEXPL_DOT_ALPHA_MAX)
		Local $fDr = Utils_Rnd($CFG_SMALLEXPL_DOT_DR_MIN, $CFG_SMALLEXPL_DOT_DR_MAX, True)
		Local $fDa = Random($CFG_SMALLEXPL_DOT_DA_MIN, $CFG_SMALLEXPL_DOT_DA_MAX)
		; `var s` change de nature ici : c'est la VITESSE, pas le sprite (cf. le pave).
		Local $fSpeed = Random($CFG_SMALLEXPL_DOT_SPEED_MIN, $CFG_SMALLEXPL_DOT_SPEED_MAX)
		Local $fLife = Random($CFG_SMALLEXPL_DOT_LIFE_MIN, $CFG_SMALLEXPL_DOT_LIFE_MAX)
		Local $fDotScale = Random($CFG_SMALLEXPL_DOT_SCALE_MIN, $CFG_SMALLEXPL_DOT_SCALE_MAX)

		$iP = Particle_Spawn( _
				$fX + Cos($fA) * $fD, _
				$fY + Sin($fA) * $fD, _
				Cos($fA) * $fSpeed, _
				Sin($fA) * $fSpeed, _
				0, 0, _                                ; boxW / boxH ignores : c'est un sprite
				$fLife, $iSlot, _
				0, _                                   ; p.alpha = 0
				$fDa, _                                ; da = rnd(0.005, 0.100)
				$fChildAlpha, _                        ; s.alpha : le PLAFOND de l'enfant
				$CFG_SMALLEXPL_DOT_FRICT, $CFG_SMALLEXPL_DOT_FRICT, _
				0, _                                   ; rotation : le Haxe n'en pose pas
				$fDr * $UTIL_DEG_TO_RAD, _             ; dr, degres par frame -> radians
				0, 0, 0)                               ; ni delai ni gravite
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		Particle_SetSprite($iP, $iFrame)
		; AUCUN ds : l'echelle est FIGEE. Les increments sont nuls, mais le mode doit
		; exister pour que la variante d'atlas soit cherchee.
		Particle_SetScale($iP, 0, 0, $PSCALE_LINEAR, $fDotScale, $fDotScale)
	Next
EndFunc   ;==>Fx_SmallExplosion

; =====================================================================================
;  EMETTEURS : Fx.psyAttack(iso, col, n) et Fx.psyAttackTeacher(iso, col, n)
;
;  Transcription litterale des deux sources TeacherStory ([Fx.hx:1377](Fx.hx#L1377) et
;  [Fx.hx:1395](Fx.hx#L1395)) : le Haxe complet des deux et le tableau des quatre nombres
;  qui les separent sont dans le pave PSYATTACK d'Utils.au3.
;
;  UN SEUL EFFET MIROIR, PORTE EN UNE SEULE BOUCLE. L'issue #52 le demandait explicitement,
;  et c'est la lecture juste : les deux fonctions du source sont identiques a la naissance,
;  au signe de dx et a l'alpha du stylo pres. Les deux emetteurs publics existent quand
;  meme - tous les effets de Fx.hx sont joignables par un Fx_* de meme nom.
;
;  LA DIAGONALE EST DERIVEE, PAS TIREE : dy = -dx*0.5 est la pente isometrique de la
;  §10.2. Cote eleve l'anneau descend vers la gauche, cote professeur il monte vers la
;  droite - ils s'eloignent l'un de l'autre.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : les deux sources lisent iso.getHead(), l'appelant fournit donc
;     la TETE. Le +5 / -2 du cote professeur reste applique ici.
;   - `col` devient un index de palette, sur $PAL_VAR_SURPRISE (le lineStyle porte col et
;     aucun filtre n'est pose).
;   - `n` reste un parametre, a la valeur du source.
; =====================================================================================
Func Fx_PsyAttack($fX, $fY, $iColor = -1, $iCount = $CFG_PSYATTACK_COUNT)
	Fx_PsyAttackRings($fX, $fY, $CFG_PSYATTACK_DX, $CFG_PSYATTACK_PEN_ALPHA, $iColor, _
			$iCount, $FX_COL_PSYATTACK)
EndFunc   ;==>Fx_PsyAttack

Func Fx_PsyAttackTeacher($fX, $fY, $iColor = -1, $iCount = $CFG_PSYATTACK_COUNT)
	Fx_PsyAttackRings($fX + $CFG_PSYTEACH_OFFSET_X, $fY + $CFG_PSYTEACH_OFFSET_Y, _
			$CFG_PSYTEACH_DX, $CFG_PSYTEACH_PEN_ALPHA, $iColor, $iCount, $FX_COL_PSYATTACK_T)
EndFunc   ;==>Fx_PsyAttackTeacher

; Le corps commun des deux. AUCUN TIRAGE : les deux effets sont entierement deterministes.
;
; La COULEUR SOURCE, elle, ne leur est pas commune - le jeu tire l'anneau de l'eleve en
; jaune et celui du professeur en cyan (cf. le pave "COULEUR SOURCE" d'Utils.au3) : elle
; descend donc en parametre, comme la pente et l'alpha du stylo.
Func Fx_PsyAttackRings($fX, $fY, $fDx, $fPenAlpha, $iColor, $iCount, $iFxColor)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $iFxColor)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; dy = -dx*0.5 : la pente isometrique, derivee du signe de dx.
	Local $fDy = $fDx * $CFG_PSYATTACK_ISO_Y

	For $i = 0 To $iCount - 1
		Local $iP = Particle_Spawn($fX, $fY, _
				$fDx, $fDy, _
				0, 0, _                            ; boxW / boxH ignores : c'est un anneau
				$CFG_PSYATTACK_LIFE, $iSlot, _
				1, 0, $fPenAlpha, _                ; alpha = 1, alpha du lineStyle en plafond
				1, 1, _                            ; frictions : reset() met 1
				0, 0, _                            ; ni rotation ni dr
				$i * $CFG_PSYATTACK_DELAY_STEP, _  ; delay = i*10 : un chapelet
				0, 0)                              ; ni gx ni gy
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		; lineStyle(1, col, alpha, NONE) : le stylo NE SUIT PAS l'echelle, ce qui est deja
		; le comportement du moteur.
		Particle_SetCircle($iP, $CFG_PSYATTACK_RADIUS, $PCIRCLE_STROKE, $CFG_PSYATTACK_PEN_WIDTH)
		; ds = 0.05 : ISOTROPE, de 3 px de rayon a 7,5 px sur les 30 frames de vie + fondu.
		Particle_SetScale($iP, $CFG_PSYATTACK_DS, $CFG_PSYATTACK_DS)
	Next
EndFunc   ;==>Fx_PsyAttackRings

; =====================================================================================
;  EMETTEUR : Fx.papers(iso, n)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1458](Fx.hx#L1458)) : le Haxe
;  complet, le detail de ses deux hooks et le choix de ses quatre nuances sont dans le pave
;  PAPERS d'Utils.au3.
;
;  LE SIXIEME HOOK DE Fx.hx PORTE SANS UN SEUL Call(), et par un sixieme mecanisme : son
;  onUpdate ne fait tourner qu'un ENFANT IMMOBILE (un rectangle centre), donc le rectangle
;  devient la boite de la particule et `r` devient son dr. Il ne restait alors que la
;  collision sol a porter, et elle l'etait deja.
;
;  L'onBounce, LUI, EST LA QUATRIEME RECETTE TYPEE ($PBOUNCE_PAPERS) - et la premiere a
;  toucher la ROTATION et la FRICTION. La feuille se pose : demi-tournoiement, derive
;  freinee a 0.8, gravite annulee, vie a zero.
;
;  LE SOL EST TIRE PAR FEUILLE SUR UNE BANDE DE 25 px QUI COMMENCE 15 px AU-DESSUS des
;  pieds : c'est le seul effet porte dont le plan de coupe puisse etre plus haut que la
;  naissance, et c'est ce qui donne son epaisseur au tas.
;
;  ECART ASSUME - L'ORDRE DE L'ECHELLE ET DE LA ROTATION EST INVERSE (Rotation o Echelle
;  ici, Echelle o Rotation cote Flash, ou scaleY porte sur la particule et la rotation sur
;  son enfant). La feuille tourne donc a epaisseur apparente constante au lieu de battre.
;  Le detail et son cout sont dans le pave PAPERS d'Utils.au3.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit iso.getFeet(), l'appelant fournit donc les PIEDS.
;     C'est le troisieme emetteur ancre sur les pieds, apres objectShine et done.
;   - `n` reste un parametre, a la valeur du source - et il compte double : il borne la
;     boucle ET l'etalement des naissances (delay = rnd(0, n*0.1)).
;   - il n'y a pas de `col` : la couleur est cablee, et la nuance est tiree (cf. le pave).
; =====================================================================================
Func Fx_Papers($fX, $fY, $iCount = $CFG_PAPERS_COUNT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; delay = rnd(0, n*0.1) : le plafond ne depend pas de i, il sort de la boucle.
	Local $fDelayMax = $iCount * $CFG_PAPERS_DELAY_RATIO

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : la rotation, la largeur, la position,
		; la vie du constructeur, la chute, la derive, le delai, l'echelle verticale et le
		; sol. La NUANCE est tiree en plus, la ou le source appelle brightnessInt.
		Local $fSpin = Utils_Rnd($CFG_PAPERS_SPIN_MIN, $CFG_PAPERS_SPIN_MAX, True)
		Local $fW = Random($CFG_PAPERS_W_MIN, $CFG_PAPERS_W_MAX)
		; La nuance remplace le brightnessInt(0xDFDAD0, -rnd(0,0.3)) du source : quatre
		; paliers au lieu d'un continuum, et l'entree de palette EST le palier.
		Local $iSlot = Palette_Slot($PAL_VAR_PAPERS, Random(0, $CFG_PALETTE_COUNT - 1, 1))
		Local $fPx = $fX + Utils_Rnd(0, $CFG_PAPERS_SPREAD_X, True)   ; rnd(0,5,true)
		Local $fPy = $fY - Random(0, $CFG_PAPERS_SPREAD_Y)            ; - rnd(0,5)
		Local $fLife = $CFG_PAPERS_LIFE_MIN + Random(0, $CFG_PAPERS_LIFE_STEPS, 1)
		Local $fDy = -Random($CFG_PAPERS_DY_MIN, $CFG_PAPERS_DY_MAX)  ; dy = -rnd(2,4)
		Local $fDx = Utils_Rnd($CFG_PAPERS_DX_MIN, $CFG_PAPERS_DX_MAX, True)
		Local $fDelay = Random(0, $fDelayMax)
		Local $fScaleY = Random($CFG_PAPERS_SCALE_Y_MIN, $CFG_PAPERS_SCALE_Y_MAX)
		Local $fGroundY = $fY + $CFG_PAPERS_GROUND_UP + Random(0, $CFG_PAPERS_GROUND_RND)

		Local $iP = Particle_Spawn( _
				$fPx, $fPy, _
				$fDx, $fDy, _
				$fW, _                                 ; drawRect largeur w
				$fW * $CFG_PAPERS_H_RATIO, _           ; hauteur h = w*1.3
				$fLife, _                              ; life du CONSTRUCTEUR : 32 a 63
				$iSlot, _
				1, 0, 1, _                             ; alpha = 1, remplissage plein
				1, 1, _                                ; frictions : reset() met 1
				0, _                                   ; rotation de depart : non posee
				$fSpin * $UTIL_DEG_TO_RAD, _           ; `r`, l'onUpdate porte en dr
				$fDelay, _
				0, _                                   ; gx = 0
				$CFG_PAPERS_GY)                        ; gy = 0.2
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		; scaleY = rnd(0.4,0.6) SANS increment : une echelle figee et anisotrope, comme le
		; disque au sol de done. Le mode doit exister quand meme.
		Particle_SetScale($iP, 0, 0, $PSCALE_LINEAR, 1, $fScaleY)
		; bounce = 0 : le rebond nu ne laisse que le recentrage a groundY - 1, la recette
		; fait tout le reste. Elle ne deplace pas le plan : le sol de recette est inutilise.
		Particle_SetGround($iP, $fGroundY, $CFG_PAPERS_BOUNCE, $PBOUNCE_PAPERS)
	Next
EndFunc   ;==>Fx_Papers

; =====================================================================================
;  EMETTEUR : Fx.itemRain(iso, col, n)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1577](Fx.hx#L1577)) : le Haxe
;  complet et le detail de son onBounce sont dans le pave ITEMRAIN d'Utils.au3.
;
;  LE SEUL EFFET DE Fx.hx QUI UTILISE UN VRAI COEFFICIENT DE RESTITUTION, et donc le seul
;  vrai test de la brique "ground" : les quatre autres posent bounce = 0 ou 0.1 et ecrasent
;  le rebond nu dans leur recette. Ici, dy = -dy*rnd(0.4,0.8) est ce qu'on voit.
;
;  SA RECETTE ($PBOUNCE_ITEMRAIN) EST L'INVERSE DE CELLE DE papers : elle amplifie. Le
;  premier contact envoie l'objet de biais (le test dx==0, vrai une seule fois), et chaque
;  contact inverse le tournoiement en le multipliant par 1,3.
;
;  L'OBJET NAIT INVISIBLE 30 a 35 px AU-DESSUS DE LA TETE et monte a pleine opacite en cinq
;  frames : le lot apparait en tombant. Avec delay = i*2, dix objets couvrent 20 frames de
;  naissances - l'averse ne se juge pas sur une image isolee.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le source lit iso.getHead(), l'appelant fournit donc la TETE.
;   - le SOL s'ouvre en parametre, comme pour rainDots : le source lit iso.getFeet() sur le
;     meme personnage, et le defaut est l'ecart tete -> pieds d'un Student.
;   - `col` devient un index de palette, sur $PAL_VAR_SURPRISE (boite = col, aucun filtre).
;   - `n` n'a pas de defaut cote Haxe : la valeur de demo est dans $CFG_ITEMRAIN_COUNT.
; =====================================================================================
Func Fx_ItemRain($fX, $fY, $iColor = -1, $fFeetY = -1, $iCount = $CFG_ITEMRAIN_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_ITEMRAIN)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; -1 : le defaut "pas de pieds imposes", qui prend l'ecart tete -> pieds d'un Student.
	If $fFeetY < 0 Then $fFeetY = $fY + $CFG_ITEMRAIN_FEET_DY

	; Le -30 ne depend pas de i : il s'applique une fois pour tout le lot.
	Local $fBaseY = $fY + $CFG_ITEMRAIN_OFFSET_Y

	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position, vie du constructeur, rotation,
		; chute, rebond.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_ITEMRAIN_SPREAD_X, True) ; rnd(0,8,true)
		Local $fPy = $fBaseY - Random(0, $CFG_ITEMRAIN_SPREAD_Y)      ; - rnd(0,5)
		Local $fLife = $CFG_ITEMRAIN_LIFE_MIN + Random(0, $CFG_ITEMRAIN_LIFE_STEPS, 1)
		Local $fDr = Random($CFG_ITEMRAIN_DR_MIN, $CFG_ITEMRAIN_DR_MAX)   ; NON signe
		Local $fDy = Random(0, $CFG_ITEMRAIN_DY_MAX)                  ; dy = rnd(0,1)
		Local $fBounce = Random($CFG_ITEMRAIN_BOUNCE_MIN, $CFG_ITEMRAIN_BOUNCE_MAX)

		Local $iP = Particle_Spawn( _
				$fPx, $fPy, _
				0, _                                   ; dx : rien ne le pose, l'onBounce si
				$fDy, _
				$CFG_ITEMRAIN_BOX_W, $CFG_ITEMRAIN_BOX_H, _
				$fLife, _                              ; life du CONSTRUCTEUR : 32 a 63
				$iSlot, _
				0, _                                   ; p.alpha = 0 : naissance invisible
				$CFG_ITEMRAIN_DA, _                    ; da = 0.2
				1, _                                   ; drawBox sans alpha
				$CFG_ITEMRAIN_FRICT_X, $CFG_ITEMRAIN_FRICT_Y, _
				0, _                                   ; rotation de depart : non posee
				$fDr * $UTIL_DEG_TO_RAD, _             ; dr, degres par frame -> radians
				$i * $CFG_ITEMRAIN_DELAY_STEP, _       ; delay = i*2
				0, _                                   ; gx = 0
				$CFG_ITEMRAIN_GY)                      ; gy = 0.2
		If $iP < 0 Then ExitLoop                       ; pool plein : rien a decorer

		; Le sol est le MEME pour tout le lot (les pieds), le coefficient est PAR OBJET.
		Particle_SetGround($iP, $fFeetY, $fBounce, $PBOUNCE_ITEMRAIN)
	Next
EndFunc   ;==>Fx_ItemRain

; =====================================================================================
;  EMETTEURS : Fx.fadeIn(col, duration), Fx.fadeOut(col, duration) et
;              Fx.crossFade(col, fadeDuration, gapDuration)
;
;  Transcription litterale des trois sources ([Fx.hx:1872](Fx.hx#L1872),
;  [Fx.hx:1885](Fx.hx#L1885) et [Fx.hx:1896](Fx.hx#L1896)) : le Haxe complet est recopie
;  dans le pave FADEIN / FADEOUT / CROSSFADE d'Utils.au3 ; la mecanique est dans Tween.au3,
;  parce qu'un voile est un OBJET D'AFFICHAGE et non une particule.
;
;  LES TROIS N'ONT DEMANDE AUCUNE LIGNE DANS LA BOUCLE DE PARTICULES, comme annonce en §7 de
;  BRIQUES-BLOQUANTES : un genre d'objet de plus ($OVL_FADE), une entree de delayer de plus
;  pour le retour de crossFade, et rien d'autre. Ces emetteurs ne font qu'appeler la brique.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - la position n'existe pas : un voile couvre le buffer entier. Cinquieme entree de la
;     demo dans ce cas, apres leaves, backSnow, l'eclair et la banniere.
;   - `col` et les durees n'ont aucun site d'appel dans les sources : ils sont RECONSTITUES
;     (cf. le pave). Le blanc plutot que le noir - sur fond noir, un voile noir ne se voit
;     pas - et il ne suit pas la touche num + : c'est une couleur d'appelant, pas d'effet.
; =====================================================================================
Func Fx_FadeIn($fDurationMs = $CFG_FADEIN_DEMO_MS)
	$g_bSimDirty = True                            ; visible des la frame suivante
	Tween_FadeIn($CFG_FADE_COLOR, $fDurationMs)
EndFunc   ;==>Fx_FadeIn

; Le voile colore de Manager.ring (issue #1138) : il nait a l'opacite demandee et
; s'efface en $fDurationMs. Ce n'est pas un effet de Fx.hx, d'ou l'absence de
; defauts de demo.
Func Fx_ColorVeil($iRgb, $fAlpha, $fDurationMs)
	$g_bSimDirty = True                            ; visible des la frame suivante
	Tween_ColorVeil($iRgb, $fAlpha, $fDurationMs)
EndFunc   ;==>Fx_ColorVeil

Func Fx_FadeOut($fDurationMs = $CFG_FADEOUT_DEMO_MS)
	$g_bSimDirty = True                            ; visible des la frame suivante
	Tween_FadeOut($CFG_FADE_COLOR, $fDurationMs)
EndFunc   ;==>Fx_FadeOut

Func Fx_CrossFade($fFadeMs = $CFG_CROSSFADE_DEMO_MS, $fGapMs = $CFG_CROSSFADE_DEMO_GAP)
	$g_bSimDirty = True                            ; visible des la frame suivante
	Tween_CrossFade($CFG_FADE_COLOR, $fFadeMs, $fGapMs)
EndFunc   ;==>Fx_CrossFade

; =====================================================================================
;  EMETTEUR : Fx.palmLight(t, c, lines, dots)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1926](Fx.hx#L1926)) : le Haxe
;  complet des trois groupes est recopie dans le pave PALMLIGHT d'Utils.au3.
;
;  LE BUG DU SOURCE EST REPRODUIT TEL QUEL, et l'issue #73 demandait de le decider : dans la
;  boucle des lignes, p.rotation = -33 ECRASE le deg(a) pose deux lignes plus haut. Les
;  quatre traits sont donc tous inclines pareil alors que leur direction de deplacement,
;  elle, reste la diagonale isometrique. Le tirage de `a` est quand meme consomme - il ne
;  sert plus qu'a garder la sequence aleatoire alignee sur celle du Haxe, comme les deux
;  tirages morts de dotsExplosion.
;
;  TROIS GROUPES, DEUX VARIANTES DE PALETTE. Le flash central est un sprite d'atlas dont
;  seul le halo lit `c` ($PAL_VAR_STANDARD) ; les points et les traits sont des boites qui
;  portent `c` des deux cotes ($PAL_VAR_SURPRISE). Deux teintes dans le meme effet, comme
;  illuminate.
;
;  ECART ASSUME - UN SEUL RAYON DE HALO CUIT, le meme que pour smallExplosion : le
;  GlowFilter du flash demande un blur 8, la table d'atlas est cuite a 4. Le STRENGTH, lui,
;  est respecte (2).
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `t:iso.Teacher` devient (x, y) : le source lit t.getHead(), l'appelant fournit donc la
;     TETE. Les +16 et -5 qui en font la MAIN TENDUE restent appliques ici.
;   - `c` reste un parametre et suit la touche num +, comme celui de multiHits.
;   - `lines` et `dots` restent des parametres, aux valeurs du source.
; =====================================================================================
Func Fx_PalmLight($fX, $fY, $iColor = -1, $iLines = $CFG_PALMLIGHT_LINES, _
		$iDots = $CFG_PALMLIGHT_DOTS)
	Local $iSlotFlash = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_PALMLIGHT)
	Local $iSlotBox = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_PALMLIGHT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; pt.x += 16 ; pt.y += -8+3 : la main, pas la tete. Hors des trois boucles.
	Local $fPx = $fX + $CFG_PALMLIGHT_OFFSET_X
	Local $fPy = $fY + $CFG_PALMLIGHT_OFFSET_Y

	; --- 1. Le flash central ----------------------------------------------------------
	; getSprite("hit",1) : la frame de multiHits et de smallExplosion, dont la table est
	; deja cuite jusqu'a 2.1.
	Local $iFrame = Sprite_GetFrame($SPR_GROUP_HIT, 1)
	Sprite_SetGlowGain($iFrame, $CFG_PALMLIGHT_FLASH_GLOW_GAIN)    ; GlowFilter(c,1,8,8,2)

	Local $fRot = Random(0, 360)                   ; p.rotation = rnd(0,360), en DEGRES
	Local $fScale = Random($CFG_PALMLIGHT_FLASH_SCALE_MIN, $CFG_PALMLIGHT_FLASH_SCALE_MAX)

	Local $iP = Particle_Spawn($fPx, $fPy, _
			0, 0, _                                ; reset() met dx et dy a 0
			0, 0, _                                ; boxW / boxH ignores : c'est un sprite
			$CFG_PALMLIGHT_FLASH_LIFE, $iSlotFlash, _
			1, 0, 1, _                             ; alpha = 1 : le source n'en pose pas
			1, 1, _                                ; frictions : reset() met 1
			$fRot * $UTIL_DEG_TO_RAD, _            ; p.rotation, convertie A L'APPEL
			0, 0, 0, 0)                            ; ni dr, ni delai, ni gravite
	If $iP >= 0 Then
		Particle_SetSprite($iP, $iFrame)
		; ds = -0.15, ISOTROPE, sur une echelle de depart tiree.
		Particle_SetScale($iP, $CFG_PALMLIGHT_FLASH_DS, $CFG_PALMLIGHT_FLASH_DS, _
				$PSCALE_LINEAR, $fScale, $fScale)
	EndIf

	; --- 2. Les huit points -----------------------------------------------------------
	Local $fA, $fJx, $fJy, $fFillAlpha, $fSpeed, $fLife, $fW
	For $i = 0 To $iDots - 1
		; Ordre des tirages : la position (les deux axes), l'angle, l'alpha du remplissage,
		; la vitesse, la vie.
		$fJx = Utils_Rnd(0, $CFG_PALMLIGHT_JITTER, True)
		$fJy = Utils_Rnd(0, $CFG_PALMLIGHT_JITTER, True)
		$fA = Random(0, $UTIL_TWO_PI)              ; rnd(0, 6.28)
		$fFillAlpha = Random($CFG_PALMLIGHT_ALPHA_MIN, $CFG_PALMLIGHT_ALPHA_MAX)
		$fSpeed = Random($CFG_PALMLIGHT_DOT_SPEED_MIN, $CFG_PALMLIGHT_DOT_SPEED_MAX)
		$fLife = Random($CFG_PALMLIGHT_LIFE_MIN, $CFG_PALMLIGHT_LIFE_MAX)

		Local $iDot = Particle_Spawn($fPx + $fJx, $fPy + $fJy, _
				Cos($fA) * $fSpeed, Sin($fA) * $fSpeed, _
				$CFG_PALMLIGHT_DOT_W, $CFG_PALMLIGHT_BOX_H, _
				$fLife, $iSlotBox, _
				1, 0, $fFillAlpha, _               ; alpha = 1, alpha du drawBox tire
				$CFG_PALMLIGHT_FRICT, $CFG_PALMLIGHT_FRICT, _
				$fA, _                             ; rotation = deg(a) : l'angle LUI-MEME
				0, 0, 0, 0)                        ; ni dr, ni delai, ni gravite
		Particle_SetGlow($iDot)                    ; GlowFilter(c,1, 4,4, 2)
	Next

	; --- 3. Les quatre traits ---------------------------------------------------------
	Local $fDx
	For $i = 0 To $iLines - 1
		; Meme ordre que ci-dessus, avec la largeur du trait en plus - et `a`, tire mais
		; JAMAIS UTILISE (cf. le pave en tete).
		$fJx = Utils_Rnd(0, $CFG_PALMLIGHT_JITTER, True)
		$fJy = Utils_Rnd(0, $CFG_PALMLIGHT_JITTER, True)
		Random(0, $UTIL_TWO_PI)                    ; a : ecrase par p.rotation = -33
		$fW = Random($CFG_PALMLIGHT_LINE_W_MIN, $CFG_PALMLIGHT_LINE_W_MAX)
		$fFillAlpha = Random($CFG_PALMLIGHT_ALPHA_MIN, $CFG_PALMLIGHT_ALPHA_MAX)
		$fDx = Random($CFG_PALMLIGHT_LINE_DX_MIN, $CFG_PALMLIGHT_LINE_DX_MAX)
		$fLife = Random($CFG_PALMLIGHT_LIFE_MIN, $CFG_PALMLIGHT_LIFE_MAX)

		Local $iLine = Particle_Spawn($fPx + $fJx, $fPy + $fJy, _
				$fDx, _
				$fDx * $CFG_PALMLIGHT_LINE_ISO_Y, _ ; dy = -dx*0.5 : la pente isometrique
				$fW, $CFG_PALMLIGHT_BOX_H, _
				$fLife, $iSlotBox, _
				1, 0, $fFillAlpha, _
				$CFG_PALMLIGHT_FRICT, $CFG_PALMLIGHT_FRICT, _
				$CFG_PALMLIGHT_LINE_ROT * $UTIL_DEG_TO_RAD, _  ; -33 DEGRES, pas deg(a)
				0, 0, 0, 0)                        ; ni dr, ni delai, ni gravite
		Particle_SetGlow($iLine)                   ; GlowFilter(c,1, 4,4, 2)
	Next
EndFunc   ;==>Fx_PalmLight

; =====================================================================================
;  EMETTEUR : Fx.chargeBall(x, y, frames, color, scale)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2004](Fx.hx#L2004)) : le Haxe
;  complet et le piege de ses ternaires sont dans le pave CHARGEBALL d'Utils.au3.
;
;  LE SEUL EFFET DU PORTAGE DONT LE NOMBRE DE TIRAGES DEPENDE DE L'ITERATION. Le ternaire
;  de Haxe est paresseux : `large ? 1.3 : rnd(0.6,0.8)` n'evalue son rnd que si large est
;  faux. Les deux grands halos ne tirent donc que leur rotation et leur dr, les deux petits
;  en tirent quatre - et c'est le seul moyen de garder la sequence alignee sur celle du Haxe.
;
;  DEUX COUCHES QUI VONT EN SENS INVERSE : les grands naissent a 1.3 et GROSSISSENT a 15 %
;  d'opacite, les petits naissent entre 0.6 et 0.8 et RETRECISSENT a 50-70 %. Chacun tourne
;  a sa vitesse et dans son sens (dr = rnd(2,9,true)) : c'est ce battement qui fait la boule.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - (x, y) sont inchanges : le source les recoit deja en pixels ecran.
;   - `frames` n'a pas de defaut cote Haxe (c'est une charge qu'on tient, sa duree vient de
;     l'appelant) : la valeur de demo est dans $CFG_CHARGEBALL_DEMO_FRAMES.
;   - `color` reste un parametre et suit la touche num +, comme celui de multiHits. Seul son
;     HALO est lu : une frame d'atlas porte deja ses pixels.
;   - `scale` reste un parametre, a la valeur du source.
; =====================================================================================
Func Fx_ChargeBall($fX, $fY, $fFrames = $CFG_CHARGEBALL_DEMO_FRAMES, $iColor = -1, _
		$fScale = $CFG_CHARGEBALL_DEMO_SCALE)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_CHARGEBALL)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; getSprite("hit",1) : la meme frame que multiHits, table deja cuite.
	Local $iFrame = Sprite_GetFrame($SPR_GROUP_HIT, 1)
	Sprite_SetGlowGain($iFrame, $CFG_CHARGEBALL_GLOW_GAIN)   ; GlowFilter(color,1,4,4,1)

	Local $bLarge, $fRot, $fHaloScale, $fAlpha, $fDr, $fDs, $iP
	For $i = 0 To $CFG_CHARGEBALL_COUNT - 1
		$bLarge = ($i <= $CFG_CHARGEBALL_LARGE_LAST)

		; La rotation est tiree dans TOUS les cas ; l'echelle et l'alpha seulement pour les
		; petits (cf. le pave). L'ordre des quatre lignes suit celui du Haxe.
		$fRot = Random(0, 360)                     ; p.rotation = rnd(0,360), en DEGRES
		If $bLarge Then
			$fHaloScale = $CFG_CHARGEBALL_LARGE_SCALE
			$fAlpha = $CFG_CHARGEBALL_LARGE_ALPHA
			$fDs = $CFG_CHARGEBALL_LARGE_DS
		Else
			$fHaloScale = Random($CFG_CHARGEBALL_SMALL_SCALE_MIN, $CFG_CHARGEBALL_SMALL_SCALE_MAX)
			$fAlpha = Random($CFG_CHARGEBALL_SMALL_ALPHA_MIN, $CFG_CHARGEBALL_SMALL_ALPHA_MAX)
			$fDs = $CFG_CHARGEBALL_SMALL_DS
		EndIf
		$fHaloScale *= $fScale                     ; scale * (large ? 1.3 : rnd(0.6,0.8))
		$fDr = Utils_Rnd($CFG_CHARGEBALL_DR_MIN, $CFG_CHARGEBALL_DR_MAX, True)

		$iP = Particle_Spawn($fX, $fY, _
				0, 0, _                            ; reset() met dx et dy a 0
				0, 0, _                            ; boxW / boxH ignores : c'est un sprite
				$fFrames, $iSlot, _                ; life = frames, impose par l'appelant
				$fAlpha, 0, 1, _
				1, 1, _                            ; frictions : reset() met 1
				$fRot * $UTIL_DEG_TO_RAD, _        ; p.rotation, convertie A L'APPEL
				$fDr * $UTIL_DEG_TO_RAD, _         ; dr, degres par frame -> radians
				0, 0, 0)                           ; ni delai ni gravite
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetSprite($iP, $iFrame)
		Particle_SetScale($iP, $fDs, $fDs, $PSCALE_LINEAR, $fHaloScale, $fHaloScale)
	Next
EndFunc   ;==>Fx_ChargeBall

; =====================================================================================
;  EMETTEUR : Fx.slices(i, n, color)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2026](Fx.hx#L2026)) : le Haxe
;  complet et le detail de son angle accumule sont dans le pave SLICES d'Utils.au3.
;
;  L'ANGLE S'ACCUMULE, IL N'EST PAS RETIRE A CHAQUE TOUR : `a` part d'un tirage unique avant
;  la boucle et avance de rnd(0.5,2) radians a chaque iteration. Les entailles balayent donc
;  un eventail qui tourne toujours dans le meme sens. C'est le seul effet porte dont un
;  tirage se CUMULE d'une particule a l'autre.
;
;  LE DEPLACEMENT EST PERPENDICULAIRE A L'ENTAILLE (a + 1.6, soit un quart de tour) :
;  chaque entaille glisse de cote, jamais dans le sens de sa longueur.
;
;  L'ONSTART EST INSCRIT AU DELAYER, comme celui de multiHits : son instant est connu ici
;  (delay = i*1.5 + rnd(0,1.5)), et ses deux tirages sont donc consommes a l'emission. C'est
;  le septieme hook de Fx.hx porte sans un seul Call().
;
;  LA FRAME "hit" 0 EST LA SEULE DU PORTAGE : les quatre autres effets a sprite d'impact
;  tirent la frame 1. Sa table de variantes est cuite au demarrage sur toute la plage -
;  l'echelle part de rnd(0.8,2) et descend a 0.4 sous ds = -0.04.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `i:Iso` devient (x, y) : le source lit i.getHead(), l'appelant fournit donc la TETE.
;   - `n` n'a pas de defaut cote Haxe : la valeur de demo est dans $CFG_SLICES_COUNT.
;   - `color` reste un parametre et suit la touche num +. Seul son halo est lu.
; =====================================================================================
Func Fx_Slices($fX, $fY, $iCount = $CFG_SLICES_COUNT, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_SLICES)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; getSprite("hit",0) : la SEULE frame 0 du portage.
	Local $iFrame = Sprite_GetFrame($SPR_GROUP_HIT, 0)
	Sprite_SetGlowGain($iFrame, $CFG_SLICES_GLOW_GAIN)   ; GlowFilter(color,1,8,8,3)

	; var a = rnd(0, 6.28) : UN SEUL tirage, avant la boucle. Il avance ensuite.
	Local $fA = Random(0, $UTIL_TWO_PI)

	Local $fPx, $fPy, $fAlpha, $fDr, $fDelay, $fScale, $fMoveA, $fFlashAlpha, $fFlashMs, $iP
	For $i = 0 To $iCount - 1
		; Ordre des tirages recopie ligne a ligne : position, alpha, dr, delai, echelle,
		; puis les deux tirages de l'onStart (cf. le pave), puis l'avance de l'angle.
		$fPx = $fX + Utils_Rnd(0, $CFG_SLICES_SPREAD_X, True)
		$fPy = $fY + Utils_Rnd(0, $CFG_SLICES_SPREAD_Y, True) + $CFG_SLICES_OFFSET_Y
		$fAlpha = Random($CFG_SLICES_ALPHA_MIN, $CFG_SLICES_ALPHA_MAX)
		$fDr = Random(0, $CFG_SLICES_DR_MAX)       ; dr, en degres par frame
		$fDelay = $i * $CFG_SLICES_DELAY_STEP + Random(0, $CFG_SLICES_DELAY_RND)
		$fScale = Random($CFG_SLICES_SCALE_MIN, $CFG_SLICES_SCALE_MAX)
		$fFlashAlpha = Random($CFG_SLICES_FLASH_MIN, $CFG_SLICES_FLASH_MAX)
		$fFlashMs = Random($CFG_SLICES_FLASH_MS_MIN, $CFG_SLICES_FLASH_MS_MAX)

		; a + 1.6 : le quart de tour du deplacement, PAS l'orientation du sprite.
		$fMoveA = $fA + $CFG_SLICES_PERP

		$iP = Particle_Spawn($fPx, $fPy, _
				Cos($fMoveA) * $CFG_SLICES_SPEED, _
				Sin($fMoveA) * $CFG_SLICES_SPEED, _
				0, 0, _                            ; boxW / boxH ignores : c'est un sprite
				0, _                               ; p.life = 0 : que le fondu
				$iSlot, _
				$fAlpha, 0, 1, _                   ; p.alpha = rnd(0.7,1), sans da
				1, 1, _                            ; frictions : reset() met 1
				$fA, _                             ; rotation = deg(a) : l'angle LUI-MEME
				$fDr * $UTIL_DEG_TO_RAD, _         ; dr, degres par frame -> radians
				$fDelay, _
				0, 0)                              ; ni gx ni gy
		If $iP >= 0 Then
			Particle_SetSprite($iP, $iFrame)
			Particle_SetScale($iP, $CFG_SLICES_DS, $CFG_SLICES_DS, $PSCALE_LINEAR, _
					$fScale, $fScale)
			; p.onStart = flashBang(...) : inscrit au delayer, en FRAMES, sur le meme delai.
			Delayer_AddFrames($DLY_FLASHBANG, -1, $fDelay, $fFlashAlpha, $fFlashMs)
		EndIf

		; a += rnd(0.5, 2) : L'ACCUMULATION, apres le register du source.
		$fA += Random($CFG_SLICES_ANGLE_MIN, $CFG_SLICES_ANGLE_MAX)
	Next
EndFunc   ;==>Fx_Slices

; =====================================================================================
;  EMETTEUR : Fx.bomb(x, y)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:2070](Fx.hx#L2070)) : le Haxe
;  complet des deux vagues est recopie dans le pave BOMB d'Utils.au3.
;
;  UN SEUL drawCircle PAR PARTICULE, ET C'EST TOUT LE SUJET. bomb figurait dans la famille
;  des "grappes" de fumee par erreur ; il ne demande que la brique circles telle qu'elle est
;  ecrite, comme smokeNova avant lui.
;
;  DEUX VAGUES QUI NE SE MELANGENT PAS : dix petits disques (rayon 2 a 4) projetes jusqu'a
;  8 px/frame et freines au hasard entre 0.80 et 0.90, puis six gros (rayon 5 a 10) qui ne
;  partent qu'a 2 px/frame et vivent deux fois plus longtemps. Les premiers font la gerbe,
;  les seconds le coeur - et les deux retrecissent, a des vitesses differentes.
;
;  AUCUN reset(), DONC AUCUNE GRAVITE : c'est le AUTO_RESET_SETTINGS du constructeur qui la
;  met a zero (PORTAGE-FX §4). Les disques flottent et s'eteignent sur place.
;
;  Differences de SIGNATURE avec le Haxe : aucune. (x, y) sont deja des pixels ecran, et
;  l'effet n'a ni `col` ni `n`. La touche num + ne le repeint donc pas - ses deux couleurs
;  sont cablees, d'ou la variante $PAL_VAR_BOMB_DISC.
; =====================================================================================
Func Fx_Bomb($fX, $fY)
	Local $iSlot = Engine_ResolveSlot(-1, $PAL_VAR_BOMB_DISC)  ; coeur blanc, halo orange
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $fPx, $fPy, $fR, $fDx, $fDy, $fFrict, $fLife, $iP

	; --- 1. Les dix petits disques ----------------------------------------------------
	For $i = 0 To $CFG_BOMB_SMALL_COUNT - 1
		; Ordre des tirages recopie ligne a ligne : position, rayon, vitesses (SEPAREMENT
		; sur les deux axes, ce n'est pas un angle), friction, vie.
		$fPx = $fX + Utils_Rnd(0, $CFG_BOMB_JITTER, True)
		$fPy = $fY + Utils_Rnd(0, $CFG_BOMB_JITTER, True)
		$fR = Random($CFG_BOMB_SMALL_R_MIN, $CFG_BOMB_SMALL_R_MAX)
		$fDx = Utils_Rnd($CFG_BOMB_SMALL_SPEED_MIN, $CFG_BOMB_SMALL_SPEED_MAX, True)
		$fDy = Utils_Rnd($CFG_BOMB_SMALL_SPEED_MIN, $CFG_BOMB_SMALL_SPEED_MAX, True)
		$fFrict = Random($CFG_BOMB_SMALL_FRICT_MIN, $CFG_BOMB_SMALL_FRICT_MAX)
		$fLife = Random($CFG_BOMB_SMALL_LIFE_MIN, $CFG_BOMB_SMALL_LIFE_MAX)

		$iP = Particle_Spawn($fPx, $fPy, _
				$fDx, $fDy, _
				0, 0, _                            ; boxW / boxH ignores : c'est un disque
				$fLife, $iSlot, _
				1, 0, 1, _                         ; alpha = 1, drawCircle sans alpha
				$fFrict, $fFrict, _
				0, 0, 0, _                         ; ni rotation, ni dr, ni delai
				0, 0)                              ; ni gx ni gy : pas de reset(), donc 0
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetCircle($iP, $fR, $PCIRCLE_FILL)
		Particle_SetScale($iP, $CFG_BOMB_SMALL_DS, $CFG_BOMB_SMALL_DS)
		Particle_SetGlow($iP)                      ; GlowFilter(0xFFAC00, 1, 4,4, 3)
	Next

	; --- 2. Les six gros disques ------------------------------------------------------
	For $i = 0 To $CFG_BOMB_BIG_COUNT - 1
		$fPx = $fX + Utils_Rnd(0, $CFG_BOMB_JITTER, True)
		$fPy = $fY + Utils_Rnd(0, $CFG_BOMB_JITTER, True)
		$fR = Random($CFG_BOMB_BIG_R_MIN, $CFG_BOMB_BIG_R_MAX)
		$fDx = Utils_Rnd($CFG_BOMB_BIG_SPEED_MIN, $CFG_BOMB_BIG_SPEED_MAX, True)
		$fDy = Utils_Rnd($CFG_BOMB_BIG_SPEED_MIN, $CFG_BOMB_BIG_SPEED_MAX, True)
		; La friction de cette vague est FIXE : le source ne la tire que pour la premiere.
		$fLife = Random($CFG_BOMB_BIG_LIFE_MIN, $CFG_BOMB_BIG_LIFE_MAX)

		$iP = Particle_Spawn($fPx, $fPy, _
				$fDx, $fDy, _
				0, 0, _
				$fLife, $iSlot, _
				1, 0, 1, _
				$CFG_BOMB_BIG_FRICT, $CFG_BOMB_BIG_FRICT, _
				0, 0, 0, _
				0, 0)
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetCircle($iP, $fR, $PCIRCLE_FILL)
		Particle_SetScale($iP, $CFG_BOMB_BIG_DS, $CFG_BOMB_BIG_DS)
		Particle_SetGlow($iP)                      ; GlowFilter(0xFFAC00, 1, 8,8, 3)
	Next
EndFunc   ;==>Fx_Bomb

; =====================================================================================
;  EMETTEUR : Fx.airWaveVertical(iso)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:356](Fx.hx#L356)) : le Haxe
;  complet est recopie dans le pave AIRWAVE VERTICAL d'Utils.au3.
;
;  LE JUMEAU RETOURNE DE airWave. Memes dix traits, meme plage d'alpha, meme friction de
;  0.80, meme absence de gravite - mais la boite est DEBOUT (1 x irnd(5,10) au lieu de
;  8+irnd(0,10) x 1), il n'y a aucune rotation a calculer, et la friction n'est posee que
;  sur Y. Aucune brique moteur : c'est le dernier effet du lot a n'en demander aucune.
;
;  LE - rnd(0,5) DE L'ORDONNEE N'A PAS DE SIGNE ALEATOIRE, contrairement au rnd(0,4,true)
;  de l'abscisse : les traits naissent TOUJOURS au-dessus du point d'ancrage.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y), comme pour airWave : le moteur n'a pas de scene isometrique.
;     Les decalages +2 et +24 du source sont conserves ici pour que le meme point
;     d'ancrage donne le meme resultat.
;   - `col` n'existe pas dans le Haxe (drawBox est cable sur 0xFFFFFF et le BlurFilter n'a
;     pas de teinte) : le defaut -1 suit la couleur courante du moteur, comme airWave.
; =====================================================================================
Func Fx_AirWaveVertical($fX, $fY, $iColor = -1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_AIRWAVEV)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; iso.sprite.x + 2 et iso.sprite.y + 24 : constants pour tout le lot.
	Local $fBaseX = $fX + $CFG_AIRWAVEV_OFFSET_X
	Local $fBaseY = $fY + $CFG_AIRWAVEV_OFFSET_Y

	Local $fPx, $fPy, $fBoxH, $fFillAlpha, $fSpeed, $fLife
	For $i = 0 To $CFG_AIRWAVEV_COUNT - 1
		; Ordre des tirages recopie ligne a ligne : position, hauteur de boite, alpha du
		; remplissage, vitesse, duree de vie.
		$fPx = $fBaseX + Utils_Rnd(0, $CFG_AIRWAVEV_SPREAD_X, True)          ; rnd(0,4,true)
		$fPy = $fBaseY - Random(0, $CFG_AIRWAVEV_RISE_Y)                     ; - rnd(0,5)
		$fBoxH = Random($CFG_AIRWAVEV_SIZE_MIN, $CFG_AIRWAVEV_SIZE_MAX, 1)   ; irnd(5,10)
		$fFillAlpha = Random($CFG_AIRWAVEV_ALPHA_MIN, $CFG_AIRWAVEV_ALPHA_MAX)
		$fSpeed = Random($CFG_AIRWAVEV_SPEED_MIN, $CFG_AIRWAVEV_SPEED_MAX)   ; rnd(5,10)
		$fLife = Random($CFG_AIRWAVEV_LIFE_MIN, $CFG_AIRWAVEV_LIFE_MAX, 1)   ; irnd(0,10)

		Particle_Spawn( _
				$fPx, _
				$fPy, _
				0, _                                   ; dx : aucun, le trait monte tout droit
				-$fSpeed, _                            ; dy = -rnd(5,10)
				$CFG_AIRWAVEV_BOX_WIDTH, _             ; drawBox largeur 1
				$fBoxH, _                              ; drawBox hauteur irnd(5,10)
				$fLife, _
				$iSlot, _
				1, _                                   ; alpha : reset() le laisse a 1
				0, _                                   ; da : aucun fondu entrant
				$fFillAlpha, _                         ; alpha du drawBox
				1, _                                   ; frictX : reset() met 1, le source n'y touche pas
				$CFG_AIRWAVEV_FRICTION_Y)              ; frictY = 0.80
	Next
EndFunc   ;==>Fx_AirWaveVertical

; Brouillon de grappe : les trois tirages par satellite sont faits AVANT le spawn, parce
; que le source les place avant ceux de dr, des vitesses et de la vie. L'index de particule
; n'existe donc pas encore quand ils tombent, et il faut bien les garder quelque part.
;
; Un tableau de MODULE et non un Local dans l'emetteur : trente particules par appel de
; Fx_Smoke, trois emetteurs, et une allocation de tableau AutoIt par particule pour douze
; flottants qui vivent le temps de deux lignes. Les emetteurs ne sont pas la boucle chaude,
; mais ils ne sont pas non plus un endroit ou allouer sans raison.
Global $g_afSmokeSat[$CFG_CIRCLE_SAT_MAX * 3]      ; lx, ly, rayon entrelaces

; Tire la GRAPPE de disques decentres d'une particule de fumee, commune a smokeBomb, smoke
; et groundSmoke (cf. le pave "LA GRAPPE DE FUMEE" d'Utils.au3) :
;
;      for(j in 0...irnd(1,4)) {
;          p.graphics.endFill();
;          p.graphics.beginFill(col, alpha);
;          p.graphics.drawCircle(rnd(2,3,true), rnd(2,3,true), rnd(2,3));
;      }
;
; Les trois tirages sont identiques dans les trois effets et se font dans l'ordre des
; arguments de drawCircle : decalage X, decalage Y, rayon. Seuls le NOMBRE de satellites et
; le facteur d'alpha changent d'un effet a l'autre, et le compte est tire par l'APPELANT -
; le source le tire dans l'en-tete de sa boucle, il faut pouvoir le placer au bon rang.
Func Fx_SmokeDrawCluster($iSatCount)
	Local $iAt = 0
	For $j = 0 To $iSatCount - 1
		$g_afSmokeSat[$iAt] = Utils_Rnd($CFG_SMOKE_SAT_OFF_MIN, $CFG_SMOKE_SAT_OFF_MAX, True)
		$g_afSmokeSat[$iAt + 1] = Utils_Rnd($CFG_SMOKE_SAT_OFF_MIN, $CFG_SMOKE_SAT_OFF_MAX, True)
		$g_afSmokeSat[$iAt + 2] = Random($CFG_SMOKE_SAT_R_MIN, $CFG_SMOKE_SAT_R_MAX)
		$iAt += 3
	Next
EndFunc   ;==>Fx_SmokeDrawCluster

; Reporte sur la particule $iP la grappe que Fx_SmokeDrawCluster vient de tirer. A appeler
; juste apres Particle_SetCircle(), qui pose le disque centre.
Func Fx_SmokeApplyCluster($iP, $iSatCount, $fAlphaFactor = 1)
	If $iP < 0 Then Return
	Local $iAt = 0
	For $j = 0 To $iSatCount - 1
		Particle_SetCircleSat($iP, $j, $g_afSmokeSat[$iAt], $g_afSmokeSat[$iAt + 1], _
				$g_afSmokeSat[$iAt + 2], $fAlphaFactor)
		$iAt += 3
	Next
EndFunc   ;==>Fx_SmokeApplyCluster

; =====================================================================================
;  EMETTEUR : Fx.smokeBomb(iso, col, offsetY)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:926](Fx.hx#L926)) : le Haxe
;  complet est recopie dans le pave SMOKE BOMB d'Utils.au3.
;
;  PREMIER DES TROIS EFFETS A GRAPPE, ET DONC PREMIER CLIENT DE LA FORME 2 DE `circles`
;  (BRIQUES-BLOQUANTES.md §4). Chaque particule est un amas de 2 a 5 disques : un centre de
;  rayon 6, puis irnd(1,4) satellites de rayon 2 a 3 decales de 2 a 3 px. C'est cet amas
;  qui fait la silhouette irreguliere de la fumee.
;
;  LE SEUL DES TROIS QUI SE DISPERSE DANS TOUTES LES DIRECTIONS : dx et dy sont tires avec
;  un signe aleatoire, chacun de son cote. smoke monte, groundSmoke s'ouvre en anneau.
;
;  AUCUN reset(), DONC AUCUNE GRAVITE - le AUTO_RESET_SETTINGS du constructeur s'en charge
;  (PORTAGE-FX §4). smokeBomb figurait justement parmi les huit effets qu'on croyait
;  heriter d'une gravite aleatoire.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso.getBodyCenter()` devient (x, y) : l'appelant fournit deja le centre du corps.
;   - `offsetY` est conserve tel quel, il ne depend pas de la scene.
;   - le `front()` n'a pas d'equivalent : le moteur n'a pas de calques.
; =====================================================================================
Func Fx_SmokeBomb($fX, $fY, $iColor = -1, $fOffsetY = 0)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_SMOKEBOMB)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $fPx, $fPy, $fFillAlpha, $iSat, $fDr, $fDx, $fDy, $fLife, $iP
	For $i = 0 To $CFG_SMOKEBOMB_COUNT - 1
		; Ordre des tirages recopie ligne a ligne : position, alpha du remplissage, nombre
		; de satellites (l'en-tete de la boucle interne, donc AVANT dr), la grappe
		; elle-meme, puis dr, les deux vitesses et la vie. Tous tombent AVANT le spawn -
		; c'est la seule facon de garder l'ordre du source, la grappe en consommant trois
		; par satellite.
		$fPx = $fX + Utils_Rnd(0, $CFG_SMOKEBOMB_SPREAD_X, True)    ; rnd(0,8,true)
		$fPy = $fY + Utils_Rnd(0, $CFG_SMOKEBOMB_SPREAD_Y, True) + $fOffsetY
		$fFillAlpha = Random($CFG_SMOKEBOMB_ALPHA_MIN, $CFG_SMOKEBOMB_ALPHA_MAX)
		$iSat = Random($CFG_SMOKEBOMB_SAT_MIN, $CFG_SMOKEBOMB_SAT_MAX, 1)  ; irnd(1,4)
		Fx_SmokeDrawCluster($iSat)
		$fDr = Utils_Rnd($CFG_SMOKEBOMB_DR_MIN, $CFG_SMOKEBOMB_DR_MAX, True)
		$fDx = Utils_Rnd($CFG_SMOKEBOMB_SPEED_MIN, $CFG_SMOKEBOMB_SPEED_MAX, True)
		$fDy = Utils_Rnd($CFG_SMOKEBOMB_SPEED_MIN, $CFG_SMOKEBOMB_SPEED_MAX, True)
		$fLife = Random($CFG_SMOKEBOMB_LIFE_MIN, $CFG_SMOKEBOMB_LIFE_MAX)

		$iP = Particle_Spawn($fPx, $fPy, _
				$fDx, $fDy, _                      ; rnd(0.6,1.5,true), tires SEPAREMENT
				0, 0, _                            ; boxW / boxH ignores : c'est une grappe
				$fLife, $iSlot, _
				1, 0, $fFillAlpha, _               ; alpha = 1, remplissage rnd(0.4,0.8)
				$CFG_SMOKEBOMB_FRICTION, $CFG_SMOKEBOMB_FRICTION, _
				0, _                               ; aucune rotation de depart
				$fDr * $UTIL_DEG_TO_RAD, _         ; dr, degres par frame -> radians
				0, _                               ; aucun delai
				0, 0)                              ; ni gx ni gy : pas de reset(), donc 0
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetCircle($iP, $CFG_SMOKEBOMB_CORE_R, $PCIRCLE_FILL)
		Fx_SmokeApplyCluster($iP, $iSat)
	Next
EndFunc   ;==>Fx_SmokeBomb

; =====================================================================================
;  EMETTEUR : Fx.smoke(iso, col, scale, xOffset)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:952](Fx.hx#L952)) : le Haxe
;  complet est recopie dans le pave SMOKE d'Utils.au3.
;
;  L'EFFET LE PLUS LONG DU PORTAGE : irnd(40,64) frames de vie, plus un delai qui monte a
;  i*0.5 + 10. Une colonne de fumee tient ~3 s a l'ecran avec ses trente bouffees presque
;  tout du long.
;
;  gx = 0.01 EST UNE DERIVE JAMAIS AMORTIE : frictX reste a 1, la bouffee part donc
;  lentement mais indefiniment vers la droite - la mecanique d'illuminate.
;
;  L'ECHELLE EST STATIQUE ET N'EST POSEE QUE SI ELLE DIFFERE DE 1. Le source pose
;  scaleX = scaleY = scale sans aucun increment ; le moteur sait le faire (c'est le disque
;  au sol de done), mais allumer le drapeau d'echelle animee pour multiplier par 1 ferait
;  payer deux multiplications a toutes les particules du pool pour rien. Elle multiplie le
;  rayon du disque centre ET les decalages des satellites, ce qu'un rayon corrige a
;  l'emission n'aurait pas fait.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le +28 de `iso.sprite.y+28` est conserve ici.
;   - `xOffset` et `scale` sont conserves tels quels.
;   - le `front()` n'a pas d'equivalent : pas de calques.
; =====================================================================================
Func Fx_Smoke($fX, $fY, $iColor = -1, $fScale = 1, $fOffX = 0)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_SMOKE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; iso.sprite.x + xOffset et iso.sprite.y + 28 : constants pour tout le lot.
	Local $fBaseX = $fX + $fOffX
	Local $fBaseY = $fY + $CFG_SMOKE_OFFSET_Y

	Local $fPy, $fFillAlpha, $iSat, $fDr, $fDx, $fDy, $fDelay, $fLife, $iP
	For $i = 0 To $CFG_SMOKE_COUNT - 1
		; Ordre des tirages recopie ligne a ligne : ordonnee, alpha du remplissage, nombre
		; de satellites, la grappe, puis dr, derive, vitesse, delai et vie. L'abscisse ne
		; consomme aucun tirage - le source la pose sans alea.
		$fPy = $fBaseY - Random(0, $CFG_SMOKE_RISE_Y)               ; - rnd(0,3)
		$fFillAlpha = Random($CFG_SMOKE_ALPHA_MIN, $CFG_SMOKE_ALPHA_MAX)
		$iSat = Random($CFG_SMOKE_SAT_MIN, $CFG_SMOKE_SAT_MAX, 1)   ; irnd(1,4)
		Fx_SmokeDrawCluster($iSat)
		$fDr = Utils_Rnd($CFG_SMOKE_DR_MIN, $CFG_SMOKE_DR_MAX, True)
		$fDx = Utils_Rnd($CFG_SMOKE_DRIFT_MIN, $CFG_SMOKE_DRIFT_MAX, True)
		$fDy = Random($CFG_SMOKE_SPEED_MIN, $CFG_SMOKE_SPEED_MAX)   ; dy = -rnd(0.6,1.5)
		$fDelay = $i * $CFG_SMOKE_DELAY_STEP + Random(0, $CFG_SMOKE_DELAY_RND)
		$fLife = Random($CFG_SMOKE_LIFE_MIN, $CFG_SMOKE_LIFE_MAX, 1) ; irnd(40,64)

		$iP = Particle_Spawn($fBaseX, $fPy, _
				$fDx, _                            ; rnd(0.05,0.2,true)
				-$fDy, _                           ; TOUJOURS vers le haut
				0, 0, _                            ; boxW / boxH ignores : c'est une grappe
				$fLife, $iSlot, _
				0, $CFG_SMOKE_DA, $fFillAlpha, _   ; p.alpha = 0, da = 0.05
				1, $CFG_SMOKE_FRICTION_Y, _        ; frictX = 1 (reset), frictY = 0.97
				0, _                               ; aucune rotation de depart
				$fDr * $UTIL_DEG_TO_RAD, _         ; dr, degres par frame -> radians
				$fDelay, _                         ; delay = i*0.5 + rnd(0,10)
				$CFG_SMOKE_GX, 0)                  ; gx = 0.01, gy = 0 (reset)
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetCircle($iP, $CFG_SMOKE_CORE_R, $PCIRCLE_FILL)
		Fx_SmokeApplyCluster($iP, $iSat)

		; scaleX = scaleY = scale : une echelle STATIQUE, sans increment. Cf. le pave.
		If $fScale <> 1 Then _
				Particle_SetScale($iP, 0, 0, $PSCALE_LINEAR, $fScale, $fScale)
	Next
EndFunc   ;==>Fx_Smoke

; =====================================================================================
;  EMETTEUR : Fx.groundSmoke(iso, col, scale)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:983](Fx.hx#L983)) : le Haxe
;  complet est recopie dans le pave GROUND SMOKE d'Utils.au3.
;
;  L'ANGLE SERT DEUX FOIS, ET C'EST TOUT L'EFFET : il place la bouffee sur une ellipse
;  autour du point d'ancrage, PUIS il oriente son deplacement (moveAng) dans la meme
;  direction. Chaque bouffee part donc du centre vers l'exterieur, d'ou l'anneau qui
;  s'ouvre. Le dy *= 0.5 qui suit ecrase la moitie de la composante verticale : c'est la
;  perspective isometrique, comme le rnd(0,5) contre le rnd(0,3) du placement.
;
;  LE SEUL EFFET A DEUX ALPHAS DE REMPLISSAGE DANS LA MEME PARTICULE : son disque centre
;  est a `alpha`, ses satellites a `alpha*0.8`. C'est pour lui que la grappe porte un
;  quatrieme flottant par satellite.
;
;  gy NEGATIF ET MINUSCULE (-rnd(0, 0.005)) : la fumee monte imperceptiblement au lieu de
;  retomber. Le seul gy negatif du portage.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `iso` devient (x, y) : le +24 de `iso.sprite.y+24` est conserve ici.
;   - `iso.sprite.scaleX` vaut +1 ou -1 dans le jeu (l'ORIENTATION du personnage) : il
;     devient le parametre de signe $iFacing, faute de scene isometrique.
;   - `scale` est conserve tel quel, avec le meme traitement que chez smoke.
;   - le `back()` n'a pas d'equivalent : pas de calques.
; =====================================================================================
Func Fx_GroundSmoke($fX, $fY, $iColor = -1, $fScale = 1, $iFacing = 1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_GROUNDSMOKE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; iso.sprite.x + iso.sprite.scaleX*6 et iso.sprite.y + 24.
	Local $fBaseX = $fX + $iFacing * $CFG_GROUNDSMOKE_OFFSET_X
	Local $fBaseY = $fY + $CFG_GROUNDSMOKE_OFFSET_Y

	Local $fA, $fCos, $fSin, $fPx, $fPy, $fFillAlpha, $iSat
	Local $fGy, $fDr, $fSpeed, $fDelay, $fLife, $iP
	For $i = 0 To $CFG_GROUNDSMOKE_COUNT - 1
		; Ordre des tirages recopie ligne a ligne : l'angle, les deux rayons de placement,
		; l'alpha du remplissage, le nombre de satellites, la grappe, puis gy, dr, la
		; vitesse de moveAng, le delai et la vie.
		$fA = Random(0, $UTIL_TWO_PI)              ; rnd(0, 2*3.1416)
		$fCos = Cos($fA)
		$fSin = Sin($fA)
		$fPx = $fBaseX + $fCos * Random(0, $CFG_GROUNDSMOKE_RING_X)
		$fPy = $fBaseY + $fSin * Random(0, $CFG_GROUNDSMOKE_RING_Y)
		$fFillAlpha = Random($CFG_GROUNDSMOKE_ALPHA_MIN, $CFG_GROUNDSMOKE_ALPHA_MAX)
		$iSat = Random($CFG_GROUNDSMOKE_SAT_MIN, $CFG_GROUNDSMOKE_SAT_MAX, 1)  ; irnd(2,4)
		Fx_SmokeDrawCluster($iSat)
		$fGy = Random(0, $CFG_GROUNDSMOKE_GY_MAX)  ; gy = -rnd(0, 0.005)
		$fDr = Utils_Rnd($CFG_GROUNDSMOKE_DR_MIN, $CFG_GROUNDSMOKE_DR_MAX, True)
		$fSpeed = Random($CFG_GROUNDSMOKE_SPEED_MIN, $CFG_GROUNDSMOKE_SPEED_MAX)
		$fDelay = $i + Random(0, $CFG_GROUNDSMOKE_DELAY_RND)
		$fLife = Random($CFG_GROUNDSMOKE_LIFE_MIN, $CFG_GROUNDSMOKE_LIFE_MAX, 1)

		$iP = Particle_Spawn($fPx, $fPy, _
				$fCos * $fSpeed, _                 ; moveAng(a, rnd(0.65,0.7))
				$fSin * $fSpeed * $CFG_GROUNDSMOKE_ISO_Y, _   ; ... puis dy *= 0.5
				0, 0, _                            ; boxW / boxH ignores : c'est une grappe
				$fLife, $iSlot, _
				0, $CFG_GROUNDSMOKE_DA, $fFillAlpha, _  ; p.alpha = 0, da = 0.05
				1, 1, _                            ; frictions : reset() met 1
				0, _                               ; aucune rotation de depart
				$fDr * $UTIL_DEG_TO_RAD, _         ; dr, degres par frame -> radians
				$fDelay, _                         ; delay = i + rnd(0,15)
				0, _                               ; gx = 0 (reset)
				-$fGy)                             ; gy NEGATIF : vers le haut
		If $iP < 0 Then ExitLoop                   ; pool plein : rien a decorer

		Particle_SetCircle($iP, $CFG_GROUNDSMOKE_CORE_R, $PCIRCLE_FILL)
		Fx_SmokeApplyCluster($iP, $iSat, $CFG_GROUNDSMOKE_SAT_ALPHA)  ; satellites a alpha*0.8

		; ds = -0.005, sur l'echelle de depart `scale`. Ici l'echelle est TOUJOURS animee,
		; contrairement a smoke : l'increment n'est pas nul.
		Particle_SetScale($iP, $CFG_GROUNDSMOKE_DS, $CFG_GROUNDSMOKE_DS, _
				$PSCALE_LINEAR, $fScale, $fScale)
	Next
EndFunc   ;==>Fx_GroundSmoke

; =====================================================================================
;  EMETTEUR : Fx.nova(pt, col, sizeRatio, blend)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1175](Fx.hx#L1175)) : le Haxe
;  complet est recopie dans le pave NOVA d'Utils.au3.
;
;  UNE SEULE PARTICULE, ET SON onUpdate TOMBE EN DEUX MORCEAUX SANS UN SEUL Call() :
;   - `ds *= 0.90` devient $PSCALE_DAMPED, un champ d'amortissement d'increment - ce que
;     BRIQUES-BLOQUANTES.md §3 annoncait mot pour mot ;
;   - `if( alpha<=0 ) life = 0` devient une VIE CALCULEE A L'EMISSION, le precedent de orb :
;     alpha part de 1 et perd 0.05 par frame, il atteint zero en exactement 20 frames.
;     Le life = 999 du source n'est pas une duree, c'est un "jamais par la vie".
;
;  L'ECHELLE DE DEPART EST ANISOTROPE ET L'INCREMENT AUSSI. Flash dessine une ellipse
;  w x w*0.5 a echelle 1 et ds ajoute la meme chose aux deux axes ; ici le rayon est unique
;  et l'aplatissement est porte par scaleY = 0.5, l'increment de Y doit donc valoir la
;  MOITIE de celui de X pour que le rapport 2:1 tienne toute la vie.
;
;  LA BRIQUE `gradient`, ET ELLE N'A RIEN COUTE DANS LA BOUCLE CHAUDE : le degrade radial
;  a trois arrets est une valeur de plus du discriminant de cercle
;  ($PCIRCLE_RING_GRADIENT), rendue en rampe d'ellipses concentriques. Cf. le pave
;  "LISTE DE CERCLES" de Renderer.au3 pour les deux ecarts de fidelite assumes.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `pt:Point` devient (x, y).
;   - `blend` disparait : le moteur ne compose qu'en additif (PORTAGE-FX §5).
;   - `sizeRatio` est conserve tel quel.
;   - le `back()` n'a pas d'equivalent : pas de calques.
; =====================================================================================
Func Fx_Nova($fX, $fY, $iColor = -1, $fSizeRatio = 1)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SURPRISE, $FX_COL_NOVA)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; w = 7*sizeRatio ; l'ellipse fait w x w*0.5, donc rx = w/2 et ry = rx/2.
	Local $fW = $CFG_NOVA_WIDTH * $fSizeRatio
	Local $fRadius = $fW * 0.5

	Local $iP = Particle_Spawn($fX, $fY, _
			0, 0, _                                ; aucun mouvement : reset() et rien d'autre
			0, 0, _                                ; boxW / boxH ignores : c'est une ellipse
			$CFG_NOVA_LIFE, _                      ; DEDUIT de da (cf. le pave)
			$iSlot, _
			1, $CFG_NOVA_DA, $CFG_NOVA_FILL_ALPHA, _   ; alpha 1 -> 0, remplissage 0.8
			1, 1, _                                ; frictions : reset() met 1
			0, 0, _                                ; ni rotation ni dr
			$CFG_NOVA_DELAY, _                     ; delay = 5
			0, 0)                                  ; ni gx ni gy
	If $iP < 0 Then Return                         ; pool plein

	Particle_SetCircle($iP, $fRadius, $PCIRCLE_RING_GRADIENT)
	Particle_SetScale($iP, $CFG_NOVA_DS, $CFG_NOVA_DS * $CFG_NOVA_FLATTEN, _
			$PSCALE_DAMPED, 1, $CFG_NOVA_FLATTEN, $CFG_NOVA_DS_DAMP)
EndFunc   ;==>Fx_Nova

; =====================================================================================
;  EMETTEUR : Fx.hit(x, y, col, alpha, randPos)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1494](Fx.hx#L1494)) : le Haxe
;  complet est recopie dans le pave HIT d'Utils.au3.
;
;  DEUX A SIX FRAMES DE VIE : l'effet le plus court du portage. Un anneau de 2 px qui
;  grossit d'un sixieme par frame en ralentissant, et qui a disparu avant qu'on l'ait vu.
;
;  SON onUpdate TOMBE EN DEUX MORCEAUX, ET LE SECOND NE COUTE RIEN :
;   - `ds *= 0.95` devient $PSCALE_DAMPED, le meme champ que celui de nova ;
;   - `dr *= 0.85` N'EST PAS PORTE PARCE QU'IL EST INOBSERVABLE. La particule est un anneau
;     isotrope centre sur elle-meme sous une echelle isotrope : la tourner est l'identite.
;     Le p.rotation = rnd(0,360) n'est pas pose non plus, pour la meme raison - et poser un
;     dr non nul couterait un Cos et un Sin par frame pour un resultat identique au pixel
;     pres. Aucun champ "friction de rotation" n'a donc ete ajoute au moteur.
;
;  APPELE PAR TOUTE LA FAMILLE PROJECTILE (projHoming, projLines, projDots, projHit), qui
;  n'est pas portee, et par dustCeil - ou l'appel est COMMENTE dans le source.
;
;  ECART ASSUME - LE BLEND HARDLIGHT, le seul usage de ce mode dans tout Fx.hx. Cf. le pave
;  HIT d'Utils.au3.
;
;  Differences de SIGNATURE avec le Haxe, et pourquoi :
;   - `col` (defaut 0xFF9F35) devient l'index de couleur du moteur : la touche num +
;     repeint donc l'anneau, ce que le Haxe ne fait pas.
;   - `alpha` et `randPos` sont conserves tels quels.
; =====================================================================================
Func Fx_Hit($fX, $fY, $iColor = -1, $fAlpha = 1, $bRandPos = False)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_HIT, $FX_COL_HIT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; setPos(x+rnd(0,4,true), y+rnd(0,4,true)) : les deux tirages n'ont lieu QUE si randPos.
	Local $fPx = $fX
	Local $fPy = $fY
	If $bRandPos Then
		$fPx = $fX + Utils_Rnd(0, $CFG_HIT_RAND_POS, True)
		$fPy = $fY + Utils_Rnd(0, $CFG_HIT_RAND_POS, True)
	EndIf

	; lineStyle(..., alpha*rnd(0.6,1)) puis life = rnd(2,6) : l'ordre du source.
	Local $fFillAlpha = $fAlpha * Random($CFG_HIT_ALPHA_MIN, $CFG_HIT_ALPHA_MAX)
	Local $fLife = Random($CFG_HIT_LIFE_MIN, $CFG_HIT_LIFE_MAX)

	Local $iP = Particle_Spawn($fPx, $fPy, _
			0, 0, _                                ; aucun mouvement : reset() et rien d'autre
			0, 0, _                                ; boxW / boxH ignores : c'est un anneau
			$fLife, $iSlot, _
			1, 0, $fFillAlpha, _                   ; alpha = 1, trait a alpha*rnd(0.6,1)
			1, 1, _                                ; frictions : reset() met 1
			0, 0, 0, _                             ; ni rotation ni dr : inobservables ici
			0, 0)                                  ; ni gx ni gy
	If $iP < 0 Then Return                         ; pool plein

	Particle_SetCircle($iP, $CFG_HIT_RADIUS, $PCIRCLE_STROKE, $CFG_HIT_PEN_WIDTH)
	Particle_SetScale($iP, $CFG_HIT_DS, $CFG_HIT_DS, $PSCALE_DAMPED, 1, 1, $CFG_HIT_DS_DAMP)
	Particle_SetGlow($iP)                          ; GlowFilter(col, 0.5, 4,4, 2)
EndFunc   ;==>Fx_Hit

; =====================================================================================
;  EMETTEUR : Fx.dustCeil(centerX, centerY, radius)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1515](Fx.hx#L1515)) : le Haxe
;  complet est recopie dans le pave DUST CEIL d'Utils.au3.
;
;  DEUX POPULATIONS PAR POINT D'ANCRAGE, ET LA SECONDE EST FACILE A MANQUER : le dernier
;  `var p` du source est ecrit avec l'indentation de la boucle interne mais il est HORS
;  d'elle. Par point de l'arc il y a donc deux a cinq GRAINS qui tombent, plus UNE TRAINEE
;  horizontale qui retrecit et s'efface en 5 a 10 frames.
;
;  L'ARC EST UN DEMI-TOUR REGULIER : a = 3.14 * j/n + rnd(0,0.2), pas un tirage uniforme.
;  Et 3.14 n'est pas Pi - le source ecrit la constante en dur, elle est recopiee telle
;  quelle. Le premier `var a = rnd(0, 6.28)` est un TIRAGE MORT, ecrase des la premiere
;  iteration : il est conserve, comme les deux tirages morts de dotsExplosion.
;
;  LE HOOK QUI COMPTE, ET LA SIXIEME RECETTE DE REBOND. BRIQUES-BLOQUANTES.md §3 le
;  classait "irreductible, meme a une recette" : c'est bien un etat par particule, mais UN
;  SEUL ENTIER lu dans la seule branche de rebond ($PBOUNCE_DUSTCEIL, cf. le pave
;  "COLLISION SOL" de Particle.au3). Aucun Call() n'a ete ecrit ici non plus.
;
;  bounce VAUT 0.85 ET LE SOURCE NE LE POSE PAS : c'est la valeur du constructeur, que
;  reset() ne remet pas. Le `//p.bounce = 0;` est commente - les grains rebondissent
;  vraiment, et c'est ce qui donne son sens au compteur.
;
;  ECART ASSUME - LES DEUX FILTRES : le BlurFilter(0,2) anisotrope, et le
;  DropShadowFilter que l'onBounce substitue au contact. Cf. le pave DUST CEIL d'Utils.au3.
;
;  Differences de SIGNATURE avec le Haxe : aucune. Les trois arguments sont deja des
;  pixels ecran.
; =====================================================================================
Func Fx_DustCeil($fCenterX, $fCenterY, $fRadius = $CFG_DUSTCEIL_DEMO_RADIUS)
	Local $iSlot = Engine_ResolveSlot(-1, $PAL_VAR_DUSTCEIL)  ; 0xC0C0C0 cable des deux cotes
	$g_bSimDirty = True                            ; visible des la frame suivante

	; var a = rnd(0, 6.28) : TIRAGE MORT, conserve parce qu'il consomme du hasard.
	Random(0, $CFG_DUSTCEIL_DEAD_ANGLE)

	; n = max(6, ceil(25*radius/120))
	Local $iN = Ceiling($CFG_DUSTCEIL_ARC_NUM * $fRadius / $CFG_DUSTCEIL_ARC_DEN)
	If $iN < $CFG_DUSTCEIL_ARC_MIN Then $iN = $CFG_DUSTCEIL_ARC_MIN

	Local $fA, $fX, $fY, $iGrains, $fFillAlpha, $fGy, $fLife, $iP
	Local $fStreakW, $fStreakA, $fStreakLife
	For $j = 0 To $iN - 1
		; a = 3.14 * j/n + rnd(0,0.2), puis les deux rayons de placement.
		$fA = $CFG_DUSTCEIL_HALF_TURN * $j / $iN + Random(0, $CFG_DUSTCEIL_ANGLE_RND)
		$fX = $fCenterX + Cos($fA) * Random(0, $fRadius)
		$fY = $fCenterY - $CFG_DUSTCEIL_HEIGHT _
				+ Sin($fA) * Random(0, $fRadius * $CFG_DUSTCEIL_RADIUS_Y)
		; //hit(x,y) : l'appel est COMMENTE dans le source, il n'est pas rejoue.

		; --- 1. Les deux a cinq grains qui tombent -------------------------------------
		$iGrains = Random($CFG_DUSTCEIL_GRAIN_MIN, $CFG_DUSTCEIL_GRAIN_MAX, 1)
		For $i = 0 To $iGrains - 1
			; Ordre des tirages : alpha du remplissage, gravite, vie.
			$fFillAlpha = Random($CFG_DUSTCEIL_ALPHA_MIN, $CFG_DUSTCEIL_ALPHA_MAX)
			$fGy = Random($CFG_DUSTCEIL_GY_MIN, $CFG_DUSTCEIL_GY_MAX)
			$fLife = Random($CFG_DUSTCEIL_LIFE_MIN, $CFG_DUSTCEIL_LIFE_MAX)

			$iP = Particle_Spawn($fX, $fY, _
					0, 0, _                        ; ni dx ni dy : reset() les met a zero
					$CFG_DUSTCEIL_BOX, $CFG_DUSTCEIL_BOX, _   ; drawBox(1,1)
					$fLife, $iSlot, _
					0, $CFG_DUSTCEIL_DA, $fFillAlpha, _       ; p.alpha = 0, da = 0.1
					$CFG_DUSTCEIL_FRICT_X, $CFG_DUSTCEIL_FRICT_Y, _
					0, 0, 0, _                     ; ni rotation, ni dr, ni delai
					0, $fGy)                       ; gy = rnd(0.08,0.20)
			If $iP < 0 Then ExitLoop               ; pool plein : rien a decorer

			; groundY = y + h, et bounce = 0.85 (le constructeur, que reset() ne remet pas).
			Particle_SetGround($iP, $fY + $CFG_DUSTCEIL_HEIGHT, $CFG_DUSTCEIL_BOUNCE, _
					$PBOUNCE_DUSTCEIL)
		Next

		; --- 2. La trainee, UNE par point d'ancrage ------------------------------------
		; Hors de la boucle interne, malgre son indentation dans le source. Elle ne tombe
		; pas (aucune gravite, aucune friction, aucun sol) et retrecit sur place.
		$fStreakW = Random($CFG_DUSTCEIL_STREAK_W_MIN, $CFG_DUSTCEIL_STREAK_W_MAX)
		$fStreakA = Random($CFG_DUSTCEIL_STREAK_A_MIN, $CFG_DUSTCEIL_STREAK_A_MAX)
		$fStreakLife = Random($CFG_DUSTCEIL_STREAK_LIFE_MIN, $CFG_DUSTCEIL_STREAK_LIFE_MAX)

		$iP = Particle_Spawn($fX, $fY, _
				0, 0, _
				$fStreakW, $CFG_DUSTCEIL_STREAK_H, _          ; drawBox(rnd(2,5), 1)
				$fStreakLife, $iSlot, _
				1, 0, $fStreakA, _                 ; alpha = 1 : le p.alpha = 0 est COMMENTE
				1, 1, _                            ; frictions : reset() met 1
				0, 0, 0, _
				0, 0)                              ; ni gx ni gy
		If $iP < 0 Then ExitLoop                   ; pool plein
		Particle_SetScale($iP, $CFG_DUSTCEIL_STREAK_DS, $CFG_DUSTCEIL_STREAK_DS)
	Next
EndFunc   ;==>Fx_DustCeil

; =====================================================================================
;  EMETTEUR : Fx.hello()
;
;  Transcription litterale du source TeacherStory ([Fx.hx:85](Fx.hx#L85)) : le Haxe complet
;  est recopie dans le pave HELLO d'Utils.au3.
;
;  LE DOUZIEME ET AVANT-DERNIER onUpdate DE Fx.hx, ET LE PREMIER QUI DEMANDE VRAIMENT
;  QUELQUE CHOSE A LA BOUCLE. Les onze precedents se sont tous reduits a de l'etat deja
;  present ; celui-ci tire deux nombres au hasard PAR FRAME, ce qu'aucune loi derivee ne
;  sait faire. Il est donc porte en RECETTE TYPEE ($PUPD_JITTER, cf. le pave "MISE A JOUR
;  TYPEE" de Particle.au3), sur le modele des six recettes de rebond - un discriminant lu
;  sous un drapeau hoiste, jamais un Call().
;
;  LE TREMBLEMENT NE DERIVE PAS, et c'est le point a ne pas rater : le setPos du source
;  repart du couple (x, y) CAPTURE par la cloture, pas de p.x et p.y. La recette ne touche
;  donc pas la position stockee, elle ne decale que les coordonnees d'emission - la chaine
;  vibre autour d'un point fixe au lieu de s'en aller en marche aleatoire.
;
;  SON AMPLITUDE EST DEUX FOIS PLUS PETITE QU'ELLE N'EN A L'AIR : t = 0.5 - time()*0.5 vaut
;  0.5 a la naissance, donc rnd(0,3,true) plafonne a +-1.5 px en Y et rnd(0,1,true) a
;  +-0.5 px en X. C'est un fremissement, pas une secousse, et il s'eteint completement a la
;  mort.
;
;  LE MOVIECLIP EST LE VRAI, PAS UNE RECONSTITUTION. `lib.Bonjour` est un symbole de la
;  bibliotheque du SWF, mais ses trois images sont dans les sources du jeu
;  (client/fla/sprites/bonjour-{FR,EN,ES}.png) et sont versionnees dans gfx/ a cote de
;  tiles.png. Le `gotoAndStop(langue)` se reduit donc a un choix de FICHIER, et hello n'a
;  rien a reconstituer - contrairement aux chaines de grade et de bigText.
;
;  IL A FALLU UN QUATRIEME GROUPE DE SPRITES pour cela, le premier qui ne vienne pas de la
;  planche (cf. Sprite_LoadFiles dans Sprite.au3) : trois frames autonomes, de ~126x60 et
;  non de 16x16, ancrees sur leur coin HAUT-GAUCHE. C'est le seul point que les sources ne
;  permettent pas de verifier : le source fait `p.addChild(mc)` et rien d'autre, donc c'est
;  le point d'enregistrement du symbole qui s'applique, et non un setCenter.
;
;  AUCUN HALO : le MovieClip ne porte aucun filtre, et le chemin d'emission des sprites ne
;  cuit de halo que pour les frames a echelle animee - hello n'en a pas.
;
;  Differences de SIGNATURE avec le Haxe : le source ne prend AUCUN parametre et se place
;  au centre de la piece (Iso.isoToScreenStatic(RWID*0.5, RHEI*0.5)), une projection
;  isometrique dont les constantes sont posees a l'execution. Il prend donc ici un point,
;  comme tous les autres emetteurs, et les deux decalages (+20, -10) restent a l'interieur.
; =====================================================================================
Func Fx_Hello($fX, $fY, $iLang = $CFG_HELLO_LANG_DEFAULT, $iColor = -1)
	; La particule est un SPRITE : elle porte ses propres pixels, son coeur n'est jamais lu
	; et son halo n'est pas cuit. L'index de palette est passe par convention, comme pour
	; notes (cf. le pave "VARIANTES" d'Utils.au3).
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_STANDARD, $FX_COL_HELLO)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; mc.gotoAndStop( switch(Const.LANG) ) : trois frames, et `default : 2` pour toute
	; valeur inattendue - donc l'anglais, pas le francais. Les frames du groupe sont
	; numerotees a partir de 0, le gotoAndStop a partir de 1.
	Local $iFrame = $CFG_HELLO_LANG_EN - 1
	Switch $iLang
		Case $CFG_HELLO_LANG_FR
			$iFrame = $CFG_HELLO_LANG_FR - 1
		Case $CFG_HELLO_LANG_ES
			$iFrame = $CFG_HELLO_LANG_ES - 1
	EndSwitch
	Local $iSprite = Sprite_GetFrame($SPR_GROUP_HELLO, $iFrame)

	Local $iP = Particle_Spawn( _
			$fX + $CFG_HELLO_OFF_X, _              ; x = pt.x + 20
			$fY + $CFG_HELLO_OFF_Y, _              ; y = pt.y - 10
			0, 0, _                                ; aucun mouvement : reset() et rien d'autre
			0, 0, _                                ; boxW / boxH ignores : c'est un sprite
			$CFG_HELLO_LIFE, _                     ; p.life = 32
			$iSlot, _
			1, 0, 1, _                             ; alpha 1 (le constructeur), pas de da
			1, 1, _                                ; frictions : reset() met 1
			0, 0, _                                ; ni rotation ni dr
			0, _                                   ; aucun delai
			0, 0)                                  ; ni gx ni gy
	If $iP < 0 Then Return                         ; pool plein : rien a decorer

	Particle_SetSprite($iP, $iSprite)              ; p.addChild(mc)
	; p.onUpdate : le tremblement amorti. Les deux amplitudes sont celles des deux rnd().
	Particle_SetUpdate($iP, $PUPD_JITTER, $CFG_HELLO_JITTER_X, $CFG_HELLO_JITTER_Y)
EndFunc   ;==>Fx_Hello

; =====================================================================================
;  EMETTEUR : Fx.paper(from, to, ?n)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1414](Fx.hx#L1414)) : le Haxe
;  complet est recopie dans le pave PAPER d'Utils.au3.
;
;  LE PREMIER PROJECTILE PORTE, et le plus simple des sept de la famille : mode LINEAIRE
;  (celui du constructeur - le source n'appelle aucun set*), cible figee, aucun delai,
;  aucune recette de fin. Il ne fait que valider la brique.
;
;  SON onUpdate EST UN dr, comme celui de papers : `spr` est un enfant immobile qui ne
;  porte qu'un drawRect centre, le faire tourner de r degres par frame revient exactement
;  a la rotation du projectile lui-meme.
;
;  scaleY EST REPLIE DANS LA HAUTEUR DE LA BOITE. C'est exact et non une approximation :
;  l'echelle est constante sur la vie du projectile et le moteur l'applique de toute facon
;  aux demi-dimensions AVANT la rotation. Zero champ de plus dans le pool.
;
;  Les deux ECARTS ASSUMES (l'ordre echelle/rotation, les deux DropShadowFilter) sont
;  detailles dans le pave PAPER d'Utils.au3.
;
;  Differences de SIGNATURE avec le Haxe : les deux `Iso` deviennent deux points, comme
;  pour lightning - la demo n'a pas de personnages a designer.
; =====================================================================================
Func Fx_Paper($fFromX, $fFromY, $fToX, $fToY, $iCount = $CFG_PAPER_COUNT)
	; 0xDFDAD0 CABLE et sans nuance : la premiere entree de PAPERS. La touche num + ne
	; repeint donc pas ces feuilles.
	Local $iSlot = Palette_Slot($PAL_VAR_PAPERS, $CFG_PAPER_SHADE)
	$g_bSimDirty = True                            ; visible des la frame suivante

	Local $fH = $CFG_PAPER_W * $CFG_PAPER_H_RATIO  ; var h = w*1.3

	For $i = 0 To $iCount - 1
		; ORDRE EXACT DES TIRAGES DU SOURCE. `new Projectile(x, y, rnd(3,4))` : l'argument
		; est evalue AVANT le corps du constructeur, la vitesse vient donc en premier,
		; puis les deux tirages du constructeur (l'inertie angulaire, inutilisee en mode
		; lineaire mais tiree quand meme), puis scaleY, puis r.
		Local $fSpeed = Random($CFG_PAPER_SPEED_MIN, $CFG_PAPER_SPEED_MAX)
		Local $fAng = Projectile_RndAngle()
		Local $fAngRecal = Projectile_RndAngRecal()
		Local $fScaleY = Random($CFG_PAPER_SCALE_Y_MIN, $CFG_PAPER_SCALE_Y_MAX)
		Local $fSpin = Random($CFG_PAPER_SPIN_MIN, $CFG_PAPER_SPIN_MAX)

		Local $iJ = Projectile_Spawn($fFromX, $fFromY, $fSpeed, _
				$CFG_PAPER_W, $fH * $fScaleY, _    ; drawRect(w, h), scaleY replie
				$iSlot, $CFG_PAPER_ALPHA, _
				0, _                               ; aucune rotation initiale
				$fSpin * $UTIL_DEG_TO_RAD, _       ; spr.rotation += r : des DEGRES
				0, _                               ; aucun delai
				$PRJ_LINEAR, $fAng, $fAngRecal)
		If $iJ < 0 Then ContinueLoop               ; pool plein

		Projectile_SetTarget($iJ, $fToX, $fToY)
	Next
EndFunc   ;==>Fx_Paper

; =====================================================================================
;  EMETTEUR : Fx.projHoming(from, to, col, ?n)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1642](Fx.hx#L1642)) : le Haxe
;  complet est recopie dans le pave PROJHOMING d'Utils.au3.
;
;  LE SEUL EFFET GUIDE DU FICHIER. Trente projectiles partent dans des directions
;  QUELCONQUES (ang = random()*6.28 au constructeur), chacun avec sa propre inertie
;  angulaire, et se retournent vers le curseur en s'enroulant. Le setTarget de l'emetteur
;  est ecrase des la premiere frame par la recette $PRJ_UPD_MOUSE - il ne sert qu'a donner
;  une cible aux projectiles encore en delai.
;
;  SA RECETTE DE FIN EST LE PREMIER PONT ENTRE LES DEUX POOLS : chaque projectile arrive
;  appelle Fx_Hit(), qui seme un anneau d'impact dans le pool de PARTICULES.
;
;  Differences de SIGNATURE avec le Haxe : les deux `Iso` deviennent deux points (les
;  decalages headY sont dans les appelants du jeu), et `col` passe apres eux comme dans
;  tous les emetteurs portes.
; =====================================================================================
Func Fx_ProjHoming($fFromX, $fFromY, $fToX, $fToY, $iColor = -1, _
		$iCount = $CFG_PROJHOMING_COUNT)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_PROJ, $FX_COL_PROJHOMING)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; ORDRE EXACT DES TIRAGES DU SOURCE : ang et angRecalSpeed (le constructeur, dont
		; l'argument `spd` vaut 3 - un litteral, pas un tirage), puis la largeur de boite,
		; l'alpha, le delai, et la vitesse en dernier. La vitesse du constructeur ne sert
		; jamais : elle est ecrasee quatre lignes plus bas.
		Local $fAng = Projectile_RndAngle()
		Local $fAngRecal = Projectile_RndAngRecal()
		Local $fBoxW = Random($CFG_PROJHOMING_W_MIN, $CFG_PROJHOMING_W_MAX)
		Local $fAlpha = Random($CFG_PROJHOMING_ALPHA_MIN, $CFG_PROJHOMING_ALPHA_MAX)
		Local $fDelay = Random(0, $iCount * $CFG_PROJHOMING_DELAY_RATIO)
		Local $fSpeed = Random($CFG_PROJHOMING_SPEED_MIN, $CFG_PROJHOMING_SPEED_MAX)

		Local $iJ = Projectile_Spawn($fFromX, $fFromY, _
				$CFG_PROJHOMING_SPEED_CTOR, _      ; le 3 du constructeur, ecrase plus bas
				$fBoxW, $CFG_PROJHOMING_H, _
				$iSlot, $fAlpha, _
				0, 0, _                            ; l'angle guide ecrase la rotation, dr = 0
				$fDelay, $PRJ_HOMING, $fAng, $fAngRecal)
		If $iJ < 0 Then ContinueLoop               ; pool plein

		Projectile_SetSpeed($iJ, $fSpeed)          ; p.speed = rnd(2,3)
		Projectile_SetTarget($iJ, $fToX, $fToY)
		Projectile_SetUpdate($iJ, $PRJ_UPD_MOUSE)  ; la cible suit le curseur
		Projectile_SetEnd($iJ, $PRJ_END_HIT, $iColor)  ; onEnd : hit(x, y, col, 0.5)
		Projectile_SetGlow($iJ)                    ; GlowFilter(col, 1, 4,4, 2)
	Next
EndFunc   ;==>Fx_ProjHoming

; =====================================================================================
;  EMETTEUR : Fx.projLines(from, to, col, ?n, ?spd)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1661](Fx.hx#L1661)) : le Haxe
;  complet est recopie dans le pave PROJLINES d'Utils.au3.
;
;  LE PLUS SIMPLE DES CINQ PROJECTILES : mode lineaire, cible figee, aucune recette de mise
;  a jour, et une recette de fin ($PRJ_END_HIT) que projHoming a deja ecrite. Il ne restait
;  litteralement qu'un emetteur a poser.
;
;  SON ORIENTATION EST FIGEE A L'EMISSION par un atan2, et _linear() n'y touche plus : c'est
;  ce qui fait des TRAITS orientes vers la cible et non des batonnets qui tournent.
;
;  Differences de SIGNATURE avec le Haxe : les deux `Iso` deviennent deux points, comme pour
;  paper et projHoming, et `col` passe apres eux.
; =====================================================================================
Func Fx_ProjLines($fFromX, $fFromY, $fToX, $fToY, $iColor = -1, _
		$iCount = $CFG_PROJLINES_COUNT, $fSpeedScale = $CFG_PROJLINES_SPEED_SCALE)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_PROJ, $FX_COL_PROJLINES)
	$g_bSimDirty = True                            ; visible des la frame suivante

	For $i = 0 To $iCount - 1
		; ORDRE EXACT DES TIRAGES DU SOURCE : les deux dispersions du DEPART (arguments du
		; constructeur, evalues avant son corps), les deux tirages du constructeur, la boite
		; (largeur, hauteur, alpha), les deux dispersions de la CIBLE, le delai, la vitesse.
		Local $fX = $fFromX + Utils_Rnd(0, $CFG_PROJLINES_SPREAD, True)
		Local $fY = $fFromY + Utils_Rnd(0, $CFG_PROJLINES_SPREAD, True)
		Local $fAng = Projectile_RndAngle()
		Local $fAngRecal = Projectile_RndAngRecal()
		Local $fBoxW = Random($CFG_PROJLINES_W_MIN, $CFG_PROJLINES_W_MAX)
		Local $fBoxH = Random($CFG_PROJLINES_H_MIN, $CFG_PROJLINES_H_MAX)
		Local $fAlpha = Random($CFG_PROJLINES_ALPHA_MIN, $CFG_PROJLINES_ALPHA_MAX)
		Local $fTx = $fToX + Utils_Rnd(0, $CFG_PROJLINES_SPREAD, True)
		Local $fTy = $fToY + Utils_Rnd(0, $CFG_PROJLINES_SPREAD, True)
		Local $fDelay = Random(0, $iCount * $CFG_PROJLINES_DELAY_RATIO)
		Local $fSpeed = Random($CFG_PROJLINES_SPEED_MIN, $CFG_PROJLINES_SPEED_MAX) * $fSpeedScale

		; p.rotation = deg( atan2(p.ty - p.y, p.tx - p.x) ) : l'angle du DEPART vers la cible
		; DEJA dispersee - les quatre tirages sont consommes avant lui. Le moteur travaille en
		; radians, le deg() du source n'a donc pas de contrepartie (PORTAGE-FX §6 etape 2).
		Local $fRot = Utils_ATan2($fTy - $fY, $fTx - $fX)

		Local $iJ = Projectile_Spawn($fX, $fY, _
				$CFG_PROJLINES_SPEED_CTOR, _       ; le 3 du constructeur, ecrase plus bas
				$fBoxW, $fBoxH, _
				$iSlot, $fAlpha, _
				$fRot, 0, _                        ; orientation figee, aucun dr
				$fDelay, $PRJ_LINEAR, $fAng, $fAngRecal)
		If $iJ < 0 Then ContinueLoop               ; pool plein

		Projectile_SetTarget($iJ, $fTx, $fTy)
		Projectile_SetSpeed($iJ, $fSpeed)          ; p.speed = rnd(5,8)*spd
		Projectile_SetEnd($iJ, $PRJ_END_HIT, $iColor)  ; onEnd : hit(x, y, col, 0.5)
		Projectile_SetGlow($iJ)                    ; GlowFilter(col, 1, 4,4, 2)
	Next
EndFunc   ;==>Fx_ProjLines

; =====================================================================================
;  EMETTEUR : Fx.projDots(from, to, col, ?n, ?spd, ?ease)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1679](Fx.hx#L1679)) : le Haxe
;  complet est recopie dans le pave PROJDOTS d'Utils.au3.
;
;  LE JUMEAU EN POINTS DE projLines, et le seul effet du fichier a se servir des deux
;  briques que projLines laissait dormir : setEaseOut() (son parametre `ease`) et p.pixel.
;  Aucune rotation - un carre de 1x1 est invariant par rotation, le source n'en pose pas.
;
;  Differences de SIGNATURE avec le Haxe : les memes que projLines, et `ease` reste un
;  parametre - la demo l'expose en deux entrees de liste plutot qu'en drapeau cache.
; =====================================================================================
Func Fx_ProjDots($fFromX, $fFromY, $fToX, $fToY, $iColor = -1, _
		$iCount = $CFG_PROJDOTS_COUNT, $fSpeedScale = $CFG_PROJDOTS_SPEED_SCALE, _
		$bEase = False)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_PROJ, $FX_COL_PROJDOTS)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; if( ease ) setEaseOut() else setLinear() : le mode est fige a l'emission, il ne depend
	; pas de la particule - il sort donc de la boucle.
	Local $iMode = $PRJ_LINEAR
	If $bEase Then $iMode = $PRJ_EASEOUT

	For $i = 0 To $iCount - 1
		; ORDRE EXACT DES TIRAGES DU SOURCE, le meme que projLines a une exception pres : la
		; boite est un 1x1 LITTERAL, seul son alpha est tire.
		Local $fX = $fFromX + Utils_Rnd(0, $CFG_PROJDOTS_SPREAD, True)
		Local $fY = $fFromY + Utils_Rnd(0, $CFG_PROJDOTS_SPREAD, True)
		Local $fAng = Projectile_RndAngle()
		Local $fAngRecal = Projectile_RndAngRecal()
		Local $fAlpha = Random($CFG_PROJDOTS_ALPHA_MIN, $CFG_PROJDOTS_ALPHA_MAX)
		Local $fTx = $fToX + Utils_Rnd(0, $CFG_PROJDOTS_SPREAD, True)
		Local $fTy = $fToY + Utils_Rnd(0, $CFG_PROJDOTS_SPREAD, True)
		Local $fDelay = Random(0, $iCount * $CFG_PROJDOTS_DELAY_RATIO)
		Local $fSpeed = Random($CFG_PROJDOTS_SPEED_MIN, $CFG_PROJDOTS_SPEED_MAX) * $fSpeedScale

		Local $iJ = Projectile_Spawn($fX, $fY, _
				$CFG_PROJDOTS_SPEED_CTOR, _        ; le 3 du constructeur, ecrase plus bas
				$CFG_PROJDOTS_SIZE, $CFG_PROJDOTS_SIZE, _
				$iSlot, $fAlpha, _
				0, 0, _                            ; ni rotation ni dr : un 1x1 est isotrope
				$fDelay, $iMode, $fAng, $fAngRecal)
		If $iJ < 0 Then ContinueLoop               ; pool plein

		Projectile_SetTarget($iJ, $fTx, $fTy)
		Projectile_SetPixel($iJ, True)             ; p.pixel = true : le SEUL du fichier
		Projectile_SetSpeed($iJ, $fSpeed)          ; p.speed = rnd(4.5,7)*spd
		; `if( !Const.LOWQ )` : pas d'impact a l'arrivee en qualite reduite (issue #1297).
		If Not $g_bEngineLowQuality Then Projectile_SetEnd($iJ, $PRJ_END_HIT, $iColor)
		Projectile_SetGlow($iJ)                    ; GlowFilter(col, 1, 4,4, 8)
	Next
EndFunc   ;==>Fx_ProjDots

; =====================================================================================
;  EMETTEUR : Fx.projLaunch(from, to, col, w, h, curv, ?dx, ?dy)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1700](Fx.hx#L1700)) : le Haxe
;  complet est recopie dans le pave PROJLAUNCH d'Utils.au3.
;
;  LE PREMIER EFFET QUI LISE progress(), et c'est lui qui a fait naitre totalDist dans la
;  brique projectile - le seul champ qui manquait encore a Projectile.au3. La cloche est un
;  decalage d'AFFICHAGE et rien d'autre : la trajectoire au sol reste rigoureusement
;  lineaire, l'objet culmine a mi-course et retombe exactement sur sa cible.
;
;  IL RETOURNE L'INDEX DU PROJECTILE, comme le source retourne p : c'est ce qui permet a
;  l'appelant de lui cabler un projHit (cf. Fx_ProjHit).
;
;  ECART ASSUME - L'OMBRE PORTEE QUI S'ELOIGNE A MESURE QUE L'OBJET MONTE (DropShadowFilter
;  a d+16 recalcule par frame). C'est elle qui donne l'altitude a l'oeil dans le SWF, et le
;  moteur n'a pas de filtre par particule. Cf. le pave PROJLAUNCH.
;
;  Differences de SIGNATURE avec le Haxe : les deux `Iso` deviennent deux points, et `col`
;  passe apres eux comme dans tous les emetteurs portes.
; =====================================================================================
Func Fx_ProjLaunch($fFromX, $fFromY, $fToX, $fToY, $iColor = -1, _
		$fBoxW = $CFG_PROJLAUNCH_DEMO_W, $fBoxH = $CFG_PROJLAUNCH_DEMO_H, _
		$fCurv = $CFG_PROJLAUNCH_DEMO_CURV, _
		$fOffX = $CFG_PROJLAUNCH_OFF_X, $fOffY = $CFG_PROJLAUNCH_OFF_Y)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_PROJ_OBJ, $FX_COL_PROJLAUNCH)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; ORDRE EXACT DES TIRAGES DU SOURCE : les deux du constructeur (son `spd` vaut 1.0, le
	; defaut - un litteral, pas un tirage), puis la hauteur de cloche, puis le dr. La boite,
	; la cible et la vitesse ne tirent rien.
	Local $fAng = Projectile_RndAngle()
	Local $fAngRecal = Projectile_RndAngRecal()

	Local $iJ = Projectile_Spawn($fFromX + $fOffX, $fFromY + $fOffY, _
			$CFG_PROJLAUNCH_SPEED_NEAR, _          ; le spd=1.0 du constructeur, revu plus bas
			$fBoxW, $fBoxH, _
			$iSlot, $CFG_PROJLAUNCH_ALPHA, _
			0, 0, _                                ; le dr est pose apres le tirage de cloche
			0, $PRJ_LINEAR, $fAng, $fAngRecal)     ; aucun delai
	If $iJ < 0 Then Return -1                      ; pool plein

	Projectile_SetTarget($iJ, $fToX, $fToY + $CFG_PROJLAUNCH_TARGET_DY)

	; p.speed = p.tdist()>40 ? 2 : 1. tdist() est lu APRES le setTarget et AVANT tout
	; deplacement : il vaut donc exactement totalDist.
	Local $fSpeed = $CFG_PROJLAUNCH_SPEED_NEAR
	If Projectile_TDist($iJ) > $CFG_PROJLAUNCH_FAR_DIST Then $fSpeed = $CFG_PROJLAUNCH_SPEED_FAR
	Projectile_SetSpeed($iJ, $fSpeed)

	; var h = curv * rnd(30,40) : la hauteur de la cloche, tiree APRES la vitesse.
	Local $fArc = $fCurv * Random($CFG_PROJLAUNCH_ARC_MIN, $CFG_PROJLAUNCH_ARC_MAX)
	Projectile_SetUpdate($iJ, $PRJ_UPD_ARC, $fArc)

	; p.dr = rnd(8,15,true) : des DEGRES par frame, convertis a l'appel.
	Local $fSpin = Utils_Rnd($CFG_PROJLAUNCH_SPIN_MIN, $CFG_PROJLAUNCH_SPIN_MAX, True)
	Projectile_SetRotSpeed($iJ, $fSpin * $UTIL_DEG_TO_RAD)

	; p.onEnd = man.cm.signal("projEnd") : un signal a la machine a etats du jeu, sans
	; destinataire ici. La recette reste $PRJ_END_NONE - et c'est bien un hook de plus qui
	; tombe sans Call().
	Return $iJ
EndFunc   ;==>Fx_ProjLaunch

; =====================================================================================
;  EMETTEUR : Fx.projObject(from, to, spd, curve, col, w, h)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1725](Fx.hx#L1725)) : le Haxe
;  complet est recopie dans le pave PROJOBJECT d'Utils.au3.
;
;  LE JUMEAU DE projLaunch, porte avec lui comme l'issue #63 le demandait : meme cloche,
;  meme signal de fin, meme variante de palette. Il simplifie tout ce que l'autre tire au
;  hasard - vitesse et courbure sont des parametres, et seul le sens de rotation reste
;  aleatoire.
;
;  IL RETOURNE L'INDEX DU PROJECTILE, comme le source retourne p : c'est le projectile que
;  l'appelant du jeu garde pour lui poser un projHit a l'impact.
;
;  Differences de SIGNATURE avec le Haxe : les deux `Iso` deviennent deux points, et `col`
;  remonte juste apres eux - le source le place au milieu des dimensions, tous les emetteurs
;  portes le mettent en cinquieme position.
; =====================================================================================
Func Fx_ProjObject($fFromX, $fFromY, $fToX, $fToY, $iColor = -1, _
		$fSpeed = $CFG_PROJOBJECT_DEMO_SPEED, $fCurve = $CFG_PROJOBJECT_DEMO_CURVE, _
		$fBoxW = $CFG_PROJOBJECT_DEMO_W, $fBoxH = $CFG_PROJOBJECT_DEMO_H)
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_PROJ_OBJ, $FX_COL_PROJOBJECT)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; ORDRE EXACT DES TIRAGES DU SOURCE : les deux du constructeur, puis les DEUX tirages
	; ENTIERS du dr - l'amplitude d'abord, le signe ensuite.
	Local $fAng = Projectile_RndAngle()
	Local $fAngRecal = Projectile_RndAngRecal()

	Local $iJ = Projectile_Spawn($fFromX, $fFromY + $CFG_PROJOBJECT_START_DY, _
			$fSpeed, $fBoxW, $fBoxH, _
			$iSlot, $CFG_PROJOBJECT_ALPHA, _
			0, 0, _                                ; le dr est pose apres ses deux tirages
			0, $PRJ_LINEAR, $fAng, $fAngRecal)     ; aucun delai
	If $iJ < 0 Then Return -1                      ; pool plein

	Projectile_SetTarget($iJ, $fToX, $fToY)

	; d = sin(progress*3.14) * 25 * curve : pas de tirage ici, la cloche est deterministe.
	Projectile_SetUpdate($iJ, $PRJ_UPD_ARC, $CFG_PROJOBJECT_ARC_BASE * $fCurve)

	; p.dr = (8 + Std.random(5)) * (Std.random(2)*2 - 1) : 8 a 12 degres par frame, dans un
	; sens ou dans l'autre. Deux tirages ENTIERS, dans cet ordre.
	Local $fSpin = $CFG_PROJOBJECT_SPIN_BASE + Random(0, $CFG_PROJOBJECT_SPIN_RND - 1, 1)
	If Random(0, 1, 1) = 0 Then $fSpin = -$fSpin
	Projectile_SetRotSpeed($iJ, $fSpin * $UTIL_DEG_TO_RAD)

	; p.onEnd : le meme signal sans destinataire que projLaunch.
	Return $iJ
EndFunc   ;==>Fx_ProjObject

; =====================================================================================
;  EMETTEUR : Fx.projHit(pr)
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1856](Fx.hx#L1856)) : le Haxe
;  complet est recopie dans le pave PROJHIT d'Utils.au3.
;
;  LE SEUL EFFET DE Fx.hx A PRENDRE UN PROJECTILE. Il est appele par la RECETTE DE FIN
;  $PRJ_END_PROJHIT, depuis la boucle de Projectile.au3, a l'instant ou le projectile est
;  detruit : c'est le seul moment ou le moteur garantit que sa boite est encore lisible.
;
;  copyFrom SE REDUIT A QUATRE CHAMPS - largeur, hauteur, slot de palette, alpha de
;  remplissage : c'est tout ce qu'un drawBox met dans une graphics. Et `p.filters =
;  pr.filters` se reduit au MEME SLOT, le halo d'une particule venant de son entree de
;  palette. Le septieme mecanisme par lequel un hook tombe sans Call() : il ne restait rien.
;
;  LA ROTATION DU PROJECTILE N'EST PAS REPRISE, et c'est fidele : elle est une propriete du
;  Sprite, pas de sa graphics. Le debris part droit meme si le projectile tournait.
;
;  $fX / $fY sont passes par la recette plutot que relus du pool : ce sont les coordonnees
;  d'affichage de la frame courante, cloche comprise - donc le point ou l'objet est vu.
; =====================================================================================
Func Fx_ProjHit($iProj, $fX, $fY)
	If $iProj < 0 Then Return -1
	$g_bSimDirty = True                            ; visible des la frame suivante

	; hit(pr.x, pr.y) : SANS couleur ni alpha, donc les defauts du source. Il consomme ses
	; propres tirages AVANT ceux du debris - c'est l'ordre du source.
	Fx_Hit($fX, $fY)

	; ORDRE EXACT DES TIRAGES DU SOURCE : dr, dx, dy. Les trois sont NEGATIFS : le debris
	; part vers la gauche et vers le haut, en tournant a l'envers.
	Local $fSpin = -Random($CFG_PROJHIT_SPIN_MIN, $CFG_PROJHIT_SPIN_MAX)
	Local $fDx = -Random($CFG_PROJHIT_DX_MIN, $CFG_PROJHIT_DX_MAX)
	Local $fDy = -Random($CFG_PROJHIT_DY_MIN, $CFG_PROJHIT_DY_MAX)

	; graphics.copyFrom(pr.graphics) et filters = pr.filters : la boite et le slot du
	; projectile, repris tels quels.
	Local $iP = Particle_Spawn($fX, $fY, _
			$fDx, $fDy, _
			Projectile_GetBoxW($iProj), Projectile_GetBoxH($iProj), _
			$CFG_PROJHIT_LIFE, Projectile_GetColor($iProj), _
			1, 0, Projectile_GetAlpha($iProj), _   ; alpha 1, remplissage repris du projectile
			1, 1, _                                ; frictions : reset() met 1
			0, $fSpin * $UTIL_DEG_TO_RAD, _        ; rotation nulle, dr en DEGRES par frame
			0, _                                   ; aucun delai
			0, $CFG_PROJHIT_GY)
	; filters = pr.filters : le debris HERITE du halo du projectile - colore pour les
	; trois projectiles a GlowFilter, absent pour projLaunch / projObject / paper.
	If Projectile_GetGlow($iProj) Then Particle_SetGlow($iP)
	Return $iP
EndFunc   ;==>Fx_ProjHit

; =====================================================================================
;  EMETTEUR : Fx.plasmaLightning()
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1801](Fx.hx#L1801)) : le Haxe
;  complet est recopie dans le pave PLASMALIGHTNING d'Utils.au3.
;
;  LA FORME DISQUE DE LA BRIQUE "gradient", et la derniere ligne de moteur que
;  BRIQUES-BLOQUANTES.md attendait : un profil INVERSE de celui de nova, opaque au centre et
;  nul au bord. Le rendu en est un disque plein plus la meme rampe d'anneaux, alpha
;  decroissant (cf. le pave "LISTE DE CERCLES" de Renderer.au3).
;
;  ECART ASSUME - BlendMode.OVERLAY, le seul du fichier. Le moteur n'a qu'une composition,
;  additive et globale : sur le fond noir de la demo les deux coincident, sur un decor clair
;  non. Cf. le pave PLASMALIGHTNING.
;
;  Differences de SIGNATURE avec le Haxe : le source ne prend AUCUN parametre et tire son
;  point n'importe ou dans le tampon. Il en prend un ici, comme tous les autres emetteurs,
;  et la demo lui passe le curseur - le tirage de position devient donc la seule dispersion.
; =====================================================================================
Func Fx_PlasmaLightning($fX, $fY, $iColor = -1)
	; 0xFFFFFF des deux cotes du degrade, aucun filtre : c'est exactement $PAL_VAR_SNOW, que
	; l'effet reutilise plutot que d'ajouter une variante identique.
	Local $iSlot = Engine_ResolveSlot($iColor, $PAL_VAR_SNOW)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; for(i in 0...irnd(2,4)) : le compte est tire UNE fois, avant la boucle.
	Local $iCount = Random($CFG_PLASMA_COUNT_MIN, $CFG_PLASMA_COUNT_MAX, 1)

	For $i = 0 To $iCount - 1
		; ORDRE EXACT DES TIRAGES DU SOURCE : les deux dispersions, la largeur, l'alpha
		; central du degrade, le delai, le da, la vie.
		Local $fPx = $fX + Utils_Rnd(0, $CFG_PLASMA_SPREAD, True)
		Local $fPy = $fY + Utils_Rnd(0, $CFG_PLASMA_SPREAD, True)
		Local $fW = Random($CFG_PLASMA_W_MIN, $CFG_PLASMA_W_MAX)
		Local $fFillAlpha = Random($CFG_PLASMA_ALPHA_MIN, $CFG_PLASMA_ALPHA_MAX)
		Local $fDelay = Random(0, $CFG_PLASMA_DELAY_MAX)
		Local $fDa = Random($CFG_PLASMA_DA_MIN, $CFG_PLASMA_DA_MAX)
		Local $fLife = Random($CFG_PLASMA_LIFE_MIN, $CFG_PLASMA_LIFE_MAX)

		Local $iP = Particle_Spawn($fPx, $fPy, _
				0, 0, _                            ; aucun mouvement : reset() et la gravite
				0, 0, _                            ; boxW / boxH ignores : c'est un disque
				$fLife, $iSlot, _
				0, $fDa, $fFillAlpha, _            ; alpha = 0 et monte de da
				1, 1, _                            ; frictions : reset() met 1
				0, 0, _                            ; ni rotation ni dr : un disque est isotrope
				$fDelay, _
				0, $CFG_PLASMA_GY)
		If $iP < 0 Then ContinueLoop               ; pool plein

		; drawCircle(0,0, w*0.5) : w est le DIAMETRE, la liste veut un rayon.
		Particle_SetCircle($iP, $fW * 0.5, $PCIRCLE_DISC_GRADIENT)
	Next
EndFunc   ;==>Fx_PlasmaLightning

; =====================================================================================
;  EMETTEUR : Fx.floatingObject()
;
;  Transcription litterale du source TeacherStory ([Fx.hx:1823](Fx.hx#L1823)) : le Haxe
;  complet est recopie dans le pave FLOATINGOBJECT d'Utils.au3.
;
;  LE DERNIER ASSET INTROUVABLE DU PROJET NE L'ETAIT PAS : `lib.ObjetsPerdus` n'est pas dans
;  _library.swf mais dans _gfx.swf, et ses sept objets distincts sont desormais dans gfx/.
;
;  LE BUG DES DEUX onUpdate EST REPRODUIT : le second ecrase le premier, le test de sortie
;  d'ecran n'est jamais execute, et l'objet vit ses 999999 frames. La consequence est nommee
;  dans le pave - une particule vivante hors champ par appel, pour la seance entiere.
;
;  L'OSCILLATION EST LA SECONDE RECETTE DE MISE A JOUR du moteur ($PUPD_FLOAT) : elle lit une
;  horloge globale au lieu de tirer du hasard, mais partage tout le reste avec celle de
;  hello, y compris de ne decaler que l'EMISSION.
;
;  Differences de SIGNATURE avec le Haxe : le source ne prend aucun parametre et se place
;  lui-meme en haut a gauche de l'ecran. C'est conserve tel quel - l'objet perdu n'a rien a
;  designer, comme leaves et backSnow.
; =====================================================================================
Func Fx_FloatingObject($iColor = -1)
	; La particule est un SPRITE : elle porte ses propres pixels, son coeur n'est jamais lu
	; et son halo n'est pas cuit. L'index de palette est passe par convention, comme pour
	; hello et notes.
	Local $iSlot = Engine_ResolveSlot($iColor)
	$g_bSimDirty = True                            ; visible des la frame suivante

	; ORDRE EXACT DES TIRAGES DU SOURCE : le choix du symbole, puis la frame du clip s'il y
	; en a une, puis l'angle de naissance, puis le dr, puis la rotation de depart.
	Local $iSprite
	If Random(0, $CFG_FLOATOBJ_CHANCE_RANGE) < $CFG_FLOATOBJ_PERDU_CHANCE Then
		; `new lib.Perdu()` : une image, aucun gotoAndStop, donc aucun tirage de plus.
		$iSprite = Sprite_GetFrame($SPR_GROUP_PERDU, 0)
	Else
		; gotoAndStop( Std.random(totalFrames)+1 ). Le tirage porte sur les SEPT objets
		; distincts et non sur les dix-sept images de la timeline (cf. le pave).
		$iSprite = Sprite_GetRandomFrame($SPR_GROUP_OBJET)
	EndIf

	; var a = -rnd(1.2, 3.6) : un point de l'arc de rayon 100 centre sur (50,50), donc en
	; haut a gauche. L'objet entre ensuite dans le champ par sa diagonale.
	Local $fA = -Random($CFG_FLOATOBJ_ANG_MIN, $CFG_FLOATOBJ_ANG_MAX)
	Local $fX = $CFG_FLOATOBJ_ORIGIN_X + Cos($fA) * $CFG_FLOATOBJ_RADIUS
	Local $fY = $CFG_FLOATOBJ_ORIGIN_Y + Sin($fA) * $CFG_FLOATOBJ_RADIUS

	Local $fSpin = Random($CFG_FLOATOBJ_SPIN_MIN, $CFG_FLOATOBJ_SPIN_MAX)
	Local $fRot = Random(0, $CFG_FLOATOBJ_ROT_MAX)

	Local $iP = Particle_Spawn($fX, $fY, _
			$CFG_FLOATOBJ_DX, $CFG_FLOATOBJ_DX * $CFG_FLOATOBJ_DY_RATIO, _
			0, 0, _                                ; boxW / boxH ignores : c'est un sprite
			$CFG_FLOATOBJ_LIFE, $iSlot, _
			1, 0, 1, _                             ; alpha 1 (le constructeur), pas de da
			1, 1, _                                ; frictions : reset() met 1
			$fRot * $UTIL_DEG_TO_RAD, _            ; p.rotation = rnd(0,360), en DEGRES
			$fSpin * $UTIL_DEG_TO_RAD, _           ; p.dr = rnd(0.2,1), en DEGRES par frame
			0, _                                   ; aucun delai
			0, 0)                                  ; ni gx ni gy : reset() et rien d'autre
	If $iP < 0 Then Return                         ; pool plein : rien a decorer

	Particle_SetSprite($iP, $iSprite)              ; p.addChild(mc)
	; ECHELLE STATIQUE DE 1, et elle n'est pas decorative : c'est elle qui fait passer le
	; sprite par la table de variantes, donc par ses seize orientations. Sans elle la frame
	; se blitterait NUE et l'objet ne tournerait pas. Meme mecanisme que le scaleY statique
	; du disque de done, pour une autre raison.
	Particle_SetScale($iP, 0, 0, $PSCALE_LINEAR, 1, 1)
	; Le second onUpdate du source, celui qui ecrase le premier : mc.y = sin(time*0.04)*10.
	Particle_SetUpdate($iP, $PUPD_FLOAT, $CFG_FLOATOBJ_WAVE_FREQ, $CFG_FLOATOBJ_WAVE_AMP)
EndFunc   ;==>Fx_FloatingObject

; Libelle lisible d'une direction de Fx.getDirs(), pour le HUD.
Func Fx_DirName($iDir)
	Switch $iDir
		Case $FX_DIR_UP_RIGHT
			Return "haut-droite"
		Case $FX_DIR_DOWN_RIGHT
			Return "bas-droite"
		Case $FX_DIR_DOWN_LEFT
			Return "bas-gauche"
		Case $FX_DIR_UP_LEFT
			Return "haut-gauche"
		Case Else
			Return "?"
	EndSwitch
EndFunc   ;==>Fx_DirName

; Emetteur generique reutilisable : meme loi de mouvement, tous les parametres
; ouverts. Sert de base pour ecrire d'autres effets sans toucher au moteur.
; $iColor = -1 (defaut) : cf. Engine_ResolveColor. Cet emetteur n'est le portage d'aucun
; effet de Fx.hx : il n'a donc pas de couleur source a nommer et retombe sur le blanc.
Func Engine_EmitRing($fCenterX, $fCenterY, $iCount, $fRadiusMin, $fRadiusMax, $fSpeedScale, _
		$fBoxWMin, $fBoxWMax, $fBoxH, $fLifeMin, $fLifeMax, $fFriction, $iColor = -1, _
		$fDAMin = 0.005, $fDAMax = 0.1, $fGY = 0)
	Local $iSlot = Engine_ResolveSlot($iColor)      ; coeur blanc, halo teinte
	$g_bSimDirty = True                            ; visible des la frame suivante
	For $i = 0 To $iCount - 1
		Local $fAngle = Random(0, $UTIL_TWO_PI)
		Local $fCos = Cos($fAngle)
		Local $fSin = Sin($fAngle)
		Local $fDist = Random($fRadiusMin, $fRadiusMax)
		Local $fSpeed = Random($CFG_EXPLOSION_SPEED_MIN, $CFG_EXPLOSION_SPEED_MAX) * $fDist * $fSpeedScale
		Particle_Spawn($fCenterX - $fCos * $fDist, $fCenterY - $fSin * $fDist, _
				$fCos * $fSpeed, $fSin * $fSpeed, _
				Random($fBoxWMin, $fBoxWMax), $fBoxH, _
				Random($fLifeMin, $fLifeMax), $iSlot, _
				0, Random($fDAMin, $fDAMax), Random($CFG_EXPLOSION_ALPHA_MIN, $CFG_EXPLOSION_ALPHA_MAX), _
				$fFriction, $fFriction, $fAngle, 0, 0, 0, $fGY)
	Next
EndFunc   ;==>Engine_EmitRing

; =====================================================================================
;  FRAME
;
;  $fDeltaMs : temps ecoule depuis la frame precedente, en millisecondes.
;  Converti en "frames Flash" pour que la simulation garde exactement la vitesse
;  du SWF d'origine quelle que soit la cadence de rendu.
;
;  Retourne True quand la couche d'effets a ete RECONSTRUITE, False quand la frame
;  n'a rien change. L'hote compose la couche a chaque frame de toute facon (la scene
;  est repeinte dessous), mais il n'a a vider la file GDI+ que dans le premier cas.
; =====================================================================================
Func Engine_Frame($fDeltaMs)
	; --- Cadence mesuree ----------------------------------------------------------------
	; Le seul consommateur est le garde-fou fps<20 de flashBang (cf. le pave FLASHBANG
	; d'Utils.au3). Elle est lissee : une frame longue isolee ne doit pas couper les flashs.
	If $fDeltaMs > 0 Then
		$g_fEngineFps += (1000 / $fDeltaMs - $g_fEngineFps) * $CFG_ENGINE_FPS_SMOOTH
		Tween_SetFps($g_fEngineFps)
	EndIf

	; --- Decouplage simulation / rendu -------------------------------------------------
	; Reconstruire le batch coute ~3 ms pour quelques centaines de particules (une
	; vingtaine d'acces tableau AutoIt par particule, a ~0.35 us l'acces). Le
	; refaire 200 fois par seconde n'a aucun sens : le SWF d'origine n'anime qu'a
	; 30 images/s. On accumule donc le temps ecoule et on ne simule que lorsqu'un
	; pas de $CFG_SIM_RATE est atteint ; les frames intermediaires se contentent de
	; redessiner le meme batch (~0.26 ms).
	;
	; Le mouvement reste donc exactement celui de Flash, et le rendu garde sa
	; cadence libre pour reagir a la souris sans latence.
	;
	; INTEGRATION DANS LE JEU : l'hote tourne a 500 fps, ou la chaine de flou (cinq
	; reductions et autant de remontees bilineaires) n'a pas sa place. Hors pas de
	; simulation on ne redessine donc RIEN du tout - le backbuffer porte encore
	; l'image du dernier pas, et l'hote la recompose telle quelle. La chaine de flou
	; retombe ainsi de 500 Hz a $CFG_SIM_RATE, la cadence du SWF d'origine, sans rien
	; changer a ce qui est affiche.
	$g_fSimAccumMs += $fDeltaMs
	Local $bSimulate = ($g_fSimAccumMs >= $CFG_SIM_STEP_MS) Or $g_bSimDirty
	$g_bSimDirty = False
	If Not $bSimulate Then Return False

	; La chaine de flou ne tourne que si une particule ou un projectile A HALO vit : c'est
	; le remplacement de la bascule globale par la fidelite au source (cf. le pave "HALO
	; PAR PARTICULE" de Particle.au3). Les compteurs ne bougent qu'au spawn (hors de cette
	; fonction) et a la mort (dans la simulation ci-dessous) : un drapeau capture ICI est
	; donc coherent pour toute la frame - au pire une passe de flou tourne sur des listes
	; sans halo, dont toutes les entrees portent la sentinelle 0, et compose du noir.
	Local $bGlow = Particle_AnyGlow() Or Projectile_AnyGlow()

	; 1. Preparation des couches (effacements).
	Renderer_BeginFrame($bGlow)

	; 2. Simulation + remplissage du batch de rectangles, en une seule passe.
	Local $fStep = $g_fSimAccumMs * $CFG_SIM_FPS / 1000
	If $fStep > $CFG_MAX_STEP Then $fStep = $CFG_MAX_STEP  ; clamp anti-hoquet
	$g_fSimAccumMs = 0

	GfxPerf_Begin($PERF_UPDATE)
	Renderer_ResetDrawList()                       ; la liste precedente est perimee
	Particle_UpdateAndEmit($fStep, True)
	; Le second pool, APRES le premier et dans le meme pas : les deux ecrivent a la
	; suite dans la meme liste de quadrilateres (cf. l'en-tete de Projectile.au3). Il
	; ne coute rien quand aucun projectile n'est vivant - un test de compteur.
	Projectile_UpdateAndEmit($fStep, True)
	; Les particules ancrees a l'ecran viennent d'etre placees dans la liste de trace :
	; leur rectangle est releve ICI, pour decrire exactement la couche de ce pas. Un test
	; de compteur quand il n'en vit aucune.
	$g_bEngineScreenRect = Particle_GetScreenAnchoredBounds($g_fEngineScreenLeft, $g_fEngineScreenTop, _
			$g_fEngineScreenRight, $g_fEngineScreenBottom)
	; Tweens et delais avancent du MEME pas que les particules : Tweenie et Delayer
	; tournent a baseFPS = 30, exactement $CFG_SIM_FPS. Ils ne coutent rien quand
	; aucun objet d'affichage n'est vivant (un test de compteur chacun).
	Tween_Update($fStep)
	Delayer_Update($fStep)
	GfxPerf_End($PERF_UPDATE)

	; 3. Emission des particules ELARGIES dans la base de la chaine de glow.
	GfxPerf_Begin($PERF_FLUSH)
	If $bGlow Then Renderer_DrawGlowParticles()
	GfxPerf_End($PERF_FLUSH)

	; 4. Chaine de flou + remontee des halos dans le backbuffer.
	Renderer_ComposeFrame($bGlow)

	; 5. Coeur net des particules, trace PAR-DESSUS les halos.
	GfxPerf_Begin($PERF_ADD)
	Renderer_DrawSharpParticles()
	; 5 bis. Les objets d'affichage de la brique "tween", PAR-DESSUS tout : ils sont dans
	;        la couche d'interface cote Flash (Const.DP_INTERF).
	Tween_DrawOverlays($g_hBackGfx)
	; 5 ter. La couche SOMBRE, que l'hote soustraira de la scene (US #1051). Un test de
	;        drapeau quand aucun cercle sombre n'a ete emis.
	Renderer_DrawDarkParticles()
	GfxPerf_End($PERF_ADD)

	; 6. Les couches s'arretent la : leur composition dans la scene revient a l'hote.
	Return True
EndFunc   ;==>Engine_Frame

; True quand plus rien ne vit dans aucun des trois pools : l'hote peut alors sauter
; la frame du moteur ET sa composition, sans meme effacer quoi que ce soit.
Func Engine_IsIdle()
	Return (Particle_GetCount() = 0 And Projectile_GetCount() = 0 And Tween_GetCount() = 0)
EndFunc   ;==>Engine_IsIdle

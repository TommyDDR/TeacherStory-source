#include-once
#include "Utils.au3"
#include "Renderer.au3"

; =====================================================================================
;  Projectile.au3
;  Second pool + seconde boucle, portage de Projectile.hx
;  (datas/TeacherStory/client/src/Projectile.hx).
;
;  POURQUOI UN SECOND POOL
;  -----------------------
;  Un projectile n'est PAS une particule, et la difference n'est pas de degre :
;
;    - sa trajectoire est pilotee par une CIBLE, pas par une vitesse. Il n'a ni gravite,
;      ni friction, ni sol ;
;    - il n'a ni vie ni fondu. Il meurt d'etre ARRIVE, et rien d'autre ne le tue ;
;    - il porte deux callbacks que la particule n'a pas sous cette forme (onUpdate au sens
;      "recalculer la cible", onEnd au sens "arrive").
;
;  Le lui faire porter par le pool de particules aurait demande cinq champs et trois tests
;  de plus dans la boucle CHAUDE, payes par les centaines de particules de tous les effets,
;  pour trente projectiles au plus. BRIQUES-BLOQUANTES.md §6 prevoyait donc un second pool
;  et une seconde boucle : c'est ce fichier, et la boucle des particules n'a pas bouge
;  d'une ligne.
;
;  CE QUI EST PARTAGE, EN REVANCHE, C'EST LA LISTE DE TRACE. Un projectile emis est une
;  boite tournee comme une autre : memes sommets flottants dans $g_tQuadSharp, meme
;  couple (coeur, halo) tire de la palette, meme rendu. Les deux boucles ecrivent a la
;  suite dans la meme liste, dimensionnee au pire cas des deux pools reunis
;  ($CFG_QUAD_DRAW_MAX). Le rendu ne sait pas d'ou vient une boite, et n'a rien a savoir.
;
;  ORDRE DE LA BOUCLE - IL N'EST PAS INTUITIF, ET IL EST RECOPIE TEL QUEL
;  ---------------------------------------------------------------------
;  Projectile.hx, update() :
;
;      1. visible = (delay<=0) ; si delay>0 : delay -= tmod ; suivant
;      2. destroy = arrived               <- l'etat de la frame PRECEDENTE
;      3. si !arrived et moveFunc() : position = cible ; arrived = true
;      4. si destroy : retirer de la liste, detruire (ce qui appelle onEnd)
;         sinon      : rotation += dr, normalisee dans [-180,180[
;                      appliquer la position
;                      onUpdate()
;                      si pixel : arrondir x et y a l'entier
;
;  Consequence a ne pas "corriger" : UN PROJECTILE ARRIVE SURVIT UNE FRAME DE PLUS sur sa
;  cible avant d'etre detruit, parce que le drapeau lu en 2 est celui de la frame d'avant.
;  C'est une frame de plus a l'ecran, exactement sur la cible, et c'est le comportement du
;  SWF.
;
;  LE PAS DE SIMULATION
;  --------------------
;  Le source avance de `speed` par frame Flash et ne multiplie par `tmod` que le delai. Le
;  moteur, lui, simule en pas fractionnaires ($fStep en frames Flash, cf. Engine_Frame) :
;  le deplacement, la rotation et la montee de l'inertie angulaire sont donc multiplies par
;  $fStep, comme tout le reste du moteur. A $fStep = 1 - la cadence de simulation nominale -
;  les deux sont identiques au bit pres.
;
;  LES CALLBACKS SONT DES RECETTES TYPEES, PAS DES CLOTURES
;  --------------------------------------------------------
;  Meme reponse que pour l'onBounce des particules et pour leur onUpdate : un discriminant
;  par projectile, lu au moment ou il se declenche, et une branche ecrite en dur. Aucun
;  Call() - il coute ~7 us en AutoIt.
;
;  DUREE DE VIE
;  ------------
;  Les projectiles vivants occupent [0 .. count-1], la mort est traitee par compactage en
;  place pendant la boucle : le survivant suivant ecrase le trou. Meme modele que le pool
;  de particules, sans free-list ni trous.
; =====================================================================================

; ---- Les trois modes de deplacement (moveFunc du source) -----------------------------
Global Const $PRJ_LINEAR  = 0                      ; setLinear() : le defaut du constructeur
Global Const $PRJ_EASEOUT = 1                      ; setEaseOut() : decelere a l'approche
Global Const $PRJ_HOMING  = 2                      ; setHoming() : inertie angulaire

; ---- Recettes de mise a jour (le p.onUpdate du source) -------------------------------
Global Const $PRJ_UPD_NONE  = 0                    ; aucune : le cas de paper
Global Const $PRJ_UPD_MOUSE = 1                    ; projHoming : la cible SUIT LE CURSEUR
; projLaunch et projObject : la CLOCHE. Le source ecrit `p.y -= sin(progress()*3.14)*h`
; DANS l'onUpdate, donc APRES `p.y = p.ry` - c'est un decalage d'AFFICHAGE et rien d'autre,
; qui ne s'accumule pas et ne touche pas la trajectoire. Il est donc applique a l'EMISSION,
; comme le tremblement de hello cote particules, et $g_aJY garde la position au sol.
Global Const $PRJ_UPD_ARC   = 2

; ---- Recettes de fin (le p.onEnd du source) ------------------------------------------
Global Const $PRJ_END_NONE = 0                     ; aucune : le cas de paper
Global Const $PRJ_END_HIT  = 1                     ; projHoming : hit(x, y, col, 0.5)
; projHit : le projectile mourant devient un DEBRIS qui retombe. C'est le seul onEnd de
; Fx.hx qui lise le projectile lui-meme (`graphics.copyFrom(pr.graphics)`), d'ou une
; recette et non un appel de l'emetteur - a l'instant ou elle se declenche, l'index du
; projectile est encore valide et ses champs sont sa "graphics".
Global Const $PRJ_END_PROJHIT = 2

; ---- Le pool, en SoA comme celui des particules --------------------------------------
Global $g_aJX[$CFG_MAX_PROJECTILES]                ; rx du source (la position REELLE)
Global $g_aJY[$CFG_MAX_PROJECTILES]
Global $g_aJTX[$CFG_MAX_PROJECTILES]               ; cible
Global $g_aJTY[$CFG_MAX_PROJECTILES]
Global $g_aJSpeed[$CFG_MAX_PROJECTILES]
Global $g_aJDelay[$CFG_MAX_PROJECTILES]
Global $g_aJRotation[$CFG_MAX_PROJECTILES]         ; en RADIANS, comme les particules
Global $g_aJRotSpeed[$CFG_MAX_PROJECTILES]         ; dr, en radians / frame Flash
Global $g_aJBoxW[$CFG_MAX_PROJECTILES]             ; drawBox(w,h) - l'echelle y est repliee
Global $g_aJBoxH[$CFG_MAX_PROJECTILES]
Global $g_aJColor[$CFG_MAX_PROJECTILES]            ; slot de palette (variante + couleur)
Global $g_aJAlpha[$CFG_MAX_PROJECTILES]            ; alpha du remplissage, CONSTANT
Global $g_aJMode[$CFG_MAX_PROJECTILES]             ; $PRJ_LINEAR / _EASEOUT / _HOMING
Global $g_aJAng[$CFG_MAX_PROJECTILES]              ; $PRJ_HOMING : l'angle courant
Global $g_aJAngRecal[$CFG_MAX_PROJECTILES]         ; $PRJ_HOMING : la vitesse de recalage
Global $g_aJArrived[$CFG_MAX_PROJECTILES]          ; arrive a la frame PRECEDENTE
Global $g_aJUpdMode[$CFG_MAX_PROJECTILES]          ; $PRJ_UPD_*
Global $g_aJEndMode[$CFG_MAX_PROJECTILES]          ; $PRJ_END_*
; p.pixel : accrochage de la position AFFICHEE au pixel. Le source arrondit p.x et p.y - les
; proprietes d'affichage - et JAMAIS rx / ry, la position reelle. La trajectoire reste donc
; fractionnaire et seul le trace est accroche : c'est un arrondi a l'emission, pas dans
; l'integration. projDots est son seul client, et c'est le seul p.pixel = true du fichier
; (les deux autres usages, chez orb, sont des particules et valent false).
Global $g_aJPixel[$CFG_MAX_PROJECTILES]
; La couleur que la recette de fin repasse a l'effet qu'elle declenche. C'est un index de
; COULEUR (ou -1), pas un slot : Fx_Hit() resout lui-meme sa propre variante.
Global $g_aJEndColor[$CFG_MAX_PROJECTILES]
; totalDist du source, fige par setTarget, et le seul denominateur de progress(). Il
; n'existait pas tant que personne ne le lisait (cf. BRIQUES-BLOQUANTES.md §6) : $PRJ_UPD_ARC
; est le premier - et le seul - a le lire.
Global $g_aJTotalDist[$CFG_MAX_PROJECTILES]
; L'amplitude de la recette de mise a jour. $PRJ_UPD_ARC y lit la HAUTEUR de sa cloche, le
; `h` que les deux effets calculent chacun a leur facon (curv*rnd(30,40) pour projLaunch,
; 25*curve pour projObject). Meme regime que les deux amplitudes de $PUPD_JITTER cote
; particules : par projectile, et lue dans la seule branche qui la consomme.
Global $g_aJUpdAmp[$CFG_MAX_PROJECTILES]
; Le p.filters = [ GlowFilter(...) ] du source, comme $g_aPGlow cote particules (cf. le
; pave "HALO PAR PARTICULE" de Particle.au3). Pose par Projectile_SetGlow() pour les seuls
; emetteurs dont le source ecrit un GlowFilter COLORE : projHoming, projLines, projDots.
; projLaunch et projObject posent un GlowFilter NOIR (0x0), invisible dans une composition
; additive, et paper des DropShadowFilter : aucun des trois n'a de halo.
Global $g_aJGlow[$CFG_MAX_PROJECTILES]

Global $g_iProjectileCount = 0

; Nombre de projectiles a halo vivants. Meme contrat que $g_iGlowLiveCount cote
; particules : increment au SetGlow, decrement a la mort, jamais de recomptage. Lu par le
; moteur pour decider si la chaine de flou tourne (Projectile_AnyGlow).
Global $g_iJGlowLiveCount = 0

; Bornes de culling, meme valeur et meme role que la marge du pool de particules. Elle
; est redeclaree ici plutot qu'empruntee : ce fichier n'inclut pas Particle.au3, les deux
; pools etant strictement independants.
Global Const $PROJ_CULL_MARGIN = 8

; Le curseur, en coordonnees LOGIQUES. C'est l'etat que lit $PRJ_UPD_MOUSE - il est
; GLOBAL, la recette n'a donc aucun champ par projectile a porter. Pose une fois par frame
; par l'application (Engine_SetMouse), jamais lu ailleurs.
Global $g_fProjMouseX = $CFG_LOGICAL_WIDTH / 2
Global $g_fProjMouseY = $CFG_LOGICAL_HEIGHT / 2

; =====================================================================================
;  CREATION
; =====================================================================================

; Les DEUX TIRAGES DU CONSTRUCTEUR, sortis de Projectile_Spawn() et non caches dedans.
;
; Le constructeur du source tire `ang` et `angRecalSpeed` pour TOUT projectile, guide ou
; non, et il les tire a un endroit precis de la sequence : apres l'argument `spd` (evalue
; avant l'appel) et avant tout ce que l'effet fait ensuite. Les laisser dans
; Projectile_Spawn() les repousserait apres les tirages de la boite, et l'ordre du hasard
; ne serait plus comparable ligne a ligne avec le Haxe - la regle de PORTAGE-FX §6 etape 3.
; Chaque emetteur les appelle donc lui-meme, a la position exacte du constructeur, et
; passe les deux valeurs a Projectile_Spawn().
Func Projectile_RndAngle()
	Return Random(0, $CFG_PROJ_ANG_START)          ; ang = Math.random()*6.28
EndFunc   ;==>Projectile_RndAngle

Func Projectile_RndAngRecal()
	Return $CFG_PROJ_RECAL_BASE + Random(0, $CFG_PROJ_RECAL_RND)
EndFunc   ;==>Projectile_RndAngRecal

; Cree un projectile. Retourne l'index alloue, ou -1 si le pool est plein (le projectile
; est alors simplement ignore : jamais de reallocation a chaud, comme pour les particules).
;
;  $fSpeed    : la vitesse du source, en pixels par frame Flash.
;  $fBoxW / $fBoxH : les dimensions de drawBox() AVANT rotation. Une echelle CONSTANTE se
;               replie ici (cf. Fx_Paper et son scaleY) : le moteur applique de toute facon
;               l'echelle aux demi-dimensions avant de tourner.
;  $fRotation : en RADIANS. $PRJ_HOMING l'ecrase des la premiere frame par son angle.
;  $fRotSpeed : dr, en radians par frame Flash.
;  $fAng / $fAngRecal : les deux tirages du constructeur (cf. les deux fonctions ci-dessus).
;               Sans defaut, et c'est voulu : ils rappellent a l'emetteur qu'il doit les
;               consommer au bon endroit de sa sequence.
;
; La cible est posee a part par Projectile_SetTarget() : le source fait pareil, et c'est
; setTarget qui figerait totalDist s'il servait a quelqu'un (cf. plus bas).
Func Projectile_Spawn($fX, $fY, $fSpeed, $fBoxW, $fBoxH, $iColor, $fAlpha, _
		$fRotation, $fRotSpeed, $fDelay, $iMode, $fAng, $fAngRecal)

	If $g_iProjectileCount >= $CFG_MAX_PROJECTILES Then Return -1
	Local $i = $g_iProjectileCount

	$g_aJX[$i] = $fX
	$g_aJY[$i] = $fY
	; Cible par defaut : le point de depart. Un projectile sans setTarget est donc
	; immediatement arrive, ce qui est aussi ce que fait le source (tx et ty y valent 0 et
	; la distance tombe a zero des que le projectile passe dessus) - mais ici sans le faire
	; d'abord traverser toute la scene.
	$g_aJTX[$i] = $fX
	$g_aJTY[$i] = $fY
	; totalDist = 1 dans le constructeur du source, et non 0 : progress() divise par lui,
	; et un projectile sans setTarget doit rendre une valeur finie.
	$g_aJTotalDist[$i] = 1
	$g_aJUpdAmp[$i] = 0
	$g_aJSpeed[$i] = $fSpeed
	$g_aJDelay[$i] = $fDelay
	$g_aJRotation[$i] = $fRotation
	$g_aJRotSpeed[$i] = $fRotSpeed
	$g_aJBoxW[$i] = $fBoxW
	$g_aJBoxH[$i] = $fBoxH
	$g_aJColor[$i] = $iColor
	$g_aJAlpha[$i] = $fAlpha
	$g_aJMode[$i] = $iMode
	$g_aJArrived[$i] = False
	$g_aJUpdMode[$i] = $PRJ_UPD_NONE
	$g_aJEndMode[$i] = $PRJ_END_NONE
	$g_aJEndColor[$i] = -1
	; pixel = false dans le constructeur du source, et c'est l'INVERSE du constructeur de
	; Particle, ou il vaut true. Les deux classes ne partagent pas ce defaut.
	$g_aJPixel[$i] = False
	; Pas de halo par defaut : p.filters est vide tant que l'emetteur n'y pose rien.
	$g_aJGlow[$i] = False

	; L'inertie angulaire, tiree par l'appelant a la position du constructeur. Les deux
	; champs ne sont lus que par $PRJ_HOMING, mais ils sont tires pour tous : c'est ce que
	; fait le source, et sauter les tirages decalerait toute la suite du hasard.
	$g_aJAng[$i] = $fAng
	$g_aJAngRecal[$i] = $fAngRecal

	$g_iProjectileCount = $i + 1
	Return $i
EndFunc   ;==>Projectile_Spawn

; Pose la CIBLE d'un projectile deja cree, et fige totalDist avec elle.
;
; totalDist EST MESURE DEPUIS startX / startY DU SOURCE, PAS DEPUIS LA POSITION COURANTE.
; Les deux coincident ici parce que setTarget n'est appele que par un emetteur, sur un
; projectile qui vient de naitre et n'a donc pas encore bouge - $g_aJX / $g_aJY y valent
; encore le point de depart. Le pool ne porte pas de champ startX pour cela : il ne servirait
; qu'a un setTarget en vol, qu'aucun effet de Fx.hx ne fait. La seule cible reecrite en vol
; est celle de $PRJ_UPD_MOUSE, qui ecrit $g_aJTX directement et ne lit jamais progress().
Func Projectile_SetTarget($iIndex, $fTx, $fTy)
	If $iIndex < 0 Then Return                     ; pool plein : Projectile_Spawn a rendu -1
	$g_aJTX[$iIndex] = $fTx
	$g_aJTY[$iIndex] = $fTy
	Local $fDx = $g_aJX[$iIndex] - $fTx
	Local $fDy = $g_aJY[$iIndex] - $fTy
	$g_aJTotalDist[$iIndex] = Sqrt($fDx * $fDx + $fDy * $fDy)
EndFunc   ;==>Projectile_SetTarget

; Distance restante a la cible - le tdist() du source. Lue par les emetteurs qui en tirent
; leur vitesse (projLaunch : `speed = tdist()>40 ? 2 : 1`), jamais par la boucle, qui calcule
; la sienne au carre dans chaque moveFunc.
Func Projectile_TDist($iIndex)
	If $iIndex < 0 Then Return 0
	Local $fDx = $g_aJTX[$iIndex] - $g_aJX[$iIndex]
	Local $fDy = $g_aJTY[$iIndex] - $g_aJY[$iIndex]
	Return Sqrt($fDx * $fDx + $fDy * $fDy)
EndFunc   ;==>Projectile_TDist

; Change la VITESSE d'un projectile deja cree. projHoming en a besoin : le source pose 3 au
; constructeur puis rnd(2,3) trois lignes plus bas, et le tirage a lieu APRES celui du
; delai. Les deux affectations sont donc separees par un tirage, elles ne peuvent pas
; fusionner en un seul argument.
Func Projectile_SetSpeed($iIndex, $fSpeed)
	If $iIndex < 0 Then Return
	$g_aJSpeed[$iIndex] = $fSpeed
EndFunc   ;==>Projectile_SetSpeed

; Change l'INERTIE DE ROTATION d'un projectile deja cree (son p.dr), en RADIANS par frame
; Flash. Les deux lancers en cloche en ont besoin pour la meme raison que projHoming a besoin
; de Projectile_SetSpeed : le source pose leur dr APRES un tirage qui suit le constructeur
; (la hauteur de cloche pour projLaunch), les deux affectations ne peuvent donc pas fusionner
; en un seul argument sans deranger l'ordre du hasard.
Func Projectile_SetRotSpeed($iIndex, $fRotSpeed)
	If $iIndex < 0 Then Return
	$g_aJRotSpeed[$iIndex] = $fRotSpeed
EndFunc   ;==>Projectile_SetRotSpeed

; Lit la "graphics" d'un projectile - les quatre champs qu'y a mis drawBox. Seul
; Fx.projHit s'en sert (`graphics.copyFrom(pr.graphics)`), et seulement depuis la recette
; $PRJ_END_PROJHIT, ou l'index est encore valide.
Func Projectile_GetBoxW($iIndex)
	Return $g_aJBoxW[$iIndex]
EndFunc   ;==>Projectile_GetBoxW

Func Projectile_GetBoxH($iIndex)
	Return $g_aJBoxH[$iIndex]
EndFunc   ;==>Projectile_GetBoxH

Func Projectile_GetColor($iIndex)
	Return $g_aJColor[$iIndex]
EndFunc   ;==>Projectile_GetColor

Func Projectile_GetAlpha($iIndex)
	Return $g_aJAlpha[$iIndex]
EndFunc   ;==>Projectile_GetAlpha

; Accroche la position AFFICHEE d'un projectile au pixel (son p.pixel). La trajectoire,
; elle, reste fractionnaire : le source arrondit p.x et p.y, jamais rx et ry.
Func Projectile_SetPixel($iIndex, $bPixel)
	If $iIndex < 0 Then Return
	$g_aJPixel[$iIndex] = $bPixel
EndFunc   ;==>Projectile_SetPixel

; Retarde le depart d'un projectile deja cree (son p.delay), en images de simulation :
; les postillons de l'original partent a i * 0.5 image d'ecart (issue #1136).
Func Projectile_SetDelay($iIndex, $fDelayFrames)
	If $iIndex < 0 Then Return
	$g_aJDelay[$iIndex] = $fDelayFrames
EndFunc   ;==>Projectile_SetDelay

; Donne une RECETTE DE MISE A JOUR a un projectile deja cree (son p.onUpdate). $fAmp est
; l'amplitude que la recette consomme : la hauteur de la cloche pour $PRJ_UPD_ARC, rien
; pour $PRJ_UPD_MOUSE, qui n'a aucun etat par projectile a porter.
Func Projectile_SetUpdate($iIndex, $iMode, $fAmp = 0)
	If $iIndex < 0 Then Return
	$g_aJUpdMode[$iIndex] = $iMode
	$g_aJUpdAmp[$iIndex] = $fAmp
EndFunc   ;==>Projectile_SetUpdate

; Donne une RECETTE DE FIN a un projectile deja cree (son p.onEnd). $iColor est l'index de
; couleur que la recette repassera a l'effet qu'elle declenche, -1 pour la couleur courante.
Func Projectile_SetEnd($iIndex, $iMode, $iColor = -1)
	If $iIndex < 0 Then Return
	$g_aJEndMode[$iIndex] = $iMode
	$g_aJEndColor[$iIndex] = $iColor
EndFunc   ;==>Projectile_SetEnd

; TEMPS DE VOL, en ms, d'un projectile lance de (from) vers (to) a $fSpeed unites de
; couche par frame de simulation. Le moteur ne notifie pas l'arrivee : un appelant qui
; doit enchainer DESSUS (une perte de vie a l'impact, un son de choc) n'a que cette
; estimation, et elle est exacte -- la trajectoire est LINEAIRE et a vitesse constante,
; la cloche de $PRJ_UPD_ARC ne deplace que le RENDU, pas le point courant. Le projectile
; meurt une frame apres son arrivee (cf. Projectile_UpdateAndEmit), d'ou le +1.
;
; Vit ici et non chez ses appelants : deux mises en scene s'en servent deja (le rappel
; a l'ordre de James, US #802, et les sept attaques a projectile des eleves, US #1009),
; et le +1 est un detail de CETTE boucle.
Func Projectile_EstimateFlightMs($iFromX, $iFromY, $iToX, $iToY, $fSpeed)
	If $fSpeed <= 0 Then Return 0
	Local $fDist = Sqrt(($iToX - $iFromX) * ($iToX - $iFromX) + ($iToY - $iFromY) * ($iToY - $iFromY))
	Local $iFrames = Ceiling($fDist / $fSpeed) + 1
	Return Int($iFrames * 1000 / $CFG_SIM_FPS)
EndFunc   ;==>Projectile_EstimateFlightMs

; Donne un HALO a un projectile deja cree : le p.filters = [ GlowFilter(colore) ] du
; source. Meme contrat que Particle_SetGlow.
Func Projectile_SetGlow($iIndex)
	If $iIndex < 0 Then Return
	$g_aJGlow[$iIndex] = True
	$g_iJGlowLiveCount += 1
EndFunc   ;==>Projectile_SetGlow

; Le drapeau de halo herite par Fx_ProjHit : le debris reprend pr.filters avec la
; "graphics" du mourant, exactement comme Projectile_GetBoxW et ses voisins.
Func Projectile_GetGlow($iIndex)
	Return $g_aJGlow[$iIndex]
EndFunc   ;==>Projectile_GetGlow

; Meme role que Particle_AnyGlow : la chaine de flou du moteur est derriere ce test.
Func Projectile_AnyGlow()
	Return $g_iJGlowLiveCount > 0
EndFunc   ;==>Projectile_AnyGlow

; Vide le pool (touche num -).
;
; ECART ASSUME AVEC clearAll() DU SOURCE, ET IL EST VOULU : le source detruit chaque
; projectile par destroy(), donc il DECLENCHE tous les onEnd - vider le pool de projHoming
; y seme trente impacts. Ici la touche num - est la touche "vider" : elle doit vider, pas
; repeupler l'ecran de particules. Les recettes de fin ne sont donc pas jouees.
Func Projectile_Clear()
	$g_iProjectileCount = 0
	$g_iJGlowLiveCount = 0
EndFunc   ;==>Projectile_Clear

; Reteinte TOUS les projectiles vivants (touche num +), en preservant leur variante.
; Meme contrat que Particle_SetAllColor.
Func Projectile_SetAllColor($iColor)
	For $i = 0 To $g_iProjectileCount - 1
		$g_aJColor[$i] = Palette_Slot(Palette_Variant($g_aJColor[$i]), $iColor)
	Next
EndFunc   ;==>Projectile_SetAllColor

Func Projectile_GetCount()
	Return $g_iProjectileCount
EndFunc   ;==>Projectile_GetCount

; Meme decalage que Particle_ShiftAll, position et cible (issue #1179).
Func Projectile_ShiftAll($fDx, $fDy)
	For $i = 0 To $g_iProjectileCount - 1
		$g_aJX[$i] += $fDx
		$g_aJY[$i] += $fDy
		$g_aJTX[$i] += $fDx
		$g_aJTY[$i] += $fDy
	Next
EndFunc   ;==>Projectile_ShiftAll

; Pose la position du curseur en coordonnees LOGIQUES. Lue par $PRJ_UPD_MOUSE.
Func Projectile_SetMouse($fX, $fY)
	$g_fProjMouseX = $fX
	$g_fProjMouseY = $fY
EndFunc   ;==>Projectile_SetMouse

; =====================================================================================
;  MISE A JOUR + EMISSION
;
;  Une seule passe fait tout, comme pour les particules : delai, deplacement, arrivee,
;  destruction, compactage et ecriture des quatre sommets dans le batch de rendu.
;
;  A APPELER APRES Particle_UpdateAndEmit(), dans le meme pas de simulation : les deux
;  ecrivent a la suite dans la meme liste de trace, et Renderer_ResetDrawList() doit avoir
;  eu lieu avant les deux.
;
;  $fStep est en frames Flash, exactement comme pour les particules.
; =====================================================================================
Func Projectile_UpdateAndEmit($fStep, $bEmit)
	Local $iCount = $g_iProjectileCount
	If $iCount = 0 Then Return

	Local $j = 0                                   ; curseur d'ecriture (compactage)

	Local $iCullMinX = -$PROJ_CULL_MARGIN
	Local $iCullMinY = -$PROJ_CULL_MARGIN
	Local $iCullMaxX = $CFG_LOGICAL_WIDTH + $PROJ_CULL_MARGIN
	Local $iCullMaxY = $CFG_LOGICAL_HEIGHT + $PROJ_CULL_MARGIN

	; Toutes les variables de travail hors de la boucle, meme raison que dans
	; Particle_UpdateAndEmit : un Local dans un corps de boucle re-cree l'entree de portee
	; a chaque tour.
	Local $fDelay, $fX, $fY, $fTx, $fTy, $fDist, $fAng, $fSpeed, $fMove
	Local $bArrived, $bDestroy, $fRecal, $fDelta, $fRot, $fCos, $fSin
	Local $iColor, $iA, $iAG, $iSlot, $iBase, $fHW, $fHH, $fXc, $fXs, $fYc, $fYs
	Local $fDrawDY, $fProgress                     ; $PRJ_UPD_ARC : le decalage d'affichage

	For $i = 0 To $iCount - 1

		; ---- 1. delai --------------------------------------------------------------
		; Decremente APRES le test cote source (`p.visible = p.delay<=0` puis
		; `if( p.delay>0 ) { p.delay-=tmod ; continue }`) : c'est l'INVERSE de la boucle
		; des particules, qui decremente d'abord. Un projectile a delay=1 avec step=1
		; passe donc encore une frame invisible, la ou une particule serait deja simulee.
		; Les deux fichiers de la bibliotheque different vraiment sur ce point.
		$fDelay = $g_aJDelay[$i]
		If $fDelay > 0 Then
			$g_aJDelay[$j] = $fDelay - $fStep
			If $j <> $i Then Projectile_MoveSlot($i, $j)
			$j += 1
			ContinueLoop                           ; invisible : ni deplace ni emis
		EndIf

		; ---- 2. l'etat de la frame PRECEDENTE --------------------------------------
		$bArrived = $g_aJArrived[$i]
		$bDestroy = $bArrived

		; ---- 3. deplacement --------------------------------------------------------
		$fX = $g_aJX[$i]
		$fY = $g_aJY[$i]
		$fRot = $g_aJRotation[$i]
		If Not $bArrived Then
			$fTx = $g_aJTX[$i]
			$fTy = $g_aJTY[$i]
			$fSpeed = $g_aJSpeed[$i]
			$fMove = $fSpeed * $fStep

			; LES TROIS moveFunc DU SOURCE NE SONT PAS SYMETRIQUES sur le point qui compte,
			; l'instant ou tdist() est appele : _linear et _homing le font APRES avoir bouge
			; rx et ry, _easeOut le lit UNE FOIS AVANT et reutilise cette meme valeur pour
			; la vitesse et pour l'arrivee. Chaque branche calcule donc sa propre distance,
			; et aucune racine n'est prise pour rien.
			Switch $g_aJMode[$i]
				Case $PRJ_HOMING
					; _homing() du source, dans son ordre exact :
					;     ang += angRecalSpeed * angDist(ang, tang())
					;     angRecalSpeed += 0.003 + speed*0.005   (plafonne a 1)
					;     ang = normAng(ang)
					;     rx += cos(ang)*speed ; ry += sin(ang)*speed
					;     rotation = deg(ang)
					$fAng = $g_aJAng[$i]
					$fRecal = $g_aJAngRecal[$i]
					$fDelta = Projectile_AngDist($fAng, Utils_ATan2($fTy - $fY, $fTx - $fX))
					$fAng += $fRecal * $fDelta * $fStep
					$fRecal += ($CFG_PROJ_RECAL_GAIN + $fSpeed * $CFG_PROJ_RECAL_SPD) * $fStep
					If $fRecal > $CFG_PROJ_RECAL_MAX Then $fRecal = $CFG_PROJ_RECAL_MAX
					$fAng = Projectile_NormAng($fAng)
					$g_aJAng[$j] = $fAng
					$g_aJAngRecal[$j] = $fRecal
					$fX += Cos($fAng) * $fMove
					$fY += Sin($fAng) * $fMove
					; L'orientation SUIT la trajectoire, elle n'est pas figee a l'emission.
					$fRot = $fAng
					; `if( speed>=tdist() )` : le source appelle tdist() APRES avoir bouge
					; rx et ry. Tester la distance d'avant le pas ferait arriver le
					; projectile une frame trop tard - et un missile guide qui rate sa
					; cible d'un cheveu repartirait pour un tour complet.
					If $fMove * $fMove >= ($fTx - $fX) * ($fTx - $fX) + ($fTy - $fY) * ($fTy - $fY) Then _
							$bArrived = True

				Case $PRJ_EASEOUT
					; _easeOut() : s = max(0.5, min(tdist()/5, speed)), arrive a
					; tdist() <= 0.5. La vitesse tombe a l'approche au lieu de sauter sur
					; la cible - et le test d'arrivee ne porte PAS sur la vitesse.
					$fDist = Sqrt(($fTx - $fX) * ($fTx - $fX) + ($fTy - $fY) * ($fTy - $fY))
					$fSpeed = $fDist / $CFG_PROJ_EASE_DIV
					If $fSpeed > $g_aJSpeed[$i] Then $fSpeed = $g_aJSpeed[$i]
					If $fSpeed < $CFG_PROJ_EASE_MIN Then $fSpeed = $CFG_PROJ_EASE_MIN
					$fAng = Utils_ATan2($fTy - $fY, $fTx - $fX)
					$fX += Cos($fAng) * $fSpeed * $fStep
					$fY += Sin($fAng) * $fSpeed * $fStep
					If $fDist <= $CFG_PROJ_EASE_MIN Then $bArrived = True

				Case Else
					; _linear() : avance de speed vers la cible, arrive quand speed >= tdist().
					; L'orientation n'est PAS touchee - projLines la fige a l'emission.
					$fAng = Utils_ATan2($fTy - $fY, $fTx - $fX)
					$fX += Cos($fAng) * $fMove
					$fY += Sin($fAng) * $fMove
					; Comme le mode guide : tdist() est appele APRES le pas. Le test est
					; ecrit au CARRE pour eviter une racine de plus par projectile et par
					; frame - il est strictement equivalent, les deux membres etant positifs.
					If $fMove * $fMove >= ($fTx - $fX) * ($fTx - $fX) + ($fTy - $fY) * ($fTy - $fY) Then _
							$bArrived = True
			EndSwitch

			; Arrive : la position est CLOUEE sur la cible, pas laissee ou le pas l'a mise.
			If $bArrived Then
				$fX = $fTx
				$fY = $fTy
			EndIf
		EndIf

		; ---- 4. destruction, ou survie ---------------------------------------------
		If $bDestroy Then
			; Le projectile etait deja arrive a la frame precedente : il a passe sa frame
			; de plus sur la cible, il part maintenant. Le slot n'est PAS recopie - c'est
			; le compactage : le survivant suivant l'ecrasera.
			Switch $g_aJEndMode[$i]
				Case $PRJ_END_HIT
					; onEnd de projHoming : hit(p.x, p.y, col, 0.5). Le premier pont entre
					; les deux pools - un projectile qui meurt seme des particules.
					Fx_Hit($fX, $fY, $g_aJEndColor[$i], $CFG_PROJHOMING_HIT_ALPHA)
				Case $PRJ_END_PROJHIT
					; Fx.projHit(pr) : l'impact PUIS le debris qui reprend le visuel du
					; projectile. L'index $i est encore intact - le compactage n'ecrit qu'en
					; $j, et $j <= $i - donc l'emetteur peut lire la "graphics" du mourant.
					Fx_ProjHit($i, $fX, $fY)
			EndSwitch
			If $g_aJGlow[$i] Then $g_iJGlowLiveCount -= 1
			ContinueLoop
		EndIf

		; rotation += dr. La normalisation dans [-180,180[ du source ne sert qu'a garder
		; une propriete Flash lisible : ici l'angle ne sert qu'a un Cos et un Sin, qui sont
		; periodiques. Elle n'est donc pas reproduite, et rien n'en depend.
		$fRot += $g_aJRotSpeed[$i] * $fStep

		; ---- ecriture compactee ----------------------------------------------------
		$g_aJX[$j] = $fX
		$g_aJY[$j] = $fY
		$g_aJRotation[$j] = $fRot
		$g_aJArrived[$j] = $bArrived
		$iColor = $g_aJColor[$i]
		If $j <> $i Then
			; Champs constants : recopies uniquement apres une mort. Les deux champs de
			; l'inertie angulaire viennent d'etre ecrits en $j par la branche guidee.
			$g_aJTX[$j] = $g_aJTX[$i]
			$g_aJTY[$j] = $g_aJTY[$i]
			$g_aJSpeed[$j] = $g_aJSpeed[$i]
			$g_aJDelay[$j] = 0
			$g_aJRotSpeed[$j] = $g_aJRotSpeed[$i]
			$g_aJBoxW[$j] = $g_aJBoxW[$i]
			$g_aJBoxH[$j] = $g_aJBoxH[$i]
			$g_aJColor[$j] = $iColor
			$g_aJAlpha[$j] = $g_aJAlpha[$i]
			$g_aJMode[$j] = $g_aJMode[$i]
			$g_aJUpdMode[$j] = $g_aJUpdMode[$i]
			$g_aJEndMode[$j] = $g_aJEndMode[$i]
			$g_aJEndColor[$j] = $g_aJEndColor[$i]
			$g_aJPixel[$j] = $g_aJPixel[$i]
			$g_aJTotalDist[$j] = $g_aJTotalDist[$i]
			$g_aJUpdAmp[$j] = $g_aJUpdAmp[$i]
			$g_aJGlow[$j] = $g_aJGlow[$i]
		EndIf

		; ---- recette de mise a jour (le p.onUpdate du source) -----------------------
		; Position exacte du source : APRES l'application de la position, donc apres
		; l'ecriture ci-dessus. Elle ecrit la CIBLE, pas la position : le projectile s'y
		; dirigera a la frame suivante.
		$fDrawDY = 0
		Switch $g_aJUpdMode[$i]
			Case $PRJ_UPD_MOUSE
				; onUpdate de projHoming : la cible est le curseur, recalculee a chaque
				; frame. Le setTarget de l'emetteur est donc ecrase des la premiere.
				$g_aJTX[$j] = $g_fProjMouseX
				$g_aJTY[$j] = $g_fProjMouseY
			Case $PRJ_UPD_ARC
				; onUpdate de projLaunch et projObject : `p.y -= sin(progress()*3.14)*h`.
				;
				; progress() = arrived ? 1 : 1 - tdist()/totalDist. Le sinus vaut donc 0 aux
				; deux bouts et 1 a mi-course : le projectile decolle, culmine, retombe
				; exactement sur sa cible.
				;
				; LE 3.14 EST CELUI DU SOURCE, PAS PI. Il ecourte la cloche de 0.05 % : le
				; sinus n'est pas tout a fait revenu a zero a l'arrivee. C'est invisible et
				; c'est conserve, comme le 3.1416 de normAng.
				;
				; LE DECALAGE NE TOUCHE PAS $g_aJY : le source ecrit p.y, l'ordonnee
				; d'AFFICHAGE, qui est reecrite depuis ry a chaque frame. L'ecrire dans la
				; position stockee ferait grimper le projectile sans retour.
				; Un totalDist nul (cible posee sur le depart) rendrait une division par zero
				; la ou le source rend l'infini : la cloche est alors sans objet, on prend le
				; meme raccourci que pour un projectile arrive.
				If $bArrived Or $g_aJTotalDist[$i] <= 0 Then
					$fProgress = 1
				Else
					$fProgress = 1 - Sqrt(($fTx - $fX) * ($fTx - $fX) + ($fTy - $fY) * ($fTy - $fY)) _
							/ $g_aJTotalDist[$i]
				EndIf
				$fDrawDY = -Sin($fProgress * $CFG_PROJ_ARC_PI) * $g_aJUpdAmp[$i]
		EndSwitch
		$j += 1

		; ---- emission dans la liste de trace ----------------------------------------
		If Not $bEmit Then ContinueLoop

		; La cloche est un decalage d'AFFICHAGE : elle entre ici, apres l'ecriture compactee,
		; et jamais dans $g_aJY. Elle vaut 0 pour tous les projectiles sans recette d'arc.
		$fY += $fDrawDY

		If $fX < $iCullMinX Or $fX > $iCullMaxX Or $fY < $iCullMinY Or $fY > $iCullMaxY Then _
				ContinueLoop

		$iA = Int($g_aJAlpha[$i] * 255 + 0.5)
		If $iA < 1 Then ContinueLoop               ; totalement transparent
		If $iA > 255 Then $iA = 255

		; p.pixel : l'arrondi porte sur la position AFFICHEE et sur elle seule - $g_aJX et
		; $g_aJY viennent d'etre ecrits en fractionnaire, la trajectoire ne derive donc pas.
		; C'est exactement ce que fait le source, qui arrondit p.x / p.y et jamais rx / ry.
		If $g_aJPixel[$i] Then
			$fX = Int($fX)
			$fY = Int($fY)
		EndIf

		$fCos = Cos($fRot)
		$fSin = Sin($fRot)

		; Meme geometrie que les boites de particules : les quatre coins (-hw,-hh) ...
		; (-hw,+hh) tournes par (cos, sin). Cos et Sin sont recalcules a chaque frame et
		; non memorises : un projectile guide change d'orientation en permanence, et il y
		; en a trente, pas trois cents.
		$iSlot = $g_iDrawCount
		$iBase = $iSlot * 8
		$fHW = $g_aJBoxW[$i] * 0.5
		$fHH = $g_aJBoxH[$i] * 0.5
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

		; Le halo suit le drapeau PAR PROJECTILE, comme celui des particules suit
		; $g_aPGlow. La sentinelle 0 n'est pas optionnelle : la liste de trace est
		; partagee avec le pool de particules et survit aux frames sans simulation.
		If $g_aJGlow[$i] Then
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

			$iAG = $g_aiGlowAlphaLut[$iA]
			$g_aiDrawGlow[$iSlot] = $iAG * 0x1000000 + $g_aPaletteGlow[$iColor]
		Else
			$g_aiDrawGlow[$iSlot] = 0
		EndIf

		$g_iDrawCount = $iSlot + 1
	Next

	$g_iProjectileCount = $j
EndFunc   ;==>Projectile_UpdateAndEmit

; Recopie integrale d'un slot vers un autre. Utilisee uniquement pour les projectiles
; encore en delai (chemin froid), la boucle faisant sa propre recopie champ par champ.
; $g_aJDelay est ecrit par l'appelant AVANT l'appel : il n'est pas recopie ici.
Func Projectile_MoveSlot($iFrom, $iTo)
	$g_aJX[$iTo] = $g_aJX[$iFrom]
	$g_aJY[$iTo] = $g_aJY[$iFrom]
	$g_aJTX[$iTo] = $g_aJTX[$iFrom]
	$g_aJTY[$iTo] = $g_aJTY[$iFrom]
	$g_aJSpeed[$iTo] = $g_aJSpeed[$iFrom]
	$g_aJRotation[$iTo] = $g_aJRotation[$iFrom]
	$g_aJRotSpeed[$iTo] = $g_aJRotSpeed[$iFrom]
	$g_aJBoxW[$iTo] = $g_aJBoxW[$iFrom]
	$g_aJBoxH[$iTo] = $g_aJBoxH[$iFrom]
	$g_aJColor[$iTo] = $g_aJColor[$iFrom]
	$g_aJAlpha[$iTo] = $g_aJAlpha[$iFrom]
	$g_aJMode[$iTo] = $g_aJMode[$iFrom]
	$g_aJAng[$iTo] = $g_aJAng[$iFrom]
	$g_aJAngRecal[$iTo] = $g_aJAngRecal[$iFrom]
	$g_aJArrived[$iTo] = $g_aJArrived[$iFrom]
	$g_aJUpdMode[$iTo] = $g_aJUpdMode[$iFrom]
	$g_aJEndMode[$iTo] = $g_aJEndMode[$iFrom]
	$g_aJEndColor[$iTo] = $g_aJEndColor[$iFrom]
	$g_aJPixel[$iTo] = $g_aJPixel[$iFrom]
	$g_aJTotalDist[$iTo] = $g_aJTotalDist[$iFrom]
	$g_aJUpdAmp[$iTo] = $g_aJUpdAmp[$iFrom]
	$g_aJGlow[$iTo] = $g_aJGlow[$iFrom]
EndFunc   ;==>Projectile_MoveSlot

; =====================================================================================
;  ANGLES - les deux fonctions du mode guide
;
;  Elles sont recopiees telles quelles du source, y compris son 3.1416 : normAng() et
;  angDist() comparent a cette constante et non a Pi (cf. $CFG_PROJ_LIB_PI dans Utils.au3).
; =====================================================================================

; normAng() : ramene l'angle dans (-3.1416, 3.1416). Les deux boucles du source sont
; ASYMETRIQUES - la premiere teste `a >= 3.1416` et la seconde `a < -3.1416` - et le pas de
; correction est 3.1416*2. C'est recopie tel quel.
Func Projectile_NormAng($fAngle)
	While $fAngle >= $CFG_PROJ_LIB_PI
		$fAngle -= $CFG_PROJ_LIB_PI * 2
	WEnd
	While $fAngle < -$CFG_PROJ_LIB_PI
		$fAngle += $CFG_PROJ_LIB_PI * 2
	WEnd
	Return $fAngle
EndFunc   ;==>Projectile_NormAng

; angDist() : l'ecart oriente de a vers b.
;
; SA SECONDE BRANCHE EST FAUSSE DANS LE SOURCE, ET ELLE EST CONSERVEE. Quand l'ecart brut
; depasse un demi-tour, le source rend `abs(normAng(b) - normAng(a))` : une valeur ABSOLUE,
; donc toujours positive, la ou le sens de rotation devrait pouvoir etre negatif. Un
; missile dont la cible est loin derriere lui tourne donc toujours dans le meme sens.
; C'est visible sur projHoming - les projectiles s'enroulent tous dans le meme sens quand
; ils partent a contresens - et c'est le comportement du SWF.
Func Projectile_AngDist($fA, $fB)
	Local $fD = $fB - $fA
	If Abs($fD) <= $CFG_PROJ_LIB_PI Then Return $fD
	Return Abs(Projectile_NormAng($fB) - Projectile_NormAng($fA))
EndFunc   ;==>Projectile_AngDist

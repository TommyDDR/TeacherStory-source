#include-once
#include "StudentAnimTimeline.au3"

; Mises en scene des attaques d'eleves (US #1006).
;
; AVANT : une attaque d'eleve ne se voyait pas. StudentAttacks_ApplyAttack posait
; la popup du nom, puis retirait les points DANS LA MEME FRAME. Deux attaques sur
; 83 avaient une mise en scene (« Leve la main », « Passe un truc »), chacune
; cablee en dur dans le Switch des cles logiques.
;
; MAINTENANT : chaque attaque joue une PARTITION -- une liste d'etapes deroulee
; par StudentAnimTimeline.au3 -- et les degats ne tombent qu'au pas $SATK_RESOLVE
; de cette partition. C'est ce qui permet a l'avion en papier de blesser le prof
; QUAND IL LE TOUCHE (#1009) et non au moment ou l'eleve le lance.
;
; AJOUTER UNE MISE EN SCENE = une ligne dans StudentAttackAnim_RegisterAll(),
; plus la fonction qui construit sa partition. Meme convention que le registre
; des animations de skill (SkillAnim_RegisterAll, US #978), et meme filet :
; tests\test_student_attack_registry.au3 verifie que tout nom enregistre existe
; -- Call() sur un nom inexistant rend "" avec @error = 0xDEAD sans rien lever,
; et Au3Check ne voit qu'une chaine.
;
; Une attaque sans entree au registre joue la partition GENERIQUE. Elle couvre
; donc les 83 attaques du jour et toutes celles a venir : aucune ne peut se
; retrouver sans mise en scene, ni -- consequence directe -- sans effets.
;
; ORDONNANCEMENT : tant qu'une partition tourne, StudentAttacks_HasPendingAnimations
; retient la phase des eleves. Le tour suivant ne peut donc pas partir par-dessus,
; et la main de skills du tour d'apres n'est pas tiree (regle de l'issue #448).

;--- Reglages ---------------------------------------------------------------

; Duree de la partition generique. UNE SEULE constante : c'est le rythme de la
; riposte des eleves pour la quasi-totalite des attaques, elle se rabaisse ici et
; nulle part ailleurs.
Global Const $SATK_GENERIC_HOLD_MS = 2500

; Contour clignotant du lanceur. Trois pulsations d'un trait d'UN pixel, cadence
; reprise du glow du chouchou (US #904) qui joue exactement la meme figure.
Global Const $SATK_GLOW_BLINK_MS = 100
Global Const $SATK_GENERIC_GLOW_BLINKS = 3

; Cri d'attaque commun a toutes les attaques d'eleve. IL N'EST PAS UN PAS DE
; PARTITION : StudentAttackAnim_Start le joue pour toute attaque mise en scene,
; sauf celles qui declarent $SATKREG_OWN_START_SFX au registre. Ecrit ligne a
; ligne il s'oubliait, et 23 des 26 mises en scene demarraient en silence.
Global Const $SATK_ATTACK_SFX = "assets/sounds/sfx/25__SFX_studentAttack.wav"

;--- Reglages des mises en scene de voix et de mimique (US #1008) ------------

; Cadence de l'alternance de bouche des attaques "parlees".
Global Const $SATK_MOUTH_SWAP_MS = 150

; Sons propres a quatre attaques, EN PLUS du cri commun -- sauf pour les deux qui
; l'ecartent (le rire et la sonnerie, exemptees au registre). Meme convention que
; $MOVE_TABLE_DRAG_SFX : une Global Const locale au module, portant le chemin
; littéral.
Global Const $SATK_SFX_LAUGH = "assets/sounds/sfx/49__SFX_laugh01.wav"
; 10,1 s pour une mise en scene de 4,5 s, et 1,7 Mo de PCM charges en RAM au
; premier jeu, jamais liberes. D'ou le pas $SATK_SFX_STOP de la partition : sans
; lui le telephone sonne par-dessus l'attaque suivante et le tour de James. Le
; poids est assume -- la polyphonie PARTAGE l'echantillon (DuplicateSoundBuffer),
; les quatre voix coutent 1,7 Mo au total, et 42__SFX_ring.wav (1,4 Mo) est deja
; en place.
Global Const $SATK_SFX_RINGTONE = "assets/sounds/sfx/17__SFX_ringTone.wav"
Global Const $SATK_SFX_BIP = "assets/sounds/sfx/95__SFX_bip02.wav"
Global Const $SATK_SFX_CHAIR_DRAG = "assets/sounds/sfx/35__SFX_chairDrag.wav"

; Saut sur place d'« Insulte » : memes reglages que les sursauts de skill
; ($HYPNOSIS_HOP_PX / _MS, $SOOTHING_HOP_PX / _MS).
Global Const $SATK_HOP_PX = 3
Global Const $SATK_HOP_MS = 220

; Tete penchee d'« Regard obsedant » et de « Sonnerie de la mort » : un pixel
; MONDE en bas a gauche, la plus petite inclinaison lisible.
Global Const $SATK_HEAD_LEAN_DX = -1
Global Const $SATK_HEAD_LEAN_DY = 1

; Bulles a hauteur des bras : valeur de $SLEEP_BUBBLE_FX_ARMS_OFFSET_Y, recopiee
; et non referencee -- une Global Const qui pointe un autre module se lie a
; l'ordre des #include, pour rien ici.
Global Const $SATK_BUBBLES_OFFSET_Y = 8

; Bonds de tete, en cycles de $STATE_FX_LAUGH_CYCLE_MS (200 ms).
Global Const $SATK_BOB_SHORT = 3
Global Const $SATK_BOB_LONG = 5

; Les deux temps courts que les mises en scene demandent nommement.
Global Const $SATK_SHORT_HOLD_MS = 750
Global Const $SATK_BEAT_MS = 500

;--- Reglages des mises en scene a projectile (US #1009) ---------------------

; Sons des projectiles lourds. Le sifflement du lancer est propre au « Pave de la
; Sorbonne ». La chute, elle, accompagne le VOL du pave et du caillou du
; « Lance-pierre » (issue #1067) : elle part avec le projectile et se coupe a
; l'impact ($SATK_SFX_STOP) -- elle dure 2,09 s, bien plus qu'un vol --, ou le gros
; coup prend le relais.
Global Const $SATK_SFX_WIND = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SATK_SFX_FALL = "assets/sounds/sfx/59__SFX_fall01.wav"
Global Const $SATK_SFX_BIG_HIT = "assets/sounds/sfx/61__SFX_bigHit03.wav"

; Souffle du lancer de l'« Avion en papier » (issue #1119). Il part avec l'avion ;
; 0,6 s, bien moins que le vol : rien a couper a l'impact.
Global Const $SATK_SFX_WIND_LONG = "assets/sounds/sfx/93__SFX_windLong.wav"

; Claquement de l'« Elastique meurtrier » (issue #1130). Il part avec la volee,
; UNE seule fois : ses trois elastiques ne sont espaces que de
; $SATK_PROJ_VOLLEY_STAGGER_MS, trois claquements se confondraient.
Global Const $SATK_SFX_ELASTIC = "assets/sounds/sfx/99__SFX_elastic.wav"

; Vitesses de vol, en unites de couche par frame de simulation -- l'unite de
; Fx_ProjObject. La craie du rappel a l'ordre vole a 4 ($ORDER_RECALL_CHALK_SPEED) :
; ce qu'un eleve JETTE va un peu plus vite, ce qu'il TEND (elastique, lance-pierre)
; plus vite encore, et le pave, lui, est lourd.
Global Const $SATK_PROJ_SPEED_THROWN = 5
Global Const $SATK_PROJ_SPEED_SHOT = 6
Global Const $SATK_PROJ_SPEED_HEAVY = 3

; Courbures. 0 = trajectoire TENDUE, celle d'un projectile tire ; c'est la valeur
; que Gfx_PlayFromTo ne savait pas transmettre avant cette US.
Global Const $SATK_PROJ_CURVE_FLAT = 0
Global Const $SATK_PROJ_CURVE_LOB = 0.6
Global Const $SATK_PROJ_CURVE_HEAVY = 1

; Nombre de postillons. Le defaut du source en crache trente ($CFG_PROJDOTS_COUNT) :
; un eternuement n'est pas une averse.
Global Const $SATK_PROJ_SPIT_COUNT = 7

; Nombre d'elastiques tires d'un coup.
Global Const $SATK_PROJ_RUBBER_COUNT = 3

; Ecart entre deux exemplaires d'une meme volee (US #1025). Partis dans la MEME
; frame, du meme point vers le meme point, a la meme vitesse et sur la meme
; courbure, les trois elastiques se superposent : on ne voit qu'un seul trait.
; 50 ms suffisent a les detacher sans que la volee cesse d'etre une rafale.
Global Const $SATK_PROJ_VOLLEY_STAGGER_MS = 50

; Secousse d'ecran de l'eternuement : VERTICALE (aucune composante horizontale),
; et deux oscillations -- « l'ecran bouge de haut en bas x2 ». Amplitude et duree
; sont celles du tir de « Punition generale » ($GENERAL_PUNISHMENT_SHAKE_DELTA_Y /
; _MS), RECOPIEES et non referencees : meme raison que $SATK_BUBBLES_OFFSET_Y plus
; haut -- une Global Const qui pointe un autre module se lie a l'ordre des #include,
; et GeneralPunishmentAnim.au3 est inclus APRES celui-ci.
Global Const $SATK_SHAKE_DELTA_Y = 4
Global Const $SATK_SHAKE_MS = 600
Global Const $SATK_SHAKE_OSCILLATIONS = 2

; Natures de projectile. La troisieme n'est pas un effet du moteur de particules
; mais un SPRITE (StudentPaperPlane.au3) : le moteur ne sait pas faire voler une
; image, et l'avion en papier en est une.
Global Enum $SATK_PROJ_KIND_OBJECT = 0, $SATK_PROJ_KIND_DOTS, $SATK_PROJ_KIND_SPRITE

; PREREGLAGES DE PROJECTILE. Un projectile demande huit valeurs (nature, couleur,
; largeur, hauteur, vitesse, courbure, nombre, ecart) et une ligne de partition n'offre
; que cinq colonnes d'arguments : le verbe $SATK_PROJ nomme donc une LIGNE de
; cette table plutot que d'enumerer ses reglages. Elargir $SAT_COLS pour six
; arguments ferait grossir les trentaines de litteraux de partition deja ecrits,
; pour un seul verbe.
;
; Le GRIS des projectiles lourds est $PAL_SOURCE et non une entree de plus dans la
; palette : la couleur source de projObject EST un gris (0xB3B9CE, cf.
; $FX_COL_PROJOBJECT).
;
; Colonnes inutiles selon la nature : un sprite porte sa taille et sa vitesse dans
; son module, une volee de points tire les siennes au hasard. Elles restent a 0.
;
; L'ECART EST UNE PROPRIETE DU PREREGLAGE et non de la partition qui le nomme :
; c'est la volee qui s'etale, quelle que soit l'attaque qui la tire. Un exemplaire
; unique n'a rien a etaler, sa colonne reste donc a 0 -- et une volee de points a
; deja l'etalement du moteur de particules ($CFG_PROJDOTS_DELAY_RATIO).
Global Enum $SATKPRJ_KIND = 0, $SATKPRJ_COLOR, $SATKPRJ_W, $SATKPRJ_H, _
        $SATKPRJ_SPEED, $SATKPRJ_CURVE, $SATKPRJ_COUNT, $SATKPRJ_STAGGER, $SATKPRJ_COLS

Global Enum $SATK_PROJ_PLANE = 0, $SATK_PROJ_PELLET, $SATK_PROJ_RUBBER, _
        $SATK_PROJ_SLING, $SATK_PROJ_COBBLE, $SATK_PROJ_SPIT, $SATK_PROJ_PRESET_COUNT

Global $g_aStudentAttackProjPresets[$SATK_PROJ_PRESET_COUNT][$SATKPRJ_COLS] = [ _
        [$SATK_PROJ_KIND_SPRITE, $PAL_SOURCE, 0, 0, 0, 0, 1, 0], _
        [$SATK_PROJ_KIND_OBJECT, $PAL_WHITE, 3, 3, $SATK_PROJ_SPEED_THROWN, $SATK_PROJ_CURVE_LOB, 1, 0], _
        [$SATK_PROJ_KIND_OBJECT, $FX_COL_RAINDOTS, 2, 6, $SATK_PROJ_SPEED_SHOT, $SATK_PROJ_CURVE_FLAT, $SATK_PROJ_RUBBER_COUNT, $SATK_PROJ_VOLLEY_STAGGER_MS], _
        [$SATK_PROJ_KIND_OBJECT, $PAL_SOURCE, 8, 8, $SATK_PROJ_SPEED_SHOT, $SATK_PROJ_CURVE_FLAT, 1, 0], _
        [$SATK_PROJ_KIND_OBJECT, $PAL_SOURCE, 4, 8, $SATK_PROJ_SPEED_HEAVY, $SATK_PROJ_CURVE_HEAVY, 1, 0], _
        [$SATK_PROJ_KIND_DOTS, $PAL_WHITE, 0, 0, 0, 0, $SATK_PROJ_SPIT_COUNT, 0] _
        ]

; Le jaune du module : le cri d'« Insulte » (US #1008), la fumee et les points de
; « Gaz hilarant » (US #1010). La couleur d'un effet est un INDEX de palette, pas un
; ARGB : 0xFFFF00 est deja dans $g_aPaletteBase, on le nomme ici plutot que d'en
; ajouter une entree. Meme geste que $TRICK_QUESTION_DOTS_COLOR,
; $SPRING_CLEANING_RAIN_COLOR et $ELBOW_NUDGE_FX_COLOR.
Global Const $SATK_YELL_FX_COLOR = $FX_COL_RAINDOTS

;--- Reglages des grosses mises en scene (US #1010) --------------------------

; L'explosion de « Gaz hilarant ». Le seul son de ce lot.
Global Const $SATK_SFX_EXPLOSION = "assets/sounds/sfx/18__SFX_explosionLong.wav"

; Le grand saut de « Demotivation » : DEUX FOIS la hauteur canonique du repo. Ecrit
; comme un multiple et non comme un 6 en dur -- si $SATK_HOP_PX se regle, le grand
; saut doit rester deux fois plus haut que les autres.
Global Const $SATK_BIG_HOP_PX = $SATK_HOP_PX * 2

; Duree de la DESCENTE d'un saut, la moitie de sa courbe : le demi-sinus atteint son
; sommet a la moitie exactement (cf. SkillHop_Arc). C'est ce que « Demotivation »
; attend entre sa nova du sommet et son onde de l'atterrissage.
Global Const $SATK_HOP_FALL_MS = Int($SATK_HOP_MS / 2)

; Le tremblement de tete d'« Odeur deplaisante » : un pixel MONDE a gauche puis
; retour, cinq fois. La cadence est celle du contour clignotant, qui joue exactement
; la meme figure sur un autre canal.
Global Const $SATK_HEAD_SHAKE_DX = -1
Global Const $SATK_HEAD_SHAKE_CYCLES = 5
Global Const $SATK_HEAD_SHAKE_MS = $SATK_GLOW_BLINK_MS

; Teinte de tete de « Malaise vagal » et d'« Odeur deplaisante » : 500 ms de montee
; puis 500 ms de descente, et 500 ms d'ecart d'un eleve au suivant.
;
; L'ECART N'EST PAS $SEQUENCED_STEP_MS (250 ms). La regle des 250 ms couvre les
; ETATS POSES et les POINTS PERDUS ; ici rien de tel ne tombe -- la teinte est
; cosmetique, les etats de l'attaque partent tous au pas $SATK_RESOLVE. La
; specification demande 500 ms, et l'onde se lit mieux ainsi.
Global Const $SATK_TINT_IN_MS = $SATK_BEAT_MS
Global Const $SATK_TINT_OUT_MS = $SATK_BEAT_MS
Global Const $SATK_TINT_STAGGER_MS = $SATK_BEAT_MS

; Trois oscillations pour l'explosion du gaz, la ou l'eternuement n'en demande que
; deux ($SATK_SHAKE_OSCILLATIONS) -- memes amplitude et duree.
Global Const $SATK_GAS_SHAKE_OSCILLATIONS = 3

;--- Reglages de « Bruit strident » (issue #1047) ----------------------------

; Le cri du bruit strident et le rire qui le suit, EN PLUS du cri commun.
Global Const $SATK_SFX_NOISE = "assets/sounds/sfx/29__SFX_noise01.wav"
Global Const $SATK_SFX_LAUGH_MEAN = "assets/sounds/sfx/75__SFX_laugh03.wav"

; Texte flottant du verbe $SATK_FLOAT_TEXT, dans le style de « Dégâts X2 !! »
; (Student_ShowFloatingText) mais en TROIS phases : il arrive en fondu et decelere
; vers la gauche (dash), tient en place (hold), puis remonte en s'effacant (fade).
; Les pixels sont des pixels de design, mis a l'echelle par le semeur.
Global Const $SATK_FLOAT_DASH_MS = 500
Global Const $SATK_FLOAT_DRIFT_PX = 10
Global Const $SATK_FLOAT_HOLD_MS = 2500
Global Const $SATK_FLOAT_FADE_MS = 1000
Global Const $SATK_FLOAT_RISE_PX = 4

; REACTIONS DE JAMES. Une reaction est jouee par une MINI-CINEMATIQUE : le frame de
; James est pilote par TeacherCutscene, et lui seul sait tenir une sous-plage de
; frames (Teacher_UpdateAnimationFrame, elle, boucle toute l'animation). Precedent
; exact en production : les deux steps de « Enseigner » (TeachAttackAnim.au3).
;
; Comme les prereglages de projectile, le verbe nomme une LIGNE de cette table
; plutot que d'enumerer ses reglages : une reaction en demande six et une ligne de
; partition n'offre que cinq colonnes d'arguments.
;
; Les deux plages ne sont pas interchangeables. La PREMIERE boucle un nombre fixe de
; fois (l'etincelle qui crepite), la SECONDE se joue une fois et fige sur sa
; derniere frame (la retombee) -- puis le verbe rend a James l'animation qu'il
; portait avant.
Global Enum $SATKRCT_ANIM = 0, $SATKRCT_LOOP_FIRST, $SATKRCT_LOOP_LAST, $SATKRCT_LOOPS, _
        $SATKRCT_END_FIRST, $SATKRCT_END_LAST, $SATKRCT_COLS

Global Enum $SATK_REACT_SPARK = 0, $SATK_REACT_COUNT

; $JAMES_ANIM_FRONT_SPARK compte QUATRE colonnes (clip « spark » de l'original) et n'avait aucun
; appelant en jeu avant cette US : 0-1 crepitent, 2-3 retombent.
Global $g_aStudentAttackReactPresets[$SATK_REACT_COUNT][$SATKRCT_COLS] = [ _
        [$JAMES_ANIM_FRONT_SPARK, 0, 1, 8, 2, 3] _
        ]

; Cadence de frame des reactions de James, en ms. Valeur canonique de l'epic.
Global Const $SATK_REACT_FRAME_MS = 90

; Phase du slot de saut mutualise. Le slot n'en a besoin que d'une : la partition
; porte l'enchainement, pas la machine a phases.
Global Const $SATK_HOP_PHASE = 1

; Cible par defaut d'un verbe qui sait viser : le lanceur de l'attaque. Les
; partitions d'aujourd'hui ne mettent en scene que lui ; les suivantes pourront
; teinter la tete d'un voisin sans nouveau verbe (US #1007).
Global Const $SATK_TARGET_SELF = -1
; La victime d'une attaque a cible 'other', tiree a l'armement (#1049).
Global Const $SATK_TARGET_VICTIM = -2

; « Punaises » (#1049) : le contour en fondu de la victime quand elle devient
; debile, puis le temps qu'on la regarde l'etre avant que l'etat ne tombe.
Global Const $SATK_THUMBTACKS_GLOW_MS = 500
Global Const $SATK_THUMBTACKS_DAZE_MS = 2000

; Styles de replique du verbe $SATK_SAY.
;   BUBBLE    : bulle de dialogue ancree sur l'eleve (StudentSay.au3)
;   TAP       : onomatopee flottante qui monte et s'efface, tous les exemplaires au
;               MEME point (Teacher_SpawnStudentTapText, variante eleve : vie
;               longue)
;   TAP_BURST : le « tap » du reste du jeu pose sur l'eleve (issue #1067) -- rafale
;               EPARPILLEE, montee et vie du tap de base, comme les « bla » de James
;               (Teacher_SpawnTapTextBurst). Rire sardonique, Sonnerie de la mort et
;               Chuchotement (issue #1121).
Global Enum $SATK_SAY_BUBBLE = 0, $SATK_SAY_TAP, $SATK_SAY_TAP_BURST

; Pas de l'eparpillement de la rafale TAP_BURST, en px de design : les exemplaires
; sont decales a droite de 0, 5, 10 px selon leur rang (TapScatter_OffsetX, issue
; #1121). C'est la valeur de toutes les rafales de tap du jeu
; ($RAISE_HAND_TAP_TEXT_SCATTER, $SOOTHING_TAP_TEXT_SCATTER,
; $TEACH_ATTACK_TAP_TEXT_SCATTER), recopiee et non referencee -- meme raison que
; $SATK_BUBBLES_OFFSET_Y.
Global Const $SATK_TAP_BURST_SCATTER = 5

; Les regards a droite de « Sonnerie de la mort » (issue #1067), pendant que les
; « Bip ! » montent : un premier temps, un regard, un ecart, un second regard, puis
; la fin des Bip. Le reste est CALCULE : c'est ce qui laisse les dix Bip finir
; avant que l'eleve ne se penche sur son telephone, quels que soient ces reglages
; -- a condition que les deux regards tiennent dans la rafale (2950 ms aujourd'hui).
Global Const $SATK_PHONE_RING_TAPS = 10
Global Const $SATK_PHONE_GLANCE_MS = 500
Global Const $SATK_PHONE_GLANCE_FIRST_WAIT_MS = 500
Global Const $SATK_PHONE_GLANCE_GAP_MS = 750
Global Const $SATK_PHONE_RING_TAIL_MS = (($SATK_PHONE_RING_TAPS - 1) * $TCS_TAP_TEXT_STAGGER_MS) _
        + $TCS_TAP_TEXT_LIFE_MS - $SATK_PHONE_GLANCE_FIRST_WAIT_MS - (2 * $SATK_PHONE_GLANCE_MS) _
        - $SATK_PHONE_GLANCE_GAP_MS

; Verbes d'une partition. Leur sens est ici, la timeline ne les interprete pas.
;   $SATK_END      arrete la partition -- les lignes suivantes sont ignorees.
;                  Sert de terminateur aux partitions construites dans un tableau
;                  de taille fixe et rempli partiellement.
;   $SATK_WAIT     A1 = ms a attendre
;   $SATK_POSE     A1 = bouche, A2 = yeux, A3 = bras (-1 = ne rien forcer ;
;                  $STUDENT_MOUTH_HIDE en A1 = pas de bouche du tout)
;   $SATK_SFX      A1 = chemin du wav, ou famille de variantes ("@studentHit",
;                  tiree a chaque lecture, cf. SfxVariants_Resolve), A2 = volume
;                  0..1 (0 = plein volume : les lignes d'avant #1132 n'ont rien en
;                  A2), A3 = panoramique -1 (gauche) .. +1 (droite), A4 = delai en
;                  ms. Le « play(0.3, -0.5) » et le « 300>>SBANK.x() » de l'original
;                  (issue #1132). Un son differe NE RETIENT JAMAIS la partition,
;                  meme synchrone : il part plus tard, le pas suivant tout de suite.
;   $SATK_GLOW     A1 = couleur RGB, A2 = pulsations, A3 = ms par demi-pulsation
;   $SATK_FX       A1 = nom d'effet $TCS_GFX_*, A2/A3 = decalage, A4 = param,
;                  A5 = couleur (index de palette, -1 = couleur source de l'effet).
;                  ATTENTION : 0 en A5 vaut $PAL_WHITE, PAS « couleur source ».
;                  Les partitions passent donc $PAL_SOURCE explicitement.
;   $SATK_FX_VICTIM Memes arguments que $SATK_FX, mais pose sur la tete de la
;                  VICTIME d'une attaque a cible 'other' (#1049) : l'eleve tire par
;                  StudentAttackAnim_Start a l'armement, celui-la meme qui recoit
;                  l'etat au pas $SATK_RESOLVE. Pas de victime (aucun autre eleve
;                  actif) = le pas ne joue rien.
;   $SATK_POSE_VICTIM / $SATK_HOP_VICTIM  Memes arguments que $SATK_POSE et
;                  $SATK_HOP, mais sur la victime -- meme regle sans victime. La
;                  pose de la victime ne coupe pas l'alternance de bouche : celle-ci
;                  ne tourne que sur le lanceur. Les deux sont rangees par Stop
;                  (expression effacee, slot de saut vide).
;   $SATK_GLOW_FADE A1 = couleur RGB, A2 = duree totale en ms, A4 = eleve vise
;                  ($SATK_TARGET_SELF / $SATK_TARGET_VICTIM). Contour qui monte puis
;                  redescend en douceur (StateFx_PulseStep), la ou $SATK_GLOW
;                  clignote. Horloge propre ; synchrone = attendre la fin du fondu.
;                  Il partage le cache de contour d'attaque, qui ne cuit qu'UNE
;                  couleur : ne pas le jouer pendant un $SATK_GLOW d'une autre teinte.
;   $SATK_SAY      A1 = cle i18n, A2 = style, A3 = repetitions (styles TAP et TAP_BURST)
;   $SATK_SAY_RANDOM Memes arguments que $SATK_SAY, mais A1 nomme un GROUPE de
;                  tirage de random.txt (L10n_Random) : une replique differente a
;                  chaque attaque (« Insulte », issue #1063). Meme attente que
;                  $SATK_SAY quand il est synchrone.
;   $SATK_WAIT_NAME_POPUP Attend que la popup du nom de l'attaque se soit effacee.
;                  Comme $SATK_WAIT, l'attente EST le pas. La bulle de l'eleve
;                  ($SATK_SAY_BUBBLE) est ancree EXACTEMENT au meme point que cette
;                  popup : une replique dite avant sa fin la recouvrirait. Meme
;                  regle que la premiere replique de « Leve la main », retardee de
;                  $STUDENT_ATTACK_POPUP_DURATION_MS (issue #1063).
;   $SATK_HOP      A1 = hauteur en pixels MONDE, A2 = duree en ms, A3 = 1 pour rendre
;                  la main AU SOMMET du saut plutot qu'a l'atterrissage. L'atterrissage
;                  se solde de toute facon, sur l'horloge du slot (cf.
;                  StudentAttackAnim_UpdateHopLanding) : un pas suivant peut donc se
;                  jouer PENDANT que l'eleve redescend, ce que « Demotivation »
;                  demande (sa nova part quand il est en haut).
;   $SATK_SHAKE    A1/A2 = amplitude, A3 = duree, A4 = oscillations
;   $SATK_RESOLVE  applique degats, ennui et etats de l'attaque
;
; Primitives de tete (US #1007). Les trois posent quelque chose qui SURVIT au pas
; -- c'est tout leur interet -- et sont donc rangees par StudentAttackAnim_Stop.
;   $SATK_HEAD_OFFSET A1 = dx, A2 = dy, en px MONDE sur tout le groupe tete.
;                     Tient jusqu'a la fin de la partition (jamais synchrone).
;   $SATK_HEAD_BOB    A1 = nombre de bonds, A2 = ms par bond. Synchrone = attendre
;                     la fin des bonds.
;   $SATK_HEAD_TINT   A1 = couleur RGB, A2 = ms de montee, A3 = ms de descente,
;                     A4 = eleve a teinter ($SATK_TARGET_SELF = le lanceur).
;                     Synchrone = attendre montee + descente.
;
; Voix et mimiques (US #1008). Les deux sont TOUJOURS INSTANTANES : ils n'ont pas
; de Case dans TickStep, un 1 en colonne $SAT_SYNC n'y changerait rien.
;   $SATK_MOUTH_LOOP A1 = bouche A, A2 = bouche B, A3 = ms par dessin. Horloge
;                    INDEPENDANTE de la partition, comme le contour et le bond :
;                    la bouche remue pendant que les pas suivants se jouent.
;                    Une pose qui NOMME une bouche la coupe (cf. Case $SATK_POSE).
;   $SATK_SFX_STOP   A1 = chemin du wav a couper. Pour un son plus long que ce
;                    qu'il accompagne : la sonnerie de « Sonnerie de la mort »
;                    (10,1 s), et la chute qui suit le vol du pave et du caillou
;                    du « Lance-pierre » (2,09 s), coupee a l'impact (issue #1067).
;                    Coupe aussi ses relectures differees, fondus et boucles.
;
; Sons de l'original (issue #1132). Tous INSTANTANES, comme $SATK_SFX.
;   $SATK_SFX_FADE   A1 = chemin du wav, A2 = volume vise 0..1, A3 = ms. Fondu
;                    lineaire des voix en cours de ce son (« tweenVolume ») ; un
;                    volume vise nul arrete le son au bout du fondu.
;   $SATK_SFX_LOOP_COUNT A1 = chemin du wav, A2 = nombre de passes, A3 = volume
;                    (0 = plein volume, comme $SATK_SFX), A4 = panoramique. Le
;                    « playLoop(3) » de l'original : N passes bout a bout puis arret.
;   $SATK_MUSIC_DUCK A1 = part du volume de la musique a garder (0..1) : 0.2
;                    pendant la sonnerie de portable, 0 pour la couper sans l'arreter.
;                    StudentAttackAnim_Stop la retablit si la partition l'a laissee
;                    attenuee.
;   $SATK_MUSIC_RESTORE retablit la musique.
;
; Projectiles (US #1009). Les trois verbes ci-dessous ne visent plus l'eleve mais
; JAMES : ce sont les seuls a sortir de la table de l'eleve.
;   $SATK_PROJ        A1 = prereglage ($SATK_PROJ_*, cf. la table plus haut). Lance
;                     le projectile de la tete du lanceur vers celle de James et
;                     lui cable ses debris d'impact. Synchrone = ATTENDRE L'IMPACT,
;                     et c'est tout l'objet de l'US : $SATK_RESOLVE derriere un
;                     $SATK_PROJ synchrone fait perdre sa vie au prof quand le
;                     projectile le touche, pas quand l'eleve le lance. Un
;                     prereglage qui tire plusieurs exemplaires les ETALE (colonne
;                     $SATKPRJ_STAGGER) et le pas attend l'arrivee du dernier.
;   $SATK_FX_SCREEN   A1 = nom d'effet, A2 = couleur, A3 = opacite, A4 = duree ms.
;                     Les effets ancres sur l'ECRAN (Gfx_PlayScreen) : le flash
;                     d'impact de l'elastique et du pave. A3/A4 a 0 = les defauts
;                     de l'emetteur, ce que veulent les deux partitions.
;   $SATK_FX_TEACHER  Memes arguments que $SATK_FX, mais pose sur la tete de JAMES
;                     (la fumee du pave). A5 suit la meme regle piegeuse : 0 vaut
;                     $PAL_WHITE, il faut $PAL_SOURCE explicitement.
;
; Grosses mises en scene (US #1010). Cinq verbes, dont deux qui sortent de l'eleve.
;   $SATK_FX_SEAT     A1 = nom d'effet, A4 = param, A5 = couleur -- comme $SATK_FX,
;                     MAIS SANS COLONNES DE DECALAGE : l'effet tombe au SOL DE LA PLACE
;                     du lanceur, un point que Gfx_PlayAtSeat sait deja calculer. C'est
;                     ce que veut Fx_Nova, dont le source lit getFeet() : depuis l'ancre
;                     tete il eclaterait a hauteur de visage. L'ecart entre les deux
;                     ancres reste donc dans Gfx.au3, avec les deux espaces de
;                     coordonnees de la classe, et n'est pas recopie ici.
;   $SATK_HEAD_SHAKE  A1 = dx en px MONDE, A2 = allers-retours, A3 = ms par demi-cycle.
;                     Horloge INDEPENDANTE de la partition, comme le contour et le
;                     bond. Synchrone = attendre la fin des allers-retours.
;   $SATK_TINT_TARGETS A1 = couleur RGB, A2 = ms de montee, A3 = ms de descente,
;                     A4 = ms d'ecart d'un eleve au suivant. Teinte la tete de TOUS
;                     les eleves que l'attaque touche, etales dans le temps, jamais
;                     dans la meme frame (regle du repo depuis #972 : l'etalement
;                     passe par SeqQueue_Enqueue). Synchrone = attendre la derniere.
;   $SATK_FX_BEAM     A1 = nom d'effet a DEUX points, A2 = couleur. Tire de la tete du
;                     lanceur vers celle de James (Gfx_PlayFromTo). C'est la famille
;                     de l'eclair ; $SATK_PROJ, lui, ne connait que projObject,
;                     projDots et le sprite de l'avion.
;   $SATK_TEACHER_REACT A1 = prereglage ($SATK_REACT_*, cf. la table plus haut). Joue
;                     une reaction de JAMES en mini-cinematique et lui rend ensuite
;                     l'animation qu'il portait. Synchrone = attendre la fin de la
;                     reaction, et il DOIT l'etre : la partition est ce qui retient la
;                     phase des eleves, sans quoi le tour suivant partirait pendant
;                     que James etincelle encore.
;
; Texte flottant borde (issue #1047).
;   $SATK_FLOAT_TEXT  A1 = cle i18n, A2 = couleur du texte, A3 = couleur du contour.
;                     Le texte de « Dégâts X2 !! » au-dessus de la tete du lanceur,
;                     mais en trois phases reglees par les $SATK_FLOAT_* : arrivee
;                     en fondu vers la gauche, tenue, puis remontee en s'effacant.
;                     Synchrone = attendre LE DEBUT DE LA REMONTEE (dash + hold), pas
;                     la fin du texte : c'est l'instant que « Bruit strident » date
;                     -- le rire et les degats tombent quand le cri s'en va.
;
; Regard de cote (issue #1067).
;   $SATK_HEAD_TURN   A1 = ms. Le lanceur tourne la tete -- il regarde A DROITE --
;                     pendant A1 ms : le tour de tete de vie des eleves assis (US
;                     #741, groupe tete en miroir), a une duree imposee. La tete se
;                     redresse seule a l'echeance (Student_TurnHeadFor). Synchrone =
;                     attendre qu'elle se redresse. A NE PAS COMBINER avec un
;                     $SATK_HEAD_OFFSET non nul : le miroir retournerait le decalage.
Global Enum $SATK_END = 0, $SATK_WAIT, $SATK_POSE, $SATK_SFX, $SATK_GLOW, _
        $SATK_FX, $SATK_FX_VICTIM, $SATK_POSE_VICTIM, $SATK_HOP_VICTIM, $SATK_GLOW_FADE, _
        $SATK_SAY, $SATK_HOP, $SATK_SHAKE, $SATK_RESOLVE, _
        $SATK_HEAD_OFFSET, $SATK_HEAD_BOB, $SATK_HEAD_TINT, _
        $SATK_MOUTH_LOOP, $SATK_SFX_STOP, _
        $SATK_PROJ, $SATK_FX_SCREEN, $SATK_FX_TEACHER, _
        $SATK_FX_SEAT, $SATK_HEAD_SHAKE, $SATK_TINT_TARGETS, $SATK_FX_BEAM, _
        $SATK_TEACHER_REACT, $SATK_FLOAT_TEXT, _
        $SATK_SAY_RANDOM, $SATK_WAIT_NAME_POPUP, _
        $SATK_HEAD_TURN, _
        $SATK_SFX_FADE, $SATK_SFX_LOOP_COUNT, $SATK_MUSIC_DUCK, $SATK_MUSIC_RESTORE

;--- Etat -------------------------------------------------------------------

Global $g_aStudentAttackAnimTimeline[$SATL_STATE_COLS]
Global $g_aStudentAttackAnimSteps[0][$SAT_COLS]
Global $g_bStudentAttackAnimInit = False

; Contexte de l'attaque en cours de mise en scene. $g_sStudentAttackAnimLogicKey
; est la cle logique a rejouer au pas $SATK_RESOLVE : c'est elle qui aiguille
; vers le gestionnaire scripte de l'attaque, ou vers les effets simples.
Global $g_iStudentAttackAnimStudent = -1
Global $g_iStudentAttackAnimIndex = -1
Global $g_sStudentAttackAnimLogicKey = ""
Global $g_bStudentAttackAnimResolved = False

; Victime d'une attaque a cible 'other', tiree A L'ARMEMENT et non au pas
; $SATK_RESOLVE (#1049) : la partition doit savoir OU poser son effet avant que
; l'etat ne tombe, et l'etat doit tomber sur l'eleve qu'on a vu vise. -1 = cible
; d'un autre type, ou aucun autre eleve actif.
Global $g_iStudentAttackAnimVictim = -1

; Contour clignotant en cours. Son horloge est independante de celle de la
; partition : le glow demarre sur un pas instantane puis continue de clignoter
; pendant que les pas suivants se jouent.
Global $g_iStudentAttackGlowStudent = -1
Global $g_iStudentAttackGlowBlinks = 0
Global $g_iStudentAttackGlowBlinkMs = 0
Global $g_fStudentAttackGlowMs = 0

; Contour en fondu en cours ($SATK_GLOW_FADE, #1049), meme montage : horloge
; propre, le fondu continue pendant les pas suivants.
Global $g_iStudentAttackFadeGlowStudent = -1
Global $g_iStudentAttackFadeGlowDurationMs = 0
Global $g_fStudentAttackFadeGlowMs = 0

; Bond de tete en cours (US #1007), meme montage que le contour ci-dessus :
; horloge independante de la partition, pour que la tete continue de pomper
; pendant les pas suivants.
Global $g_iStudentAttackBobStudent = -1
Global $g_iStudentAttackBobCycles = 0
Global $g_iStudentAttackBobCycleMs = 0
Global $g_fStudentAttackBobMs = 0

; Alternance de bouche en cours (US #1008), meme montage encore : horloge propre,
; pour que la bouche remue PENDANT les pas suivants. C'est la raison d'etre du
; verbe -- « Insulte » fait remuer la bouche pendant toute sa replique, que la bulle
; synchrone tient a l'ecran (issue #1063), ce qu'une echelle de $SATK_POSE /
; $SATK_WAIT ne sait pas faire : elle EST la partition, rien ne se joue a cote d'elle.
Global $g_iStudentAttackMouthStudent = -1
Global $g_iStudentAttackMouthA = -1
Global $g_iStudentAttackMouthB = -1
Global $g_iStudentAttackMouthSwapMs = 0
Global $g_fStudentAttackMouthMs = 0
Global $g_iStudentAttackMouthShown = -1

; Eleve dont la partition a tourne la tete ($SATK_HEAD_TURN, issue #1067), -1 si
; aucun. Le tour de tete se redresse seul a l'echeance ; Stop le redresse sur un
; chemin d'abandon, et seulement si c'est la partition qui l'a tourne -- un tour de
; tete de vie en cours n'a pas a etre interrompu par une attaque qui n'y touche pas.
Global $g_iStudentAttackHeadTurnStudent = -1

; Vrai quand la partition a attenue la musique ($SATK_MUSIC_DUCK, issue #1132) et
; ne l'a pas encore retablie : Stop la retablit sur un chemin d'abandon, sans
; toucher a une attenuation posee par quelqu'un d'autre.
Global $g_bStudentAttackMusicDucked = False

; Temps de vol du projectile en cours (US #1009), pose a l'emission et attendu par
; le pas $SATK_PROJ synchrone. Le moteur ne notifie pas l'arrivee d'un projectile :
; c'est une ESTIMATION, exacte parce que la trajectoire est lineaire et a vitesse
; constante (cf. Projectile_EstimateFlightMs). 0 = rien n'est parti, le pas se
; termine tout de suite plutot que de bloquer la partition.
;
; Une VOLEE etalee (US #1025) y ajoute les ecarts de ses departs : la duree porte
; le vol du DERNIER exemplaire, pas celui du premier.
Global $g_iStudentAttackProjFlightMs = 0

; Exemplaires d'une volee qui n'ont pas encore quitte la main (US #1025). Meme
; mecanique que la file des teintes plus bas -- SequencedQueue.au3 et une horloge
; A ELLE : un tir n'est ni un etat pose ni un point perdu, il ne partage donc ni
; la cadence de 250 ms des effets multi-eleves ni l'horloge des teintes, qui peut
; tourner en meme temps que lui.
Global $g_aStudentAttackProjQueue[0][$SEQQ_COLS]
Global $g_fStudentAttackProjClockMs = 0

; Tremblement de tete en cours (US #1010), meme montage que le contour et le bond :
; horloge propre, pour que la tete continue de trembler pendant les pas suivants.
Global $g_iStudentAttackShakeStudent = -1
Global $g_iStudentAttackShakeDx = 0
Global $g_iStudentAttackShakeHalfCycles = 0
Global $g_iStudentAttackShakeHalfMs = 0
Global $g_fStudentAttackShakeMs = 0

; File des teintes de tete etalees (US #1010). La mecanique est celle de
; SequencedQueue.au3, dont l'appelant fournit la file ET son horloge : le module en
; tient donc UNE A LUI, sans toucher a celle des effets de skill. La regle du repo
; depuis #972 est que l'etalement passe par ce module, pas qu'il n'existe qu'une
; seule file -- et une teinte n'est ni un etat pose ni un point perdu.
Global $g_aStudentAttackTintQueue[0][$SEQQ_COLS]
Global $g_fStudentAttackTintClockMs = 0
; Duree totale que le pas synchrone doit attendre, figee a l'enfilage.
Global $g_iStudentAttackTintTotalMs = 0

; Reaction de James en cours (US #1010) : l'animation qu'il portait AVANT, a lui
; rendre a la fin. -1 = aucune reaction en cours, rien a rendre.
Global $g_iStudentAttackReactPrevAnim = -1

; Registre : id d'attaque -> nom de la fonction qui construit sa partition, et
; exemption du cri d'attaque (cf. $SATK_ATTACK_SFX).
Global Enum $SATKREG_ID = 0, $SATKREG_BUILDER, $SATKREG_OWN_START_SFX, $SATKREG_OWN_HIT_FX, $SATKREG_COLS
Global $g_aStudentAttackAnimRegistry[0][$SATKREG_COLS]
Global $g_bStudentAttackAnimRegistered = False

;--- Registre ---------------------------------------------------------------

; Enregistrement paresseux, au premier usage : pas de point d'init a ne pas
; oublier au demarrage (meme choix que SkillAnim_EnsureRegistered, #978).
Func StudentAttackAnim_EnsureRegistered()
    If $g_bStudentAttackAnimRegistered Then Return
    $g_bStudentAttackAnimRegistered = True
    StudentAttackAnim_RegisterAll()
EndFunc

; $bOwnStartSfx = cette attaque sonne DEJA sur son premier pas, le cri commun ne
; doit donc pas partir par-dessus. L'exemption est DECLAREE et non deduite du
; premier pas de la partition : « Raclement de chaise » commence par un $SATK_SFX
; (le raclement) et garde pourtant le cri.
;
; $bOwnHitFx = cette attaque met l'impact sur James en scene ELLE-MEME ; la
; reaction commune aux degats (US #1023 : particules roses et contour en fondu)
; ne doit donc pas s'y ajouter. Meme nature d'exemption, meme endroit ou la lire :
; le registre, pas la partition.
Func StudentAttackAnim_Register($iAttackId, $sBuilder, $bOwnStartSfx = False, $bOwnHitFx = False)
    Local $iRow = UBound($g_aStudentAttackAnimRegistry)
    ReDim $g_aStudentAttackAnimRegistry[$iRow + 1][$SATKREG_COLS]
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_ID] = Int($iAttackId)
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_BUILDER] = $sBuilder
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_START_SFX] = $bOwnStartSfx
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_HIT_FX] = $bOwnHitFx
EndFunc

; LES MISES EN SCENE DEDIEES SE DECLARENT ICI, une ligne chacune. Les ids sont
; ceux de la table `student_attacks` (cf. Save_EnsureStudentAttacks).
;
; L'US #1006 n'a pose que le socle et la partition generique ; les mises en scene
; de voix et de mimique sont arrivees avec l'US #1008, celles a projectile avec
; l'US #1009, les cinq plus lourdes avec l'US #1010.
Func StudentAttackAnim_RegisterAll()
    ; --- Voix et mimiques (US #1008) ---------------------------------------
    StudentAttackAnim_Register(5, "StudentAttackAnim_BuildYawn")            ; Baillement
    StudentAttackAnim_Register(13, "StudentAttackAnim_BuildInvisibility")   ; Cape d'invisibilite
    StudentAttackAnim_Register(14, "StudentAttackAnim_BuildWhisper")        ; Chuchotement
    StudentAttackAnim_Register(31, "StudentAttackAnim_BuildAsleep")         ; Endormi
    ; « Ennui » porte DEUX lignes dans student_attacks (33 : +1 point d'ennui,
    ; 34 : +2). Deux ids, une seule mise en scene : le registre n'interdit que le
    ; meme ID deux fois, pas le meme constructeur.
    StudentAttackAnim_Register(33, "StudentAttackAnim_BuildBoredom")
    StudentAttackAnim_Register(34, "StudentAttackAnim_BuildBoredom")
    StudentAttackAnim_Register(36, "StudentAttackAnim_BuildHum")            ; Fredonne
    StudentAttackAnim_Register(38, "StudentAttackAnim_BuildGrimace")        ; Grimace
    StudentAttackAnim_Register(40, "StudentAttackAnim_BuildInsult")         ; Insulte
    StudentAttackAnim_Register(44, "StudentAttackAnim_BuildLost")           ; Largue
    StudentAttackAnim_Register(67, "StudentAttackAnim_BuildChairScrape")    ; Raclement de chaise
    StudentAttackAnim_Register(70, "StudentAttackAnim_BuildStare")          ; Regard obsedant
    ; LES DEUX SEULES EXEMPTEES DU CRI D'ATTAQUE : elles sonnent deja sur leur
    ; premier pas, le rire pour l'une, la sonnerie pour l'autre.
    StudentAttackAnim_Register(71, "StudentAttackAnim_BuildSnigger", True)  ; Rire sardonique
    StudentAttackAnim_Register(75, "StudentAttackAnim_BuildPhoneRing", True) ; Sonnerie de la mort

    ; --- Projectiles (US #1009) --------------------------------------------
    StudentAttackAnim_Register(3, "StudentAttackAnim_BuildPaperPlane")      ; Avion en papier
    StudentAttackAnim_Register(10, "StudentAttackAnim_BuildPaperPellet")    ; Boulette en papier
    StudentAttackAnim_Register(30, "StudentAttackAnim_BuildRubberBand")     ; Elastique meurtrier
    StudentAttackAnim_Register(43, "StudentAttackAnim_BuildSlingshot")      ; Lance-pierre
    StudentAttackAnim_Register(57, "StudentAttackAnim_BuildCobblestone")    ; Pave de la Sorbonne
    StudentAttackAnim_Register(62, "StudentAttackAnim_BuildSpit")           ; Postillons
    StudentAttackAnim_Register(65, "StudentAttackAnim_BuildThumbtacks")     ; Punaises

    ; --- Grosses mises en scene (US #1010) ---------------------------------
    StudentAttackAnim_Register(25, "StudentAttackAnim_BuildDemotivation")   ; Demotivation
    StudentAttackAnim_Register(28, "StudentAttackAnim_BuildLightning")      ; Eclair
    StudentAttackAnim_Register(37, "StudentAttackAnim_BuildLaughingGas")    ; Gaz hilarant
    StudentAttackAnim_Register(47, "StudentAttackAnim_BuildFaint")          ; Malaise vagal
    StudentAttackAnim_Register(52, "StudentAttackAnim_BuildBadSmell")       ; Odeur deplaisante

    ; --- Sans mise en scene (issue #1045) ----------------------------------
    ; L'etat pose porte lui-meme son visuel (bond de tete du mort de rire, US
    ; #1000) : ni pose, ni contour, ni attente. Le cri commun part de _Start comme
    ; pour toutes les autres.
    StudentAttackAnim_Register(50, "StudentAttackAnim_BuildNone")           ; Mort de rire

    ; --- Tremblement et texte flottant (issue #1047) -----------------------
    StudentAttackAnim_Register(11, "StudentAttackAnim_BuildHorribleNoise")  ; Bruit strident
EndFunc

; Ligne du registre de cette attaque, -1 si elle n'en a pas.
Func StudentAttackAnim_FindRegistryIndex($iAttackId)
    StudentAttackAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aStudentAttackAnimRegistry) - 1
        If Int($g_aStudentAttackAnimRegistry[$i][$SATKREG_ID]) = Int($iAttackId) Then Return $i
    Next
    Return -1
EndFunc

; Nom de la fonction qui construit la partition de cette attaque, "" si aucune.
Func StudentAttackAnim_FindBuilder($iAttackId)
    Local $iRow = StudentAttackAnim_FindRegistryIndex($iAttackId)
    If $iRow < 0 Then Return ""
    Return $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_BUILDER]
EndFunc

; Cette attaque porte-t-elle son propre son des la premiere frame ? Seules celles
; qui le declarent au registre sont privees du cri commun.
Func StudentAttackAnim_HasOwnStartSfx($iAttackId)
    Local $iRow = StudentAttackAnim_FindRegistryIndex($iAttackId)
    If $iRow < 0 Then Return False
    Return ($g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_START_SFX] = True)
EndFunc

; Cette attaque met-elle l'impact sur James en scene elle-meme ? Seules celles qui
; le declarent au registre sont privees de la reaction commune (US #1023).
Func StudentAttackAnim_HasOwnHitFx($iAttackId)
    Local $iRow = StudentAttackAnim_FindRegistryIndex($iAttackId)
    If $iRow < 0 Then Return False
    Return ($g_aStudentAttackAnimRegistry[$iRow][$SATKREG_OWN_HIT_FX] = True)
EndFunc

; La MISE EN SCENE EN COURS debraye-t-elle la reaction commune aux degats ?
;
; Les degats d'une attaque tombent depuis sa propre partition (pas $SATK_RESOLVE) :
; quand James les encaisse, l'index de l'attaque jouee se lit encore ici. C'est LUI
; et non StudentAttackAnim_IsActive qui porte le test : le filet de solde de
; StudentAttackAnim_Stop applique les effets APRES avoir arrete la partition, et
; une attaque abandonnee en route recevrait sinon la reaction qu'elle debraye.
; Hors mise en scene -- degats d'un chemin scripte, d'une cinematique -- l'index
; vaut -1 et la reaction commune joue.
Func StudentAttackAnim_SuppressesTeacherHitFx()
    If $g_iStudentAttackAnimIndex < 0 Or $g_iStudentAttackAnimIndex >= UBound($g_aStudentAttacks) Then Return False

    Return StudentAttackAnim_HasOwnHitFx(Int($g_aStudentAttacks[$g_iStudentAttackAnimIndex][$STUDENT_ATTACK_DEF_ID]))
EndFunc

;--- Partition generique ----------------------------------------------------

; Le lanceur se raidit, crie, et son contour pulse trois fois. LES DEGATS TOMBENT
; DERRIERE LE CONTOUR (US #1027) : le clignotement rouge est ce qui annonce le
; coup, la perte de points de vie doit se lire comme sa consequence.
;
; L'ORDRE DES TROIS PREMIERS PAS EST L'US. Le contour est SYNCHRONE -- la partition
; l'attend, $SATK_GLOW sait se solder tout seul (StudentAttackAnim_IsGlowDone) --
; et la pose passe DEVANT lui : elle fixe les bras une fois pour toutes avant que
; les contours ne soient cuits, et elle est instantanee de toute facon. La pose
; n'etant que NOTEE (composite recuit au rendu), c'est StudentAttackAnim_BeginGlow
; qui force le recuit avant de cuire le contour (issue #1029).
;
; AVANT cette US le contour etait asynchrone et la partition attendait
; $SATK_GENERIC_HOLD_MS (2500 ms) : les trois pulsations (600 ms) etaient finies
; depuis pres de deux secondes quand James encaissait. L'attente forfaitaire a donc
; disparu d'ici -- $SATK_GENERIC_HOLD_MS reste le temps de tenue des mises en scene
; ENREGISTREES, qui, elles, ont de quoi le remplir.
;
; Le battement qui suit le contour est $ATTACK_FX_TO_LOSS_MS, la valeur canonique
; du repo entre un effet et la perte qu'il annonce. Duree totale : 1100 ms.
;
; Le cri ne figure pas ici : StudentAttackAnim_Start le joue avant d'armer la
; partition, pour celle-ci comme pour toutes les autres.
Func StudentAttackAnim_BuildGeneric($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[4][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_RED_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 1], _
            [$SATK_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Partition vide (issue #1045) -------------------------------------------

; Aucune mise en scene : les effets tombent a la premiere frame, rien n'est pose,
; rien n'est a ranger. C'est la partition des attaques dont l'ETAT porte deja le
; visuel -- « Mort de rire » (50) pose un etat qui fait bondir la tete en boucle
; (US #1000), un contour rouge et des bras croises par-dessus n'apporteraient
; rien. Le cri commun n'est pas exempte : il part de StudentAttackAnim_Start.
;
; Le pas est ASYNCHRONE et la partition ne retient donc jamais la timeline : la
; resolution immediate est ici le comportement voulu, pas la regression que l'US
; #1006 a supprimee. Le filet de tests\test_student_attack_registry qui exige un
; pas synchrone ne s'applique pas a cette partition-la.
Func StudentAttackAnim_BuildNone($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[1][$SAT_COLS] = [ _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Bruit strident (issue #1047) -------------------------------------------

; Bruit strident (11). L'eleve se raidit (bras croises, dents), une seconde passe,
; puis l'ecran tremble de haut en bas trois fois -- le meme tremblement que
; l'explosion du gaz hilarant -- tandis que le cri « ScriiIiIii !!! » arrive en
; fondu au-dessus de sa tete, sur le bruit strident. Le cri tient en place, puis
; s'en va en remontant : c'est A CET INSTANT que l'eleve rit et que James encaisse.
;
; LE TEXTE FLOTTANT EST LE PAS SYNCHRONE, et il rend la main au DEBUT de sa
; remontee (dash + hold, 3000 ms), pas a sa fin : le rire et $SATK_RESOLVE tombent
; quand le cri commence a s'effacer, et le fondu d'une seconde se joue tout seul,
; la partition deja rangee -- le texte vit dans $g_aTeacherHpChanges, hors de la
; partition, rien ne l'arrete.
;
; Le tremblement est ASYNCHRONE : il dure 600 ms, le texte le recouvre.
; Le cri commun n'est pas exempte : il part de StudentAttackAnim_Start.
Func StudentAttackAnim_BuildHorribleNoise($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SATK_SHAKE, 0, $SATK_SHAKE_DELTA_Y, $SATK_SHAKE_MS, $SATK_GAS_SHAKE_OSCILLATIONS, 0, 0], _
            [$SATK_SFX, $SATK_SFX_NOISE, 0, 0, 0, 0, 0], _
            [$SATK_FLOAT_TEXT, "S_HorribleNoise", $STUDENT_NOISE_TEXT_RGB, $STUDENT_NOISE_OUTLINE_RGB, 0, 0, 1], _
            [$SATK_SFX, $SATK_SFX_LAUGH_MEAN, 0, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Partitions de voix et de mimique (US #1008) -----------------------------

; Treize attaques mises en scene par la pose, la voix et des Fx legers. Chacune
; ne contient QUE ce que sa specification enumere : neuf d'entre elles sont donc
; muettes et sans contour, la popup du nom de l'attaque restant le seul repere
; commun (elle est posee en amont, dans StudentAttacks_ApplyAttack).
;
; TROIS PIEGES VALENT POUR TOUTES :
;   - UN PAS SYNCHRONE AU MOINS. Onze de ces partitions n'en ont qu'un. Le perdre
;     ferait tomber $SATK_RESOLVE dans la frame d'armement -- la regression exacte
;     que l'US #1006 a supprimee. Verrouille par tests\test_student_attack_registry.
;   - LA COLONNE DES BRAS NE VAUT -1 QUE SUR UNE POSE UNIQUE. Une pose repetee qui
;     laisse -1 fait retomber les bras sur la pose deduite de l'ennui, ce qui perime
;     les contours de glow et declenche trois convolutions (cf. $bArmsChanged dans
;     Student_EnsureCompositeUpper).
;   - $STATE_FX_LAUGH_CYCLE_MS SE PASSE EXPLICITEMENT en A2 d'un $SATK_HEAD_BOB :
;     le defaut de StudentAttackAnim_LaughBob ne s'applique pas depuis une
;     partition, et un 0 y est un no-op silencieux.
;
; Durees utiles : $SATK_SAY en style TAP synchrone tient (repetitions - 1) * 250
; + 1250 ms, en style TAP_BURST (repetitions - 1) * 250 + 700 ms ; $SATK_HEAD_BOB
; synchrone tient cycles * 200 ms ; un contour de trois pulsations dure 600 ms EN
; PARALLELE des pas suivants.

; Baillement (5). Bras croises, bouche en O, yeux fermes, bulles, et un "Awwww..."
; qui monte au-dessus de la tete.
Func StudentAttackAnim_BuildYawn($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ASLEEP, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_FX, $TCS_GFX_BUBBLES, 0, $SATK_BUBBLES_OFFSET_Y, 0, $PAL_SOURCE, 0], _
            [$SATK_SAY, "S_Yawn", $SATK_SAY_TAP, 1, 0, 0, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Chuchotement (14). La pose laisse $STUDENT_MOUTH_NONE en A1 pour NE PAS couper
; l'alternance qui la suit : elle ne fixe que les yeux et les bras.
;
; Les six « Pssst » partent en rafale eparpillee, comme les « Hin » et les « Bip ! »
; (issue #1121). La volee reste ASYNCHRONE, c'est l'attente qui porte la duree --
; sinon un reglage de $TCS_TAP_TEXT_STAGGER_MS changerait la duree de l'attaque.
; La rafale (1950 ms) finit dans l'attente.
Func StudentAttackAnim_BuildWhisper($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_NONE, $STUDENT_EYES_NEUTRE, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_MOUTH_LOOP, $STUDENT_MOUTH_OOH, $STUDENT_MOUTH_SOURIRE, $SATK_MOUTH_SWAP_MS, 0, 0, 0], _
            [$SATK_SAY, "S_Whisper", $SATK_SAY_TAP_BURST, 6, 0, 0, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Fredonne (36). Le -1 en colonne des bras est sur : la pose est unique.
Func StudentAttackAnim_BuildHum($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_NONE, $STUDENT_EYES_NEUTRE, -1, 0, 0, 0], _
            [$SATK_MOUTH_LOOP, $STUDENT_MOUTH_OOH, $STUDENT_MOUTH_SOURIRE, $SATK_MOUTH_SWAP_MS, 0, 0, 0], _
            [$SATK_FX, $TCS_GFX_NOTES, 0, 15, 0, $PAL_SOURCE, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Endormi (31). La pose n'est qu'un raccord : $SATK_RESOLVE pose l'etat 0, dont
; le visuel d'etat ($STATE_VFX_TABLE) reprend ensuite le visage.
Func StudentAttackAnim_BuildAsleep($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[4][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ASLEEP, $STUDENT_ARMS_HOLD_HEAD, 0, 0, 0], _
            [$SATK_FX, $TCS_GFX_BUBBLES, 0, $SATK_BUBBLES_OFFSET_Y, 0, $PAL_SOURCE, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Ennui (33 et 34). La plus depouillee du lot : une pose, un temps, les effets.
; Son unique pas synchrone est ce qui separe l'ennui pose de l'ennui annonce.
Func StudentAttackAnim_BuildBoredom($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[3][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_BORED, $STUDENT_EYES_BORED, $STUDENT_ARMS_HOLD_HEAD, 0, 0, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Grimace (38). Langue tiree, surprise, un temps, cinq bonds de tete, puis les
; dents. La seconde pose RE-AFFIRME $STUDENT_ARMS_CROSSED : avec -1 les bras
; retomberaient sur la pose d'ennui et recuiraient les contours.
; Total 750 + 1000 + 750 = $SATK_GENERIC_HOLD_MS, a dessein.
Func StudentAttackAnim_BuildGrimace($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_TIRE_LANGUE, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_FX, $TCS_GFX_SURPRISE, 0, 0, 0, $PAL_SOURCE, 0], _
            [$SATK_WAIT, $SATK_SHORT_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_BOB, $SATK_BOB_LONG, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_WAIT, $SATK_SHORT_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Insulte (40). Surprise JAUNE, sursaut sur place, puis l'eleve lance une replique
; tiree dans [m_taunt] tandis que sa bouche remue -- c'est cette partition qui
; justifie le verbe d'alternance. La bouche grande ouverte coupe l'alternance (une
; pose qui nomme une bouche reprend la main), et la tete pompe cinq fois par-dessus.
;
; LA REPLIQUE ATTEND LA FIN DE LA POPUP DU NOM (issue #1063) : la bulle est ancree
; au meme point, elle la recouvrirait. La bouche ne se met donc a remuer qu'avec la
; bulle, et la bulle synchrone porte la duree de l'alternance -- l'eleve parle tant
; que sa replique est affichee, quelle que soit sa longueur.
Func StudentAttackAnim_BuildInsult($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[9][$SAT_COLS] = [ _
            [$SATK_FX, $TCS_GFX_SURPRISE, 0, 0, 0, $SATK_YELL_FX_COLOR, 0], _
            [$SATK_HOP, $SATK_HOP_PX, $SATK_HOP_MS, 0, 0, 0, 1], _
            [$SATK_POSE, $STUDENT_MOUTH_NONE, $STUDENT_EYES_NEUTRE, -1, 0, 0, 0], _
            [$SATK_WAIT_NAME_POPUP, 0, 0, 0, 0, 0, 1], _
            [$SATK_MOUTH_LOOP, $STUDENT_MOUTH_OOH, $STUDENT_MOUTH_SOURIRE, $SATK_MOUTH_SWAP_MS, 0, 0, 0], _
            [$SATK_SAY_RANDOM, "m_taunt", $SATK_SAY_BUBBLE, 1, 0, 0, 1], _
            [$SATK_POSE, $STUDENT_MOUTH_OUVERTE, -1, -1, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_LONG, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Rire sardonique (71). Le seul son est le rire, AU LIEU du cri d'attaque : c'est
; l'une des deux partitions exemptees au registre ($SATKREG_OWN_START_SFX).
;
; LES SIX « Hin » PARTENT AVEC LE RIRE (issue #1067), en rafale eparpillee : les
; trois bonds de tete sont donc ASYNCHRONES -- synchrones, ils retenaient la rafale
; 600 ms derriere le son. Ils pompent sur leur horloge propre pendant que les taps
; montent, et c'est la rafale synchrone qui porte la duree : 1950 ms.
Func StudentAttackAnim_BuildSnigger($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_SFX_LAUGH, 0, 0, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 0], _
            [$SATK_SAY, "S_Snigger", $SATK_SAY_TAP_BURST, 6, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Sonnerie de la mort (75). La plus longue du lot, et l'une des trois a couper son
; propre son : dix "Bip !" en rafale eparpillee (2950 ms) pendant lesquels l'eleve
; jette deux regards a droite, la tete se penche sur le telephone, un temps, le
; "..." du silence, la sonnerie s'arrete, le bip du mode silencieux, un temps, et
; la tete se redresse.
;
; LES REGARDS SE JOUENT PENDANT LES BIP, et la rafale est donc ASYNCHRONE (issue
; #1067) : ce sont les attentes et les regards qui portent sa duree, le dernier
; temps ($SATK_PHONE_RING_TAIL_MS) etant calcule pour finir avec le dernier Bip. Ils
; s'arretent AVANT le penche : le miroir du tour de tete retournerait le decalage.
;
; Le $SATK_HEAD_OFFSET(0, 0) final N'EST PAS un doublon du rangement de
; StudentAttackAnim_Stop : c'est un temps de la mise en scene, il doit se voir
; AVANT les degats, la ou Stop tombe apres $SATK_RESOLVE. Le rangement de Stop
; reste le filet des chemins d'abandon (SkipToEnd, sortie de classe, fermeture).
Func StudentAttackAnim_BuildPhoneRing($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[17][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_SFX_RINGTONE, 0, 0, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_SAY, "S_PhoneRing", $SATK_SAY_TAP_BURST, $SATK_PHONE_RING_TAPS, 0, 0, 0], _
            [$SATK_WAIT, $SATK_PHONE_GLANCE_FIRST_WAIT_MS, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_TURN, $SATK_PHONE_GLANCE_MS, 0, 0, 0, 0, 1], _
            [$SATK_WAIT, $SATK_PHONE_GLANCE_GAP_MS, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_TURN, $SATK_PHONE_GLANCE_MS, 0, 0, 0, 0, 1], _
            [$SATK_WAIT, $SATK_PHONE_RING_TAIL_MS, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_WAIT, $SATK_BEAT_MS, 0, 0, 0, 0, 1], _
            [$SATK_SAY, "S_Silence", $SATK_SAY_BUBBLE, 1, 0, 0, 0], _
            [$SATK_SFX_STOP, $SATK_SFX_RINGTONE, 0, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_BIP, 0, 0, 0, 0, 0], _
            [$SATK_SAY, "S_PhoneOff", $SATK_SAY_TAP, 1, 0, 0, 0], _
            [$SATK_WAIT, $SATK_BEAT_MS, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Cape d'invisibilite (13). Rien a ecrire pour la semi-transparence : elle est
; portee par l'etat 9, que $SATK_RESOLVE pose et que Render_IsStudentInvisible
; lit. TOUTE la valeur de cette partition est l'ordonnancement -- la fumee
; d'abord, la disparition ensuite.
Func StudentAttackAnim_BuildInvisibility($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[4][$SAT_COLS] = [ _
            [$SATK_FX, $TCS_GFX_SMOKE, 0, -10, 0, $PAL_SOURCE, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_NONE, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_WAIT, $SATK_SHORT_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Regard obsedant (70). La seule du lot a porter un contour, et il est BLEU.
; $STUDENT_MOUTH_HIDE (US #1007) est la seule facon d'imposer "pas de bouche" :
; il est lu avant le test >= 0 et apres le FORCE du visuel d'etat, si bien qu'un
; eleve KO reste sans bouche quoi qu'il arrive.
;
; LE CONTOUR SE CUIT SUR LA TETE PENCHEE (issue #1067) : pose et decalage de tete
; passent DEVANT lui. Le decalage est cuit dans le composite haut, que
; StudentAttackAnim_BeginGlow recuit avant de cuire le contour ; en premier pas, le
; contour gardait la silhouette d'avant le penche -- et la pose qui changeait les
; bras le JETAIT (issue #1029). Les trois pas sont instantanes : tout part dans la
; meme frame, comme avant.
Func StudentAttackAnim_BuildStare($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_HIDE, $STUDENT_EYES_REGARD_OBSEDENT, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_BLUE_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 0], _
            [$SATK_FX, $TCS_GFX_PSY_ATTACK, 0, 7, 0, $PAL_SOURCE, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Largue (44). Le cri seul -- celui de StudentAttackAnim_Start : ni pose, ni
; contour. L'attaque se retourne contre l'eleve (etat 18) et sa specification la
; veut nue, si bien qu'il ne reste ici que le temps et la resolution.
;
; L'ATTENTE EST OBLIGATOIRE, et elle l'est d'autant plus depuis que le cri a quitte
; la partition : sans elle $SATK_RESOLVE tombe dans la frame d'armement et l'etat
; retombe a l'instant du declenchement.
Func StudentAttackAnim_BuildLost($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[2][$SAT_COLS] = [ _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Raclement de chaise (67). Le gabarit generique PLUS le raclement, qui part dans
; la meme frame que le cri commun. ELLE N'EST PAS EXEMPTEE DU CRI bien qu'elle
; commence par un $SATK_SFX : c'est pour ce cas que l'exemption se declare au
; registre plutot que de se deduire du premier pas.
;
; La pose passe DEVANT le contour (issue #1067), comme dans la partition generique :
; derriere lui, elle croisait les bras d'un eleve qui ne les avait pas croises, et
; le recuit des glows standard JETAIT le contour a peine cuit (issue #1029).
Func StudentAttackAnim_BuildChairScrape($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_SFX_CHAIR_DRAG, 0, 0, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_RED_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Partitions a projectile (US #1009) --------------------------------------

; Sept attaques qui envoient quelque chose sur James. LA REGLE COMMUNE, et la
; raison d'etre de l'US : le pas $SATK_PROJ est SYNCHRONE, si bien que le
; $SATK_RESOLVE qui le suit tombe A L'IMPACT. James perd sa vie quand le
; projectile le touche, pas quand l'eleve le lance -- ce qui, avant l'US #1006,
; arrivait dans la meme frame que la popup du nom de l'attaque.
;
; LE PENCHE DU LANCEUR NE DEMANDE AUCUNE MACHINERIE. Les trois lignes
;   $SATK_HEAD_OFFSET(lean) / $SATK_PROJ(synchrone) / $SATK_HEAD_OFFSET(0, 0)
; le font durer EXACTEMENT le temps de vol, quel qu'il soit : le decalage tient
; jusqu'a ce qu'un pas le range, et le pas du milieu attend l'arrivee. Le remettre
; a zero ICI et pas seulement dans StudentAttackAnim_Stop est necessaire : le
; rangement de Stop tombe apres $SATK_RESOLVE, l'eleve resterait donc penche
; pendant l'impact.
;
; « Punaises » est la seule du lot a ne rien lancer : ses punaises ne visent pas
; James (target 'other') et tombent sur la victime (Fx_ItemRain).

; Avion en papier (3). La plus nue des sept : l'avion EST la mise en scene. Son
; vol est long (vitesse de marche, cf. StudentPaperPlane.au3) et c'est lui, et non
; une attente, qui donne son rythme a l'attaque. Le souffle du lancer part dans
; la meme frame que l'avion (issue #1119).
Func StudentAttackAnim_BuildPaperPlane($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_WIND_LONG, 0, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_PLANE, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Boulette en papier (10). Trois bonds de tete pour armer le bras, puis la
; boulette. Aucune pose : les bonds suffisent a dire le geste.
Func StudentAttackAnim_BuildPaperPellet($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_PELLET, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Elastique meurtrier (30). Les dents serrees de la visee, cinq bonds -- l'elastique
; se tend plus longtemps qu'une boulette ne s'arme --, trois tirs jaunes en
; trajectoire TENDUE, et le flash de l'impact. Le flash est ASYNCHRONE : il couvre
; la perte de vie qui le suit.
;
; La seule volee du jeu : ses trois elastiques partent a $SATK_PROJ_VOLLEY_STAGGER_MS
; d'ecart (US #1025), l'ecart etant porte par le prereglage et non par cette
; partition -- rien a ecrire ici pour l'obtenir. Le claquement part dans la
; frame du premier elastique (issue #1130).
Func StudentAttackAnim_BuildRubberBand($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[8][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_LONG, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_ELASTIC, 0, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_RUBBER, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_FX_SCREEN, $TCS_GFX_FLASH_BANG, $PAL_SOURCE, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Lance-pierre (43). Les dents serrees de la visee, trois bonds, un caillou gris.
; Le -1 en colonne des bras est sur : la pose est unique.
;
; LE CAILLOU VOLE EN SONNANT (issue #1067) : la chute part avec lui, se coupe quand
; il touche James -- le $SATK_PROJ synchrone date l'impact --, et le gros coup
; sonne a sa place.
Func StudentAttackAnim_BuildSlingshot($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[9][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, -1, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_FALL, 0, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_SLING, 0, 0, 0, 0, 1], _
            [$SATK_SFX_STOP, $SATK_SFX_FALL, 0, 0, 0, 0, 0], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_BIG_HIT, 0, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Pave de la Sorbonne (57). La plus fournie des sept, et la plus sonore : le
; sifflement du lancer, la chute PENDANT LE VOL -- elle part avec le projectile et
; se coupe a l'impact (issue #1067) --, puis le gros coup a l'arrivee. Le pave est
; lourd ($SATK_PROJ_SPEED_HEAVY, forte cloche), et son impact fait un flash ET de
; la fumee sur James.
Func StudentAttackAnim_BuildCobblestone($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[12][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_SFX, $SATK_SFX_WIND, 0, 0, 0, 0, 0], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_FALL, 0, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_COBBLE, 0, 0, 0, 0, 1], _
            [$SATK_SFX_STOP, $SATK_SFX_FALL, 0, 0, 0, 0, 0], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_BIG_HIT, 0, 0, 0, 0, 0], _
            [$SATK_FX_SCREEN, $TCS_GFX_FLASH_BANG, $PAL_SOURCE, 0, 0, 0, 0], _
            [$SATK_FX_TEACHER, $TCS_GFX_SMOKE_BOMB, 0, 0, 0, $PAL_SOURCE, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Postillons (62). L'eternuement : la surprise du nez qui part (yeux etonnes,
; bouche en O), le sursaut sur place, l'ecran qui tremble deux fois, le « Atchaaa !! »,
; et sept points blancs. Ce sont les SEULS projectiles du lot a n'avoir aucune
; animation d'impact -- de la salive ne fait pas de debris.
Func StudentAttackAnim_BuildSpit($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[8][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HOP, $SATK_HOP_PX, $SATK_HOP_MS, 0, 0, 0, 1], _
            [$SATK_SHAKE, 0, $SATK_SHAKE_DELTA_Y, $SATK_SHAKE_MS, $SATK_SHAKE_OSCILLATIONS, 0, 0], _
            [$SATK_SAY, "S_Sneeze", $SATK_SAY_TAP, 1, 0, 0, 0], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_SPIT, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Punaises (65). LA SEULE DES SEPT QUI NE LANCE RIEN : ses punaises visent la
; chaise d'un camarade, pas James (target 'other', etat 3), et tombent sur lui.
; Elle n'a donc ni $SATK_PROJ ni penche de tete -- l'averse remplace le vol, et
; l'attente qui la suit est ce qui separe l'effet vu de l'etat pose
; ($ATTACK_FX_TO_LOSS_MS).
;
; L'AVERSE TOMBE SUR LA VICTIME, PAS SUR LE LANCEUR (#1049) : $SATK_FX_VICTIM et
; non $SATK_FX. C'est l'eleve qui devient « Debile » qu'on doit voir vise, et c'est
; lui qui reagit : surpris des que les punaises tombent, il sursaute $SATK_BEAT_MS
; plus tard, s'endort sous un contour qui monte et redescend, puis on le regarde
; $SATK_THUMBTACKS_DAZE_MS avant que l'etat ne tombe. La bouche reste en O jusqu'au
; bout : une pose remet a l'etat de jeu tout champ laisse a -1.
Func StudentAttackAnim_BuildThumbtacks($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[10][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_FX_VICTIM, $TCS_GFX_ITEM_RAIN, 0, 0, 0, $PAL_WHITE, 0], _
            [$SATK_POSE_VICTIM, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, -1, 0, 0, 0], _
            [$SATK_WAIT, $SATK_BEAT_MS, 0, 0, 0, 0, 1], _
            [$SATK_HOP_VICTIM, $SATK_HOP_PX, $SATK_HOP_MS, 0, 0, 0, 1], _
            [$SATK_POSE_VICTIM, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ASLEEP, -1, 0, 0, 0], _
            [$SATK_GLOW_FADE, $COLOR_STUDENT_ATTACK_GLOW_THUMBTACKS_RGB, $SATK_THUMBTACKS_GLOW_MS, 0, $SATK_TARGET_VICTIM, 0, 0], _
            [$SATK_WAIT, $SATK_THUMBTACKS_DAZE_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Grosses mises en scene (US #1010) ---------------------------------------

; Les cinq partitions les plus lourdes du jeu. TROIS REGLES LEUR SONT COMMUNES, et
; les trois viennent de ce que le moteur ne sait pas faire :
;
;   - UN Fx MARQUE « (sync) » S'ECRIT $SATK_FX PUIS $SATK_WAIT. Le moteur de
;     particules ne notifie pas la mort d'une volee, et les cinq colonnes
;     d'arguments de $SATK_FX sont toutes prises : il n'y a pas de place pour une
;     duree. L'attente qui suit EST la duree, et c'est aussi elle qui separe
;     l'effet vu de la perte annoncee ($ATTACK_FX_TO_LOSS_MS = $SATK_BEAT_MS).
;     Meme geste que « Punaises » juste au-dessus.
;
;   - LE NOIR DES Fx PASSE PAR UNE COUCHE A PART. La composition du moteur est
;     ADDITIVE : une particule noire n'y ecrirait rien du tout. Les effets sombres de
;     « Demotivation » prennent donc $FX_COL_ATTACK_BLACK, la seule couleur que le
;     moteur detourne vers sa couche SOMBRE, soustraite de la scene (US #1051). Le
;     contour, lui, est un bitmap cuit HORS du moteur de particules et garde sa propre
;     constante ($COLOR_STUDENT_ATTACK_GLOW_DARK_RGB).
;
;   - UN EFFET QUI PARLE DE « PIEDS » NE PREND PAS L'ANCRE TETE. Fx_Nova est le seul
;     de ce lot dans ce cas (son source lit getFeet()) : il passe par $SATK_FX_SEAT.

; Demotivation (25). Le contour sombre pulse, une onde NOIRE CONVERGE sur l'eleve,
; il bondit deux fois plus haut que quiconque, une nova noire part de ses pieds quand
; il est au sommet, sa tete pompe, et une seconde onde noire s'ouvre a l'atterrissage.
;
; LE SAUT REND LA MAIN AU SOMMET (A3 = 1) et non a l'atterrissage : c'est la seule
; facon que la nova parte quand l'eleve est EN HAUT. Il retombe ensuite sur l'horloge
; du slot (StudentAttackAnim_UpdateHopLanding), pendant que les pas suivants jouent.
;
; LE BOND DE TETE EST DONC ASYNCHRONE, ce qui est rare dans le module : il a son
; horloge propre et doit pomper PENDANT la descente, la ou un pas synchrone tiendrait
; 600 ms et repousserait l'onde de l'atterrissage bien apres l'atterrissage. La
; descente, elle, est attendue explicitement -- c'est ce qui fait tomber la seconde
; onde AU MOMENT ou l'eleve touche sa chaise.
Func StudentAttackAnim_BuildDemotivation($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[10][$SAT_COLS] = [ _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_DARK_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 0], _
            [$SATK_FX, $TCS_GFX_SMOKE_NOVA, 0, 0, 1, $FX_COL_ATTACK_BLACK, 0], _
            [$SATK_WAIT, $SATK_BEAT_MS, 0, 0, 0, 0, 1], _
            [$SATK_HOP, $SATK_BIG_HOP_PX, $SATK_HOP_MS, 1, 0, 0, 1], _
            [$SATK_FX_SEAT, $TCS_GFX_NOVA, 0, 0, 0, $FX_COL_ATTACK_BLACK, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 0], _
            [$SATK_WAIT, $SATK_HOP_FALL_MS, 0, 0, 0, 0, 1], _
            [$SATK_FX, $TCS_GFX_SMOKE_NOVA, 0, 0, 0, $FX_COL_ATTACK_BLACK, 0], _
            [$SATK_WAIT, $SATK_BEAT_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Eclair (28). La seule attaque du jeu qui fasse REAGIR JAMES : l'eleve se charge,
; foudroie le prof, et le prof encaisse en etincelant.
;
; LA CHARGE ET L'ECLAIR PARTAGENT LEUR COULEUR ($FX_COL_LIGHTNING, 0x00BFFF, le
; defaut de Fx_Lightning) : c'est ce qui fait lire les deux comme un seul geste.
;
; L'ATTENTE ENTRE LES DEUX EST OBLIGATOIRE, et elle n'est pas dans la specification.
; Sans elle, la charge et la decharge tombent dans la MEME frame -- la timeline
; enchaine tous les pas instantanes d'un bloc -- et la charge ne se voit jamais.
;
; L'ECLAIR PART AU DEBUT DU FONDU DU DERNIER TRAIT DE LA CHARGE (issue #1053) :
; c'est $CFG_CHARGE_LAST_FADE_MS, derivee des reglages de Fx_Charge, et non un
; temps fixe. Avec un battement de 500 ms, il partait au quart de la charge,
; pendant que les traits s'allumaient encore.
Func StudentAttackAnim_BuildLightning($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, $STUDENT_EYES_REGARD_OBSEDENT, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_FX, $TCS_GFX_CHARGE, 0, 0, 0, $FX_COL_LIGHTNING, 0], _
            [$SATK_WAIT, $CFG_CHARGE_LAST_FADE_MS, 0, 0, 0, 0, 1], _
            [$SATK_FX_BEAM, $TCS_GFX_LIGHTNING, $FX_COL_LIGHTNING, 0, 0, 0, 0], _
            [$SATK_TEACHER_REACT, $SATK_REACT_SPARK, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Gaz hilarant (37). La plus longue chaine du jeu : l'eleve annonce sa grenade, un
; temps, il sursaute, et tout part d'un coup -- l'explosion, le flash, l'ecran qui
; tremble, la fumee jaune et les points jaunes.
;
; LE SURSAUT EST SYNCHRONE ET IL PRECEDE L'EXPLOSION : c'est lui qui date le boum.
; Tout ce qui suit est ASYNCHRONE et tombe donc dans une seule frame, ce qui est
; exactement l'effet voulu. L'attente finale, elle, separe l'explosion vue de la
; perte de points ($ATTACK_FX_TO_LOSS_MS) : sans elle, le prof encaisse dans la
; frame du flash.
;
; Le $fPower de Fx_DotsExplosion est INERTE (documente dans ParticleEngine.au3) :
; aucun reglage a esperer de ce cote, la couleur et le nombre sont les seuls leviers.
Func StudentAttackAnim_BuildLaughingGas($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[10][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_SAY, "S_Grenade", $SATK_SAY_BUBBLE, 1, 0, 0, 0], _
            [$SATK_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SATK_HOP, $SATK_HOP_PX, $SATK_HOP_MS, 0, 0, 0, 1], _
            [$SATK_SFX, $SATK_SFX_EXPLOSION, 0, 0, 0, 0, 0], _
            [$SATK_FX_SCREEN, $TCS_GFX_FLASH_BANG, $PAL_SOURCE, 0, 0, 0, 0], _
            [$SATK_SHAKE, 0, $SATK_SHAKE_DELTA_Y, $SATK_SHAKE_MS, $SATK_GAS_SHAKE_OSCILLATIONS, 0, 0], _
            [$SATK_FX, $TCS_GFX_SMOKE_NOVA, 0, 0, 0, $SATK_YELL_FX_COLOR, 0], _
            [$SATK_FX, $TCS_GFX_DOTS_EXPLOSION, 0, 0, 0, $SATK_YELL_FX_COLOR, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Malaise vagal (47). L'eleve tourne de l'oeil : bouche triste, un sursaut, un « !! »,
; sa tete verdit puis se decolore, et il annonce son malaise avant de tomber (etat 6,
; pose par le gestionnaire scripte 'malaise_vagal' au pas $SATK_RESOLVE).
;
; LA DERNIERE REPLIQUE EST SYNCHRONE, et c'est ce qui donne son sens a la partition :
; l'eleve dit qu'il ne se sent pas bien, PUIS il s'effondre. Asynchrone, le KO
; tomberait dans la frame de la bulle -- il perdrait connaissance en parlant.
;
; Le -1 en colonne des bras est sur : la pose est unique.
Func StudentAttackAnim_BuildFaint($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_TRISTE, -1, -1, 0, 0, 0], _
            [$SATK_HOP, $SATK_HOP_PX, $SATK_HOP_MS, 0, 0, 0, 1], _
            [$SATK_SAY, "S_Malaise", $SATK_SAY_BUBBLE, 1, 0, 0, 1], _
            [$SATK_HEAD_TINT, $COLOR_STUDENT_HEAD_TINT_GREEN_RGB, $SATK_TINT_IN_MS, $SATK_TINT_OUT_MS, _
                    $SATK_TARGET_SELF, 0, 1], _
            [$SATK_SAY, "S_Faint", $SATK_SAY_BUBBLE, 1, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Odeur deplaisante (52). L'eleve retient sa grimace -- sa tete tremble d'un pixel
; cinq fois --, sursaute, la fumee monte du sol, et LES VOISINS verdissent l'un
; apres l'autre avant qu'il ne s'excuse.
;
; C'EST LA SEULE PARTITION DU JEU QUI TOUCHE D'AUTRES ELEVES QUE LE LANCEUR. Les
; teintes sont etalees de 500 ms, jamais posees dans la meme frame : $SATK_TINT_TARGETS
; enfile, la file de SequencedQueue.au3 sert. Une boucle qui teindrait toute la
; classe d'un coup est proscrite depuis #972.
;
; Fx_GroundSmoke prend l'ancre SPRITE et descend lui-meme de 24 unites
; ($CFG_GROUNDSMOKE_OFFSET_Y) : c'est bien $SATK_FX qu'il veut, pas $SATK_FX_SEAT.
Func StudentAttackAnim_BuildBadSmell($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_NONE, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_SHAKE, $SATK_HEAD_SHAKE_DX, $SATK_HEAD_SHAKE_CYCLES, $SATK_HEAD_SHAKE_MS, 0, 0, 1], _
            [$SATK_HOP, $SATK_HOP_PX, $SATK_HOP_MS, 0, 0, 0, 1], _
            [$SATK_FX, $TCS_GFX_GROUND_SMOKE, 0, 0, 0, $PAL_SOURCE, 0], _
            [$SATK_TINT_TARGETS, $COLOR_STUDENT_HEAD_TINT_GREEN_RGB, $SATK_TINT_IN_MS, $SATK_TINT_OUT_MS, _
                    $SATK_TINT_STAGGER_MS, 0, 1], _
            [$SATK_SAY, "S_Oops", $SATK_SAY_BUBBLE, 1, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Cycle de vie -----------------------------------------------------------

Func StudentAttackAnim_EnsureInit()
    If $g_bStudentAttackAnimInit Then Return
    $g_bStudentAttackAnimInit = True
    SatTimeline_Init($g_aStudentAttackAnimTimeline)
EndFunc

Func StudentAttackAnim_IsActive()
    StudentAttackAnim_EnsureInit()
    Return SatTimeline_IsActive($g_aStudentAttackAnimTimeline)
EndFunc

; Arme la mise en scene de $iAttackIndex pour $iStudent. La cle logique est
; retenue telle quelle : c'est le pas $SATK_RESOLVE qui la rejouera.
;
; Une partition deja en cours est SOLDEE avant (ses effets appliques) plutot
; qu'abandonnee : une attaque ne doit jamais disparaitre sans avoir eu lieu. En
; pratique le verrou de StudentAttacks_HasPendingAnimations rend le cas
; impossible -- c'est une ceinture, pas un chemin nominal.
Func StudentAttackAnim_Start($iStudent, $iAttackIndex, $sLogicKey)
    StudentAttackAnim_EnsureInit()
    If StudentAttackAnim_IsActive() Then StudentAttackAnim_SkipToEnd()

    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        StudentAttacks_ResolveEffects($iStudent, $iAttackIndex, $sLogicKey)
        Return
    EndIf

    $g_iStudentAttackAnimStudent = Int($iStudent)
    $g_iStudentAttackAnimIndex = Int($iAttackIndex)
    $g_sStudentAttackAnimLogicKey = $sLogicKey
    $g_bStudentAttackAnimResolved = False

    Local $iAttackId = -1
    $g_iStudentAttackAnimVictim = -1
    If $iAttackIndex >= 0 And $iAttackIndex < UBound($g_aStudentAttacks) Then
        $iAttackId = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ID])
        ; Cible 'other' : la victime est tiree ICI, une fois pour toutes (#1049).
        ; Tiree au pas $SATK_RESOLVE comme les autres cibles, elle tomberait apres
        ; l'effet qui la designe -- « Punaises » faisait pleuvoir sur le lanceur.
        Local $sTarget = StringLower(StringStripWS(String($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_TARGET]), 3))
        If $sTarget = "other" Then $g_iStudentAttackAnimVictim = StudentAttacks_PickRandomOther($g_iStudentAttackAnimStudent)
    EndIf

    ; LE CRI COMMUN PART D'ICI, et non d'un pas de partition : c'est une regle par
    ; defaut, une exception ne se declare qu'au registre. Ecrit ligne a ligne, il
    ; s'oubliait -- 23 des 26 mises en scene demarraient en silence.
    If Not StudentAttackAnim_HasOwnStartSfx($iAttackId) Then Sound_PlaySfx($SATK_ATTACK_SFX)

    Local $sBuilder = StudentAttackAnim_FindBuilder($iAttackId)
    If $sBuilder = "" Then $sBuilder = "StudentAttackAnim_BuildGeneric"

    Local $aSteps = Call($sBuilder, $g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex)
    ; Un constructeur introuvable ou muet ne doit pas avaler l'attaque : on
    ; retombe sur la partition generique plutot que de ne rien jouer.
    If @error Or Not IsArray($aSteps) Then
        $aSteps = StudentAttackAnim_BuildGeneric($g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex)
    EndIf

    $g_aStudentAttackAnimSteps = $aSteps
    SatTimeline_Start($g_aStudentAttackAnimTimeline)
EndFunc

; Range tout ce que la partition a pose et rend la main. Les effets non encore
; appliques le sont ici : c'est le filet qui garantit qu'AUCUNE attaque ne passe
; sans consequence, quelle que soit la partition ou la facon dont elle se termine.
Func StudentAttackAnim_Stop()
    StudentAttackAnim_EnsureInit()
    SatTimeline_Stop($g_aStudentAttackAnimTimeline)

    If Not $g_bStudentAttackAnimResolved And $g_iStudentAttackAnimIndex >= 0 Then
        StudentAttackAnim_Resolve()
    EndIf

    SkillAnim_HopClear($SKILLHOP_SLOT_STUDENT_ATTACK)
    If $g_iStudentAttackAnimStudent >= 0 And $g_iStudentAttackAnimStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iStudentAttackAnimStudent)
        ; Decalage de tete pose par $SATK_HEAD_OFFSET (US #1007) : il tient tout le
        ; reste de la partition, c'est donc ici et nulle part ailleurs qu'il se
        ; range -- sinon la tete de l'eleve reste de travers pour le cours.
        Student_SetHeadOffset($g_iStudentAttackAnimStudent, 0, 0)
    EndIf
    ; Pose de la victime ($SATK_POSE_VICTIM, #1049) : meme raison, sinon elle garde
    ; sa tete etonnee ou endormie pour le reste du cours.
    If $g_iStudentAttackAnimVictim >= 0 And $g_iStudentAttackAnimVictim < UBound($g_aStudents) Then
        Student_ClearExpression($g_iStudentAttackAnimVictim)
    EndIf
    StudentAttackAnim_ClearGlow()
    StudentAttackAnim_ClearFadeGlow()
    StudentAttackAnim_ClearBob()
    ; L'alternance de bouche a son horloge propre : sans ce rangement elle
    ; reecrirait la bouche de l'eleve pour tout le reste du cours.
    StudentAttackAnim_ClearMouthLoop()
    ; Regard de cote coupe en route (issue #1067) : la tete se redresse avec la
    ; partition plutot qu'a l'echeance de son tour de tete.
    StudentAttackAnim_ClearHeadTurn()
    ; Avion en papier en vol (US #1009) : il a son horloge propre lui aussi. Sur un
    ; chemin d'abandon (SkipToEnd, sortie de classe, fermeture) il resterait fige
    ; en plein vol au-dessus de la classe. Les projectiles du moteur, eux, n'ont
    ; rien a ranger : ils vivent dans le pool et meurent a l'arrivee.
    StudentPaperPlane_Reset()
    $g_iStudentAttackProjFlightMs = 0
    ; Exemplaires d'une volee encore en attente (US #1025) : la partition est finie,
    ; ils ne partiront pas. Comme les teintes, ils sont COSMETIQUES et ne sont donc
    ; pas soldes -- les degats, eux, tombent au pas $SATK_RESOLVE, qui a deja attendu
    ; le vol du dernier exemplaire.
    StudentAttackAnim_ClearProjVolley()
    ; Tremblement de tete (US #1010) : horloge propre lui aussi, et il reecrit le
    ; decalage de tete par frame -- sans ce rangement il ecraserait la remise a zero
    ; faite juste au-dessus, et la tete resterait de travers pour le cours.
    StudentAttackAnim_ClearHeadShake()
    ; Teintes encore en file : la partition est finie, les eleves restants ne
    ; verdiront jamais. Elles sont COSMETIQUES et ne sont donc pas soldees comme les
    ; effets -- rien a rattraper, contrairement aux degats.
    StudentAttackAnim_ClearTargetTints()
    ; Reaction de James coupee en pleine etincelle : on lui rend son animation, sinon
    ; Teacher_UpdateAnimationFrame fait tourner l'etincelle pour le reste du cours.
    If TeacherCutscene_IsActive() And $g_iStudentAttackReactPrevAnim >= 0 Then TeacherCutscene_Stop()
    StudentAttackAnim_EndTeacherReact()
    ; Musique attenuee par la partition et jamais retablie (issue #1132) : elle
    ; l'est ici, que la partition finisse ou soit coupee.
    If $g_bStudentAttackMusicDucked Then
        Sound_RestoreMusic()
        $g_bStudentAttackMusicDucked = False
    EndIf

    $g_iStudentAttackAnimStudent = -1
    $g_iStudentAttackAnimIndex = -1
    $g_iStudentAttackAnimVictim = -1
    $g_sStudentAttackAnimLogicKey = ""
    $g_bStudentAttackAnimResolved = False
    ReDim $g_aStudentAttackAnimSteps[0][$SAT_COLS]
EndFunc

; Fermeture du jeu et changement de scene : la partition n'a plus de spectateur,
; ses effets sont appliques sur-le-champ. Meme role que TeacherCutscene_SkipToEnd
; pour les cinematiques de James.
Func StudentAttackAnim_SkipToEnd()
    ; Sons differes de la partition (issue #1132) : annules sur les chemins
    ; d'ABANDON seulement. Une partition qui finit normalement laisse partir ceux
    ; qu'elle a programmes juste avant sa fin, comme l'original -- son
    ; « 300>>SBANK.x() » ne depend pas de la fin de l'animation.
    Sound_CancelPendingSfx($SOUND_OWNER_STUDENT_ATTACK)
    If Not StudentAttackAnim_IsActive() Then Return
    StudentAttackAnim_Stop()
EndFunc

; Sortie de classe (issue #577 pour la popup, meme raison ici) : l'horloge de la
; partition n'avance qu'en classe, elle gelerait et la mise en scene ressurgirait
; au retour. Les effets sont donc soldes avant de partir.
Func StudentAttackAnim_Reset()
    StudentAttackAnim_SkipToEnd()
EndFunc

; Nouveau cours : la classe qui s'en va emporte sa riposte.
Func StudentAttackAnim_ResetForNewCourse()
    StudentAttackAnim_SkipToEnd()
EndFunc

;--- Deroulement ------------------------------------------------------------

Func StudentAttackAnim_Update()
    StudentAttackAnim_EnsureInit()

    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    StudentAttackAnim_UpdateGlow($fDeltaMs)
    StudentAttackAnim_UpdateFadeGlow($fDeltaMs)
    StudentAttackAnim_UpdateBob($fDeltaMs)
    StudentAttackAnim_UpdateMouthLoop($fDeltaMs)
    StudentAttackAnim_UpdateHeadShake($fDeltaMs)
    StudentAttackAnim_UpdateTargetTints($fDeltaMs)
    StudentAttackAnim_UpdateProjVolley($fDeltaMs)

    If Not SatTimeline_IsActive($g_aStudentAttackAnimTimeline) Then Return

    ; Une seule fois par frame, avant la partition : le decalage vertical lu par
    ; le rendu doit valoir la meme chose du debut a la fin de la frame.
    SkillAnim_HopAdvance($SKILLHOP_SLOT_STUDENT_ATTACK, $fDeltaMs)
    ; ... et juste apres, l'atterrissage. Il est solde ICI et non dans le pas du
    ; saut : un saut peut rendre la main AU SOMMET (US #1010) et retomber pendant
    ; les pas suivants -- une horloge propre, comme le contour et le bond.
    StudentAttackAnim_UpdateHopLanding()

    SatTimeline_Update($g_aStudentAttackAnimTimeline, $g_aStudentAttackAnimSteps, $fDeltaMs, _
            "StudentAttackAnim_EnterStep", "StudentAttackAnim_TickStep")

    ; La partition s'est deroulee jusqu'au bout pendant l'appel ci-dessus : on
    ; range dans la foulee, sans laisser une frame de plus a l'eleve fige dans
    ; sa derniere pose.
    If Not SatTimeline_IsActive($g_aStudentAttackAnimTimeline) Then StudentAttackAnim_Stop()
EndFunc

; Fin du saut de l'eleve, sur l'horloge du SLOT et non sur celle du pas : il
; retrouve son pixel de depart et sa table repasse par le cache de composite.
;
; On repasse en phase IDLE plutot que d'appeler SkillAnim_HopClear, qui effacerait
; au passage la pose posee par la partition.
Func StudentAttackAnim_UpdateHopLanding()
    If SkillAnim_HopGetPhase($SKILLHOP_SLOT_STUDENT_ATTACK) <> $SATK_HOP_PHASE Then Return
    If SkillAnim_HopGetMs($SKILLHOP_SLOT_STUDENT_ATTACK) < SkillAnim_HopGetCurveMs($SKILLHOP_SLOT_STUDENT_ATTACK) Then Return
    SkillAnim_HopSetPhase($SKILLHOP_SLOT_STUDENT_ATTACK, $SKILLHOP_PHASE_IDLE)
EndFunc

; Effet instantane d'un pas, joue une fois a l'entree.
Func StudentAttackAnim_EnterStep($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentAttackAnimSteps) Then Return

    Local $iStudent = $g_iStudentAttackAnimStudent
    Switch Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_KIND])
        Case $SATK_END
            SatTimeline_Stop($g_aStudentAttackAnimTimeline)

        Case $SATK_POSE
            ; Une pose qui NOMME une bouche coupe l'alternance en cours : sans ca
            ; la boucle, qui a son horloge propre, reecrirait la bouche a la frame
            ; suivante et la pose ne se verrait jamais. Une pose qui laisse
            ; $STUDENT_MOUTH_NONE (-1, « ne force rien ») la laisse tourner --
            ; c'est ainsi que Chuchotement fixe ses yeux et ses bras AVANT de la
            ; lancer.
            If Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]) <> $STUDENT_MOUTH_NONE Then _
                    StudentAttackAnim_ClearMouthLoop()
            Student_SetExpression($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_SFX
            StudentAttackAnim_PlayStepSfx($iIndex)

        Case $SATK_GLOW
            StudentAttackAnim_BeginGlow($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_FX
            Gfx_PlayAtStudent(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), $iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A5]))

        Case $SATK_FX_VICTIM
            ; Sans victime tiree a l'armement, rien a designer : l'etat ne sera
            ; pose sur personne non plus.
            If $g_iStudentAttackAnimVictim >= 0 Then _
                    Gfx_PlayAtStudent(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), $g_iStudentAttackAnimVictim, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A5]))

        Case $SATK_POSE_VICTIM
            If $g_iStudentAttackAnimVictim >= 0 Then _
                    Student_SetExpression($g_iStudentAttackAnimVictim, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_HOP_VICTIM
            If $g_iStudentAttackAnimVictim >= 0 Then _
                    SkillAnim_HopBegin($SKILLHOP_SLOT_STUDENT_ATTACK, $g_iStudentAttackAnimVictim, $SATK_HOP_PHASE, $SATK_HOP_PHASE, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_GLOW_FADE
            StudentAttackAnim_BeginFadeGlow(StudentAttackAnim_ResolveTarget(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4])), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]))

        Case $SATK_SAY
            StudentAttackAnim_Say($iStudent, String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_SAY_RANDOM
            StudentAttackAnim_Say($iStudent, String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), True)

        Case $SATK_FLOAT_TEXT
            StudentAttackAnim_FloatText($iStudent, String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_HOP
            SkillAnim_HopBegin($SKILLHOP_SLOT_STUDENT_ATTACK, $iStudent, $SATK_HOP_PHASE, $SATK_HOP_PHASE, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_SHAKE
            TeacherCutscene_StartScreenShake(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]))

        Case $SATK_RESOLVE
            StudentAttackAnim_Resolve()

        Case $SATK_HEAD_OFFSET
            Student_SetHeadOffset($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]))

        Case $SATK_HEAD_BOB
            StudentAttackAnim_LaughBob($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]))

        Case $SATK_HEAD_TINT
            StateFx_BeginHeadTint(StudentAttackAnim_ResolveTarget(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4])), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_MOUTH_LOOP
            StudentAttackAnim_BeginMouthLoop($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_SFX_STOP
            Sound_StopSfx(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_PROJ
            StudentAttackAnim_BeginProjectile($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_FX_SCREEN
            Gfx_PlayScreen(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Number($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]))

        Case $SATK_FX_TEACHER
            StudentAttackAnim_PlayFxOnTeacher(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A5]))

        Case $SATK_FX_SEAT
            StudentAttackAnim_PlayFxOnSeat($iStudent, String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A5]))

        Case $SATK_HEAD_SHAKE
            StudentAttackAnim_BeginHeadShake($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_TINT_TARGETS
            StudentAttackAnim_BeginTargetTints(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]))

        Case $SATK_FX_BEAM
            StudentAttackAnim_PlayBeamAtTeacher($iStudent, _
                    String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]))

        Case $SATK_TEACHER_REACT
            StudentAttackAnim_BeginTeacherReact(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_HEAD_TURN
            StudentAttackAnim_BeginHeadTurn($iStudent, Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_SFX_FADE
            Sound_FadeSfx(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Number($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_SFX_LOOP_COUNT
            Sound_PlaySfxLoopCount(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    StudentAttackAnim_StepVolume($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Number($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]))

        Case $SATK_MUSIC_DUCK
            Sound_DuckMusic(Number($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))
            $g_bStudentAttackMusicDucked = True

        Case $SATK_MUSIC_RESTORE
            Sound_RestoreMusic()
            $g_bStudentAttackMusicDucked = False
    EndSwitch
EndFunc

; Joue le son d'un pas $SATK_SFX : volume (A2), panoramique (A3) et delai (A4).
; Un delai part par la file des sons differes, au nom des attaques d'eleves :
; StudentAttackAnim_Stop l'annule si la partition s'arrete avant.
Func StudentAttackAnim_PlayStepSfx($iIndex)
    Local $sPath = String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1])
    Local $fVolume = StudentAttackAnim_StepVolume($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2])
    Local $fPan = Number($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3])
    Local $iDelayMs = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4])
    If $iDelayMs > 0 Then
        Sound_PlaySfxAfter($sPath, $iDelayMs, $fVolume, $fPan, $SOUND_OWNER_STUDENT_ATTACK)
    Else
        Sound_PlaySfxEx($sPath, $fVolume, $fPan)
    EndIf
EndFunc

; Volume d'une colonne de partition : 0 (ou rien) = plein volume, pour que les
; lignes ecrites avant #1132 jouent comme avant.
Func StudentAttackAnim_StepVolume($vValue)
    Local $f = Number($vValue)
    If $f <= 0 Then Return 1
    Return $f
EndFunc

; Eleve vise par un pas : celui que la partition nomme, la victime, ou le lanceur.
; La victime peut valoir -1 (aucun autre eleve actif) : les verbes qui la visent
; se gardent eux-memes d'un eleve hors bornes.
Func StudentAttackAnim_ResolveTarget($iTarget)
    If $iTarget = $SATK_TARGET_VICTIM Then
        Return $g_iStudentAttackAnimVictim
    EndIf
    If $iTarget < 0 Then
        Return $g_iStudentAttackAnimStudent
    EndIf
    Return $iTarget
EndFunc

; Vrai quand le pas est termine. Un pas ASYNCHRONE ($SAT_SYNC a 0) l'est
; toujours d'emblee : il a agi a l'entree, la partition n'a pas a l'attendre.
Func StudentAttackAnim_TickStep($iIndex, $fStepMs)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentAttackAnimSteps) Then Return True

    Local $iKind = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_KIND])
    Local $bSync = (Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_SYNC]) <> 0)

    ; L'attente EST le pas : elle ne se declare pas synchrone, elle l'est.
    If $iKind = $SATK_WAIT Then
        Return ($fStepMs >= Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))
    EndIf
    ; Meme chose pour l'attente de la popup du nom (issue #1063).
    If $iKind = $SATK_WAIT_NAME_POPUP Then Return Not StudentAttacks_IsPopupShown()

    If Not $bSync Then Return True

    Switch $iKind
        Case $SATK_GLOW
            Return StudentAttackAnim_IsGlowDone()

        Case $SATK_SAY, $SATK_SAY_RANDOM
            ; Bulle : on attend qu'elle se soit effacee. Tap : la volee dure le
            ; temps de son etalement, plus la vie du dernier exemplaire -- qui
            ; depend du style (cf. StudentAttackAnim_TapVolleyMs).
            Local $iSayStyle = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2])
            If $iSayStyle = $SATK_SAY_TAP Or $iSayStyle = $SATK_SAY_TAP_BURST Then
                Return ($fStepMs >= StudentAttackAnim_TapVolleyMs($iSayStyle, _
                        Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3])))
            EndIf
            Return StudentSay_IsDone()

        Case $SATK_FLOAT_TEXT
            ; On attend le DEBUT DE LA REMONTEE, pas la fin du texte : les pas qui
            ; suivent datent l'instant ou le cri s'en va (cf. la doc du verbe).
            Return ($fStepMs >= $SATK_FLOAT_DASH_MS + $SATK_FLOAT_HOLD_MS)

        Case $SATK_HOP
            ; Le pas ne fait qu'ATTENDRE : l'atterrissage lui-meme est solde sur
            ; l'horloge du slot (StudentAttackAnim_UpdateHopLanding), pour que le
            ; saut puisse retomber pendant les pas suivants.
            Return StudentAttackAnim_IsHopStepDone($iIndex, $fStepMs)

        Case $SATK_SHAKE
            Return ($fStepMs >= Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_HEAD_BOB
            Return StudentAttackAnim_IsBobDone()

        Case $SATK_HEAD_TINT
            ; La courbe de teinte est la meme pour tout le monde : on l'attend a la
            ; duree annoncee plutot qu'en interrogeant le pilote, qui ne suit qu'une
            ; teinte par eleve et pourrait deja en jouer une autre.
            Return ($fStepMs >= StateFx_TintDurationMs(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3])))

        Case $SATK_PROJ
            ; ON ATTEND L'IMPACT. Le moteur ne notifie pas l'arrivee d'un projectile :
            ; on attend la duree estimee a l'emission, exacte parce que la trajectoire
            ; est lineaire et a vitesse constante. Une estimation de 0 (rien n'est
            ; parti) termine le pas tout de suite plutot que de figer la partition.
            Return ($fStepMs >= $g_iStudentAttackProjFlightMs)

        Case $SATK_HEAD_SHAKE
            Return StudentAttackAnim_IsHeadShakeDone()

        Case $SATK_TINT_TARGETS
            ; Duree figee a l'enfilage : l'ecart entre eleves multiplie par leur
            ; nombre, plus la courbe du dernier. On l'attend a la duree annoncee
            ; plutot qu'en interrogeant le pilote de teinte, pour la meme raison
            ; que $SATK_HEAD_TINT -- il ne suit qu'une teinte par eleve.
            Return ($fStepMs >= $g_iStudentAttackTintTotalMs)

        Case $SATK_TEACHER_REACT
            ; On attend la fin de la MINI-CINEMATIQUE, pas une duree calculee : les
            ; frames de James sont pilotees par TeacherCutscene, c'est lui qui sait
            ; quand il a fini. Une reaction qui n'a pas demarre (aucune cinematique
            ; active) termine le pas tout de suite plutot que de figer la partition.
            If TeacherCutscene_IsActive() Then Return False
            StudentAttackAnim_EndTeacherReact()
            Return True

        Case $SATK_HOP_VICTIM
            ; Meme attente que $SATK_HOP : seul l'eleve qui saute change. Sans
            ; victime, le pas attend quand meme sa duree -- la partition garde son
            ; rythme.
            Return StudentAttackAnim_IsHopStepDone($iIndex, $fStepMs)

        Case $SATK_GLOW_FADE
            Return StudentAttackAnim_IsFadeGlowDone()

        Case $SATK_HEAD_TURN
            ; On attend la duree annoncee, comme une teinte : la tete se redresse
            ; sur l'horloge des tours de tete de vie, que le pas n'a pas a lire.
            Return ($fStepMs >= Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))
    EndSwitch

    Return True
EndFunc

; Attente d'un pas de saut. A3 = 1 : rendre la main AU SOMMET. La courbe est un
; demi-sinus, son sommet tombe donc a la moitie exactement (cf. SkillHop_Arc).
Func StudentAttackAnim_IsHopStepDone($iIndex, $fStepMs)
    Local $iHopMs = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2])
    If Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]) <> 0 Then
        Return ($fStepMs >= ($iHopMs / 2))
    EndIf
    Return ($fStepMs >= $iHopMs)
EndFunc

; Application des degats, de l'ennui et des etats. Idempotente : le drapeau
; empeche un second passage si une partition posait deux fois le verbe.
Func StudentAttackAnim_Resolve()
    If $g_bStudentAttackAnimResolved Then Return
    $g_bStudentAttackAnimResolved = True
    StudentAttacks_ResolveEffects($g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex, _
            $g_sStudentAttackAnimLogicKey, $g_iStudentAttackAnimVictim)
EndFunc

;--- Repliques --------------------------------------------------------------

; $bRandom = $sKey nomme un groupe de tirage de random.txt ($SATK_SAY_RANDOM) et
; non une cle de ui.txt.
Func StudentAttackAnim_Say($iStudent, $sKey, $iStyle, $iRepeat, $bRandom = False)
    Local $sText = ($bRandom ? L10n_Random($sKey) : L10n_Get($sKey))
    If $sText = "" Then Return

    ; Les DEUX styles tap sont semes plus bas : seul ce qui n'en est pas un part en
    ; bulle. Une garde qui ne nommait que $SATK_SAY_TAP envoyait la rafale
    ; eparpillee dans la bulle (issue #1067).
    If $iStyle <> $SATK_SAY_TAP And $iStyle <> $SATK_SAY_TAP_BURST Then
        StudentSay_Show($iStudent, $sText)
        Return
    EndIf

    If $iRepeat < 1 Then $iRepeat = 1
    For $i = 0 To $iRepeat - 1
        If $iStyle = $SATK_SAY_TAP_BURST Then
            ; Rafale eparpillee (issue #1067) : le tap de base, chaque exemplaire
            ; decale a droite selon son rang (issue #1121) -- l'ancrage reste
            ; celui du helper partage.
            Teacher_SpawnStudentTapText($iStudent, $sText, $STATE_APPLY_TAP_RGB, _
                    $i * ($TCS_TAP_TEXT_STAGGER_MS / 1000), $SATK_TAP_BURST_SCATTER, _
                    $TCS_TAP_TEXT_RISE_PX, $TCS_TAP_TEXT_LIFE_MS, $i)
        Else
            Teacher_SpawnStudentTapText($iStudent, $sText, $STATE_APPLY_TAP_RGB, _
                    $i * ($TCS_TAP_TEXT_STAGGER_MS / 1000))
        EndIf
    Next
EndFunc

; Duree d'une volee de taps : son etalement, plus la vie du dernier exemplaire. La
; vie depend du style -- la variante eleve vit plus longtemps que le tap de base de
; la rafale eparpillee (issue #1067).
Func StudentAttackAnim_TapVolleyMs($iStyle, $iRepeat)
    If $iRepeat < 1 Then $iRepeat = 1
    Local $iLifeMs = ($iStyle = $SATK_SAY_TAP_BURST) ? $TCS_TAP_TEXT_LIFE_MS : $STUDENT_TAP_TEXT_LIFE_MS
    Return (($iRepeat - 1) * $TCS_TAP_TEXT_STAGGER_MS) + $iLifeMs
EndFunc

;--- Regard de cote (issue #1067) --------------------------------------------

; Le lanceur regarde a droite pendant $iDurationMs. Le tour de tete est celui de la
; vie des eleves assis : sa propre horloge le redresse a l'echeance, rien a faire
; avancer ici. On retient seulement QUI a tourne la tete, pour que Stop la redresse
; sur un chemin d'abandon.
Func StudentAttackAnim_BeginHeadTurn($iStudent, $iDurationMs)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iDurationMs < 1 Then Return

    Student_TurnHeadFor($iStudent, $iDurationMs)
    $g_iStudentAttackHeadTurnStudent = Int($iStudent)
EndFunc

Func StudentAttackAnim_ClearHeadTurn()
    If $g_iStudentAttackHeadTurnStudent >= 0 Then
        Student_SetHeadTurned($g_iStudentAttackHeadTurnStudent, False)
    EndIf
    $g_iStudentAttackHeadTurnStudent = -1
EndFunc

; Texte flottant borde au-dessus de la tete de l'eleve (issue #1047) : le semeur
; de « Dégâts X2 !! », avec les trois phases reglees par les $SATK_FLOAT_*. Le
; texte vit dans $g_aTeacherHpChanges, hors de la partition : il finit son fondu
; meme si celle-ci est deja rangee.
Func StudentAttackAnim_FloatText($iStudent, $sKey, $iRgb, $iOutlineRgb)
    Local $sText = L10n_Get($sKey)
    If $sText = "" Then Return

    Student_ShowFloatingText($iStudent, $sText, $iRgb, $iOutlineRgb, _
            $SATK_FLOAT_RISE_PX, $SATK_FLOAT_DASH_MS, $SATK_FLOAT_FADE_MS, $SATK_FLOAT_DRIFT_PX, _
            $SATK_FLOAT_HOLD_MS, True)
EndFunc

;--- Projectiles ------------------------------------------------------------

; Envoie le prereglage $iPreset de la tete de l'eleve vers celle de James, et pose
; le temps de vol qu'attendra le pas synchrone. 0 quand rien n'est parti.
;
; LES DEUX POINTS SONT PRIS ICI, A L'EMISSION, ET EN COORDONNEES DE COUCHE : c'est
; ce que veulent les emetteurs, et une couche se lit a la camera de la frame.
; L'avion, lui, vole plusieurs centaines de ms et prend donc du MONDE (son module
; s'en charge).
Func StudentAttackAnim_BeginProjectile($iStudent, $iPreset)
    $g_iStudentAttackProjFlightMs = 0
    If $iPreset < 0 Or $iPreset >= UBound($g_aStudentAttackProjPresets) Then Return

    ; L'avion n'est pas un effet du moteur : c'est un sprite, et son module rend le
    ; temps de vol qu'il s'est calcule.
    If Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_KIND]) = $SATK_PROJ_KIND_SPRITE Then
        $g_iStudentAttackProjFlightMs = StudentPaperPlane_Launch($iStudent)
        Return
    EndIf

    Local $iFromX = 0
    Local $iFromY = 0
    If Not Gfx_GetStudentAnchorPoint($iStudent, $iFromX, $iFromY) Then Return

    Local $iToX = 0
    Local $iToY = 0
    Gfx_GetTeacherAnchorPoint($iToX, $iToY)

    Local $iColor = Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_COLOR])
    Local $iCount = Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_COUNT])
    If $iCount < 1 Then $iCount = 1

    If Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_KIND]) = $SATK_PROJ_KIND_DOTS Then
        ; Une volee de points : le compte passe par le parametre libre de
        ; Gfx_PlayFromTo, les quatre reglages de projObject restent aux defauts.
        Gfx_PlayFromTo($TCS_GFX_PROJ_DOTS, $iFromX, $iFromY, $iToX, $iToY, $iColor, _
                -1, -1, -1, -1, $iCount)
        $g_iStudentAttackProjFlightMs = StudentAttackAnim_EstimateDotsFlightMs($iFromX, $iFromY, _
                $iToX, $iToY, $iCount)
        Return
    EndIf

    ; Seule la vitesse est relue ici : elle date le vol. Les autres reglages du
    ; prereglage sont lus au tir, par StudentAttackAnim_FireProjObject.
    Local $fSpeed = Number($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_SPEED])

    ; UNE VOLEE S'ETALE (US #1025). Le premier exemplaire part sur-le-champ, les
    ; suivants a $iStagger d'ecart : partis ensemble du meme point vers le meme
    ; point, a la meme vitesse et sur la meme courbure, ils se superposent et l'on
    ; ne voit qu'un seul trait -- leur tournoiement, tire au hasard par l'emetteur,
    ; ne suffit pas a les distinguer.
    Local $iStagger = Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_STAGGER])
    If $iStagger < 0 Then $iStagger = 0

    StudentAttackAnim_ClearProjVolley()
    ; La cadence est RELATIVE a l'entree precedente, comme pour les teintes : le
    ; premier part sans attendre (0), les suivants a $iStagger les uns des autres.
    ; Les points de depart et d'arrivee voyagent dans la charge utile plutot que
    ; d'etre relus au tir : le lanceur penche la tete pendant la volee, et les trois
    ; elastiques doivent partir du meme endroit.
    For $i = 1 To $iCount
        If $i = 1 Or $iStagger < 1 Then
            StudentAttackAnim_FireProjObject($iPreset, $iFromX, $iFromY, $iToX, $iToY)
        Else
            SeqQueue_Enqueue($g_aStudentAttackProjQueue, 0, $g_iStudentAttackAnimStudent, $iStagger, _
                    $iPreset & "|" & $iFromX & "|" & $iFromY & "|" & $iToX & "|" & $iToY)
        EndIf
    Next

    ; Ce que le pas synchrone attendra : le DERNIER exemplaire part apres (n - 1)
    ; ecarts, et il lui reste tout son vol. Sans cette rallonge les degats
    ; tomberaient a l'arrivee du premier.
    $g_iStudentAttackProjFlightMs = Projectile_EstimateFlightMs($iFromX, $iFromY, $iToX, $iToY, $fSpeed) _
            + (($iCount - 1) * $iStagger)
EndFunc

; Lance UN exemplaire de la volee. Ses reglages sont relus dans le prereglage
; plutot que recopies dans la file : une entree de file ne transporte qu'une valeur,
; et la charge utile n'a donc a porter que le numero du prereglage et les deux points
; du trajet.
Func StudentAttackAnim_FireProjObject($iPreset, $iFromX, $iFromY, $iToX, $iToY)
    If $iPreset < 0 Or $iPreset >= UBound($g_aStudentAttackProjPresets) Then Return

    Local $iProj = Gfx_PlayFromTo($TCS_GFX_PROJ_OBJECT, $iFromX, $iFromY, $iToX, $iToY, _
            Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_COLOR]), _
            Number($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_SPEED]), _
            Number($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_CURVE]), _
            Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_W]), _
            Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_H]))
    ; Debris a l'arrivee : le seul effet que le moteur sait poser tout seul sur
    ; la mort d'un projectile (meme cablage que la craie du rappel a l'ordre).
    If $iProj >= 0 Then Projectile_SetEnd($iProj, $PRJ_END_PROJHIT)
EndFunc

Func StudentAttackAnim_ClearProjVolley()
    SeqQueue_Clear($g_aStudentAttackProjQueue, $g_fStudentAttackProjClockMs)
EndFunc

Func StudentAttackAnim_UpdateProjVolley($fDeltaMs)
    If SeqQueue_Count($g_aStudentAttackProjQueue) = 0 Then Return
    SeqQueue_Update($g_aStudentAttackProjQueue, $g_fStudentAttackProjClockMs, $fDeltaMs, _
            "StudentAttackAnim_ResolveProjVolleyShot")
EndFunc

; Depart d'un exemplaire en attente. La signature est celle qu'impose
; SeqQueue_Update : les huit colonnes, meme celles qu'on ne lit pas.
Func StudentAttackAnim_ResolveProjVolleyShot($iKind, $vPayload, $iStudent, $iTwinoid = 0, $iDuration = -2, _
        $iSourceEtat = -1, $sStat = "", $sOperator = "")
    Local $aFields = StringSplit(String($vPayload), "|", $STR_NOCOUNT)
    If UBound($aFields) < 5 Then Return
    StudentAttackAnim_FireProjObject(Int($aFields[0]), Int($aFields[1]), Int($aFields[2]), _
            Int($aFields[3]), Int($aFields[4]))
EndFunc

; Temps de vol d'une volee de points, en ms. Deux ecarts avec un projectile
; ordinaire, et ils vont tous les deux dans le sens de l'attente :
;   - CHAQUE POINT A SA VITESSE, tiree entre $CFG_PROJDOTS_SPEED_MIN et _MAX. On
;     prend la plus LENTE : c'est le dernier point arrive qui date l'impact.
;   - CHAQUE POINT A UN DELAI D'ALLUMAGE, tire entre 0 et $iCount * $CFG_PROJDOTS_DELAY_RATIO
;     frames de simulation. On prend le plus long, pour la meme raison.
Func StudentAttackAnim_EstimateDotsFlightMs($iFromX, $iFromY, $iToX, $iToY, $iCount)
    Local $iDelayMs = Int($iCount * $CFG_PROJDOTS_DELAY_RATIO * 1000 / $CFG_SIM_FPS)
    Return Projectile_EstimateFlightMs($iFromX, $iFromY, $iToX, $iToY, _
            $CFG_PROJDOTS_SPEED_MIN * $CFG_PROJDOTS_SPEED_SCALE) + $iDelayMs
EndFunc

; Un effet pose sur la tete de JAMES, en unites monde comme les offsets de
; $SATK_FX. Une seule attaque s'en sert (la fumee du pave), mais elle n'a aucune
; raison d'etre la derniere : un impact sur le prof, ca se voit sur le prof.
Func StudentAttackAnim_PlayFxOnTeacher($sName, $iOffsetX, $iOffsetY, $iParam, $iColor)
    Local $iHeadX = 0
    Local $iHeadY = 0
    Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY)
    Gfx_PlayAtWorld($sName, $iHeadX + $iOffsetX, $iHeadY + $iOffsetY, $iParam, $iColor)
EndFunc

;--- Effets des grosses mises en scene (US #1010) ----------------------------

; Un effet pose au SOL DE LA PLACE du lanceur, la ou $SATK_FX le pose sur sa TETE.
; Fx_Nova est le seul effet de ce lot a le demander : son source l'appelle sur
; getFeet(), et depuis l'ancre tete il eclaterait a hauteur de visage.
;
; PAS D'OFFSET A CHOISIR : Gfx_PlayAtSeat connait l'ecart entre l'ancre d'une place
; et son sol ($GFX_SEAT_FLOOR_OFFSET_Y). Le chiffre reste donc dans Gfx.au3, avec les
; deux espaces de coordonnees de la classe, et pas recopie ici.
Func StudentAttackAnim_PlayFxOnSeat($iStudent, $sName, $iParam, $iColor)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    Gfx_PlayAtSeat($sName, Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$iStudent][$STUDENT_COL]), $iParam, $iColor)
EndFunc

; Un effet a DEUX points, de la tete du lanceur vers celle de James : l'eclair.
; Rien a attendre -- Fx_Lightning vit et meurt dans le pool, il ne transporte pas de
; charge utile comme un projectile.
Func StudentAttackAnim_PlayBeamAtTeacher($iStudent, $sName, $iColor)
    Local $iFromX = 0
    Local $iFromY = 0
    If Not Gfx_GetStudentAnchorPoint($iStudent, $iFromX, $iFromY) Then Return

    Local $iToX = 0
    Local $iToY = 0
    Gfx_GetTeacherAnchorPoint($iToX, $iToY)

    Gfx_PlayFromTo($sName, $iFromX, $iFromY, $iToX, $iToY, $iColor)
EndFunc

;--- Tremblement de tete ----------------------------------------------------

; Meme montage que le contour et le bond : horloge propre, pour que la tete continue
; de trembler pendant les pas suivants. $iCycles compte les ALLERS-RETOURS, un
; demi-cycle etant un des deux etats -- exactement la lecture des pulsations du glow.
Func StudentAttackAnim_BeginHeadShake($iStudent, $iDx, $iCycles, $iHalfMs)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iCycles < 1 Or $iHalfMs < 1 Then Return

    $g_iStudentAttackShakeStudent = Int($iStudent)
    $g_iStudentAttackShakeDx = Int($iDx)
    $g_iStudentAttackShakeHalfCycles = Int($iCycles) * 2
    $g_iStudentAttackShakeHalfMs = Int($iHalfMs)
    $g_fStudentAttackShakeMs = 0
    Student_SetHeadOffset($g_iStudentAttackShakeStudent, $g_iStudentAttackShakeDx, 0)
EndFunc

; La tete revient a sa place AVANT que le pilote ne lache l'eleve : dans l'autre
; ordre, elle resterait decalee d'un pixel pour le reste du cours.
Func StudentAttackAnim_ClearHeadShake()
    If $g_iStudentAttackShakeStudent >= 0 And $g_iStudentAttackShakeStudent < UBound($g_aStudents) Then
        Student_SetHeadOffset($g_iStudentAttackShakeStudent, 0, 0)
    EndIf
    $g_iStudentAttackShakeStudent = -1
    $g_iStudentAttackShakeDx = 0
    $g_iStudentAttackShakeHalfCycles = 0
    $g_iStudentAttackShakeHalfMs = 0
    $g_fStudentAttackShakeMs = 0
EndFunc

Func StudentAttackAnim_UpdateHeadShake($fDeltaMs)
    If $g_iStudentAttackShakeStudent < 0 Then Return
    $g_fStudentAttackShakeMs += $fDeltaMs

    If StudentAttackAnim_IsHeadShakeDone() Then
        StudentAttackAnim_ClearHeadShake()
        Return
    EndIf

    ; Demi-cycle pair = decale, impair = a sa place.
    Local $iState = Int($g_fStudentAttackShakeMs / $g_iStudentAttackShakeHalfMs)
    Local $iDx = (Mod($iState, 2) = 0) ? $g_iStudentAttackShakeDx : 0
    Student_SetHeadOffset($g_iStudentAttackShakeStudent, $iDx, 0)
EndFunc

Func StudentAttackAnim_IsHeadShakeDone()
    If $g_iStudentAttackShakeStudent < 0 Then Return True
    Return (Int($g_fStudentAttackShakeMs / $g_iStudentAttackShakeHalfMs) >= $g_iStudentAttackShakeHalfCycles)
EndFunc

;--- Teintes etalees sur les eleves touches ---------------------------------

; Teinte la tete de TOUS les eleves que l'attaque en cours touche, un par un,
; $iStaggerMs d'ecart. La file est celle de SequencedQueue.au3 : la regle du repo
; depuis #972 est qu'un effet multi-eleves passe par elle, jamais par une boucle qui
; sert toute la classe dans la meme frame.
;
; LES CIBLES SONT RESOLUES ICI, PUIS DE NOUVEAU AU PAS $SATK_RESOLVE. Les deux
; listes coincident pour la seule attaque concernee (« Odeur deplaisante », cible
; 'neighbours' : le voisinage est geometrique et ne bouge pas pendant la partition).
; Une cible tiree au hasard ('self/other') donnerait deux listes differentes -- la
; teinte irait a un eleve, l'etat a un autre. 'other' y echappe : sa victime est
; tiree a l'armement et transmise aux deux resolutions (#1049).
Func StudentAttackAnim_BeginTargetTints($iRgb, $iInMs, $iOutMs, $iStaggerMs)
    SeqQueue_Clear($g_aStudentAttackTintQueue, $g_fStudentAttackTintClockMs)
    $g_iStudentAttackTintTotalMs = 0
    If $g_iStudentAttackAnimIndex < 0 Or $g_iStudentAttackAnimIndex >= UBound($g_aStudentAttacks) Then Return

    Local $sTarget = String($g_aStudentAttacks[$g_iStudentAttackAnimIndex][$STUDENT_ATTACK_DEF_TARGET])
    Local $aTargets[0]
    Local $bTargetTeacher = False
    StudentAttacks_ResolveTargets($g_iStudentAttackAnimStudent, $sTarget, $aTargets, $bTargetTeacher, _
            $g_iStudentAttackAnimVictim)
    If UBound($aTargets) = 0 Then Return

    ; La couleur et les deux durees voyagent dans la charge utile : la file ne
    ; transporte qu'une valeur par entree, on y met la ligne entiere.
    ;
    ; La cadence est RELATIVE a l'entree precedente : le premier eleve part sans
    ; attendre (0), les suivants a $iStaggerMs les uns des autres. Meme lecture que
    ; Skills_GetSequencedBatchCadence, avec l'ecart de cette mise en scene et non
    ; les 250 ms des etats poses.
    For $i = 0 To UBound($aTargets) - 1
        SeqQueue_Enqueue($g_aStudentAttackTintQueue, 0, $aTargets[$i], _
                (($i = 0) ? 0 : $iStaggerMs), _
                $iRgb & "|" & $iInMs & "|" & $iOutMs)
    Next

    ; Ce que le pas synchrone attendra : le dernier eleve part apres (n-1) ecarts, et
    ; sa courbe dure encore montee + descente.
    $g_iStudentAttackTintTotalMs = ((UBound($aTargets) - 1) * $iStaggerMs) _
            + StateFx_TintDurationMs($iInMs, $iOutMs)
EndFunc

Func StudentAttackAnim_ClearTargetTints()
    SeqQueue_Clear($g_aStudentAttackTintQueue, $g_fStudentAttackTintClockMs)
    $g_iStudentAttackTintTotalMs = 0
EndFunc

Func StudentAttackAnim_UpdateTargetTints($fDeltaMs)
    If SeqQueue_Count($g_aStudentAttackTintQueue) = 0 Then Return
    SeqQueue_Update($g_aStudentAttackTintQueue, $g_fStudentAttackTintClockMs, $fDeltaMs, _
            "StudentAttackAnim_ResolveTargetTint")
EndFunc

; Resolution d'une entree de la file. La signature est celle qu'impose
; SeqQueue_Update : les huit colonnes, meme celles qu'on ne lit pas.
Func StudentAttackAnim_ResolveTargetTint($iKind, $vPayload, $iStudent, $iTwinoid = 0, $iDuration = -2, _
        $iSourceEtat = -1, $sStat = "", $sOperator = "")
    Local $aFields = StringSplit(String($vPayload), "|", $STR_NOCOUNT)
    If UBound($aFields) < 3 Then Return
    StateFx_BeginHeadTint($iStudent, Int($aFields[0]), Int($aFields[1]), Int($aFields[2]))
EndFunc

;--- Reaction de James ------------------------------------------------------

; Fait etinceler James en MINI-CINEMATIQUE. Deux steps, ceux du precedent de
; production (TeachAttackAnim.au3) : la premiere plage crepite un nombre fixe de
; fois, la seconde retombe une fois et fige.
;
; POURQUOI UNE CINEMATIQUE ET PAS Teacher_SetAnimation : Teacher_UpdateAnimationFrame
; fait defiler TOUTE l'animation en boucle, elle ne sait pas tenir une sous-plage.
; TeacherCutscene, lui, pilote le frame a la main (frozen) et c'est le seul du jeu
; a le faire.
;
; L'animation portee AVANT est retenue et rendue a la fin : sans ca James resterait
; sur la derniere frame de l'etincelle, que Teacher_UpdateAnimationFrame se mettrait
; alors a faire tourner en boucle pour le reste du cours.
Func StudentAttackAnim_BeginTeacherReact($iPreset)
    $g_iStudentAttackReactPrevAnim = -1
    If $iPreset < 0 Or $iPreset >= UBound($g_aStudentAttackReactPresets) Then Return

    Local $iAnim = Int($g_aStudentAttackReactPresets[$iPreset][$SATKRCT_ANIM])
    Local $bFlipX = ($g_tScene[$SCENE_PROF_FLIP_X] = True)

    Local $aSteps[3][$TCS_COLS] = [ _
            [$TCS_ANIM_LOOP, $iAnim, Int($g_aStudentAttackReactPresets[$iPreset][$SATKRCT_LOOP_FIRST]), _
                    Int($g_aStudentAttackReactPresets[$iPreset][$SATKRCT_LOOP_LAST]), $SATK_REACT_FRAME_MS, _
                    Int($g_aStudentAttackReactPresets[$iPreset][$SATKRCT_LOOPS]), "", ""], _
            [$TCS_ANIM_RANGE, $iAnim, Int($g_aStudentAttackReactPresets[$iPreset][$SATKRCT_END_FIRST]), _
                    Int($g_aStudentAttackReactPresets[$iPreset][$SATKRCT_END_LAST]), $SATK_REACT_FRAME_MS, _
                    $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]

    $g_iStudentAttackReactPrevAnim = Int($g_tScene[$SCENE_PROF_ANIM])
    TeacherCutscene_Start($aSteps)
EndFunc

; Rend a James l'animation qu'il portait. Appelee a la fin du pas synchrone ET par
; StudentAttackAnim_Stop : sur un chemin d'abandon la cinematique est coupee en
; pleine etincelle, et il faut le rhabiller la aussi.
Func StudentAttackAnim_EndTeacherReact()
    If $g_iStudentAttackReactPrevAnim < 0 Then Return
    Teacher_SetAnimation($g_iStudentAttackReactPrevAnim)
    $g_iStudentAttackReactPrevAnim = -1
EndFunc

;--- Contour clignotant -----------------------------------------------------

; Arme le contour. Le bitmap est cuit ICI, a l'armement : la convolution ne doit
; jamais tomber dans la boucle de rendu.
;
; LES COMPOSITES SONT RECUITS AVANT (issue #1029). Une pose ($SATK_POSE) posee dans
; le meme tick ne change les bras que PARESSEUSEMENT : Student_SetExpression note
; la surcharge, le composite haut n'est recuit qu'au rendu. Cuire le contour
; d'abord le faisait partir de la silhouette perimee, puis le rendu voyait le
; changement de bras, recuisait les trois glows standard et JETAIT ce contour
; (Student_RebuildGlowBitmaps) -- plus rien n'etait dessine, et rien ne le
; recuisait avant l'attaque suivante. Seuls les eleves deja bras croises par
; l'ennui gardaient leur contour, d'ou une impression de hasard.
; Le bas d'abord, comme partout (cf. Student_EnsureCompositeLower).
Func StudentAttackAnim_BeginGlow($iStudent, $iRgb, $iBlinks, $iBlinkMs)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iBlinks < 1 Or $iBlinkMs < 1 Then Return

    Student_EnsureCompositeLower($iStudent)
    Student_EnsureCompositeUpper($iStudent)
    Student_EnsureAttackGlowBitmap($iStudent, $iRgb)
    $g_iStudentAttackGlowStudent = Int($iStudent)
    $g_iStudentAttackGlowBlinks = Int($iBlinks)
    $g_iStudentAttackGlowBlinkMs = Int($iBlinkMs)
    $g_fStudentAttackGlowMs = 0
EndFunc

Func StudentAttackAnim_ClearGlow()
    $g_iStudentAttackGlowStudent = -1
    $g_iStudentAttackGlowBlinks = 0
    $g_iStudentAttackGlowBlinkMs = 0
    $g_fStudentAttackGlowMs = 0
EndFunc

Func StudentAttackAnim_UpdateGlow($fDeltaMs)
    If $g_iStudentAttackGlowStudent < 0 Then Return
    $g_fStudentAttackGlowMs += $fDeltaMs
    If StudentAttackAnim_IsGlowDone() Then StudentAttackAnim_ClearGlow()
EndFunc

Func StudentAttackAnim_IsGlowDone()
    If $g_iStudentAttackGlowStudent < 0 Then Return True
    Return (Int($g_fStudentAttackGlowMs / $g_iStudentAttackGlowBlinkMs) >= ($g_iStudentAttackGlowBlinks * 2))
EndFunc

; Vrai quand le contour doit etre dessine autour de cet eleve. Appelee par frame
; et par eleve (Render_GetStudentGlowKind) : le test de locuteur sort tout de
; suite hors mise en scene, et un seul eleve est concerne.
; Garde sans eleve du clignotement, pour le prefiltre par frame (issue #1033) :
; aucun lanceur designe, personne ne clignote. Elle couvre aussi le contour en
; fondu (#1049), resolu dans le meme bloc de Render_GetStudentGlowKind.
Func StudentAttackAnim_IsGlowSequenceActive()
    Return ($g_iStudentAttackGlowStudent >= 0 Or $g_iStudentAttackFadeGlowStudent >= 0)
EndFunc

Func StudentAttackAnim_IsStudentGlowing($iIndex)
    If $g_iStudentAttackGlowStudent < 0 Or $iIndex <> $g_iStudentAttackGlowStudent Then Return False

    Local $iState = Int($g_fStudentAttackGlowMs / $g_iStudentAttackGlowBlinkMs)
    If $iState >= ($g_iStudentAttackGlowBlinks * 2) Then Return False
    Return (Mod($iState, 2) = 0)
EndFunc

;--- Contour en fondu (#1049) -----------------------------------------------

; Meme cuisson que le contour clignotant (composites recuits AVANT, issue #1029) :
; la pose posee dans le meme tick -- les yeux endormis de « Punaises » -- doit etre
; deja dans la silhouette dont part le contour.
Func StudentAttackAnim_BeginFadeGlow($iStudent, $iRgb, $iDurationMs)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iDurationMs < 1 Then Return

    Student_EnsureCompositeLower($iStudent)
    Student_EnsureCompositeUpper($iStudent)
    Student_EnsureAttackGlowBitmap($iStudent, $iRgb)
    $g_iStudentAttackFadeGlowStudent = Int($iStudent)
    $g_iStudentAttackFadeGlowDurationMs = Int($iDurationMs)
    $g_fStudentAttackFadeGlowMs = 0
EndFunc

Func StudentAttackAnim_ClearFadeGlow()
    $g_iStudentAttackFadeGlowStudent = -1
    $g_iStudentAttackFadeGlowDurationMs = 0
    $g_fStudentAttackFadeGlowMs = 0
EndFunc

Func StudentAttackAnim_UpdateFadeGlow($fDeltaMs)
    If $g_iStudentAttackFadeGlowStudent < 0 Then Return
    $g_fStudentAttackFadeGlowMs += $fDeltaMs
    If StudentAttackAnim_IsFadeGlowDone() Then StudentAttackAnim_ClearFadeGlow()
EndFunc

Func StudentAttackAnim_IsFadeGlowDone()
    If $g_iStudentAttackFadeGlowStudent < 0 Then Return True
    Return ($g_fStudentAttackFadeGlowMs >= $g_iStudentAttackFadeGlowDurationMs)
EndFunc

; Palier du fondu pour cet eleve, 0 = rien a dessiner. Entier, et non opacite :
; il entre dans la cle du composite de table (Render_GetStudentGlowKind), qui doit
; etre exactement comparable.
Func StudentAttackAnim_GetFadeGlowStep($iIndex)
    If $g_iStudentAttackFadeGlowStudent < 0 Or $iIndex <> $g_iStudentAttackFadeGlowStudent Then Return 0
    Return StateFx_PulseStep($g_fStudentAttackFadeGlowMs, $g_iStudentAttackFadeGlowDurationMs)
EndFunc

;--- Bond de tete -----------------------------------------------------------

; Fait pomper la tete de l'eleve $iCycles fois, $iCycleMs par bond, sur la courbe
; du mort de rire (StateFx_LoopBobY). La main est PRISE sur le bond de cet eleve :
; sans ca, la passe des etats remettrait le bond a 0 des la frame suivante s'il ne
; porte pas « Mort de rire », et la mise en scene ne se verrait jamais.
Func StudentAttackAnim_LaughBob($iStudent, $iCycles, $iCycleMs = $STATE_FX_LAUGH_CYCLE_MS)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iCycles < 1 Or $iCycleMs < 1 Then Return

    StudentAttackAnim_ClearBob()
    $g_iStudentAttackBobStudent = Int($iStudent)
    $g_iStudentAttackBobCycles = Int($iCycles)
    $g_iStudentAttackBobCycleMs = Int($iCycleMs)
    $g_fStudentAttackBobMs = 0
    StateFx_SetBobOwnedByAnim($iStudent, True)
EndFunc

; Rend la tete a sa place PUIS la main a la passe des etats : dans l'autre ordre,
; le 0 serait pose alors que le rire peut deja reecrire le bond.
Func StudentAttackAnim_ClearBob()
    If $g_iStudentAttackBobStudent >= 0 Then
        Student_SetHeadBobY($g_iStudentAttackBobStudent, 0)
        StateFx_SetBobOwnedByAnim($g_iStudentAttackBobStudent, False)
    EndIf
    $g_iStudentAttackBobStudent = -1
    $g_iStudentAttackBobCycles = 0
    $g_iStudentAttackBobCycleMs = 0
    $g_fStudentAttackBobMs = 0
EndFunc

Func StudentAttackAnim_UpdateBob($fDeltaMs)
    If $g_iStudentAttackBobStudent < 0 Then Return

    $g_fStudentAttackBobMs += $fDeltaMs
    If StudentAttackAnim_IsBobDone() Then
        StudentAttackAnim_ClearBob()
        Return
    EndIf
    Student_SetHeadBobY($g_iStudentAttackBobStudent, _
            StateFx_LoopBobY($g_fStudentAttackBobMs, $g_iStudentAttackBobCycleMs, $STATE_FX_LAUGH_BOB_PX))
EndFunc

Func StudentAttackAnim_IsBobDone()
    If $g_iStudentAttackBobStudent < 0 Then Return True
    Return ($g_fStudentAttackBobMs >= StateFx_BobCyclesDurationMs($g_iStudentAttackBobCycles, $g_iStudentAttackBobCycleMs))
EndFunc

;--- Alternance de bouche ---------------------------------------------------

; Fait remuer la bouche de l'eleve entre deux dessins, $iSwapMs par dessin.
; L'alternance n'a PAS de fin propre : c'est la partition qui la borne, en la
; coupant par une pose qui nomme une bouche ou en s'arretant (Stop).
Func StudentAttackAnim_BeginMouthLoop($iStudent, $iMouthA, $iMouthB, $iSwapMs)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    ; Comme $SATK_GLOW et $SATK_HEAD_BOB : une cadence nulle n'est pas une
    ; alternance infiniment rapide, c'est une partition mal ecrite. On ne pose rien.
    If $iSwapMs < 1 Then Return

    $g_iStudentAttackMouthStudent = Int($iStudent)
    $g_iStudentAttackMouthA = Int($iMouthA)
    $g_iStudentAttackMouthB = Int($iMouthB)
    $g_iStudentAttackMouthSwapMs = Int($iSwapMs)
    $g_fStudentAttackMouthMs = 0
    ; Premier dessin pose TOUT DE SUITE : la mise a jour du pilote tourne AVANT la
    ; partition dans StudentAttackAnim_Update, son premier passage n'aurait donc
    ; lieu qu'a la frame suivante et l'eleve montrerait sa bouche d'ennui d'ici la.
    $g_iStudentAttackMouthShown = Int($iMouthA)
    Student_SetExpressionMouth($g_iStudentAttackMouthStudent, Int($iMouthA))
EndFunc

; Coupe l'alternance SANS toucher a la bouche : celui qui coupe sait ce qu'il veut
; mettre a la place -- une pose nommee pour $SATK_POSE, le visage d'origine pour
; StudentAttackAnim_Stop (Student_ClearExpression).
Func StudentAttackAnim_ClearMouthLoop()
    $g_iStudentAttackMouthStudent = -1
    $g_iStudentAttackMouthA = -1
    $g_iStudentAttackMouthB = -1
    $g_iStudentAttackMouthSwapMs = 0
    $g_fStudentAttackMouthMs = 0
    $g_iStudentAttackMouthShown = -1
EndFunc

; N'ecrit QUE la bouche, jamais Student_SetExpression : un changement de bras
; perime les contours de glow et declencherait trois convolutions a chaque
; bascule (cf. $bArmsChanged dans Student_EnsureCompositeUpper).
Func StudentAttackAnim_UpdateMouthLoop($fDeltaMs)
    If $g_iStudentAttackMouthStudent < 0 Then Return

    $g_fStudentAttackMouthMs += $fDeltaMs
    Local $iWanted = $g_iStudentAttackMouthA
    If Mod(Int($g_fStudentAttackMouthMs / $g_iStudentAttackMouthSwapMs), 2) = 1 Then
        $iWanted = $g_iStudentAttackMouthB
    EndIf
    If $iWanted = $g_iStudentAttackMouthShown Then Return

    $g_iStudentAttackMouthShown = $iWanted
    Student_SetExpressionMouth($g_iStudentAttackMouthStudent, $iWanted)
EndFunc

;--- Saut : sortie vers le rendu --------------------------------------------

; Prefiltre du dispatch de decalage de table (issue #1032) : la moitie du test
; ci-dessous qui ne depend pas de la table, evaluee une fois par frame.
Func StudentAttackAnim_IsTableMoveActive()
    Return SkillAnim_HopIsSlotHopping($SKILLHOP_SLOT_STUDENT_ATTACK)
EndFunc

Func StudentAttackAnim_IsHoppingTable($iTableIndex)
    Return SkillAnim_HopIsHoppingTable($SKILLHOP_SLOT_STUDENT_ATTACK, $iTableIndex)
EndFunc

Func StudentAttackAnim_GetTableHopOffsetY($iTableIndex)
    Return SkillAnim_HopGetTableOffsetY($SKILLHOP_SLOT_STUDENT_ATTACK, $iTableIndex)
EndFunc

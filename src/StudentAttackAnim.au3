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

; Cri d'attaque commun a toutes les attaques d'eleve.
Global Const $SATK_ATTACK_SFX = "assets/sounds/sfx/25__SFX_studentAttack.wav"

;--- Reglages des mises en scene de voix et de mimique (US #1008) ------------

; Cadence de l'alternance de bouche des attaques "parlees".
Global Const $SATK_MOUTH_SWAP_MS = 150

; Sons propres a quatre attaques ; les autres restent muettes ou gardent
; $SATK_ATTACK_SFX. Meme convention que $MOVE_TABLE_DRAG_SFX : une Global Const
; locale au module, portant le chemin littéral.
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

; Sons propres au « Pave de la Sorbonne » : le sifflement du lancer, puis la
; chute a l'impact.
Global Const $SATK_SFX_WIND = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SATK_SFX_FALL = "assets/sounds/sfx/59__SFX_fall01.wav"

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

; PREREGLAGES DE PROJECTILE. Un projectile demande sept valeurs (nature, couleur,
; largeur, hauteur, vitesse, courbure, nombre) et une ligne de partition n'offre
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
Global Enum $SATKPRJ_KIND = 0, $SATKPRJ_COLOR, $SATKPRJ_W, $SATKPRJ_H, _
        $SATKPRJ_SPEED, $SATKPRJ_CURVE, $SATKPRJ_COUNT, $SATKPRJ_COLS

Global Enum $SATK_PROJ_PLANE = 0, $SATK_PROJ_PELLET, $SATK_PROJ_RUBBER, _
        $SATK_PROJ_SLING, $SATK_PROJ_COBBLE, $SATK_PROJ_SPIT, $SATK_PROJ_PRESET_COUNT

Global $g_aStudentAttackProjPresets[$SATK_PROJ_PRESET_COUNT][$SATKPRJ_COLS] = [ _
        [$SATK_PROJ_KIND_SPRITE, $PAL_SOURCE, 0, 0, 0, 0, 1], _
        [$SATK_PROJ_KIND_OBJECT, $PAL_WHITE, 3, 3, $SATK_PROJ_SPEED_THROWN, $SATK_PROJ_CURVE_LOB, 1], _
        [$SATK_PROJ_KIND_OBJECT, $FX_COL_RAINDOTS, 2, 6, $SATK_PROJ_SPEED_SHOT, $SATK_PROJ_CURVE_FLAT, $SATK_PROJ_RUBBER_COUNT], _
        [$SATK_PROJ_KIND_OBJECT, $PAL_SOURCE, 4, 4, $SATK_PROJ_SPEED_SHOT, $SATK_PROJ_CURVE_FLAT, 1], _
        [$SATK_PROJ_KIND_OBJECT, $PAL_SOURCE, 4, 8, $SATK_PROJ_SPEED_HEAVY, $SATK_PROJ_CURVE_HEAVY, 1], _
        [$SATK_PROJ_KIND_DOTS, $PAL_WHITE, 0, 0, 0, 0, $SATK_PROJ_SPIT_COUNT] _
        ]

; Le jaune d'« Insulte ». La couleur d'un effet est un INDEX de palette, pas un
; ARGB : 0xFFFF00 est deja dans $g_aPaletteBase, on le nomme ici plutot que d'en
; ajouter une 66e entree. Meme geste que $TRICK_QUESTION_DOTS_COLOR,
; $SPRING_CLEANING_RAIN_COLOR et $ELBOW_NUDGE_FX_COLOR.
Global Const $SATK_YELL_FX_COLOR = $FX_COL_RAINDOTS

; Phase du slot de saut mutualise. Le slot n'en a besoin que d'une : la partition
; porte l'enchainement, pas la machine a phases.
Global Const $SATK_HOP_PHASE = 1

; Cible par defaut d'un verbe qui sait viser : le lanceur de l'attaque. Les
; partitions d'aujourd'hui ne mettent en scene que lui ; les suivantes pourront
; teinter la tete d'un voisin sans nouveau verbe (US #1007).
Global Const $SATK_TARGET_SELF = -1

; Styles de replique du verbe $SATK_SAY.
;   BUBBLE : bulle de dialogue ancree sur l'eleve (StudentSay.au3)
;   TAP    : onomatopee flottante qui monte et s'efface (Teacher_SpawnTapText)
Global Enum $SATK_SAY_BUBBLE = 0, $SATK_SAY_TAP

; Verbes d'une partition. Leur sens est ici, la timeline ne les interprete pas.
;   $SATK_END      arrete la partition -- les lignes suivantes sont ignorees.
;                  Sert de terminateur aux partitions construites dans un tableau
;                  de taille fixe et rempli partiellement.
;   $SATK_WAIT     A1 = ms a attendre
;   $SATK_POSE     A1 = bouche, A2 = yeux, A3 = bras (-1 = ne rien forcer ;
;                  $STUDENT_MOUTH_HIDE en A1 = pas de bouche du tout)
;   $SATK_SFX      A1 = chemin du wav
;   $SATK_GLOW     A1 = couleur RGB, A2 = pulsations, A3 = ms par demi-pulsation
;   $SATK_FX       A1 = nom d'effet $TCS_GFX_*, A2/A3 = decalage, A4 = param,
;                  A5 = couleur (index de palette, -1 = couleur source de l'effet).
;                  ATTENTION : 0 en A5 vaut $PAL_WHITE, PAS « couleur source ».
;                  Les partitions passent donc $PAL_SOURCE explicitement.
;   $SATK_SAY      A1 = cle i18n, A2 = style, A3 = repetitions (style TAP)
;   $SATK_HOP      A1 = hauteur en pixels MONDE, A2 = duree en ms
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
;   $SATK_SFX_STOP   A1 = chemin du wav a couper. Pour le seul son du jeu plus
;                    long que sa mise en scene (la sonnerie de « Sonnerie de la
;                    mort », 10,1 s).
;
; Projectiles (US #1009). Les trois verbes ci-dessous ne visent plus l'eleve mais
; JAMES : ce sont les seuls a sortir de la table de l'eleve.
;   $SATK_PROJ        A1 = prereglage ($SATK_PROJ_*, cf. la table plus haut). Lance
;                     le projectile de la tete du lanceur vers celle de James et
;                     lui cable ses debris d'impact. Synchrone = ATTENDRE L'IMPACT,
;                     et c'est tout l'objet de l'US : $SATK_RESOLVE derriere un
;                     $SATK_PROJ synchrone fait perdre sa vie au prof quand le
;                     projectile le touche, pas quand l'eleve le lance.
;   $SATK_FX_SCREEN   A1 = nom d'effet, A2 = couleur, A3 = opacite, A4 = duree ms.
;                     Les effets ancres sur l'ECRAN (Gfx_PlayScreen) : le flash
;                     d'impact de l'elastique et du pave. A3/A4 a 0 = les defauts
;                     de l'emetteur, ce que veulent les deux partitions.
;   $SATK_FX_TEACHER  Memes arguments que $SATK_FX, mais pose sur la tete de JAMES
;                     (la fumee du pave). A5 suit la meme regle piegeuse : 0 vaut
;                     $PAL_WHITE, il faut $PAL_SOURCE explicitement.
Global Enum $SATK_END = 0, $SATK_WAIT, $SATK_POSE, $SATK_SFX, $SATK_GLOW, _
        $SATK_FX, $SATK_SAY, $SATK_HOP, $SATK_SHAKE, $SATK_RESOLVE, _
        $SATK_HEAD_OFFSET, $SATK_HEAD_BOB, $SATK_HEAD_TINT, _
        $SATK_MOUTH_LOOP, $SATK_SFX_STOP, _
        $SATK_PROJ, $SATK_FX_SCREEN, $SATK_FX_TEACHER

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

; Contour clignotant en cours. Son horloge est independante de celle de la
; partition : le glow demarre sur un pas instantane puis continue de clignoter
; pendant que les pas suivants se jouent.
Global $g_iStudentAttackGlowStudent = -1
Global $g_iStudentAttackGlowBlinks = 0
Global $g_iStudentAttackGlowBlinkMs = 0
Global $g_fStudentAttackGlowMs = 0

; Bond de tete en cours (US #1007), meme montage que le contour ci-dessus :
; horloge independante de la partition, pour que la tete continue de pomper
; pendant les pas suivants.
Global $g_iStudentAttackBobStudent = -1
Global $g_iStudentAttackBobCycles = 0
Global $g_iStudentAttackBobCycleMs = 0
Global $g_fStudentAttackBobMs = 0

; Alternance de bouche en cours (US #1008), meme montage encore : horloge propre,
; pour que la bouche remue PENDANT les pas suivants. C'est la raison d'etre du
; verbe -- « Insulte » attend 1000 ms puis fait pomper la tete tandis que la
; bouche continue, ce qu'une echelle de $SATK_POSE / $SATK_WAIT ne sait pas faire :
; elle EST la partition, rien ne se joue a cote d'elle.
Global $g_iStudentAttackMouthStudent = -1
Global $g_iStudentAttackMouthA = -1
Global $g_iStudentAttackMouthB = -1
Global $g_iStudentAttackMouthSwapMs = 0
Global $g_fStudentAttackMouthMs = 0
Global $g_iStudentAttackMouthShown = -1

; Temps de vol du projectile en cours (US #1009), pose a l'emission et attendu par
; le pas $SATK_PROJ synchrone. Le moteur ne notifie pas l'arrivee d'un projectile :
; c'est une ESTIMATION, exacte parce que la trajectoire est lineaire et a vitesse
; constante (cf. Projectile_EstimateFlightMs). 0 = rien n'est parti, le pas se
; termine tout de suite plutot que de bloquer la partition.
Global $g_iStudentAttackProjFlightMs = 0

; Registre : id d'attaque -> nom de la fonction qui construit sa partition.
Global Enum $SATKREG_ID = 0, $SATKREG_BUILDER, $SATKREG_COLS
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

Func StudentAttackAnim_Register($iAttackId, $sBuilder)
    Local $iRow = UBound($g_aStudentAttackAnimRegistry)
    ReDim $g_aStudentAttackAnimRegistry[$iRow + 1][$SATKREG_COLS]
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_ID] = Int($iAttackId)
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_BUILDER] = $sBuilder
EndFunc

; LES MISES EN SCENE DEDIEES SE DECLARENT ICI, une ligne chacune. Les ids sont
; ceux de la table `student_attacks` (cf. Save_EnsureStudentAttacks).
;
; L'US #1006 n'a pose que le socle et la partition generique ; les mises en scene
; de voix et de mimique sont arrivees avec l'US #1008, celles a projectile avec
; l'US #1009. Les grosses (#1010) suivront.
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
    StudentAttackAnim_Register(71, "StudentAttackAnim_BuildSnigger")        ; Rire sardonique
    StudentAttackAnim_Register(75, "StudentAttackAnim_BuildPhoneRing")      ; Sonnerie de la mort

    ; --- Projectiles (US #1009) --------------------------------------------
    StudentAttackAnim_Register(3, "StudentAttackAnim_BuildPaperPlane")      ; Avion en papier
    StudentAttackAnim_Register(10, "StudentAttackAnim_BuildPaperPellet")    ; Boulette en papier
    StudentAttackAnim_Register(30, "StudentAttackAnim_BuildRubberBand")     ; Elastique meurtrier
    StudentAttackAnim_Register(43, "StudentAttackAnim_BuildSlingshot")      ; Lance-pierre
    StudentAttackAnim_Register(57, "StudentAttackAnim_BuildCobblestone")    ; Pave de la Sorbonne
    StudentAttackAnim_Register(62, "StudentAttackAnim_BuildSpit")           ; Postillons
    StudentAttackAnim_Register(65, "StudentAttackAnim_BuildThumbtacks")     ; Punaises
EndFunc

; Nom de la fonction qui construit la partition de cette attaque, "" si aucune.
Func StudentAttackAnim_FindBuilder($iAttackId)
    StudentAttackAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aStudentAttackAnimRegistry) - 1
        If Int($g_aStudentAttackAnimRegistry[$i][$SATKREG_ID]) = Int($iAttackId) Then
            Return $g_aStudentAttackAnimRegistry[$i][$SATKREG_BUILDER]
        EndIf
    Next
    Return ""
EndFunc

;--- Partition generique ----------------------------------------------------

; Le lanceur se raidit, crie, et son contour pulse trois fois. Les degats
; tombent au bout de $SATK_GENERIC_HOLD_MS, bien au-dela du delai minimal entre
; un effet et la perte qu'il annonce ($ATTACK_FX_TO_LOSS_MS).
;
; Le glow et le cri sont ASYNCHRONES : ils partent et la partition enchaine, si
; bien que les trois pulsations se jouent pendant l'attente. Seule celle-ci est
; synchrone.
Func StudentAttackAnim_BuildGeneric($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_ATTACK_SFX, 0, 0, 0, 0, 0], _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_RED_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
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
; + 1250 ms ; $SATK_HEAD_BOB synchrone tient cycles * 200 ms ; un contour de trois
; pulsations dure 600 ms EN PARALLELE des pas suivants.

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
; La volee de six taps reste ASYNCHRONE, c'est l'attente qui porte la duree --
; sinon un reglage de $TCS_TAP_TEXT_STAGGER_MS changerait la duree de l'attaque.
Func StudentAttackAnim_BuildWhisper($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_NONE, $STUDENT_EYES_NEUTRE, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_MOUTH_LOOP, $STUDENT_MOUTH_OOH, $STUDENT_MOUTH_SOURIRE, $SATK_MOUTH_SWAP_MS, 0, 0, 0], _
            [$SATK_SAY, "S_Whisper", $SATK_SAY_TAP, 6, 0, 0, 0], _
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
            [$SATK_FX, $TCS_GFX_NOTES, 0, 0, 0, $PAL_SOURCE, 0], _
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

; Insulte (40). Surprise JAUNE, sursaut sur place, puis la bouche remue PENDANT
; l'attente d'une seconde -- c'est cette partition qui justifie le verbe
; d'alternance. La bouche grande ouverte a 1220 ms coupe l'alternance (une pose
; qui nomme une bouche reprend la main), et la tete pompe cinq fois par-dessus.
Func StudentAttackAnim_BuildInsult($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[8][$SAT_COLS] = [ _
            [$SATK_FX, $TCS_GFX_SURPRISE, 0, 0, 0, $SATK_YELL_FX_COLOR, 0], _
            [$SATK_HOP, $SATK_HOP_PX, $SATK_HOP_MS, 0, 0, 0, 1], _
            [$SATK_POSE, $STUDENT_MOUTH_NONE, $STUDENT_EYES_NEUTRE, -1, 0, 0, 0], _
            [$SATK_MOUTH_LOOP, $STUDENT_MOUTH_OOH, $STUDENT_MOUTH_SOURIRE, $SATK_MOUTH_SWAP_MS, 0, 0, 0], _
            [$SATK_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SATK_POSE, $STUDENT_MOUTH_OUVERTE, -1, -1, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_LONG, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Rire sardonique (71). Le seul son est le rire, AU LIEU du cri d'attaque.
; Trois bonds puis six "Hin", tous deux synchrones : la partition tient 3100 ms.
Func StudentAttackAnim_BuildSnigger($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_SFX_LAUGH, 0, 0, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_SAY, "S_Snigger", $SATK_SAY_TAP, 6, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Sonnerie de la mort (75). La plus longue du lot, et la seule a couper son propre
; son : dix "Bip !" (3500 ms), la tete se penche sur le telephone, un temps, le
; "..." du silence, la sonnerie s'arrete, le bip du mode silencieux, un temps, et
; la tete se redresse.
;
; Le $SATK_HEAD_OFFSET(0, 0) final N'EST PAS un doublon du rangement de
; StudentAttackAnim_Stop : c'est un temps de la mise en scene, il doit se voir
; AVANT les degats, la ou Stop tombe apres $SATK_RESOLVE. Le rangement de Stop
; reste le filet des chemins d'abandon (SkipToEnd, sortie de classe, fermeture).
Func StudentAttackAnim_BuildPhoneRing($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[12][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_SFX_RINGTONE, 0, 0, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_SAY, "S_PhoneRing", $SATK_SAY_TAP, 10, 0, 0, 1], _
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
            [$SATK_FX, $TCS_GFX_SMOKE, 0, 0, 0, $PAL_SOURCE, 0], _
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
Func StudentAttackAnim_BuildStare($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_BLUE_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_HIDE, $STUDENT_EYES_REGARD_OBSEDENT, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_FX, $TCS_GFX_PSY_ATTACK, 0, 0, 0, $PAL_SOURCE, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Largue (44). Le cri seul : ni pose, ni contour. L'attaque se retourne contre
; l'eleve (etat 18) et sa specification la veut nue.
;
; L'ATTENTE EST OBLIGATOIRE. Sans elle le cri et $SATK_RESOLVE tombent dans la
; MEME frame -- la timeline enchaine tous les pas instantanes d'un bloc -- et
; l'etat retombe a l'instant du declenchement.
Func StudentAttackAnim_BuildLost($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[3][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_ATTACK_SFX, 0, 0, 0, 0, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Raclement de chaise (67). Le gabarit generique PLUS le raclement : les deux sons
; partent dans la meme frame. Si le melange s'avere brouillon en jeu, la correction
; tient en une ligne -- retirer le pas $SATK_ATTACK_SFX et passer le tableau a [5].
Func StudentAttackAnim_BuildChairScrape($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_ATTACK_SFX, 0, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_CHAIR_DRAG, 0, 0, 0, 0, 0], _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_RED_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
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
; James (target 'other') et tombent sur place (Fx_ItemRain).

; Avion en papier (3). La plus nue des sept : l'avion EST la mise en scene. Son
; vol est long (vitesse de marche, cf. StudentPaperPlane.au3) et c'est lui, et non
; une attente, qui donne son rythme a l'attaque.
Func StudentAttackAnim_BuildPaperPlane($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[4][$SAT_COLS] = [ _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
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

; Elastique meurtrier (30). Cinq bonds -- l'elastique se tend plus longtemps qu'une
; boulette ne s'arme --, trois tirs jaunes en trajectoire TENDUE, et le flash de
; l'impact. Le flash est ASYNCHRONE : il couvre la perte de vie qui le suit.
Func StudentAttackAnim_BuildRubberBand($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SATK_HEAD_BOB, $SATK_BOB_LONG, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_RUBBER, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_FX_SCREEN, $TCS_GFX_FLASH_BANG, $PAL_SOURCE, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Lance-pierre (43). Les dents serrees de la visee, trois bonds, un caillou gris.
; Le -1 en colonne des bras est sur : la pose est unique.
Func StudentAttackAnim_BuildSlingshot($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, -1, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_SLING, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Pave de la Sorbonne (57). La plus fournie des sept, et la seule a sonner deux
; fois : le sifflement du lancer, puis la chute a l'arrivee. Le pave est lourd
; ($SATK_PROJ_SPEED_HEAVY, forte cloche), et son impact fait un flash ET de la
; fumee sur James.
Func StudentAttackAnim_BuildCobblestone($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[10][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_SFX, $SATK_SFX_WIND, 0, 0, 0, 0, 0], _
            [$SATK_HEAD_OFFSET, $SATK_HEAD_LEAN_DX, $SATK_HEAD_LEAN_DY, 0, 0, 0, 0], _
            [$SATK_PROJ, $SATK_PROJ_COBBLE, 0, 0, 0, 0, 1], _
            [$SATK_HEAD_OFFSET, 0, 0, 0, 0, 0, 0], _
            [$SATK_SFX, $SATK_SFX_FALL, 0, 0, 0, 0, 0], _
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

; Punaises (65). LA SEULE DES SEPT QUI NE LANCE RIEN : ses punaises visent une
; chaise, pas James (target 'other', etat 3), et tombent sur place. Elle n'a donc
; ni $SATK_PROJ ni penche de tete -- l'averse remplace le vol, et l'attente qui la
; suit est ce qui separe l'effet vu de l'etat pose ($ATTACK_FX_TO_LOSS_MS).
Func StudentAttackAnim_BuildThumbtacks($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_HEAD_BOB, $SATK_BOB_SHORT, $STATE_FX_LAUGH_CYCLE_MS, 0, 0, 0, 1], _
            [$SATK_FX, $TCS_GFX_ITEM_RAIN, 0, 0, 0, $PAL_WHITE, 0], _
            [$SATK_WAIT, $SATK_BEAT_MS, 0, 0, 0, 0, 1], _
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
    If $iAttackIndex >= 0 And $iAttackIndex < UBound($g_aStudentAttacks) Then
        $iAttackId = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ID])
    EndIf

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
    StudentAttackAnim_ClearGlow()
    StudentAttackAnim_ClearBob()
    ; L'alternance de bouche a son horloge propre : sans ce rangement elle
    ; reecrirait la bouche de l'eleve pour tout le reste du cours.
    StudentAttackAnim_ClearMouthLoop()
    ; Avion en papier en vol (US #1009) : il a son horloge propre lui aussi. Sur un
    ; chemin d'abandon (SkipToEnd, sortie de classe, fermeture) il resterait fige
    ; en plein vol au-dessus de la classe. Les projectiles du moteur, eux, n'ont
    ; rien a ranger : ils vivent dans le pool et meurent a l'arrivee.
    StudentPaperPlane_Reset()
    $g_iStudentAttackProjFlightMs = 0

    $g_iStudentAttackAnimStudent = -1
    $g_iStudentAttackAnimIndex = -1
    $g_sStudentAttackAnimLogicKey = ""
    $g_bStudentAttackAnimResolved = False
    ReDim $g_aStudentAttackAnimSteps[0][$SAT_COLS]
EndFunc

; Fermeture du jeu et changement de scene : la partition n'a plus de spectateur,
; ses effets sont appliques sur-le-champ. Meme role que TeacherCutscene_SkipToEnd
; pour les cinematiques de James.
Func StudentAttackAnim_SkipToEnd()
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
    StudentAttackAnim_UpdateBob($fDeltaMs)
    StudentAttackAnim_UpdateMouthLoop($fDeltaMs)

    If Not SatTimeline_IsActive($g_aStudentAttackAnimTimeline) Then Return

    ; Une seule fois par frame, avant la partition : le decalage vertical lu par
    ; le rendu doit valoir la meme chose du debut a la fin de la frame.
    SkillAnim_HopAdvance($SKILLHOP_SLOT_STUDENT_ATTACK, $fDeltaMs)

    SatTimeline_Update($g_aStudentAttackAnimTimeline, $g_aStudentAttackAnimSteps, $fDeltaMs, _
            "StudentAttackAnim_EnterStep", "StudentAttackAnim_TickStep")

    ; La partition s'est deroulee jusqu'au bout pendant l'appel ci-dessus : on
    ; range dans la foulee, sans laisser une frame de plus a l'eleve fige dans
    ; sa derniere pose.
    If Not SatTimeline_IsActive($g_aStudentAttackAnimTimeline) Then StudentAttackAnim_Stop()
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
            Sound_PlaySfx(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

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

        Case $SATK_SAY
            StudentAttackAnim_Say($iStudent, String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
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
    EndSwitch
EndFunc

; Eleve vise par un pas : celui que la partition nomme, ou le lanceur.
Func StudentAttackAnim_ResolveTarget($iTarget)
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

    If Not $bSync Then Return True

    Switch $iKind
        Case $SATK_GLOW
            Return StudentAttackAnim_IsGlowDone()

        Case $SATK_SAY
            ; Bulle : on attend qu'elle se soit effacee. Tap : la volee dure le
            ; temps de son etalement, plus la vie du dernier exemplaire.
            If Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]) = $SATK_SAY_TAP Then
                Local $iRepeat = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3])
                If $iRepeat < 1 Then $iRepeat = 1
                Return ($fStepMs >= (($iRepeat - 1) * $TCS_TAP_TEXT_STAGGER_MS) + $STUDENT_TAP_TEXT_LIFE_MS)
            EndIf
            Return StudentSay_IsDone()

        Case $SATK_HOP
            Local $iHopMs = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2])
            If $fStepMs < $iHopMs Then Return False
            ; Fin du saut : l'eleve retrouve son pixel de depart et sa table
            ; repasse par le cache de composite. On repasse en phase IDLE plutot
            ; que d'appeler SkillAnim_HopClear, qui effacerait au passage la pose
            ; posee par la partition.
            SkillAnim_HopSetPhase($SKILLHOP_SLOT_STUDENT_ATTACK, $SKILLHOP_PHASE_IDLE)
            Return True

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
    EndSwitch

    Return True
EndFunc

; Application des degats, de l'ennui et des etats. Idempotente : le drapeau
; empeche un second passage si une partition posait deux fois le verbe.
Func StudentAttackAnim_Resolve()
    If $g_bStudentAttackAnimResolved Then Return
    $g_bStudentAttackAnimResolved = True
    StudentAttacks_ResolveEffects($g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex, _
            $g_sStudentAttackAnimLogicKey)
EndFunc

;--- Repliques --------------------------------------------------------------

Func StudentAttackAnim_Say($iStudent, $sKey, $iStyle, $iRepeat)
    Local $sText = L10n_Get($sKey)
    If $sText = "" Then Return

    If $iStyle <> $SATK_SAY_TAP Then
        StudentSay_Show($iStudent, $sText)
        Return
    EndIf

    If $iRepeat < 1 Then $iRepeat = 1
    For $i = 0 To $iRepeat - 1
        Teacher_SpawnStudentTapText($iStudent, $sText, $STATE_APPLY_TAP_RGB, _
                $i * ($TCS_TAP_TEXT_STAGGER_MS / 1000))
    Next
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

    Local $fSpeed = Number($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_SPEED])
    Local $fCurve = Number($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_CURVE])
    Local $iBoxW = Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_W])
    Local $iBoxH = Int($g_aStudentAttackProjPresets[$iPreset][$SATKPRJ_H])

    ; Les exemplaires d'un meme tir partent ENSEMBLE, du meme point vers le meme
    ; point : ils touchent donc ensemble, et une seule estimation vaut pour tous.
    ; Seul leur tournoiement, tire au hasard par l'emetteur, les distingue.
    For $i = 1 To $iCount
        Local $iProj = Gfx_PlayFromTo($TCS_GFX_PROJ_OBJECT, $iFromX, $iFromY, $iToX, $iToY, _
                $iColor, $fSpeed, $fCurve, $iBoxW, $iBoxH)
        ; Debris a l'arrivee : le seul effet que le moteur sait poser tout seul sur
        ; la mort d'un projectile (meme cablage que la craie du rappel a l'ordre).
        If $iProj >= 0 Then Projectile_SetEnd($iProj, $PRJ_END_PROJHIT)
    Next

    $g_iStudentAttackProjFlightMs = Projectile_EstimateFlightMs($iFromX, $iFromY, $iToX, $iToY, $fSpeed)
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

;--- Contour clignotant -----------------------------------------------------

; Arme le contour. Le bitmap est cuit ICI, a l'armement : la convolution ne doit
; jamais tomber dans la boucle de rendu.
Func StudentAttackAnim_BeginGlow($iStudent, $iRgb, $iBlinks, $iBlinkMs)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iBlinks < 1 Or $iBlinkMs < 1 Then Return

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
Func StudentAttackAnim_IsStudentGlowing($iIndex)
    If $g_iStudentAttackGlowStudent < 0 Or $iIndex <> $g_iStudentAttackGlowStudent Then Return False

    Local $iState = Int($g_fStudentAttackGlowMs / $g_iStudentAttackGlowBlinkMs)
    If $iState >= ($g_iStudentAttackGlowBlinks * 2) Then Return False
    Return (Mod($iState, 2) = 0)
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

Func StudentAttackAnim_IsHoppingTable($iTableIndex)
    Return SkillAnim_HopIsHoppingTable($SKILLHOP_SLOT_STUDENT_ATTACK, $iTableIndex)
EndFunc

Func StudentAttackAnim_GetTableHopOffsetY($iTableIndex)
    Return SkillAnim_HopGetTableOffsetY($SKILLHOP_SLOT_STUDENT_ATTACK, $iTableIndex)
EndFunc

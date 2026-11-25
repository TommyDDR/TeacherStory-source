#include-once

; Partitions de skill de James, fideles a l'original (issues #1133, #1134).
;
; POURQUOI : dans l'original (docs/client/src/Manager.hx, doTeacherAction), chaque
; action est une courte partition (cm.create) : pose, effet, son, attente, petit
; decalage du prof (t.pull), saut de l'eleve (s.jump), flash (fx.flashBang),
; tremblement (shake). Chez nous chaque skill avait sa machine a etats, et les
; gestes fins s'y perdaient. Ce module joue ces partitions telles quelles, sur le
; moteur des attaques d'eleves (StudentAnimTimeline.au3, $SAT_*). Les partitions
; elles-memes vivent dans SkillScoreBook.au3.
;
; LA CINEMATIQUE DE JAMES garde ses deplacements (SkillScore_BuildCutscene) :
; approche (repere ACT_SPOT, pied de la colonne visee ou allee de l'eleve, cf.
; $SKS_APPROACH_*), $TCS_CALL SkillScore_Start, un creneau de deplacement pour un
; $SKS_GOTO de la partition, $TCS_WAIT_CALL SkillScore_IsDone, puis la fin commune
; de l'original (l. 7564 : pose de repos, 300 ms, James se redresse en 300 ms
; pendant qu'il retourne au tableau).
;
; AJOUTER UNE PARTITION : une fonction SkillScore_BuildXxx($iSkillId, $iTarget)
; qui rend un tableau [n][$SAT_COLS] de pas $SKS_*, et une ligne
; SkillAnim_RegisterScore dans SkillAnim_RegisterAll. Ecrire la partition au plus
; pres du cm.create d'origine : memes pas, memes durees, memes couleurs, memes sons.
; L'ORIGINAL PRIME sur les conventions du jeu (regle des 250 ms entre eleves,
; $ATTACK_FX_TO_LOSS_MS...) : elles ne s'appliquent pas ici. Seul un bug avere de
; l'original (un son appele sans .play(), un libelle de clip absent) est corrige.
;
; Traduction de la notation de l'original :
;   x;                 un pas (asynchrone : SYNC a 0)
;   x > N  /  N;       x puis $SKS_WAIT N
;   N >> x             $SKS_AFTER N puis x : x part N ms plus tard, sans retenir
;   for(s in affected) $SKS_EACH : la meme sous-partition pour chaque eleve touche
;   for(s in students) $SKS_EACH, portee $SKS_EACH_CLASS : toute la classe
;   t.setAnim(TA_*)    $SKS_POSE $SKS_TA_* (table des poses ci-dessous)
;   t.setDir(d)        $SKS_FACE d
;   s.setAnim(SA_*)    $SKS_SPOSE $SKS_SA_* ; s.updatePose() / s.setAnim() :
;                      $SKS_SPOSE_CLEAR
;   start / else       les pas places APRES $SKS_RESOLVE sont la branche « else »
;                      de l'original, jouee une fois le skill applique.
;
; COUPURE DES ANIMATIONS (touche A, AnimToggle.au3) : le module est enregistre
; dans SkillAnimKit avec ses hooks d'occupation et de mise a jour, il est donc
; avance en accelere comme les autres. Toutes ses horloges suivent le delta de
; frame ; effets, sons, bulles et tremblements sont coupes pendant l'avance.

;--- Table des poses du prof ------------------------------------------------
;
; TeacherAnim de l'original (iso/Teacher.hx, updateMC) -> clip de la feuille
; regeneree depuis le .fla (#1141). La pose est NOMMEE, pas le clip : comme dans
; l'original, le clip suit la vue courante -- DOS pour les directions 0 et 3, FACE
; pour 1 et 2 -- et un t.setDir() sans t.setAnim() la reprend dans la nouvelle
; vue. Une pose absente d'une vue (le gotoAndStop de l'original echoue alors en
; silence) laisse James dans sa pose de repos de cette vue.
;
;   TA_Point        finger      dos
;   TA_PointCool    fingerCool  dos / face
;   TA_Palm         handBlock   dos
;   TA_DoublePalm   shoot       dos
;   TA_Explain      talk        dos
;   TA_Charge       charge      dos
;   TA_ChargeFloat  charge2     dos
;   TA_ChargeStand  hit         dos
;   TA_Listen       wait        face
;   TA_Good         good        face
;   TA_Wait         croise      dos / face
;   TA_Pocket       colis       face
;   TA_Gun          fusil       dos
;   TA_WriteBoard   scribe      dos / face
;   TA_Hit          poc         face
;   TA_WTF          goutte      dos
;   TA_Slap         claque      dos / face (l'original demande « baffe », absent
;                               du .fla : bug corrige)
;   TA_Shock        spark       face (l'eclair d'un eleve, issue #1136)
;   Les poses des scenes hors skills (issue #1138) :
;   TA_Phone        tel         face (appel d'un assistant)
;   TA_PhoneOff     tel2        face
;   TA_Twinoid      twinoide    face
;   TA_DrinkHeal1   heal1       face (boissons)
;   TA_DrinkHeal2   heal2       face
;   TA_DrinkHeal3   heal3       face
;   TA_Crazy        furax       face (crise de nerfs)
;   TA_CrazyPose    bad         face
;   TA_PickUp       ramasse     face (pyjama)
;   TA_Bed          bed         face (mise au lit)
;   La machine a cafe de la salle des profs (issue #1177) :
;   TA_Coffee1      boit        dos
;   TA_Coffee2      cafe        face
;   TA_Throw        lance       face
;   Le reveil de l'arret maladie (issue #1354) :
;   TA_SuperWakeUp  superPij    face (James arrache son pyjama, joue une fois)
;   setAnim()       $SKS_POSE_STAND : stand de la vue courante
Global Enum $SKS_TA_POINT = 0, $SKS_TA_POINT_COOL, $SKS_TA_PALM, $SKS_TA_DOUBLE_PALM, _
        $SKS_TA_EXPLAIN, $SKS_TA_CHARGE, $SKS_TA_CHARGE_FLOAT, $SKS_TA_CHARGE_STAND, _
        $SKS_TA_LISTEN, $SKS_TA_GOOD, $SKS_TA_WAIT, $SKS_TA_POCKET, $SKS_TA_GUN, _
        $SKS_TA_WRITE_BOARD, $SKS_TA_HIT, $SKS_TA_WTF, $SKS_TA_SLAP, $SKS_TA_SHOCK, _
        $SKS_TA_PHONE, $SKS_TA_PHONE_OFF, $SKS_TA_TWINOID, $SKS_TA_DRINK_HEAL1, $SKS_TA_DRINK_HEAL2, _
        $SKS_TA_DRINK_HEAL3, $SKS_TA_CRAZY, $SKS_TA_CRAZY_POSE, $SKS_TA_PICK_UP, $SKS_TA_BED, _
        $SKS_TA_COFFEE1, $SKS_TA_COFFEE2, $SKS_TA_THROW, $SKS_TA_SUPER_WAKE_UP, $SKS_TA_COUNT

Global Const $SKS_POSE_STAND = -1
Global Const $SKS_NO_CLIP = -1

; [pose][0] = clip de DOS, [pose][1] = clip de FACE ($SKS_NO_CLIP = absent).
Global Const $SKS_TA_CLIPS[$SKS_TA_COUNT][2] = [ _
        [$JAMES_ANIM_BACK_FINGER, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_FINGER_COOL, $JAMES_ANIM_FRONT_FINGER_COOL], _
        [$JAMES_ANIM_BACK_HAND_BLOCK, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_SHOOT, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_TALK, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_CHARGE, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_CHARGE2, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_HIT, $SKS_NO_CLIP], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_WAIT], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_GOOD], _
        [$JAMES_ANIM_BACK_CROISE, $JAMES_ANIM_FRONT_CROISE], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_COLIS], _
        [$JAMES_ANIM_BACK_FUSIL, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_SCRIBE, $JAMES_ANIM_FRONT_SCRIBE], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_POC], _
        [$JAMES_ANIM_BACK_GOUTTE, $SKS_NO_CLIP], _
        [$JAMES_ANIM_BACK_CLAQUE, $JAMES_ANIM_FRONT_CLAQUE], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_SPARK], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_TEL], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_TEL2], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_TWINOIDE], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_HEAL1], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_HEAL2], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_HEAL3], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_FURAX], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_BAD], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_RAMASSE], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_BED], _
        [$JAMES_ANIM_BACK_BOIT, $SKS_NO_CLIP], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_CAFE], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_LANCE], _
        [$SKS_NO_CLIP, $JAMES_ANIM_FRONT_SUPER_PIJ]]

;--- Table des poses des eleves ---------------------------------------------
;
; StudentAnim de l'original (iso/Student.hx, setAnim) : les frames de bouche,
; d'yeux et de bras sont celles de nos feuilles, a l'index pres. Un s.setAnim()
; remet d'abord la pose a zero (resetPose) et le regard droit (lookAt(0,0)) : ce
; que la pose ne nomme pas revient au jeu (-1). Cinq poses sont ANIMEES : la
; bouche qui parle (« talk »), les bras qui ecrivent (« write »), la tete qui
; secoue (SA_Cry, issue #1485 : StudentCryRules.au3) et celle qui saute (SA_Laugh,
; SA_EvilLaugh, issue #1487 : StateFx_LaughBobY).
;
; Les onze dernieres sont celles des attaques d'eleves (issue #1136). Trois de
; leurs frames n'ont pas de nom dans le jeu : les yeux 13 et la bouche 19
; (EvilEyes, Bored), nommes ci-dessous.
Global Enum $SKS_SA_TALK = 0, $SKS_SA_WRITE, $SKS_SA_SMILE, $SKS_SA_SAD, $SKS_SA_HAPPY, _
        $SKS_SA_VERY_HAPPY, $SKS_SA_SURPRISE, $SKS_SA_SURPRISE2, $SKS_SA_SURPRISE_SAD, _
        $SKS_SA_EYES_CLOSED, $SKS_SA_CRY, $SKS_SA_TALK_HAND_UP, _
        $SKS_SA_LAUGH, $SKS_SA_EVIL_LAUGH, $SKS_SA_YAWN, $SKS_SA_GRIN, $SKS_SA_EVIL, $SKS_SA_EVIL_GRIN, _
        $SKS_SA_TONGUE, $SKS_SA_EVIL_EYES, $SKS_SA_SNEEZE, $SKS_SA_BORED, $SKS_SA_TIRED, $SKS_SA_COUNT

Global Enum $SKS_SA_ANIM_NONE = 0, $SKS_SA_ANIM_TALK, $SKS_SA_ANIM_WRITE, $SKS_SA_ANIM_CRY, $SKS_SA_ANIM_LAUGH

Global Const $SKS_SA_EYES_EVIL = 13
Global Const $SKS_SA_MOUTH_BORED = 19

; [pose] = bouche, yeux, bras, animation.
Global Const $SKS_SA_TABLE[$SKS_SA_COUNT][4] = [ _
        [-1, -1, -1, $SKS_SA_ANIM_TALK], _
        [-1, -1, -1, $SKS_SA_ANIM_WRITE], _
        [$STUDENT_MOUTH_SOURIRE, -1, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_TRISTE, -1, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_OUVERTE, $STUDENT_EYES_ETONNE, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_OUVERTE, -1, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_O, $STUDENT_EYES_ETONNE, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_EFFRAYE, $STUDENT_EYES_ETONNE, -1, $SKS_SA_ANIM_NONE], _
        [-1, $STUDENT_EYES_ASLEEP, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_EFFRAYE, $STUDENT_EYES_ASLEEP, -1, $SKS_SA_ANIM_CRY], _
        [-1, -1, $STUDENT_ARMS_RAISE_HAND, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_OUVERTE, -1, -1, $SKS_SA_ANIM_LAUGH], _
        [$STUDENT_MOUTH_DENTS, $STUDENT_EYES_MECHANT, -1, $SKS_SA_ANIM_LAUGH], _
        [$STUDENT_MOUTH_OOH, $STUDENT_EYES_ASLEEP, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_DENTS, -1, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_SOURIRE, $STUDENT_EYES_MECHANT, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_DENTS, $STUDENT_EYES_MECHANT, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_TIRE_LANGUE, $STUDENT_EYES_ETONNE, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_BORED, $SKS_SA_EYES_EVIL, -1, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_OOH, $STUDENT_EYES_ASLEEP, -1, $SKS_SA_ANIM_NONE], _
        [$SKS_SA_MOUTH_BORED, $STUDENT_EYES_BORED, $STUDENT_ARMS_HOLD_HEAD, $SKS_SA_ANIM_NONE], _
        [$STUDENT_MOUTH_OOH, $STUDENT_EYES_ASLEEP, $STUDENT_ARMS_HOLD_HEAD, $SKS_SA_ANIM_NONE]]

; Cadences des deux poses animees : la bouche alterne comme celle des attaques
; d'eleves, les bras defilent leurs six frames d'ecriture.
Global Const $SKS_TALK_FRAME_MS = 150
Global Const $SKS_WRITE_FRAME_MS = 120

;--- Verbes -----------------------------------------------------------------
;
; Colonnes $SAT_A1..$SAT_A5 et $SAT_SYNC (StudentAnimTimeline.au3). Un pas
; SYNCHRONE retient la partition jusqu'a sa fin ; $SKS_WAIT et $SKS_WAIT_UNTIL le
; sont toujours. Les « args » sont une CHAINE de nombres separes par des virgules :
; les parametres de l'appel d'origine qui suivent la cible et la couleur, dans
; l'ordre de Fx.hx (« 6 » pour multiHits(s, 6, c), « 0,10 » pour
; palmLight(t, c, 0, 10)...). Une chaine vide garde les defauts de l'original.
;
;   Structure
;   $SKS_END        arrete la partition.
;   $SKS_WAIT       A1 = ms.
;   $SKS_AFTER      A1 = ms. Le pas SUIVANT part A1 ms plus tard, sans retenir la
;                   partition (« N >> x » de l'original). Dans une sous-partition
;                   $SKS_EACH, le delai court depuis le tour de l'eleve.
;   $SKS_RESOLVE    applique le skill (SkillCast_ApplyPending), une seule fois.
;   $SKS_CALL       A1 = fonction, A2..A4 = ses arguments (quatre passes, comme un
;                   step CALL de cinematique). Pour ce que l'original fait hors de
;                   ses partitions (un eleve qui marche jusqu'au tableau...).
;   $SKS_WAIT_UNTIL A1 = predicat sans argument, A2 = garde-fou en ms. Retient la
;                   partition jusqu'a ce qu'il reponde vrai (« end("student") »).
;
;   Effets ($SKS_WHO_* : sur qui les poser)
;   $SKS_FX         A1 = effet $TCS_GFX_*, A2 = sur qui, A3 = args, A4 = couleur
;                   (index de palette, $PAL_SOURCE = couleur source ; 0 vaut
;                   $PAL_WHITE), A5 = 1 pour taire le son que l'emetteur de
;                   l'original joue lui-meme (airWave : windShort a 0.4). Le point
;                   pris sur le personnage (tete, sprite, centre, pieds) est celui
;                   que lit l'emetteur de l'original (SkillScore_FxPointKind).
;   $SKS_FX_XY      Un effet pose a un point CALCULE par l'original depuis un
;                   personnage (chargeBall(t.getHead().x-10, ...), hit(spt.x-5,
;                   ...)) : A1 = effet, A2 = sur qui, A3 = "dx,dy[,point]" --
;                   l'ecart, depuis sa tete ou depuis le point $SKS_PT_* nomme en
;                   troisieme --, A4 = couleur, A5 = args.
;   $SKS_BEAM       A1 = effet a deux points (projDots, projLines), A2 = depart,
;                   A3 = arrivee, A4 = couleur, A5 = args. Synchrone = attendre
;                   l'arrivee (estimee ; projDots seulement).
;   $SKS_PROJ       projLaunch de James vers la cible, avec son projHit a
;                   l'impact : A1 = couleur, A2 = "w,h,curv", A3 = vitesse.
;                   Synchrone = attendre l'impact (« end("projEnd") »).
;   $SKS_FLASH      A1 = opacite, A2 = ms (fx.flashBang).
;   $SKS_SHAKE      A1 = puissance, A2 = ms (shake de Manager : 5 x pow px).
;   $SKS_CROSSFADE  fx.crossFade(col, fade, gap) : A1 = ms de fondu, A2 = ms de
;                   tenue, A3 = couleur RGB du voile (0x000000 dans l'original).
;   $SKS_SYMBOLS    A1 = sur qui, A2 = cle i18n, A3 = nombre, A4 = "dx,dy",
;                   A5 = 1 = lent (fx.symbols).
;   $SKS_WORDS      A1 = sur qui, A2 = cle i18n, A3 = nombre, A4 = vitesse
;                   (fx.words).
;
;   James
;   $SKS_POSE       A1 = pose $SKS_TA_*, ou $SKS_POSE_STAND.
;   $SKS_FACE       A1 = direction de l'original 0..3, ou $SKS_DIR_TARGET (vers la
;                   cible, le $bFlipX de la cinematique).
;   $SKS_PULL       A1/A2 = dx/dy en CASES, A3 = ms (t.pull, courbe TBurnIn).
;   $SKS_GOTO       A1 = destination $SKS_GOTO_*, A2 = vitesse (0 = 1), A3 =
;                   direction a l'arrivee ($SKS_NONE = aucune), A4 = pose a
;                   l'arrivee ($SKS_NONE = aucune), A5 = ms entre les deux.
;                   Synchrone = attendre l'arrivee (« t.goto(...) > end »). La
;                   marche est jouee par la cinematique (creneau de deplacement).
;   $SKS_TELEPORT   A1/A2 = dx/dy en CASES (t.setPos(t.cx+dx, t.cy+dy)), comptes
;                   depuis le node du tableau : c'est la que se tient le James
;                   de l'original quand il joue un skill.
;   $SKS_SAY        A1 = cle i18n ("" = efface la bulle), A2 = ms (0 = au nombre
;                   de mots), A3 = placeholder du prenom de la cible, A4 =
;                   placeholder du prenom du second eleve touche ("" = aucun),
;                   A5 = fond de la bulle en RGB (0 = habillage par defaut ;
;                   t.say(str, bgColor) : le texte passe alors en contraste).
;   $SKS_EVENT      A1 = cle i18n, A2 = ms : la bulle d'evenement de James
;                   (t.event, fond bleu). A3 = 1 si A1 est le texte lui-meme (le
;                   nom du skill du repli). A4 = fond RGB (0 = bleu par defaut).
;   $SKS_BLINK      A1 = sur qui (eleve ou $SKS_WHO_TEACHER), A2 = couleur RGB,
;                   A3 = nombre de pulsations, A4 = ms (fx.blink : un contour dont
;                   l'opacite suit 0.9 x |sin(n x pi x t)|).
;   $SKS_SFX        A1 = wav ou famille "@...", A2 = volume (0 = plein), A3 =
;                   panoramique, A4 = delai en ms. Ne retient jamais la partition.
;   $SKS_SFX_STOP   A1 = wav. $SKS_SFX_FADE A1 = wav, A2 = volume vise, A3 = ms.
;   $SKS_SFX_PAN    A1 = wav, A2 = panoramique vise (-1..+1), A3 = ms
;                   (tweenPanning : glissement lineaire des voix en cours).
;   $SKS_SFX_LOOP   A1 = wav, A2 = passes, A3 = volume (0 = plein), A4 = volume
;                   vise par le fondu, A5 = ms du fondu (playLoop(n).tweenVolume).
;
;   Eleves ($SKS_WHO_TARGET = la cible du skill, $SKS_WHO_EACH = l'eleve du tour
;   dans une sous-partition $SKS_EACH, $SKS_WHO_PET = le chouchou)
;   $SKS_JUMP       A1 = qui, A2 = puissance de s.jump(n). Synchrone = attendre
;                   l'atterrissage.
;   $SKS_SPOSE      A1 = qui, A2 = pose $SKS_SA_*.
;   $SKS_SPOSE_CLEAR A1 = qui (s.updatePose : retour a la pose de jeu).
;   $SKS_LOOK       A1 = qui, A2/A3 = x/y du s.lookAt de l'original (1,0 de cote,
;                   -1,0 de l'autre, 0,1 vers le bas, 0,0 droit devant).
;   $SKS_OFFSET     A1 = qui, A2/A3 = dx/dy en CASES, A4 = ms (s.pull).
;   $SKS_SSAY       A1 = qui, A2 = texte, A3 = 1 si A2 est une cle i18n, 2 si
;                   c'est un groupe de tirage de random.txt (tg.m_taunt()).
;   $SKS_SSHAKE     A1 = qui, A2 = puissance, A3 = ms, A4 = 1 pour le shakeX MONTANT
;                   d'« Odeur deplaisante » (tween de 0 a pow en TEaseIn, puis 0)
;                   plutot que le s.shake descendant.
;   $SKS_EACH       A1 = fonction qui construit la sous-partition, A2 = ms entre
;                   deux eleves (la somme des attentes du corps de boucle de
;                   l'original), A3 = portee ($SKS_EACH_AFFECTED, les eleves
;                   touches, $SKS_EACH_CLASS, toute la classe, ou
;                   $SKS_EACH_CLASS_OTHERS, la classe sans l'eleve qui attaque).
;                   Les eleves sont servis par SequencedQueue.au3 ; synchrone =
;                   attendre la fin du dernier tour. La sous-partition ne contient
;                   que des pas instantanes et des $SKS_AFTER.
;
;   Attaques d'eleves (issue #1136). $SKS_WHO_TARGET y designe l'eleve QUI
;   ATTAQUE (alias $SKS_WHO_ATTACKER), $SKS_WHO_VICTIM la victime d'une attaque a
;   cible 'other', tiree a l'armement.
;   $SKS_SPROJ      fx.projObject(from, to, spd, curve, col, w, h) : A1 = depart,
;                   A2 = arrivee (qui), A3 = couleur (index de palette), A4 =
;                   "spd,curve,w,h[,spdMax,curveMax,n,delai,halo]" -- spdMax et
;                   curveMax tirent la vitesse et la courbure au hasard
;                   (postillons), n exemplaires partent a delai images d'ecart, halo
;                   = 1 pour le GlowFilter blanc. Le PREMIER arrive date le
;                   « end("projEnd") », attendu par $SKS_WAIT_UNTIL
;                   SkillScore_IsProjEnded. Synchrone = attendre son vol.
;   $SKS_TEINT      fx.teint(iso, col, ratio, ms) : A1 = qui, A2 = couleur RGB,
;                   A3 = ratio, A4 = ms. Eleve : teinte de tete (montee puis
;                   descente, pic au meme instant que l'original). James :
;                   colorisation du sprite entier. Synchrone = attendre la fin.
;   $SKS_TJUMP      teacher.jump(n) : A1 = puissance. Synchrone = l'atterrissage.
;   $SKS_POP        Manager.pop(iso, str, col, duration) : A1 = qui, A2 = cle
;                   i18n, A3 = couleur RGB, A4 = ms de tenue. Le texte arrive en
;                   fondu vers la gauche, tient, puis remonte en s'effacant.
;   $SKS_WORD       fx.word(iso, str, col, xOffset) : A1 = qui, A2 = cle i18n,
;                   A3 = couleur (index de palette, $PAL_SOURCE = blanc), A4 = dx,
;                   A5 = 1 si A2 est le texte lui-meme (nom d'un etat, « ... »).
;   $SKS_MUSIC_DUCK A1 = part du volume de la musique a garder (0..1).
;   $SKS_MUSIC_RESTORE applySoundState() : la musique reprend son volume.
;
;   Retours de jeu (issue #1137, GameFeedback.au3)
;   $SKS_POP_TEXT   Manager.pop / popAt avec un texte deja construit (« -3 »,
;                   « +2 ») : A1 = qui (eleve ou $SKS_WHO_TEACHER), A2 = texte, A3 =
;                   couleur RGB, A4 = ms de tenue, A5 = decalage horizontal en
;                   unites monde (popAt(pt.x + dx) du soin de James assis).
;   $SKS_WORD_EVENT fx.wordEvent(iso, str, col) : A1 = qui, A2 = cle i18n, A3 =
;                   couleur (index de palette).
;
;   Scenes hors skills (issue #1138, SceneScore.au3)
;   $SKS_VEIL       le voile plein ecran de ring() : A1 = couleur RGB, A2 = opacite
;                   de depart, A3 = ms du fondu jusqu'a 0.
;   $SKS_SPLASH     le bandeau de fin de cours / de crise de nerfs : le splash du
;                   jeu (TeacherCutscene_ShowSplash) a la place du fx.bigText de
;                   l'original, illisible a notre echelle (issue #1175). A1 = cle
;                   i18n, A2 = couleur ARGB du texte, A3 = couleur ARGB du contour,
;                   A4 = ms de tenue, A5 = bord d'entree ($TCS_SPLASH_EDGE_*).
;
;   Repli des skills sans mise en scene (Manager.hx:7555)
;   $SKS_STEP       t.gotoXY(t.cx + dx, t.cy + dy) : A1/A2 = dx/dy en CASES,
;                   comptes depuis la place de James. Joue par le meme creneau de
;                   deplacement qu'un $SKS_GOTO (un seul des deux par partition).
;                   Synchrone = attendre l'arrivee (« > end »).
;   Un $SKS_CALL recoit en quatrieme argument l'eleve du tour d'une
;   sous-partition $SKS_EACH (-1 dans la partition principale).
Global Enum $SKS_END = 0, $SKS_WAIT, $SKS_AFTER, $SKS_RESOLVE, $SKS_CALL, $SKS_WAIT_UNTIL, _
        $SKS_FX, $SKS_FX_XY, $SKS_BEAM, $SKS_PROJ, $SKS_FLASH, $SKS_SHAKE, $SKS_CROSSFADE, _
        $SKS_SYMBOLS, $SKS_WORDS, _
        $SKS_POSE, $SKS_FACE, $SKS_PULL, $SKS_GOTO, $SKS_TELEPORT, $SKS_SAY, $SKS_EVENT, $SKS_BLINK, _
        $SKS_SFX, $SKS_SFX_STOP, $SKS_SFX_FADE, $SKS_SFX_LOOP, $SKS_SFX_PAN, _
        $SKS_JUMP, $SKS_SPOSE, $SKS_SPOSE_CLEAR, $SKS_LOOK, $SKS_OFFSET, $SKS_SSAY, $SKS_SSHAKE, $SKS_EACH, _
        $SKS_SPROJ, $SKS_TEINT, $SKS_TJUMP, $SKS_POP, $SKS_WORD, $SKS_MUSIC_DUCK, $SKS_MUSIC_RESTORE, _
        $SKS_POP_TEXT, $SKS_WORD_EVENT, $SKS_VEIL, $SKS_SPLASH, $SKS_STEP, _
        $SKS_VERB_COUNT

; Sur qui : la cible, l'eleve du tour, le chouchou, James, et les deux places
; d'un « Changement de place » (relevees avant l'echange).
Global Const $SKS_WHO_TARGET = -1
Global Const $SKS_WHO_EACH = -2
Global Const $SKS_WHO_PET = -3
Global Const $SKS_WHO_TEACHER = -4
Global Const $SKS_WHO_SEAT_A = -5
Global Const $SKS_WHO_SEAT_B = -6
; Partitions d'attaques d'eleves (issue #1136) : la victime d'une cible 'other'
; (ts(0) de l'original), et le nom que prend la cible quand c'est l'eleve qui
; attaque (« s » de doStudentAction).
Global Const $SKS_WHO_VICTIM = -7
Global Const $SKS_WHO_ATTACKER = $SKS_WHO_TARGET
; L'assistant etranger (issue #1138) : son invocation, ses coups et sa defaite.
Global Const $SKS_WHO_ASSISTANT = -8
; L'assistant de cours (Peggy, Muzot, Nuke, Eddy, Tizoc...) : ses declenchements.
Global Const $SKS_WHO_HELPER = -9

; Le point d'un personnage que lit un emetteur de l'original : getHead(), le
; sprite nu, getBodyCenter(), getFeet().
Global Enum $SKS_PT_HEAD = 0, $SKS_PT_SPRITE, $SKS_PT_BODY, $SKS_PT_FEET

; Reperes de l'original entre ces points (Iso.hx) : getFeet = sprite + 24, getHead
; = sprite + headY (Teacher 6, Student 12).
Global Const $SKS_ORIG_FEET_BELOW_SPRITE = 24
Global Const $SKS_ORIG_STUDENT_HEAD_Y = 12

Global Const $SKS_NONE = -99
Global Const $SKS_DIR_TARGET = -1
Global Const $SKS_DIR_CURRENT = -1

; Portees d'un $SKS_EACH.
Global Enum $SKS_EACH_AFFECTED = 0, $SKS_EACH_CLASS, $SKS_EACH_CLASS_OTHERS

; Contexte de la partition jouee : un skill de James, ou une attaque d'eleve
; (issue #1136). Le moteur est le meme ; changent ce que $SKS_RESOLVE applique, le
; proprietaire des sons differes et ce que designe $SKS_WHO_TARGET.
Global Enum $SKS_CTX_SKILL = 0, $SKS_CTX_STUDENT_ATTACK, $SKS_CTX_SCENE

; Destinations d'un $SKS_GOTO. $SKS_GOTO_CELL est celle d'un $SKS_STEP : une case
; voisine de James, pas un repere de la classe.
Global Enum $SKS_GOTO_ATTACK = 0, $SKS_GOTO_WAIT_STUDENT, $SKS_GOTO_BOARD, $SKS_GOTO_CELL

; Partition jouee par tout skill qui n'en enregistre aucune : le repli de
; l'original pour une action sans mise en scene (Manager.hx:7551).
Global Const $SKS_MISSING_ANIM_BUILDER = "SkillScore_BuildMissingAnim"

; Le son que fx.airWave joue lui-meme dans l'original (Fx.hx:116).
Global Const $SKS_AIRWAVE_SFX = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SKS_AIRWAVE_SFX_VOLUME = 0.4

; Manager.popAt (issue #1136) : arrivee en fondu, glissee de 23 px vers la gauche
; en 500 ms, puis montee de 5 px en s'effacant en 1500 ms.
Global Const $SKS_POP_DASH_MS = 500
Global Const $SKS_POP_DRIFT_PX = 23
Global Const $SKS_POP_FADE_MS = 1500
Global Const $SKS_POP_RISE_PX = 5

; Fin commune de l'original (Manager.hx:7575) : t.setAnim() ; 300 ;
; t.pull(0, 0, 300) ; t.back().
Global Const $SKS_END_POSE_HOLD_MS = 300
Global Const $SKS_END_PULL_MS = 300

; Natures des entrees de la file des eleves ($SKS_EACH).
Global Enum $SKS_EACH_KIND_STUDENT = 1, $SKS_EACH_KIND_DONE

; Retards en attente ($SKS_AFTER) : instant d'echeance sur l'horloge de la
; partition, partition d'origine (0 = principale, n = n-ieme sous-partition), pas,
; eleve.
Global Enum $SKS_LATER_DUE = 0, $SKS_LATER_SUB, $SKS_LATER_INDEX, $SKS_LATER_STUDENT, $SKS_LATER_COLS

; Mouvements d'eleve en cours : saut, decalage et tremblement, par eleve.
Global Enum $SKS_MOT_STUDENT = 0, $SKS_MOT_HOP_MS, $SKS_MOT_HOP_DUR, $SKS_MOT_HOP_PEAK, _
        $SKS_MOT_FROM_X, $SKS_MOT_FROM_Y, $SKS_MOT_TO_X, $SKS_MOT_TO_Y, $SKS_MOT_PULL_MS, _
        $SKS_MOT_PULL_DUR, $SKS_MOT_SHAKE_POW, $SKS_MOT_SHAKE_MS, $SKS_MOT_SHAKE_DUR, $SKS_MOT_SHAKE_RAMP, _
        $SKS_MOT_COLS

; Poses animees en cours : eleve, animation, frame, horloge.
Global Enum $SKS_ANIMPOSE_STUDENT = 0, $SKS_ANIMPOSE_KIND, $SKS_ANIMPOSE_FRAME, $SKS_ANIMPOSE_MS, _
        $SKS_ANIMPOSE_COLS

; Contours clignotants en cours : eleve, couleur, pulsations, duree, horloge.
Global Enum $SKS_BLINK_STUDENT = 0, $SKS_BLINK_RGB, $SKS_BLINK_COUNT, $SKS_BLINK_DUR, $SKS_BLINK_MS, _
        $SKS_BLINK_COLS
; Opacite maximale du GlowFilter de fx.blink.
Global Const $SKS_BLINK_MAX_ALPHA = 0.9
; Seuil d'allumage du contour de James, qui ne sait pas porter d'opacite.
Global Const $SKS_TEACHER_BLINK_THRESHOLD = 0.45

;--- Etat -------------------------------------------------------------------

Global $g_aSkillScoreTimeline[$SATL_STATE_COLS]
Global $g_bSkillScoreInit = False
Global $g_aSkillScoreSteps[0][$SAT_COLS]
; Les sous-partitions armees par les $SKS_EACH de la partition, dans l'ordre : un
; retard d'une sous-partition y retrouve SA table meme si une seconde boucle a
; demarre entre-temps.
Global $g_aSkillScoreSubs[0]

; Contexte du skill joue, fige au demarrage.
Global $g_iSkillScoreSkillId = -1
Global $g_iSkillScoreTarget = -1
Global $g_aSkillScoreAffected[0]
Global $g_bSkillScoreResolved = False
; Vrai du demarrage de la partition a sa remise a zero : les gestionnaires de skill
; qui jouaient leur propre geste (annonce et places du « Changement de place »)
; s'effacent alors devant elle.
Global $g_bSkillScorePlaying = False
; Places du « Changement de place », relevees avant l'echange (ligne, colonne,
; valide).
Global $g_aSkillScoreSeats[2][3]

; Pose et vue de James : la pose nommee ($SKS_TA_*) est reprise dans la nouvelle
; vue a chaque $SKS_FACE.
Global $g_iSkillScorePose = $SKS_POSE_STAND
Global $g_bSkillScoreBack = True
; Clip pose par le dernier SkillScore_SetPose ($SKS_NO_CLIP : aucun depuis le
; debut de la partition) : un $SKS_FACE qui garde ce clip ne le relance pas.
Global $g_iSkillScoreAppliedClip = $SKS_NO_CLIP

; Horloge de la partition (ms depuis son demarrage) : les $SKS_AFTER s'y datent.
Global $g_fSkillScoreClockMs = 0
; Pas a sauter dans la partition principale, deja confie a la file des retards.
Global $g_iSkillScoreDeferredIndex = -1
Global $g_aSkillScoreLater[0][$SKS_LATER_COLS]

; File des eleves de $SKS_EACH (SequencedQueue.au3) et son horloge.
Global $g_aSkillScoreEachQueue[0][$SEQQ_COLS]
Global $g_fSkillScoreEachClockMs = 0
Global $g_bSkillScoreEachActive = False
Global $g_iSkillScoreEachSub = -1

; Duree a attendre par le pas synchrone en cours (saut, rayon), figee a l'entree.
Global $g_iSkillScoreStepWaitMs = 0
; Predicat du $SKS_WAIT_UNTIL en cours.
Global $g_sSkillScoreWaitFunc = ""

Global $g_aSkillScoreMotions[0][$SKS_MOT_COLS]
Global $g_aSkillScoreAnimPoses[0][$SKS_ANIMPOSE_COLS]
Global $g_aSkillScoreBlinks[0][$SKS_BLINK_COLS]
; Eleves dont la partition a change l'expression ou le regard : rendus a leur pose
; a la fin.
Global $g_aSkillScoreTouched[0]

; Contour clignotant de James.
Global $g_iSkillScoreTeacherBlinkRgb = 0
Global $g_iSkillScoreTeacherBlinkCount = 0
Global $g_iSkillScoreTeacherBlinkDur = 0
Global $g_fSkillScoreTeacherBlinkMs = 0

; Decalage de James (t.pull), en unites MONDE, interpole de From vers To.
Global $g_fSkillScorePullFromX = 0
Global $g_fSkillScorePullFromY = 0
Global $g_fSkillScorePullToX = 0
Global $g_fSkillScorePullToY = 0
Global $g_fSkillScorePullMs = 0
Global $g_iSkillScorePullDurMs = 0

; Deplacement demande par un $SKS_GOTO, joue par le creneau de la cinematique.
Global $g_bSkillScoreMovePending = False
Global $g_bSkillScoreMoving = False
Global $g_iSkillScoreMoveDest = $SKS_GOTO_ATTACK
Global $g_fSkillScoreMoveSpeed = 1
Global $g_iSkillScoreMoveDir = $SKS_NONE
Global $g_iSkillScoreMovePose = $SKS_NONE
Global $g_iSkillScoreMovePoseDelayMs = 0
; Ecart en CASES de l'original demande par un $SKS_STEP.
Global $g_fSkillScoreMoveCellDx = 0
Global $g_fSkillScoreMoveCellDy = 0

; Projectile en vol ($SKS_PROJ) : duree estimee du vol.
Global $g_iSkillScoreProjFlightMs = 0

; Ecran de deblocage du chouchou, ouvert par la partition (« Choisir un
; chouchou ») plutot qu'a la pose de l'etat : -1 = rien en attente.
Global $g_iSkillScorePendingPetUnlock = -1

; Contexte de la partition en cours ($SKS_CTX_*) et victime d'une attaque d'eleve
; a cible 'other' (issue #1136).
Global $g_iSkillScoreContext = $SKS_CTX_SKILL
Global $g_iSkillScoreVictim = -1

; « end("projEnd") » : instant, sur l'horloge de la partition, ou le PREMIER
; projectile lance arrive (onEnd -> cm.signal). -1 = aucun projectile en vol.
Global $g_fSkillScoreProjEndAtMs = -1

; Vrai quand la partition a attenue la musique et ne l'a pas retablie : la remise
; a plat la retablit.
Global $g_bSkillScoreMusicDucked = False

; Saut de James (teacher.jump), horloge propre.
Global $g_fSkillScoreTeacherHopMs = 0
Global $g_iSkillScoreTeacherHopDur = 0
Global $g_fSkillScoreTeacherHopPeak = 0

; Teinte de James (fx.teint(teacher, ...)) : couleur RGB, ratio, duree, horloge.
Global $g_iSkillScoreTeacherTintRgb = 0
Global $g_fSkillScoreTeacherTintRatio = 0
Global $g_iSkillScoreTeacherTintDur = 0
Global $g_fSkillScoreTeacherTintMs = 0

; Trainee de fx.bombParts derriere le petard (« Petard super mammouth ») : le
; projectile du moteur ne sait pas en semer, la partition rejoue sa trajectoire.
; Points en coordonnees de COUCHE, hauteur de cloche, duree et horloge du vol.
Global $g_bSkillScoreTrailActive = False
Global $g_fSkillScoreTrailFromX = 0
Global $g_fSkillScoreTrailFromY = 0
Global $g_fSkillScoreTrailToX = 0
Global $g_fSkillScoreTrailToY = 0
Global $g_fSkillScoreTrailHeight = 0
Global $g_iSkillScoreTrailDurMs = 0
Global $g_fSkillScoreTrailMs = 0
Global $g_fSkillScoreTrailEmitMs = 0

;--- Cinematique de James ---------------------------------------------------

; Steps de James, consommes par SkillCast_BuildCutscene pour tout skill dont le
; proprietaire est « SkillScore ». Le skill est applique PAR LA PARTITION
; ($SKS_RESOLVE) ; SkillScore_EnsureResolved, juste apres, est le filet des
; chemins ou elle n'a pas joue (cinematique soldee a la fermeture).
;
; Le creneau de deplacement (WAIT_CALL / MOVE_PATH / CALL) joue le $SKS_GOTO d'une
; partition. Sans GOTO, l'attente rend la main a la fin de la partition, le chemin
; est vide et le step de deplacement passe sans attendre.
Func SkillScore_BuildCutscene($bFlipX)
    Local $iApproach = SkillAnim_FindScoreApproach($g_iSkillCastSkillId)
    Local $aSteps[20][$TCS_COLS]
    Local $iRow = 0

    Switch $iApproach
        Case $SKS_APPROACH_COLUMN
            ; « Hurler le cours » : goto({x : s.cx, y : RHEI - 2}) (Manager.hx
            ; l. 6618), James glisse sur la rangee d'ACT_SPOT.
            Local $iStandX = 0, $iStandY = 0
            If SkillScore_GetColumnStandPoint($g_iSkillCastArg1, $iStandX, $iStandY) Then
                $bFlipX = ((Int($g_aStudents[$g_iSkillCastArg1][$STUDENT_WORLD_X]) < $iStandX) ? 1 : 0)
            EndIf
            SkillAnim_SetStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_ACT_SPOT)
            SkillAnim_SetStep($aSteps, $iRow + 1, $TCS_MOVE_RESOLVED, "SkillScore_ResolveColumnStand", 0, 0, $SMR_HARD_TEACH_MUL)
            $iRow += 2

        Case $SKS_APPROACH_CLOSE
            ; « Tout pres » : t.goto(s.getClosePoint()), la case voisine de
            ; l'eleve ; l'A* de la grille trace le chemin.
            Local $iCloseX = 0, $iCloseY = 0
            If SkillScore_GetClosePointFeet($g_iSkillCastArg1, $iCloseX, $iCloseY) Then
                $bFlipX = ((Int($g_aStudents[$g_iSkillCastArg1][$STUDENT_WORLD_X]) < $iCloseX) ? 1 : 0)
            EndIf
            SkillAnim_SetStep($aSteps, $iRow, $TCS_MOVE_RESOLVED, "SkillScore_ResolveClosePoint")
            $iRow += 1

        Case Else
            SkillAnim_SetStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_ACT_SPOT)
            $iRow += 1
    EndSwitch

    SkillAnim_SetStep($aSteps, $iRow, $TCS_FACE, 0, $bFlipX)
    SkillAnim_SetStep($aSteps, $iRow + 1, $TCS_CALL, "SkillScore_Start")
    SkillAnim_SetStep($aSteps, $iRow + 2, $TCS_WAIT_CALL, "SkillScore_IsDoneOrMoving", $SKILL_CAST_WAIT_TIMEOUT_MS)
    SkillAnim_SetStep($aSteps, $iRow + 3, $TCS_MOVE_PATH, "SkillScore_ResolvePendingMove", 0, 0, 0)
    SkillAnim_SetStep($aSteps, $iRow + 4, $TCS_CALL, "SkillScore_OnMoveArrived")
    SkillAnim_SetStep($aSteps, $iRow + 5, $TCS_WAIT_CALL, "SkillScore_IsDone", $SKILL_CAST_WAIT_TIMEOUT_MS)
    SkillAnim_SetStep($aSteps, $iRow + 6, $TCS_CALL, "SkillScore_EnsureResolved")
    ; Exclusion : James attend la porte claquee (issue #1485). Sans garde-fou : la
    ; marche d'un eleve lent depuis le fond de la classe depasse celui des autres.
    SkillAnim_SetStep($aSteps, $iRow + 7, $TCS_WAIT_CALL, "StudentExclude_IsOver")
    SkillAnim_SetStep($aSteps, $iRow + 8, $TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS)
    SkillAnim_SetStep($aSteps, $iRow + 9, $TCS_CALL, "SkillScore_OnEndPose")
    SkillAnim_SetStep($aSteps, $iRow + 10, $TCS_WAIT, $SKS_END_POSE_HOLD_MS)
    SkillAnim_SetStep($aSteps, $iRow + 11, $TCS_CALL, "SkillScore_OnEndPull")
    $iRow += 12

    ; t.back() : retour au tableau.
    SkillAnim_SetStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
    SkillAnim_SetStep($aSteps, $iRow + 1, $TCS_END)
    ReDim $aSteps[$iRow + 2][$TCS_COLS]
    Return $aSteps
EndFunc

; Points d'entree des steps CALL : un step CALL passe toujours quatre arguments.

; Arme la partition du skill en cours de lancement.
Func SkillScore_Start($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_EnsureInit()
    SkillScore_StopRuntime()
    $g_iSkillScoreContext = $SKS_CTX_SKILL
    $g_iSkillScoreVictim = -1
    $g_bSkillScoreResolved = False
    $g_iSkillScoreSkillId = Int($g_iSkillCastSkillId)
    $g_iSkillScoreTarget = Int($g_iSkillCastArg1)
    $g_bSkillScoreBack = True
    $g_iSkillScorePose = $SKS_POSE_STAND
    $g_iSkillScoreAppliedClip = $SKS_NO_CLIP
    ; Fermeture du jeu : la cinematique est soldee d'un coup, rien a montrer. Le
    ; skill est applique par le CALL SkillScore_EnsureResolved qui suit.
    If TeacherCutscene_IsSkippingToEnd() Then Return
    If Not Scene_IsSchool() Then Return

    SkillScore_ResolveAffected($g_iSkillScoreSkillId, $g_iSkillScoreTarget)

    ; Un skill sans partition joue le repli de l'original.
    Local $sBuilder = SkillAnim_FindScoreBuilder($g_iSkillScoreSkillId)
    If $sBuilder = "" Then $sBuilder = $SKS_MISSING_ANIM_BUILDER
    Local $aSteps = Call($sBuilder, $g_iSkillScoreSkillId, $g_iSkillScoreTarget)
    Local $iCallError = @error
    ; Constructeur introuvable ou muet : le skill s'applique sans mise en scene
    ; plutot que d'etre avale.
    If $iCallError Or Not IsArray($aSteps) Then
        Local $aFallback[1][$SAT_COLS] = [[$SKS_RESOLVE, 0, 0, 0, 0, 0, 0]]
        $aSteps = $aFallback
    EndIf

    $g_aSkillScoreSteps = $aSteps
    $g_bSkillScorePlaying = True
    SatTimeline_Start($g_aSkillScoreTimeline)
EndFunc

; Step WAIT_CALL : vrai quand la partition, ses eleves et ses retards sont finis.
; Les sauts et decalages d'eleves en cours, eux, sont attendus par
; SkillCast_ArePostAnimationsDone (hook d'occupation du registre).
Func SkillScore_IsDone()
    SkillScore_EnsureInit()
    If SatTimeline_IsActive($g_aSkillScoreTimeline) Then Return False
    If $g_bSkillScoreEachActive Then Return False
    Return (UBound($g_aSkillScoreLater) = 0)
EndFunc

; Step WAIT_CALL du creneau de deplacement : la partition demande a marcher, ou
; elle est finie.
Func SkillScore_IsDoneOrMoving()
    If $g_bSkillScoreMovePending Then Return True
    Return SkillScore_IsDone()
EndFunc

; Le skill est applique une fois et une seule, par la partition ou ici.
Func SkillScore_EnsureResolved($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_bSkillScoreResolved Then Return
    $g_bSkillScoreResolved = True
    ; Scene hors skill (issue #1138) : rien a appliquer, la scene porte son jeu.
    If $g_iSkillScoreContext = $SKS_CTX_SCENE Then Return
    ; Attaque d'eleve (issue #1136) : degats, ennui et etats de l'attaque.
    If $g_iSkillScoreContext = $SKS_CTX_STUDENT_ATTACK Then
        StudentAttackAnim_Resolve()
        Return
    EndIf
    SkillCast_ApplyPending()
EndFunc

;--- Attaques d'eleves (issue #1136) ----------------------------------------

; Joue la partition d'une attaque d'eleve (doStudentAction de l'original). Elle
; est construite par StudentAttackAnim, qui y a deja ajoute la fin commune ; le
; moteur ne fait que la derouler. $aAffected = les eleves que l'attaque touche
; (portee $SKS_EACH_AFFECTED).
Func SkillScore_StartStudentAttack(ByRef $aSteps, $iAttacker, $iVictim, ByRef $aAffected)
    SkillScore_EnsureInit()
    SkillScore_StopRuntime()
    $g_iSkillScoreContext = $SKS_CTX_STUDENT_ATTACK
    $g_bSkillScoreResolved = False
    $g_iSkillScoreSkillId = -1
    $g_iSkillScoreTarget = Int($iAttacker)
    $g_iSkillScoreVictim = Int($iVictim)
    $g_aSkillScoreAffected = $aAffected
    ; James part de la vue qu'il montre : t.setDir/t.setAnim de la partition la
    ; reprennent de la. Au tableau, il ecrit de face quel que soit son dernier
    ; regard (Teacher_Update).
    $g_bSkillScoreBack = ($g_tScene[$SCENE_PROF_FACING_BACK] ? True : False)
    If Teacher_IsAtSchoolBackboard() Then $g_bSkillScoreBack = False
    $g_iSkillScorePose = $SKS_POSE_STAND
    $g_iSkillScoreAppliedClip = $SKS_NO_CLIP
    $g_aSkillScoreSteps = $aSteps
    SatTimeline_Start($g_aSkillScoreTimeline)
EndFunc

; Vrai tant que la partition d'attaque deroule ses pas, ses retards et ses
; boucles, ou qu'un eleve (ou James) saute, glisse, tremble ou clignote encore.
Func SkillScore_IsStudentAttackRunning()
    If $g_iSkillScoreContext <> $SKS_CTX_STUDENT_ATTACK Then Return False
    If SkillScore_IsActive() Then Return True
    ; Les retours de jeu que l'attaque a declenches (James touche, etat pose...,
    ; issue #1137) jouent sur les memes effets : l'attaque n'est rangee qu'apres
    ; eux, comme les logs de l'original suivent l'action qui les a produits.
    Return GameFeedback_IsBusy()
EndFunc

; Fin d'une attaque d'eleve, normale ou abandonnee : tout ce que la partition a
; pose est range, et le moteur revient au contexte des skills.
Func SkillScore_StopStudentAttack()
    SkillScore_EnsureInit()
    If $g_iSkillScoreContext <> $SKS_CTX_STUDENT_ATTACK Then Return
    SkillScore_StopRuntime()
    SkillScore_ResetTeacher()
    $g_iSkillScoreContext = $SKS_CTX_SKILL
    $g_iSkillScoreTarget = -1
    $g_iSkillScoreVictim = -1
    ReDim $g_aSkillScoreAffected[0]
    $g_bSkillScoreResolved = False
EndFunc

;--- Scenes hors skills (issue #1138) ---------------------------------------

; Joue un MORCEAU de partition d'une scene hors skill (fin de cours, crise de
; nerfs, assistant, objet...). Une scene est decoupee en morceaux par les
; deplacements de James, joues par sa cinematique (SceneScore.au3) : ce que les
; morceaux precedents ont pose (poses et regards des eleves, sauts, decalages,
; clignotements, decalage de James) reste en place d'un morceau a l'autre, comme
; dans le cm.create unique de l'original. $iStudent = l'eleve de la scene
; ($SKS_WHO_TARGET), -1 si aucun.
Func SkillScore_StartScene(ByRef $aSteps, $iStudent)
    SkillScore_EnsureInit()
    If $g_iSkillScoreContext <> $SKS_CTX_SCENE Then
        ; Premier morceau : la vue de depart est celle que montre James.
        SkillScore_StopRuntime()
        $g_iSkillScoreContext = $SKS_CTX_SCENE
        $g_bSkillScoreBack = ($g_tScene[$SCENE_PROF_FACING_BACK] ? True : False)
        $g_iSkillScorePose = $SKS_POSE_STAND
        $g_iSkillScoreAppliedClip = $SKS_NO_CLIP
    Else
        ; Les « N >> x » du morceau precedent encore en attente partent maintenant :
        ; ils visent ses pas, que le nouveau morceau remplace.
        SkillScore_FlushLater()
        SkillScore_StopTimeline()
        ; La cinematique a pu tourner James entre deux morceaux (marche).
        $g_bSkillScoreBack = ($g_tScene[$SCENE_PROF_FACING_BACK] ? True : False)
    EndIf
    $g_bSkillScoreResolved = True
    $g_iSkillScoreSkillId = -1
    $g_iSkillScoreTarget = Int($iStudent)
    $g_iSkillScoreVictim = -1
    ReDim $g_aSkillScoreAffected[0]
    $g_aSkillScoreSteps = $aSteps
    SatTimeline_Start($g_aSkillScoreTimeline)
EndFunc

; Vrai quand le morceau a deroule ses pas et ses boucles : ses « N >> x » restent
; a venir, sans retenir la cinematique (dans l'original, James repart pendant
; qu'ils tombent).
Func SkillScore_IsTimelineIdle()
    SkillScore_EnsureInit()
    If SatTimeline_IsActive($g_aSkillScoreTimeline) Then Return False
    Return Not $g_bSkillScoreEachActive
EndFunc

; Joue tout de suite les retards encore en attente.
Func SkillScore_FlushLater()
    While UBound($g_aSkillScoreLater) > 0
        $g_fSkillScoreClockMs = $g_aSkillScoreLater[0][$SKS_LATER_DUE]
        For $i = 1 To UBound($g_aSkillScoreLater) - 1
            If $g_aSkillScoreLater[$i][$SKS_LATER_DUE] < $g_fSkillScoreClockMs Then $g_fSkillScoreClockMs = $g_aSkillScoreLater[$i][$SKS_LATER_DUE]
        Next
        SkillScore_UpdateLater()
    WEnd
EndFunc

; Vrai tant qu'une scene hors skill tient le moteur.
Func SkillScore_IsSceneContext()
    Return ($g_iSkillScoreContext = $SKS_CTX_SCENE)
EndFunc

; Fin d'une scene, normale ou abandonnee : tout ce qu'elle a pose est range, ses
; sons differes encore en attente sont annules si elle n'etait pas finie.
Func SkillScore_StopScene()
    SkillScore_EnsureInit()
    If $g_iSkillScoreContext <> $SKS_CTX_SCENE Then Return
    If Not SkillScore_IsDone() Then Sound_CancelPendingSfx($SOUND_OWNER_SCENE)
    SkillScore_StopRuntime()
    SkillScore_ResetTeacher()
    $g_iSkillScoreContext = $SKS_CTX_SKILL
    $g_iSkillScoreTarget = -1
    $g_bSkillScoreResolved = False
EndFunc

; Proprietaire des sons differes de la partition : annules sur ses seuls chemins
; d'abandon (SkillScore_Reset pour un skill, StudentAttackAnim_SkipToEnd pour une
; attaque).
Func SkillScore_SoundOwner()
    If $g_iSkillScoreContext = $SKS_CTX_STUDENT_ATTACK Then Return $SOUND_OWNER_STUDENT_ATTACK
    If $g_iSkillScoreContext = $SKS_CTX_SCENE Then Return $SOUND_OWNER_SCENE
    Return $SOUND_OWNER_SKILL
EndFunc

; Predicat du $SKS_WAIT_UNTIL des projectiles (« end("projEnd") ») : vrai quand le
; premier projectile lance est arrive -- ou qu'aucun n'est parti (animations
; coupees, emetteur indisponible), plutot que de figer la partition. Le signal est
; consomme : un second « end » attend le projectile suivant.
Func SkillScore_IsProjEnded()
    If $g_fSkillScoreProjEndAtMs < 0 Then Return True
    If $g_fSkillScoreClockMs < $g_fSkillScoreProjEndAtMs Then Return False
    $g_fSkillScoreProjEndAtMs = -1
    Return True
EndFunc

; Arme le signal de fin de vol, sauf si un projectile plus ancien le porte deja :
; c'est le premier arrive qui le leve dans l'original.
Func SkillScore_MarkProjEnd($iFlightMs)
    If $iFlightMs <= 0 Then Return
    Local $fEnd = $g_fSkillScoreClockMs + $iFlightMs
    If $g_fSkillScoreProjEndAtMs >= 0 And $g_fSkillScoreProjEndAtMs <= $fEnd Then Return
    $g_fSkillScoreProjEndAtMs = $fEnd
EndFunc

; Fin commune : t.setAnim() -- James reprend sa pose de repos.
Func SkillScore_OnEndPose($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_SetPose($SKS_POSE_STAND)
EndFunc

; Fin commune : t.pull(0, 0, 300) -- il se redresse pendant qu'il repart.
Func SkillScore_OnEndPull($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_StartTeacherPull(0, 0, $SKS_END_PULL_MS)
EndFunc

; Vrai pendant qu'une partition met en scene le skill en cours d'application.
Func SkillScore_IsPlaying()
    Return $g_bSkillScorePlaying
EndFunc

;--- Deplacements de James --------------------------------------------------

; Resolveur du creneau de deplacement : le point d'arret du $SKS_GOTO en attente
; (sa case, ramenee en pieds), vide sinon. La demande est consommee ici, a
; l'entree du step ; le chemin, c'est l'A* de la grille qui le trace.
Func SkillScore_ResolvePendingMove($iArg1 = 0, $iArg2 = 0)
    Local $aEmpty[0][2]
    If Not $g_bSkillScoreMovePending Then Return $aEmpty
    $g_bSkillScoreMovePending = False
    $g_bSkillScoreMoving = True

    Local $iX = 0, $iY = 0
    If $g_iSkillScoreMoveDest = $SKS_GOTO_CELL Then
        ; t.gotoXY(cx + dx, cy + dy) : une case voisine de celle de James.
        $g_fTeacherCutsceneMoveSpeedMult = 1
        NavClass_GetTeacherCell($iX, $iY)
        $iX += Round($g_fSkillScoreMoveCellDx)
        $iY += Round($g_fSkillScoreMoveCellDy)
    Else
        Local $iSpot = $NAV_SPOT_ACT_SPOT
        Switch $g_iSkillScoreMoveDest
            Case $SKS_GOTO_WAIT_STUDENT
                $iSpot = $NAV_SPOT_WAIT_STUDENT
            Case $SKS_GOTO_BOARD
                $iSpot = $NAV_SPOT_BOARD
        EndSwitch
        $g_fTeacherCutsceneMoveSpeedMult = ($g_fSkillScoreMoveSpeed > 0) ? $g_fSkillScoreMoveSpeed : 1
        If Not NavClass_SpotCell($iSpot, $iX, $iY) Then Return $aEmpty
    EndIf
    Local $fWx = 0, $fWy = 0
    NavClass_TeacherCellFeet($iX, $iY, $fWx, $fWy)
    Local $aPath[1][2] = [[$fWx, $fWy]]
    Return $aPath
EndFunc

; Arrivee du $SKS_GOTO : direction, puis pose apres le delai demande.
Func SkillScore_OnMoveArrived($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bSkillScoreMoving Then Return
    $g_bSkillScoreMoving = False
    If $g_iSkillScoreMoveDir <> $SKS_NONE Then SkillScore_Face($g_iSkillScoreMoveDir)
    If $g_iSkillScoreMovePose = $SKS_NONE Then Return
    If $g_iSkillScoreMovePoseDelayMs <= 0 Then
        SkillScore_SetPose($g_iSkillScoreMovePose)
        Return
    EndIf
    ; La pose part plus tard, comme un « N >> x » : elle est confiee a la file des
    ; retards sous la forme d'un pas synthetique de la partition principale.
    SkillScore_AddLaterPose($g_iSkillScoreMovePose, $g_iSkillScoreMovePoseDelayMs)
EndFunc

; Pose differee apres une arrivee : ajoutee en fin de partition comme un pas POSE,
; derriere son $SKS_END, d'ou la timeline ne l'atteint jamais.
Func SkillScore_AddLaterPose($iPose, $iDelayMs)
    Local $iRow = UBound($g_aSkillScoreSteps)
    ReDim $g_aSkillScoreSteps[$iRow + 1][$SAT_COLS]
    For $c = 0 To $SAT_COLS - 1
        $g_aSkillScoreSteps[$iRow][$c] = 0
    Next
    $g_aSkillScoreSteps[$iRow][$SAT_KIND] = $SKS_POSE
    $g_aSkillScoreSteps[$iRow][$SAT_A1] = $iPose
    SkillScore_AddLater($g_fSkillScoreClockMs + $iDelayMs, 0, $iRow, -1)
EndFunc

; Point ou James se plante pour « Hurler le cours », en pieds : la case de la
; colonne visee sur la rangee d'ACT_SPOT (cf. SkillScore_GetColumnStandCell).
Func SkillScore_GetColumnStandPoint($iTargetStudent, ByRef $iWorldX, ByRef $iWorldY)
    $iWorldX = 0
    $iWorldY = 0
    Local $iX = 0, $iY = 0
    If Not SkillScore_GetColumnStandCell($iTargetStudent, $iX, $iY) Then Return False
    Local $fWx = 0, $fWy = 0
    NavClass_TeacherCellFeet($iX, $iY, $fWx, $fWy)
    $iWorldX = Round($fWx)
    $iWorldY = Round($fWy)
    Return True
EndFunc

; Case de « Hurler le cours » : la colonne de l'eleve, sur la rangee d'ACT_SPOT
; (RHEI - 2). Une case bloquee par le decor ramene sur ACT_SPOT.
Func SkillScore_GetColumnStandCell($iTargetStudent, ByRef $iX, ByRef $iY)
    If Not Scene_IsSchool() Then Return False
    Local $iSeatY = 0
    If Not NavClass_GetStudentSeatCell($iTargetStudent, $iX, $iSeatY) Then Return False
    Local $iActX = 0
    NavClass_SpotCell($NAV_SPOT_ACT_SPOT, $iActX, $iY)
    NavClass_EnsureGrid()
    If NavGrid_IsBlocked($iX, $iY, $NAV_ACTOR_TEACHER) Then $iX = $iActX
    Return True
EndFunc

Func SkillScore_ResolveColumnStand($iArg1 = 0, $iArg2 = 0)
    Local $aPath[0][2]
    Local $iStandX = 0, $iStandY = 0
    If Not SkillScore_GetColumnStandPoint($g_iSkillCastArg1, $iStandX, $iStandY) Then Return $aPath
    ReDim $aPath[1][2]
    $aPath[0][0] = $iStandX
    $aPath[0][1] = $iStandY
    Return $aPath
EndFunc

; Nombre de cases de la vague fx.column(x, 1, teacher.cy - 1, col) : de la case
; devant James (y = cy - 1) jusqu'a la rangee y = 1, au fond de la classe.
Func SkillScore_GetColumnCells($iTargetStudent)
    #forceref $iTargetStudent
    If Not Scene_IsSchool() Then Return 1
    Local $iX = 0, $iY = 0
    NavClass_GetTeacherCell($iX, $iY)
    ; fx.column(x, 1, teacher.cy - 1, col) : de la rangee devant James au fond.
    Local $iCells = $iY - 1
    If $iCells < 1 Then $iCells = 1
    Return $iCells
EndFunc

; Step CALL de « Hurler le cours » : fx.column(x, 1, teacher.cy-1, col), de la
; case devant James jusqu'au fond de la colonne. L'emetteur descend lui-meme de
; $CFG_COLUMN_OFFSET_Y pour trouver le sol, on part donc des pieds remontes d'autant.
Func SkillScore_PlayColumn($iColor = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    ; La vague part de la case devant James (y = teacher.cy - 1), au sol (sans
    ; l'estrade : isoToScreenStatic l'ignore).
    Local $iCx = 0, $iCy = 0
    NavClass_GetTeacherCell($iCx, $iCy)
    Local $iOx = 0, $iOy = 0
    NavClass_GetOrigin($iOx, $iOy)
    Local $fWx = 0, $fWy = 0
    NavGrid_CaseToFeet($iCx, $iCy - 1, $iOx, $iOy, $fWx, $fWy)
    Local $iX = Round($fWx)
    Local $iY = Round($fWy) - $CFG_COLUMN_OFFSET_Y
    Fx_Column(Gfx_WorldToLayerX($iX), Gfx_WorldToLayerY($iY), Int($iColor), SkillScore_GetColumnCells($g_iSkillScoreTarget))
EndFunc

; Case « tout pres » de l'eleve vise (Student.getClosePoint), en pieds de James.
Func SkillScore_GetClosePointFeet($iStudent, ByRef $iStandX, ByRef $iStandY)
    $iStandX = 0
    $iStandY = 0
    If Not Scene_IsSchool() Then Return False
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    Local $iX = 0, $iY = 0
    If Not NavClass_GetClosePoint($iStudent, $iX, $iY) Then Return False
    Local $fWx = 0, $fWy = 0
    NavClass_TeacherCellFeet($iX, $iY, $fWx, $fWy)
    $iStandX = Round($fWx)
    $iStandY = Round($fWy)
    Return True
EndFunc

; Resolveur du step MOVE_RESOLVED de l'approche « tout pres ».
Func SkillScore_ResolveClosePoint($iArg1 = 0, $iArg2 = 0)
    Local $aPath[0][2]
    Local $iStandX = 0, $iStandY = 0
    If Not SkillScore_GetClosePointFeet($g_iSkillCastArg1, $iStandX, $iStandY) Then Return $aPath
    ReDim $aPath[1][2]
    $aPath[0][0] = $iStandX
    $aPath[0][1] = $iStandY
    Return $aPath
EndFunc

;--- Cycle de vie -----------------------------------------------------------

Func SkillScore_EnsureInit()
    If $g_bSkillScoreInit Then Return
    $g_bSkillScoreInit = True
    SatTimeline_Init($g_aSkillScoreTimeline)
EndFunc

; Hook d'occupation du registre : vrai tant que quelque chose bouge encore.
Func SkillScore_IsActive()
    If Not SkillScore_IsDone() Then Return True
    If UBound($g_aSkillScoreBlinks) > 0 Then Return True
    If $g_iSkillScoreTeacherBlinkDur > 0 Then Return True
    If $g_fSkillScoreTeacherHopMs < $g_iSkillScoreTeacherHopDur Then Return True
    If $g_fSkillScoreTeacherTintMs < $g_iSkillScoreTeacherTintDur Then Return True
    If $g_bSkillScoreTrailActive Then Return True
    Return SkillScore_AreMotionsMoving()
EndFunc

; Vrai tant qu'un eleve saute, glisse ou tremble. Un eleve simplement TENU a son
; decalage (s.pull que l'original ne resorbe jamais : Pichenette, Sacrifice) ne
; compte pas : James n'attendrait sinon jamais de pouvoir repartir, et la
; cinematique resterait figee jusqu'a son garde-fou. Ce decalage est rendu a zero
; par la remise a plat de fin de cast (SkillScore_StopRuntime).
Func SkillScore_AreMotionsMoving()
    For $i = 0 To UBound($g_aSkillScoreMotions) - 1
        If $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR] Then Return True
        If $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_DUR] Then Return True
        If $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_DUR] Then Return True
    Next
    Return False
EndFunc

; Hook de reset du registre, appele en fin de cast ET sur un abandon. Une
; partition encore en cours est un abandon : ses sons differes sont annules
; (issue #1132). En fin normale elle est finie depuis longtemps, et les sons
; qu'elle a programmes juste avant partent comme dans l'original.
Func SkillScore_Reset()
    SkillScore_EnsureInit()
    If Not SkillScore_IsDone() Then Sound_CancelPendingSfx($SOUND_OWNER_SKILL)
    SkillScore_StopRuntime()
    $g_iSkillScoreSkillId = -1
    $g_iSkillScoreTarget = -1
    ReDim $g_aSkillScoreAffected[0]
    $g_bSkillScorePlaying = False
    ; Un ecran de deblocage jamais ouvert (cinematique coupee) ne l'est plus.
    $g_iSkillScorePendingPetUnlock = -1
EndFunc

; Hook « teacher » du registre : James est repose a sa place.
Func SkillScore_ResetTeacher()
    $g_fSkillScorePullFromX = 0
    $g_fSkillScorePullFromY = 0
    $g_fSkillScorePullToX = 0
    $g_fSkillScorePullToY = 0
    $g_fSkillScorePullMs = 0
    $g_iSkillScorePullDurMs = 0
    If $g_iSkillScoreTeacherBlinkDur > 0 Then Teacher_SetGlowOverrideColor(0)
    $g_iSkillScoreTeacherBlinkDur = 0
    $g_fSkillScoreTeacherBlinkMs = 0
    $g_fSkillScoreTeacherHopMs = 0
    $g_iSkillScoreTeacherHopDur = 0
    $g_fSkillScoreTeacherHopPeak = 0
    $g_iSkillScoreTeacherTintDur = 0
    $g_fSkillScoreTeacherTintMs = 0
EndFunc

Func SkillScore_ResetForNewCourse()
    SkillScore_Reset()
EndFunc

; Arrete le deroulement de la partition (pas, boucles, retards) sans toucher a
; ce qu'elle a pose sur les personnages.
Func SkillScore_StopTimeline()
    SatTimeline_Stop($g_aSkillScoreTimeline)
    ReDim $g_aSkillScoreSteps[0][$SAT_COLS]
    ReDim $g_aSkillScoreSubs[0]
    ReDim $g_aSkillScoreLater[0][$SKS_LATER_COLS]
    SeqQueue_Clear($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs)
    $g_bSkillScoreEachActive = False
    $g_iSkillScoreEachSub = -1
    $g_fSkillScoreClockMs = 0
    $g_iSkillScoreDeferredIndex = -1
    $g_iSkillScoreStepWaitMs = 0
    $g_sSkillScoreWaitFunc = ""
    $g_bSkillScoreMovePending = False
    $g_bSkillScoreMoving = False
    $g_iSkillScoreProjFlightMs = 0
    $g_fSkillScoreProjEndAtMs = -1
EndFunc

; Arrete tout ce qui joue et rend les eleves a leur pose.
Func SkillScore_StopRuntime()
    SkillScore_StopTimeline()
    $g_bSkillScoreTrailActive = False
    ; Musique attenuee par une partition coupee avant son applySoundState().
    If $g_bSkillScoreMusicDucked Then
        Sound_RestoreMusic()
        $g_bSkillScoreMusicDucked = False
    EndIf
    ReDim $g_aSkillScoreMotions[0][$SKS_MOT_COLS]
    ReDim $g_aSkillScoreAnimPoses[0][$SKS_ANIMPOSE_COLS]
    ReDim $g_aSkillScoreBlinks[0][$SKS_BLINK_COLS]
    $g_bStudentGlowRebuildSuspended = False

    For $i = 0 To UBound($g_aSkillScoreTouched) - 1
        Local $iStudent = Int($g_aSkillScoreTouched[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then SkillScore_ClearStudentPose($iStudent)
    Next
    ReDim $g_aSkillScoreTouched[0]
    StudentExclude_FlushLeaving()
EndFunc

; Hook de mise a jour du registre (bloc « ecole » de Game_Update).
Func SkillScore_Update()
    SkillScore_EnsureInit()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]

    ; Le decalage de James court aussi apres la partition : la fin commune le
    ; resorbe pendant le retour au tableau.
    If $g_fSkillScorePullMs < $g_iSkillScorePullDurMs Then $g_fSkillScorePullMs += $fDeltaMs
    ; Saut et teinte de James, trainee du petard : horloges propres (issue #1136).
    If $g_fSkillScoreTeacherHopMs < $g_iSkillScoreTeacherHopDur Then $g_fSkillScoreTeacherHopMs += $fDeltaMs
    If $g_fSkillScoreTeacherTintMs < $g_iSkillScoreTeacherTintDur Then $g_fSkillScoreTeacherTintMs += $fDeltaMs
    If $g_bSkillScoreTrailActive Then SkillScore_UpdateTrail($fDeltaMs)

    SkillScore_UpdateMotions($fDeltaMs)
    SkillScore_UpdateAnimPoses($fDeltaMs)
    SkillScore_UpdateBlinks($fDeltaMs)

    Local $bRunning = SatTimeline_IsActive($g_aSkillScoreTimeline) Or $g_bSkillScoreEachActive _
            Or UBound($g_aSkillScoreLater) > 0
    If Not $bRunning Then Return

    $g_fSkillScoreClockMs += $fDeltaMs
    SkillScore_UpdateLater()
    If $g_bSkillScoreEachActive Then
        SeqQueue_Update($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs, $fDeltaMs, "SkillScore_ResolveEachEntry")
    EndIf
    SatTimeline_Update($g_aSkillScoreTimeline, $g_aSkillScoreSteps, $fDeltaMs, _
            "SkillScore_EnterStep", "SkillScore_TickStep")
EndFunc

;--- Deroulement ------------------------------------------------------------

Func SkillScore_EnterStep($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillScoreSteps) Then Return
    ; Pas deja confie a la file des retards par le $SKS_AFTER qui le precede.
    If $iIndex = $g_iSkillScoreDeferredIndex Then
        $g_iSkillScoreDeferredIndex = -1
        Return
    EndIf

    Local $iKind = Int($g_aSkillScoreSteps[$iIndex][$SAT_KIND])
    Switch $iKind
        Case $SKS_END
            SatTimeline_Stop($g_aSkillScoreTimeline)

        Case $SKS_AFTER
            If $iIndex + 1 < UBound($g_aSkillScoreSteps) Then
                SkillScore_AddLater($g_fSkillScoreClockMs + Number($g_aSkillScoreSteps[$iIndex][$SAT_A1]), 0, $iIndex + 1, -1)
                $g_iSkillScoreDeferredIndex = $iIndex + 1
            EndIf

        Case $SKS_EACH
            SkillScore_BeginEach(String($g_aSkillScoreSteps[$iIndex][$SAT_A1]), Int($g_aSkillScoreSteps[$iIndex][$SAT_A2]), _
                    Int($g_aSkillScoreSteps[$iIndex][$SAT_A3]))

        Case $SKS_WAIT_UNTIL
            $g_sSkillScoreWaitFunc = String($g_aSkillScoreSteps[$iIndex][$SAT_A1])

        Case Else
            $g_iSkillScoreStepWaitMs = SkillScore_Exec($g_aSkillScoreSteps, $iIndex, -1)
    EndSwitch
EndFunc

Func SkillScore_TickStep($iIndex, $fStepMs)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillScoreSteps) Then Return True
    Local $iKind = Int($g_aSkillScoreSteps[$iIndex][$SAT_KIND])
    If $iKind = $SKS_WAIT Then Return ($fStepMs >= Number($g_aSkillScoreSteps[$iIndex][$SAT_A1]))
    If $iKind = $SKS_WAIT_UNTIL Then Return SkillScore_IsWaitOver($fStepMs, Int($g_aSkillScoreSteps[$iIndex][$SAT_A2]))
    If Int($g_aSkillScoreSteps[$iIndex][$SAT_SYNC]) = 0 Then Return True
    If $iKind = $SKS_EACH Then Return Not $g_bSkillScoreEachActive
    If $iKind = $SKS_GOTO Or $iKind = $SKS_STEP Then Return Not ($g_bSkillScoreMovePending Or $g_bSkillScoreMoving)
    Return ($fStepMs >= $g_iSkillScoreStepWaitMs)
EndFunc

; $SKS_WAIT_UNTIL : le predicat, ou le garde-fou.
Func SkillScore_IsWaitOver($fStepMs, $iTimeoutMs)
    If $iTimeoutMs > 0 And $fStepMs >= $iTimeoutMs Then Return True
    If $g_sSkillScoreWaitFunc = "" Then Return True
    Local $bDone = Call($g_sSkillScoreWaitFunc)
    If @error Then Return True
    Return ($bDone ? True : False)
EndFunc

; Joue un pas instantanement et rend la duree qu'un pas synchrone doit attendre
; (0 = aucune). $iEachStudent est l'eleve du tour dans une sous-partition, -1
; dans la partition principale. Les verbes de structure (AFTER, EACH, END, WAIT,
; WAIT_UNTIL) sont traites par leurs appelants.
Func SkillScore_Exec(ByRef $aSteps, $iIndex, $iEachStudent)
    Local $iKind = Int($aSteps[$iIndex][$SAT_KIND])
    Local $v1 = $aSteps[$iIndex][$SAT_A1]
    Local $v2 = $aSteps[$iIndex][$SAT_A2]
    Local $v3 = $aSteps[$iIndex][$SAT_A3]
    Local $v4 = $aSteps[$iIndex][$SAT_A4]
    Local $v5 = $aSteps[$iIndex][$SAT_A5]

    Switch $iKind
        Case $SKS_RESOLVE
            SkillScore_EnsureResolved()

        Case $SKS_CALL
            Call(String($v1), $v2, $v3, $v4, $iEachStudent)

        Case $SKS_FX
            SkillScore_PlayFx(String($v1), Int($v2), String($v3), Int($v4), (Int($v5) <> 0), $iEachStudent, "")

        Case $SKS_FX_XY
            SkillScore_PlayFx(String($v1), Int($v2), String($v5), Int($v4), False, $iEachStudent, String($v3))

        Case $SKS_BEAM
            Return SkillScore_PlayBeam(String($v1), Int($v2), Int($v3), Int($v4), String($v5), $iEachStudent)

        Case $SKS_PROJ
            Return SkillScore_PlayProjectile(Int($v1), String($v2), Number($v3))

        Case $SKS_FLASH
            Gfx_PlayScreen($TCS_GFX_FLASH_BANG, -1, Number($v1), Number($v2))

        Case $SKS_SHAKE
            If Not Anim_IsMuted() Then
                TeacherCutscene_StartScreenShake(0, SkillScoreUnits_ShakePx(Number($v1)), Int($v2))
            EndIf
            Return Int($v2)

        Case $SKS_CROSSFADE
            If Not Anim_IsMuted() Then TeacherCutscene_StartCrossFade(Int($v3), Int($v1), Int($v2))

        Case $SKS_SYMBOLS
            SkillScore_PlaySymbols(Int($v1), String($v2), Int($v3), String($v4), (Int($v5) <> 0), $iEachStudent)

        Case $SKS_WORDS
            SkillScore_PlayWords(Int($v1), String($v2), Int($v3), Number($v4), $iEachStudent)

        Case $SKS_POSE
            SkillScore_SetPose(Int($v1))

        Case $SKS_FACE
            SkillScore_Face(Int($v1))

        Case $SKS_PULL
            SkillScore_StartTeacherPull(Number($v1), Number($v2), Int($v3))
            Return Int($v3)

        Case $SKS_GOTO
            $g_iSkillScoreMoveDest = Int($v1)
            $g_fSkillScoreMoveSpeed = Number($v2)
            $g_iSkillScoreMoveDir = Int($v3)
            $g_iSkillScoreMovePose = Int($v4)
            $g_iSkillScoreMovePoseDelayMs = Int($v5)
            $g_bSkillScoreMovePending = True

        Case $SKS_TELEPORT
            ; L'original compte depuis la case de James, au tableau : il n'en a pas
            ; bouge. Le notre est sur ACT_SPOT, on repart donc du tableau.
            $g_tScene[$SCENE_PROF_X] = NavClass_SpotFeetX($NAV_SPOT_BOARD) _
                    + SkillHop_RoundSigned(SkillScoreUnits_CaseToWorldX(Number($v1), Number($v2)))
            $g_tScene[$SCENE_PROF_Y] = NavClass_SpotFeetY($NAV_SPOT_BOARD) _
                    + SkillHop_RoundSigned(SkillScoreUnits_CaseToWorldY(Number($v1), Number($v2)))

        Case $SKS_SAY
            Return SkillScore_Say(String($v1), Int($v2), String($v3), String($v4), Int($v5))

        Case $SKS_STEP
            $g_iSkillScoreMoveDest = $SKS_GOTO_CELL
            $g_fSkillScoreMoveCellDx = Number($v1)
            $g_fSkillScoreMoveCellDy = Number($v2)
            $g_fSkillScoreMoveSpeed = 1
            $g_iSkillScoreMoveDir = $SKS_NONE
            $g_iSkillScoreMovePose = $SKS_NONE
            $g_iSkillScoreMovePoseDelayMs = 0
            $g_bSkillScoreMovePending = True

        Case $SKS_EVENT
            SkillScore_ShowEvent(String($v1), Int($v2), (Int($v3) <> 0), Int($v4))

        Case $SKS_BLINK
            SkillScore_StartBlink(SkillScore_ResolveWho(Int($v1), $iEachStudent), Int($v2), Int($v3), Int($v4))

        Case $SKS_SFX
            Local $fVolume = Number($v2)
            If $fVolume <= 0 Then $fVolume = 1
            If Int($v4) > 0 Then
                Sound_PlaySfxAfter(String($v1), Int($v4), $fVolume, Number($v3), SkillScore_SoundOwner())
            Else
                Sound_PlaySfxEx(String($v1), $fVolume, Number($v3))
            EndIf

        Case $SKS_SFX_STOP
            Sound_StopSfx(String($v1))

        Case $SKS_SFX_FADE
            Sound_FadeSfx(String($v1), Number($v2), Int($v3))

        Case $SKS_SFX_LOOP
            Local $fLoopVolume = Number($v3)
            If $fLoopVolume <= 0 Then $fLoopVolume = 1
            Sound_PlaySfxLoopCount(String($v1), Int($v2), $fLoopVolume)
            If Int($v5) > 0 Then Sound_FadeSfx(String($v1), Number($v4), Int($v5))

        Case $SKS_SFX_PAN
            Sound_PanSfx(String($v1), Number($v2), Int($v3))

        Case $SKS_JUMP
            Local $iJumper = SkillScore_ResolveWho(Int($v1), $iEachStudent)
            SkillScore_StartJump($iJumper, Number($v2))
            Return SkillScoreUnits_JumpMs(Number($v2))

        Case $SKS_SPOSE
            SkillScore_SetStudentPose(SkillScore_ResolveWho(Int($v1), $iEachStudent), Int($v2))

        Case $SKS_SPOSE_CLEAR
            Local $iCleared = SkillScore_ResolveWho(Int($v1), $iEachStudent)
            If SkillScore_IsStudent($iCleared) Then SkillScore_ClearStudentPose($iCleared)

        Case $SKS_LOOK
            SkillScore_Look(SkillScore_ResolveWho(Int($v1), $iEachStudent), Number($v2), Number($v3))

        Case $SKS_OFFSET
            SkillScore_StartStudentPull(SkillScore_ResolveWho(Int($v1), $iEachStudent), Number($v2), Number($v3), Int($v4))
            Return Int($v4)

        Case $SKS_SSAY
            SkillScore_StudentSay(SkillScore_ResolveWho(Int($v1), $iEachStudent), String($v2), Int($v3))

        Case $SKS_SSHAKE
            SkillScore_StartStudentShake(SkillScore_ResolveWho(Int($v1), $iEachStudent), Number($v2), Int($v3), (Int($v4) <> 0))

        Case $SKS_SPROJ
            Return SkillScore_PlayStudentProjectile(SkillScore_ResolveWho(Int($v1), $iEachStudent), _
                    SkillScore_ResolveWho(Int($v2), $iEachStudent), Int($v3), String($v4), $iEachStudent)

        Case $SKS_TEINT
            Return SkillScore_StartTeint(SkillScore_ResolveWho(Int($v1), $iEachStudent), Int($v2), Number($v3), Int($v4))

        Case $SKS_TJUMP
            Return SkillScore_StartTeacherJump(Number($v1))

        Case $SKS_POP
            Return SkillScore_Pop(SkillScore_ResolveWho(Int($v1), $iEachStudent), String($v2), Int($v3), Int($v4))

        Case $SKS_POP_TEXT
            Return SkillScore_PopText(SkillScore_ResolveWho(Int($v1), $iEachStudent), String($v2), Int($v3), Int($v4), Number($v5))

        Case $SKS_WORD
            SkillScore_PlayWord(Int($v1), String($v2), Int($v3), Number($v4), $iEachStudent, (Int($v5) <> 0))

        Case $SKS_WORD_EVENT
            SkillScore_PlayWordEvent(Int($v1), String($v2), Int($v3), $iEachStudent)

        Case $SKS_MUSIC_DUCK
            Sound_DuckMusic(Number($v1))
            $g_bSkillScoreMusicDucked = True

        Case $SKS_MUSIC_RESTORE
            Sound_RestoreMusic()
            $g_bSkillScoreMusicDucked = False

        Case $SKS_VEIL
            If $g_bGfxReady And Not Anim_IsMuted() Then Fx_ColorVeil(Int($v1), Number($v2), Number($v3))

        Case $SKS_SPLASH
            If Not Anim_IsMuted() Then TeacherCutscene_ShowSplash(L10n_Get(String($v1)), Int($v4), Int($v2), Int($v3), Int($v5))
    EndSwitch
    Return 0
EndFunc

;--- Eleves touches ($SKS_EACH) ---------------------------------------------

; Les eleves touches, dans l'ordre ou le pipeline de degats les servira : la
; portee vient du target_type du skill (Skills_ResolveSelectedTargets), l'ordre
; de Skills_OrderSequencedTargets (la cible d'abord). Le « Changement de place »
; est un lancer en PAIRE : ses eleves sont ceux des deux places, et les places
; sont relevees ici, avant que l'echange ne les ecrase.
Func SkillScore_ResolveAffected($iSkillId, $iTarget)
    ReDim $g_aSkillScoreAffected[0]
    For $i = 0 To 1
        $g_aSkillScoreSeats[$i][2] = False
    Next

    If $g_iSkillCastKind = $SKILL_CAST_KIND_PAIR Or $g_iSkillCastKind = $SKILL_CAST_KIND_PAIR_TABLE Then
        Local $aPair[0]
        SkillScore_AddSeatStudent($aPair, 0, Int($g_iSkillCastArg1))
        If $g_iSkillCastKind = $SKILL_CAST_KIND_PAIR Then
            SkillScore_AddSeatStudent($aPair, 1, Int($g_iSkillCastArg2))
        ElseIf $g_iSkillCastArg2 >= 0 And $g_iSkillCastArg2 < UBound($g_aTables) Then
            $g_aSkillScoreSeats[1][0] = Int($g_aTables[$g_iSkillCastArg2][$TABLE_ROW])
            $g_aSkillScoreSeats[1][1] = Int($g_aTables[$g_iSkillCastArg2][$TABLE_COL])
            $g_aSkillScoreSeats[1][2] = True
        EndIf
        $g_aSkillScoreAffected = $aPair
        Return
    EndIf

    Local $aStudents[0]
    If Not Skills_ResolveSelectedTargets($iSkillId, $iTarget, $aStudents) Then Return
    If UBound($aStudents) = 0 Then Return
    Skills_OrderSequencedTargets($iSkillId, $iTarget, $aStudents)
    $g_aSkillScoreAffected = $aStudents
EndFunc

Func SkillScore_AddSeatStudent(ByRef $aList, $iSeat, $iStudent)
    If Not SkillScore_IsStudent($iStudent) Then Return
    $g_aSkillScoreSeats[$iSeat][0] = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    $g_aSkillScoreSeats[$iSeat][1] = Int($g_aStudents[$iStudent][$STUDENT_COL])
    $g_aSkillScoreSeats[$iSeat][2] = True
    Local $iRow = UBound($aList)
    ReDim $aList[$iRow + 1]
    $aList[$iRow] = $iStudent
EndFunc

; Nombre d'eleves touches : les partitions dont le texte en depend (« Changement
; de place » : un ou deux eleves) le lisent a leur construction.
Func SkillScore_GetAffectedCount()
    Return UBound($g_aSkillScoreAffected)
EndFunc

; Arme la file des eleves : le premier tout de suite, les suivants $iGapMs apres
; le precedent, puis une derniere entree $iGapMs apres le dernier eleve -- la
; boucle de l'original attend aussi apres son dernier tour.
Func SkillScore_BeginEach($sBuilder, $iGapMs, $iScope)
    SeqQueue_Clear($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs)
    $g_bSkillScoreEachActive = False

    Local $aSub = Call($sBuilder, $g_iSkillScoreSkillId, $g_iSkillScoreTarget)
    If @error Or Not IsArray($aSub) Then Return
    Local $iSub = UBound($g_aSkillScoreSubs)
    ReDim $g_aSkillScoreSubs[$iSub + 1]
    $g_aSkillScoreSubs[$iSub] = $aSub
    $g_iSkillScoreEachSub = $iSub

    Local $aStudents = $g_aSkillScoreAffected
    If $iScope = $SKS_EACH_CLASS Then $aStudents = SkillScore_GetClassStudents()
    If $iScope = $SKS_EACH_CLASS_OTHERS Then $aStudents = SkillScore_GetClassStudents($g_iSkillScoreTarget)

    Local $iCount = 0
    For $i = 0 To UBound($aStudents) - 1
        Local $iStudent = Int($aStudents[$i])
        If Not SkillScore_IsStudent($iStudent) Then ContinueLoop
        SeqQueue_Enqueue($g_aSkillScoreEachQueue, $SKS_EACH_KIND_STUDENT, $iStudent, ($iCount = 0 ? 0 : $iGapMs), 0)
        $iCount += 1
    Next
    If $iCount = 0 Then Return

    SeqQueue_Enqueue($g_aSkillScoreEachQueue, $SKS_EACH_KIND_DONE, -1, $iGapMs, 0)
    $g_bSkillScoreEachActive = True
    ; Le premier eleve part dans la frame du pas, comme dans l'original.
    SeqQueue_Update($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs, 0, "SkillScore_ResolveEachEntry")
EndFunc

; « for(s in students) » : toute la classe presente, assise, dans l'ordre des
; places -- eleves battus compris, l'original n'en ecarte aucun. $iExcept : un
; eleve a laisser de cote (« if( s2!=s ) » de « Bruit strident »).
Func SkillScore_GetClassStudents($iExcept = -1)
    Local $aStudents[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iExcept Then ContinueLoop
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then ContinueLoop
        Local $iRow = UBound($aStudents)
        ReDim $aStudents[$iRow + 1]
        $aStudents[$iRow] = $i
    Next
    Return $aStudents
EndFunc

; Resolution d'une entree de la file (signature de SeqQueue_Update).
Func SkillScore_ResolveEachEntry($iKind, $vPayload, $iStudent, $iTwinoid = 0, $iDuration = -2, _
        $iSourceEtat = -1, $sStat = "", $sOperator = "")
    If $iKind = $SKS_EACH_KIND_DONE Then
        $g_bSkillScoreEachActive = False
        Return
    EndIf
    SkillScore_RunSubScore($g_iSkillScoreEachSub, $iStudent)
EndFunc

; Joue une sous-partition pour un eleve : pas instantanes, et $SKS_AFTER qui
; confie le pas suivant a la file des retards.
Func SkillScore_RunSubScore($iSub, $iStudent)
    If $iSub < 0 Or $iSub >= UBound($g_aSkillScoreSubs) Then Return
    Local $aSub = $g_aSkillScoreSubs[$iSub]
    Local $i = 0
    While $i < UBound($aSub)
        Local $iKind = Int($aSub[$i][$SAT_KIND])
        If $iKind = $SKS_END Then ExitLoop
        If $iKind = $SKS_AFTER Then
            If $i + 1 < UBound($aSub) Then
                SkillScore_AddLater($g_fSkillScoreClockMs + Number($aSub[$i][$SAT_A1]), $iSub + 1, $i + 1, $iStudent)
            EndIf
            $i += 2
            ContinueLoop
        EndIf
        SkillScore_Exec($aSub, $i, $iStudent)
        $i += 1
    WEnd
EndFunc

;--- Retards ($SKS_AFTER) ---------------------------------------------------

Func SkillScore_AddLater($fDueMs, $iSub, $iIndex, $iStudent)
    Local $iRow = UBound($g_aSkillScoreLater)
    ReDim $g_aSkillScoreLater[$iRow + 1][$SKS_LATER_COLS]
    $g_aSkillScoreLater[$iRow][$SKS_LATER_DUE] = $fDueMs
    $g_aSkillScoreLater[$iRow][$SKS_LATER_SUB] = $iSub
    $g_aSkillScoreLater[$iRow][$SKS_LATER_INDEX] = $iIndex
    $g_aSkillScoreLater[$iRow][$SKS_LATER_STUDENT] = $iStudent
EndFunc

; Joue les retards echus. Chaque entree est retiree AVANT d'etre jouee.
Func SkillScore_UpdateLater()
    Local $i = 0
    While $i < UBound($g_aSkillScoreLater)
        If $g_fSkillScoreClockMs < $g_aSkillScoreLater[$i][$SKS_LATER_DUE] Then
            $i += 1
            ContinueLoop
        EndIf

        Local $iSub = Int($g_aSkillScoreLater[$i][$SKS_LATER_SUB])
        Local $iIndex = Int($g_aSkillScoreLater[$i][$SKS_LATER_INDEX])
        Local $iStudent = Int($g_aSkillScoreLater[$i][$SKS_LATER_STUDENT])
        SkillScore_RemoveLater($i)

        If $iSub > 0 Then
            If $iSub - 1 < UBound($g_aSkillScoreSubs) Then
                Local $aSub = $g_aSkillScoreSubs[$iSub - 1]
                If $iIndex < UBound($aSub) Then SkillScore_Exec($aSub, $iIndex, $iStudent)
            EndIf
        Else
            If $iIndex < UBound($g_aSkillScoreSteps) Then SkillScore_Exec($g_aSkillScoreSteps, $iIndex, -1)
        EndIf
    WEnd
EndFunc

Func SkillScore_RemoveLater($iRow)
    Local $iCount = UBound($g_aSkillScoreLater)
    For $r = $iRow + 1 To $iCount - 1
        For $c = 0 To $SKS_LATER_COLS - 1
            $g_aSkillScoreLater[$r - 1][$c] = $g_aSkillScoreLater[$r][$c]
        Next
    Next
    ReDim $g_aSkillScoreLater[$iCount - 1][$SKS_LATER_COLS]
EndFunc

;--- James ------------------------------------------------------------------

; Clip de la pose nommee dans la vue courante, la pose de repos s'il n'existe pas.
Func SkillScore_ResolvePoseClip($iPose, $bBack)
    Local $iClip = $SKS_NO_CLIP
    If $iPose >= 0 And $iPose < $SKS_TA_COUNT Then $iClip = $SKS_TA_CLIPS[$iPose][($bBack ? 0 : 1)]
    If $iClip <> $SKS_NO_CLIP Then Return $iClip
    ; James en pyjama chez lui (issue #1138, boisson) : son repos est en pyjama.
    If $g_bHomePyjama And Scene_IsHome() Then Return $bBack ? $JAMES_ANIM_BACK_STAND_PIJ : $JAMES_ANIM_FRONT_STAND_PIJ
    Return $bBack ? $JAMES_ANIM_BACK_STAND : $JAMES_ANIM_FRONT_STAND
EndFunc

; t.setAnim(TA_*) : le clip repart du debut meme s'il etait deja pose, avec les
; durees de l'original (#1141).
Func SkillScore_SetPose($iPose)
    $g_iSkillScorePose = $iPose
    Local $iClip = SkillScore_ResolvePoseClip($iPose, $g_bSkillScoreBack)
    If Not JamesClip_IsValid($iClip) Then Return

    $g_bTeacherCutsceneAnimFrozen = False
    $g_iTeacherCutsceneAnimFrameMs = 0
    Teacher_SetAnimation($iClip)
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    $g_iSkillScoreAppliedClip = $iClip
EndFunc

; t.setDir(d) : vue et miroir, puis la pose courante reprise dans la nouvelle vue
; (updateMC de l'original : mc._sub.gotoAndStop(libelle)). Tant que la vue garde
; le meme clip -- de face en dir 1 comme en dir 2, de dos en dir 0 comme en
; dir 3 --, le clip reste la ou il en est et seul le miroir change : James qui se
; tourne au telephone ne recompose pas son numero. Il ne repart du debut que si
; la vue, donc le clip, change.
Func SkillScore_Face($iDir)
    Local $bFlip = False
    If $iDir = $SKS_DIR_TARGET Then
        $g_bSkillScoreBack = True
        $bFlip = (SkillCast_ShouldFlipTowardStudent($g_iSkillScoreTarget) <> 0)
    Else
        $g_bSkillScoreBack = SkillScoreUnits_DirIsBack($iDir)
        $bFlip = SkillScoreUnits_DirIsFlipped($iDir)
    EndIf
    $g_tScene[$SCENE_PROF_FLIP_X] = $bFlip
    $g_tScene[$SCENE_PROF_FACING_BACK] = $g_bSkillScoreBack
    If SkillScore_IsPoseClipPlaying(SkillScore_ResolvePoseClip($g_iSkillScorePose, $g_bSkillScoreBack)) Then Return
    SkillScore_SetPose($g_iSkillScorePose)
EndFunc

; Le clip $iClip est-il celui que la partition a pose, toujours a l'ecran et pas
; fige par un step de cinematique ?
Func SkillScore_IsPoseClipPlaying($iClip)
    If $iClip = $SKS_NO_CLIP Or $iClip <> $g_iSkillScoreAppliedClip Then Return False
    If Int($g_tScene[$SCENE_PROF_ANIM]) <> $iClip Then Return False
    Return Not $g_bTeacherCutsceneAnimFrozen
EndFunc

; Direction de l'original que montre James (airWave(t, t.getDir())).
Func SkillScore_GetCurrentDir()
    Return SkillScoreUnits_DirFromView($g_bSkillScoreBack, ($g_tScene[$SCENE_PROF_FLIP_X] ? True : False))
EndFunc

; t.pull(dx, dy, ms) : interpolation du decalage affiche vers sa cible.
Func SkillScore_StartTeacherPull($fDxCase, $fDyCase, $iMs)
    Local $fCurX = 0, $fCurY = 0
    SkillScore_GetTeacherPullWorld($fCurX, $fCurY)
    $g_fSkillScorePullFromX = $fCurX
    $g_fSkillScorePullFromY = $fCurY
    $g_fSkillScorePullToX = SkillScoreUnits_CaseToWorldX($fDxCase, $fDyCase)
    $g_fSkillScorePullToY = SkillScoreUnits_CaseToWorldY($fDxCase, $fDyCase)
    $g_fSkillScorePullMs = 0
    $g_iSkillScorePullDurMs = ($iMs > 0) ? $iMs : 0
EndFunc

; Decalage courant de James, en unites MONDE (flottants).
Func SkillScore_GetTeacherPullWorld(ByRef $fX, ByRef $fY)
    Local $fP = 1
    If $g_iSkillScorePullDurMs > 0 Then $fP = SkillScoreUnits_BurnIn($g_fSkillScorePullMs / $g_iSkillScorePullDurMs)
    $fX = $g_fSkillScorePullFromX + ($g_fSkillScorePullToX - $g_fSkillScorePullFromX) * $fP
    $fY = $g_fSkillScorePullFromY + ($g_fSkillScorePullToY - $g_fSkillScorePullFromY) * $fP
EndFunc

; Decalage de rendu de James, en pixels MONDE (l'appelant l'echelonne). Filet :
; il ne survit pas a la cinematique qui l'a arme.
Func SkillScore_GetTeacherRenderOffset(ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    ; Saut de James (teacher.jump, issue #1136) : il ne demande aucune
    ; cinematique, une attaque d'eleve le fait sauter a sa place.
    If $g_iSkillScoreTeacherHopDur > 0 And $g_fSkillScoreTeacherHopMs < $g_iSkillScoreTeacherHopDur Then
        $iDy = SkillHop_OffsetY($g_fSkillScoreTeacherHopMs / $g_iSkillScoreTeacherHopDur, $g_fSkillScoreTeacherHopPeak, 1)
    EndIf
    If TeacherCutscene_IsActive() Then
        Local $fX = 0, $fY = 0
        SkillScore_GetTeacherPullWorld($fX, $fY)
        $iDx += SkillHop_RoundSigned($fX)
        $iDy += SkillHop_RoundSigned($fY)
    EndIf
    Return ($iDx <> 0 Or $iDy <> 0)
EndFunc

; teacher.jump(n) : la courbe du saut des eleves (Iso.jump). Rend sa duree.
Func SkillScore_StartTeacherJump($fPower)
    ; Comme dans l'original, James deja en l'air ne repart pas.
    If $g_fSkillScoreTeacherHopMs < $g_iSkillScoreTeacherHopDur Then Return 0
    $g_iSkillScoreTeacherHopDur = SkillScoreUnits_JumpMs($fPower)
    $g_fSkillScoreTeacherHopPeak = SkillScoreUnits_JumpPeak($fPower)
    $g_fSkillScoreTeacherHopMs = 0
    Return $g_iSkillScoreTeacherHopDur
EndFunc

; Teinte de James a cette frame : vrai, avec la couleur et la part de couleur
; melee au sprite (fx.teint : ratio x sin(t x 3.14)), tant qu'elle se voit.
Func SkillScore_GetTeacherTint(ByRef $iRgb, ByRef $fFactor)
    $iRgb = 0
    $fFactor = 0
    If $g_iSkillScoreTeacherTintDur <= 0 Or $g_fSkillScoreTeacherTintMs >= $g_iSkillScoreTeacherTintDur Then Return False
    $fFactor = SkillScoreUnits_TeintFactor($g_fSkillScoreTeacherTintRatio, _
            $g_fSkillScoreTeacherTintMs / $g_iSkillScoreTeacherTintDur)
    If $fFactor <= 0 Then Return False
    $iRgb = $g_iSkillScoreTeacherTintRgb
    Return True
EndFunc

; fx.teint(iso, col, ratio, ms). Eleve : la teinte de tete du jeu, sa montee
; calee sur le pic de l'original. James : colorisation de tout le sprite. Rend la
; duree.
Func SkillScore_StartTeint($iWho, $iRgb, $fRatio, $iMs)
    If $iMs <= 0 Then Return 0
    If Anim_IsMuted() Then Return 0
    If $iWho = $SKS_WHO_TEACHER Then
        $g_iSkillScoreTeacherTintRgb = $iRgb
        $g_fSkillScoreTeacherTintRatio = $fRatio
        $g_iSkillScoreTeacherTintDur = $iMs
        $g_fSkillScoreTeacherTintMs = 0
        Return $iMs
    EndIf
    If Not SkillScore_IsStudent($iWho) Then Return 0
    Local $iInMs = Int($iMs * SkillScoreUnits_TeintPeakT() + 0.5)
    StateFx_BeginHeadTint($iWho, $iRgb, $iInMs, $iMs - $iInMs)
    Return $iMs
EndFunc

; Tete de James en coordonnees MONDE, decalage compris : getHead() de
; l'original lit la position affichee du sprite.
Func SkillScore_GetTeacherHead(ByRef $iX, ByRef $iY)
    Teacher_GetHeadAnchorWorldPoint($iX, $iY)
    Local $iDx = 0, $iDy = 0
    SkillScore_GetTeacherRenderOffset($iDx, $iDy)
    $iX += $iDx
    $iY += $iDy
EndFunc

; Une bulle de James. $sOtherPlaceholder nomme le second eleve touche (les deux
; prenoms du « Changement de place »).
Func SkillScore_Say($sKey, $iMs, $sPlaceholder, $sOtherPlaceholder = "", $iBgRgb = 0)
    If $sKey = "" Then
        ; t.say() : la bulle s'efface, sans fondu.
        $g_sTeacherCutsceneSayText = ""
        $g_hTeacherCutsceneSayTimer = 0
        SpeechBubble_Kill("teacher")
        Return 0
    EndIf

    Local $sLine = ""
    If $sPlaceholder <> "" And $sOtherPlaceholder <> "" Then
        Local $iOther = -1
        If UBound($g_aSkillScoreAffected) > 1 Then $iOther = Int($g_aSkillScoreAffected[1])
        Local $mNames[]
        $mNames[$sPlaceholder] = SkillAnim_GetTargetName($g_iSkillScoreTarget)
        $mNames[$sOtherPlaceholder] = SkillAnim_GetTargetName($iOther)
        $sLine = L10n_Get($sKey, $mNames)
    ElseIf $sPlaceholder <> "" Then
        $sLine = L10n_Get($sKey, __L10n_P($sPlaceholder, SkillAnim_GetTargetName($g_iSkillScoreTarget)))
    Else
        $sLine = L10n_Get($sKey)
    EndIf
    If $sLine = "" Then Return 0
    If $iMs <= 0 Then $iMs = TeacherCutscene_SayDurationMs($sLine)
    If Not Anim_IsMuted() Then
        TeacherCutscene_ShowSayBubble($sLine, $iMs)
        ; t.say(str, bg) : le texte contraste avec ce fond (BubbleStyle_TextRgb).
        If $iBgRgb > 0 Then $g_iTeacherCutsceneSayBgColor = BitOR(0xFF000000, $iBgRgb)
    EndIf
    Return $iMs
EndFunc

; t.event(str) : bulle d'evenement, fond bleu et texte blanc.
Func SkillScore_ShowEvent($sKey, $iMs, $bLiteral = False, $iBgRgb = 0)
    If Anim_IsMuted() Then Return
    Local $sLine = $bLiteral ? $sKey : L10n_Get($sKey)
    If $sLine = "" Then Return
    ; Iso.event : 1200 ms + 50 par caractere (issue #1291).
    If $iMs <= 0 Then $iMs = BubbleRules_EventMs($sLine)
    ; Pas une parole : reste lisible sous le casque du templier (#1154).
    TeacherCutscene_ShowSayBubble($sLine, $iMs, True)
    ; t.event(str, col) : un fond de l'appelant (le cadeau de l'eleve recu, #1187),
    ; sinon 0x219EE2 ; borne a la valeur 0,5 au dessin (BubbleStyle_BgRgb).
    If $iBgRgb > 0 Then $g_iTeacherCutsceneSayBgColor = BitOR(0xFF000000, $iBgRgb)
EndFunc

;--- Points et effets -------------------------------------------------------

; Le point que lit l'emetteur de l'original sur le personnage qu'on lui passe.
Func SkillScore_FxPointKind($sName)
    Switch $sName
        ; fx.done lit iso.getHead(), iso.sprite et iso.getFeet() : Fx_Done recoit le
        ; sprite nu et en derive les deux autres (+12, +24).
        Case $TCS_GFX_AIRWAVE, $TCS_GFX_CHARGE_GROUND, $TCS_GFX_SHINE, $TCS_GFX_SMOKE, $TCS_GFX_GROUND_SMOKE, _
                $TCS_GFX_DONE
            Return $SKS_PT_SPRITE
        Case $TCS_GFX_CHARGE, $TCS_GFX_SMOKE_BOMB
            Return $SKS_PT_BODY
        Case $TCS_GFX_SMOKE_NOVA, $TCS_GFX_PAPERS
            Return $SKS_PT_FEET
    EndSwitch
    Return $SKS_PT_HEAD
EndFunc

; Point MONDE d'un personnage. False quand il ne designe rien (pas de cible, place
; inconnue).
;   James : la tete et les pieds du jeu, decalage compris ; le sprite nu 24 unites
;   au-dessus des pieds, le centre a mi-chemin de la tete et des pieds.
;   Eleve : la tete du jeu (Gfx_GetStudentAnchorWorldPoint), decalage compris ;
;   les autres points a l'ecart de l'original (headY = 12).
;   Place : l'eleve qu'on y verrait assis.
Func SkillScore_GetWhoPoint($iWho, $iKind, $iEachStudent, ByRef $iX, ByRef $iY)
    If $iWho = $SKS_WHO_TEACHER Then
        Local $iHeadX = 0, $iHeadY = 0
        SkillScore_GetTeacherHead($iHeadX, $iHeadY)
        Local $iDx = 0, $iDy = 0
        SkillScore_GetTeacherRenderOffset($iDx, $iDy)
        Local $iFeetX = Int($g_tScene[$SCENE_PROF_X]) + $iDx
        Local $iFeetY = Int($g_tScene[$SCENE_PROF_Y]) + $iDy
        Switch $iKind
            Case $SKS_PT_HEAD
                $iX = $iHeadX
                $iY = $iHeadY
            Case $SKS_PT_SPRITE
                $iX = $iFeetX
                $iY = $iFeetY - $SKS_ORIG_FEET_BELOW_SPRITE
            Case $SKS_PT_BODY
                $iX = Int(($iHeadX + $iFeetX) / 2)
                $iY = Int(($iHeadY + $iFeetY) / 2)
            Case Else
                $iX = $iFeetX
                $iY = $iFeetY
        EndSwitch
        Return True
    EndIf

    ; L'assistant etranger et l'assistant de cours : leur tete (haut du sprite),
    ; leurs pieds.
    If $iWho = $SKS_WHO_ASSISTANT Or $iWho = $SKS_WHO_HELPER Then
        Local $iAssistFeetX = 0, $iAssistFeetY = 0, $iAssistHeight = 0
        If $iWho = $SKS_WHO_HELPER Then
            If Not AssistVisual_GetDisplayFeet($iAssistFeetX, $iAssistFeetY, $iAssistHeight) Then Return False
        ElseIf Not ForeignAssistant_GetDisplayFeet($iAssistFeetX, $iAssistFeetY, $iAssistHeight) Then
            Return False
        EndIf
        $iX = $iAssistFeetX
        Switch $iKind
            Case $SKS_PT_HEAD
                $iY = $iAssistFeetY - $iAssistHeight + $SKS_ORIG_STUDENT_HEAD_Y
            Case $SKS_PT_SPRITE
                $iY = $iAssistFeetY - $iAssistHeight
            Case $SKS_PT_BODY
                $iY = $iAssistFeetY - Int($iAssistHeight / 2)
            Case Else
                $iY = $iAssistFeetY
        EndSwitch
        Return True
    EndIf

    Local $iBaseX = 0, $iBaseY = 0
    If $iWho = $SKS_WHO_SEAT_A Or $iWho = $SKS_WHO_SEAT_B Then
        Local $iSeat = ($iWho = $SKS_WHO_SEAT_A) ? 0 : 1
        If Not $g_aSkillScoreSeats[$iSeat][2] Then Return False
        If Not Scene_GetSeatAnchor($g_aSkillScoreSeats[$iSeat][0], $g_aSkillScoreSeats[$iSeat][1], $iBaseX, $iBaseY) Then Return False
        $iBaseX += $STUDENT_COMPOSITE_LEFT + $GFX_STUDENT_ANCHOR_OFFSET_X + Int($STUDENT_COMPOSITE_WIDTH / 2)
        $iBaseY += $STUDENT_COMPOSITE_TOP + $GFX_STUDENT_ANCHOR_OFFSET_Y
    Else
        Local $iStudent = SkillScore_ResolveWho($iWho, $iEachStudent)
        If Not Gfx_GetStudentAnchorWorldPoint($iStudent, $iBaseX, $iBaseY) Then Return False
        Local $fPullX = 0, $fPullY = 0
        SkillScore_GetStudentPullWorld($iStudent, $fPullX, $fPullY)
        $iBaseX += SkillHop_RoundSigned($fPullX)
        $iBaseY += SkillHop_RoundSigned($fPullY)
    EndIf

    $iX = $iBaseX
    Switch $iKind
        Case $SKS_PT_HEAD
            $iY = $iBaseY
        Case $SKS_PT_SPRITE
            $iY = $iBaseY - $SKS_ORIG_STUDENT_HEAD_Y
        Case $SKS_PT_BODY
            $iY = $iBaseY + Int(($SKS_ORIG_FEET_BELOW_SPRITE - $SKS_ORIG_STUDENT_HEAD_Y) / 2)
        Case Else
            $iY = $iBaseY + ($SKS_ORIG_FEET_BELOW_SPRITE - $SKS_ORIG_STUDENT_HEAD_Y)
    EndSwitch
    Return True
EndFunc

; Decoupe une chaine d'arguments "a,b,c" en nombres ; un argument absent vaut son
; defaut.
Func SkillScore_Arg(ByRef $aArgs, $iIndex, $fDefault)
    If $iIndex >= UBound($aArgs) Then Return $fDefault
    If StringStripWS($aArgs[$iIndex], 8) = "" Then Return $fDefault
    Return Number($aArgs[$iIndex])
EndFunc

Func SkillScore_SplitArgs($sArgs)
    If StringStripWS($sArgs, 8) = "" Then
        Local $aEmpty[0]
        Return $aEmpty
    EndIf
    Return StringSplit($sArgs, ",", 2)
EndFunc

; Un effet sur un personnage. $sOffset ("dx,dy") place l'effet a un point calcule
; depuis la tete ($SKS_FX_XY).
Func SkillScore_PlayFx($sName, $iWho, $sArgs, $iColor, $bMuteOwnSound, $iEachStudent, $sOffset)
    Local $aArgs = SkillScore_SplitArgs($sArgs)
    If $sName = $TCS_GFX_AIRWAVE And Not $bMuteOwnSound Then Sound_PlaySfxEx($SKS_AIRWAVE_SFX, $SKS_AIRWAVE_SFX_VOLUME)

    Local $aOffset = SkillScore_SplitArgs($sOffset)
    Local $iKind = ($sOffset = "") ? SkillScore_FxPointKind($sName) : Int(SkillScore_Arg($aOffset, 2, $SKS_PT_HEAD))
    Local $iX = 0, $iY = 0
    If Not SkillScore_GetWhoPoint($iWho, $iKind, $iEachStudent, $iX, $iY) Then Return
    $iX += Int(SkillScore_Arg($aOffset, 0, 0))
    $iY += Int(SkillScore_Arg($aOffset, 1, 0))
    ; Les emetteurs poses sur la main tendue decalent eux-memes la tete vers la
    ; droite. James retourne tend la main de l'autre cote : on recule l'ancre de
    ; deux fois ce decalage pour qu'il la ramene a gauche de sa tete.
    If $iWho = $SKS_WHO_TEACHER And $g_tScene[$SCENE_PROF_FLIP_X] And $sOffset = "" Then
        If $sName = $TCS_GFX_PALM_LIGHT Then $iX -= 2 * $CFG_PALMLIGHT_OFFSET_X
        If $sName = $TCS_GFX_PSY_TEACHER Then $iX -= 2 * $CFG_PSYTEACH_OFFSET_X
    EndIf

    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    ; La lumiere au sol de fx.done passe derriere l'eleve et sa table (calque
    ; DP_BG_FX de l'original) : le jeu la dessine lui-meme, aux pieds (issue #1137).
    If $sName = $TCS_GFX_DONE Then GroundGlow_SpawnDone($iX, $iY + $CFG_DONE_FEET_Y)
    SkillScore_DispatchFx($sName, Gfx_WorldToLayerX($iX), Gfx_WorldToLayerY($iY), $iColor, $aArgs)
EndFunc

; Appelle l'emetteur avec les parametres de l'appel d'origine. Les emetteurs que
; les partitions n'appellent qu'avec leurs defauts passent par Gfx_Dispatch.
Func SkillScore_DispatchFx($sName, $fX, $fY, $iColor, ByRef $aArgs)
    Switch $sName
        Case $TCS_GFX_AIRWAVE
            Local $iDir = Int(SkillScore_Arg($aArgs, 0, 0))
            If $iDir = $SKS_DIR_CURRENT Then $iDir = SkillScore_GetCurrentDir()
            Fx_AirWave($fX, $fY, $iDir, $iColor)
        Case $TCS_GFX_PALM_LIGHT
            Fx_PalmLight($fX, $fY, $iColor, Int(SkillScore_Arg($aArgs, 0, $CFG_PALMLIGHT_LINES)), _
                    Int(SkillScore_Arg($aArgs, 1, $CFG_PALMLIGHT_DOTS)))
        Case $TCS_GFX_MULTI_HITS
            Fx_MultiHits($fX, $fY, Int(SkillScore_Arg($aArgs, 0, $CFG_MULTIHITS_COUNT)), $iColor)
        Case $TCS_GFX_SLICES
            Fx_Slices($fX, $fY, Int(SkillScore_Arg($aArgs, 0, $CFG_SLICES_COUNT)), $iColor)
        Case $TCS_GFX_EXPLOSION
            Engine_Explode($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 1))
        Case $TCS_GFX_DOTS_EXPLOSION
            Fx_DotsExplosion($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 1))
        Case $TCS_GFX_CHARGE
            Fx_Charge($fX, $fY, $iColor, Int(SkillScore_Arg($aArgs, 0, $CFG_CHARGE_COUNT)))
        Case $TCS_GFX_CHARGE_BALL
            Fx_ChargeBall($fX, $fY, SkillScore_Arg($aArgs, 0, $CFG_CHARGEBALL_DEMO_FRAMES), $iColor, _
                    SkillScore_Arg($aArgs, 1, 1))
        Case $TCS_GFX_SMOKE_NOVA
            Fx_SmokeNova($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 1), (SkillScore_Arg($aArgs, 1, 0) <> 0), _
                    SkillScore_Arg($aArgs, 2, 1))
        Case $TCS_GFX_SMOKE_BOMB
            Fx_SmokeBomb($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 0))
        Case $TCS_GFX_SHINE
            Fx_Shine($fX, $fY, $iColor, $CFG_SHINE_COUNT, SkillScore_Arg($aArgs, 0, 0))
        Case $TCS_GFX_CRY
            Fx_Cry($fX, $fY, $iColor, Int(SkillScore_Arg($aArgs, 0, $CFG_CRY_COUNT)))
        Case $TCS_GFX_BUBBLES
            Fx_Bubbles($fX, $fY, SkillScore_Arg($aArgs, 0, 0), SkillScore_Arg($aArgs, 1, 1), $iColor)
        Case $TCS_GFX_PSY_TEACHER
            Fx_PsyAttackTeacher($fX, $fY, $iColor, Int(SkillScore_Arg($aArgs, 0, $CFG_PSYATTACK_COUNT)))
        Case $TCS_GFX_HIT
            Fx_Hit($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 1))
        ; Les emetteurs des attaques d'eleves (issue #1136), avec les parametres
        ; de leurs appels d'origine.
        Case $TCS_GFX_NOTES
            Fx_Notes($fX, $fY, Int(SkillScore_Arg($aArgs, 0, $CFG_NOTES_COUNT)), SkillScore_Arg($aArgs, 1, $CFG_NOTES_SPEED), $iColor)
        Case $TCS_GFX_PSY_ATTACK
            Fx_PsyAttack($fX, $fY, $iColor, Int(SkillScore_Arg($aArgs, 0, $CFG_PSYATTACK_COUNT)))
        Case $TCS_GFX_PAPERS
            Fx_Papers($fX, $fY, Int(SkillScore_Arg($aArgs, 0, $CFG_PAPERS_COUNT)))
        Case $TCS_GFX_ITEM_RAIN
            Fx_ItemRain($fX, $fY, $iColor, -1, Int(SkillScore_Arg($aArgs, 0, $CFG_ITEMRAIN_COUNT)))
        Case $TCS_GFX_SMOKE
            Fx_Smoke($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 1), SkillScore_Arg($aArgs, 1, 0))
        Case $TCS_GFX_GROUND_SMOKE
            Fx_GroundSmoke($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 1))
        Case $TCS_GFX_NOVA
            Fx_Nova($fX, $fY, $iColor, SkillScore_Arg($aArgs, 0, 1))
        ; Les retours de jeu (issue #1137) : la defaite (sans sa lumiere au sol,
        ; dessinee par GroundGlow.au3), la note gagnee et l'XP recue.
        Case $TCS_GFX_DONE
            Fx_Done($fX, $fY, $iColor, False)
        Case $TCS_GFX_GRADE
            ; Le texte est celui de l'original : Tx.LevelUp({_gain:n}), « Note: +n »
            ; (Fx.hx l. 156, issue #1344).
            Local $fGradeGain = SkillScore_Arg($aArgs, 0, $CFG_GRADE_DEMO_GAIN)
            Fx_Grade($fX, $fY, $fGradeGain, -1, L10n_Get("LevelUp", __L10n_P("gain", Fx_FormatGain($fGradeGain))))
        Case $TCS_GFX_XP
            Fx_Xp($fX, $fY, Int(SkillScore_Arg($aArgs, 0, $CFG_XP_DEMO_GAIN)))
        Case Else
            Gfx_Dispatch($sName, $fX, $fY, Int(SkillScore_Arg($aArgs, 0, 0)), $iColor)
    EndSwitch
EndFunc

; Effet a deux points, de tete a tete. Rend la duree du vol a attendre (0 si
; inconnue).
Func SkillScore_PlayBeam($sName, $iFrom, $iTo, $iColor, $sArgs, $iEachStudent)
    Local $iFx = 0, $iFy = 0, $iTx = 0, $iTy = 0
    If Not SkillScore_GetWhoPoint($iFrom, $SKS_PT_HEAD, $iEachStudent, $iFx, $iFy) Then Return 0
    If Not SkillScore_GetWhoPoint($iTo, $SKS_PT_HEAD, $iEachStudent, $iTx, $iTy) Then Return 0
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return 0
    $iFx = Gfx_WorldToLayerX($iFx)
    $iFy = Gfx_WorldToLayerY($iFy)
    $iTx = Gfx_WorldToLayerX($iTx)
    $iTy = Gfx_WorldToLayerY($iTy)

    Local $aArgs = SkillScore_SplitArgs($sArgs)
    Switch $sName
        Case $TCS_GFX_PROJ_DOTS
            Local $iCount = Int(SkillScore_Arg($aArgs, 0, $CFG_PROJDOTS_COUNT))
            Fx_ProjDots($iFx, $iFy, $iTx, $iTy, $iColor, $iCount, SkillScore_Arg($aArgs, 1, $CFG_PROJDOTS_SPEED_SCALE))
            Return SkillScore_EstimateDotsFlightMs($iFx, $iFy, $iTx, $iTy, $iCount)
        Case $TCS_GFX_PROJ_LINES
            Fx_ProjLines($iFx, $iFy, $iTx, $iTy, $iColor, Int(SkillScore_Arg($aArgs, 0, $CFG_PROJLINES_COUNT)), _
                    SkillScore_Arg($aArgs, 1, $CFG_PROJLINES_SPEED_SCALE))
        Case Else
            Gfx_PlayFromTo($sName, $iFx, $iFy, $iTx, $iTy, $iColor)
    EndSwitch
    Return 0
EndFunc

; Temps de vol d'une volee de points, en ms. Chaque point a sa vitesse, tiree entre
; $CFG_PROJDOTS_SPEED_MIN et _MAX, et un delai d'allumage, tire entre 0 et
; $iCount * $CFG_PROJDOTS_DELAY_RATIO images : on prend le plus lent et le plus
; tardif, c'est le dernier point arrive qui date l'impact.
Func SkillScore_EstimateDotsFlightMs($iFromX, $iFromY, $iToX, $iToY, $iCount)
    Local $iDelayMs = Int($iCount * $CFG_PROJDOTS_DELAY_RATIO * 1000 / $CFG_SIM_FPS)
    Return Projectile_EstimateFlightMs($iFromX, $iFromY, $iToX, $iToY, _
            $CFG_PROJDOTS_SPEED_MIN * $CFG_PROJDOTS_SPEED_SCALE) + $iDelayMs
EndFunc

; fx.projLaunch(t, s, col, w, h, curv) ; pr.speed = v ; a l'arrivee fx.projHit(pr).
; Rend la duree du vol.
Func SkillScore_PlayProjectile($iColor, $sBox, $fSpeed)
    Local $iFx = 0, $iFy = 0, $iTx = 0, $iTy = 0
    If Not SkillScore_GetWhoPoint($SKS_WHO_TEACHER, $SKS_PT_HEAD, -1, $iFx, $iFy) Then Return 0
    If Not SkillScore_GetWhoPoint($SKS_WHO_TARGET, $SKS_PT_HEAD, -1, $iTx, $iTy) Then Return 0
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return 0
    $iFx = Gfx_WorldToLayerX($iFx)
    $iFy = Gfx_WorldToLayerY($iFy)
    $iTx = Gfx_WorldToLayerX($iTx)
    $iTy = Gfx_WorldToLayerY($iTy)

    Local $aBox = SkillScore_SplitArgs($sBox)
    Local $iProj = Fx_ProjLaunch($iFx, $iFy, $iTx, $iTy, $iColor, SkillScore_Arg($aBox, 0, $CFG_PROJLAUNCH_DEMO_W), _
            SkillScore_Arg($aBox, 1, $CFG_PROJLAUNCH_DEMO_H), SkillScore_Arg($aBox, 2, $CFG_PROJLAUNCH_DEMO_CURV))
    If $iProj < 0 Then Return 0
    If $fSpeed > 0 Then Projectile_SetSpeed($iProj, $fSpeed)
    Projectile_SetEnd($iProj, $PRJ_END_PROJHIT)
    $g_iSkillScoreProjFlightMs = Projectile_EstimateFlightMs($iFx, $iFy, $iTx, $iTy + $CFG_PROJLAUNCH_TARGET_DY, _
            ($fSpeed > 0) ? $fSpeed : $CFG_PROJLAUNCH_SPEED_FAR)
    Return $g_iSkillScoreProjFlightMs
EndFunc

; fx.symbols(iso, txt, n, slow, dx, dy), sur la tete du personnage.
Func SkillScore_PlaySymbols($iWho, $sKey, $iCount, $sOffset, $bSlow, $iEachStudent)
    Local $iX = 0, $iY = 0
    If Not SkillScore_GetWhoPoint($iWho, $SKS_PT_HEAD, $iEachStudent, $iX, $iY) Then Return
    Local $aOffset = SkillScore_SplitArgs($sOffset)
    Gfx_PlaySymbolsAtWorld($iX, $iY, L10n_Get($sKey), $iCount, $bSlow, Int(SkillScore_Arg($aOffset, 0, 0)), _
            Int(SkillScore_Arg($aOffset, 1, 0)))
EndFunc

; fx.words(iso, [txt], n, spd), sur la tete du personnage : $iCount mots tires
; dans la liste, affiches en « tap » (issue #1175, cf. Teacher_SpawnTapTextAtWorld) ;
; la cadence est celle du tap, $fSpeed n'a plus d'effet.
Func SkillScore_PlayWords($iWho, $sKey, $iCount, $fSpeed, $iEachStudent)
    #forceref $fSpeed
    Local $iX = 0, $iY = 0
    If Not SkillScore_GetWhoPoint($iWho, $SKS_PT_HEAD, $iEachStudent, $iX, $iY) Then Return
    If Anim_IsMuted() Then Return
    Local $sText = L10n_Get($sKey)
    If $sText = "" Or $iCount <= 0 Then Return
    Local $aWords = StringSplit($sText, $CFG_WORDS_LIST_SEP, 2)
    Local $iRgb = Gfx_ResolveTextRgb(-1, $FX_COL_WORDS)
    For $i = 0 To $iCount - 1
        Teacher_SpawnTapTextAtWorld($iX, $iY, $aWords[Random(0, UBound($aWords) - 1, 1)], $iRgb, $i)
    Next
EndFunc

;--- Effets des attaques d'eleves (issue #1136) -----------------------------

; s.say(str) : la bulle de l'eleve. $iMode = 0 texte brut, 1 cle i18n, 2 groupe de
; tirage de random.txt. Comme dans l'original (Iso.say retire les bulles en
; place), la bulle REMPLACE celle du nom de l'attaque quand c'est son lanceur qui
; parle : ancrees au meme point, elles se recouvriraient.
Func SkillScore_StudentSay($iStudent, $sText, $iMode)
    If Not SkillScore_IsStudent($iStudent) Or Anim_IsMuted() Then Return
    Local $sLine = $sText
    If $iMode = 1 Then $sLine = L10n_Get($sText)
    If $iMode = 2 Then $sLine = L10n_Random($sText)
    If $sLine = "" Then Return
    If $iStudent = $g_iAttackPopupAttacker Then StudentAttacks_ResetPopup()
    StudentSay_Show($iStudent, $sLine)
EndFunc

; fx.projObject(from, to, spd, curve, col, w, h) de tete a tete, autant
; d'exemplaires que demande. Rend le vol du premier, et arme avec lui le
; « end("projEnd") » de la partition.
;   $sArgs = "spd,curve,w,h[,spdMax,curveMax,n,delai,halo]"
Func SkillScore_PlayStudentProjectile($iFrom, $iTo, $iColor, $sArgs, $iEachStudent)
    Local $iFx = 0, $iFy = 0, $iTx = 0, $iTy = 0
    If Not SkillScore_GetWhoPoint($iFrom, $SKS_PT_HEAD, $iEachStudent, $iFx, $iFy) Then Return 0
    If Not SkillScore_GetWhoPoint($iTo, $SKS_PT_HEAD, $iEachStudent, $iTx, $iTy) Then Return 0
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return 0
    $iFx = Gfx_WorldToLayerX($iFx)
    $iFy = Gfx_WorldToLayerY($iFy)
    $iTx = Gfx_WorldToLayerX($iTx)
    $iTy = Gfx_WorldToLayerY($iTy)

    Local $aArgs = SkillScore_SplitArgs($sArgs)
    Local $fSpeed = SkillScore_Arg($aArgs, 0, $CFG_PROJOBJECT_DEMO_SPEED)
    Local $fCurve = SkillScore_Arg($aArgs, 1, 0)
    Local $fW = SkillScore_Arg($aArgs, 2, $CFG_PROJOBJECT_DEMO_W)
    Local $fH = SkillScore_Arg($aArgs, 3, $CFG_PROJOBJECT_DEMO_H)
    Local $fSpeedMax = SkillScore_Arg($aArgs, 4, $fSpeed)
    Local $fCurveMax = SkillScore_Arg($aArgs, 5, $fCurve)
    Local $iCount = Int(SkillScore_Arg($aArgs, 6, 1))
    Local $fDelayStep = SkillScore_Arg($aArgs, 7, 0)
    Local $bGlow = (SkillScore_Arg($aArgs, 8, 0) <> 0)
    If $iCount < 1 Then $iCount = 1

    Local $iFirstFlightMs = 0
    For $i = 0 To $iCount - 1
        Local $fShotSpeed = $fSpeed
        If $fSpeedMax > $fSpeed Then $fShotSpeed = Random($fSpeed, $fSpeedMax)
        Local $fShotCurve = $fCurve
        If $fCurveMax > $fCurve Then $fShotCurve = Random($fCurve, $fCurveMax)
        Local $iProj = Fx_ProjObject($iFx, $iFy, $iTx, $iTy, $iColor, $fShotSpeed, $fShotCurve, $fW, $fH)
        If $iProj < 0 Then ContinueLoop
        If $bGlow Then
            ; p.filters = [GlowFilter(0xFFFFFF, ...)] ; p.dr = 0 ; p.pixel = true.
            Projectile_SetGlow($iProj)
            Projectile_SetRotSpeed($iProj, 0)
            Projectile_SetPixel($iProj, True)
        EndIf
        ; p.delay = i * delai : en images de simulation, comme le pool.
        If $fDelayStep > 0 Then Projectile_SetDelay($iProj, $i * $fDelayStep)
        If $i = 0 Then
            $iFirstFlightMs = Projectile_EstimateFlightMs($iFx, $iFy + $CFG_PROJOBJECT_START_DY, $iTx, $iTy, $fShotSpeed)
        EndIf
    Next
    SkillScore_MarkProjEnd($iFirstFlightMs)
    Return $iFirstFlightMs
EndFunc

; Manager.pop(iso, str, col, duration) : le texte arrive en fondu en glissant de
; 23 px vers la gauche (500 ms), tient, puis remonte de 5 px en s'effacant
; (1500 ms). Texte eclairci de 0.4, contour assombri de 0.5. Rend 500 ms + la
; tenue : l'instant ou il commence a s'en aller.
Func SkillScore_Pop($iStudent, $sKey, $iRgb, $iHoldMs)
    Return SkillScore_PopText($iStudent, L10n_Get($sKey), $iRgb, $iHoldMs, 0)
EndFunc

; Le meme pop, texte deja construit, sur un eleve ou sur James (issue #1137 :
; « -3 » d'un coup, « +2 » d'un soin). $fDx decale le point de depart, en unites
; monde (popAt(pt.x + dx) du soin de James assis).
Func SkillScore_PopText($iWho, $sText, $iRgb, $iHoldMs, $fDx = 0)
    If $sText = "" Or Anim_IsMuted() Then Return 0
    Local $iText = SkillScoreUnits_Lighten($iRgb, 0.4)
    Local $iOutline = SkillScoreUnits_Darken($iRgb, 0.5)
    If $iWho = $SKS_WHO_TEACHER Then
        Local $iX = 0, $iY = 0
        If Not Teacher_GetHeadAnchorScreenPoint($iX, $iY) Then Return 0
        $iX += Render_ScaledOffset(SkillHop_RoundSigned($fDx))
        Teacher_SpawnFloatingTextAt($iX, $iY, $sText, $iText, $iOutline, _
                $SKS_POP_RISE_PX, $SKS_POP_DASH_MS, $SKS_POP_FADE_MS, $SKS_POP_DRIFT_PX, $iHoldMs, True)
        Return $SKS_POP_DASH_MS + $iHoldMs
    EndIf
    If $iWho = $SKS_WHO_ASSISTANT Then
        Local $iAssistX = 0, $iAssistY = 0
        If Not Teacher_GetForeignAssistantAnchorScreenPoint($iAssistX, $iAssistY) Then Return 0
        Teacher_SpawnFloatingTextAt($iAssistX, $iAssistY, $sText, $iText, $iOutline, _
                $SKS_POP_RISE_PX, $SKS_POP_DASH_MS, $SKS_POP_FADE_MS, $SKS_POP_DRIFT_PX, $iHoldMs, True)
        Return $SKS_POP_DASH_MS + $iHoldMs
    EndIf
    If Not SkillScore_IsStudent($iWho) Then Return 0
    Student_ShowFloatingText($iWho, $sText, $iText, $iOutline, _
            $SKS_POP_RISE_PX, $SKS_POP_DASH_MS, $SKS_POP_FADE_MS, $SKS_POP_DRIFT_PX, $iHoldMs, True)
    Return $SKS_POP_DASH_MS + $iHoldMs
EndFunc

; fx.word(iso, str, col, xOffset), sur la tete du personnage, affiche en « tap »
; (issue #1175, cf. Teacher_SpawnTapTextAtWorld). $bLiteral : $sKey est le texte
; lui-meme (le nom d'un etat, « ... »), pas une cle i18n.
Func SkillScore_PlayWord($iWho, $sKey, $iColor, $fXOffset, $iEachStudent, $bLiteral = False)
    Local $iX = 0, $iY = 0
    If Not SkillScore_GetWhoPoint($iWho, $SKS_PT_HEAD, $iEachStudent, $iX, $iY) Then Return
    If Anim_IsMuted() Then Return
    Local $sText = $bLiteral ? $sKey : L10n_Get($sKey)
    If $sText = "" Then Return
    Teacher_SpawnTapTextAtWorld($iX, $iY, $sText, Gfx_ResolveTextRgb($iColor, $FX_COL_WORD), 0, $fXOffset)
EndFunc

; fx.wordEvent(iso, str, col), sur la tete du personnage (« Resiste », « Critique »
; d'un eleve touche, issue #1137).
Func SkillScore_PlayWordEvent($iWho, $sKey, $iColor, $iEachStudent)
    Local $iX = 0, $iY = 0
    If Not SkillScore_GetWhoPoint($iWho, $SKS_PT_HEAD, $iEachStudent, $iX, $iY) Then Return
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    Local $sText = L10n_Get($sKey)
    If $sText = "" Then Return
    Fx_WordEvent(Gfx_WorldToLayerX($iX), Gfx_WorldToLayerY($iY), $sText, $iColor)
EndFunc

; Trainee de fx.bombParts d'un projectile en cloche (le petard) : la partition
; rejoue sa trajectoire -- lineaire, levee de sin(progress x 3.14) x h -- et seme
; une particule a chaque image de simulation de l'original, comme son onUpdate.
; Points en coordonnees de COUCHE.
Func SkillScore_BeginTrail($fFromX, $fFromY, $fToX, $fToY, $fHeight, $iFlightMs)
    If $iFlightMs <= 0 Then Return
    $g_fSkillScoreTrailFromX = $fFromX
    $g_fSkillScoreTrailFromY = $fFromY
    $g_fSkillScoreTrailToX = $fToX
    $g_fSkillScoreTrailToY = $fToY
    $g_fSkillScoreTrailHeight = $fHeight
    $g_iSkillScoreTrailDurMs = $iFlightMs
    $g_fSkillScoreTrailMs = 0
    $g_fSkillScoreTrailEmitMs = 0
    $g_bSkillScoreTrailActive = True
EndFunc

Func SkillScore_UpdateTrail($fDeltaMs)
    $g_fSkillScoreTrailMs += $fDeltaMs
    If $g_fSkillScoreTrailMs >= $g_iSkillScoreTrailDurMs Then
        $g_bSkillScoreTrailActive = False
        Return
    EndIf
    $g_fSkillScoreTrailEmitMs += $fDeltaMs
    Local $fFrameMs = 1000 / $SKS_UNITS_ORIG_FPS
    If $g_fSkillScoreTrailEmitMs < $fFrameMs Then Return
    $g_fSkillScoreTrailEmitMs -= $fFrameMs
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return

    Local $fP = $g_fSkillScoreTrailMs / $g_iSkillScoreTrailDurMs
    Local $fX = $g_fSkillScoreTrailFromX + ($g_fSkillScoreTrailToX - $g_fSkillScoreTrailFromX) * $fP
    Local $fY = $g_fSkillScoreTrailFromY + ($g_fSkillScoreTrailToY - $g_fSkillScoreTrailFromY) * $fP _
            - SkillScoreUnits_ArcLift($fP, $g_fSkillScoreTrailHeight)
    Fx_BombParts($fX, $fY)
EndFunc

;--- Contours clignotants (fx.blink) ----------------------------------------

; fx.blink(iso, col, count, duration). Un eleve deja en train de clignoter repart
; de zero, comme le tween de l'original qui reecrit le filtre.
Func SkillScore_StartBlink($iWho, $iRgb, $iCount, $iDurationMs)
    If $iDurationMs <= 0 Then Return
    If $iCount < 1 Then $iCount = 1
    If $iWho = $SKS_WHO_TEACHER Then
        $g_iSkillScoreTeacherBlinkRgb = $iRgb
        $g_iSkillScoreTeacherBlinkCount = $iCount
        $g_iSkillScoreTeacherBlinkDur = $iDurationMs
        $g_fSkillScoreTeacherBlinkMs = 0
        Return
    EndIf
    If Not SkillScore_IsStudent($iWho) Then Return

    ; Contour cuit a l'armement, jamais par frame : la convolution n'a pas sa
    ; place dans la boucle de rendu. Le cache est celui des contours d'attaque
    ; d'eleves -- les eleves ne ripostent jamais pendant un skill de James.
    Student_EnsureAttackGlowBitmap($iWho, $iRgb)

    Local $iRow = -1
    For $i = 0 To UBound($g_aSkillScoreBlinks) - 1
        If Int($g_aSkillScoreBlinks[$i][$SKS_BLINK_STUDENT]) = $iWho Then $iRow = $i
    Next
    If $iRow < 0 Then
        $iRow = UBound($g_aSkillScoreBlinks)
        ReDim $g_aSkillScoreBlinks[$iRow + 1][$SKS_BLINK_COLS]
    EndIf
    $g_aSkillScoreBlinks[$iRow][$SKS_BLINK_STUDENT] = $iWho
    $g_aSkillScoreBlinks[$iRow][$SKS_BLINK_RGB] = $iRgb
    $g_aSkillScoreBlinks[$iRow][$SKS_BLINK_COUNT] = $iCount
    $g_aSkillScoreBlinks[$iRow][$SKS_BLINK_DUR] = $iDurationMs
    $g_aSkillScoreBlinks[$iRow][$SKS_BLINK_MS] = 0
EndFunc

; Opacite du contour a l'instant $fMs : 0.9 x |sin(count x pi x t)|.
Func SkillScore_BlinkAlpha($iCount, $iDurationMs, $fMs)
    If $iDurationMs <= 0 Or $fMs >= $iDurationMs Or $fMs < 0 Then Return 0
    Return $SKS_BLINK_MAX_ALPHA * Abs(Sin($iCount * $ANIM_PI * $fMs / $iDurationMs))
EndFunc

Func SkillScore_UpdateBlinks($fDeltaMs)
    Local $i = 0
    While $i < UBound($g_aSkillScoreBlinks)
        $g_aSkillScoreBlinks[$i][$SKS_BLINK_MS] += $fDeltaMs
        If $g_aSkillScoreBlinks[$i][$SKS_BLINK_MS] < $g_aSkillScoreBlinks[$i][$SKS_BLINK_DUR] Then
            $i += 1
            ContinueLoop
        EndIf
        Local $iCount = UBound($g_aSkillScoreBlinks)
        For $r = $i + 1 To $iCount - 1
            For $c = 0 To $SKS_BLINK_COLS - 1
                $g_aSkillScoreBlinks[$r - 1][$c] = $g_aSkillScoreBlinks[$r][$c]
            Next
        Next
        ReDim $g_aSkillScoreBlinks[$iCount - 1][$SKS_BLINK_COLS]
    WEnd

    If $g_iSkillScoreTeacherBlinkDur <= 0 Then Return
    $g_fSkillScoreTeacherBlinkMs += $fDeltaMs
    Local $fAlpha = SkillScore_BlinkAlpha($g_iSkillScoreTeacherBlinkCount, $g_iSkillScoreTeacherBlinkDur, $g_fSkillScoreTeacherBlinkMs)
    If $g_fSkillScoreTeacherBlinkMs >= $g_iSkillScoreTeacherBlinkDur Then
        $g_iSkillScoreTeacherBlinkDur = 0
        $fAlpha = 0
    EndIf
    Teacher_SetGlowOverrideColor(($fAlpha >= $SKS_TEACHER_BLINK_THRESHOLD) ? $g_iSkillScoreTeacherBlinkRgb : 0)
EndFunc

; Garde de frame du rendu des contours (issue #1033) : sans parametre, elle entre
; dans la disjonction de Render_DrawDepthSortedClassroom.
Func SkillScore_IsGlowSequenceActive()
    Return (UBound($g_aSkillScoreBlinks) > 0)
EndFunc

; Vrai quand le contour de cet eleve est allume a cette frame.
Func SkillScore_IsStudentGlowing($iStudent)
    Return (SkillScore_GetBlinkStep($iStudent) > 0)
EndFunc

; Palier d'opacite du contour de cet eleve (0 = eteint), quantifie sur
; $STATE_FX_PULSE_STEPS comme le contour en fondu des attaques d'eleves : c'est
; la cle de cache de sa table.
Func SkillScore_GetBlinkStep($iStudent)
    For $i = 0 To UBound($g_aSkillScoreBlinks) - 1
        If Int($g_aSkillScoreBlinks[$i][$SKS_BLINK_STUDENT]) <> $iStudent Then ContinueLoop
        Local $fAlpha = SkillScore_BlinkAlpha($g_aSkillScoreBlinks[$i][$SKS_BLINK_COUNT], _
                $g_aSkillScoreBlinks[$i][$SKS_BLINK_DUR], $g_aSkillScoreBlinks[$i][$SKS_BLINK_MS])
        Return Int($fAlpha * $STATE_FX_PULSE_STEPS + 0.5)
    Next
    Return 0
EndFunc

;--- Eleves -----------------------------------------------------------------

Func SkillScore_IsStudent($iStudent)
    Return ($iStudent >= 0 And $iStudent < UBound($g_aStudents))
EndFunc

Func SkillScore_ResolveWho($iWho, $iEachStudent)
    If $iWho = $SKS_WHO_TARGET Then Return $g_iSkillScoreTarget
    If $iWho = $SKS_WHO_EACH Then Return $iEachStudent
    If $iWho = $SKS_WHO_PET Then Return Skills_GetFavoriteStudentIndex()
    If $iWho = $SKS_WHO_VICTIM Then Return $g_iSkillScoreVictim
    Return $iWho
EndFunc

; Retient un eleve dont la pose a ete changee, pour la lui rendre a la fin.
Func SkillScore_Touch($iStudent)
    For $i = 0 To UBound($g_aSkillScoreTouched) - 1
        If Int($g_aSkillScoreTouched[$i]) = $iStudent Then Return
    Next
    Local $iRow = UBound($g_aSkillScoreTouched)
    ReDim $g_aSkillScoreTouched[$iRow + 1]
    $g_aSkillScoreTouched[$iRow] = $iStudent
EndFunc

; s.setAnim(SA_*) : la pose remise a zero, le regard droit, puis ce que la pose
; nomme. Les poses animees sont tenues par SkillScore_UpdateAnimPoses.
Func SkillScore_SetStudentPose($iStudent, $iPose)
    If Not SkillScore_IsStudent($iStudent) Then Return
    If $iPose < 0 Or $iPose >= $SKS_SA_COUNT Then Return
    SkillScore_Touch($iStudent)
    SkillScore_RemoveAnimPose($iStudent)
    SkillScore_ResetLook($iStudent)

    Local $iAnim = $SKS_SA_TABLE[$iPose][3]
    Local $iMouth = $SKS_SA_TABLE[$iPose][0]
    Local $iArms = $SKS_SA_TABLE[$iPose][2]
    If $iAnim = $SKS_SA_ANIM_TALK Then $iMouth = $STUDENT_MOUTH_OOH
    If $iAnim = $SKS_SA_ANIM_WRITE Then $iArms = $STUDENT_ARMS_WRITE_FIRST
    ; Pose prise en marchant (sortie a la sonnerie, issue #1487) : le resetPose de
    ; setAnim arrete l'animation de marche des bras, les jambes continuent.
    If $iArms < 0 And StudentWalk_GetWalkStep($iStudent) >= 0 Then $iArms = $STUDENT_ARMS_IDLE_STAND
    Student_SetExpression($iStudent, $iMouth, $SKS_SA_TABLE[$iPose][1], $iArms)

    If $iAnim = $SKS_SA_ANIM_NONE Then Return
    Local $iRow = UBound($g_aSkillScoreAnimPoses)
    ReDim $g_aSkillScoreAnimPoses[$iRow + 1][$SKS_ANIMPOSE_COLS]
    $g_aSkillScoreAnimPoses[$iRow][$SKS_ANIMPOSE_STUDENT] = $iStudent
    $g_aSkillScoreAnimPoses[$iRow][$SKS_ANIMPOSE_KIND] = $iAnim
    $g_aSkillScoreAnimPoses[$iRow][$SKS_ANIMPOSE_FRAME] = 0
    $g_aSkillScoreAnimPoses[$iRow][$SKS_ANIMPOSE_MS] = 0
    If $iAnim = $SKS_SA_ANIM_LAUGH Then
        StateFx_SetBobOwnedByAnim($iStudent, True)
        Student_SetHeadBobY($iStudent, 0)
    EndIf
    SkillScore_UpdateGlowSuspension()
EndFunc

; s.updatePose() / s.setAnim() : retour a la pose de jeu, regard droit.
Func SkillScore_ClearStudentPose($iStudent)
    SkillScore_RemoveAnimPose($iStudent)
    SkillScore_ResetLook($iStudent)
    Student_ClearExpression($iStudent)
EndFunc

Func SkillScore_RemoveAnimPose($iStudent)
    ; La tete tenue par SA_Laugh revient a sa place, meme quand la liste vient d'etre
    ; videe d'un coup (SkillScore_StopRuntime).
    StateFx_ReleaseBob($iStudent)
    Local $i = 0
    While $i < UBound($g_aSkillScoreAnimPoses)
        If Int($g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_STUDENT]) <> $iStudent Then
            $i += 1
            ContinueLoop
        EndIf
        Local $iCount = UBound($g_aSkillScoreAnimPoses)
        For $r = $i + 1 To $iCount - 1
            For $c = 0 To $SKS_ANIMPOSE_COLS - 1
                $g_aSkillScoreAnimPoses[$r - 1][$c] = $g_aSkillScoreAnimPoses[$r][$c]
            Next
        Next
        ReDim $g_aSkillScoreAnimPoses[$iCount - 1][$SKS_ANIMPOSE_COLS]
    WEnd
    SkillScore_UpdateGlowSuspension()
EndFunc

; Des bras qui ecrivent changent de silhouette toutes les $SKS_WRITE_FRAME_MS :
; recuire les contours de glow affiches a chaque fois couterait une convolution
; par eleve et par frame. Leur recuit est suspendu tant qu'un eleve ecrit (meme regle que les
; anciennes mises en scene de « Concentration » et « Punition generale »).
Func SkillScore_UpdateGlowSuspension()
    Local $bWriting = False
    For $i = 0 To UBound($g_aSkillScoreAnimPoses) - 1
        If $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_KIND] = $SKS_SA_ANIM_WRITE Then $bWriting = True
    Next
    $g_bStudentGlowRebuildSuspended = $bWriting
EndFunc

Func SkillScore_UpdateAnimPoses($fDeltaMs)
    For $i = 0 To UBound($g_aSkillScoreAnimPoses) - 1
        Local $iStudent = Int($g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_STUDENT])
        Local $iKind = $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_KIND]
        If $iKind = $SKS_SA_ANIM_CRY Then
            ; SA_Cry : lookAt(-1, 0) / lookAt(0, 0) en alternance (Student.hx l. 895).
            $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_MS] += $fDeltaMs
            Student_SetFaceShakeX($iStudent, StudentCryRules_LookX($g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_MS]))
            ContinueLoop
        EndIf
        If $iKind = $SKS_SA_ANIM_LAUGH Then
            ; SA_Laugh, SA_EvilLaugh : la tete saute (Student.hx l. 881).
            $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_MS] += $fDeltaMs
            Student_SetHeadBobY($iStudent, StateFx_LaughBobY($g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_MS]))
            ContinueLoop
        EndIf
        Local $iFrameMs = ($iKind = $SKS_SA_ANIM_TALK) ? $SKS_TALK_FRAME_MS : $SKS_WRITE_FRAME_MS
        $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_MS] += $fDeltaMs
        If $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_MS] < $iFrameMs Then ContinueLoop
        $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_MS] -= $iFrameMs

        If $iKind = $SKS_SA_ANIM_TALK Then
            $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_FRAME] = Mod($g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_FRAME] + 1, 2)
            Student_SetExpressionMouth($iStudent, _
                    ($g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_FRAME] = 0) ? $STUDENT_MOUTH_OOH : $STUDENT_MOUTH_SOURIRE)
        Else
            $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_FRAME] = Mod($g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_FRAME] + 1, _
                    $STUDENT_ARMS_WRITE_FRAME_COUNT)
            Student_SetExpression($iStudent, -1, -1, $STUDENT_ARMS_WRITE_FIRST + $g_aSkillScoreAnimPoses[$i][$SKS_ANIMPOSE_FRAME])
        EndIf
    Next
EndFunc

; s.lookAt(x, y) : de cote (tete en miroir), de l'autre cote (visage decale d'un
; pixel), vers le bas (tete baissee d'un pixel), droit devant.
Func SkillScore_Look($iStudent, $fX, $fY)
    If Not SkillScore_IsStudent($iStudent) Then Return
    SkillScore_Touch($iStudent)
    SkillScore_ResetLook($iStudent)
    If $fX > 0 Then Student_TurnHeadFor($iStudent, $SKILL_CAST_WAIT_TIMEOUT_MS)
    If $fX < 0 Then Student_SetFaceShakeX($iStudent, -1)
    If $fY > 0 Then Student_SetHeadOffset($iStudent, -1, 1)
EndFunc

Func SkillScore_ResetLook($iStudent)
    Student_SetHeadTurned($iStudent, False)
    Student_SetFaceShakeX($iStudent, 0)
    Student_SetHeadOffset($iStudent, 0, 0)
EndFunc

; Ligne de mouvement d'un eleve, creee au besoin.
Func SkillScore_GetMotionRow($iStudent)
    For $i = 0 To UBound($g_aSkillScoreMotions) - 1
        If Int($g_aSkillScoreMotions[$i][$SKS_MOT_STUDENT]) = $iStudent Then Return $i
    Next
    Local $iRow = UBound($g_aSkillScoreMotions)
    ReDim $g_aSkillScoreMotions[$iRow + 1][$SKS_MOT_COLS]
    For $c = 0 To $SKS_MOT_COLS - 1
        $g_aSkillScoreMotions[$iRow][$c] = 0
    Next
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_STUDENT] = $iStudent
    Return $iRow
EndFunc

; s.jump(n). Comme dans l'original, un eleve deja en l'air ne repart pas.
Func SkillScore_StartJump($iStudent, $fPower)
    If Not SkillScore_IsStudent($iStudent) Then Return
    Local $iRow = SkillScore_GetMotionRow($iStudent)
    If $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_MS] < $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_DUR] Then Return
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_MS] = 0
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_DUR] = SkillScoreUnits_JumpMs($fPower)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_PEAK] = SkillScoreUnits_JumpPeak($fPower)
EndFunc

; s.pull(dx, dy, ms), en cases.
Func SkillScore_StartStudentPull($iStudent, $fDxCase, $fDyCase, $iMs)
    If Not SkillScore_IsStudent($iStudent) Then Return
    Local $iRow = SkillScore_GetMotionRow($iStudent)
    Local $fCurX = 0, $fCurY = 0
    SkillScore_GetMotionPull($iRow, $fCurX, $fCurY)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_X] = $fCurX
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_Y] = $fCurY
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_X] = SkillScoreUnits_CaseToWorldX($fDxCase, $fDyCase)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_Y] = SkillScoreUnits_CaseToWorldY($fDxCase, $fDyCase)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_MS] = 0
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_DUR] = ($iMs > 0) ? $iMs : 0
EndFunc

; s.shake(pow, ms) : un ecart horizontal tire a chaque frame, de pow a 0 (TEaseOut).
; $bRamp : tw.create(s, "shakeX", pow, TEaseIn, ms) -- l'ecart MONTE de 0 a pow
; puis retombe a 0 a l'echeance (« Odeur deplaisante »).
Func SkillScore_StartStudentShake($iStudent, $fPow, $iMs, $bRamp = False)
    If Not SkillScore_IsStudent($iStudent) Or $iMs <= 0 Then Return
    Local $iRow = SkillScore_GetMotionRow($iStudent)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_SHAKE_POW] = $fPow
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_SHAKE_MS] = 0
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_SHAKE_DUR] = $iMs
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_SHAKE_RAMP] = ($bRamp ? 1 : 0)
EndFunc

Func SkillScore_GetMotionPull($iRow, ByRef $fX, ByRef $fY)
    Local $fP = 1
    Local $iDur = $g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_DUR]
    If $iDur > 0 Then $fP = SkillScoreUnits_BurnIn($g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_MS] / $iDur)
    $fX = $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_X] + ($g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_X] - $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_X]) * $fP
    $fY = $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_Y] + ($g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_Y] - $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_Y]) * $fP
EndFunc

; Decalage courant d'un eleve (s.pull), en unites MONDE : 0 s'il ne bouge pas.
Func SkillScore_GetStudentPullWorld($iStudent, ByRef $fX, ByRef $fY)
    $fX = 0
    $fY = 0
    For $i = 0 To UBound($g_aSkillScoreMotions) - 1
        If Int($g_aSkillScoreMotions[$i][$SKS_MOT_STUDENT]) <> $iStudent Then ContinueLoop
        SkillScore_GetMotionPull($i, $fX, $fY)
        Return
    Next
EndFunc

; Fait avancer sauts, decalages et tremblements ; une ligne retombee, revenue a
; zero et sans interpolation en cours est retiree (sa table repasse par le cache
; de composite).
Func SkillScore_UpdateMotions($fDeltaMs)
    Local $i = 0
    While $i < UBound($g_aSkillScoreMotions)
        If $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR] Then
            $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] += $fDeltaMs
        EndIf
        If $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_DUR] Then
            $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_MS] += $fDeltaMs
        EndIf
        If $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_DUR] Then
            $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_MS] += $fDeltaMs
        EndIf

        Local $bHopping = ($g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR])
        Local $bPulling = ($g_aSkillScoreMotions[$i][$SKS_MOT_PULL_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_DUR])
        Local $bShaking = ($g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_DUR])
        Local $bOffset = ($g_aSkillScoreMotions[$i][$SKS_MOT_TO_X] <> 0 Or $g_aSkillScoreMotions[$i][$SKS_MOT_TO_Y] <> 0)
        If $bHopping Or $bPulling Or $bShaking Or $bOffset Then
            $i += 1
            ContinueLoop
        EndIf

        Local $iCount = UBound($g_aSkillScoreMotions)
        For $r = $i + 1 To $iCount - 1
            For $c = 0 To $SKS_MOT_COLS - 1
                $g_aSkillScoreMotions[$r - 1][$c] = $g_aSkillScoreMotions[$r][$c]
            Next
        Next
        ReDim $g_aSkillScoreMotions[$iCount - 1][$SKS_MOT_COLS]
    WEnd
EndFunc

; Hauteur courante du saut d'un eleve, en unites MONDE (negatif = vers le haut).
Func SkillScore_GetStudentHopWorld($iStudent)
    For $i = 0 To UBound($g_aSkillScoreMotions) - 1
        If Int($g_aSkillScoreMotions[$i][$SKS_MOT_STUDENT]) <> $iStudent Then ContinueLoop
        Local $iDur = $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR]
        If $iDur <= 0 Or $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] >= $iDur Then Return 0
        Return SkillHop_OffsetY($g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] / $iDur, $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_PEAK], 1)
    Next
    Return 0
EndFunc

;--- Rendu des tables -------------------------------------------------------

; Prefiltre du dispatch de decalage de table (issue #1032).
Func SkillScore_IsTableMoveActive()
    Return (UBound($g_aSkillScoreMotions) > 0)
EndFunc

; Decalage, en pixels ECRAN, des couches de l'eleve de cette table. Vrai tant
; qu'un eleve de la table bouge, MEME a zero : la table ne repasse pas au cache
; en plein mouvement.
Func SkillScore_GetTableMoveOffset($iTableIndex)
    $g_iSkillAnimMoveDx = 0
    $g_iSkillAnimMoveDy = 0
    If $iTableIndex < 0 Then Return False

    For $i = 0 To UBound($g_aSkillScoreMotions) - 1
        Local $iStudent = Int($g_aSkillScoreMotions[$i][$SKS_MOT_STUDENT])
        If Not SkillScore_IsStudent($iStudent) Then ContinueLoop
        If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then ContinueLoop
        If Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), Int($g_aStudents[$iStudent][$STUDENT_COL])) <> $iTableIndex Then ContinueLoop

        Local $fX = 0, $fY = 0
        SkillScore_GetMotionPull($i, $fX, $fY)

        ; s.shake : sprite.x = pt.x + shakeX * (1 ou 2) * (+-1), shakeX descendant
        ; de pow a 0 en TEaseOut.
        Local $iShakeDur = $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_DUR]
        If $iShakeDur > 0 And $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_MS] < $iShakeDur Then
            Local $fShakeT = $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_MS] / $iShakeDur
            If $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_RAMP] Then
                ; Ecart montant (TEaseIn) : quelques dixiemes de pixel de l'original,
                ; gardes en flottant jusqu'a l'echelle de rendu -- tronques en monde,
                ; ils ne se verraient jamais.
                $fX += $g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_POW] * SkillScoreUnits_EaseIn($fShakeT) _
                        * Random(1, 2, 1) * (Random(0, 1, 1) * 2 - 1)
            Else
                Local $fLeft = 1 - SkillScoreUnits_BurnIn($fShakeT)
                $fX += Int($g_aSkillScoreMotions[$i][$SKS_MOT_SHAKE_POW] * $fLeft * Random(1, 2, 1) * (Random(0, 1, 1) * 2 - 1))
            EndIf
        EndIf

        $g_iSkillAnimMoveDx = SkillHop_RoundSigned($fX * $WORLD_RENDER_SCALE)
        $g_iSkillAnimMoveDy = SkillHop_RoundSigned($fY * $WORLD_RENDER_SCALE)

        Local $iDur = $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR]
        If $iDur > 0 And $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] < $iDur Then
            $g_iSkillAnimMoveDy += SkillHop_OffsetY($g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] / $iDur, _
                    $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_PEAK], $WORLD_RENDER_SCALE)
        EndIf
        Return True
    Next
    Return False
EndFunc

;--- Ecran de deblocage du chouchou -----------------------------------------

; « Choisir un chouchou » : la pose de l'etat est immediate, mais l'ecran de
; deblocage attend la partition (showPetAction, 500 ms apres le rire).
Func SkillScore_DeferPetUnlock($iCharacterId)
    $g_iSkillScorePendingPetUnlock = Int($iCharacterId)
EndFunc

; Step CALL de la partition : ouvre l'ecran mis de cote.
Func SkillScore_ShowPetUnlock($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iCharacterId = $g_iSkillScorePendingPetUnlock
    $g_iSkillScorePendingPetUnlock = -1
    If $iCharacterId >= 0 Then PetUnlockOverlay_Show($iCharacterId)
EndFunc
